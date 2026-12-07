-- The gardener's harvest: a small list over the map of what he picked, each
-- kind with its icon (gpicart, 2026-11-26), while his line stands in the
-- text box under it.  The layout is ui/ApricornMenu.lua's rows without the
-- cursor:
--
--   a row       three tiles from (1,1): the icon at columns 1-3, the name
--               at column 4 on the first half line, "×NN" a line below
--   the box     from (0,0), as wide as the longest name needs and as tall
--               as its rows (three at most), so one kind is a small card
--   arrows      ▲ / ▼ at the box's right edge while more is above / below;
--               up and down scroll
--
-- A or B closes it.  The pure parts (the box, the rows in view, the scroll)
-- work without LOVE, for the tests.
local HarvestList = {}
HarvestList.__index = HarvestList
HarvestList.isOpaque = false

HarvestList.ICON_X, HarvestList.NAME_X = 1, 4
HarvestList.TOP, HarvestList.SPACING = 1, 3
HarvestList.VISIBLE = 3
-- The icon's picture fills its top 18 rows: three pixels down centres it.
HarvestList.ICON_DY = 3

local TIMES = "\xc3\x97"
local UP_ARROW = "\xe2\x96\xb2"
local DOWN_ARROW = "\xe2\x96\xbc"

-- opts: rows ({ name, count, ... } per kind; the rest is the icon's),
-- icon(row, x, y) (draws a row's icon at pixel x, y; optional), onDone().
function HarvestList.new(game, opts)
  opts = opts or {}
  local self = setmetatable({}, HarvestList)
  self.game = game
  self.data = (game and game.data) or {}
  self.rows = opts.rows or {}
  self.icon = opts.icon
  self.onDone = opts.onDone
  self.scroll = 0
  self.screenId = "GleamingHarvestList"
  return self
end

function HarvestList.wantsFillScale(_) return true end

function HarvestList.view(list)
  return math.min(HarvestList.VISIBLE, #(list.rows or {}))
end

-- The frame { x, y, w, h } in tiles: the longest name (or "×NN") after the
-- icon, a column for the arrows, the borders.
function HarvestList.box(list)
  local width = 3
  for _, row in ipairs(list.rows or {}) do
    local glyphs = 0
    for _ in tostring(row.name or ""):gmatch("[%z\1-\127\194-\244][\128-\191]*") do glyphs = glyphs + 1 end
    width = math.max(width, glyphs)
  end
  local w = math.min(20, HarvestList.NAME_X + width + 2)
  return { x = 0, y = 0, w = w, h = HarvestList.view(list) * HarvestList.SPACING + 2 }
end

-- The rows in view: { y (the row's top tile line), row }.
function HarvestList.inView(list)
  local out = {}
  for k = 1, HarvestList.view(list) do
    local row = list.rows[list.scroll + k]
    out[#out + 1] = { y = HarvestList.TOP + (k - 1) * HarvestList.SPACING, row = row }
  end
  return out
end

function HarvestList.arrows(list)
  return list.scroll > 0, list.scroll + HarvestList.view(list) < #(list.rows or {})
end

-- One input step: true once closed.
function HarvestList.step(list, pressed)
  local most = math.max(0, #(list.rows or {}) - HarvestList.view(list))
  if pressed("up") then
    list.scroll = math.max(0, list.scroll - 1)
  elseif pressed("down") then
    list.scroll = math.min(most, list.scroll + 1)
  elseif pressed("a") or pressed("b") then
    return true
  end
  return false
end

function HarvestList:playSfx(name)
  local Sound = require("src.core.Sound")
  local sfx = self.data.audio and self.data.audio.sfx
  if sfx and sfx[Sound.resolve(self.data, name)] then Sound.play(self.data, name) end
end

function HarvestList:finish()
  if self.done then return end
  self.done = true
  local stack = self.game and self.game.stack
  if stack and stack:top() == self then stack:pop() end
  if self.onDone then self.onDone() end
end

function HarvestList:update(_dt)
  if self.done then return end
  local input = self.game and self.game.input
  if not input then return end
  if HarvestList.step(self, function(k) return input:wasPressed(k) end) then
    self:playSfx("Sfx_ReadText2")
    self:finish()
  end
end

function HarvestList:draw()
  local Chrome = require("src.ui.gen2.Chrome")
  local M = HarvestList
  local B = M.box(self)
  Chrome.box(B.x, B.y, B.w, B.h)
  for _, v in ipairs(M.inView(self)) do
    local row = v.row
    if self.icon then
      pcall(self.icon, row, (B.x + M.ICON_X) * 8, v.y * 8 + M.ICON_DY)
      love.graphics.setColor(1, 1, 1, 1)
    end
    Chrome.print(tostring(row.name or ""), B.x + M.NAME_X, v.y + 0.5)
    Chrome.print(TIMES .. ("%d"):format(tonumber(row.count) or 0), B.x + M.NAME_X, v.y + 1.5)
  end
  local up, down = M.arrows(self)
  if up then Chrome.print(UP_ARROW, B.x + B.w - 2, 1) end
  if down then Chrome.print(DOWN_ARROW, B.x + B.w - 2, B.h - 2) end
  love.graphics.setColor(1, 1, 1, 1)
end

return HarvestList
