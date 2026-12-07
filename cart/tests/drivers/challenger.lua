-- Phase 22, PR 5: the Champion's challenger in the running game
-- (docs/dev/phase22-plan.md, cart/runtime/Challenger.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/challenger.lua
--
--   1. Before Red, nobody waits in the Indigo Plateau's Pokemon Center.
--   2. Red beaten: the challenger stands on a free cell; the AGENDA says
--      "Challenger waiting".
--   3. Two days, two defenses: six fully evolved Pokemon at the party's top
--      level plus the streak; each win adds one to the streak and pays 3 BP;
--      the challenger is gone for the day.
--   4. The third day a weak party loses: no white-out, no money lost, the
--      party healed, the streak back to 0 and the best kept (RECORDS 2).
--
-- Stand-ins, all logged: Red beaten, the party, the warps, the day moved.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "challenger")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)
local Mon = require("src.battle.gen2.Mon")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

local function strong(data, level)
  local team = {
    { "TYPHLOSION", { "FLAMETHROWER", "EARTHQUAKE", "CRUNCH", "THUNDERPUNCH" } },
    { "FERALIGATR", { "SURF", "CRUNCH", "EARTHQUAKE", "ICE_PUNCH" } },
    { "TYRANITAR", { "CRUNCH", "EARTHQUAKE", "STONE_EDGE", "FIRE_PUNCH" } },
    { "MACHAMP", { "CLOSE_COMBAT", "STONE_EDGE", "KNOCK_OFF", "BULLET_PUNCH" } },
    { "GENGAR", { "SHADOW_BALL", "SLUDGE_BOMB", "THUNDERBOLT", "FOCUS_BLAST" } },
    { "STARMIE", { "SURF", "THUNDERBOLT", "ICE_BEAM", "PSYCHIC_M" } },
  }
  local party = {}
  for i, t in ipairs(team) do
    local m = Mon.new(data, t[1], level)
    m.moves = {}
    for j, id in ipairs(t[2]) do m.moves[j] = mv(id) end
    -- A champion's team: every DV at 15 and a held item.
    for _, k in ipairs({ "hp", "attack", "defense", "speed", "specialAttack", "specialDefense" }) do m.dvs[k] = 15 end
    m.item = i % 2 == 0 and "LEFTOVERS" or "MIRACLEBERRY"
    party[i] = m
  end
  return party
end


-- The drivers check the fight's rules, not its odds: the generated teams
-- are strong (phase22.md) and the driver's own move choice is naive, so a
-- win is made sure by leaving the foe's Pokemon at 1 HP once their levels
-- and species are recorded.  At 1 HP a berry, Sturdy or a sandstorm could
-- still turn a seed's battle (phase 29's close lost one on seed 3), so the
-- foe's Pokemon also hold nothing and only know Splash.  Logged as a
-- stand-in.
local function weaken(L2, party)
  for _, m in ipairs(party or {}) do
    m.hp = math.min(m.hp or 1, 1)
    m.item = nil
    m.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  end
  L2.say("stand-in: the foe's Pokemon at 1 HP, no item, only Splash (the win is made sure)")
end

