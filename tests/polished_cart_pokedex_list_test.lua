-- The Pokedex's list, redrawn (docs/dev/pokedex-restyle-plan.md, PR 1):
-- cart/runtime/ui/pokedex/ListView.lua's draw list, and the view
-- ui/Pokedex.lua builds for it.  Without LOVE.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local ListView = require("cart.runtime.ui.pokedex.ListView")
local DexList = require("cart.runtime.ui.pokedex.DexList")
local Pokedex = require("cart.runtime.ui.Pokedex")

local passed, total = 0, 0
local function check(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end
local function eq(a, b, label)
  check(a == b, label .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")")
end

local function find(list, pred)
  local out = {}
  for _, d in ipairs(list) do if pred(d) then out[#out + 1] = d end end
  return out
end
local function small(list, text)
  return find(list, function(d) return d.small == text end)[1]
end

-- ------------------------------------------------------------ pure parts

eq(ListView.height(9, true), "0.9 m", "metric height")
eq(ListView.height(9, false), "2'11\"", "Chikorita: 2'11\"")
eq(ListView.height(12, false), "3'11\"", "Bayleef: 3'11\"")
eq(ListView.weight(190, true), "19.0 kg", "metric weight")
eq(ListView.weight(64, false), "14.1 lb", "Chikorita: 14.1 lb")
eq(ListView.weight(158, false), "34.8 lb", "Bayleef: 34.8 lb")
local x, y = ListView.cellXY(5, 4)
check(x == 76 and y == 122, "the last cell at (76, 122)")
check(y + ListView.CELL <= ListView.H, "six rows fit the screen")
check(x + ListView.CELL <= ListView.TRACK_X, "the grid ends before the scroll track")
eq(ListView.modeLabel({ mode = "regional" }), "Johto", "the regional pill")
eq(ListView.modeLabel({ mode = "national" }), "National", "the national pill")
eq(ListView.modeLabel({ mode = "regional", results = 12 }), "Search 12", "a results list's pill")
check(ListView.markY({ rows = 6, offset = 0 }) == nil, "no scroll mark when the list fits")
eq(ListView.markY({ rows = 12, offset = 0 }), ListView.GRID_Y, "the mark at the top")
eq(ListView.markY({ rows = 12, offset = 6 }), ListView.GRID_Y + ListView.ROWS * ListView.ROW_H - 2 - ListView.MARK_H,
  "the mark at the bottom")

-- ------------------------------------------------------------ the draw list

local FIRE, WATER = { 240, 128, 48 }, { 104, 144, 240 }
local colours = { FIRE = FIRE, WATER = WATER }
local function view(current, extra)
  local v = {
    mode = "regional", seen = 62, owned = 41, rows = 12, offset = 0, metric = true,
    pick = { row = 0, col = 4 },
    cells = { [0] = {
      [0] = { number = 1, species = "A", caught = true, mini = "a.png", colors = { { 1, 1, 1 }, { 2, 2, 2 } } },
      [1] = { number = 2, species = "B", caught = false, mini = "b.png", colors = { { 1, 1, 1 }, { 2, 2, 2 } } },
      [2] = { number = 3 },
    } },
    current = current,
  }
  for k, val in pairs(extra or {}) do v[k] = val end
  return v
end

local caught = { species = "QUILAVA", name = "Quilava", number = 5, caught = true, kind = "Volcano",
  height = 9, weight = 190, types = { "FIRE" }, pic = { colors = {} } }
local list = ListView.list(view(caught), colours)
check(find(list, function(d) return d.tile == "DEX" and d.open end)[1] ~= nil, "the Pokedex's tile on the bar")
check(small(list, "Johto") ~= nil, "the mode pill")
local seen = small(list, "Seen 62")
check(seen and seen.x + require("cart.runtime.ui.SmallFont").width("Seen 62") == ListView.COUNT_RIGHT,
  "Seen right-aligned")
check(small(list, "Own 41") ~= nil, "Own")
local minis = find(list, function(d) return d.call == "mini" end)
eq(#minis, 2, "two minis (caught and seen), none for the blank")
eq(minis[1].colors[2][1], 1, "a caught mini keeps its colours")
eq(minis[2].colors[2], ListView.COLOURS.seen1, "a seen mini is washed grey")
eq(#find(list, function(d) return d.glyph == ListView.TINY_BALL end), 1, "a ball on the caught cell only")
local dot = find(list, function(d) return d.rect == ListView.COLOURS.dot end)[1]
check(dot and dot.x == 38 + 8 and dot.y == 22 + 8, "the blank slot's dot in its cell")
local cursor = find(list, function(d) return d.rect == ListView.COLOURS.outline end)[1]
check(cursor and cursor.x == 76 and cursor.y == 22, "the cursor on row 0, column 4")
check(find(list, function(d) return d.rect == ListView.COLOURS.grey and d.x == ListView.TRACK_X end)[1] ~= nil,
  "a scroll mark on a list longer than six rows")
check(small(list, "Quilava") ~= nil and small(list, "005") ~= nil, "the card's name line")
check(find(list, function(d) return d.call == "pic" and d.species == "QUILAVA" end)[1] ~= nil, "the picture")
check(small(list, "Fire") ~= nil, "the type pill")
check(find(list, function(d) return d.glyph == ListView.BALL end)[1] ~= nil, "the card's ball when caught")
local kind = small(list, "Volcano")
eq(kind and kind.y, 107, "the category under the pills")
check(small(list, "Ht 0.9 m") and small(list, "Wt 19.0 kg"), "height and weight, metric")
eq(small(list, "A Entry").y, 134, "the hint at the foot")

-- Two types that do not fit on one line push the lines down; no hint.
local two = { species = "X", name = "Xxxxxxxx", number = 7, caught = true, kind = "Long",
  height = 10, weight = 10, types = { "WATER", "FIRE" }, pic = {} }
local wide = { WATER = WATER, FIRE = FIRE }
list = ListView.list(view(two), wide)
local pills = find(list, function(d) return d.rect == WATER or d.rect == FIRE end)
check(#pills == 2 and pills[2].y > pills[1].y, "the second pill on a second line")
eq(small(list, "Long").y, 118, "the category under the second line")
check(small(list, "A Entry") == nil, "no hint with two lines of pills")

-- A seen species: no pills, no ball, ????? for height and weight.
local seenMon = { species = "B", name = "Bbb", number = 2, caught = false, kind = "Leaf", height = 9, weight = 9,
  types = { "FIRE" }, pic = {} }
list = ListView.list(view(seenMon), colours)
check(small(list, "Fire") == nil, "no type pill when only seen")
check(find(list, function(d) return d.glyph == ListView.BALL end)[1] == nil, "no ball when only seen")
check(small(list, "Ht ?????") and small(list, "Wt ?????"), "????? for height and weight")
check(small(list, "Leaf") == nil and small(list, "?????") ~= nil, "????? for the category too")

-- A blank slot: the question mark, ?????, its number.
list = ListView.list(view({ number = 3 }), colours)
check(find(list, function(d) return d.call == "question" end)[1] ~= nil, "the question mark")
check(small(list, "?????") and small(list, "003"), "????? and the number")
check(small(list, "A Entry") == nil, "no hint on a blank slot")

-- A results list and a short one.
list = ListView.list(view(caught, { results = 12, rows = 3 }), colours)
check(small(list, "Search 12") ~= nil, "the results' pill")
check(find(list, function(d) return d.rect == ListView.COLOURS.grey and d.x == ListView.TRACK_X end)[1] == nil,
  "no scroll mark on a short list")

-- A long category is cut to the card.
local long = { species = "Y", name = "Y", number = 1, caught = true, kind = "Very Long Category Name", types = {},
  pic = {} }
list = ListView.list(view(long), colours)
check(find(list, function(d) return type(d.small) == "string" and d.small:match("%.%.$") end)[1] ~= nil,
  "a long category is cut with ..")

-- ------------------------------------------------------------ the view

local ctx = Pokedex.index({
  constants = { speciesOrder = { "AAA", "BBB", "CCC" }, types = {} },
  dex = { newOrder = { "AAA", "BBB", "CCC" }, entries = { AAA = { kind = "Kind", height = 9, weight = 64 } } },
  pokemon = { AAA = { name = "Aaa", types = { "FIRE", "FIRE" } }, BBB = { name = "Bbb", types = { "WATER" } } },
  icons = { species = { AAA = { mini = "a.png" } } },
})
local status = { AAA = "caught", CCC = "seen" }
local dexList = DexList.build(Pokedex.listInfo(ctx, function(s, f) return f == 1 and status[s] or nil end),
  DexList.REGIONAL)
local v = Pokedex.mainView(ctx, { list = dexList, cursor = { pos = 0, offset = 0 }, metric = false, mode = "regional" })
eq(v.cells[0][0].mini, "a.png", "the cell's mini")
check(v.cells[0][1] and v.cells[0][1].species == nil, "BBB unseen: a blank cell")
eq(v.current.kind, "Kind", "the card's category from the entry")
eq(#v.current.types, 1, "a doubled type is one pill")
check(v.pick.row == 0 and v.pick.col == 0, "the pick")
local blank = Pokedex.mainView(ctx, { list = dexList, cursor = { pos = 1, offset = 0 }, mode = "regional" })
check(blank.current and blank.current.number == 2 and not blank.current.species, "a blank slot's card")

print(("%d/%d checks passed"):format(passed, total))
os.exit(passed == total and 0 or 1)
