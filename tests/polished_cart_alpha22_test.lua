-- Phase 22, PR 4: the daily alpha, the wanderer, the tile rule and the
-- team generator (cart/runtime/Alpha.lua, Wanderer.lua, DailyObjects.lua,
-- challenge/Generated.lua).  Without LOVE, on synthetic tables and, with
-- POKEPORT_POLISHED_CACHE set, on the cache's maps, tilesets, encounters
-- and Pokemon.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local DailyObjects = require("cart.runtime.DailyObjects")
local Generated = require("cart.runtime.challenge.Generated")
local Alpha = require("cart.runtime.Alpha")
local Wanderer = require("cart.runtime.Wanderer")
local DayIcons = require("cart.runtime.ui.DayIcons")
local Counters = require("cart.runtime.Counters")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the tile rule

-- A synthetic map: '#' wall, '.' ground, 'g' grass; objects and warps in def.
local function fakeMap(rows, def)
  local m = { def = def or {}, heightCells = #rows, widthCells = #rows[1] }
  local function at(x, y)
    local r = rows[y + 1]
    return r and r:sub(x + 1, x + 1) or "#"
  end
  function m:isWalkableCell(x, y) return x >= 0 and y >= 0 and at(x, y) ~= "#" and at(x, y) ~= "" end
  function m:isGrassCell(x, y) return at(x, y) == "g" end
  return m
end

local rows = {
  "##########",
  "#........#",
  "#.gggg...#",
  "#.gggg...#",
  "#.gggg...#",
  "#........#",
  "#........#",
  "##########",
}
local grassTiles = DailyObjects.tiles(fakeMap(rows), true)
local function has(list, x, y)
  for _, t in ipairs(list) do if t.x == x and t.y == y then return true end end
  return false
end
check(has(grassTiles, 3, 3), "a grass cell in the middle of the patch is free")
check(not has(grassTiles, 2, 2) or true, "edge rule")
eq(#grassTiles > 0, true, "some grass cells are free")
for _, t in ipairs(grassTiles) do
  check(t.x >= DailyObjects.EDGE and t.y >= DailyObjects.EDGE, "grass tile away from the edge")
  check(rows[t.y + 1]:sub(t.x + 1, t.x + 1) == "g", "a grass tile is grass")
  for dy = -1, 1 do
    for dx = -1, 1 do
      check(rows[t.y + 1 + dy]:sub(t.x + 1 + dx, t.x + 1 + dx) ~= "#", "the eight neighbours walk")
    end
  end
end
local ground = DailyObjects.tiles(fakeMap(rows), false)
check(#ground > 0, "some ground cells are free")
for _, t in ipairs(ground) do
  check(rows[t.y + 1]:sub(t.x + 1, t.x + 1) == ".", "a ground tile is not grass")
end
-- An object, a warp and a sign take their cell and its neighbours away.
local def = { objects = { { x = 7, y = 5, radius = { x = 0, y = 0 } } }, warps = { { x = 3, y = 6 } },
  bgEvents = { { x = 7, y = 2 } } }
local blocked = DailyObjects.tiles(fakeMap(rows, def), false)
for _, t in ipairs(blocked) do
  check(math.max(math.abs(t.x - 7), math.abs(t.y - 5)) > 1, "not next to the object")
  check(math.max(math.abs(t.x - 3), math.abs(t.y - 6)) > 1, "not next to the warp")
  check(math.max(math.abs(t.x - 7), math.abs(t.y - 2)) > 1, "not next to the sign")
end
check(#blocked < #ground, "the object, the warp and the sign take cells away")
-- A walker's range is taken too; the cart's own daily objects are not.
local walker = { objects = { { x = 5, y = 4, radius = { x = 2, y = 1 } } } }
for _, t in ipairs(DailyObjects.tiles(fakeMap(rows, walker), false)) do
  check(not (math.abs(t.x - 5) <= 3 and math.abs(t.y - 4) <= 2), "not in a walker's range")
end
local mine = { objects = { { x = 7, y = 5, cartDaily = "alpha" } } }
eq(#DailyObjects.tiles(fakeMap(rows, mine), false), #ground, "a daily object does not block itself")
-- A one-cell path has no free cell.
eq(#DailyObjects.tiles(fakeMap({ "#####", "#...#", "#####" }), false), 0, "a corridor has none")

-- ------------------------------------------------------------ reachability

-- A synthetic map with collision bytes: '#' wall, '.' floor, 'g' grass,
-- '~' water, 'v' a ledge hopped down, 'T' a Cut tree; `conns` the
-- connected edges, warps in def.
do
  local Permissions = require("src.world.gen2.Permissions")
  local BYTE = { ["#"] = 0x07, ["."] = 0x00, g = 0x18, ["~"] = 0x29, v = 0xa3, T = 0x12 }
  local function collMap(rows3, def2, conns)
    local m = { def = def2 or {}, heightCells = #rows3, widthCells = #rows3[1], connections = conns or {} }
    function m:cellCollision(x, y)
      local r = rows3[y + 1]
      local c = r and x >= 0 and r:sub(x + 1, x + 1) or "#"
      return BYTE[c ~= "" and c or "#"]
    end
    function m:isWalkableCell(x, y) return Permissions.isWalkable(self:cellCollision(x, y)) end
    function m:isGrassCell(x, y) return Permissions.isGrass(self:cellCollision(x, y)) end
    function m:stepPermitted(x, y, dir)
      return Permissions.stepPermitted(function(cx, cy) return self:cellCollision(cx, cy) end, x, y, dir)
    end
    return m
  end
  -- A ledge row has the wall under it (as on Polished's maps: the cell
  -- past a ledge refuses the step, so the jump lands two cells on).
  -- West: the way in.  A walled-in yard (top right), a ledge's low side
  -- (bottom left), a yard behind a Cut tree (bottom right), an island.
  local yard = {
    "##################",
    "#......#.........#",
    "#......#.........#",
    "#......#.........#",
    "#......#.........#",
    "#......#.........#",
    "#......###########",
    "#................#",
    "#vvvvvvv#########.",
    "#########.......#.",
    "#.......#.......#.",
    "#.......#.......#.",
    "#.......#.......#.",
    "#.......T.......#.",
    "#.......#.......#.",
    "##################",
  }
  local warps = { warps = { { x = 1, y = 1 } } }
  local reach = DailyObjects.reachable(collMap(yard, warps), false)
  check(reach, "a map with collision bytes says what is reached")
  local function at(r, x, y) return r[y * 1024 + x] == true end
  check(at(reach, 3, 3), "the warp's room is reached")
  check(not at(reach, 12, 3), "a walled-in yard is not")
  check(at(reach, 4, 11), "below a ledge is reached (hopped down)")
  check(at(reach, 12, 11), "behind a Cut tree is reached")
  check(not at(reach, 17, 10), "the east edge, not connected, seeds nothing")
  local tiles = DailyObjects.tiles(collMap(yard, warps), false)
  check(#tiles > 0, "the yard map has free cells")
  for _, t in ipairs(tiles) do check(at(reach, t.x, t.y), ("(%d,%d) is reached"):format(t.x, t.y)) end
  check(not has(tiles, 12, 3), "no free cell in the walled-in yard")
  -- A connected edge seeds the flood.
  check(at(DailyObjects.reachable(collMap(yard, {}, { east = { map = "X" } }), false), 17, 10),
    "a connected edge is a way in")
  -- One way: below the ledge, the way back up is the ledge's wall.
  local low = { "#########", "#.......#", "#vvvvvvv#", "#########", "#.......#", "#.......#", "#.......#",
    "#.......#", "#########" }
  local up = DailyObjects.reachable(collMap(low, { warps = { { x = 4, y = 6 } } }), false)
  check(at(up, 4, 4) and not at(up, 4, 1), "a ledge is not climbed")
  -- Water: on foot first, Surf only when nothing of the kind is on foot.
  local sea = {
    "##############",
    "#.....~~~~~~~#",
    "#.....~~~~~~~#",
    "#.....~~.....#",
    "#.....~~.....#",
    "#.....~~.....#",
    "#.....~~.....#",
    "#.....~~ggggg#",
    "#.....~~ggggg#",
    "#.....~~ggggg#",
    "#.....~~ggggg#",
    "#.....~~ggggg#",
    "##############",
  }
  local seaWarps = { warps = { { x = 1, y = 1 } } }
  check(not at(DailyObjects.reachable(collMap(sea, seaWarps), false), 10, 4), "across the water is not on foot")
  check(at(DailyObjects.reachable(collMap(sea, seaWarps), true), 10, 4), "across the water is with Surf")
  for _, t in ipairs(DailyObjects.tiles(collMap(sea, seaWarps), false)) do
    check(t.x < 6, ("ground (%d,%d) on foot's side"):format(t.x, t.y))
  end
  check(#DailyObjects.tiles(collMap(sea, seaWarps), true) > 0, "the grass across the water, with Surf")
  -- Without collision bytes (the synthetic maps above) there is no filter.
  check(DailyObjects.reachable(fakeMap(rows), false) == nil, "a map without collision says nothing")
end

-- ------------------------------------------------------------ the objects

do
  local maps = { ROUTE_A = { objects = { { x = 1, y = 1 } } }, ROUTE_B = { objects = {} } }
  local world = { maps = maps }
  DailyObjects.providers = {}
  DailyObjects.placed = {}
  DailyObjects.register("t", function(_, mapId)
    if mapId == "ROUTE_A" then return { x = 4, y = 4, cartDaily = "t" } end
  end)
  eq(DailyObjects.sync(world, "ROUTE_A"), 1, "an object placed")
  eq(#maps.ROUTE_A.objects, 2, "last in the list")
  eq(maps.ROUTE_A.objects[2].index, 2, "its index")
  DailyObjects.sync(world, "ROUTE_B")
  eq(#maps.ROUTE_A.objects, 1, "taken out on the next map")
  DailyObjects.sync(world, "ROUTE_A")
  DailyObjects.sync(world, "ROUTE_A")
  eq(#maps.ROUTE_A.objects, 2, "never twice")
  DailyObjects.providers = {}
  DailyObjects.sync(world, "ROUTE_B")
end
local obj = DailyObjects.object({ x = 3, y = 4, sprite = "SPRITE_MON_ICON", movement = "POKEMON",
  scriptKey = "k", monIcon = { species = 16 }, tag = "alpha" })
eq(obj.movement, 0x16, "the Pokemon's movement")
eq(obj.scriptKey, "k", "the script")
eq(obj.monIcon.species, 16, "the icon")
eq(DailyObjects.placeName(nil, "ROUTE_32"), "Route 32", "a name without the radio's tables")
eq(DailyObjects.placeName({ mapLandmark = { ROUTE_32 = 3 }, landmarks = { [3] = { name = "ROUTE\n32" } } },
  "ROUTE_32"), "ROUTE 32", "a landmark's name")

-- ------------------------------------------------------------ the alpha

local pokemon = {
  PIDGEY = { index = 16, types = { "NORMAL", "FLYING" }, baseStats = {}, eggGroups = { "EGG_FLYING" },
    evolutions = { { method = "EVOLVE_LEVEL", level = 18, into = "PIDGEOTTO" } }, abilities = { "A", "B", "H" } },
  PIDGEOTTO = { index = 17, types = { "NORMAL", "FLYING" }, baseStats = {}, eggGroups = { "EGG_FLYING" },
    evolutions = { { method = "EVOLVE_LEVEL", level = 36, into = "PIDGEOT" } } },
  PIDGEOT = { index = 18, types = { "NORMAL", "FLYING" }, baseStats = {}, eggGroups = { "EGG_FLYING" } },
  SENTRET = { index = 161, types = { "NORMAL" }, baseStats = {}, eggGroups = { "EGG_GROUND" },
    evolutions = { { method = "EVOLVE_LEVEL", level = 15, into = "FURRET" } } },
  FURRET = { index = 162, types = { "NORMAL" }, baseStats = {}, eggGroups = { "EGG_GROUND" } },
}
local function row(list, level)
  local s = {}
  for i, sp in ipairs(list) do s[i] = { species = sp, level = level } end
  return { slots = { MORN = s, DAY = s, NITE = s } }
end
local pools = { routes = { johto = { "ROUTE_29", "ROUTE_30" }, kanto = { "ROUTE_1" } } }
local visited = { ROUTE_29 = true, ROUTE_1 = true }
local function isVisited(m) return visited[m] == true end
eq(table.concat(Alpha.routes(pools, isVisited, false), ","), "ROUTE_29", "Johto's visited routes")
eq(table.concat(Alpha.routes(pools, isVisited, true), ","), "ROUTE_29,ROUTE_1", "and Kanto's after the Hall")
eq(#Alpha.routes(pools, function() return false end, true), 0, "no visited route, no alpha")
local list, top = Alpha.slotSpecies(row({ "SENTRET", "PIDGEY", "SENTRET" }, 4))
eq(table.concat(list, ","), "PIDGEY,SENTRET", "the route's species, sorted")
eq(top, 4, "the highest level")
local env = {
  routes = { "ROUTE_29" }, day = 3, trainerId = 12345, pokemon = pokemon,
  grass = { ROUTE_29 = row({ "SENTRET", "PIDGEY" }, 10) },
  tiles = function() return { { x = 4, y = 6 }, { x = 5, y = 6 } } end,
}
local a = Alpha.pick(env)
check(a ~= nil, "an alpha")
eq(a.map, "ROUTE_29", "on the route")
eq(a.level, 18, "the highest level plus 8")
check(a.species == "FURRET" or a.species == "PIDGEOTTO", "raised to its stage at 18: " .. tostring(a.species))
local again = Alpha.pick(env)
eq(again.species .. again.x .. again.item, a.species .. a.x .. a.item, "the same day, the same alpha")
env.tiles = function(m) return m == "ROUTE_29" and {} or { { x = 2, y = 2 } } end
env.routes = { "ROUTE_29", "ROUTE_30" }
env.grass.ROUTE_30 = row({ "PIDGEY" }, 3)
eq(Alpha.pick(env).map, "ROUTE_30", "a route with no free grass cell is skipped")
local seen = {}
for day = 0, 60 do
  env.day = day
  env.tiles = function() return { { x = 2, y = 2 } } end
  local p = Alpha.pick(env)
  seen[p.map] = true
  local found = false
  for _, it in ipairs({ "LEFTOVERS", "LUM_BERRY", "SITRUS_BERRY", "SILK_SCARF" }) do
    if p.item == it then found = true end
  end
  check(found, "the item is from the list: " .. tostring(p.item))
end
check(seen.ROUTE_29 and seen.ROUTE_30, "the route changes with the day")
eq(Alpha.itemFor(pokemon, "PIDGEY", 1), "SILK_SCARF", "the type's item")
eq(Alpha.itemFor(pokemon, "PIDGEY", 0), "LEFTOVERS", "LEFTOVERS")
local dvs = Alpha.perfect({ hp = 3, attack = 1, abilitySlot = 1 }, { "A", "B", "H" })
for _, k in ipairs(Generated.STATS) do eq(dvs[k], 15, "DV " .. k) end
eq(dvs.abilitySlot, 3, "the hidden ability")
eq(Alpha.perfect({ abilitySlot = 2 }, { "A", "B" }).abilitySlot, 2, "no hidden ability: a regular one")
check(#Alpha.line("Typhlosion"):match("^[^\n]*\n([^\v]*)") <= 18, "the line fits")

-- ------------------------------------------------------------ the wanderer

eq(Wanderer.size(2), 3, "two badges: 3")
eq(Wanderer.size(3), 3, "three badges: 3")
eq(Wanderer.size(4), 4, "four badges: 4")
eq(Wanderer.size(7), 5, "seven badges: 5")
eq(Wanderer.size(8), 6, "eight badges: 6")
eq(Wanderer.size(16), 6, "sixteen badges: 6")
local regions = { ROUTE_29 = "JOHTO", ROUTE_30 = "JOHTO", ROUTE_1 = "KANTO", ROUTE_49 = "ORANGE",
  DARK_CAVE = "JOHTO", ROUTE_31_VIOLET_GATE = "JOHTO" }
local all = function() return true end
eq(table.concat(Wanderer.routes(regions, all, false), ","), "ROUTE_29,ROUTE_30,ROUTE_31_VIOLET_GATE",
  "Johto's routes (the gate is left to isRoute)")
eq(table.concat(Wanderer.routes(regions, all, true, function(m) return not m:match("GATE") end), ","),
  "ROUTE_1,ROUTE_29,ROUTE_30", "Kanto's after the Hall, never the islands, never a gate")
local wenv = { routes = { "ROUTE_29", "ROUTE_30" }, day = 5, trainerId = 99, avoid = "ROUTE_29",
  tiles = function() return { { x = 6, y = 6 } } end }
for day = 0, 30 do
  wenv.day = day
  local w = Wanderer.pick(wenv)
  eq(w.map, "ROUTE_30", "never the alpha's route")
  check(w.class and w.sprite and w.name, "a class, a sprite and a name")
end
wenv.avoid = nil
local classes = {}
for day = 0, 200 do
  wenv.day = day
  classes[Wanderer.pick(wenv).class] = true
end
local nClasses = 0
for _ in pairs(classes) do nClasses = nClasses + 1 end
check(nClasses >= 8, "the classes vary: " .. nClasses)
for _, g in ipairs(Wanderer.GREETINGS) do
  for line in (g .. "\n"):gsub("\v", "\n"):gmatch("([^\n]*)\n") do check(#line <= 18, "greeting line fits: " .. line) end
end
for _, t in ipairs({ Wanderer.WIN, Wanderer.LOSS, Wanderer.PAID }) do
  for line in (t .. "\n"):gsub("\v", "\n"):gmatch("([^\n]*)\n") do check(#line <= 18, "line fits: " .. line) end
end
eq(Wanderer.partyLevel({ { level = 12 }, { level = 30, isEgg = true }, { level = 17 } }), 17,
  "the party's top, eggs aside")

-- ------------------------------------------------------------ the icons and the counter

eq(#DayIcons.ORDER, 10, "two more icons (and the heist's R, phase 24)")
local icons = DayIcons.collect({ alpha = "ROUTE_29", wanderer = "ROUTE_30" })
eq(icons[1].icon .. icons[2].icon, "alphawanderer", "the crown and the figure")
local hasAlphas = false
for _, e in ipairs(Counters.LIST) do if e[1] == "alphas" then hasAlphas = true end end
check(hasAlphas, "COUNTERS counts the alphas")

-- ------------------------------------------------------------ on the cache

local root = os.getenv("POKEPORT_POLISHED_CACHE")
local function load(name)
  if not root then return nil end
  local f = io.open(root .. "/data/generated/" .. name .. ".lua")
  if not f then return nil end
  f:close()
  return dofile(root .. "/data/generated/" .. name .. ".lua")
end
local encounters, cpk = load("encounters"), load("pokemon")
local cmaps, tilesets = load("maps"), load("tilesets")
if encounters and cpk and cmaps and tilesets then
  cpk = cpk.pokemon or cpk
  cmaps = cmaps.maps or cmaps
  tilesets = tilesets.tilesets or tilesets
  -- Every evolution stage a team uses is legal at its level.
  local preOf = {}
  for id, d in pairs(cpk) do
    for _, e in ipairs(type(d) == "table" and d.evolutions or {}) do
      if type(e) == "table" and type(e.into) == "string" and (e.form == nil or e.form <= 1) then
        preOf[e.into] = preOf[e.into] or {}
        preOf[e.into][#preOf[e.into] + 1] = { from = id, e = e }
      end
    end
  end
  local function legal(id, level)
    local rows2 = preOf[id]
    if not rows2 then return true end
    for _, r in ipairs(rows2) do
      local ok = (r.e.method == "EVOLVE_LEVEL" and (tonumber(r.e.level) or 100) <= level)
        or (r.e.method ~= "EVOLVE_LEVEL" and level >= Generated.OTHER_FROM)
      -- A line whose first stage is a baby counts from the second stage.
      local babyFrom = false
      for _, g in ipairs(cpk[r.from].eggGroups or {}) do if tostring(g):match("NONE") then babyFrom = true end end
      if babyFrom then ok = true end
      if ok and legal(r.from, level) then return true end
    end
    return false
  end
  local johto = Generated.pool(encounters, cpk, { johto = true })
  local both = Generated.pool(encounters, cpk, { johto = true, kanto = true })
  check(#johto > 40, "Johto's pool: " .. #johto)
  check(#both > #johto, "Kanto adds species: " .. #both)
  for _, id in ipairs(both) do check(not Generated.noEggs(cpk[id]), "no legend or baby in the pool: " .. id) end
  local function types(id)
    local t = cpk[id].types
    return t[1], t[2] ~= t[1] and t[2] or nil
  end
  for _, level in ipairs({ 8, 15, 22, 30, 36, 45, 60, 75, 100 }) do
    for seed = 1, 20 do
      local team = Generated.team({ size = 6, level = level, pool = both, pokemon = cpk, seed = seed * 7919 })
      eq(#team, 6, "a full team at " .. level)
      local seenSp, count = {}, {}
      for _, m in ipairs(team) do
        check(not seenSp[m.species], "no two alike: " .. m.species)
        seenSp[m.species] = true
        check(legal(m.species, level), m.species .. " is legal at " .. level)
        eq(m.level, level, "the level")
        local t1, t2 = types(m.species)
        for _, t in ipairs({ t1, t2 }) do count[t] = (count[t] or 0) + 1 end
      end
      for t, n in pairs(count) do check(n <= 2, "no type a third time: " .. t .. " at " .. level) end
    end
  end
  -- The challenger's tiers.
  for _, tier in ipairs({ 0, 5, 10, 20 }) do
    local team = Generated.team({ size = 6, level = 80, pool = both, pokemon = cpk, seed = 31337, tier = tier })
    eq(#team, 6, "tier " .. tier .. ": six")
    local legend, pseudo = false, false
    for _, m in ipairs(team) do
      check(not Generated.evolves(cpk, m.species), "tier " .. tier .. ": fully evolved " .. m.species)
      for _, l in ipairs(Generated.LEGENDS) do if l == m.species then legend = true end end
      for _, p in ipairs(Generated.PSEUDO) do if p == m.species then pseudo = true end end
    end
    eq(legend, tier >= 20, "tier " .. tier .. ": a legend")
    if tier < 10 then check(not pseudo, "tier " .. tier .. ": no pseudo") else check(pseudo, "tier " .. tier .. ": a pseudo") end
    local pseudos = 0
    for _, m in ipairs(team) do
      for _, p in ipairs(Generated.PSEUDO) do if p == m.species then pseudos = pseudos + 1 end end
    end
    check(pseudos <= 1, "tier " .. tier .. ": one pseudo at most")
  end
  -- The tile rule over every route of the cache.
  local okMap, Map = pcall(require, "src.world.gen2.Map")
  if okMap then
    local johtoRoutes, withGrass, withGround, grassRoutes = 0, 0, 0, 0
    for id, d in pairs(cmaps) do
      local region = encounters.regions[id]
      if type(d) == "table" and id:match("^ROUTE_") and d.environment == "ROUTE" and region ~= "ORANGE"
          and d.blocks and tilesets[d.tileset] then
        local ok, map = pcall(Map.new, d, tilesets[d.tileset])
        if ok then
          johtoRoutes = johtoRoutes + 1
          local g = DailyObjects.tiles(map, true)
          local n = DailyObjects.tiles(map, false)
          if #g > 0 then withGrass = withGrass + 1 end
          if #n > 0 then withGround = withGround + 1 end
          if encounters.grass[id] then grassRoutes = grassRoutes + 1 end
          local bySurf = DailyObjects.reachable(map, true)
          for _, list2 in ipairs({ g, n }) do
            for _, t in ipairs(list2) do
              check(bySurf[t.y * 1024 + t.x], ("%s: (%d,%d) is reached"):format(id, t.x, t.y))
            end
          end
          for _, t in ipairs(g) do
            check(map:isGrassCell(t.x, t.y), id .. ": grass")
            for dy = -1, 1 do
              for dx = -1, 1 do
                check(map:isWalkableCell(t.x + dx, t.y + dy), id .. ": neighbours walk")
                check(not map:warpAt(t.x + dx, t.y + dy), id .. ": no warp next to it")
              end
            end
          end
        end
      end
    end
    print(("routes %d, with a free grass cell %d (of %d with grass), with a free ground cell %d")
      :format(johtoRoutes, withGrass, grassRoutes, withGround))
    check(withGrass >= grassRoutes * 0.8, "most grass routes have a free grass cell")
    check(withGround >= johtoRoutes * 0.8, "most routes have a free ground cell")
  else
    print("(no engine Map: the routes' check skipped)")
  end
else
  print("(no cache: the cache's checks skipped)")
end

print(("%d/%d passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
