-- The weather rocks and Haze in the running game, on real species, real
-- items and full turns (takeLinkTurn: both sides' moves, then the end of
-- the turn's sweep, HandleWeather included).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/weatherrocks.lua
--
-- 1. The four rocks are Polished's items: HELD_PROLONG_<weather>, 8.
-- 2. Sunny Day, Rain Dance, Sandstorm and Hail last 5 turns, 8 with the
--    user's rock (GetItemBoostedDuration: the turn it starts counts).
-- 3. Drought and Drizzle with a rock: 8 turns too (WeatherAbility calls
--    BattleCommand_startsun / startrain, which ask the rock).
-- 4. Haze in the sun clears the stat stages and leaves the sun and its
--    count alone, from a Levitate Weezing, a Neutralizing Gas Weezing and
--    a Cloud Nine Golduck.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")

return function(game)
  L.open("weatherrocks")
  L.U.wait(5)
  local data = game.data
  local Abilities = require("mods.gleaming_crystal.runtime.battle.Abilities")

  local function mon(species, level, moves, wild)
    local m = Mon.new(data, species, level or 50, { wild = wild })
    m.moves = {}
    for _, id in ipairs(moves) do m.moves[#m.moves + 1] = { id = id, pp = 30, maxPp = 30 } end
    m.item = nil
    return m
  end
  -- The slot (1-3) whose ability is `ability`, or nil.
  local function withAbility(m, ability)
    for slot = 1, 3 do
      m.dvs.abilitySlot = slot
      local probe = Battle.new({ data = data, party = { m }, wild = mon("RATTATA", 5, { "SPLASH" }, true),
        save = game.save })
      if Abilities.raw(probe, probe.player) == ability then return m, slot end
    end
    return nil
  end
  local function battle(a, b)
    game.save.party = { a }
    local x = Battle.new({ data = data, party = game.save.party, wild = b, save = game.save })
    x:takeEvents()
    return x, x.player, x.enemy
  end
  local function turn(b, mine, theirs)
    return b:takeLinkTurn({ kind = "move", move = mine }, { kind = "move", move = theirs })
  end
  -- Full turns of SPLASH until the weather is gone: how many turns it was
  -- up, counting the turn it started (already played).
  local function lasts(b, weather)
    local n = 1
    while b.weather == weather and n < 20 do
      turn(b, "SPLASH", "SPLASH")
      n = n + 1
    end
    return n
  end

  -- 1. The items.
  local ROCKS = { HEAT_ROCK = "HELD_PROLONG_SUN", DAMP_ROCK = "HELD_PROLONG_RAIN",
    SMOOTH_ROCK = "HELD_PROLONG_SANDSTORM", ICY_ROCK = "HELD_PROLONG_HAIL" }
  for id, effect in pairs(ROCKS) do
    local def = data.items[id]
    L.check(def and def.heldEffect == effect and def.heldParameter == 8, "%s: %s, %s", id,
      tostring(def and def.heldEffect), tostring(def and def.heldParameter))
  end

  -- 2. The moves, with and without the rock.
  local MOVES = {
    { "SUNNY_DAY", "sun", "HEAT_ROCK" }, { "RAIN_DANCE", "rain", "DAMP_ROCK" },
    { "SANDSTORM", "sandstorm", "SMOOTH_ROCK" }, { "HAIL", "hail", "ICY_ROCK" },
  }
  for _, row in ipairs(MOVES) do
    for _, rock in ipairs({ false, true }) do
      -- Steel / Ice users so the sandstorm and the hail do not end the fight.
      local user = mon(row[2] == "hail" and "LAPRAS" or "STEELIX", 60, { row[1], "SPLASH" })
      if rock then user.item = row[3] end
      local b = battle(user, mon(row[2] == "hail" and "JYNX" or "SKARMORY", 60, { "SPLASH" }, true))
      turn(b, row[1], "SPLASH")
      local started = b.weather == row[2]
      local n = lasts(b, row[2])
      L.say("%s%s: %d turns", row[1], rock and (" + " .. row[3]) or "", n)
      L.check(started and n == (rock and 8 or 5), "%s%s lasts %d turns (%d)", row[1],
        rock and (" with " .. row[3]) or "", rock and 8 or 5, n)
    end
  end

  -- 3. The abilities with the rock.
  for _, row in ipairs({ { "NINETALES", "DROUGHT", "sun", "HEAT_ROCK" },
      { "POLITOED", "DRIZZLE", "rain", "DAMP_ROCK" } }) do
    for _, rock in ipairs({ false, true }) do
      local user = withAbility(mon(row[1], 60, { "SPLASH" }), row[2])
      L.check(user ~= nil, "%s can have %s", row[1], row[2])
      if rock then user.item = row[4] end
      local b = battle(user, mon("SKARMORY", 60, { "SPLASH" }, true))
      turn(b, "SPLASH", "SPLASH")
      local started = b.weather == row[3]
      local n = lasts(b, row[3])
      L.say("%s's %s%s: %d turns", row[1], row[2], rock and (" + " .. row[4]) or "", n)
      L.check(started and n == (rock and 8 or 5), "%s's %s%s lasts %d turns (%d)", row[1], row[2],
        rock and (" with " .. row[4]) or "", rock and 8 or 5, n)
    end
  end

  -- 4. Haze in the sun.
  for _, row in ipairs({ { "WEEZING", "LEVITATE" }, { "WEEZING", "NEUTRALIZING_GAS" }, { "GOLDUCK", "CLOUD_NINE" } }) do
    local foe = withAbility(mon(row[1], 60, { "HAZE", "SPLASH" }, true), row[2])
    if not foe then
      L.say("%s has no %s here: skipped", row[1], row[2])
    else
      local user = mon("NINETALES", 60, { "SUNNY_DAY", "SWORDS_DANCE", "SPLASH" })
      user.item = "HEAT_ROCK"
      local b = battle(user, foe)
      turn(b, "SUNNY_DAY", "SPLASH")
      turn(b, "SWORDS_DANCE", "SPLASH")
      local before, count = (b.stages.player.attack or 0), b.weatherTurns
      local said = {}
      for _, e in ipairs(turn(b, "SPLASH", "HAZE") or {}) do
        if e.text then said[#said + 1] = (tostring(e.text):gsub("[\n\v\f]", " ")) end
      end
      L.say("Haze from %s's %s: %s", row[1], row[2], table.concat(said, " / "))
      L.check(before == 2 and (b.stages.player.attack or 0) == 0, "%s's Haze clears the +2 (%d -> %d)", row[2],
        before, b.stages.player.attack or 0)
      L.check(b.weather == "sun" and b.weatherTurns == count - 1,
        "%s's Haze leaves the sun (%s, %d turns left, was %d)", row[2], tostring(b.weather),
        b.weatherTurns or -1, count)
      L.check(lasts(b, "sun") + 2 == 8, "and the Heat Rock's sun still lasts 8 turns in all")
    end
  end

  L.pass("the weather rocks and Haze")
end
