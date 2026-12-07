-- Bill's PC boxes drawn in pixels (ui/BoxView.lua, docs/dev/pc-boxes-plan.md),
-- without LOVE: the bar, the grid, the party strip, the cursor, the card.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local BoxView = require("cart.runtime.ui.BoxView")
local SmallFont = require("cart.runtime.ui.SmallFont")
local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- The grid: five columns of 19 px, four rows 20 px apart from y 22.
local x, y = BoxView.cellXY(1)
check(x == 0 and y == 22, "cell 1 at (0,22)")
x, y = BoxView.cellXY(5)
check(x == 76 and y == 22, "cell 5 ends the first row")
x, y = BoxView.cellXY(20)
check(x == 76 and y == 82 and y + BoxView.CELL <= 101, "cell 20 ends at y 101")
x, y = BoxView.partyXY(6)
check(x == 80 and y == 119 and x + BoxView.PARTY_W <= BoxView.LEFT_W, "party 6 inside the left 96 px")

-- The bar: the name centred between the arrows, cut to the gap.
local name, nx = BoxView.boxName("Box 1")
eq(name, "Box 1", "a short name")
eq(nx, BoxView.NAME_X + math.floor((45 - SmallFont.width("Box 1")) / 2), "centred")
name = BoxView.boxName("MMMMMMMMMMMM")
check(SmallFont.width(name) <= BoxView.NAME_W, "a wide name is cut")
local pill = BoxView.pill(2)
check(pill.label == "Item" and pill.x + pill.w - 1 == BoxView.PILL_RIGHT, "the Item pill right-aligned")
check(pill.selX + SmallFont.width("SEL") < pill.x, "SEL before the pill")

-- The card: the name line over MonCard's card, everything on screen.
eq(BoxView.nameLine("Typhlosion"), "Typhlosion", "the widest species fits")
check(SmallFont.width(BoxView.nameLine("MMMMMMMMMM")) <= BoxView.NAME_LINE_W, "a wide nickname is cut")
local list = BoxView.cardList({ name = "Noctowl", gender = "male", level = 29, types = { "NORMAL", "FLYING" },
  itemName = "Black Glasses", moves = { "Hypnosis", "Peck", "Confusion", "Reflect" } }, {})
local lowest, pic, gender = 0, nil, nil
for _, d in ipairs(list) do
  if d.small then lowest = math.max(lowest, d.y + 7) end
  if d.call == "pic" then pic = d end
  if d.small == "\xe2\x99\x82" then gender = d end
end
check(pic and pic.x == BoxView.PIC_X and pic.y == BoxView.PIC_Y, "the picture at (100,30)")
check(lowest <= BoxView.H, ("two types, an item and four moves fit (%d)"):format(lowest))
check(gender and gender.x + 4 <= BoxView.CARD_RIGHT - 2, "the gender at the right edge")
local empty = BoxView.cardList({ empty = true }, {})
eq(empty[#empty].small, "Empty", "an empty cell's card")
local named = BoxView.cardList({ box = "Box 1", count = "3/20" }, {})
eq(named[#named].small, "3/20", "the name's card: the count")

-- The layout.
local mon, other = { species = "A" }, { species = "B" }
local view = { name = "Box 1", cells = { [1] = { mon = mon, item = "BERRY" }, [7] = { mon = other } },
  party = { { mon = other } }, partyCount = 1, mode = 0, pick = { box = 1, slot = 7 },
  card = { name = "B", types = { "FIRE" }, level = 5, moves = { "Ember" } } }
local l = BoxView.layout(view)
eq(#l.grid, 20, "20 cells")
check(l.grid[1].item == "BERRY" and l.grid[2].mon == nil, "a cell's item, an empty cell")
check(l.cursor and l.cursor.x == 19 and l.cursor.y == 42, "the cursor on cell 7")
eq(l.cursor.colour, BoxView.MODES[0].colour, "the menu mode's red")
check(l.pill and l.pill.label == "Menu", "the mode's pill")
check(l.pack == nil, "no pack outside the item mode")
check(not l.name.lit, "the arrows dim off the name")
view.pick, view.arrows = { name = true }, true
l = BoxView.layout(view)
check(l.name.lit and l.cursor.tile, "on the name: lit arrows, the tile outlined")
view.pick, view.packShown, view.mode = { bag = true }, true, 2
l = BoxView.layout(view)
check(l.pack and l.cursor.x == BoxView.PACK_X, "the pack's tile, picked")
eq(l.cursor.colour, BoxView.MODES[2].colour, "the item mode's orange")
view.pick, view.mode, view.heldMon = { box = 0, slot = 3 }, 1, mon
l = BoxView.layout(view)
check(l.heldMon and l.heldMon.y == BoxView.PARTY_CELL_Y + 1 - BoxView.HELD_LIFT, "the held mon 4 px above its cell")
view.heldMon, view.heldItemId = nil, "BERRY"
l = BoxView.layout(view)
check(l.heldItem and l.heldItem.item == "BERRY", "the held item's mark on the cell")
view.cursorShown, view.modeShown = false, false
l = BoxView.layout(view)
check(l.cursor == nil and l.pill == nil, "a text up: no cursor, no pill")

-- The theme's tile (decision 8): white text reads on it.
local white = BoxView.themeColour({ border = { 248, 248, 248 } })
check(BoxView.lum(white) <= BoxView.TILE_MAX_LUM, "a white border darkened")
local black = BoxView.themeColour({ border = { 0, 0, 0 } })
check(BoxView.lum(black) >= 40, "a black border lifted off the bar")
local green = BoxView.themeColour({ border = { 58, 150, 84 } })
check(green[1] == 58 and green[2] == 150, "a mid colour kept")
eq(BoxView.themeColour({}), BoxView.DEFAULT_TILE, "no theme: the default")
-- Pokerus's badge on the picture.
local rus
for _, d in ipairs(BoxView.cardList({ name = "A", types = {}, moves = {}, pokerus = "infected" }, {})) do
  if d.small == BoxView.POKERUS then rus = d end
end
check(rus and rus.x > BoxView.PIC_X and rus.y > BoxView.PIC_Y, "PKRS on the picture's corner")

print(("boxview: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
