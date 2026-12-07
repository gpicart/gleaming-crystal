-- The extras' shared pieces (docs/dev/extras-plan.md, "Shared pieces"):
-- the screens of the Guide, the guest book, the starter list, the EV
-- editor, the Wing Case, the Candy Jar, the Battle Hall's types and the
-- Battle Arcade's board draw with them.
--
--   the bar      20 px, the bag's dark bar: the screen's tile (ui/BagIcons.lua,
--                the X_ ids) with its name, and at the right a count in the
--                small font, or the Pokémon the screen is about (its mini,
--                name and level, as the summary's bar)
--   the footer   from y 120, the options' footer: one dark line and one grey
--                line of the small font on the panel colour
--   the hot row  the phone list's highlight with the cursor
--   a quantity   a dark pill with "×N" between two orange arrows (the
--                Wing Case's and the Candy Jar's "Use how many?")
--
-- Every piece adds entries to a draw list in ui/MonCard.lua's format; the
-- screens draw it with ExtrasBar.draw.  Pure but for ExtrasBar.draw.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.ExtrasBar"):gsub("ui%.ExtrasBar$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")
local BagIcons = require(ROOT .. "ui.BagIcons")

local ExtrasBar = {}

ExtrasBar.W, ExtrasBar.H, ExtrasBar.BAR_H = 160, 144, 20
ExtrasBar.FOOT_Y, ExtrasBar.RIGHT = 120, 156
ExtrasBar.COL = MonCard.COL
local COL = ExtrasBar.COL

ExtrasBar.CURSOR = { "#...", "##..", "###.", "####", "###.", "##..", "#..." }
ExtrasBar.LEFT = { "...#", "..##", ".###", "####", ".###", "..##", "...#" }
ExtrasBar.RIGHT_ARROW = { "#...", "##..", "###.", "####", "###.", "##..", "#..." }
ExtrasBar.DOWN = { "#######", ".#####.", "..###..", "...#..." }
ExtrasBar.UP = { "...#...", "..###..", ".#####.", "#######" }

local function right(out, text, x, y, colour)
  out[#out + 1] = { small = text, x = x - SmallFont.width(text), y = y, colour = colour }
end
ExtrasBar.right = right

-- The bar with the screen's tile and, at the right, `text` (or nothing).
-- `label` stands in for the tile's own name.
function ExtrasBar.title(out, id, label, text)
  label = label or BagIcons.lookup(id).name
  out[#out + 1] = { rect = COL.bar, x = 0, y = 0, w = ExtrasBar.W, h = ExtrasBar.BAR_H }
  out[#out + 1] = { rect = COL.barRule, x = 0, y = ExtrasBar.BAR_H - 1, w = ExtrasBar.W, h = 1 }
  out[#out + 1] = { tile = id, x = 3, y = 3, w = SmallFont.width(label) + 20, open = true, label = label }
  if text then right(out, text, ExtrasBar.RIGHT, 6, COL.tabLabel) end
end

-- The Pokémon at the bar's right: its mini (a { call = "mini" } entry the
-- screen draws, 16x16), its name and its level.
function ExtrasBar.mon(out, mon)
  out[#out + 1] = { call = "mini", x = 141, y = 2 }
  local name = MonCard.fit(mon.name or "", 60)
  out[#out + 1] = { small = name, x = 139 - SmallFont.width(name), y = 3, colour = COL.white }
  if mon.level then
    local lv = "Lv" .. tostring(mon.level)
    out[#out + 1] = { small = lv, x = 139 - SmallFont.width(lv), y = 11, colour = COL.tabLabel }
  end
end

-- The footer: `lines[1]` dark, `lines[2]` grey (either may be nil).
function ExtrasBar.footer(out, lines, y0)
  y0 = y0 or ExtrasBar.FOOT_Y
  out[#out + 1] = { rect = COL.panel, x = 0, y = y0, w = ExtrasBar.W, h = ExtrasBar.H - y0 }
  out[#out + 1] = { rect = COL.rule, x = 0, y = y0, w = ExtrasBar.W, h = 1 }
  lines = lines or {}
  for i = 1, 2 do
    local line = lines[i]
    if line and line ~= "" then
      out[#out + 1] = { small = MonCard.fit(line, ExtrasBar.W - 8), x = 5, y = y0 + 4 + (i - 1) * 9,
        colour = i == 1 and COL.ink or COL.grey }
    end
  end
end

-- The paper under the bar.
function ExtrasBar.paper(out, y1)
  out[#out + 1] = { rect = COL.paper, x = 0, y = ExtrasBar.BAR_H, w = ExtrasBar.W,
    h = (y1 or ExtrasBar.H) - ExtrasBar.BAR_H }
end

-- The picked row: the highlight and the cursor (hollow while a question
-- is over the screen).
function ExtrasBar.hot(out, y, h, hollow)
  out[#out + 1] = { rect = COL.picked, x = 0, y = y, w = ExtrasBar.W, h = h }
  local cy = y + math.floor((h - 7) / 2)
  if hollow then
    out[#out + 1] = { glyph = { "#...", "##..", "#.#.", "#..#", "#.#.", "##..", "#..." }, x = 1, y = cy,
      colour = COL.ink }
  else
    out[#out + 1] = { glyph = ExtrasBar.CURSOR, x = 1, y = cy, colour = COL.ink }
  end
end

-- A rule between two rows.
function ExtrasBar.rule(out, y)
  out[#out + 1] = { rect = COL.rule, x = 8, y = y, w = ExtrasBar.W - 16, h = 1 }
end

-- "×N" on a dark pill between two orange arrows, its right edge at `xr`,
-- its top at y (11 px high).  Returns its left x.
function ExtrasBar.quantity(out, n, xr, y)
  local label = "\xc3\x97" .. tostring(n)
  local w = SmallFont.width(label) + 6
  local x = xr - 5 - w
  out[#out + 1] = { glyph = ExtrasBar.RIGHT_ARROW, x = xr - 4, y = y + 2, colour = COL.outline }
  out[#out + 1] = { rect = COL.bar, x = x, y = y, w = w, h = 11, r = 3 }
  out[#out + 1] = { small = label, x = x + 3, y = y + 2, colour = COL.white }
  out[#out + 1] = { glyph = ExtrasBar.LEFT, x = x - 5, y = y + 2, colour = COL.outline }
  return x - 5
end

-- A bar of `w` px for value/max: a track, the fill in `colour`.
function ExtrasBar.meter(out, x, y, w, value, max, colour)
  out[#out + 1] = { rect = COL.rule, x = x, y = y, w = w, h = 4, r = 1 }
  local frac = (max and max > 0) and math.max(0, math.min(1, (value or 0) / max)) or 0
  local fill = math.floor((w - 2) * frac + 0.5)
  if (value or 0) > 0 and fill < 1 then fill = 1 end
  if fill > 0 then out[#out + 1] = { rect = colour, x = x + 1, y = y + 1, w = fill, h = 2 } end
end

function ExtrasBar.draw(list, ctx)
  MonCard.draw(list, ctx)
end

return ExtrasBar
