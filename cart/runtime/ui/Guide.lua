-- The GUIDE's screen, in three levels (Guide.lua has the entries; the
-- pages plan, docs/dev/guide-pages-plan.md).  Drawn as the OPTIONS screens
-- (ui/OptionsView.lua):
--
--   the categories  a grid of cards, two columns, every category on screen:
--             its name and its number of entries; the bar shows the total of
--             entries, the footer the picked category's description
--   a category  its entries, one row each with "›", a grey "Not yet" when
--             the save has not opened it (it still reads), "Caught" on a
--             legendary's row once it is caught; the bar shows the
--             category's name after the Guide tile and the cursor's place
--             ("3/11"), the footer the picked entry's first words; the
--             scroll is by pixels so the picked row is whole
--   a page    the entry's text, where and when, in the small font: 148 px
--             lines, twelve on screen; the bar shows the entry's title and
--             the page ("1/2")
--
-- On the grid the four directions move over the cards, A opens a category,
-- B closes the guide.  In a category up and down move the cursor, left and
-- right a screenful, A opens the entry, B goes back to the grid.  On a page
-- up and down scroll, A a page down, B back to the category.  Each level's
-- cursor is kept while the guide is open.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.Guide"):gsub("ui%.Guide$", "")
local GuideData = require(ROOT .. "Guide")
local SmallFont = require(ROOT .. "ui.SmallFont")
local OptionIcons = require(ROOT .. "ui.OptionIcons")
local OptionsView = require(ROOT .. "ui.OptionsView")

local Screen = {}
Screen.__index = Screen
Screen.isOpaque = true

Screen.ROWS = 12
Screen.PAGE_W, Screen.PAGE_X, Screen.PAGE_Y, Screen.LINE_H = 148, 6, 24, 9
Screen.TILE_ID = "gleaming.guide"

-- The index of the entry row from `i` in direction `dir` (1 or -1), or nil.
function Screen.nextEntry(rows, i, dir)
  local j = i + dir
  while rows[j] do
    if rows[j].entry then return j end
    j = j + dir
  end
  return nil
end

-- The first entry row.
function Screen.firstEntry(rows) return Screen.nextEntry(rows, 0, 1) end

-- The cursor after `key`.
function Screen.move(rows, cursor, key)
  if key == "up" or key == "down" then
    return Screen.nextEntry(rows, cursor, key == "up" and -1 or 1) or cursor
  end
  if key == "left" or key == "right" then
    local dir = key == "left" and -1 or 1
    local c = cursor
    for _ = 1, Screen.ROWS do
      local n = Screen.nextEntry(rows, c, dir)
      if not n then break end
      c = n
      if math.abs(c - cursor) >= Screen.ROWS then break end
    end
    return c
  end
  return cursor
end

