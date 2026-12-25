-- Colours by place on the map (cart/runtime/PaletteSwaps.lua).
local Swaps = require("cart.runtime.PaletteSwaps")

local pass, total = 0, 0
local function eq(got, want, name)
  total = total + 1
  if got == want then pass = pass + 1 return end
  print(("FAIL %s: %s, not %s"):format(name, tostring(got), tostring(want)))
end

-- A palette of four equal colours, told apart by its red.
local function flat(n) return { { n, 0, 0 }, { n, 1, 0 }, { n, 2, 0 }, { n, 3, 0 } } end
local function lists(first)
  local out = {}
  for i = 0, 7 do out[i + 1] = flat(first + i) end
  return out
end
local function set8()
  local out = {}
  for i = 1, 8 do out[i] = flat(i) end
  return out
end
local function look(daytime, overcast)
  return { set = set8(), daytime = daytime, overcast = overcast,
    roofPair = function(group) return { { group, 9, 9 }, { group, 8, 8 } } end }
end

local ROOF = { x = { 2, 4 }, y = { 1, 255 }, palette = 3, outside = { bg = 3 }, inside = { palettes = lists(100) } }
local WHOLE = { x = { 0, 255 }, y = { 0, 255 }, palette = 4, outside = { bg = 4 }, inside = { palettes = lists(200) } }
local GROUP = { x = { 0, 2 }, y = { 0, 2 }, palette = 6, outside = { roof = 12 }, inside = { bg = 1 } }
local LATER = { x = { 6, 8 }, y = { 0, 255 }, palette = 3, inside = { palettes = lists(150) } }
local ROWS = { ROOF, WHOLE, GROUP, LATER }

-- Where: the least cell is inside, the greatest outside, 255 has no end.
eq(Swaps.slotAt(ROWS, 4, 32, 16), 9, "the corner is inside")
eq(Swaps.slotAt(ROWS, 4, 31, 16), 4, "a pixel to the left is not")
eq(Swaps.slotAt(ROWS, 4, 63, 9999), 9, "no end downwards")
eq(Swaps.slotAt(ROWS, 4, 64, 16), 4, "the far side is outside")
eq(Swaps.slotAt(ROWS, 2, 32, 16), 2, "another palette stays")
eq(Swaps.slotAt(ROWS, 4, 96, 0), 12, "a second rectangle of the same palette")
eq(Swaps.slotAt(ROWS, 5, 0, 0), 5, "the whole map needs no slot of its own")

-- The colours.
do
  local l = look("NITE")
  Swaps.base(ROWS, l)
  eq(l.set[4][1][1], 4, "outside its own palette")
  eq(l.set[5][1][1], 202, "a whole map wears the inside colours")
  eq(l.set[7][1][1], 7, "a roof keeps its first colour")
  eq(l.set[7][2][1], 12, "and takes the group's two")
  eq(l.set[7][4][1], 7, "and keeps its last")
  Swaps.extend(ROWS, l)
  eq(#l.set, 12, "a slot for each row")
  eq(l.set[9][1][1], 102, "the night's palette")
  eq(l.set[11][1][1], 2, "a palette of the map's")
  l = look("EVE", true)
  Swaps.extend(ROWS, l)
  eq(l.set[9][1][1], 107, "the overcast evening's")
end

-- The rows of a map come from its callback's script.
do
  local maps = {
    CITY = { callbacks = { { scriptKey = "a" }, { scriptKey = "b" } } },
    ROUTE = { callbacks = { { scriptKey = "a" } } },
    HOUSE = {},
  }
  local scripts = { a = { { op = "endcallback" } }, b = { { op = "usepaletteswap", swaps = ROWS } } }
  eq(Swaps.install(maps, scripts), 1, "one map")
  eq(maps.CITY.cartSwaps, ROWS, "its rows")
  eq(maps.ROUTE.cartSwaps, nil, "no rows")
end

-- The animated cells split by place, also when they come in two goes.
do
  local list = { layer = {}, tile = 7, slot = 4, cells = { 0, 16, 32, 16 } }
  local out = Swaps.splitCells({ [7] = list }, ROWS)
  eq(table.concat(out[7].cells, ","), "0,16", "outside")
  eq(table.concat(out["7@9"].cells, ","), "32,16", "inside")
  eq(out["7@9"].slot, 9, "with its slot")
  local cells = out[7].cells
  cells[#cells + 1], cells[#cells + 2] = 48, 16
  Swaps.splitCells(out, ROWS)
  eq(table.concat(out["7@9"].cells, ","), "32,16,48,16", "the second go joins the first")
  eq(#out[7].cells, 2, "and leaves the rest")
end

-- A tile's record in another palette is made once, and the shared one stays.
do
  local info = { tileId = 1, rawTileId = 1, attr = { palette = 4, priority = true } }
  local other = Swaps.withSlot(info, 9)
  eq(other.attr.palette, 9, "recoloured")
  eq(other.attr.priority, true, "the rest is kept")
  eq(info.attr.palette, 4, "the shared record is not touched")
  eq(Swaps.withSlot(info, 9), other, "made once")
end

print(("polished cart palette swaps: %d/%d checks passed"):format(pass, total))
os.exit(pass == total and 0 or 1)
