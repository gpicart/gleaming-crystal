-- The text box as a card (cart/runtime/ui/BoxCard.lua,
-- docs/dev/text-box-plan.md, PR 1) without the ROM: the FRAME
-- option's range and labels, the card's rectangle and corners, its colours
-- over a palette, and the eight frame tiles of the tile screens.  The real
-- run is cart/tests/drivers/textbox.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local BoxCard = require("cart.runtime.ui.BoxCard")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then
    passed = passed + 1
  else
    print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
  end
end

-- FRAME: 0 the card (also for nil and junk), 1-8 Polished's.
eq(BoxCard.frame(nil), 0, "no options: the card")
eq(BoxCard.frame({}), 0, "no frame: the card")
eq(BoxCard.frame({ frame = 0 }), 0, "frame 0")
eq(BoxCard.frame({ frame = 3 }), 3, "frame 3")
eq(BoxCard.frame({ frame = 9 }), 0, "frame 9 is out of range: the card")
eq(BoxCard.frame({ frame = -1 }), 0, "frame -1: the card")
eq(BoxCard.isCard({ frame = 0 }), true, "0 is the card")
eq(BoxCard.isCard({ frame = 1 }), false, "1 is Polished's")
eq(BoxCard.step(0, 1), 1, "right from the card: 1")
eq(BoxCard.step(8, 1), 0, "right from 8: the card")
eq(BoxCard.step(0, -1), 8, "left from the card: 8")
eq(BoxCard.label(0), "Gleaming", "the card's label")
eq(BoxCard.label(4), "Type 4", "a frame's label")
eq(BoxCard.on(), false, "no game: the engine's frame")

-- The dialogue box (0, 12, 20, 6): the card of the mock-ups, (2, 98) to
-- (156, 140) inclusive, its shadow one pixel lower and to the right.
local x, y, w, h = BoxCard.rect(0, 12, 20, 6)
eq(x .. "," .. y .. "," .. (x + w - 1) .. "," .. (y + h - 1), "2,98,156,140", "the dialogue card")
x, y, w, h = BoxCard.rect(14, 7, 6, 5)
eq(x .. "," .. y .. "," .. (x + w - 1) .. "," .. (y + h - 1), "114,58,156,92", "the yes/no card")

-- The corners: rows of a 20x10 shape, every pixel covered once.
local function covered(rects)
  local seen, twice = {}, false
  for _, r in ipairs(rects) do
    for yy = r[2], r[2] + r[4] - 1 do
      for xx = r[1], r[1] + r[3] - 1 do
        local k = yy * 1000 + xx
        if seen[k] then twice = true end
        seen[k] = true
      end
    end
  end
  local n = 0
  for _ in pairs(seen) do n = n + 1 end
  return n, twice
end
local n, twice = covered(BoxCard.rows(0, 0, 20, 10, BoxCard.OUTER))
eq(twice, false, "no pixel painted twice")
eq(n, 20 * 10 - 4 * (3 + 1 + 1), "the four corners clear 5 pixels each")
local tiny = BoxCard.rows(0, 0, 5, 5, BoxCard.OUTER)
eq(#tiny, 1, "a shape too small for the corners is a plain rectangle")

-- Colours: the card's own over white and black, a tinted screen's paper
-- and ink kept, the grey modes' shades.
local white, black = { 255, 255, 255 }, { 0, 0, 0 }
local c = BoxCard.colours({ white, white, white, black }, nil, "gbc")
eq(c.fill, BoxCard.FILL, "white paper: the card's fill")
eq(c.outline, BoxCard.OUTLINE, "black ink: the card's navy")
local cream = { 232, 248, 160 }
c = BoxCard.colours({ cream, cream, cream, black }, nil, "gbc")
eq(c.fill, cream, "a tinted paper is kept")
c = BoxCard.colours(nil, cream, "gbc")
eq(c.fill, cream, "Font.drawBox's fill is the card's fill")
local blue = { 0, 0, 160 }
c = BoxCard.colours({ white, white, white, blue }, nil, "gbc")
eq(c.outline, blue, "a tinted ink is the outline")
local dmg = { { 255, 255, 255 }, { 170, 170, 170 }, { 85, 85, 85 }, { 0, 0, 0 } }
c = BoxCard.colours({ white, white, white, black }, nil, "dmg", dmg)
eq(c.fill == dmg[1] and c.outline == dmg[4] and c.shadow == dmg[2], true, "DMG: the four shades")

-- The tile screens' frame: eight 8x8 tiles, the outline joining across them.
local rows = BoxCard.frameRows()
eq(#rows, 8, "eight rows")
eq(#rows[1], 64, "eight tiles a row")
local function tile(i, r) return rows[r + 1]:sub(i * 8 + 1, i * 8 + 8) end
eq(tile(1, 2), "########", "─: the outline on row 2")
eq(tile(1, 3), "........", "─: fill under it")
eq(tile(3, 4):sub(3, 3), "#", "│: the outline in column 2")
eq(tile(4, 4):sub(5, 5), "#", "┃: the outline in column 4")
eq(tile(6, 4), "########", "━: the outline on row 4")
eq(tile(0, 0), "        ", "┌: clear above the card")
eq(tile(0, 2):sub(1, 5), "     ", "┌: the rounded corner is clear")
eq(tile(4, 0):sub(6, 8), "   ", "┃: clear to the right of the outline")

print(("polished_cart_boxcard_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
