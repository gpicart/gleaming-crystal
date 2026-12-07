-- The moment screens' shared pieces (docs/dev/moment-screens-plan.md,
-- "Shared pieces"): saving, the main menu, an evolution, an egg hatching, a
-- trade and the Hall of Fame each open under the same bar.
--
--   the bar     20 px, the bag's dark bar: the moment's tile (ui/BagIcons.lua,
--               MO_*) with its name, and a note at the right in the bar's
--               dim ink (the clock, "B Stop", "1/6")
--   colours     one per moment, for the bar's tile and the stage's tint
--
-- Every piece adds entries to a draw list in ui/MonCard.lua's format.  Pure:
-- tested without LOVE.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.MomentView"):gsub("ui%.MomentView$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")

local MomentView = {}

MomentView.W, MomentView.H = 160, 144
MomentView.BAR_H = 20
MomentView.TILE_X, MomentView.TILE_Y = 3, 3
MomentView.NOTE_RIGHT, MomentView.NOTE_Y = 155, 6

-- The moments: their tile and colour (decision 16).
MomentView.COLOURS = {
  save = { 48, 144, 216 }, title = { 200, 148, 32 }, evolve = { 144, 96, 216 },
  egg = { 40, 152, 96 }, trade = { 32, 160, 168 }, hall = { 200, 148, 32 },
}
MomentView.TILES = {
  save = "MO_SAVE", title = "MO_HOME", evolve = "MO_EVOLVE", egg = "MO_EGG", trade = "MO_TRADE", hall = "MO_HALL",
}
MomentView.LABELS = {
  save = "Save", title = "Gleaming Crystal", evolve = "Evolution", egg = "Egg", trade = "Trade",
  hall = "Hall of Fame",
}

local COL = MonCard.COL
MomentView.COL = {
  paper = COL.paper, panel = COL.panel, ink = COL.ink, grey = COL.grey, rule = COL.rule,
  bar = COL.bar, barRule = COL.barRule, note = COL.tabLabel, white = COL.white,
  shadow = { 150, 156, 176 }, outline = COL.outline, picked = COL.picked, green = COL.green,
  lit = { 255, 232, 160 }, button = COL.panel,
}

-- The tile's width for a label: the glyph, the name, the ends.
function MomentView.tileWidth(label)
  return SmallFont.width(label) + 20
end