-- The rows' and headings' places in the list, from 0: { { header, y, h }
-- or { index, row, y, h } }, and the list's height.
function Screen.places(rows)
  local out, y = {}, 0
  for i, r in ipairs(rows or {}) do
    if r.heading then
      out[#out + 1] = { header = r.heading, y = y, h = OptionsView.HEADER_H }
      y = y + OptionsView.HEADER_H
    else
      out[#out + 1] = { index = i, row = r, y = y, h = OptionsView.ROW_H }
      y = y + OptionsView.ROW_H
    end
  end
  return out, y
end

-- The pixel scroll that keeps `cursor` whole (its heading too when the
-- heading is right above it), from `scroll`.
function Screen.scrollFor(rows, cursor, scroll)
  local places, total = Screen.places(rows)
  local area = OptionsView.AREA
  scroll = scroll or 0
  for k, p in ipairs(places) do
    if p.index == cursor then
      local top = p.y
      local above = places[k - 1]
      if above and above.header then top = above.y end
      if top < scroll then scroll = top end
      if p.y + p.h > scroll + area then scroll = p.y + p.h - area end
      break
    end
  end
  return math.max(0, math.min(scroll, math.max(0, total - area)))
end

-- What a row shows at its right: "Caught" for a legendary caught, "Not yet"
-- for an entry the save has not opened, or nothing.
function Screen.rowText(row)
  if row.caught then return "Caught" end
  if not row.mark then return "Not yet" end
  return nil
end

function Screen.rowKind(row) return Screen.rowText(row) and "link" or "page" end

-- A category's model for OptionsView's drawing: { title, tile, crumb (the
-- category's name), index, count, items, more, footer }.
function Screen.model(rows, cursor, scroll, crumb)
  local places, total = Screen.places(rows)
  scroll = Screen.scrollFor(rows, cursor, scroll)
  local n, at = 0, 0
  for i, r in ipairs(rows or {}) do
    if r.entry then
      n = n + 1
      if i == cursor then at = n end
    end
  end
  local out = { title = GuideData.TITLE, tile = OptionIcons.lookup(Screen.TILE_ID), crumb = crumb,
    index = at, count = n, scroll = scroll, items = {} }
  local first = true
  for _, p in ipairs(places) do
    local y = OptionsView.LIST_Y + p.y - scroll
    if y + p.h > OptionsView.LIST_Y and y < OptionsView.LIST_Y + OptionsView.AREA then
      if p.header then
        out.items[#out.items + 1] = { header = p.header, y = y }
      else
        out.items[#out.items + 1] = { index = p.index, row = { id = "guide." .. p.row.entry.title }, y = y, h = p.h, hot = p.index == cursor,
          first = first, label = p.row.entry.title, kind = Screen.rowKind(p.row), text = Screen.rowText(p.row),
          notYet = not p.row.mark and not p.row.caught }
        first = false
      end
    else
      first = false
    end
  end
  out.more = scroll + OptionsView.AREA < total
  local r = rows and rows[cursor]
  local foot = r and r.entry and r.entry.text or ""
  if r and r.entry and not r.mark and not r.caught then foot = "Not available yet. Opens: " .. tostring(r.entry.opens) end
  out.footer = OptionsView.footer(foot)
  return out
end

-- ------------------------------------------------------------ the grid

Screen.GRID_X, Screen.GRID_COL, Screen.CARD_W = 3, 78, 75

-- The cards' places for `n` categories: { { x, y, w, h } }, two columns,
-- 19 px a row or less so that every row fits the list.
function Screen.gridPlaces(n)
  local rows = math.max(1, math.ceil(n / 2))
  local pitch = math.min(19, math.floor((OptionsView.AREA + 2) / rows))
  local out = {}
  for i = 1, n do
    local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
    out[i] = { x = Screen.GRID_X + col * Screen.GRID_COL, y = OptionsView.LIST_Y + 2 + row * pitch,
      w = Screen.CARD_W, h = pitch - 3 }
  end
  return out
end

-- The grid's cursor after `key` over `n` cards.  Down from the right column
-- onto a short last row lands on its one card.
function Screen.gridMove(n, i, key)
  local right = (i - 1) % 2 == 1
  if key == "left" then return right and i - 1 or i end
  if key == "right" then return (not right and i + 1 <= n) and i + 1 or i end
  if key == "up" then return i - 2 >= 1 and i - 2 or i end
  if key == "down" then
    if i + 2 <= n then return i + 2 end
    if right and math.ceil(i / 2) < math.ceil(n / 2) then return n end
  end
  return i
end

-- A card's label: the name, or its short form, fitted to the card.
function Screen.cardLabel(cat)
  local room = Screen.CARD_W - 10 - SmallFont.width(tostring(cat.count or 0)) - 4
  local name = cat.name
  if SmallFont.width(name) > room and cat.short then name = cat.short end
  return SmallFont.fit(name, room)
end

-- The grid's model: { title, tile, right ("84 entries"), cards, footer }.
function Screen.gridModel(cats, cursor)
  local total = 0
  for _, c in ipairs(cats or {}) do total = total + (c.count or 0) end
  local out = { title = GuideData.TITLE, tile = OptionIcons.lookup(Screen.TILE_ID),
    right = ("%d entries"):format(total), cards = {} }
  for i, p in ipairs(Screen.gridPlaces(#(cats or {}))) do
    local c = cats[i]
    out.cards[i] = { x = p.x, y = p.y, w = p.w, h = p.h, label = Screen.cardLabel(c),
      count = tostring(c.count or 0), hot = i == cursor }
  end
  local c = cats and cats[cursor]
  out.footer = OptionsView.footer(c and c.desc or "")
  return out
end

-- An entry's page in lines of the small font: its text, then where and
-- when.
function Screen.pageLines(entry)
  local BagView = require(ROOT .. "ui.BagView")
  local w = Screen.PAGE_W
  local out = {}
  for _, l in ipairs(BagView.wrap(entry.text, w)) do out[#out + 1] = l end
  out[#out + 1] = ""
  for _, l in ipairs(BagView.wrap("Where: " .. tostring(entry.where), w)) do out[#out + 1] = l end
  for _, l in ipairs(BagView.wrap("Opens: " .. tostring(entry.opens), w)) do out[#out + 1] = l end
  return out
end

-- A page's offset after `key` on `n` lines.
function Screen.scroll(offset, n, key)
  if key == "up" then offset = offset - 1
  elseif key == "down" then offset = offset + 1
  elseif key == "left" then offset = offset - Screen.ROWS
  elseif key == "right" or key == "a" then offset = offset + Screen.ROWS end
  return math.max(0, math.min(offset, math.max(0, n - Screen.ROWS)))
end

function Screen:wantsFillScale() return true end
function Screen:drawsWidescreen() return true end

-- opts: categories (Guide.categories), onClose().
function Screen.new(ctx, game, opts)
  opts = opts or {}
  local self = setmetatable({}, Screen)
  self.ctx, self.game = ctx, game
  self.cats = opts.categories or {}
  self.onClose = opts.onClose
  self.level = "grid"
  self.catCursor = 1
  self.kept = {}
  self.rowsList = {}
  self.screenId = "GleamingGuide"
  return self
end

-- The open category, or the one under the grid's cursor.
function Screen:category() return self.cats[self.catCursor] end

-- Opens the category under the grid's cursor, on its kept cursor.
function Screen:openCategory()
  local c = self:category()
  if not c then return end
  local kept = self.kept[self.catCursor]
  self.rowsList = c.rows
  self.cursor = kept and kept.cursor or Screen.firstEntry(self.rowsList) or 1
  self.scroll = kept and kept.scroll or 0
  self.level = "list"
end

-- Back to the grid, keeping the category's cursor.
function Screen:closeCategory()
  self.kept[self.catCursor] = { cursor = self.cursor, scroll = self.scroll }
  self.level = "grid"
end

-- The entry under the cursor, or the open page's.
function Screen:current()
  if self.level ~= "list" then return nil end
  local r = self.rowsList[self.cursor]
  return r and r.entry
end

function Screen:playSfx(name)
  local data = self.game and self.game.data
  pcall(function() require("src.core.Sound").play(data, name) end)
end

function Screen:openPage()
  local e = self:current()
  if not e then return end
  self.page = Screen.pageLines(e)
  self.pageTitle = e.title
  self.pageOffset = 0
end

local DIRS = { "up", "down", "left", "right" }

function Screen:update(_dt)
  if self.done then return end
  local input = self.game and self.game.input
  if not input then return end
  if self.page then
    if input:wasPressed("b") then
      self:playSfx("Sfx_ReadText2")
      self.page = nil
      return
    end
    for _, key in ipairs({ "a", "up", "down", "left", "right" }) do
      if input:wasPressed(key) then
        self.pageOffset = Screen.scroll(self.pageOffset, #self.page, key)
        return
      end
    end
    return
  end
  if self.level == "list" then
    if input:wasPressed("b") then
      self:playSfx("Sfx_ReadText2")
      self:closeCategory()
      return
    end
    if input:wasPressed("a") then
      self:playSfx("Sfx_ReadText2")
      self:openPage()
      return
    end
    for _, key in ipairs(DIRS) do
      if input:wasPressed(key) then
        local c = Screen.move(self.rowsList, self.cursor, key)
        if c ~= self.cursor then
          self.cursor = c
          self.scroll = Screen.scrollFor(self.rowsList, c, self.scroll)
        end
        return
      end
    end
    return
  end
  if input:wasPressed("b") then
    self:playSfx("Sfx_ReadText2")
    self.done = true
    if self.onClose then self.onClose() end
    return
  end
  if input:wasPressed("a") then
    self:playSfx("Sfx_ReadText2")
    self:openCategory()
    return
  end
  for _, key in ipairs(DIRS) do
    if input:wasPressed(key) then
      self.catCursor = Screen.gridMove(#self.cats, self.catCursor, key)
      return
    end
  end
end

local function colour(c) love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1) end

-- A name in the bar after the Guide tile, left of the place at the right.
local function crumb(name, right)
  local x = SmallFont.width(GuideData.TITLE) + 28
  local room = OptionsView.W - x - SmallFont.width(right) - 10
  SmallFont.print(SmallFont.fit(name or "", room), x, 6, OptionsView.COLOURS.white)
end

-- The categories' grid.
function Screen:drawGrid()
  local G = love.graphics
  local COL = OptionsView.COLOURS
  local model = Screen.gridModel(self.cats, self.catCursor)
  colour(COL.paper)
  G.rectangle("fill", 0, 0, OptionsView.W, OptionsView.H)
  for _, card in ipairs(model.cards) do
    colour(card.hot and COL.orange or COL.rule)
    G.rectangle("fill", card.x, card.y, card.w, card.h, 3, 3)
    colour(card.hot and COL.picked or COL.panel)
    G.rectangle("fill", card.x + 1, card.y + 1, card.w - 2, card.h - 2, 2, 2)
    local ty = card.y + math.floor((card.h - SmallFont.HEIGHT) / 2)
    SmallFont.print(card.label, card.x + 5, ty, COL.ink)
    SmallFont.print(card.count, card.x + card.w - 4 - SmallFont.width(card.count), ty, COL.grey)
  end
  OptionsView.drawBar(model)
  OptionsView.drawFooter(model)
  return model
end

-- The list, as the OPTIONS screens draw theirs.
function Screen:drawList()
  local G = love.graphics
  local COL = OptionsView.COLOURS
  local cat = self:category()
  local model = Screen.model(self.rowsList, self.cursor, self.scroll, cat and cat.name)
  self.scroll = model.scroll
  colour(COL.paper)
  G.rectangle("fill", 0, 0, OptionsView.W, OptionsView.H)
  for _, item in ipairs(model.items) do
    if item.header then
      colour(COL.panel)
      G.rectangle("fill", 0, item.y, OptionsView.W, OptionsView.HEADER_H)
      SmallFont.print(item.header, 5, item.y + 1, COL.grey)
    else
      OptionsView.drawRow(item, false)
    end
  end
  if model.more then
    colour(COL.ink)
    G.polygon("fill", 1, 115, 7, 115, 4, 118)
  end
  OptionsView.drawBar(model)
  crumb(model.crumb, ("%d/%d"):format(model.index, model.count))
  OptionsView.drawFooter(model)
  return model
end

-- A page: the bar with the entry's title, its lines.
function Screen:drawPage()
  local G = love.graphics
  local COL = OptionsView.COLOURS
  colour(COL.paper)
  G.rectangle("fill", 0, 0, OptionsView.W, OptionsView.H)
  local n, rows = #self.page, Screen.ROWS
  local offset = self.pageOffset or 0
  for row = 0, rows - 1 do
    local line = self.page[offset + row + 1]
    if line then SmallFont.print(line, Screen.PAGE_X, Screen.PAGE_Y + row * Screen.LINE_H, COL.ink) end
  end
  local pages = math.max(1, math.ceil(n / rows))
  local at = math.min(pages, math.floor(offset / rows) + 1)
  if offset + rows >= n then at = pages end
  OptionsView.drawBar({ title = GuideData.TITLE, tile = OptionIcons.lookup(Screen.TILE_ID), index = at, count = pages })
  crumb(self.pageTitle, ("%d/%d"):format(at, pages))
  colour(COL.ink)
  if offset > 0 then G.polygon("fill", 1, 25, 7, 25, 4, 22) end
  if offset + rows < n then G.polygon("fill", 1, 136, 7, 136, 4, 139) end
end

function Screen:drawPanel()
  if self.page then self:drawPage()
  elseif self.level == "list" then self:drawList()
  else self:drawGrid() end
  love.graphics.setColor(1, 1, 1, 1)
end

function Screen:draw()
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withClip(function() self:drawPanel() end)
end

function Screen:drawWidescreen(winW, winH)
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withPanel(winW, winH, 1, 1, 1, function() self:drawPanel() end)
end

return Screen
