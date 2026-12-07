-- The Pokegear's phone list (docs/dev/pokegear-phone-plan.md, PR 1).
--
-- The card keeps Polished's strip, black fill and one box (tile rows 3 to
-- 17, under the strip's arrow); the list inside it is drawn in pixels over
-- the tile layer, six rows of 17 px:
--
--   [sprite] Name                      [marks]
--              class - place  (the small font, ui/SmallFont.lua)
--
-- The sprite is the contact's overworld sprite facing down (the trainer's
-- object on its map, or a small table for Mom, Elm, Bill, Lyra and Buena).
-- The marks: crossed swords for a rematch, a present for an item, a blue
-- notice for news (PhoneBook.marks).  While a call or the Call / Delete
-- menu is up, their boxes are the tile layer's and are drawn again over the
-- list (PhoneList.overlays).
--
-- Plain Lua but for PhoneList.draw.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.PhoneList"):gsub("ui%.PhoneList$", "")
local PhoneBook = require(ROOT .. "PhoneBook")
local SmallFont = require((MODULE or "cart.runtime.ui.PhoneList"):gsub("PhoneList$", "SmallFont"))

local PhoneList = {}

-- The list's place in pixels: the box's inside is tile rows 4-16, columns
-- 1-18 (104 px: six rows of 17 and two to spare).
PhoneList.X, PhoneList.Y, PhoneList.W = 8, 33, 144
PhoneList.ROW_H = 17
PhoneList.ROWS = PhoneBook.ROWS
PhoneList.SPRITE_X = 10
PhoneList.TEXT_X = 28
PhoneList.MARK_W = 12  -- an 11 px mark and its gap

-- The list's colours (the plan's mock-ups): the paper, the ink, the second
-- line's grey, the rule between rows, the picked row.
PhoneList.COLOURS = {
  paper = { 248, 248, 248 }, ink = { 24, 24, 32 }, grey = { 120, 128, 144 },
  rule = { 200, 208, 220 }, picked = { 255, 232, 160 },
}

-- The sprites of the numbers that are not trainers, by the engine's
-- non-trainer number (data/phone/non_trainer_names.asm's order; Buena is 6).
PhoneList.NON_TRAINER_SPRITES = {
  [1] = "SPRITE_MOM", [3] = "SPRITE_BILL", [4] = "SPRITE_ELM", [5] = "SPRITE_LYRA", [6] = "SPRITE_BUENA",
}

-- The marks' drawings, all 11x11 (gpicart: a 7x7 cross read as a plain X, and
-- the marks the same size): '#' the colour, 'o' the outline (the ink), 'w'
-- white, and a mark's own `palette` for the rest.  `drawMark` centres one
-- on a 7 px line of text; the list centres them on the row's two lines.
PhoneList.MARKS = {
  rematch = { colour = { 64, 72, 104 },
    palette = { l = { 176, 188, 212 }, g = { 224, 152, 16 }, h = { 112, 56, 16 } }, rows = {
    "ll.......ll",
    "l#l.....l#l",
    ".l#l...l#l.",
    "..l#l.l#l..",
    "...l#l#l...",
    "....l#l....",
    "..ggl.lgg..",
    "...gg.gg...",
    "..hhg.ghh..",
    ".hh.....hh.",
    "oo.......oo",
  } },
  item = { colour = { 40, 152, 96 }, rows = {
    "..oo...oo..",
    ".owwo.owwo.",
    "..ooowooo..",
    "ooooooooooo",
    "o####w####o",
    "ooooooooooo",
    ".o###w###o.",
    ".o###w###o.",
    ".o###w###o.",
    ".o###w###o.",
    ".ooooooooo.",
  } },
  news = { colour = { 48, 112, 208 }, rows = {
    ".ooooooooo.",
    "o#########o",
    "o####w####o",
    "o###www###o",
    "o###www###o",
    "o####w####o",
    "o####w####o",
    "o#########o",
    "o####w####o",
    "o#########o",
    ".ooooooooo.",
  } },
}

-- A mark's width in pixels (0 for an unknown kind).
function PhoneList.markWidth(kind)
  local m = PhoneList.MARKS[kind]
  return m and #m.rows[1] or 0
end

-- ------------------------------------------------------------ the rows

-- The rows in view: { id, name, second, sprite = { name, palette }, marks }
-- for numbers `scroll + 1` .. `scroll + ROWS` of `list` (compacted).
-- `info(id)` answers { name, className, place, sprite, marks } for a number.
function PhoneList.rows(list, scroll, info)
  local out = {}
  for i = 1, PhoneList.ROWS do
    local id = list[(scroll or 0) + i]
    if not id then break end
    local c = info(id) or {}
    local max = PhoneList.W - (PhoneList.TEXT_X - PhoneList.X) - 2
    out[i] = { id = id, name = c.name or "", className = c.className, place = c.place,
      second = SmallFont.fit(PhoneBook.second(c.className, c.place, max, SmallFont.width), max),
      sprite = c.sprite, marks = c.marks or {} }
  end
  return out
end

