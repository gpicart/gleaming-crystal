-- Phase 22, PR 4: the wandering trainer in the running game
-- (docs/dev/phase22-plan.md, cart/runtime/Wanderer.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/wanderer.lua
--
-- The day is the drivers' fixed clock (tools/driver_seed.lua).
--   1. With one badge, no wanderer; with four, one on a visited route that
--      is not the alpha's, on a free cell outside the grass.
--   2. On that route the trainer stands there; the AGENDA and the map card
--      name the route.
--   3. A: the greeting, a battle with a generated team of four at the
--      party's highest level (no two alike, no type three times); the win
--      pays the class's money and 3 BP; the trainer is gone for the day.
--   4. The next day another wanderer; a weak party loses: the white-out,
--      and the wanderer is gone all the same.
--   5. EXTRAS Off: no wanderer.
--
-- Stand-ins, all logged: the visited routes, the badges, the party, the
-- warps, the day moved.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "wanderer")
local Mon = require("src.battle.gen2.Mon")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end


-- The drivers check the fight's rules, not its odds: the generated teams
-- are strong (phase22.md) and the driver's own move choice is naive, so a
-- win is made sure by leaving the foe's Pokemon at 1 HP once their levels
-- and species are recorded.  Logged as a stand-in.
local function weaken(party)
  -- No item and only Splash too, as challenger.lua (phase 29's close).
  for _, m in ipairs(party or {}) do
    m.hp = math.min(m.hp or 1, 1)
    m.item = nil
    m.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  end
  L.say("stand-in: the foe's Pokemon at 1 HP, no item, only Splash (the win is made sure)")
end

-- Records what a scene does on the way out: SFX_WARP_FROM and a
-- teleport_from movement (DailyObjects.teleportOut).
local function warpProbe(world)
  local seen = { sfx = false, teleport = false }
  local warpId = world:sfxIdNamed("Sfx_WarpFrom", 20)
  local move, sfx = world.beginMovement, world.playSfx
  world.beginMovement = function(self, obj, bytes, done)
    for _, b in ipairs(bytes or {}) do if b == 0x4c then seen.teleport = true end end
    return move(self, obj, bytes, done)
  end
  world.playSfx = function(self, id, ...)
    if id == warpId then seen.sfx = true end
    return sfx(self, id, ...)
  end
  function seen.stop() world.beginMovement, world.playSfx = nil, nil end
  return seen
end

return function(game)
  L.open("wanderer")
  L.game = game
  L.U.wait(30)
  local save, data = game.save, game.data
  local Wanderer = module("runtime.Wanderer", "pick")
  local Alpha = module("runtime.Alpha", "pick")
  local DailyObjects = module("runtime.DailyObjects", "tiles")
  local Visited = module("runtime.Visited", "note")
  local Options = module("runtime.Options", "extrasOn")
  local DayIcons = module("runtime.ui.DayIcons", "collect")
  L.check(Wanderer and Alpha and DailyObjects and Visited and Options and DayIcons, "the cart's modules are loaded")
  P.input = function() if game.world.choicebox then return "a" end end
  P.smartMoves = true

  local function team(level)
    local list = {
      { "TYPHLOSION", { "FLAMETHROWER", "EARTHQUAKE", "CRUNCH", "THUNDERPUNCH" } },
      { "FERALIGATR", { "SURF", "CRUNCH", "EARTHQUAKE", "ICE_PUNCH" } },
      { "TYRANITAR", { "CRUNCH", "EARTHQUAKE", "STONE_EDGE", "FIRE_PUNCH" } },
      { "STARMIE", { "SURF", "THUNDERBOLT", "ICE_BEAM", "PSYCHIC_M" } },
      { "MACHAMP", { "CLOSE_COMBAT", "STONE_EDGE", "KNOCK_OFF", "BULLET_PUNCH" } },
      { "GENGAR", { "SHADOW_BALL", "SLUDGE_BOMB", "THUNDERBOLT", "FOCUS_BLAST" } },
    }
    local party = {}
    for i, t in ipairs(list) do
      local m = Mon.new(data, t[1], level)
      m.moves = {}
      for j, id in ipairs(t[2]) do m.moves[j] = mv(id) end
      party[i] = m
    end
    return party
  end
  save.gleamingDaily = nil
  save.gleamingVisited = nil
  for _, m in ipairs({ "ROUTE_29", "ROUTE_30", "ROUTE_31", "ROUTE_32", "ROUTE_33", "ROUTE_34", "ROUTE_35", "ROUTE_36" }) do
    Visited.note(save, m)
  end
  save.player.badges = { ZEPHYR = true }
  save.party = team(40)
  L.say("stand-in: Routes 29 to 36 visited, one badge, a party of six at L40")

  -- ------------------------------------------------ 1: the draw
  L.check(Wanderer.today(save, game.world) == nil, "one badge: no wanderer")
  save.player.badges = { ZEPHYR = true, HIVE = true, PLAIN = true, FOG = true }
  L.say("stand-in: four badges")
  local w = Wanderer.today(save, game.world)
  L.check(w, "a wanderer today")
  L.say("today: %s %s on %s at (%d,%d)", w.class, w.name, w.map, w.x, w.y)
  local a = Alpha.today(save, game.world)
  L.check(not a or a.map ~= w.map, "not on the alpha's route (%s)", a and a.map or "none")
  L.check(Visited.has(save, w.map), "a visited route")
  local onTile = false
  for _, t in ipairs(DailyObjects.tilesOf(game.world, w.map, false)) do
    if t.x == w.x and t.y == w.y then onTile = true end
  end
  L.check(onTile, "a free cell outside the grass")

  -- ------------------------------------------------ 2: on the map
  game.world:warpToMapId(w.map, w.x, w.y + 2, "up")
  P.settle(game)
  L.check(game.world.map.id == w.map, "warped to %s", w.map)
  L.say("stand-in: warped to %s", w.map)
  L.check(P.npcAt(game.world, w.x, w.y), "the wanderer stands at (%d,%d)", w.x, w.y)
  local rows = Wanderer.agendaRows(save, game.world, function(m) return m end)
  L.check(L.agendaText(rows[1]) == "Wanderer: " .. w.map and rows[1].map == w.map, "the AGENDA's row (%s)",
    L.agendaText(rows[1]))
  L.check(DayIcons.info(save, data, game.world).wanderer == w.map, "the map card's figure")
  P.shot(game, "standing")

  -- ------------------------------------------------ 3: the win
  local seen
  local Battle = require("src.battle.gen2.Battle")
  local newBattle = Battle.new
  Battle.new = function(...)
    local b = newBattle(...)
    if type(b) == "table" and b.trainer then
      seen = { classId = b.trainer.classId, party = {} }
      for _, m in ipairs(b.enemyParty or {}) do seen.party[#seen.party + 1] = { species = m.species, level = m.level, item = m.item, types = m.types } end
      weaken(b.enemyParty)
    end
    return b
  end
  local money, bp = save.player.money or 0, save.cartBattlePoints or 0
  local probe = warpProbe(game.world)
  local text = P.joined(P.talkAt(game, w.x, w.y, "the wanderer"))
  probe.stop()
  P.settle(game)
  L.say("the wanderer: %s", text:sub(1, 240))
  L.check(seen and seen.classId == w.class, "a battle with %s (%s)", w.class, seen and tostring(seen.classId) or "none")
  if seen then
    L.check(#seen.party == 4, "four Pokemon with four badges (%d)", #seen.party)
    local names, alike, typeCount = {}, false, {}
    for _, m in ipairs(seen.party) do
      names[#names + 1] = ("%s L%d %s"):format(m.species, m.level, tostring(m.item))
      if names[m.species] then alike = true end
      names[m.species] = true
      L.check(m.level == 40, "%s at the party's top (L%d)", m.species, m.level)
      local def = data.pokemon[m.species]
      local t1, t2 = def and def.types and def.types[1], def and def.types and def.types[2]
      for _, t in ipairs({ t1, t2 ~= t1 and t2 or nil }) do typeCount[t] = (typeCount[t] or 0) + 1 end
    end
    L.say("the team: %s", table.concat(names, ", "))
    L.check(not alike, "no two alike")
    for t, n in pairs(typeCount) do L.check(n <= 2, "no type three times (%s %d)", tostring(t), n) end
  end
  L.check((save.player.money or 0) > money, "the class's money (+%d)", (save.player.money or 0) - money)
  L.check((save.cartBattlePoints or 0) == bp + 3, "3 BP (%d)", (save.cartBattlePoints or 0) - bp)
  L.check(w.done, "fought today")
  L.check(not P.npcAt(game.world, w.x, w.y), "gone from the map")
  L.check(probe.sfx and probe.teleport, "warped out: sound %s, teleport_from %s",
    tostring(probe.sfx), tostring(probe.teleport))
  game.world:warpToMapId(w.map, w.x, w.y + 2, "up")
  P.settle(game)
  L.check(not P.npcAt(game.world, w.x, w.y), "and not back on re-entry")
  L.check(L.agendaText(Wanderer.agendaRows(save, game.world, tostring)[1]) == "Wanderer: Gone ★", "the AGENDA: gone")
  Battle.new = newBattle

  -- ------------------------------------------------ 4: the next day, a loss
  save.dailyReset = save.dailyReset or {}
  save.dailyReset.day = (save.dailyReset.day or 0) - 1
  save.dailyReset.remaining = 1
  game.world:checkTimeEvents()
  L.say("stand-in: the clock moved a day")
  L.check(save.gleamingDaily == nil or save.gleamingDaily.wanderer == nil, "the daily reset clears the draw")
  local real = DailyObjects.today
  DailyObjects.today = function() return real() + 1 end
  local w2 = Wanderer.today(save, game.world)
  L.check(w2 and not w2.done, "another wanderer (%s on %s)", w2 and w2.name or "none", w2 and w2.map or "-")
  local weak = Mon.new(data, "PIDGEY", 3)
  save.party = { weak }
  L.say("stand-in: a party of one Pidgey at L3")
  game.world:warpToMapId(w2.map, w2.x, w2.y + 2, "up")
  P.settle(game)
  L.check(P.npcAt(game.world, w2.x, w2.y), "the next wanderer stands there")
  P.talkAt(game, w2.x, w2.y, "the loss")
  P.settle(game)
  L.check(game.world.map.id ~= w2.map, "the white-out (%s)", game.world.map.id)
  L.check(w2.done, "gone all the same")
  DailyObjects.today = real

  -- ------------------------------------------------ 5: EXTRAS
  save.gleamingDaily = nil
  Options.set(save, "extras", false)
  L.check(Wanderer.today(save, game.world) == nil, "EXTRAS Off: no wanderer")
  Options.set(save, "extras", true)

  L.pass("the wanderer: %s %s on %s, a team of four at L40, money and 3 BP; a loss the next day",
    w.class, w.name, w.map)
end
