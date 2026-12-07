-- The bag's screen (docs/dev/bag-plan.md, PR 2): ui/BagView.lua's pure
-- parts, ui/BagIcons.lua and ui/Pack.lua's model patches, without LOVE.
-- The real run is cart/tests/drivers/screens.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local BagView = require("cart.runtime.ui.BagView")
local BagIcons = require("cart.runtime.ui.BagIcons")
local SmallFont = require("cart.runtime.ui.SmallFont")
local Pack = dofile("cart/runtime/ui/Pack.lua")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ---------------------------------------------------------------- the tiles

local ORDER = { "ITEM", "HELD", "MEDICINE", "BALL", "TM_HM", "BERRIES", "KEY_ITEM" }
for _, id in ipairs(ORDER) do
  local icon = BagIcons.lookup(id)
  check(BagIcons.valid(icon.rows), id .. ": a 10x10 drawing")
  check(SmallFont.width(icon.name) <= BagView.OPEN_W - BagView.NAME_DX - 1,
    id .. ": its name fits the open tile (" .. icon.name .. ")")
end
eq(BagIcons.lookup("MOD_POCKET").name, "MOD_POCKET", "a pocket the cart does not know: its id")
check(BagIcons.lookup("MOD_POCKET").rows == nil, "and no drawing")

for _, label in ipairs({ "100%", "MAX", "\xe2\x98\x85\xe2\x98\x85\xe2\x98\x85", "7%" }) do
  for c in SmallFont.chars(label) do check(SmallFont.GLYPHS[c] or c == " ", "the small font has " .. c) end
  check(BagView.tagWidth(label) <= BagView.CELL - 1, "CATCH RATE's tag fits a grid cell: " .. label)
end
eq(BagView.tagWidth(nil), 0, "no tag: no width")

-- ---------------------------------------------------------------- the bar

