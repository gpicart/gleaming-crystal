-- Bill's PC boxes, drawn in pixels (docs/dev/pc-boxes-plan.md, PR 1).
--
-- ui/BillsPC.lua keeps the model: the cursor, the modes, the held mon or
-- item, the menus, the messages and every action.  It builds a view
-- (BillsPC:view) and this module draws it:
--
--   the bar     20 px, the bag's dark bar: the box's tile in its theme's
--               colour (72 px from x 3: the box glyph, ◀ at x 17, ▶ at
--               x 68, the name centred in the 45 px between them), the
--               pack's tile (14 px at x 77) while it is shown, "SEL" and
--               the mode's pill right-aligned at x 156
--   the grid    the box's 20 cells, five columns of 19 px by four rows 20
--               px apart from y 22; an empty cell is a grey dot, a mon
--               holding an item has the mark on its cell's corner
--   the party   a band from y 103 on a darker paper: "Party" and "n/6",
--               six cells of 16x19 from y 119
--   the cursor  the picked cell filled with the bag grid's yellow and
--               outlined in the mode's colour (Menu red, Swap blue, Item
--               orange); a held mon is drawn 4 px above the cell, a held
--               item is its mark on the cell's corner
--   the card    x 96 to 159: a navy name line (name, gender at the right
--               edge), the picture, the types with the level, the held item,
--               a rule, the four moves
--
-- Menus, lists and messages are the engine's boxes (cards), drawn by
-- BillsPC over this.  BoxView.layout (the positions) works without LOVE.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.BoxView"):gsub("ui%.BoxView$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")

local BoxView = {}

BoxView.W, BoxView.H = 160, 144
BoxView.BAR_H = 20
BoxView.TILE_Y, BoxView.TILE_H = 3, 14
BoxView.BOX_X, BoxView.BOX_W = 3, 72
BoxView.LEFT_ARROW, BoxView.RIGHT_ARROW = 17, 68
BoxView.NAME_X, BoxView.NAME_W = 22, 45
BoxView.PACK_X, BoxView.PACK_W = 77, 14
BoxView.PILL_RIGHT = 156

BoxView.COLS, BoxView.ROWS = 5, 4
BoxView.GRID_X, BoxView.GRID_Y, BoxView.CELL, BoxView.ROW_H = 0, 22, 19, 20
BoxView.PARTY_Y, BoxView.PARTY_LABEL_Y = 103, 107
BoxView.PARTY_CELL_Y, BoxView.PARTY_W, BoxView.PARTY_H = 119, 16, 19
BoxView.LEFT_W = 96

BoxView.CARD_X, BoxView.CARD_RIGHT = 96, 159
BoxView.NAME_LINE_Y, BoxView.NAME_LINE_H = 20, 9
BoxView.PIC_X, BoxView.PIC_Y, BoxView.PIC = 100, 30, 56
BoxView.TYPES_Y, BoxView.TYPE_H = 87, 9
BoxView.ITEM_Y, BoxView.RULE_Y, BoxView.MOVES_Y, BoxView.MOVE_H = 106, 114, 116, 7
-- The width a name may take on the name line (the gender at the right).
BoxView.NAME_LINE_W = 51
BoxView.HELD_LIFT = 4
BoxView.DIM_ALPHA = 0.65

BoxView.COLOURS = {
  paper = { 248, 248, 248 }, ink = { 24, 24, 32 }, grey = { 120, 128, 144 }, rule = { 200, 208, 220 },
  bar = { 32, 36, 56 }, barRule = { 72, 78, 104 }, white = { 248, 248, 248 }, dimGlyph = { 190, 196, 214 },
  picked = { 255, 232, 160 }, band = { 226, 232, 242 }, panel = { 236, 240, 246 }, nameLine = { 44, 52, 84 },
  dot = { 200, 208, 220 }, male = { 96, 168, 255 }, female = { 255, 120, 136 }, mark = { 248, 128, 16 },
  star = { 248, 200, 40 }, pokerus = { 200, 64, 168 },
}
local COL = BoxView.COLOURS

