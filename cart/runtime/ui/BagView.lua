-- The bag, drawn in pixels (docs/dev/bag-plan.md, PR 2).
--
-- The engine's PackMenu keeps the model: the rows, the cursor, the scroll,
-- the pockets, the submenus and every action.  This module draws it:
--
--   the bar    20 px, the START phone's dark bar, a tile per pocket
--              (ui/BagIcons.lua): 14 px wide, the open one 58 px with its
--              name in the small font
--   the cards  five rows of 24 px from y 21 (the engine's VISIBLE_ROWS, so
--              its scroll is used as it is): the item's 24x24 icon, its name
--              in the game's font, its quantity at the right ("×3"), its
--              description in two lines of the small font; the picked row
--              in the phone list's highlight with the cursor
--   the grid   the other view (PR 3, START > View, save.gleamingBagView):
--              six columns by three rows of 26 px cells, the icon in each,
--              the quantity on a badge over 1, the picked cell outlined;
--              under it the picked item's name, quantity and description in
--              three lines.  The cursor moves by cells and the scroll by
--              rows of six (BagView.gridStep, BagView.gridScroll)
--   messages   the engine prints them in its description box: the box is
--              drawn over the bottom of the list only while one is up
--
-- The pure parts (the bar's layout, the descriptions, the rows in view) work
-- without LOVE, for the tests.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.BagView"):gsub("ui%.BagView$", "")
local BagIcons = require(ROOT .. "ui.BagIcons")
local SmallFont = require(ROOT .. "ui.SmallFont")

local BagView = {}

BagView.W, BagView.H = 160, 144
BagView.BAR_H = 20
BagView.TILE_Y, BagView.TILE_H = 3, 14
BagView.TILE_W, BagView.OPEN_W, BagView.TILE_GAP = 14, 58, 2
BagView.BAR_X = 3
BagView.NAME_DX = 15
BagView.CARD_Y, BagView.CARD_H, BagView.ROWS = 21, 24, 5
BagView.ICON_X, BagView.TEXT_X, BagView.RIGHT = 8, 35, 156
BagView.DESC_W = 121
BagView.CARD_LINES = 2

BagView.COLS, BagView.GRID_ROWS, BagView.CELL = 6, 3, 26
BagView.GRID_X, BagView.GRID_Y = 2, 22
BagView.FOOT_Y, BagView.FOOT_W, BagView.FOOT_LINES = 102, 148, 3

BagView.COLOURS = {
  paper = { 248, 248, 248 }, ink = { 24, 24, 32 }, grey = { 120, 128, 144 },
  rule = { 200, 208, 220 }, picked = { 255, 232, 160 }, pickedGrey = { 96, 88, 56 },
  bar = { 32, 36, 56 }, barRule = { 72, 78, 104 }, white = { 248, 248, 248 },
  dimGlyph = { 190, 196, 214 }, well = { 236, 240, 246 }, outline = { 248, 128, 16 },
  moving = { 88, 160, 248 },
}
local COL = BagView.COLOURS

BagView.EMPTY = "Empty"
BagView.HOLD = "(Hold)"

-- ------------------------------------------------------------ pure parts

-- The bar: one entry per pocket, { id, x, w, open }.
function BagView.barLayout(pockets, openIndex)
  local out, x = {}, BagView.BAR_X
  for i, p in ipairs(pockets or {}) do
    local open = i == openIndex
    local w = open and BagView.OPEN_W or BagView.TILE_W
    out[#out + 1] = { id = p.id, x = x, w = w, open = open }
    x = x + w + BagView.TILE_GAP
  end
  return out
end

-- A tile's colour when it is not the open one: darker, toward the bar.
function BagView.dim(c)
  return { math.floor(c[1] * 0.55 + 20), math.floor(c[2] * 0.55 + 20), math.floor(c[3] * 0.55 + 20) }
end

-- `text` in lines of at most `width` pixels of the small font, word by word
-- (a word longer than a line is cut with SmallFont.fit).
function BagView.wrap(text, width)
  local lines, cur = {}, ""
  for word in tostring(text or ""):gmatch("%S+") do
    local t = cur == "" and word or (cur .. " " .. word)
    if SmallFont.width(t) > width and cur ~= "" then
      lines[#lines + 1] = cur
      cur = word
    else
      cur = t
    end
    if SmallFont.width(cur) > width then cur = SmallFont.fit(cur, width) end
  end
  if cur ~= "" then lines[#lines + 1] = cur end
  return lines
end

-- The second halves of Polished's descriptions that follow a real hyphen
-- (checked on every item and move description of 3.2.3).
BagView.COMPOUNDS = { type = true, colored = true, level = true, boost = true, strike = true,
  lowering = true, time = true }
function BagView.rejoin(rest)
  if BagView.COMPOUNDS[rest] then return "-" .. rest end
  return rest
end

-- A description's text as one line: the extractor's <NEXT> and a '\n'
-- joined with a space, "(Hold)" cut inside HELD ITEMS (bag plan, decision 6).
function BagView.plain(text, pocket)
  local s = tostring(text or "")
  -- A word Polished cut over the two lines ("Poké-<NEXT>mon") is one word;
  -- a compound it broke at its own hyphen ("Fire-<NEXT>type") keeps it.
  s = s:gsub("%-<NEXT>(%l+)", BagView.rejoin):gsub("%-\n(%l+)", BagView.rejoin)
  s = s:gsub("<NEXT>", " "):gsub("[\n\f\v]", " ")
  if pocket == "HELD" then s = s:gsub("%s*%(Hold%)", "") end
  return (s:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

-- Logged once each: a description longer than the lines it is given.
BagView.cut = {}

-- The lines of a description: at most `max` lines of `width` pixels.  A
-- longer text is cut (the last line ends in "."), and logged once.
function BagView.describe(text, pocket, max, width, log)
  local lines = BagView.wrap(BagView.plain(text, pocket), width or BagView.DESC_W)
  max = max or BagView.CARD_LINES
  if #lines > max then
    local key = tostring(text)
    if not BagView.cut[key] then
      BagView.cut[key] = true
      if log then log("bag: a description longer than %d lines, cut: %q", max, BagView.plain(text, pocket)) end
    end
    local last = table.concat(lines, " ", max)
    for i = #lines, max, -1 do lines[i] = nil end
    lines[max] = SmallFont.fit(last .. " ...", width or BagView.DESC_W)
  end
  return lines
end

-- A row's description text: the move's for a TM or HM (as the engine's
-- PackMenu:description), else the item's.
function BagView.rowText(menu, row)
  if not row then return nil end
  local items = menu.items or {}
  local def = items[row.id]
  local moveId = def and def.teaches
  if moveId then
    local moves = menu.game and menu.game.data and menu.game.data.moves
    local move = moves and moves[moveId]
    if move and move.description then return move.description end
  end
  return def and def.description or nil
end

-- A missing TM's lines (the TM Radar, TmRadar.lua): its best source,
-- then the move's description, `max` lines in all.
function BagView.missingLines(menu, row, max, width)
  local lines = { SmallFont.fit(row.source or "?", width or BagView.DESC_W) }
  -- The description's first words, cut at a word with no " ...": it is
  -- a reminder of the move, the owned list has it whole.
  local desc = BagView.wrap(BagView.plain(BagView.rowText(menu, row) or "", "TM_HM"), width or BagView.DESC_W)
  for i = 1, math.min(max - 1, #desc) do lines[#lines + 1] = desc[i] end
  return lines
end

-- What a card shows: { name, right (the quantity or the TM's number, or
-- nil), lines, missing (a TM the TM Radar lists) }.
function BagView.card(menu, row, pocket, log, descW)
  local items = menu.items or {}
  local def = items[row.id]
  local name = (row.tmhmLabel and row.teaches) or row.name or tostring(row.id)
  local right
  if pocket == "TM_HM" then
    right = def and (def.tmLabel or def.name) or nil
  elseif pocket ~= "KEY_ITEM" and row.showCount ~= false then
    right = "\xc3\x97" .. tostring(row.count or 1)
  end
  if row.cartMissing then
    return { name = name, right = right, missing = true,
      lines = BagView.missingLines(menu, row, BagView.CARD_LINES, descW or BagView.DESC_W) }
  end
  return { name = name, right = right,
    lines = BagView.describe(BagView.rowText(menu, row), pocket, BagView.CARD_LINES, descW or BagView.DESC_W, log) }
end

-- CATCH RATE's tag (ui/CatchRate.lua): its width, the text and two pixels
-- each side; 0 for none.
function BagView.tagWidth(label)
  return label and SmallFont.width(label) + 4 or 0
end

-- The cards in view: { index, row, y, picked } for each of the five places.
function BagView.cards(menu)
  local out = {}
  local rows = menu.rows or {}
  for k = 1, BagView.ROWS do
    local i = (menu.scroll or 0) + k
    local row = rows[i]
    if not row then break end
    out[#out + 1] = { index = i, row = row, y = BagView.CARD_Y + (k - 1) * BagView.CARD_H,
      picked = i == menu.index }
  end
  return out
end

-- ------------------------------------------------------------ the grid

-- The view a save asks for: "grid" or "cards" (the default).
BagView.VIEWS = { cards = true, grid = true }
function BagView.view(save)
  local v = type(save) == "table" and save.gleamingBagView
  return BagView.VIEWS[v] and v or "cards"
end
function BagView.isGrid(menu)
  return BagView.view(menu and menu.save) == "grid"
end
-- START > View: the other view, kept in the save.
function BagView.toggle(save)
  if type(save) ~= "table" then return "cards" end
  save.gleamingBagView = BagView.view(save) == "grid" and "cards" or "grid"
  return save.gleamingBagView
end

-- The scroll (an index offset, a multiple of six) that shows `index` of
-- `total` cells, from the scroll it had.
function BagView.gridScroll(index, total, scroll)
  local cols, rows = BagView.COLS, BagView.GRID_ROWS
  local row = math.floor((math.max(1, index) - 1) / cols)
  local top = math.floor((scroll or 0) / cols)
  if row < top then top = row elseif row > top + rows - 1 then top = row - rows + 1 end
  local last = math.max(0, math.ceil(total / cols) - rows)
  top = math.max(0, math.min(top, last))
  return top * cols
end

-- Up and down: a row (six cells).  Up on the top row stays; down onto a
-- row shorter than the column goes to its last cell; down on the last row
-- stays.
function BagView.gridStep(index, total, delta)
  local cols = BagView.COLS
  if total < 1 then return 1 end
  local next = index + delta * cols
  if next < 1 then return index end
  if next > total then
    local lastRow = math.floor((total - 1) / cols)
    if math.floor((index - 1) / cols) < lastRow then return total end
    return index
  end
  return next
end

-- Left and right: a cell, or nil at the row's end, where the pocket changes
-- (bag plan, decision 4).  The last cell of a short row is a row's end.
function BagView.gridSide(index, total, delta)
  local col = (index - 1) % BagView.COLS
  if delta < 0 then
    if col == 0 then return nil end
    return index - 1
  end
  if col == BagView.COLS - 1 or index >= total then return nil end
  return index + 1
end

-- The cells in view: { index, row (or nil), x, y, picked }, eighteen.
function BagView.cells(menu)
  local out = {}
  local rows = menu.rows or {}
  for k = 1, BagView.COLS * BagView.GRID_ROWS do
    local i = (menu.scroll or 0) + k
    out[k] = { index = i, row = rows[i], picked = i == menu.index and rows[i] ~= nil,
      x = BagView.GRID_X + ((k - 1) % BagView.COLS) * BagView.CELL,
      y = BagView.GRID_Y + math.floor((k - 1) / BagView.COLS) * BagView.CELL }
  end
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

-- The game's font at a pixel position, `ink` on `paper`.
local function text(str, px, py, paper, ink)
  local Chrome = require("src.ui.gen2.Chrome")
  love.graphics.push()
  love.graphics.translate(px, py)
  Chrome.printThrough(str, 0, 0, { paper, paper, paper, ink }, false, true)
  love.graphics.pop()
end

local function textWidth(str)
  return require("src.render.Font").width(str)
end

-- `colour` and `label` (optional) stand in for the pocket's own (the naming
-- screen's tile: docs/dev/naming-plan.md).
function BagView.drawTile(id, x, y, w, open, colour, label)
  local icon = BagIcons.lookup(id)
  local base = colour or icon.colour
  local c = open and base or BagView.dim(base)
  local dark = { math.floor(c[1] * 0.6), math.floor(c[2] * 0.6), math.floor(c[3] * 0.6) }
  fill(dark, x, y, w, BagView.TILE_H, 3)
  fill(c, x, y, w, BagView.TILE_H - 1, 3)
  local img = BagIcons.image(id)
  if img then
    setColour(open and COL.white or COL.dimGlyph)
    love.graphics.draw(img, x + 2, y + 1)
  end
  if open then SmallFont.print(label or icon.name, x + BagView.NAME_DX, y + 3, COL.white) end
end

function BagView.drawBar(menu)
  fill(COL.bar, 0, 0, BagView.W, BagView.BAR_H)
  fill(COL.barRule, 0, BagView.BAR_H - 1, BagView.W, 1)
  for _, t in ipairs(BagView.barLayout(menu.POCKETS, menu.pocketIndex)) do
    -- The TM Radar's list names itself on the open tile.
    local label = (t.open and menu.cartMissing) and require(ROOT .. "TmRadar").TITLE or nil
    BagView.drawTile(t.id, t.x, BagView.TILE_Y, t.w, t.open, nil, label)
  end
end

local function cursor(x, y, hollow)
  setColour(COL.ink)
  if hollow then
    love.graphics.setLineWidth(1)
    love.graphics.polygon("line", x + 1.5, y + 0.5, x + 1.5, y + 6.5, x + 5.5, y + 3.5)
  else
    love.graphics.polygon("fill", x + 1, y, x + 1, y + 7, x + 5, y + 3.5)
  end
end

-- CATCH RATE's tag, its right edge at x.
local function tag(label, right, y)
  local w = BagView.tagWidth(label)
  fill(COL.bar, right - w, y, w, 8, 2)
  SmallFont.print(label, right - w + 2, y + 1, COL.white)
end

-- One card at y.  `ctx.icon(def, paper)` draws the item's icon, `rate` (or
-- nil) is a ball's CATCH RATE text by id.
function BagView.drawCard(menu, entry, ctx, first, pocket, rate)
  local y = entry.y
  local picked = entry.picked
  local paper = picked and COL.picked or COL.paper
  if picked then fill(COL.picked, 0, y, BagView.W, BagView.CARD_H)
  elseif not first then fill(COL.rule, 8, y, BagView.W - 16, 1) end
  local def = menu.items and menu.items[entry.row.id]
  if ctx.icon then ctx.icon(def, BagView.ICON_X, y, paper) end
  local label = rate and rate(entry.row.id)
  local tagW = BagView.tagWidth(label)
  local card = BagView.card(menu, entry.row, pocket, ctx.log, BagView.DESC_W - (tagW > 0 and tagW + 3 or 0))
  local ink = card.missing and COL.grey or COL.ink
  text(card.name, BagView.TEXT_X, y + 1, paper, ink)
  if label then tag(label, BagView.RIGHT, y + 10) end
  if card.right then
    if pocket == "TM_HM" then
      SmallFont.print(card.right, BagView.RIGHT - SmallFont.width(card.right), y + 2, ink)
    else
      text(card.right, BagView.RIGHT - textWidth(card.right), y + 1, paper, COL.ink)
    end
  end
  for j, line in ipairs(card.lines) do
    -- A missing TM's source reads in ink, its description in grey.
    local c = (card.missing and j == 1) and COL.ink or (picked and COL.pickedGrey or COL.grey)
    SmallFont.print(line, BagView.TEXT_X, y + 10 + (j - 1) * 7, c)
  end
  if picked then cursor(0, y + 8, BagView.hollow(menu)) end
  if menu.switching == entry.index and not picked then cursor(0, y + 8, true) end
end

-- The picked row's cursor is hollow while a submenu, a message or a
-- question is over the list (ScrollingMenu's own rule), not while moving;
-- `cartHollow` while the mart's panel or clerk is over the bag.
function BagView.hollow(menu)
  if menu.cartHollow and not menu.switching then return true end
  if menu.cartSourcesBox then return true end
  return not menu.switching and (menu.submenu or menu.qtyState or menu.confirm or menu.message) and true or false
end

local function arrow(x, y, up)
  setColour(COL.ink)
  if up then love.graphics.polygon("fill", x, y + 3, x + 6, y + 3, x + 3, y)
  else love.graphics.polygon("fill", x, y, x + 6, y, x + 3, y + 3) end
end

function BagView.drawCards(menu, ctx)
  local pocket = menu:pocket().id
  fill(COL.paper, 0, BagView.BAR_H, BagView.W, BagView.H - BagView.BAR_H)
  local cards = BagView.cards(menu)
  if #cards == 0 then
    local empty = menu.cartMissing and require(ROOT .. "TmRadar").ALL_FOUND or BagView.EMPTY
    SmallFont.print(empty, math.floor((BagView.W - SmallFont.width(empty)) / 2), 70, COL.grey)
  end
  local rate = ctx.rate and ctx.rate(menu)
  for k, entry in ipairs(cards) do BagView.drawCard(menu, entry, ctx, k == 1, pocket, rate) end
  -- In the cursor's column, clear of the cursor (at a card's y + 8).
  if (menu.scroll or 0) > 0 then arrow(0, BagView.CARD_Y + 1, true) end
  if (menu.scroll or 0) + BagView.ROWS < #(menu.rows or {}) then arrow(0, 140, false) end
end

local function dashed(x, y, w, h)
  for i = 0, w - 1, 4 do
    love.graphics.rectangle("fill", x + i, y, math.min(2, w - i), 1)
    love.graphics.rectangle("fill", x + i, y + h - 1, math.min(2, w - i), 1)
  end
  for i = 0, h - 1, 4 do
    love.graphics.rectangle("fill", x, y + i, 1, math.min(2, h - i))
    love.graphics.rectangle("fill", x + w - 1, y + i, 1, math.min(2, h - i))
  end
end

function BagView.drawGrid(menu, ctx)
  local pocket = menu:pocket().id
  fill(COL.paper, 0, BagView.BAR_H, BagView.W, BagView.H - BagView.BAR_H)
  fill(COL.well, 0, BagView.BAR_H, BagView.W, BagView.FOOT_Y - BagView.BAR_H)
  local cell = BagView.CELL - 1
  local picked
  local rate = ctx.rate and ctx.rate(menu)
  for _, c in ipairs(BagView.cells(menu)) do
    fill(COL.rule, c.x, c.y, cell, cell, 3)
    fill(COL.paper, c.x + 1, c.y + 1, cell - 2, cell - 2, 2)
    if c.row then
      local def = menu.items and menu.items[c.row.id]
      if ctx.icon then ctx.icon(def, c.x, c.y, COL.paper) end
      local n = tonumber(c.row.count) or 1
      if n > 1 and pocket ~= "KEY_ITEM" and pocket ~= "TM_HM" then
        local label = tostring(n)
        local w = SmallFont.width(label) + 4
        fill(COL.bar, c.x + cell - w, c.y + cell - 8, w, 8, 2)
        SmallFont.print(label, c.x + cell - w + 2, c.y + cell - 7, COL.white)
      end
      local label = rate and rate(c.row.id)
      if label then tag(label, c.x + cell, c.y) end
      if menu.switching == c.index then
        setColour(COL.moving)
        dashed(c.x - 1, c.y - 1, cell + 2, cell + 2)
      end
    end
    if c.picked then picked = c end
  end
  if picked then
    setColour(BagView.hollow(menu) and COL.grey or COL.outline)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", picked.x - 0.5, picked.y - 0.5, cell + 1, cell + 1, 3, 3)
    love.graphics.setLineWidth(1)
  end
  local cols = BagView.COLS
  if (menu.scroll or 0) > 0 then arrow(77, BagView.BAR_H, true) end
  if (menu.scroll or 0) + cols * BagView.GRID_ROWS < #(menu.rows or {}) then arrow(77, BagView.FOOT_Y - 4, false) end
  fill(COL.grey, 0, BagView.FOOT_Y, BagView.W, 1)
  BagView.drawFooter(menu, ctx, pocket, rate)
end

-- The grid's footer: the picked item's name, quantity, tag and description.
function BagView.drawFooter(menu, ctx, pocket, rate)
  local row = menu.rows and menu.rows[menu.index]
  if not row then
    SmallFont.print(BagView.EMPTY, 6, BagView.FOOT_Y + 8, COL.grey)
    return
  end
  local card = BagView.card(menu, row, pocket, ctx.log)
  local label = rate and rate(row.id)
  local tagW = BagView.tagWidth(label)
  local y = BagView.FOOT_Y + 5
  text(card.name, 6, y, COL.paper, COL.ink)
  if card.right then
    if pocket == "TM_HM" then
      SmallFont.print(card.right, BagView.RIGHT - SmallFont.width(card.right), y + 1, COL.ink)
    else
      text(card.right, BagView.RIGHT - textWidth(card.right), y, COL.paper, COL.ink)
    end
  end
  if label then tag(label, BagView.RIGHT, y + 11) end
  local footW = BagView.FOOT_W - (tagW > 0 and tagW + 3 or 0)
  local lines = row.cartMissing and BagView.missingLines(menu, row, BagView.FOOT_LINES, footW)
    or BagView.describe(BagView.rowText(menu, row), pocket, BagView.FOOT_LINES, footW, ctx.log)
  for j, line in ipairs(lines) do
    SmallFont.print(line, 6, y + 12 + (j - 1) * 8, (row.cartMissing and j == 1) and COL.ink or COL.grey)
  end
end

-- The drawing helpers, for the screens drawn in the bag's look (the mart,
-- ui/MartView.lua).
BagView.paint = { colour = setColour, fill = fill, text = text, textWidth = textWidth, cursor = cursor,
  arrow = arrow, tag = tag }

-- The TM Radar's box (TmRadar.box): every source of a missing TM, the
-- place and under it the kind, in a card over the list.
BagView.BOX_X, BagView.BOX_W = 6, 148
function BagView.boxHeight(box)
  return 16 + #box.entries * 15 + 4
end

function BagView.drawSources(box)
  local x, w = BagView.BOX_X, BagView.BOX_W
  local h = BagView.boxHeight(box)
  local y = BagView.BAR_H + math.max(2, math.floor((BagView.H - BagView.BAR_H - h) / 2))
  fill(COL.rule, x - 1, y - 1, w + 2, h + 2, 4)
  fill(COL.paper, x, y, w, h, 3)
  text(box.title or "", x + 5, y + 4, COL.paper, COL.ink)
  if box.number then SmallFont.print(box.number, x + w - 5 - SmallFont.width(box.number), y + 5, COL.ink) end
  fill(COL.rule, x + 4, y + 14, w - 8, 1)
  for i, e in ipairs(box.entries) do
    local ey = y + 17 + (i - 1) * 15
    SmallFont.print(SmallFont.fit(e.place, w - 10), x + 5, ey, COL.ink)
    SmallFont.print(SmallFont.fit(e.kind, w - 10), x + 5, ey + 7, COL.grey)
  end
end

-- The whole screen, in place of the engine's panel.
function BagView.draw(menu, ctx)
  BagView.drawBar(menu)
  if BagView.isGrid(menu) then BagView.drawGrid(menu, ctx) else BagView.drawCards(menu, ctx) end
  if menu.cartSourcesBox then BagView.drawSources(menu.cartSourcesBox) end
  love.graphics.setColor(1, 1, 1, 1)
end

return BagView