local pockets = {}
for i, id in ipairs(ORDER) do pockets[i] = { id = id } end
for open = 1, #ORDER do
  local bar = BagView.barLayout(pockets, open)
  eq(#bar, 7, "seven tiles")
  local last = bar[#bar]
  check(last.x + last.w <= BagView.W - 1, "the bar fits the screen with pocket " .. open .. " open")
  eq(bar[open].w, BagView.OPEN_W, "the open pocket is the wide tile")
  eq(bar[open == 1 and 2 or 1].w, BagView.TILE_W, "the others are narrow")
end

-- ---------------------------------------------------------------- descriptions

eq(BagView.plain("Restores HP during<NEXT>battle. (Hold)", "HELD"), "Restores HP during battle.",
  "\"(Hold)\" is cut in HELD ITEMS")
eq(BagView.plain("A self-restore item.<NEXT>(10HP, Hold)", "BERRIES"), "A self-restore item. (10HP, Hold)",
  "and kept elsewhere")
eq(BagView.plain("Repels weak Poké-<NEXT>mon for 100 steps.", "ITEM"), "Repels weak Pokémon for 100 steps.",
  "a word cut over the two lines is one word")
eq(BagView.plain("Powers up Fire-<NEXT>type moves.", "HELD"), "Powers up Fire-type moves.",
  "a compound keeps its hyphen")
eq(BagView.plain("One\nTwo", "ITEM"), "One Two", "a hand-written line break")
local lines = BagView.describe("Powers up Fire-<NEXT>type moves.", "HELD")
eq(#lines, 1, "a short description is one line")
local logged = {}
local long = "word word word word word word word word word word word word word word word word word word"
lines = BagView.describe(long, "ITEM", 2, BagView.DESC_W, function(...) logged[#logged + 1] = select(2, ...) end)
eq(#lines, 2, "a long one is cut to two lines")
check(lines[2]:sub(-1) == ".", "the cut line ends in a stop")
for _, l in ipairs(lines) do check(SmallFont.width(l) <= BagView.DESC_W, "a line fits: " .. l) end
eq(#logged, 1, "the cut is logged")
BagView.describe(long, "ITEM", 2, BagView.DESC_W, function() logged[#logged + 1] = "again" end)
eq(#logged, 1, "once")
eq(#BagView.describe(long, "ITEM", 3, 148), 3, "the grid's three lines")

-- ---------------------------------------------------------------- the cards

local menu = {
  items = {
    LEFTOVERS = { name = "Leftovers", description = "Restores HP during<NEXT>battle. (Hold)" },
    TM_DIG = { name = "TM28", tmLabel = "TM28", teaches = "DIG", description = "item text" },
    BICYCLE = { name = "Bicycle", description = "A bike." },
  },
  game = { data = { moves = { DIG = { description = "1st turn: Burrow<NEXT>2nd turn: Attack" } } } },
}
local card = BagView.card(menu, { id = "LEFTOVERS", name = "Leftovers", count = 3, showCount = true }, "HELD")
eq(card.name .. "/" .. card.right .. "/" .. card.lines[1], "Leftovers/\xc3\x973/Restores HP during battle.",
  "a held item's card")
card = BagView.card(menu, { id = "TM_DIG", name = "TM28", teaches = "Dig", tmhmLabel = "28", count = 1 }, "TM_HM")
eq(card.name .. "/" .. card.right, "Dig/TM28", "a TM's card: the move's name, the TM's number at the right")
eq(table.concat(card.lines, " "), "1st turn: Burrow 2nd turn: Attack", "and the move's description")
card = BagView.card(menu, { id = "BICYCLE", name = "Bicycle", count = 1 }, "KEY_ITEM")
eq(card.right, nil, "no quantity on a key item")

menu.rows = {}
for i = 1, 8 do menu.rows[i] = { id = "R" .. i } end
menu.scroll, menu.index = 3, 6
local view = BagView.cards(menu)
eq(#view, 5, "five cards in view")
eq(view[1].index .. "/" .. view[1].y, "4/21", "from the scroll, at y 21")
eq(view[5].y, 21 + 4 * 24, "24 px apart")
check(view[3].picked and not view[2].picked, "the cursor's card is picked")
menu.scroll = 6
eq(#BagView.cards(menu), 2, "fewer at the end")
check(BagView.hollow({ submenu = {} }) and not BagView.hollow({})
    and not BagView.hollow({ switching = 1, message = {} }),
  "the cursor is hollow under a submenu, not while moving")

-- ---------------------------------------------------------------- no Cancel

local calls = 0
local PackMenu = {
  total = function() return 99 end, isCancel = function() return true end,
  rebuild = function() calls = calls + 1 end,
  ensureVisible = function() end, stepCursor = function() end, update = function() end,
}
Pack.patchModel(PackMenu)
local m = setmetatable({ rows = {}, index = 1 }, { __index = PackMenu })
eq(m:total(), 1, "an empty pocket: one place for the cursor")
eq(m:isCancel(), false, "and no Cancel")
m.rows = { 1, 2, 3 }
eq(m:total(), 3, "the rows alone")
m.index = 4
m:rebuild()
eq(m.index .. "/" .. calls, "3/1", "rebuild keeps the cursor on the last row")
Pack.patchModel(PackMenu)
m:rebuild()
eq(calls, 2, "patched once")

-- ---------------------------------------------------------------- the grid (PR 3)

eq(BagView.view(nil) .. "/" .. BagView.view({}) .. "/" .. BagView.view({ gleamingBagView = "grid" }),
  "cards/cards/grid", "cards unless the save says grid")
eq(BagView.view({ gleamingBagView = "odd" }), "cards", "a value it does not know is cards")
local save = {}
eq(BagView.toggle(save) .. "/" .. BagView.toggle(save), "grid/cards", "View switches, in the save")

-- The cursor in pockets of 1, 6, 7 and 19 items.
local function steps(index, total)
  return table.concat({ BagView.gridStep(index, total, -1), BagView.gridStep(index, total, 1),
    tostring(BagView.gridSide(index, total, -1)), tostring(BagView.gridSide(index, total, 1)) }, ",")
end
eq(steps(1, 1), "1,1,nil,nil", "1 item: up/down stay, left/right change pocket")
eq(steps(1, 0), "1,1,nil,nil", "an empty pocket")
eq(steps(3, 6), "3,3,2,4", "6 items: one row")
eq(steps(6, 6), "6,6,5,nil", "the last column: right changes pocket")
eq(steps(5, 7), "5,7,4,6", "7 items: down onto a short row goes to its last cell")
eq(steps(7, 7), "1,7,nil,nil", "the short row's only cell")
eq(steps(14, 19), "8,19,13,15", "19 items: down onto the short last row")
eq(steps(19, 19), "13,19,nil,nil", "the last cell")
eq(steps(18, 19), "12,19,17,nil", "a full row's end: down onto the short row's last cell")

-- The scroll, by rows of six, three rows in view.
eq(BagView.gridScroll(1, 19, 0), 0, "the first row: no scroll")
eq(BagView.gridScroll(18, 19, 0), 0, "the third row still in view")
eq(BagView.gridScroll(19, 19, 0), 6, "the fourth row scrolls one row")
eq(BagView.gridScroll(2, 19, 6), 0, "back up")
eq(BagView.gridScroll(7, 19, 6), 6, "a row in view does not move it")
eq(BagView.gridScroll(5, 7, 30), 0, "a scroll past the end is pulled back")
eq(BagView.gridScroll(1, 0, 0), 0, "an empty pocket")

local cells = BagView.cells({ rows = { 1, 2, 3, 4, 5, 6, 7 }, scroll = 0, index = 7 })
eq(#cells, 18, "eighteen cells")
eq(cells[7].x .. "/" .. cells[7].y, BagView.GRID_X .. "/" .. (BagView.GRID_Y + BagView.CELL),
  "the seventh on the second row")
check(cells[7].picked and not cells[8].row, "the picked cell, then empty ones")
check(BagView.GRID_Y + 3 * BagView.CELL <= BagView.FOOT_Y, "the grid ends above the footer")
check(BagView.GRID_X + 6 * BagView.CELL <= BagView.W, "and inside the screen")

-- The model in the grid: the patched ensureVisible, stepCursor and update.
local GridMenu = {
  ensureVisible = function() error("cards") end, stepCursor = function() error("cards") end,
  update = function(self) self.engineUpdate = (self.engineUpdate or 0) + 1 end,
  total = function() return 0 end, isCancel = function() return true end, rebuild = function() end,
}
Pack.patchModel(GridMenu)
local pressed
local g = setmetatable({ save = { gleamingBagView = "grid" }, index = 6, scroll = 0, rows = {},
  game = { input = { wasPressed = function(_, k) return k == pressed end } } }, { __index = GridMenu })
for i = 1, 19 do g.rows[i] = { id = i } end
g:stepCursor(1)
eq(g.index .. "/" .. g.scroll, "12/0", "down: a row")
g:stepCursor(1); g:stepCursor(1)
eq(g.index .. "/" .. g.scroll, "19/6", "down to the short last row scrolls")
pressed = "left"; g:update(0)
eq(g.index .. "/" .. tostring(g.engineUpdate), "19/1", "left on a row's first cell: the engine's pocket change")
g.index = 14; pressed = "right"; g:update(0)
eq(g.index .. "/" .. tostring(g.engineUpdate), "15/1", "right: a cell, not the pocket")
g.index = 18; g.switching = 3; g.message = {}; g:update(0)
eq(g.index .. "/" .. tostring(g.engineUpdate), "18/1", "at a row's end mid-move: nothing")
g.switching, g.message = nil, nil
g.save.gleamingBagView = "cards"
check(not pcall(g.stepCursor, g, 1), "in cards the engine's own cursor")

print(("polished_cart_pack_test: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
