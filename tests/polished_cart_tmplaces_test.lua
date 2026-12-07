-- The new TMs' places in the world (cart/runtime/TmPlaces.lua,
-- docs/dev/tutor-sprite-and-places-plan.md, PR 2): one place each, the
-- balls and the givers put on hand-made maps once, their scripts and lines,
-- the fangs on the 5F counter, the flags apart from the cart's others, and
-- (with POKEPORT_POLISHED_CACHE set) every ball and giver on a free floor
-- cell of the real map.
--   luajit tests/polished_cart_tmplaces_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart TM places")
local check, eq = S.check, S.eq

local P = require("cart.runtime.TmPlaces")
local Teachables = require("cart.runtime.Teachables")
local TmSources = require("cart.runtime.TmSources")
local Items = require("cart.runtime.Items")

-- ------------------------------------------------------------ one place each
local new = {}
for _, m in ipairs(Teachables.machines()) do new[m.id] = 0 end
local rows = P.sources()
eq(#rows, 12, "twelve places")
for _, r in ipairs(rows) do
  check(new[r.id] ~= nil, r.id .. " is one of the new TMs")
  new[r.id] = (new[r.id] or 0) + 1
end
for id, n in pairs(new) do eq(n, 1, id .. " has one place") end
local kinds = {}
for _, r in ipairs(rows) do kinds[r.kind] = (kinds[r.kind] or 0) + 1 end
eq(kinds.Ball, 6, "six balls")
eq(kinds.Gift, 3, "three gifts")
eq(kinds.Shop, 3, "three shop rows")

-- The flags: distinct, kept by the save, apart from the cart's others.
local used = {}
for i = 4000, 4011 do used[i] = "orange gyms" end
for i = 4100, 4103 do used[i] = "rogue" end
for i = 4110, 4111 do used[i] = "annex" end
local flags = {}
for i = 1, #P.BALLS do flags[#flags + 1] = P.ballFlag(i) end
for i = 1, #P.GIFTS do flags[#flags + 1] = P.giftFlag(i) end
local seen = {}
for _, f in ipairs(flags) do
  check(not seen[f], "flag " .. f .. " used once")
  check(not used[f], "flag " .. f .. " not " .. tostring(used[f]) .. "'s")
  check(f < require("cart.runtime.Boot").EVENT_BYTES * 8, "flag " .. f .. " kept by the save")
  seen[f] = true
end

-- ------------------------------------------------------------ hand-made maps
local template = { typeId = 1, type = "OBJECTTYPE_ITEMBALL", sight = 10, quantity = 0, item = 38,
  sprite = "SPRITE_BALL_CUT_FRUIT", spriteId = 180, palette = "PAL_OW_YELLOW", paletteId = 8, movement = 6,
  eventFlag = 1524, x = 5, y = 22, index = 3 }
local maps = { UNION_CAVE_B1F_NORTH = { objects = { template } } }
for _, b in ipairs(P.BALLS) do maps[b.map] = maps[b.map] or { objects = {} } end
for _, g in ipairs(P.GIFTS) do maps[g.map] = maps[g.map] or { objects = {} } end
local scripts, text = {}, {}
local sprites = { SPRITE_GENTLEMAN = { index = 30, palette = "PAL_OW_RED", paletteId = 0 } }
eq(P.install(maps, scripts, text, sprites), 9, "six balls and three givers go in")
eq(P.install(maps, scripts, text, sprites), 0, "once")
for i, b in ipairs(P.BALLS) do
  local found
  for _, o in ipairs(maps[b.map].objects) do if o.cartMachine == b.tm then found = o end end
  check(found, b.tm .. " stands on " .. b.map)
  if found then
    eq(found.x, b.x, b.tm .. " x")
    eq(found.y, b.y, b.tm .. " y")
    eq(found.typeId, 1, b.tm .. " is an item ball")
    eq(found.sprite, template.sprite, b.tm .. " looks like Polished's TM balls")
    eq(found.palette, template.palette, b.tm .. " in their palette")
    eq(found.eventFlag, P.ballFlag(i), b.tm .. " hides by its own flag")
    eq(found.item, nil, b.tm .. " carries no Polished item number")
  end
end
eq(template.cartMachine, nil, "the template is copied, not changed")
for i, g in ipairs(P.GIFTS) do
  local found
  for _, o in ipairs(maps[g.map].objects) do if o.cartTmGiver == g.who then found = o end end
  check(found, g.who .. " stands on " .. g.map)
  if found then
    eq(found.scriptKey, P.key(g), g.who .. "'s script")
    eq(found.eventFlag, g.hiddenBy, g.who .. " hidden by " .. tostring(g.hiddenBy))
  end
  local list = scripts[P.key(g)]
  check(list, g.who .. "'s script is in")
  local give, setsFlag
  for _, row in ipairs(list or {}) do
    if row.op == P.GIVE_OP then give = row end
    if row.op == "checkevent" and row.event == P.giftFlag(i) then setsFlag = true end
  end
  check(give and give.tm == g.tm and give.flag == P.giftFlag(i), g.who .. " gives " .. g.tm .. " once")
  check(setsFlag, g.who .. " checks the gift's flag first")
  check(scripts[P.key(g, "after")], g.who .. ": the line after")
  for part in pairs(P.TEXT[g.who]) do
    local line = text[P.key(g, part)]
    check(line and line:find("{DONE}$"), g.who .. " " .. part .. " line")
    for box in (line or ""):gsub("{DONE}$", ""):gmatch("[^\f]+") do
      for l in box:gmatch("[^\n\v]+") do
        check(#l:gsub("[\128-\191]", "") <= 18, ("%s %s: %q fits 18 columns"):format(g.who, part, l))
      end
    end
  end
  if g.needs then
    local waits
    for _, row in ipairs(list or {}) do
      if row.op == "checkevent" and row.event == g.needs then waits = true end
    end
    check(waits, g.who .. " waits for event " .. g.needs)
    check(scripts[P.key(g, "before")], g.who .. ": the line before")
  end
end

-- No template: an object of the cart's own.
local bare = P.ball(nil, { tm = "TM_MUD_SHOT", x = 1, y = 2 }, 1, 4120, {})
eq(bare.typeId, 1, "a ball with no template is an item ball")
eq(bare.sight, 10, "a TM ball")

-- ------------------------------------------------------------ the shop
local list = { "TM_PROTECT", "TM_REFLECT" }
eq(P.addShopRows(list, Items.engineId), 3, "the three fangs added")
eq(P.addShopRows(list, Items.engineId), 0, "once")
eq(list[3], "TM_FIRE_FANG", "after the ROM's rows")
local items = { TM_FIRE_FANG = { price = 0 }, TM_ICE_FANG = { price = 0 }, TM_THUNDER_FANG = { price = 0 } }
P.price(items)
eq(items.TM_ICE_FANG.price, 10000, "the fangs cost ¥10,000")

-- ------------------------------------------------------------ the balls placed
local numbering = { regular = {}, key = {}, machine = {} }
local index = { TM_SNARL = 400 }
local placed = { ILEX_FOREST = { objects = { { typeId = 1, cartMachine = "TM_SNARL", sight = 10, quantity = 0 } } } }
local counts = Items.placeOnMaps(placed, function(id) return index[id] end, numbering,
  function() return "TM78 Snarl" end)
eq(counts.balls, 1, "the cart's ball is placed")
eq(placed.ILEX_FOREST.objects[1].itemball.item, 400, "by the TM's engine index")
eq(Items.machineBalls[400], "TM78 Snarl", "with the ball's line")

-- ------------------------------------------------------------ the sources
local srcMaps = { ILEX_FOREST = { landmark = 0x10 }, GOLDENROD_DEPT_STORE_5F = { landmark = 0x0d } }
local src = TmSources.build({ maps = srcMaps,
  scripts = {}, numbering = numbering, places = P.sources() })
for _, m in ipairs(Teachables.machines()) do
  check(TmSources.covered(src, m.id), m.id .. " has a world source")
end
eq(TmSources.line(TmSources.best(src, "TM_FIRE_FANG")), "Goldenrod Dept. Store 5F - Shop ¥10,000", "the fang's line")
eq(TmSources.best(src, "TM_SNARL").place, "Ilex Forest", "Snarl in Ilex Forest")

-- ------------------------------------------------------------ the real maps
local root = os.getenv("POKEPORT_POLISHED_CACHE")
local reach
if root and root ~= "" then
  local function load(name) return dofile(root .. "/data/generated/" .. name .. ".lua") end
  local realMaps, tilesets = load("maps"), load("tilesets")
  local Map = require("src.world.gen2.Map")
  local STEPS = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }
  local EDGES = { north = true, south = true, west = true, east = true }
  function reach(map, def)
    local walked, queue, qi = {}, {}, 1
    local function seed(x, y)
      local k = y * 1024 + x
      if not walked[k] then
        walked[k] = true
        queue[#queue + 1] = { x, y }
      end
    end
    for _, w in ipairs(def.warps or {}) do seed(w.x, w.y) end
    local w, h = map.widthCells, map.heightCells
    for edge in pairs(EDGES) do
      if map:connection(edge) then
        for i = 0, (edge == "north" or edge == "south") and w - 1 or h - 1 do
          local x = (edge == "west" and 0) or (edge == "east" and w - 1) or i
          local y = (edge == "north" and 0) or (edge == "south" and h - 1) or i
          if map:isWalkableCell(x, y) then seed(x, y) end
        end
      end
    end
    while queue[qi] do
      local c = queue[qi]
      qi = qi + 1
      for dir, d in pairs(STEPS) do
        local nx, ny = c[1] + d[1], c[2] + d[2]
        local k = ny * 1024 + nx
        if not walked[k] and map:inBounds(nx, ny) and map:isWalkableCell(nx, ny)
            and map:stepPermitted(c[1], c[2], dir) then
          walked[k] = true
          queue[#queue + 1] = { nx, ny }
        end
      end
    end
    return walked
  end
  local function free(mapId, x, y, what)
    local def = realMaps[mapId]
    check(def, what .. ": " .. mapId .. " exists")
    if not def then return end
    local map = Map.new(def, tilesets[def.tileset])
    check(map:inBounds(x, y), ("%s: (%d,%d) inside %s"):format(what, x, y, mapId))
    eq(map:cellCollision(x, y), 0, ("%s: (%d,%d) on %s is floor"):format(what, x, y, mapId))
    for _, o in ipairs(def.objects or {}) do
      check(not (o.x == x and o.y == y), ("%s: nobody of Polished's at (%d,%d)"):format(what, x, y))
    end
    for _, w in ipairs(def.warps or {}) do
      check(not (w.x == x and w.y == y), ("%s: no warp at (%d,%d)"):format(what, x, y))
    end
    -- A neighbour the player walks to from the map's warps and connected
    -- edges (a cave's rock top is walkable collision nobody steps onto:
    -- Map:stepPermitted, as the heist driver's flood).
    local walked = reach(map, def)
    local stand = false
    for _, d in ipairs({ { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } }) do
      if walked[(y + d[2]) * 1024 + x + d[1]] then stand = true end
    end
    check(stand, ("%s: (%d,%d) on %s is walked to"):format(what, x, y, mapId))
  end
  for _, b in ipairs(P.BALLS) do free(b.map, b.x, b.y, b.tm) end
  for _, g in ipairs(P.GIFTS) do free(g.map, g.x, g.y, g.who) end
  check(realMaps[P.SHOP.map], "the shop's map exists")
  local marts = load("marts")
  eq(marts.lists[P.SHOP.mart + 1] and marts.lists[P.SHOP.mart + 1].id, P.SHOP.martName, "mart 9 is the 5F TM counter")
else
  print("tm places: the real maps' check skipped (no POKEPORT_POLISHED_CACHE)")
end

S.finish()
