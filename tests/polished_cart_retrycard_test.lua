-- The retry card (cart/runtime/ui/RetryCard.lua) and the item PC's cards
-- (cart/runtime/ui/PcItemsView.lua), docs/dev/last-screens-plan.md
-- PR 2, without LOVE.  The real runs are cart/tests/drivers/autosave.lua
-- and itempc.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local RetryCard = require("cart.runtime.ui.RetryCard")
local PcItemsView = require("cart.runtime.ui.PcItemsView")
local BagIcons = require("cart.runtime.ui.BagIcons")
local BagView = require("cart.runtime.ui.BagView")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the retry
local function keys(list)
  local set = {}
  for _, k in ipairs(list) do set[k] = true end
  return function(k) return set[k] == true end
end
local state = { index = 1 }
eq(RetryCard.step(state, keys({ "b" })), nil, "B answers nothing")
eq(RetryCard.step(state, keys({ "a" })), true, "A on Try again: true")
eq(RetryCard.step(state, keys({ "down" })), nil, "down moves")
eq(state.index, 2, "to Give up")
eq(RetryCard.step(state, keys({ "a" })), false, "A on Give up: false")
RetryCard.step(state, keys({ "up" }))
eq(state.index, 1, "up wraps back")
eq(RetryCard.mixed("BLACKTHORN GYM"), "Blackthorn Gym", "mixed case by word")
eq(RetryCard.mixed("Route 29"), "Route 29", "mixed case kept")
eq(RetryCard.name("Leader Falkner", "Leader", 10), "Falkner", "the class taken off the name")
eq(RetryCard.name("CLAIR", "LEADER", 10), "Clair", "a bare name")
eq(RetryCard.name("Lancelotte Fitz", "", 10), "Lancelotte", "cut to the room")
eq(RetryCard.leftLine(1), "Last Pok\xc3\xa9mon left", "the last one")
eq(RetryCard.leftLine(3), "3 Pok\xc3\xa9mon left", "more than one")
local list = RetryCard.list({ name = "Clair", class = "Leader", place = "Blackthorn Gym", left = 1,
  active = { name = "KINGDRA", hp = 20, max = 100 } }, 1)
local found, hp = {}, nil
for _, d in ipairs(list) do
  if d.small then found[d.small] = true end
  if d.text then found[d.text] = true end
  if d.hp then hp = d.hp end
end
check(found.Clair and found.Leader and found["Blackthorn Gym"] and found.Kingdra, "the card's lines")
check(found["Try again"] and found["Give up"] and found["Back to before the battle"] and found["Black out as usual"],
  "the buttons say what they do")
eq(hp, 0.2, "the HP bar")
check(BagIcons.valid(BagIcons.lookup("RETRY").rows), "the Defeated tile")

-- ------------------------------------------------------------ the item PC
local rows = {}
for i = 1, 6 do rows[i] = { id = "POTION", name = "Potion", count = i } end
local cards = PcItemsView.cards({ rows = rows, scroll = 0, listIndex = 2 })
eq(#cards, 4, "four cards, the engine's window")
check(cards[2].picked and not cards[1].picked, "the cursor's card")
eq(cards[1].y, BagView.CARD_Y, "from the bag's first card")
cards = PcItemsView.cards({ rows = rows, scroll = 3, listIndex = 7 })
eq(#cards, 4, "scrolled: still four")
check(cards[4].cancel and cards[4].picked and cards[4].row.showCount == false, "the Cancel row last, no count")
cards = PcItemsView.cards({ rows = {}, scroll = 0, listIndex = 1 })
check(#cards == 1 and cards[1].cancel, "an empty PC: Cancel alone")
local bar = PcItemsView.bar({ rows = rows, phase = "toss", capacity = 50 })
eq(bar.count, "6/50", "the stacks in use")
eq(bar.tag.label, "Toss", "the Toss tag")
eq(PcItemsView.bar({ rows = {}, phase = "withdraw" }).tag.label, "Withdraw", "the Withdraw tag")
check(BagIcons.valid(BagIcons.lookup("ITEM_PC").rows), "the Item PC tile")

print(("polished_cart_retrycard_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
