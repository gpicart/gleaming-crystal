-- The trade's bar, panels and closing card (docs/dev/
-- moment-screens-plan.md, PR 4), without LOVE.  The real runs are
-- cart/tests/drivers/trade.lua and wondertrade.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local TradeView = require("cart.runtime.ui.TradeView")
local MomentView = require("cart.runtime.ui.MomentView")
local SmallFont = require("cart.runtime.ui.SmallFont")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function find(list, pred)
  for _, d in ipairs(list) do if pred(d) then return d end end
end
local function smallIs(text) return function(d) return d.small == text end end
local function inside(list)
  for _, d in ipairs(list) do
    if d.small then check(d.x >= 0 and d.x + SmallFont.width(d.small) <= 160, "inside: " .. d.small) end
  end
end

-- ------------------------------------------------------------ the sides
local abra = { species = "ABRA", nickname = "ABRA", level = 12, gender = "male", otId = 4242 }
local machop = { species = "MACHOP", nickname = "MUSCLE", level = 12, gender = "female", otId = 37460,
  item = "GOLD_BERRY", otName = "MIKE" }
local given = TradeView.side(abra, { name = "ABRA", dex = 63, otName = "Kris", id = 4242 })
local got = TradeView.side(machop, { name = "MACHOP", dex = 66, otName = "MIKE", id = 37460 }, "Gold Berry")
eq(given.name, "Abra", "a name in capitals, mixed")
eq(got.name, "Muscle", "the nickname")
eq(got.ot, "Mike", "the OT")
eq(got.item, "Gold Berry", "the item's name")
eq(given.item, nil, "no item")
eq(TradeView.side({ species = "X", item = "KINGS_ROCK" }, {}).item, "Kings Rock", "an item without a name row")

-- ------------------------------------------------------------ the bar
local bar = {}
TradeView.bar(bar, nil, "MIKE")
check(find(bar, smallIs("with Mike")), "with Mike")
check(find(bar, function(d) return d.tile and d.label == "Trade" end), "Trade")
local wonder = {}
TradeView.bar(wonder, "Wonder Trade", "Red")
check(find(wonder, function(d) return d.tile and d.label == "Wonder Trade" end), "the Wonder Trade's label")
check(find(wonder, smallIs("with Red")), "and its trainer")
inside(wonder)

-- ------------------------------------------------------------ the panel
local panel = TradeView.panel(got, 0, 0)
check(find(panel, function(d) return d.text == "Muscle" end), "the panel's name")
check(find(panel, smallIs("Lv12")) and find(panel, smallIs("♀")), "level and gender")
check(find(panel, smallIs("No.066")), "the number")
check(find(panel, smallIs("OT Mike")) and find(panel, smallIs("ID 37460")), "OT and ID")
inside(panel)
local slid = TradeView.panel(got, 40, 0)
eq(find(slid, function(d) return d.text end).x, find(panel, function(d) return d.text end).x + 40, "the panel slides")

-- ------------------------------------------------------------ the card
local card = TradeView.card({ given = given, received = got, partner = "MIKE",
  line = TradeView.farewell({ "Take good care of", "Muscle." }, "Muscle") })
check(find(card, smallIs("You sent")) and find(card, smallIs("You got")), "both halves")
check(find(card, function(d) return d.call == "pic" and d.side == "given" end), "the sent picture")
check(find(card, function(d) return d.call == "pic" and d.side == "received" end), "the received picture")
check(find(card, function(d) return d.text == "Abra" and d.ink == MomentView.COL.grey end), "the sent one in grey")
check(find(card, function(d) return d.text == "Muscle" and d.ink == MomentView.COL.ink end), "the received in ink")
check(find(card, smallIs("OT Mike")), "the OT")
check(find(card, smallIs("Gold Berry")), "the held item")
check(find(card, smallIs("Take good care of Muscle.")), "the farewell line")
check(find(card, smallIs(MomentView.NEXT)), "A Next")
check(find(card, function(d) return d.call == "arrow" end), "the arrow")
inside(card)
local long = TradeView.card({ given = given, received = TradeView.side({ nickname = "Thunderbolt", level = 5 }, {}) })
local name = find(long, function(d) return d.text and d.x > 80 end)
check(name and #name.text <= 10, "a long name fits the half (" .. tostring(name and name.text) .. ")")
check(not find(long, function(d) return d.small == "Gold Berry" end), "no item: no line")
eq(TradeView.farewell(nil, "Muscle"), "Take good care of Muscle!", "our line without the engine's")

-- ------------------------------------------------------------ the screen's flow
local TradeAnimView = require("src.ui.gen2.TradeAnim")
local Anim = require("src.core.gen2.TradeAnim")
check(TradeView.apply({}, { root = "", data = function() return {} end }, nil), "the patches go on")
local pressed = {}
local game = { data = { pokemon = { ABRA = { name = "ABRA", dex = 63 }, MACHOP = { name = "MACHOP", dex = 66 } } },
  input = { wasPressed = function(_, k) return pressed[k] == true end } }
local function screen()
  local done = {}
  local s = TradeAnimView.new(game, { given = abra, received = machop, row = { otName = "MIKE", otId = 37460 },
    save = { player = { name = "Kris", id = 1 } }, eventTables = { tradeTexts = {} },
    onDone = function() done.count = (done.count or 0) + 1 end })
  return s, done
end
do
  local s, done = screen()
  for _ = 1, Anim.TOTAL + 10 do s:update(1 / 60) end
  check(s.cartCardView ~= nil, "the animation ends on the card")
  check(not done.count, "the conversation waits for the card")
  eq(s.cartCardView.received.name, "Muscle", "the received side")
  eq(s.cartCardView.line, "Take good care of Muscle!", "a line without the engine's text")
  s:update(1 / 60)
  check(not done.count, "no press, no close")
  pressed = { a = true }
  s:update(1 / 60)
  pressed = {}
  eq(done.count, 1, "A closes it, once")
  s:update(1 / 60)
  eq(done.count, 1, "and only once")
end
do
  local s, done = screen()
  for _ = 1, 30 do s:update(1 / 60) end
  pressed = { b = true }
  s:update(1 / 60)
  pressed = {}
  check(s.cartCardView ~= nil and not done.count, "B skips to the card")
  pressed = { b = true }
  s:update(1 / 60)
  pressed = {}
  eq(done.count, 1, "B closes it")
end

print(("polished cart trade view: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