-- The cursor's modes: the pill's word and colour, also the cursor's outline.
BoxView.MODES = {
  [0] = { name = "Menu", colour = { 216, 56, 48 } },
  [1] = { name = "Swap", colour = { 48, 144, 216 } },
  [2] = { name = "Item", colour = { 232, 152, 32 } },
  -- The pick mode (the Day-Care's): no SEL, a mode of its own.
  [3] = { name = "Day-Care", colour = { 232, 104, 152 }, fixed = true },
}
BoxView.SEL = "SEL"
BoxView.POKERUS = "PKRS"

-- The box's glyph and the pack's, 10x10 in the shape of ui/BagIcons.lua.
BoxView.BOX_GLYPH = {
  "..........", ".########.", ".#......#.", ".########.", ".#..##..#.",
  ".#......#.", ".#......#.", ".########.", "..........", "..........",
}
BoxView.PACK_GLYPH = {
  "...####...", "..#....#..", ".########.", ".#......#.", ".#.####.#.",
  ".#.#..#.#.", ".#.####.#.", ".#......#.", ".########.", "..........",
}
BoxView.PACK_COLOUR = { 176, 112, 48 }
BoxView.DEFAULT_TILE = { 58, 150, 84 }

-- ------------------------------------------------------------ pure parts

-- The bar tile's colour from a theme (decision 8): Polished's border, made
-- darker until white text reads on it (luminance at most 150).
BoxView.TILE_MAX_LUM = 150
local function lum(c) return 0.299 * c[1] + 0.587 * c[2] + 0.114 * c[3] end
BoxView.lum = lum
function BoxView.themeColour(theme)
  local c = theme and theme.border
  if type(c) ~= "table" or not c[3] then return BoxView.DEFAULT_TILE end
  c = { c[1], c[2], c[3] }
  for _ = 1, 16 do
    if lum(c) <= BoxView.TILE_MAX_LUM then break end
    c = { math.floor(c[1] * 0.85), math.floor(c[2] * 0.85), math.floor(c[3] * 0.85) }
  end
  -- A near-black border would vanish on the dark bar: lift it a little.
  if lum(c) < 40 then c = { c[1] + 40, c[2] + 40, c[3] + 40 } end
  return c
end

-- A box cell's top left (slot 1-20, row by row) and a party cell's (1-6).
function BoxView.cellXY(slot)
  local i = slot - 1
  return BoxView.GRID_X + (i % BoxView.COLS) * BoxView.CELL,
    BoxView.GRID_Y + math.floor(i / BoxView.COLS) * BoxView.ROW_H
end
function BoxView.partyXY(slot)
  return (slot - 1) * BoxView.PARTY_W, BoxView.PARTY_CELL_Y
end

-- The rectangle of what the cursor picks: { x, y, w, h }.
function BoxView.pickRect(pick)
  if not pick then return nil end
  if pick.name then return { x = BoxView.BOX_X, y = BoxView.TILE_Y, w = BoxView.BOX_W, h = BoxView.TILE_H } end
  if pick.bag then return { x = BoxView.PACK_X, y = BoxView.TILE_Y, w = BoxView.PACK_W, h = BoxView.TILE_H } end
  if pick.box == 0 then
    local x, y = BoxView.partyXY(pick.slot)
    return { x = x, y = y, w = BoxView.PARTY_W, h = BoxView.PARTY_H }
  end
  local x, y = BoxView.cellXY(pick.slot)
  return { x = x, y = y, w = BoxView.CELL, h = BoxView.CELL }
end

-- Where a mon's 16x16 icon goes in its cell.
function BoxView.iconAt(rect)
  return rect.x + math.floor((rect.w - 16) / 2), rect.y + 1
end

-- The name centred between the arrows, cut to their gap.
function BoxView.boxName(name)
  local s = SmallFont.fit(tostring(name or ""), BoxView.NAME_W)
  return s, BoxView.NAME_X + math.floor((BoxView.NAME_W - SmallFont.width(s)) / 2)
end

-- The mode's pill: { x, w, label, colour } and "SEL"'s x.
function BoxView.pill(mode)
  local m = BoxView.MODES[mode or 0] or BoxView.MODES[0]
  local w = SmallFont.width(m.name) + 8
  local x = BoxView.PILL_RIGHT - w + 1
  return { x = x, w = w, label = m.name, colour = m.colour,
    selX = not m.fixed and (x - 4 - SmallFont.width(BoxView.SEL)) or nil }
end

-- The card's name line: the name (cut with ".."), the gender at the edge.
function BoxView.nameLine(name)
  return MonCard.fit(tostring(name or ""), BoxView.NAME_LINE_W)
end

-- What the screen shows, positioned: the cells of the grid and the party
-- (each { slot, mon, item, x, y, w, h, icon = {x, y}, held, dim }), the
-- cursor's rectangle and colour, where the held mon or item goes.
function BoxView.layout(view)
  local out = { grid = {}, party = {} }
  for slot = 1, BoxView.COLS * BoxView.ROWS do
    local c = view.cells and view.cells[slot] or {}
    local x, y = BoxView.cellXY(slot)
    local rect = { x = x, y = y, w = BoxView.CELL, h = BoxView.CELL }
    local ix, iy = BoxView.iconAt(rect)
    out.grid[slot] = { slot = slot, mon = c.mon, item = c.item, held = c.held, dim = c.dim,
      x = x, y = y, w = rect.w, h = rect.h, icon = { x = ix, y = iy } }
  end
  for slot = 1, 6 do
    local c = view.party and view.party[slot] or {}
    local x, y = BoxView.partyXY(slot)
    local rect = { x = x, y = y, w = BoxView.PARTY_W, h = BoxView.PARTY_H }
    local ix, iy = BoxView.iconAt(rect)
    out.party[slot] = { slot = slot, mon = c.mon, item = c.item, held = c.held, dim = c.dim,
      x = x, y = y, w = rect.w, h = rect.h, icon = { x = ix, y = iy } }
  end
  out.partyCount = view.partyCount or 0
  local name, nameX = BoxView.boxName(view.name)
  out.name = { text = name, x = nameX, lit = view.arrows and true or false }
  out.pack = view.packShown and { x = BoxView.PACK_X, w = BoxView.PACK_W } or nil
  out.pill = view.modeShown ~= false and BoxView.pill(view.mode) or nil
  if view.pick and view.cursorShown ~= false then
    local r = BoxView.pickRect(view.pick)
    out.cursor = { x = r.x, y = r.y, w = r.w, h = r.h, colour = BoxView.MODES[view.mode or 0].colour,
      tile = view.pick.name or view.pick.bag or false }
    if view.heldMon then
      local ix, iy = BoxView.iconAt(r)
      out.heldMon = { mon = view.heldMon, x = ix, y = iy - BoxView.HELD_LIFT }
    end
    if view.heldItemId then out.heldItem = { item = view.heldItemId, x = r.x + r.w - 7, y = r.y + 1 } end
  end
  out.card = view.card
  return out
end

-- ------------------------------------------------------------ drawing

local function setColour(c)
  love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
end

local function fill(c, x, y, w, h, r)
  setColour(c)
  if r then love.graphics.rectangle("fill", x, y, w, h, r, r)
  else love.graphics.rectangle("fill", x, y, w, h) end
end

local function glyph(rows, x, y, c)
  setColour(c)
  for gy, row in ipairs(rows) do
    for gx = 1, #row do
      if row:sub(gx, gx) == "#" then love.graphics.rectangle("fill", x + gx - 1, y + gy - 1, 1, 1) end
    end
  end
end

local function triangle(x, y, left, c)
  setColour(c)
  if left then love.graphics.polygon("fill", x + 3, y, x + 3, y + 6, x, y + 3)
  else love.graphics.polygon("fill", x, y, x, y + 6, x + 3, y + 3) end
end

-- A bar tile in colour `c` (the bag's: a darker bottom row, rounded).
local function tile(x, w, c)
  local dark = { math.floor(c[1] * 0.6), math.floor(c[2] * 0.6), math.floor(c[3] * 0.6) }
  fill(dark, x, BoxView.TILE_Y, w, BoxView.TILE_H, 3)
  fill(c, x, BoxView.TILE_Y, w, BoxView.TILE_H - 1, 3)
end

function BoxView.drawBar(l, v)
  fill(COL.bar, 0, 0, BoxView.W, BoxView.BAR_H)
  fill(COL.barRule, 0, BoxView.BAR_H - 1, BoxView.W, 1)
  local c = v.tileColour or BoxView.DEFAULT_TILE
  tile(BoxView.BOX_X, BoxView.BOX_W, c)
  local ink = l.name.lit and COL.white or COL.dimGlyph
  glyph(BoxView.BOX_GLYPH, BoxView.BOX_X + 2, BoxView.TILE_Y + 1, COL.white)
  triangle(BoxView.LEFT_ARROW, 6, true, ink)
  triangle(BoxView.RIGHT_ARROW, 6, false, ink)
  SmallFont.print(l.name.text, l.name.x, 6, COL.white)
  if l.pack then
    tile(l.pack.x, l.pack.w, BoxView.PACK_COLOUR)
    glyph(BoxView.PACK_GLYPH, l.pack.x + 2, BoxView.TILE_Y + 1, COL.white)
  end
  if l.pill then
    local p = l.pill
    fill(p.colour, p.x, 5, p.w, 10, 4)
    SmallFont.print(p.label, p.x + 4, 7, COL.white)
    if p.selX then SmallFont.print(BoxView.SEL, p.selX, 7, COL.dimGlyph) end
  end
end

-- The cursor under a cell: yellow, outlined in the mode's colour.  On a bar
-- tile, the outline only.
local function drawCursor(cur)
  if not cur.tile then fill(COL.picked, cur.x, cur.y, cur.w, cur.h, 3) end
  setColour(cur.colour)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", cur.x + 0.5, cur.y + 0.5, cur.w - 1, cur.h - 1, 3, 3)
end

local function drawCell(cell, ctx)
  if not cell.mon or cell.held then
    if not cell.mon then
      fill(COL.dot, cell.x + math.floor(cell.w / 2) - 1, cell.y + math.floor(cell.h / 2) - 1, 2, 2)
    end
    return
  end
  if ctx.icon then ctx.icon(cell.mon, cell.icon.x, cell.icon.y) end
  if cell.dim then
    love.graphics.setColor(COL.paper[1] / 255, COL.paper[2] / 255, COL.paper[3] / 255, BoxView.DIM_ALPHA)
    love.graphics.rectangle("fill", cell.x, cell.y, cell.w, cell.h)
  end
  if cell.item and ctx.mark then ctx.mark(cell.item, cell.x + cell.w - 7, cell.y + 9) end
end

function BoxView.drawLeft(l, ctx)
  fill(COL.paper, 0, BoxView.BAR_H, BoxView.LEFT_W, BoxView.PARTY_Y - BoxView.BAR_H)
  fill(COL.band, 0, BoxView.PARTY_Y, BoxView.LEFT_W, BoxView.H - BoxView.PARTY_Y)
  fill(COL.rule, 0, BoxView.PARTY_Y, BoxView.LEFT_W, 1)
  SmallFont.print("Party", 4, BoxView.PARTY_LABEL_Y, COL.grey)
  local count = ("%d/6"):format(l.partyCount)
  SmallFont.print(count, 92 - SmallFont.width(count), BoxView.PARTY_LABEL_Y, COL.grey)
  local cur = l.cursor
  if cur and not cur.tile then drawCursor(cur) end
  for _, cell in ipairs(l.grid) do drawCell(cell, ctx) end
  for _, cell in ipairs(l.party) do drawCell(cell, ctx) end
end

-- MonCard's places under the PC's name line (pc-boxes plan, decision 3 and
-- "The layout"): the card from y 26 so the picture is at y 30, the types
-- from y 87, the item at y 109, the moves from y 116 to the screen's foot.
-- A name line, two lines of pills and four moves leave no room for the
-- party card's rule.
BoxView.CARD_Y = 26
BoxView.CARD_LAYOUT = {}
for k, v in pairs(MonCard.CARD) do BoxView.CARD_LAYOUT[k] = v end
BoxView.CARD_LAYOUT.types, BoxView.CARD_LAYOUT.item, BoxView.CARD_LAYOUT.moves = 61, 83, 90
BoxView.CARD_LAYOUT.rule = nil
BoxView.CARD_LAYOUT.eggLines = 5

-- The card's draw list (MonCard's format), without LOVE: the name line
-- (name, gender at the right edge), then MonCard's card; the box's name
-- card and an empty cell's.
function BoxView.cardList(card, colours)
  local out = {}
  local x0, x1 = BoxView.CARD_X, BoxView.CARD_RIGHT
  out[#out + 1] = { rect = COL.panel, x = x0, y = BoxView.BAR_H, w = x1 - x0 + 1, h = BoxView.H - BoxView.BAR_H }
  out[#out + 1] = { rect = COL.rule, x = x0, y = BoxView.BAR_H, w = 1, h = BoxView.H - BoxView.BAR_H }
  out[#out + 1] = { rect = COL.nameLine, x = x0 + 1, y = BoxView.NAME_LINE_Y, w = x1 - x0, h = BoxView.NAME_LINE_H }
  if not card then return out end
  local line = BoxView.NAME_LINE_Y + 1
  if card.box then
    out[#out + 1] = { small = MonCard.fit(card.box, 56), x = x0 + 4, y = line, colour = COL.white }
    if card.count then out[#out + 1] = { small = card.count, x = x0 + 4, y = BoxView.PIC_Y + 2, colour = COL.grey } end
    return out
  end
  if card.empty then
    out[#out + 1] = { small = "Empty", x = x0 + 4, y = BoxView.PIC_Y + 2, colour = COL.grey }
    return out
  end
  out[#out + 1] = { small = MonCard.fit(card.name or "", BoxView.NAME_LINE_W), x = x0 + 4, y = line,
    colour = COL.white }
  local mark, colour = MonCard.gender(card.gender)
  if mark then out[#out + 1] = { small = mark, x = x1 - 3 - SmallFont.width(mark), y = line, colour = colour } end
  MonCard.card(out, card, x0, BoxView.CARD_Y, colours or {}, { layout = BoxView.CARD_LAYOUT })
  -- Pokérus (decision 11): a small badge on the picture's top-left corner
  -- (the shiny star is on the other), pink while infected, grey when cured.
  if card.pokerus and not card.egg then
    local c = card.pokerus == "cured" and COL.grey or COL.pokerus
    local w = SmallFont.width(BoxView.POKERUS) + 4
    out[#out + 1] = { rect = c, x = BoxView.PIC_X + 1, y = BoxView.PIC_Y + 1, w = w, h = 9, r = 3 }
    out[#out + 1] = { small = BoxView.POKERUS, x = BoxView.PIC_X + 3, y = BoxView.PIC_Y + 2, colour = COL.white }
  end
  return out
end

-- The whole screen, in place of the tile compositor's.
function BoxView.draw(v, ctx)
  local l = BoxView.layout(v)
  BoxView.drawBar(l, v)
  BoxView.drawLeft(l, ctx)
  MonCard.draw(BoxView.cardList(l.card, ctx.typeColours), { pic = ctx.pic })
  if l.cursor and l.cursor.tile then drawCursor(l.cursor) end
  if l.heldMon and ctx.icon then ctx.icon(l.heldMon.mon, l.heldMon.x, l.heldMon.y) end
  if l.heldItem and ctx.mark then ctx.mark(l.heldItem.item, l.heldItem.x, l.heldItem.y) end
  love.graphics.setColor(1, 1, 1, 1)
  return l
end

return BoxView
