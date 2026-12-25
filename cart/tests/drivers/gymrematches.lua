-- Phase 19, PR 4: the leaders' gym rematches and the egg-move tutor (scenes
-- 9 and 10 of docs/dev/phase19-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/gymrematches.lua
--
-- 1. Falkner in Violet Gym: before Red, Polished's line after his badge; Red
--    beaten, the cart's rematch line, a battle with his second roster (the
--    Dojo's, 70-75), the money, no second badge or TM; the same day,
--    "tomorrow"; after the daily reset, a battle again.  Blue in Viridian
--    Gym the same way, once.
-- 2. The Day-Care couple's daughter: a Totodile learns an egg move for
--    ¥3,000; a Ditto (no egg moves) is told so and pays nothing.
--
-- Stand-ins, all logged: the party, the badges, Red beaten, the warps, the
-- day moved, the money.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "gymrematches")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)
local Mon = require("src.battle.gen2.Mon")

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
    party[i] = m
  end
  return party
end

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

local function count(t)
  local n = 0
  for _, v in pairs(t or {}) do if v then n = n + 1 end end
  return n
end

return function(game)
  L.open("gymrematches")
  L.game = game
  L.U.wait(30)
  local save, data = game.save, game.data
  local R = module("runtime.LeaderRematches", "scene")
  local G = module("runtime.OrangeGyms", "leaderScene")
  local E = module("runtime.EggTutor", "offer")
  L.check(R and G and E, "the cart's LeaderRematches, OrangeGyms and EggTutor are loaded")
  local function at(id) return game.world.map.id == id end
  P.input = function() if game.world.choicebox then return "a" end end
  P.smartMoves = true
  save.player.badges = {}
  save.player.kantoBadges = {}
  for _, b in ipairs({ "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER", "RISING" }) do
    save.player.badges[b] = true
  end
  for _, b in ipairs({ "BOULDER", "CASCADE", "THUNDER", "RAINBOW", "SOUL", "MARSH", "VOLCANO", "EARTH" }) do
    save.player.kantoBadges[b] = true
  end
  save.gleamingRedBeaten = nil
  save.gleamingDaily = nil
  save.gleamingGymRematches = nil
  game.world.events:set(G.EVENT_BEAT_RED, false)
  save.party = strong(data, 90)
  -- Violet Gym as after the Dark Cave scene: the gym guy at the door gone
  -- (event 1683), Falkner and his trainers in (event 1688).
  game.world.events:set(1683, true)
  game.world.events:set(1688, false)
  game.world.mapScenes.VIOLET_GYM = 1
  -- Falkner and Blue beaten (EVENT_BEAT_FALKNER, EVENT_BEAT_BLUE).
  game.world.events:set(740, true)
  game.world.events:set(760, true)
  L.say("stand-in: Falkner and Blue beaten (events 740, 760)")
  L.say("stand-in: the Dark Cave scene done (events 1683 set, 1688 cleared, Violet Gym's scene 1)")
  L.say("stand-in: sixteen badges, the team at L90, Red not beaten")

  local classes = (data.gen2Trainers or data.trainers).classes
  local roster = classes.FALKNER.trainers[2].party
  local low, high = 100, 0
  for _, m in ipairs(roster) do low = math.min(low, m.level) high = math.max(high, m.level) end
  L.check(#roster == 6 and low >= 70 and high == 75, "Falkner's second roster: six at %d-%d", low, high)

  -- The enemy party the battle loads.
  local seen
  local Battle = require("src.battle.gen2.Battle")
  local newBattle = Battle.new
  Battle.new = function(...)
    local b = newBattle(...)
    if type(b) == "table" and b.trainer then
      local lv = {}
      for _, m in ipairs(b.enemyParty or b.enemies or {}) do lv[#lv + 1] = m.level end
      seen = { class = b.trainer.classId or b.trainer.class, levels = lv }
    end
    return b
  end

  local function talk(map, cellX, cellY, leaderX, leaderY, label)
    game.world:warpToMapId(map, cellX, cellY, "up")
    P.settle(game)
    L.check(at(map), "on %s (%s)", map, game.world.map.id)
    K.heal(game)
    seen = nil
    local m = P.mark()
    local before = save.player.money or 0
    game.world.lastText = nil
    P.talkAt(game, leaderX, leaderY, label)
    P.settle(game)
    return P.joined(P.since(m)), (save.player.money or 0) - before
  end

  -- 1. Falkner.
  local badges = count(save.player.badges)
  local text, gained = talk("VIOLET_GYM", 5, 5, 5, 2, "Falkner before Red")
  L.say("Falkner before Red: %s", text:sub(1, 200))
  L.check(not text:find("flew far", 1, true) and seen == nil, "before Red: Polished's line, no battle")
  game.world.events:set(G.EVENT_BEAT_RED, true)
  game.world:warpToMapId("VIOLET_CITY", 18, 18, "down")
  P.settle(game)
  game.world.events:set(G.EVENT_BEAT_RED, false)
  L.say("stand-in: Red beaten (EVENT_BEAT_RED), a map entered")
  L.check(save.gleamingRedBeaten, "Red beaten is noted")
  -- Through the boss helper, as Blue below: 3.3.0's Falkner wins on some rolls.
  P.boss(game, "Falkner's rematch", {
    fight = function() text, gained = talk("VIOLET_GYM", 5, 5, 5, 2, "Falkner's rematch") end,
    won = function() return seen ~= nil and gained > 0 end,
  })
  L.say("Falkner's rematch: %s", text:sub(1, 300))
  L.check(text:find("flew far", 1, true), "Red beaten: the rematch line")
  L.check(seen and #seen.levels == 6, "a battle with six (%s)", seen and table.concat(seen.levels, ",") or "none")
  L.check(seen and math.max(unpack(seen.levels)) == 75, "the second roster's levels")
  L.check(gained > 0, "the prize money (%d)", gained)
  L.check(count(save.player.badges) == badges, "no second badge")
  L.check(not text:find("received", 1, true) and not text:find("TM", 1, true), "no TM")
  L.check(R.foughtToday(save, "FALKNER"), "fought today")
  L.check(save.gleamingGymRematches and save.gleamingGymRematches.FALKNER, "counted for the sweep")
  P.shot(game, "falkner")
  text = talk("VIOLET_GYM", 5, 5, 5, 2, "Falkner the same day")
  L.check(text:find("tomorrow", 1, true) and seen == nil, "the same day: tomorrow, no battle (%s)", text:sub(1, 80))
  save.dailyReset = save.dailyReset or {}
  save.dailyReset.day = (save.dailyReset.day or 0) - 1
  save.dailyReset.remaining = 1
  L.say("stand-in: the clock moved a day")
  game.world:checkTimeEvents()
  L.check(not R.foughtToday(save, "FALKNER"), "the daily reset clears it")
  text = talk("VIOLET_GYM", 5, 5, 5, 2, "Falkner the next day")
  L.check(text:find("flew far", 1, true) and seen ~= nil, "the next day, a rematch again")

  -- Blue, in Kanto (in his gym once the Cinnabar talk is done: its flag cleared).
  game.world.events:set(2036, false)
  L.say("stand-in: Blue in his gym (event 2036 cleared)")
  -- Through the boss helper (phase 35, PR 1): Blue's L70-75 roster wins
  -- on some rolls on Hard.  The prize money says the try was won.
  P.boss(game, "Blue's rematch", {
    fight = function() text, gained = talk("VIRIDIAN_GYM", 7, 5, 7, 2, "Blue's rematch") end,
    won = function() return seen ~= nil and gained > 0 end,
  })
  L.say("Blue's rematch: %s", text:sub(1, 300))
  L.check(text:find("Bring it", 1, true) and seen ~= nil and gained > 0, "Blue: the line, a battle, the money")
  local n = R.swept(save)
  L.check(n == 2, "two of sixteen swept (%d)", n)
  Battle.new = newBattle

  -- 2. The egg-move tutor.
  local toto = Mon.new(data, "TOTODILE", 20)
  toto.moves = { mv("SCRATCH", 35), mv("LEER", 30) }
  local ditto = Mon.new(data, "DITTO", 20)
  save.party = { toto, ditto }
  save.player.money = 10000
  local offer = E.offer(data, toto)
  L.check(#offer > 0, "Totodile's egg moves: %s", table.concat(offer, ","))
  game.world:warpToMapId("DAYCARE", 6, 5, "up")
  P.settle(game)
  L.say("stand-in: the warp into the Day-Care, ¥10,000")
  L.check(at("DAYCARE"), "in the Day-Care (%s)", game.world.map.id)
  L.check(P.npcAt(game.world, E.NPC.x, E.NPC.y), "the daughter at (%d,%d)", E.NPC.x, E.NPC.y)
  P.shot(game, "daycare")
  local shotList = false
  local partyPick = 1
  P.input = function(top)
    if game.world.choicebox then return "a" end
    local id = top and top.screenId
    if id == "Gen2PartyMenu" then
      if partyPick == 2 and (top.cursor or top.index or 1) < 2 then return "down" end
      return "a"
    elseif id == "GleamingRelearn" then
      if not shotList then
        shotList = true
        L.U.wait(10)
        L.U.still(game, L.out .. "/gymrematches-eggmoves.png")
      end
      return "a"
    end
  end
  local m = P.mark()
  P.talkAt(game, E.NPC.x, E.NPC.y, "the daughter")
  P.settle(game)
  text = P.joined(P.since(m))
  L.say("the daughter: %s", text:sub(1, 400))
  L.check(shotList, "the egg moves' list")
  L.check(#toto.moves == 3 and toto.moves[3].id == offer[1], "Totodile learned %s (%s)", offer[1],
    tostring(toto.moves[3] and toto.moves[3].id))
  L.check(save.player.money == 7000, "¥3,000 taken (%d)", save.player.money)
  L.check(text:find("learned it", 1, true), "her line")

  partyPick = 2
  m = P.mark()
  P.talkAt(game, E.NPC.x, E.NPC.y, "the daughter, Ditto")
  P.settle(game)
  text = P.joined(P.since(m))
  L.say("the daughter, Ditto: %s", text:sub(1, 400))
  L.check(text:find("no", 1, true) and text:find("Egg moves", 1, true), "Ditto: none to teach")
  L.check(save.player.money == 7000, "and nothing taken (%d)", save.player.money)
  P.input = nil

  L.pass("the leaders' gym rematches (Falkner, Blue) and the egg-move tutor")
end
