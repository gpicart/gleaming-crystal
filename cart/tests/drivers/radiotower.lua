-- Phase 9, PR 4: Goldenrod taken, the Radio Tower and the Underground
-- (docs/dev/phase9-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/radiotower.lua
--
-- 1. Goldenrod in the takeover: the Rockets in the street, the scout by the
--    tower's door.
-- 2. The Radio Tower, 1F to 5F: the grunts, the fake Director (Petrel) and
--    the Basement Key.
-- 3. The Underground: the Basement Key's door, the rival in the switch
--    room, the shutters' switches, the warehouse and the real Director's
--    Card Key.
-- 4. The tower again: the Card Key's shutter on 3F, Proton on 4F, Ariana
--    and Archer on 5F, the Clear Bell; Goldenrod back to its people.
-- 5. The Lucky Number man (daily, Polished's prizes).
--
-- Stand-ins, all logged: the party, the seven badges and the events Pryce's
-- script sets (hideout.lua plays those), the warp that starts it.
--
-- Chain mode (phase 31, tools/longrun.sh): from hideout.lua's save in
-- Mahogany, walked to Goldenrod and back from the warehouse; part 5 (the
-- day's Lucky Number, with the lead's ID and the day set by hand) is left
-- to stand-in mode.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "radiotower")
local Mon = require("src.battle.gen2.Mon")

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  GOT_CYNDAQUIL_FROM_ELM = 28, INTRODUCED_FELICITY = 35, CLEARED_RADIO_TOWER = 39,
  CLEARED_ROCKET_HIDEOUT = 40, USED_THE_CARD_KEY_IN_THE_RADIO_TOWER = 43, USED_BASEMENT_KEY = 78,
  RECEIVED_CARD_KEY = 79, GOT_CLEAR_BELL = 122, EMERGENCY_SWITCH = 609, BEAT_JASMINE = 744,
  BEAT_PRYCE = 746, BEAT_PROTON_1 = 1446, BEAT_PETREL_1 = 1448, BEAT_ARCHER_1 = 1450,
  BEAT_ARIANA_1 = 1452, RIVAL_UNDERGROUND_PATH = 1674, GOLDENROD_CITY_ROCKET_SCOUT = 1690,
  GOLDENROD_CITY_ROCKET_TAKEOVER = 1691, RADIO_TOWER_ROCKET_TAKEOVER = 1692,
  GOLDENROD_CITY_CIVILIANS = 1693, RADIO_TOWER_BLACKBELT_BLOCKS_STAIRS = 1695,
  TEAM_ROCKET_DISBANDED = 1851,
}
-- 3.3.0's switch room: each colour turns its own doors, so any order of the
-- three gives eight states; this walk goes through all of them.
local SWITCH_X = { red = 11, green = 10, blue = 9 }
local SWITCH_WALK = { "red", "green", "red", "blue", "red", "green", "red" }

local function runtimeModule(suffix)
  for name, mod in pairs(package.loaded) do
    if type(name) == "string" and name:find("runtime%." .. suffix .. "$") then return mod end
  end
end

local function itemId(polished)
  local Items = runtimeModule("Items")
  return Items and Items.engineId and Items.engineId(polished) or polished
end

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

local function heal(game)
  for _, mon in ipairs(game.save.party or {}) do
    mon.hp = mon.maxHp or (mon.stats and mon.stats.hp) or mon.hp
    mon.status = nil
    for _, m in ipairs(mon.moves or {}) do m.pp = m.maxPp or m.pp end
  end
end

local TOWER = {
  RADIO_TOWER_1F = true, RADIO_TOWER_2F = true, RADIO_TOWER_3F = true,
  RADIO_TOWER_4F = true, RADIO_TOWER_5F = true,
}

