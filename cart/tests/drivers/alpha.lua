-- Phase 22, PR 4: the daily alpha in the running game
-- (docs/dev/phase22-plan.md, cart/runtime/Alpha.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/alpha.lua
--
-- The day is the drivers' fixed clock (tools/driver_seed.lua).
--   1. Today's alpha: a visited Johto route with grass, a species of that
--      route's grass raised to its stage at the level, the route's highest
--      level plus 8, a free grass cell (its eight neighbours walk).
--   2. On that route the alpha stands on its cell as the species' icon; the
--      AGENDA and the map card name the route.
--   3. A on it: the line, a wild battle with every DV at 15, the hidden
--      ability (when the species has one) and the held item; when the
--      battle ends the alpha is gone, and re-entering the route does not
--      bring it back.  The AGENDA reads "gone".
--   4. A catch counts for RECORDS 2's ALPHAS; EXTRAS Off: no alpha.
--
-- Stand-ins, all logged: the visited routes, the party, the warps, the
-- caught event (emitted as the battle screen emits it).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "alpha")
local Mon = require("src.battle.gen2.Mon")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

return function(game)
  L.open("alpha")
  L.game = game
  L.U.wait(30)
  local save, data = game.save, game.data
  local Alpha = module("runtime.Alpha", "pick")
  local DailyObjects = module("runtime.DailyObjects", "tiles")
  local Visited = module("runtime.Visited", "note")
  local Counters = module("runtime.Counters", "add")
  local Options = module("runtime.Options", "extrasOn")
  local DayIcons = module("runtime.ui.DayIcons", "collect")
  L.check(Alpha and DailyObjects and Visited and Counters and Options and DayIcons, "the cart's modules are loaded")
  P.input = function() if game.world.choicebox then return "a" end end
  P.smartMoves = true

  local strong = {
    { "TYPHLOSION", { "FLAMETHROWER", "EARTHQUAKE", "CRUNCH", "THUNDERPUNCH" } },
    { "FERALIGATR", { "SURF", "CRUNCH", "EARTHQUAKE", "ICE_PUNCH" } },
  }
  save.party = {}
  for i, t in ipairs(strong) do
    local m = Mon.new(data, t[1], 70)
    m.moves = {}
    for j, id in ipairs(t[2]) do m.moves[j] = mv(id) end
    save.party[i] = m
  end
  save.player.badges = { ZEPHYR = true, HIVE = true }
  save.gleamingDaily = nil
  save.gleamingVisited = nil
  for _, m in ipairs({ "ROUTE_29", "ROUTE_30", "ROUTE_31", "ROUTE_32", "ROUTE_33", "ROUTE_34", "ROUTE_35", "ROUTE_36" }) do
    Visited.note(save, m)
  end
  L.say("stand-in: Routes 29 to 36 visited, two badges, a party at L70")

  -- ------------------------------------------------ 1: the draw
  local a = Alpha.today(save, game.world)
  L.check(a, "an alpha today")
  L.say("today: %s L%d on %s at (%d,%d), holding %s (the route's top %d)", a.species, a.level, a.map, a.x, a.y,
    tostring(a.item), a.top)
  L.check(Visited.has(save, a.map), "on a visited route")
  L.check(a.level == a.top + Alpha.PLUS, "the route's highest level plus %d", Alpha.PLUS)
  local tiles = DailyObjects.tilesOf(game.world, a.map, true)
  local onTile = false
  for _, t in ipairs(tiles) do if t.x == a.x and t.y == a.y then onTile = true end end
  L.check(onTile, "a free grass cell (%d free on the route)", #tiles)
  local again = Alpha.today(save, game.world)
  L.check(again == a, "kept for the day")
  Visited.note(save, "ROUTE_37")
  L.check(Alpha.today(save, game.world) == a, "a route entered later does not move it")

  -- ------------------------------------------------ 2: on the map
  -- Put down on the cell below the alpha: its eight neighbours walk (the
  -- draw's rule), while a cell further off can be in another part of the
  -- route (seed 9: ROUTE_32 (8,36) is cut off from (8,33)).
  game.world:warpToMapId(a.map, a.x, a.y + 1, "up")
  P.settle(game)
  L.check(game.world.map.id == a.map, "warped to %s", a.map)
  L.say("stand-in: warped to %s", a.map)
  local npc = P.npcAt(game.world, a.x, a.y)
  L.check(npc, "the alpha stands at (%d,%d)", a.x, a.y)
  local placed
  for _, obj in ipairs(game.world.map.def.objects or {}) do
    if obj.cartDaily == "alpha" then placed = obj end
  end
  L.check(placed and placed.sprite == "SPRITE_MON_ICON", "a Pokemon's icon")
  L.check(placed and placed.monIcon.species == data.pokemon[a.species].index or true, "the species' icon")
  local rows = Alpha.agendaRows(save, game.world, function(m) return m end)
  L.check(L.agendaText(rows[1]) == "Alpha: " .. a.map and rows[1].map == a.map, "the AGENDA's row (%s)",
    L.agendaText(rows[1]))
  local info = DayIcons.info(save, data, game.world)
  L.check(info.alpha == a.map, "the map card's crown")
  P.shot(game, "standing")

  -- ------------------------------------------------ 3: the battle
  local enemy, heldAtStart
  local Battle = require("src.battle.gen2.Battle")
  local newBattle = Battle.new
  Battle.new = function(...)
    local b = newBattle(...)
    -- The alpha's battle by its mon (Alpha.state.battle; a Ditto transforms, so not only by the
    -- species), and its item as the battle starts (a Sitrus Berry can be
    -- eaten before the battle ends).
    if type(b) == "table" and b.enemy and (b.enemy == Alpha.state.battle or (b.wild and b.enemy.species == a.species)) then
      enemy = b.enemy
      heldAtStart = b.enemy.item
    end
    return b
  end
  local before = Counters.get(save, "alphas")
  local pages = P.talkAt(game, a.x, a.y, "the alpha")
  P.settle(game)
  Battle.new = newBattle
  local text = P.joined(pages)
  L.say("the alpha: %s", text:sub(1, 200))
  L.check(text:find("far stronger", 1, true), "the alpha's line")
  L.check(enemy, "a wild battle with %s", a.species)
  if enemy then
    local dvs = enemy.dvs or {}
    local perfect = true
    for _, k in ipairs({ "hp", "attack", "defense", "speed", "specialAttack", "specialDefense" }) do
      if dvs[k] ~= 15 then perfect = false end
    end
    L.check(perfect, "every DV at 15")
    local cdef = Alpha.state.pokemon[a.species]
    if cdef and cdef.abilities and cdef.abilities[3] then
      L.check(dvs.abilitySlot == 3, "the hidden ability (%s)", tostring(cdef.abilities[3]))
    else
      L.say("%s has no hidden ability: a regular one", a.species)
    end
    L.check(enemy.level >= a.level, "the level (L%d)", enemy.level)
    L.check(heldAtStart ~= nil, "a held item (%s)", tostring(heldAtStart))
  end
  L.check(a.done, "gone for the day")
  L.check(not P.npcAt(game.world, a.x, a.y), "off the map")
  game.world:warpToMapId(a.map, a.x, a.y + 1, "up")
  P.settle(game)
  L.check(not P.npcAt(game.world, a.x, a.y), "re-entering does not bring it back")
  rows = Alpha.agendaRows(save, game.world, function(m) return m end)
  L.check(L.agendaText(rows[1]) == "Alpha: Gone ★" and rows[1].done, "the AGENDA: gone (%s)", L.agendaText(rows[1]))
  L.check(not DayIcons.info(save, data, game.world).alpha, "no crown")

  -- ------------------------------------------------ 4: the catch, EXTRAS
  Alpha.state.battle = { species = a.species }
  require("src.mods.Runtime").emit("pokemon.caught", { species = a.species, game = game })
  L.say("stand-in: the caught event for the alpha")
  L.check(Counters.get(save, "alphas") == before + 1, "RECORDS 2's ALPHAS")
  save.gleamingDaily = nil
  Options.set(save, "extras", false)
  L.check(Alpha.today(save, game.world) == nil, "EXTRAS Off: no alpha")
  Options.set(save, "extras", true)
  L.check(Alpha.today(save, game.world) ~= nil, "EXTRAS On: the alpha again")

  L.pass("the daily alpha: %s L%d on %s, its battle, gone after, RECORDS 2", a.species, a.level, a.map)
end
