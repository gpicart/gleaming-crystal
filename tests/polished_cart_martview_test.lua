-- The mart's buy screen (docs/dev/mart-plan.md, PR 1): ui/MartView.lua's
-- pure parts and its model patches, without LOVE.  The real run is
-- cart/tests/drivers/debts11.lua (and items.lua, bpmart.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local MartView = require("cart.runtime.ui.MartView")
local BagIcons = require("cart.runtime.ui.BagIcons")
local BagView = require("cart.runtime.ui.BagView")
local SmallFont = require("cart.runtime.ui.SmallFont")
local Patch = require("cart.runtime.Patch")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local YEN = "\xc2\xa5"

-- ---------------------------------------------------------------- the pill

for kind, name in pairs(MartView.NAMES) do
  for c in SmallFont.chars(name) do check(SmallFont.GLYPHS[c] or c == " ", kind .. ": the small font has " .. c) end
  check(15 + SmallFont.width(name) + 5 + 3 < 156 - 7 * 8, kind .. ": the pill clears a seven-letter balance")
end
check(BagIcons.valid(BagIcons.lookup("MART").rows), "the basket: a 10x10 drawing")
eq(MartView.pill({ martType = "STANDARD" }).name, "Pok\xc3\xa9 Mart", "the standard mart")
eq(MartView.pill({ martType = "STANDARD", cartTmMart = true }).name, "TM Corner", "a TM counter")
eq(MartView.pill({ martType = "BITTER", candyShop = true }).name, "Candy Shop", "the candy shop")
eq(MartView.pill({ martType = "BITTER" }).name, "Herb Shop", "the herb shop")
eq(MartView.pill({ martType = "BARGAIN" }).name, "Bargains", "the bargain shop")
eq(MartView.pill({ martType = "BP" }).name, "Exchange", "a Battle Point counter")
eq(MartView.pill({ martType = "BP" }).colour, MartView.COLOURS.purple, "purple")
eq(MartView.pill({ martType = "STANDARD" }).colour, MartView.COLOURS.blue, "blue")
eq(MartView.pill({ martType = "MOD_KIND" }).name, "Pok\xc3\xa9 Mart", "a kind the cart does not know")

-- ---------------------------------------------------------------- a card

local moves = { PROTECT = { name = "Protect", description = "Foils attack that<NEXT>turn. It may fail." } }
local items = {
  POTION = { pocket = "MEDICINE", description = "Restores Pok\xc3\xa9mon HP<NEXT>by 20." },
  POKE_BALL = { pocket = "BALL", description = "An item for<NEXT>catching Pok\xc3\xa9mon." },
  TM_PROTECT = { pocket = "TM_HM", teaches = "PROTECT", tmLabel = "TM17", name = "TM17" },
  NUGGET = { pocket = "ITEM", description = "A nugget of pure gold. Can be sold at a high price." },
}
local function menu(opts)
  local m = { items = items, game = { data = { moves = moves } }, save = { inventory = opts.inventory or {},
    player = { money = opts.money or 3000 } }, entries = opts.entries or {}, index = opts.index or 1,
    scroll = opts.scroll or 0, phase = opts.phase or "buy", martType = opts.martType or "STANDARD" }
  m.money = function(self) return self.save.player.money end
  m.cartPriceText, m.cartMoneyText = opts.price, opts.moneyText
  return m
end
local width = function(c) return #c.price * 8 end

local m = menu({ inventory = { POTION = 12 } })
local potion = MartView.card(m, { id = "POTION", name = "Potion", price = 200 }, { priceWidth = width })
eq(potion.name, "Potion", "an item's name")
eq(potion.held, 12, "how many you hold")
eq(MartView.HELD_COLOUR, MartView.COLOURS.blue, "the held count is drawn in the mart's blue")
eq(potion.corner, nil, "no corner text")
eq(potion.price, YEN .. "200", "the yen, trimmed")
eq(potion.poor, false, "affordable")
eq(potion.dim, false, "the name in ink")
eq(potion.tag, nil, "no tag")
eq(potion.lines[1], "Restores Pok\xc3\xa9mon HP by 20.", "the description in one line")

local ball = MartView.card(m, { id = "POKE_BALL", name = "Pok\xc3\xa9 Ball", price = 200 }, { priceWidth = width })
eq(ball.held, nil, "nothing held: no count")

local poor = MartView.card(menu({ money = 100 }), { id = "POTION", name = "Potion", price = 200 }, { priceWidth = width })
eq(poor.poor, true, "a price you cannot pay is red")
eq(poor.dim, true, "and the name grey")

local tm = MartView.card(menu({ money = 8200 }), { id = "TM_PROTECT", name = "TM17", price = 10000 },
  { priceWidth = width })
eq(tm.name, "Protect", "a TM is named after its move")
eq(tm.corner, "TM17", "its number at the top right")
eq(tm.held, nil, "no count for a TM")
eq(tm.poor, true, "unaffordable")
eq(tm.lines[1], "Foils attack that turn. It", "the move's description")
eq(tm.lines[2], "may fail.", "its second line")
local owned = MartView.card(menu({ inventory = { TM_PROTECT = 1 } }), { id = "TM_PROTECT", name = "TM17", price = 10000 },
  { priceWidth = width })
eq(owned.tag and owned.tag.label, "Owned", "an owned TM says Owned")
eq(owned.poor, false, "not red")
eq(owned.dim, true, "its name grey")

local sold = MartView.card(menu({}), { id = "NUGGET", name = "Nugget", price = 2000, soldOut = true },
  { priceWidth = width })
eq(sold.tag and sold.tag.label, "Sold out", "a sold-out bargain")
eq(sold.dim, true, "its name grey")

local bp = menu({ martType = "BP", money = 120, price = function(n) return (" %3d BP"):format(n) end,
  moneyText = function(n) return ("%5d BP"):format(n) end })
local rev = MartView.card(bp, { id = "POTION", name = "Potion", price = 16 }, { priceWidth = width })
eq(rev.price, "16 BP", "a Battle Point price, trimmed")
eq(MartView.moneyText(bp, 120), "120 BP", "the balance, trimmed")
eq(MartView.card(bp, { id = "POTION", name = "Potion", price = 200 }).poor, true, "200 BP with 120 is red")

-- A long name and a five-digit price: the second line stops before it.
local long = MartView.card(menu({ money = 99999 }), { id = "NUGGET", name = "Twelve Lette", price = 10000 },
  { priceWidth = width })
check(#long.lines == 2, "two lines")
local priceX = MartView.RIGHT - #long.price * 8
check(MartView.TEXT_X + SmallFont.width(long.lines[2]) <= priceX - MartView.PRICE_GAP,
  "the second line clears the price (" .. long.lines[2] .. ")")
check(SmallFont.width(long.lines[1]) <= MartView.DESC_W, "the first line fits the card")

-- A description too long for its card is cut, and logged once.
local logged = 0
local cut = MartView.lines(("word "):rep(40), "ITEM", 60, function() logged = logged + 1 end)
eq(#cut, 2, "two lines at most")
check(cut[2]:find("%.$") ~= nil, "the cut line ends in a dot")
MartView.lines(("word "):rep(40), "ITEM", 60, function() logged = logged + 1 end)
eq(logged, 1, "logged once")
eq(#MartView.lines("", "ITEM", 60), 0, "no description: no lines")

-- ---------------------------------------------------------------- the rows

local function entries(n)
  local out = {}
  for i = 1, n do out[i] = { id = "POTION", name = "Potion " .. i, price = 200 } end
  return out
end
local list = menu({ entries = entries(12) })
local cards = MartView.cards(list)
eq(#cards, 5, "five cards in view")
eq(cards[1].y, 21, "from y 21")
eq(cards[5].y, 21 + 4 * 24, "24 px apart")
eq(cards[1].picked, true, "the first picked")
list.scroll, list.index = 7, 9
cards = MartView.cards(list)
eq(cards[1].index, 8, "scrolled: the eighth first")
eq(cards[2].picked, true, "the ninth picked")
eq(#cards, 5, "rows 8 to 12")
eq(#MartView.cards(menu({ entries = entries(3) })), 3, "fewer than five rows")

-- The model: no Cancel, five rows, the scroll.
local Model = { total = function() return 99 end, isCancel = function() return true end,
  ensureVisible = function() end, updateBuy = function(self) self.engineBuy = true end }
MartView.patchModel(Model, Patch)
local s = menu({ entries = entries(12) })
setmetatable(s, { __index = Model })
eq(s:total(), 12, "the rows alone")
eq(s:isCancel(), false, "never on Cancel")
eq(MartView.total(menu({})), 1, "an empty list still has a place for the cursor")
s.index = 5; s:ensureVisible(); eq(s.scroll, 0, "the fifth row in view without scrolling")
s.index = 6; s:ensureVisible(); eq(s.scroll, 1, "the sixth scrolls one")
s.index = 12; s:ensureVisible(); eq(s.scroll, 7, "the last: rows 8 to 12")
s.index = 3; s:ensureVisible(); eq(s.scroll, 2, "back up: the third at the top")
local few = menu({ entries = entries(4) })
few.index = 4; MartView.ensureVisible(few); eq(few.scroll, 0, "four rows never scroll")

eq(MartView.hollow({ phase = "buy" }), false, "the cursor solid in the list")
eq(MartView.hollow({ phase = "buyQuantity" }), true, "hollow on the quantity")
eq(MartView.hollow({ phase = "buy", confirm = {} }), true, "hollow on the question")
eq(MartView.hollow({ phase = "buy", message = {} }), true, "hollow on a line")


-- ---------------------------------------------------------------- PR 2

-- The ceiling: what the money pays for, 1 to 99.
eq(MartView.maxQuantity(0, 200), 1, "no money: one (the clerk refuses)")
eq(MartView.maxQuantity(1000, 200), 5, "some money: five")
eq(MartView.maxQuantity(1000, 300), 3, "rounded down")
eq(MartView.maxQuantity(999999, 200), 99, "plenty: 99")
eq(MartView.maxQuantity(500, 0), 99, "free: 99")
local BPMart = require("cart.runtime.BPMart")
eq(BPMart.maxQuantity(120, 16), 7, "the Battle Point counters share the rule")

-- The panel.
local premier = function(def, qty)
  if not (def and def.pocket == "BALL") then return 0 end
  return math.floor(qty / 10)
end
local buying = menu({ money = 3000 })
buying.phase, buying.qtyItem, buying.qty = "buyQuantity", { id = "POKE_BALL", name = "Pok\xc3\xa9 Ball", price = 200 }, 9
local q = MartView.quantity(buying, premier)
eq(q.unit, YEN .. "200 each", "the unit price")
eq(q.totalText, YEN .. "1800", "the total")
eq(q.afterText, "After " .. YEN .. "1200", "the money after")
eq(q.bonus, nil, "nine Balls: no bonus")
eq(q.selling, false, "buying")
buying.qty = 10
eq(MartView.quantity(buying, premier).bonus, "+1 Premier Ball", "ten Balls: one Premier Ball")
buying.qty = 25
eq(MartView.quantity(buying, premier).bonus, "+2 Premier Ball", "twenty-five: two")
buying.qtyItem = { id = "POTION", name = "Potion", price = 200 }
buying.qty = 10
eq(MartView.quantity(buying, premier).bonus, nil, "ten Potions: none")
buying.qty, buying.save.player.money = 1, 100
local short = MartView.quantity(buying, premier)
eq(short.short, true, "short of money")
eq(short.afterText, "Short " .. YEN .. "100", "by how much")

local selling = menu({ money = 3000 })
selling.phase, selling.qtyItem, selling.qty = "sellQuantity", { id = "POTION", name = "Potion", price = 300 }, 3
q = MartView.quantity(selling, premier)
eq(q.selling, true, "selling")
eq(q.unit, YEN .. "150 each", "half the price for one")
eq(q.totalText, YEN .. "450", "the clerk pays")
eq(q.afterText, "After " .. YEN .. "3450", "the money after")
selling.qtyItem, selling.qty = { id = "POKE_BALL", name = "Pok\xc3\xa9 Ball", price = 200 }, 10
eq(MartView.quantity(selling, premier).bonus, nil, "no bonus selling")

local bpq = menu({ martType = "BP", money = 120, price = function(n) return (" %3d BP"):format(n) end })
bpq.phase, bpq.qtyItem, bpq.qty = "buyQuantity", { id = "POTION", name = "Potion", price = 16 }, 2
q = MartView.quantity(bpq, premier)
eq(q.unit, "16 BP each", "a Battle Point unit")
eq(q.totalText, "32 BP", "a Battle Point total")
eq(q.afterText, "After 88 BP", "the points after")
for c in SmallFont.chars("+1 Premier Ball Total After Short " .. YEN .. "0123456789 each BP") do
  check(SmallFont.GLYPHS[c] or c == " ", "the small font has " .. c)
end

-- The sell tags.
local shop = menu({})
shop.items = { POTION = { price = 300 }, BICYCLE = { price = 0, canToss = false }, ODD = { price = 301 } }
eq(MartView.sellTag(shop, "POTION"), YEN .. "150", "a Potion sells for half")
eq(MartView.sellTag(shop, "ODD"), YEN .. "150", "rounded down")
eq(MartView.sellTag(shop, "BICYCLE"), nil, "a key item: no tag")
eq(MartView.sellTag(shop, "NOTHING"), nil, "an unknown item: no tag")
check(BagView.tagWidth(YEN .. "4950") <= 40, "a sell tag stays short")

print(("polished_cart_martview_test: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
