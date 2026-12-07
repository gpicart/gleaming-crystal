-- A trade under the moment screens' bar, its panels as cards and its
-- closing card (docs/dev/moment-screens-plan.md, PR 4).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/trade.lua
--
-- Goldenrod's trade with Mike (an Abra for his Machop "Muscle"), the screen
-- alone with the world's lines: the Abra's panel, the tube, the cable, the
-- Machop's panel, the card, A.  Then again with B at the start: straight to
-- the card.  wondertrade.lua runs the Wonder Trade's.  Captures go to
-- SHOT_DIR.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Screens = require("src.ui.Screens")

local function shot(game, label) L.U.shot(game, L.out .. "/trade-" .. label .. ".png") end

local function settle(game)
  L.waitFor("the world to settle", function()
    local w = game.world
    return game.phase == "play" and w and w.map and not game.stack:top() and not w:busy()
  end, 1200)
  L.U.wait(10)
end

local function push(game, given, received)
  local closed = 0
  Screens.push(game, "Gen2TradeAnim", {
    row = { otName = "MIKE", otId = received.otId, get = received.species },
    given = given, received = received, save = game.save, eventTables = game.world.eventTables or {},
    onDone = function() closed = closed + 1; game.stack:pop() end,
  })
  return game.stack:top(), function() return closed end
end

return function(game)
  L.open("trade")
  L.game = game
  L.U.wait(30)
  settle(game)
  local data = game.data
  game.world:warpToMapId("GOLDENROD_DEPT_STORE_5F", 8, 5, "up")
  settle(game)

  local abra = Mon.new(data, "ABRA", 12)
  local machop = Mon.new(data, "MACHOP", 12)
  machop.nickname, machop.otName, machop.otId, machop.item = "MUSCLE", "MIKE", 37460, "GOLD_BERRY"
  machop.gender = "female"

  local screen, closed = push(game, abra, machop)
  local beats = { givemon_hold = "1-give", bulge = "2-tube", send_pan_b = "3-cable", sent_text = "4-text",
    getmon_hold = "5-get" }
  local seen = {}
  for _ = 1, 4000 do
    local id = screen.beat and screen.beat.id
    if beats[id] and not seen[id] and (screen.offset or 0) > 30 then
      seen[id] = true
      shot(game, beats[id])
    end
    if screen.cartCardView then break end
    L.U.wait(1)
  end
  L.check(screen.cartCardView ~= nil, "the animation ends on the card")
  L.check(closed() == 0, "the conversation waits for it")
  L.U.wait(10)
  shot(game, "6-card")
  local v = screen.cartCardView or {}
  L.say("the card: sent %s, got %s (%s, OT %s, %s), line %q", tostring(v.given and v.given.name),
    tostring(v.received and v.received.name), tostring(v.received and v.received.level),
    tostring(v.received and v.received.ot), tostring(v.received and v.received.item), tostring(v.line))
  L.check(v.received and v.received.item ~= nil, "the held item named")
  for id in pairs(beats) do L.check(seen[id], "the beat %s drawn", id) end
  L.U.tap(game, "a")
  L.U.wait(10)
  L.check(closed() == 1, "A closes the card")

  local again, closed2 = push(game, abra, machop)
  L.U.wait(20)
  L.U.tap(game, "b")
  L.U.wait(10)
  L.check(again.cartCardView ~= nil and closed2() == 0, "B skips to the card")
  L.U.tap(game, "b")
  L.U.wait(10)
  L.check(closed2() == 1, "B closes it")
  L.pass("a trade: the bar, the panels, the closing card, B to skip")
end