return function(game)
  L.open("challenger")
  L.game = game
  L.U.wait(30)
  local save, data = game.save, game.data
  local C = module("runtime.Challenger", "scene")
  local DailyObjects = module("runtime.DailyObjects", "tiles")
  local Generated = module("runtime.challenge.Generated", "team")
  local Wanderer = module("runtime.Wanderer", "pick")
  L.check(C and DailyObjects and Generated, "the cart's modules are loaded")
  P.input = function() if game.world.choicebox then return "a" end end
  P.smartMoves = true
  save.party = strong(data, 95)
  local restat = require(L.cart(game).path:gsub("[/\\]", ".") .. ".runtime.battle.Identity").restat
  for _, m in ipairs(save.party) do m.hp = nil restat(m, data) end
  save.gleamingRedBeaten = nil
  save.gleamingDaily = nil
  save.gleamingChallenger = nil
  L.say("stand-in: a party of six at L95 (every DV 15, held items), Red not beaten")
  local function enter()
    game.world:warpToMapId(C.MAP, 9, 12, "up")
    P.settle(game)
    L.check(game.world.map.id == C.MAP, "in the Indigo Plateau's Pokemon Center (%s)", game.world.map.id)
  end

  -- ------------------------------------------------ 1: before Red
  enter()
  L.check(not P.npcAt(game.world, C.X, C.Y), "before Red: nobody at (%d,%d)", C.X, C.Y)

  -- ------------------------------------------------ 2: after Red
  save.gleamingRedBeaten = true
  L.say("stand-in: Red beaten")
  enter()
  L.check(P.npcAt(game.world, C.X, C.Y), "the challenger waits at (%d,%d)", C.X, C.Y)
  local free = false
  for _, t in ipairs(DailyObjects.tilesOf(game.world, C.MAP, false)) do
    if t.x == C.X and t.y == C.Y then free = true end
  end
  L.check(free, "a free cell (its eight neighbours walk)")
  L.check(L.agendaText(C.agendaRows(save)[1]):find("^Challenger: Waiting"), "the AGENDA: waiting (%s)",
    L.agendaText(C.agendaRows(save)[1]))
  P.shot(game, "waiting")

  local seen, sure = nil, true
  local Battle = require("src.battle.gen2.Battle")
  local newBattle = Battle.new
  Battle.new = function(...)
    local b = newBattle(...)
    if type(b) == "table" and b.trainer then
      seen = { classId = b.trainer.classId, party = {} }
      for _, m in ipairs(b.enemyParty or {}) do
        seen.party[#seen.party + 1] = { species = m.species, level = m.level, item = m.item }
      end
      if sure then weaken(L, b.enemyParty) end
    end
    return b
  end
  local real = DailyObjects.today
  local function fight(day, label)
    DailyObjects.today = function() return real() + day end
    save.gleamingDaily = nil
    enter()
    local c = C.today(save)
    L.check(P.npcAt(game.world, C.X, C.Y), "%s: the challenger (%s %s)", label, c.class, c.name)
    K.heal(game)
    seen = nil
    local money, bp = save.player.money or 0, save.cartBattlePoints or 0
    local text = P.joined(P.talkAt(game, C.X, C.Y, label))
    P.settle(game)
    -- The after-battle lines can come after the talk's idle window (the
    -- return from the battle): read on until they have been said (phase
    -- 29's close: one run in four on seed 3 checked the streak too early).
    for _ = 1, 20 do
      if text:find("Defenses in a row", 1, true) or text:find("streak is", 1, true) then break end
      L.U.wait(30)
      local more = P.joined(P.through(game, label))
      if more ~= "" then text = text .. " / " .. more end
    end
    L.say("%s: %s", label, text:sub(1, 200))
    return c, text, (save.player.money or 0) - money, (save.cartBattlePoints or 0) - bp
  end

  -- ------------------------------------------------ 3: two defenses
  for day = 1, 2 do
    local streakBefore = C.record(save).streak
    local c, text, gained, points = fight(day, "defense " .. day)
    L.check(seen and seen.classId == c.class, "a battle with %s", c.class)
    if seen then
      L.check(#seen.party == 6, "six Pokemon (%d)", #seen.party)
      local names = {}
      for _, m in ipairs(seen.party) do
        names[#names + 1] = ("%s L%d %s"):format(m.species, m.level, tostring(m.item))
        L.check(m.level == C.level(95, streakBefore), "%s at L%d", m.species, m.level)
        L.check(not Generated.evolves(Wanderer.state.pokemon, m.species), "%s is fully evolved", m.species)
      end
      L.say("the team: %s", table.concat(names, ", "))
    end
    L.check(C.record(save).streak == streakBefore + 1, "the streak is %d", C.record(save).streak)
    L.check(points == C.points(streakBefore + 1), "%d BP", points)
    L.check(gained > 0, "the class's money (+%d)", gained)
    L.check(text:find("Defenses in a row", 1, true), "the streak said")
    L.check(not P.npcAt(game.world, C.X, C.Y), "gone for the day")
    L.check(C.agendaRows(save)[1].done, "the AGENDA: done (%s)", L.agendaText(C.agendaRows(save)[1]))
  end

  -- ------------------------------------------------ 4: a loss
  save.party = { Mon.new(data, "PIDGEY", 3) }
  sure = false
  L.say("stand-in: a party of one Pidgey at L3")
  local _, text, gained = fight(3, "the loss")
  L.check(game.world.map.id == C.MAP, "no white-out (%s)", game.world.map.id)
  L.check(gained == 0, "no money lost (%d)", gained)
  L.check(save.party[1].hp == save.party[1].maxHp, "the party healed")
  L.check(C.record(save).streak == 0 and C.record(save).best == 2, "the streak 0, the best 2")
  L.check(text:find("streak is", 1, true), "the loss said")
  local Counters = module("runtime.Counters", "add")
  L.check(Counters.value(save, "challenger") == "0/2", "RECORDS 2: %s", Counters.value(save, "challenger"))
  DailyObjects.today = real
  Battle.new = newBattle

  L.pass("the Champion's challenger: two defenses (3 BP each), then a loss without a white-out")
end
