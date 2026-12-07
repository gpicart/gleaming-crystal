-- Left and right turn a page in the long lists (ui/PageJump.lua): the pure
-- step, and each list that takes it, without LOVE.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local PageJump = require("cart.runtime.ui.PageJump")
local MartView = require("cart.runtime.ui.MartView")
local ScrollMenu = require("cart.runtime.ui.ScrollMenu")
local ApricornMenu = require("cart.runtime.ui.ApricornMenu")
local Shop = require("cart.runtime.ui.FurnitureShop")
local Patch = require("cart.runtime.Patch")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ---------------------------------------------------------------- the step

local function step(index, scroll, total, view, dir)
  local to, s = PageJump.step(index, scroll, total, view, dir)
  return tostring(to) .. "/" .. tostring(s)
end
eq(step(1, 0, 20, 5, 1), "6/5", "right from the top: the next page's first row")
eq(step(3, 0, 20, 5, 1), "8/5", "the cursor keeps its place on the screen")
eq(step(8, 5, 20, 5, -1), "3/0", "left: the page before")
eq(step(14, 12, 20, 5, 1), "19/15", "the last page: the window stops at the end")
eq(step(18, 15, 20, 5, 1), "20/15", "on the last page: the last row")
eq(step(20, 15, 20, 5, 1), "nil/nil", "at the end: nothing")
eq(step(3, 0, 20, 5, -1), "1/0", "on the first page: the first row")
eq(step(1, 0, 20, 5, -1), "nil/nil", "at the top: nothing")
eq(step(2, 0, 4, 5, 1), "4/0", "a list shorter than a page: the last row")
eq(step(1, 0, 0, 5, 1), "nil/nil", "an empty list")
eq(step(7, 3, 20, 5, -1), "2/0", "the window never goes above the top")
-- Every reachable state keeps the cursor in view.
for total = 1, 30 do
  for view = 1, 8 do
    local index, scroll = 1, 0
    for _, dir in ipairs({ 1, 1, 1, -1, 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1, -1, -1 }) do
      local to, s = PageJump.step(index, scroll, total, view, dir)
      if to then index, scroll = to, s end
      check(index >= 1 and index <= total and index > scroll and index <= scroll + view
        and scroll >= 0 and scroll <= math.max(0, total - view),
        ("in view (total %d, view %d)"):format(total, view))
    end
  end
end

local function keys(name) return function(k) return k == name end end
eq(PageJump.dir(keys("left")), -1, "left")
eq(PageJump.dir(keys("right")), 1, "right")
eq(PageJump.dir(keys("up")), nil, "up is not a page")

-- ---------------------------------------------------------------- the marts

local function input(name) return { wasPressed = function(_, k) return k == name end } end
local Model = { total = function() return 0 end, isCancel = function() return true end,
  ensureVisible = function() end, updateBuy = function(self) self.engineBuy = true end }
MartView.patchModel(Model, Patch)
local function mart(n, extra)
  local entries = {}
  for i = 1, n do entries[i] = { id = "ITEM" .. i, price = 100 } end
  local m = setmetatable({ entries = entries, index = 1, scroll = 0, phase = "buy" }, { __index = Model })
  for k, v in pairs(extra or {}) do m[k] = v end
  return m
end
local m = mart(17)
m:updateBuy(input("right")); eq(m.index .. "/" .. m.scroll, "6/5", "a mart: right turns five cards")
m:updateBuy(input("right")); m:updateBuy(input("right")); m:updateBuy(input("right"))
eq(m.index .. "/" .. m.scroll, "17/12", "a mart: the last card, no Cancel row")
m:updateBuy(input("left")); eq(m.index .. "/" .. m.scroll, "12/7", "a mart: left")
eq(m.engineBuy, nil, "the engine's list never sees left and right")
m:updateBuy(input("down")); eq(m.engineBuy, true, "up, down, A and B are the engine's")
local p = mart(6, { cartPrize = { shelf = "TM" } })
p:updateBuy(input("right"))
eq(p.index, 1, "the prize counters keep left and right for their shelves")
eq(p.engineBuy, true, "... passed on to PrizeCorner's wrap")

-- ---------------------------------------------------------------- the menus

local labels = {}
for i = 1, 9 do labels[i] = "ROW" .. i end
local sm = ScrollMenu.new(nil, { labels = labels })
eq(ScrollMenu.step(sm, keys("right")), nil, "a scroll menu: right answers nothing")
eq(sm.index .. "/" .. sm.scroll, "6/4", "a scroll menu: a page of five")
ScrollMenu.step(sm, keys("right")); eq(sm.index, 9, "a scroll menu: the last row")
ScrollMenu.step(sm, keys("left")); ScrollMenu.step(sm, keys("left")); eq(sm.index, 1, "a scroll menu: the first row")

local am = { rows = { 1, 2, 3, 4, 5, 6, 7 }, index = 1, scroll = 0 }
eq(ApricornMenu.step(am, keys("right")), nil, "the Apricorn menu: right answers nothing")
eq(am.index .. "/" .. am.scroll, "4/3", "the Apricorn menu: a page of three")
ApricornMenu.step(am, keys("right")); ApricornMenu.step(am, keys("right"))
eq(am.index, 8, "the Apricorn menu: Cancel last")

local rows = {}
for i = 1, 20 do rows[i] = { id = "P" .. i, name = "Piece " .. i, price = 1000 } end
local shop = Shop.new(nil, { rows = function() return rows end })
shop:press("right"); eq(shop.index .. "/" .. shop.offset, "9/8", "the furniture: a page of eight")
shop:press("right"); shop:press("right"); eq(shop.index .. "/" .. shop.offset, "20/12", "the furniture: the last piece")
shop:press("left"); eq(shop.index .. "/" .. shop.offset, "12/4", "the furniture: left")
check(not shop.done and not shop.last, "the furniture: a page buys nothing")

-- ---------------------------------------------------------------- the item PC

local ItemPcMenu = require("src.ui.gen2.ItemPcMenu")
require("cart.runtime.ui.PcItemsView").apply(Patch)
local function pc(n, extra)
  local r = {}
  for i = 1, n do r[i] = { id = "ITEM" .. i, count = 1, slot = i } end
  local key
  local menu = setmetatable({ rows = r, listIndex = 1, scroll = 0, phase = "withdraw",
    game = { input = { wasPressed = function(_, k) return k == key end } } }, { __index = ItemPcMenu })
  for k, v in pairs(extra or {}) do menu[k] = v end
  return menu, function(k) key = k; menu:update(0) end
end
local pm, press = pc(10)
press("right"); eq(pm.listIndex .. "/" .. pm.scroll, "5/4", "the item PC: a page of four")
press("right"); press("right"); eq(pm.listIndex, 11, "the item PC: Cancel last")
press("left"); eq(pm.listIndex .. "/" .. pm.scroll, "7/3", "the item PC: left")
local tm, tpress = pc(10, { phase = "toss" })
tpress("right"); eq(tm.listIndex, 5, "the item PC: Toss too")
local sw, spress = pc(10, { switching = 2 })
spress("right"); eq(sw.listIndex .. "/" .. tostring(sw.switching), "5/2", "the item PC: while moving a stack")
local q, qpress = pc(10, { qtyState = { qty = 1, max = 30 } })
qpress("right"); eq(q.qtyState.qty .. "/" .. q.listIndex, "11/1", "the item PC: the quantity box keeps ten at a time")

print(("polished cart pagejump: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
