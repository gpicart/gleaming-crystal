-- The debug menu's screen (docs/dev/debug-menu-plan.md, decision 1): one
-- list screen that every page of the menu is drawn with, in GleamingUI's
-- extras look (cart/runtime/ui/ExtrasBar.lua):
--
--   the bar     20 px, dark: "DEBUG" and the page's name in white, "DEV
--               BUILD" in gold at the right
--   the tabs    (a page with tabs, the warp's regions) a strip from y 21,
--               the picked one underlined in orange; Select steps to the
--               next one (L and R, where a pad has them, step either way)
--   the rows    12 px each, the label at the left, the current value in
--               grey at the right; the picked row is the extras' hot row
--   the footer  one line on the panel colour: the keys ("A Open  B Back"),
--               or for a moment after an action what it did, in green
--
-- Up and down step a row, left and right a page (ui/PageJump.lua), A runs
-- the row, B goes back.  Pure but for the drawing.
local MODULE = ...
local BASE = (MODULE or "cart.debug.DebugList"):gsub("debug%.DebugList$", "")
local SmallFont = require(BASE .. "runtime.ui.SmallFont")
local MonCard = require(BASE .. "runtime.ui.MonCard")
local ExtrasBar = require(BASE .. "runtime.ui.ExtrasBar")
local PageJump = require(BASE .. "runtime.ui.PageJump")

local DebugList = {}
DebugList.__index = DebugList
DebugList.isOpaque = true

DebugList.W, DebugList.H = 160, 144
DebugList.BAR_H = 20
DebugList.TABS_Y, DebugList.TABS_H = 20, 13
DebugList.ROW_H = 12
DebugList.FOOT_Y = 131
DebugList.LEFT, DebugList.RIGHT = 8, 152
DebugList.TITLE = "DEBUG"
DebugList.BADGE = "DEV BUILD"
DebugList.NOTE_FRAMES = 120

local COL = ExtrasBar.COL
DebugList.COL = {
  gold = { 232, 176, 48 }, green = { 40, 152, 96 }, red = { 208, 56, 48 },
  tab = { 232, 236, 244 }, underline = COL.outline,
}

-- The first row of the list's area and how many rows show.
function DebugList.area(hasTabs)
  local y0 = hasTabs and (DebugList.TABS_Y + DebugList.TABS_H + 1) or (DebugList.BAR_H + 1)
  return y0, math.floor((DebugList.FOOT_Y - y0) / DebugList.ROW_H)
end

-- The least scroll that keeps `index` in view.
function DebugList.scrollFor(index, scroll, total, view)
  if index <= scroll then scroll = index - 1
  elseif index > scroll + view then scroll = index - view end
  return math.max(0, math.min(scroll, math.max(0, total - view)))
end

-- One key on a list of `total` rows with `view` in view: the new index and
-- scroll.  Answers the same index when nothing moves.
function DebugList.move(index, scroll, total, view, key)
  if total < 1 then return 1, 0 end
  if key == "up" then index = math.max(1, index - 1)
  elseif key == "down" then index = math.min(total, index + 1)
  elseif key == "left" or key == "right" then
    local to, s = PageJump.step(index, scroll, total, view, key == "left" and -1 or 1)
    if to then return to, s end
  end
  return index, DebugList.scrollFor(index, scroll, total, view)
end

-- The value's text, fitted between the label and the right edge.
local function valueText(row, labelW)
  local v = row.value
  if v == nil or v == "" then return nil end
  return MonCard.fit(tostring(v), DebugList.RIGHT - DebugList.LEFT - labelW - 8)
end

-- The tabs' strip: the picked one dark and underlined in orange.
function DebugList.tabsLayout(out, tabs, tab)
  out[#out + 1] = { rect = DebugList.COL.tab, x = 0, y = DebugList.TABS_Y, w = DebugList.W, h = DebugList.TABS_H }
  local x = 6
  for i, label in ipairs(tabs) do
    local w = SmallFont.width(label)
    local picked = i == tab
    out[#out + 1] = { small = label, x = x, y = DebugList.TABS_Y + 3, colour = picked and COL.ink or COL.grey }
    if picked then
      out[#out + 1] = { rect = DebugList.COL.underline, x = x - 1, y = DebugList.TABS_Y + DebugList.TABS_H - 2,
        w = w + 2, h = 2 }
    end
    x = x + w + 10
  end
end

-- The draw list.  view: { title, tabs, tab, rows ({ label, value, colour,
-- dim }), index, scroll, hint, note, noteColour }.
function DebugList.layout(view)
  local out = {}
  local rows = view.rows or {}
  local hasTabs = view.tabs and #view.tabs > 0
  local y0, n = DebugList.area(hasTabs)
  out[#out + 1] = { rect = COL.paper, x = 0, y = 0, w = DebugList.W, h = DebugList.H }
  -- The bar.
  out[#out + 1] = { rect = COL.bar, x = 0, y = 0, w = DebugList.W, h = DebugList.BAR_H }
  out[#out + 1] = { rect = COL.barRule, x = 0, y = DebugList.BAR_H - 1, w = DebugList.W, h = 1 }
  out[#out + 1] = { small = DebugList.TITLE, x = 5, y = 6, colour = COL.white }
  local badgeX = DebugList.W - 4 - SmallFont.width(DebugList.BADGE)
  if view.title and view.title ~= "" then
    local x = 5 + SmallFont.width(DebugList.TITLE) + 6
    out[#out + 1] = { small = MonCard.fit(view.title, badgeX - x - 4), x = x, y = 6, colour = COL.white }
  end
  out[#out + 1] = { small = DebugList.BADGE, x = badgeX, y = 6, colour = DebugList.COL.gold }
  if hasTabs then DebugList.tabsLayout(out, view.tabs, view.tab) end
  -- The rows.
  local scroll = view.scroll or 0
  for k = 1, n do
    local i = scroll + k
    local row = rows[i]
    if not row then break end
    local y = y0 + (k - 1) * DebugList.ROW_H
    if i == view.index then
      ExtrasBar.hot(out, y, DebugList.ROW_H - 1)
    end
    local label = MonCard.fit(tostring(row.label or ""), DebugList.RIGHT - DebugList.LEFT)
    local labelW = SmallFont.width(label)
    out[#out + 1] = { small = label, x = DebugList.LEFT, y = y + 2, colour = row.dim and COL.grey or COL.ink }
    local value = valueText(row, labelW)
    if value then
      out[#out + 1] = { small = value, x = DebugList.RIGHT - SmallFont.width(value), y = y + 2,
        colour = row.colour or COL.grey }
    end
    if i ~= view.index then
      out[#out + 1] = { rect = COL.rule, x = DebugList.LEFT, y = y + DebugList.ROW_H - 1,
        w = DebugList.RIGHT - DebugList.LEFT, h = 1 }
    end
  end
  if #rows == 0 then
    out[#out + 1] = { small = "Nothing here", x = DebugList.LEFT, y = y0 + 2, colour = COL.grey }
  end
  if scroll > 0 then out[#out + 1] = { glyph = ExtrasBar.UP, x = 150, y = y0 - 5, colour = COL.ink } end
  if scroll + n < #rows then
    out[#out + 1] = { glyph = ExtrasBar.DOWN, x = 150, y = DebugList.FOOT_Y - 5, colour = COL.ink }
  end
  -- The footer.
  out[#out + 1] = { rect = COL.panel, x = 0, y = DebugList.FOOT_Y, w = DebugList.W, h = DebugList.H - DebugList.FOOT_Y }
  out[#out + 1] = { rect = COL.rule, x = 0, y = DebugList.FOOT_Y, w = DebugList.W, h = 1 }
  local line, colour = view.hint or "", COL.grey
  if view.note and view.note ~= "" then line, colour = view.note, view.noteColour or DebugList.COL.green end
  out[#out + 1] = { small = MonCard.fit(line, DebugList.W - 10), x = 5, y = DebugList.FOOT_Y + 3, colour = colour }
  return out
end

-- ------------------------------------------------------------ the screen

-- opts: title, rows (a function answering the rows, called on every
-- change, so a value is always the current one), tabs (labels), tab,
-- onTab(i) (Select or L/R changed the tab), hint, onClose(), index.
function DebugList.new(game, opts)
  opts = opts or {}
  local self = setmetatable({}, DebugList)
  self.game = game
  self.title = opts.title
  self.rowsFn = opts.rows or function() return {} end
  self.tabs = opts.tabs
  self.tab = opts.tab or 1
  self.onTab = opts.onTab
  self.hint = opts.hint or "A Open   B Back"
  self.onClose = opts.onClose
  self.index, self.scroll = opts.index or 1, 0
  self.screenId = "GleamingDebugList"
  self:refresh()
  return self
end

function DebugList.wantsFillScale(_) return true end
function DebugList.drawsWidescreen(_) return true end

function DebugList:view()
  local _, n = DebugList.area(self.tabs and #self.tabs > 0)
  return n
end

-- Reads the rows again (after an action, or a tab change).
function DebugList:refresh()
  self.rows = self.rowsFn(self) or {}
  local total = #self.rows
  self.index = math.max(1, math.min(self.index, math.max(1, total)))
  self.scroll = DebugList.scrollFor(self.index, self.scroll, total, self:view())
end

-- The footer's line for a moment.
function DebugList:say(text, colour)
  self.note, self.noteColour, self.noteFrames = text, colour, DebugList.NOTE_FRAMES
end

function DebugList:playSfx(name)
  local data = self.game and self.game.data
  pcall(function() require("src.core.Sound").play(data, name) end)
end

function DebugList:close()
  if self.done then return end
  self.done = true
  local stack = self.game and self.game.stack
  if stack and stack:top() == self then stack:pop() end
  if self.onClose then self.onClose() end
end

-- One input step; `pressed(key)` answers whether a key was pressed.
function DebugList:step(pressed)
  if pressed("b") then
    self:playSfx("Sfx_ReadText2")
    return self:close()
  end
  -- The Game Boy has no shoulder keys: Select steps to the next tab,
  -- wrapping; L and R stay for a pad that has them.
  if self.tabs and #self.tabs > 1 and (pressed("select") or pressed("l") or pressed("r")) then
    local n = #self.tabs
    self.tab = (self.tab - 1 + (pressed("l") and -1 or 1)) % n + 1
    self.index, self.scroll = 1, 0
    if self.onTab then self.onTab(self.tab) end
    self:refresh()
    return
  end
  if pressed("a") then
    local row = self.rows[self.index]
    if row and row.action then
      self:playSfx("Sfx_ReadText2")
      row.action(self, row)
      if not self.done then self:refresh() end
    end
    return
  end
  for _, key in ipairs({ "up", "down", "left", "right" }) do
    if pressed(key) then
      self.index, self.scroll = DebugList.move(self.index, self.scroll, #self.rows, self:view(), key)
      return
    end
  end
end

function DebugList:update(_dt)
  if self.done then return end
  if self.noteFrames then
    self.noteFrames = self.noteFrames - 1
    if self.noteFrames <= 0 then self.note, self.noteFrames = nil, nil end
  end
  local input = self.game and self.game.input
  if not input then return end
  self:step(function(k) return input:wasPressed(k) end)
end

function DebugList:layoutNow()
  return DebugList.layout({
    title = self.title, tabs = self.tabs, tab = self.tab, rows = self.rows, index = self.index,
    scroll = self.scroll, hint = self.hint, note = self.note, noteColour = self.noteColour,
  })
end

function DebugList:drawPanel()
  ExtrasBar.draw(self:layoutNow(), {})
end

function DebugList:draw()
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withClip(function() self:drawPanel() end)
end

function DebugList:drawWidescreen(winW, winH)
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withPanel(winW, winH, 1, 1, 1, function() self:drawPanel() end)
end

return DebugList
