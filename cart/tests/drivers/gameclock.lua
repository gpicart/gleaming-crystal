-- The game's own clock in the running game (docs/dev/game-clock-plan.md,
-- PR 1; cart/runtime/GameClock.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/gameclock.lua
--
--   1. In New Bark, the clock advances 20 game seconds per 60 steps (a
--      driver's steps are 1/60 s each), at logic speed 4 as at 1.
--   2. A period change while standing still: 16:59:30, then the evening's
--      colours come in on their own (world.tod EVE) within a few seconds.
--   3. Midnight while standing still: 23:59:30, then the weekday, the
--      engine's wCurDay (BugContest.now) and the cart's day move on by one,
--      and the engine's daily reset fires.
--   4. The Bug Contest's timer is the host's: its start stamp is the PC's
--      minute.
--
-- Stand-ins, all logged: the warp, the clock set by Clock.setTime.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("gameclock")
  L.game = game
  L.U.wait(30)
  local save, world = game.save, game.world
  world.clockHour, world.clockDay = nil, nil
  local GameClock = cartModule(game, "GameClock")
  local Clock = require("src.core.gen2.Clock")
  local BugContest = require("src.core.gen2.BugContest")

  world:warpToMapId("NEW_BARK_TOWN", 15, 6, "down")
  L.U.wait(60)
  L.say("stand-in: New Bark, the clock pinned nowhere (clockHour %s)", tostring(world.clockHour))

  -- 1. The rate.  A driver steps Game:update(1/60) per frame whatever the
  -- wall clock does (the engine's main.lua), so the clock follows the
  -- steps: 20 game seconds per 60 steps, at logic speed 4 as at 1 (the
  -- speed-up runs more logic per step, never more dt).  Real play passes
  -- love.update's real dt; the unit test covers that.
  local function rate(speed)
    local saved = game.speedOverride
    game.speedOverride = speed
    local s0 = save.gameClock.seconds
    L.U.wait(180)
    game.speedOverride = saved
    return save.gameClock.seconds - s0
  end
  local fast, slow = rate(4), rate(1)
  L.say("game seconds over 180 steps: %.2f at logic speed 4, %.2f at 1 (want 60)", fast, slow)
  L.check(math.abs(fast - 60) < 1, "60 game seconds at 4x (%.2f)", fast)
  L.check(math.abs(slow - 60) < 1, "60 game seconds at 1x (%.2f)", slow)

  -- 2. A period change while standing still.
  Clock.setTime(save, 16, 59)
  save.gameClock.seconds = save.gameClock.seconds + 30
  L.U.wait(30)
  local before = world.tod
  L.U.shot(game, L.out .. "/gameclock-1-afternoon.png")
  local steps = 0
  while world.tod == before and steps < 600 do L.U.wait(1); steps = steps + 1 end
  L.say("period: %s -> %s after %d steps (%02d:%02d)", tostring(before), tostring(world.tod),
    steps, Clock.hour(save), Clock.minute(save))
  L.check(before == "DAY" and world.tod == "EVE", "DAY to EVE on its own (%s -> %s)",
    tostring(before), tostring(world.tod))
  L.U.wait(30)
  L.U.shot(game, L.out .. "/gameclock-2-evening.png")

  -- 3. Midnight while standing still.
  Clock.setTime(save, 23, 59)
  save.gameClock.seconds = save.gameClock.seconds + 30
  local Apricorns = require("src.core.gen2.Apricorns")
  Apricorns.checkDailyResetTimer(save, nil)
  local wd, day, cart = Clock.weekday(save), BugContest.now().day, GameClock.day(save)
  local resetDay = save.dailyReset and save.dailyReset.day
  steps = 0
  while GameClock.day(save) == cart and steps < 600 do L.U.wait(1); steps = steps + 1 end
  L.U.wait(30)
  L.say("midnight: weekday %d -> %d, wCurDay %d -> %d, day %d -> %d, reset stamp %s -> %s",
    wd, Clock.weekday(save), day, BugContest.now().day, cart, GameClock.day(save),
    tostring(resetDay), tostring(save.dailyReset and save.dailyReset.day))
  L.check(Clock.weekday(save) == (wd + 1) % 7, "the weekday moved on")
  L.check(BugContest.now().day == (day + 1) % 140, "the engine's wCurDay moved on")
  L.check(GameClock.day(save) == cart + 1, "the cart's day moved on")
  L.check(save.dailyReset and save.dailyReset.day == (day + 1) % 140, "the engine's daily reset ran on the new day")
  L.check(world.tod == "NITE", "night (%s)", tostring(world.tod))
  L.U.shot(game, L.out .. "/gameclock-3-midnight.png")

  -- 4. The contest's stopwatch.
  local probe = { bugContest = {} }
  local st = BugContest.start(probe)
  local host = GameClock.realNow()
  L.check(st and st.startTime and st.startTime.minute == host.minute and st.startTime.hour == host.hour,
    "the contest's stamp is the PC's (%s:%s vs %s:%s)", tostring(st and st.startTime.hour),
    tostring(st and st.startTime.minute), host.hour, host.minute)

  L.pass("the game's clock: 20x on real time at any speed, a period and a midnight while standing still")
end
