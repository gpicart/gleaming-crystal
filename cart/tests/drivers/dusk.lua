-- The slow change of colours between periods in the running game
-- (docs/dev/game-clock-plan.md, PR 3; cart/runtime/Dusk.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/dusk.lua
--
-- New Bark at 16:20, then 16:40, 16:50, 16:59 and 17:00: the town's colours
-- move from the day's to the evening's a step at a time, the map re-baked
-- once a step; at 17:00 the evening's own.  Then a pinned interior (the
-- player's house) at 16:50 keeps its colours.  A screenshot of each.
--
-- Stand-ins, all logged: the warp, the clock set by Clock.setTime (the
-- driver's pinned hour taken off).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

return function(game)
  L.open("dusk")
  L.game = game
  L.U.wait(30)
  local save, world = game.save, game.world
  world.clockHour, world.clockDay = nil, nil
  local Clock = require("src.core.gen2.Clock")
  world:warpToMapId("NEW_BARK_TOWN", 15, 6, "down")
  L.U.wait(60)
  L.say("stand-in: New Bark, the clock unpinned")

  local function at(h, m, label)
    Clock.setTime(save, h, m)
    L.U.wait(90) -- a palette poll and the bake
    local w = game.world
    L.say("%02d:%02d: tod %s, step %s, key %s", h, m, tostring(w.tod), tostring(w.cartDuskStep),
      tostring(w:mapCacheKey(w.map.id)))
    L.U.shot(game, L.out .. "/dusk-" .. label .. ".png")
    return w.cartDuskStep
  end
  L.check(at(16, 20, "1-1620") == nil, "16:20: the day's own colours")
  local s2 = at(16, 40, "2-1640")
  L.check(s2 == "DAY>EVE:2", "16:40: step 2 of 8 (%s)", tostring(s2))
  local s3 = at(16, 50, "3-1650")
  L.check(s3 == "DAY>EVE:5", "16:50: step 5 (%s)", tostring(s3))
  local s4 = at(16, 59, "4-1659")
  L.check(s4 == "DAY>EVE:7", "16:59: step 7 (%s)", tostring(s4))
  L.check(at(17, 0, "5-1700") == nil and game.world.tod == "EVE", "17:00: the evening's own")

  -- A pinned interior keeps its colours.
  Clock.setTime(save, 16, 50)
  game.world:warpToMapId("PLAYERS_HOUSE_1F", 8, 5, "down")
  L.U.wait(120)
  L.say("house at 16:50: step %s", tostring(game.world.cartDuskStep))
  L.check(game.world.cartDuskStep == nil, "the house does not blend")
  L.U.shot(game, L.out .. "/dusk-6-house.png")
  L.pass("dusk: New Bark from day to evening in steps, the evening at 17:00, the house unchanged")
end