-- The y of row `i` (1-based).
function PhoneList.rowY(i)
  return PhoneList.Y + (i - 1) * PhoneList.ROW_H
end

-- ------------------------------------------------------------ LOVE

local markImages = {}

local function markImage(kind, ink)
  local m = PhoneList.MARKS[kind]
  if not m then return nil end
  local key = kind .. ":" .. table.concat(ink, ",")
  if markImages[key] then return markImages[key] end
  local w, h = PhoneList.markWidth(kind), #m.rows
  local data = love.image.newImageData(w, h)
  for y = 1, h do
    local row = m.rows[y]
    for x = 1, w do
      local c = row:sub(x, x)
      local own = m.palette and m.palette[c]
      if own then
        data:setPixel(x - 1, y - 1, own[1] / 255, own[2] / 255, own[3] / 255, 1)
      elseif c == "#" then
        data:setPixel(x - 1, y - 1, m.colour[1] / 255, m.colour[2] / 255, m.colour[3] / 255, 1)
      elseif c == "o" then
        data:setPixel(x - 1, y - 1, ink[1] / 255, ink[2] / 255, ink[3] / 255, 1)
      elseif c == "w" then
        data:setPixel(x - 1, y - 1, 1, 1, 1, 1)
      end
    end
  end
  local img = love.graphics.newImage(data)
  img:setFilter("nearest", "nearest")
  markImages[key] = img
  return img
end

local function setColour(c)
  love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
end

-- The game's font at a pixel position, `ink` on `paper`.
local function text(str, px, py, paper, ink)
  local Chrome = require("src.ui.gen2.Chrome")
  love.graphics.push()
  love.graphics.translate(px, py)
  Chrome.printThrough(str, 0, 0, { paper, paper, paper, ink }, false, true)
  love.graphics.pop()
end

-- One mark on the 7 px line at (x, y), its outline in `ink`.
function PhoneList.drawMark(kind, x, y, ink)
  local img = markImage(kind, ink or PhoneList.COLOURS.ink)
  if not img then return end
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(img, x, y - math.floor((img:getHeight() - 7) / 2))
end

-- One row at y: `row` = { name, second, marks }, `picked`, `sprite` a
-- SpriteRenderer or nil.  Takes a row record, not a contact, so other cards
-- can draw the same rows.
function PhoneList.drawRow(row, y, picked, sprite, rule)
  local G = love.graphics
  local C = PhoneList.COLOURS
  local bg = picked and C.picked or C.paper
  setColour(bg)
  G.rectangle("fill", PhoneList.X, y, PhoneList.W, PhoneList.ROW_H)
  if rule then
    setColour(C.rule)
    G.rectangle("fill", PhoneList.X + 2, y + PhoneList.ROW_H - 1, PhoneList.W - 4, 1)
  end
  if sprite then
    G.setColor(1, 1, 1, 1)
    sprite:draw(PhoneList.SPRITE_X, y, 0, -4, "down", 0, false)
  end
  text(row.name or "", PhoneList.TEXT_X, y + 1, bg, C.ink)
  SmallFont.print(row.second or "", PhoneList.TEXT_X, y + 9, C.grey)
  local mx = PhoneList.X + PhoneList.W - 1
  for k = #(row.marks or {}), 1, -1 do
    local kind = row.marks[k].kind
    mx = mx - PhoneList.markWidth(kind) - 1
    PhoneList.drawMark(kind, mx, y + 5, C.ink)   -- 11 px from y + 3: the row's middle
  end
end

-- `view.rows` (PhoneList.rows), `view.cursor` (0-based), `view.hideBelow`
-- (a y the rows must not cross: the call's box), `spriteOf(row)` a
-- SpriteRenderer or nil.
function PhoneList.draw(view, spriteOf)
  local G = love.graphics
  local C = PhoneList.COLOURS
  local bottom = view.hideBelow or (PhoneList.Y + PhoneList.ROWS * PhoneList.ROW_H + 2)
  setColour(C.paper)
  G.rectangle("fill", PhoneList.X, PhoneList.Y - 1, PhoneList.W, bottom - PhoneList.Y + 1)
  local rows = view.rows or {}
  for i, row in ipairs(rows) do
    local y = PhoneList.rowY(i)
    if y + PhoneList.ROW_H > bottom then break end
    PhoneList.drawRow(row, y, (i - 1) == view.cursor, spriteOf and spriteOf(row), i < #rows)
  end
  G.setColor(1, 1, 1, 1)
end

-- Draws the tile layer's boxes (`boxes`, { x, y, w, h } in tiles) again
-- over the list, from the Gbc screen's background canvas.
function PhoneList.overlays(screen, boxes)
  local canvas = screen and screen.bgCanvas
  if not canvas then return end
  local G = love.graphics
  local cw, ch = canvas:getDimensions()
  G.setColor(1, 1, 1, 1)
  for _, b in ipairs(boxes or {}) do
    local q = G.newQuad(b[1] * 8, b[2] * 8, b[3] * 8, b[4] * 8, cw, ch)
    G.draw(canvas, q, b[1] * 8, b[2] * 8)
  end
end

return PhoneList