-- The bar: `moment` is a key of COLOURS; `label` stands in for its name and
-- `note` is drawn at the right.
function MomentView.bar(out, moment, label, note)
  local C = MomentView.COL
  out[#out + 1] = { rect = C.bar, x = 0, y = 0, w = MomentView.W, h = MomentView.BAR_H }
  out[#out + 1] = { rect = C.barRule, x = 0, y = MomentView.BAR_H - 1, w = MomentView.W, h = 1 }
  label = label or MomentView.LABELS[moment] or ""
  out[#out + 1] = { tile = MomentView.TILES[moment], x = MomentView.TILE_X, y = MomentView.TILE_Y,
    w = MomentView.tileWidth(label), open = true, colour = MomentView.COLOURS[moment], label = label }
  if note and note ~= "" then
    out[#out + 1] = { small = note, x = MomentView.NOTE_RIGHT - SmallFont.width(note), y = MomentView.NOTE_Y,
      colour = C.note }
  end
end

-- A card: its shadow one pixel down and right, the outline, the fill.
function MomentView.card(out, x, y, w, h, fill, outline, shadow)
  local C = MomentView.COL
  if shadow ~= false then out[#out + 1] = { rect = C.shadow, x = x + 1, y = y + 1, w = w, h = h, r = 4 } end
  out[#out + 1] = { rect = outline or C.bar, x = x, y = y, w = w, h = h, r = 4 }
  out[#out + 1] = { rect = fill or C.paper, x = x + 1, y = y + 1, w = w - 2, h = h - 2, r = 3 }
end

-- A button: a panel with its label centred in the small font; `lit` is the
-- picked one (the highlight and the orange outline).
function MomentView.button(out, x, y, w, h, label, lit)
  local C = MomentView.COL
  out[#out + 1] = { rect = lit and C.outline or C.rule, x = x, y = y, w = w, h = h, r = 3 }
  out[#out + 1] = { rect = lit and C.lit or C.button, x = x + 1, y = y + 1, w = w - 2, h = h - 2, r = 2 }
  local text = MonCard.fit(label, w - 6)
  out[#out + 1] = { small = text, x = x + math.floor((w - SmallFont.width(text)) / 2),
    y = y + math.floor((h - 7) / 2), colour = C.ink }
end

-- A pill: `label` in white on `colour`; returns its width.
function MomentView.pill(out, label, x, y, colour)
  local w = SmallFont.width(label) + 8
  out[#out + 1] = { rect = colour, x = x, y = y, w = w, h = 11, r = 4 }
  out[#out + 1] = { small = label, x = x + 4, y = y + 2, colour = MomentView.COL.white }
  return w
end

-- ------------------------------------------------------------ the stage

MomentView.STAGE_Y, MomentView.STAGE_BOTTOM = 20, 97

-- `c` mixed with white: `parts` of white to one of `c`.
function MomentView.tint(c, parts)
  local function mix(v) return math.floor((v + 255 * parts) / (parts + 1)) end
  return { mix(c[1]), mix(c[2]), mix(c[3]) }
end

-- The stage behind an animation: the moment's tint, a white spotlight, the
-- shadow under the picture's feet (the picture's box ends at y 86).
function MomentView.stage(out, moment)
  local c = MomentView.COLOURS[moment] or MomentView.COL.grey
  local y0, y1 = MomentView.STAGE_Y, MomentView.STAGE_BOTTOM
  out[#out + 1] = { rect = MomentView.tint(c, 5), x = 0, y = y0, w = MomentView.W, h = y1 - y0 }
  out[#out + 1] = { call = "ellipse", colour = MomentView.COL.white, x = 34, y = y0 + 6, w = 92, h = y1 - y0 + 2,
    clip = { 0, y0, MomentView.W, y1 - y0 } }
  out[#out + 1] = { call = "ellipse", colour = MomentView.tint(c, 2), x = 48, y = 81, w = 64, h = 11 }
end

-- ------------------------------------------------------------ the result card

MomentView.RESULT = { picX = 4, picY = 24, picBox = 60, textX = 68, rule1 = 88, rule2 = 123, footY = 130 }
MomentView.NEXT = "A Next"

-- The result card's frame: the bar, the paper, the picture's box (a
-- { call = "pic" } at its inside), the two rules and "A Next".
function MomentView.result(out, moment, note)
  local C, R = MomentView.COL, MomentView.RESULT
  out[#out + 1] = { rect = C.paper, x = 0, y = 0, w = MomentView.W, h = MomentView.H }
  MomentView.bar(out, moment, nil, note)
  out[#out + 1] = { rect = C.rule, x = R.picX, y = R.picY, w = R.picBox, h = R.picBox, r = 4 }
  out[#out + 1] = { rect = C.panel, x = R.picX + 1, y = R.picY + 1, w = R.picBox - 2, h = R.picBox - 2, r = 3 }
  out[#out + 1] = { call = "pic", x = R.picX + 2, y = R.picY + 2, w = 56, h = 56 }
  out[#out + 1] = { rect = C.rule, x = 4, y = R.rule1, w = 152, h = 1 }
  out[#out + 1] = { rect = C.rule, x = 4, y = R.rule2, w = 152, h = 1 }
  out[#out + 1] = { small = MomentView.NEXT, x = 156 - SmallFont.width(MomentView.NEXT), y = R.footY,
    colour = C.outline }
end

-- ------------------------------------------------------------ drawing

-- Draws a list: MonCard.draw with the ellipses, and `ctx`'s calls.
function MomentView.draw(list, ctx)
  local G = love.graphics
  local all = {}
  for k, v in pairs(ctx or {}) do all[k] = v end
  all.ellipse = function(d)
    local c = d.colour
    G.push("all")
    if d.clip then
      local x1, y1 = G.transformPoint(d.clip[1], d.clip[2])
      local x2, y2 = G.transformPoint(d.clip[1] + d.clip[3], d.clip[2] + d.clip[4])
      G.intersectScissor(math.floor(x1), math.floor(y1), math.max(0, math.ceil(x2 - x1)),
        math.max(0, math.ceil(y2 - y1)))
    end
    G.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
    G.ellipse("fill", d.x + d.w / 2, d.y + d.h / 2, d.w / 2, d.h / 2)
    G.pop()
  end
  MonCard.draw(list, all)
end

-- Runs `fn` with drawing cut to the rectangle (x, y, w, h), in the current
-- transform's coordinates.
function MomentView.clipped(x, y, w, h, fn)
  local G = love.graphics
  G.push("all")
  local x1, y1 = G.transformPoint(x, y)
  local x2, y2 = G.transformPoint(x + w, y + h)
  G.intersectScissor(math.floor(x1), math.floor(y1), math.max(0, math.ceil(x2 - x1)), math.max(0, math.ceil(y2 - y1)))
  fn()
  G.pop()
end

-- The picture `image` (a 56x56 pic or a frame of it) bottom-aligned and
-- centred in a 56 px box at (x, y), through `colours` when the palette
-- shader is on.
function MomentView.drawPic(image, quad, size, colours, trueColor, x, y)
  if not image then return end
  local G = love.graphics
  local GbcPalette = require("src.render.GbcPalette")
  local w, h
  if quad then w, h = size, size else w, h = image:getDimensions() end
  local px, py = x + math.floor((56 - w) / 2), y + 56 - h
  G.setColor(1, 1, 1, 1)
  local function body()
    if quad then G.draw(image, quad, px, py) else G.draw(image, px, py) end
  end
  if colours and not (trueColor and GbcPalette.mode == "gbc") and GbcPalette.available() then
    GbcPalette.with(colours, body)
  else
    body()
  end
end

return MomentView