return function(game)
  L.open("radiotower")
  L.game = game
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  L.check(world and world.map, "the world is up")
  local function ev(name) return game.world.events:get(EV[name]) and true or false end
  local function set(name, v) game.world.events:set(EV[name], v) end
  local function by(x, y, to)
    for _, w in ipairs(game.world.map.def.warps or {}) do
      if w.x == x and w.y == y then
        P.takeWarp(game, w, to)
        L.check(game.world.map.id == to, "the warp at (%d,%d) to %s (%s)", x, y, to, game.world.map.id)
        return
      end
    end
    L.fail("no warp at (%d,%d) on %s", x, y, game.world.map.id)
  end

  local chained = L.start(game, "radiotower", {
    badges = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER" },
    events = { EV.BEAT_PRYCE, EV.CLEARED_ROCKET_HIDEOUT }, party = 1, level = 66, partyLevel = 56, settle = W.settle,
    set = function()
      local lead = Mon.new(game.data, "TYPHLOSION", 75)
      lead.moves = { mv("FLAMETHROWER"), mv("CRUNCH"), mv("EARTHQUAKE", 10), mv("THUNDERPUNCH") }
      local second = Mon.new(game.data, "FERALIGATR", 75)
      second.moves = { mv("SURF"), mv("CRUNCH"), mv("ICE_PUNCH") }
      game.save.party = { lead, second }
      game.save.player.money = 50000
      L.say("stand-in: a Typhlosion L75 and a Feraligatr L75, 50000 money")
    end,
    chain = function() game.save.repelSteps = 99999 end,
  })
  world, data, save = game.world, game.data, game.save
  local flag = world:engineFlagId("ENGINE_ROCKETS_IN_RADIO_TOWER")
  if chained then
    L.check(not ev("GOLDENROD_CITY_ROCKET_TAKEOVER") and ev("GOLDENROD_CITY_CIVILIANS") and world:engineFlag(flag),
      "Pryce's win started Goldenrod's takeover")
  else
  -- What MahoganyGym's script sets after Pryce (the takeover begins).
  set("GOT_CYNDAQUIL_FROM_ELM", true)
  set("BEAT_JASMINE", true)
  set("BEAT_PRYCE", true)
  set("CLEARED_ROCKET_HIDEOUT", true)
  set("GOLDENROD_CITY_ROCKET_TAKEOVER", false)
  set("GOLDENROD_CITY_CIVILIANS", true)
  set("RADIO_TOWER_BLACKBELT_BLOCKS_STAIRS", true)
  set("GOLDENROD_CITY_ROCKET_SCOUT", false)
  set("RADIO_TOWER_ROCKET_TAKEOVER", false)
  set("USED_THE_CARD_KEY_IN_THE_RADIO_TOWER", false)
  world:setEngineFlag(flag, true)
  L.say("stand-in: Pryce's takeover events")
  end

  -- Every yes/no answered yes, no nickname; the switch room's answers are
  -- the driver's (P.answer).
  P.answer = nil
  local matchShot = false
  P.input = function()
    local w = game.world
    if not matchShot and (w.lastText or ""):find("Congratulations", 1, true) then
      matchShot = true
      L.U.wait(40)
      P.shot(game, "lucky-match")
    end
    if w.choicebox then
      if (w.lastText or ""):find("nickname", 1, true) then return "b" end
      if P.answer then return P.answer(w.lastText or "") end
      return "a"
    end
  end

  local m, pages

  -- RT_FROM=underground starts in Goldenrod with the Basement Key (a
  -- stand-in for parts 1 and 2).
  local from = os.getenv("RT_FROM")
  if from == "lucky" then
    L.say("stand-in: the Radio Tower cleared (RT_FROM=lucky)")
    set("CLEARED_RADIO_TOWER", true)
    set("RADIO_TOWER_ROCKET_TAKEOVER", true)
    set("GOLDENROD_CITY_ROCKET_TAKEOVER", true)
    set("GOLDENROD_CITY_CIVILIANS", false)
    world:setEngineFlag(flag, false)
    world:warpToMapId("RADIO_TOWER_1F", 3, 6, "up"); P.settle(game)
  elseif from == "underground" then
    L.say("stand-in: Petrel beaten, the Basement Key (RT_FROM=underground)")
    set("BEAT_PETREL_1", true)
    game.world.mapScenes.RADIO_TOWER_5F = 1
    save.inventory = save.inventory or {}
    save.inventory[itemId("BASEMENT_KEY")] = 1
    world:warpToMapId("GOLDENROD_CITY", 10, 18, "up"); P.settle(game)
  else
    -- 1. Goldenrod.
    P.reach(game, "GOLDENROD_CITY", 10, 18, "up", "Goldenrod by the Radio Tower")
    P.shot(game, "goldenrod")
    pages = P.talkAt(game, 8, 16, "the Rocket scout")
    L.say("the scout: %s", P.joined(pages or {}):sub(1, 300))
    heal(game)

    -- 2. The tower to 5F.  The door is the coord event at (9,15).
    P.mark()
    P.walkTo(game, 9, 15)
    P.settle(game)
    L.check(game.world.map.id == "RADIO_TOWER_1F", "into the Radio Tower (%s)", game.world.map.id)
    P.shot(game, "1f")
    L.check(P.climb(game, "RADIO_TOWER_5F", TOWER), "up to 5F (%s)", game.world.map.id)
    heal(game)
    m = P.mark()
    P.walkTo(game, 0, 3)
    P.settle(game)
    L.say("the fake Director: %s", P.joined(P.since(m)):sub(1, 500))
    L.check(ev("BEAT_PETREL_1"), "Petrel, the fake Director, is beaten")
    L.check((game.world.mapScenes.RADIO_TOWER_5F or 0) == 1, "5F's scene 1 (the boss waits)")
    P.shot(game, "petrel")
    L.check(P.has(game, itemId("BASEMENT_KEY")), "the Basement Key")
    heal(game)
  end

  if from ~= "lucky" then
    -- 3. The Underground.  Down the tower and into the passage under the
    -- city, where the Basement Key opens the door to the switch room.
    if game.world.map.id ~= "GOLDENROD_CITY" then
      L.check(P.climb(game, "RADIO_TOWER_1F", TOWER), "down to 1F (%s)", game.world.map.id)
      P.goTo(game, "GOLDENROD_CITY")
    end
    by(13, 5, "GOLDENROD_UNDERGROUND_ENTRANCES")
    by(4, 5, "GOLDENROD_UNDERGROUND")
    pages = P.talkFacing(game, 16, 6, "up", "the basement door")
    L.say("the door: %s", P.joined(pages or {}):sub(1, 200))
    L.check(ev("USED_BASEMENT_KEY"), "the Basement Key opens the door")
    P.shot(game, "basement-door")
    by(16, 6, "GOLDENROD_UNDERGROUND")
    heal(game)
    m = P.mark()
    by(18, 19, "GOLDENROD_UNDERGROUND_SWITCH_ROOM")
    P.settle(game)
    -- The rival comes in behind (the coord events at (23,1) to (23,3)).
    P.walkTo(game, 23, 2)
    P.settle(game)
    L.say("the rival: %s", P.joined(P.since(m)):sub(1, 400))
    L.check(ev("RIVAL_UNDERGROUND_PATH"), "the rival in the switch room")
    heal(game)

    -- The shutters: a colour at a time until the warehouse's corner opens.
    -- Every answer is yes.
    local function open() return W.route(game.world, 27, 9) ~= nil end
    local function flip(colour)
      heal(game)
      pages = P.talkFacing(game, SWITCH_X[colour], 4, "up", "the " .. colour .. " switch")
      P.settle(game)
      L.say("the %s switch: %s (open: %s)", colour, P.joined(pages or {}):sub(1, 120), tostring(open()))
    end
    L.check(not open(), "the shutters close the way to the warehouse at first")
    for _, colour in ipairs(SWITCH_WALK) do
      if open() then break end
      flip(colour)
    end
    P.shot(game, "switches")
    L.check(open(), "the switches open the way to the warehouse")
    by(27, 8, "GOLDENROD_UNDERGROUND_WAREHOUSE")
    heal(game)
    pages = P.talkAt(game, 12, 8, "the Director")
    P.settle(game)
    L.say("the Director: %s", P.joined(pages or {}):sub(1, 400))
    L.check(ev("RECEIVED_CARD_KEY"), "the Director gives the Card Key")
    P.shot(game, "director")
    heal(game)

    -- 4. The tower again.  The warehouse's far door leads into the
    -- department store's basement; the way back to the tower is a stand-in.
    P.reach(game, "GOLDENROD_CITY", 10, 18, "up", "Goldenrod by the Radio Tower")
    P.walkTo(game, 9, 15)
    P.settle(game)
    L.check(P.climb(game, "RADIO_TOWER_3F", TOWER), "up to 3F (%s)", game.world.map.id)
    heal(game)
    pages = P.talkFacing(game, 14, 2, "up", "the Card Key slot")
    P.settle(game)
    L.say("the slot: %s", P.joined(pages or {}):sub(1, 200))
    L.check(ev("USED_THE_CARD_KEY_IN_THE_RADIO_TOWER"), "the Card Key opens 3F's shutter")
    P.shot(game, "card-key")
    heal(game)
    by(17, 0, "RADIO_TOWER_4F")
    heal(game)
    by(12, 0, "RADIO_TOWER_5F")
    heal(game)
    L.say("Proton beaten on the way: %s", tostring(ev("BEAT_PROTON_1")))
    -- Ariana and Archer come back to back with no walk between; a player
    -- would use a potion, the driver heals after Ariana (logged).
    local healBetween = true
    require("src.mods.Runtime").events:on("battle.ended", function()
      if healBetween then
        L.say("stand-in: the party healed after the battle")
        heal(game)
      end
    end)
    m = P.mark()
    for _ = 1, 3 do
      if ev("CLEARED_RADIO_TOWER") then break end
      heal(game)
      P.walkTo(game, 16, 5)
      P.settle(game)
    end
    healBetween = false
    L.say("Archer: %s", P.joined(P.since(m)):sub(1, 800))
    L.check(ev("BEAT_ARIANA_1"), "Ariana is beaten")
    L.check(ev("BEAT_ARCHER_1"), "Archer is beaten")
    L.check(ev("CLEARED_RADIO_TOWER"), "the Radio Tower is cleared")
    L.check(ev("GOT_CLEAR_BELL"), "the Director gives the Clear Bell")
    L.check(not ev("GOLDENROD_CITY_CIVILIANS"), "Goldenrod's people are back")
    P.shot(game, "clear-bell")
    heal(game)
  end

  if chained then
    P.journey(game, "GOLDENROD_CITY")
    L.pass("chain: the Radio Tower and the Underground, Goldenrod taken back")
    return
  end

  -- 5. The Lucky Number man, now back at his desk, spoken to across it.
  -- The lead's ID is the day's number (a stand-in), so the draw gives the
  -- Master Ball.
  -- Goldenrod free, a heist of the mod's own can hold the tower that same day.
  runtimeModule("Options").set(save, "extras", false)
  L.say("EXTRAS off: no Rocket heist in the tower")
  if game.world.map.id ~= "RADIO_TOWER_1F" then
    L.check(P.climb(game, "RADIO_TOWER_1F", TOWER), "down to 1F (%s)", game.world.map.id)
  end
  P.settle(game)
  L.check(save.luckyNumber ~= nil, "a number is drawn for the day (%s)", tostring(save.luckyNumber))
  save.party[1].otId = save.luckyNumber
  L.say("stand-in: the lead's ID is the day's number")
  local balls = (save.inventory or {})[itemId("MASTER_BALL")] or 0
  m = P.mark()
  pages = P.talkFacing(game, 8, 5, "down", "the Lucky Number man")
  P.settle(game)
  local said = P.joined(P.since(m))
  L.say("the man: %s", said:sub(1, 800))
  L.check(said:find(("%05d"):format(save.luckyNumber % 100000), 1, true) ~= nil, "he reads today's number")
  L.check(said:find("in\nyour party", 1, true) ~= nil or said:find("your party", 1, true) ~= nil,
    "the match is in the party")
  L.check(((save.inventory or {})[itemId("MASTER_BALL")] or 0) == balls + 1, "first prize: the Master Ball")
  P.shot(game, "lucky")
  m = P.mark()
  P.talkFacing(game, 8, 5, "down", "the Lucky Number man again")
  P.settle(game)
  L.check(P.joined(P.since(m)):find("tomorrow", 1, true) ~= nil, "once a day: come back tomorrow")
  -- The next day (a stand-in): the day the number was drawn moves back.
  local before = save.luckyNumber
  save.polishedLuckyDay = (save.polishedLuckyDay or 0) - 1
  P.goTo(game, "GOLDENROD_CITY")
  L.say("stand-in: a day later; the number was %s, now %s", tostring(before), tostring(save.luckyNumber))
  L.check(not game.world:engineFlag(game.world:engineFlagId("ENGINE_LUCKY_NUMBER_SHOW")),
    "a new day takes the flag down")

  L.pass("the Radio Tower and the Underground")
end
