-- Mom's Pokegear event asks no clock question (docs/dev/game-clock-plan.md,
-- PR 2, decision 6; cart/runtime/MomClockQuestions.lua).  Until then this
-- driver checked that the Daylight Saving Time question took NO
-- (gpicart's report, 2026-11-03); the game keeps its own clock now, so the
-- weekday and DST questions are gone.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/dst.lua
--
-- From a new game, down the stairs into Mom's event; every page is read
-- with A and every yes/no answered with A.  Checks that no page asks about
-- the weekday or Daylight Saving Time, that no weekday wheel opens, that
-- the Running Shoes question is still asked, and that the event ends with
-- the Pokegear given.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)

return function(game)
  L.open("dst")
  L.U.wait(5)
  local world = game.world
  world.clockHour = 12
  W.settle(world)
  W.walk(game, "right", 1)
  W.goTo(game, 7, 1)
  W.through(game, "up", 2)
  L.U.wait(20)
  for _ = 1, 6 do
    if (world.vm and world.vm:running()) or W.waiting(world) then break end
    W.step(game, "down", true)
  end
  local pages, last, idle, answered, shot, busy, lastAsked = {}, false, 0, 0, 0, 0, nil
  for _ = 1, 12000 do
    world = game.world
    if world.lastText ~= last and world.lastText ~= nil then
      last = world.lastText
      pages[#pages + 1] = last
      L.say("page %d: %s", #pages, (last:gsub("\n", " / ")))
    end
    if world.choicebox ~= nil then
      idle = 0
      local page = (last or ""):upper()
      shot = shot + 1
      L.U.wait(20)
      L.U.shot(game, L.out .. "/dst-choice-" .. shot .. ".png")
      if page:find("DAYLIGHT", 1, true) or page:find("DAY OF THE", 1, true) then
        if lastAsked ~= last then answered = answered + 1 end
        lastAsked = last
      end
      L.say("choice: A")
      L.U.tap(game, "a")
      L.U.wait(10)
      if answered > 0 then L.fail("a clock question was asked: %s", tostring(last)) end
    elseif W.waiting(world) then
      idle = 0
      L.U.tap(game, "a")
      L.U.wait(6)
    elseif world:busy() or (world.player and world.player.moving) then
      idle = 0
      busy = busy + 1
      if busy % 120 == 0 then L.U.tap(game, "a") end
      L.U.wait(1)
    else
      idle = idle + 1
      if idle >= 60 then break end
      L.U.wait(1)
    end
  end
  local shoes, clock = false, false
  for _, page in ipairs(pages) do
    local up = page:upper()
    if up:find("RUNNING", 1, true) then shoes = true end
    if up:find("DAYLIGHT", 1, true) or up:find("DAY OF THE", 1, true) then clock = true end
  end
  local InitClock = require("src.ui.gen2.InitClock")
  local top = game.stack:top()
  L.check(not clock and answered == 0, "no page asks about the weekday or DST")
  L.check(getmetatable(top) ~= InitClock, "no weekday wheel is up")
  L.check(shoes, "the Running Shoes question is still asked")
  L.check(game.world:engineFlag(4), "the Pokegear was given (ENGINE_POKEGEAR)")
  L.pass("Mom's event: the Pokegear and the Running Shoes, no clock questions")
end
