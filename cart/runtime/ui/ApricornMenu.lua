-- Kurt's Apricorn menu: Polished's Kurt_SelectApricorn
-- (engine/events/kurt.asm), a scrolling menu over the map, with each
-- Apricorn's icon.
--
-- The engine's script menu draws every row it is given and has no scroll,
-- so a box holding five or more kinds ran past the bottom of the frame, and
-- the "Name  x N" rows ran past its right edge.  Polished's menu (read off
-- the ROM): a frame from (0,0), four names two tiles apart, the cursor a
-- column left of the name, no wrap, Cancel after the last Apricorn
-- (ScrollingMenu_CancelString) and SCROLLINGMENU_DISPLAY_ARROWS: ▲ once the
-- list is scrolled, ▼ while there is more below.  Polished's
-- PlaceMenuApricornQuantity returns before it prints for a real Apricorn
-- (`and a / ret nz`), so the ROM shows names only; the count is printed
-- here, where the routine meant it, a line under the name.
--
-- GleamingUI adds the Apricorn's icon (ApricornIcon in its
-- ApricornIconPalettes colours, the picture Polished shows when a tree
-- gives one).  A 24x24 icon needs three tiles a row, so the box spans the
-- screen (0,0)-(19,11) and shows three rows, not four:
--
--   a row       three tiles from (1,1): the cursor at column 1 on the
--               middle line, the icon at columns 2-4, the name at column 5
--               on the first half line, "×NN" at column 14 a line below
--   Cancel      the name alone, on the middle line
--   arrows      ▲ at (18,1), ▼ at (18,10), clear of the longest name
--               ("Blk Apricorn" ends at column 16)
--
-- The box and the text go through Chrome, so GleamingUI's cards restyle it
-- like any engine menu.  A answers the row (Cancel is 0), B answers 0.  The
-- pure parts (the scroll, the rows in view) work without LOVE, for the
-- tests.
local MODULE = ...
local PageJump = require((MODULE or "cart.runtime.ui.ApricornMenu"):gsub("ui%.ApricornMenu$", "") .. "ui.PageJump")
local ApricornMenu = {}
ApricornMenu.__index = ApricornMenu
ApricornMenu.isOpaque = false

ApricornMenu.BOX = { x = 0, y = 0, w = 20, h = 12 }
ApricornMenu.CURSOR_X, ApricornMenu.ICON_X, ApricornMenu.NAME_X = 1, 2, 5
ApricornMenu.TOP, ApricornMenu.SPACING = 1, 3
ApricornMenu.COUNT_X = 14
-- The icon's picture fills its top 18 rows: three pixels down centres it.
ApricornMenu.ICON_DY = 3
ApricornMenu.VISIBLE = 3
ApricornMenu.ARROW_X, ApricornMenu.UP_Y, ApricornMenu.DOWN_Y = 18, 1, 10
ApricornMenu.CANCEL = "Cancel"

local TIMES = "\xc3\x97"
local UP_ARROW = "\xe2\x96\xb2"
local DOWN_ARROW = "\xe2\x96\xbc"

-- opts: rows ({ n, name, count } per Apricorn, Cancel is added), cursor
-- (the row to open on, default 1), icon(n, x, y) (draws Apricorn n's icon
-- at pixel x, y; optional), onDone(row or 0).
function ApricornMenu.new(game, opts)
  opts = opts or {}
  local self = setmetatable({}, ApricornMenu)
  self.game = game
  self.data = (game and game.data) or {}
  self.rows = opts.rows or {}
  self.onDone = opts.onDone
  self.icon = opts.icon
  self.index = math.max(1, math.min(ApricornMenu.total(self), tonumber(opts.cursor) or 1))
  self.scroll = 0
  ApricornMenu.ensureVisible(self)
  self.screenId = "GleamingApricornMenu"
  return self
end

function ApricornMenu.wantsFillScale(_) return true end

-- The rows and Cancel.
function ApricornMenu.total(menu) return #(menu.rows or {}) + 1 end

-- The least scroll that keeps the cursor's row in view.
function ApricornMenu.ensureVisible(menu)
  local total = ApricornMenu.total(menu)
  local view = math.min(ApricornMenu.VISIBLE, total)
  if menu.index <= menu.scroll then
    menu.scroll = menu.index - 1
  elseif menu.index > menu.scroll + view then
    menu.scroll = menu.index - view
  end
  menu.scroll = math.max(0, math.min(menu.scroll, total - view))
end

-- One input step: answers the row (0 for Cancel or B), or nil.
function ApricornMenu.step(menu, pressed)
  local total = ApricornMenu.total(menu)
  local dir = PageJump.dir(pressed)
  if dir then
    -- A page (ui/PageJump.lua).
    local to, scroll = PageJump.step(menu.index, menu.scroll, total, math.min(ApricornMenu.VISIBLE, total), dir)
    if to then menu.index, menu.scroll = to, scroll end
  elseif pressed("up") then
    if menu.index > 1 then menu.index = menu.index - 1 end
  elseif pressed("down") then
    if menu.index < total then menu.index = menu.index + 1 end
  elseif pressed("a") then
    return menu.index < total and menu.index or 0
  elseif pressed("b") then
    return 0
  end
  ApricornMenu.ensureVisible(menu)
  return nil
end

-- The rows in view: { y (the row's top tile), n, name, count, cancel,
-- picked }.
function ApricornMenu.view(menu)
  local out = {}
  local total = ApricornMenu.total(menu)
  for k = 1, ApricornMenu.VISIBLE do
    local i = menu.scroll + k
    if i > total then break end
    local row = menu.rows[i]
    out[#out + 1] = { y = ApricornMenu.TOP + (k - 1) * ApricornMenu.SPACING,
      n = row and row.n or nil, name = row and row.name or ApricornMenu.CANCEL, count = row and row.count or nil,
      cancel = row == nil, picked = i == menu.index }
  end
  return out
end

function ApricornMenu:playSfx(name)
  local Sound = require("src.core.Sound")
  local sfx = self.data.audio and self.data.audio.sfx
  if sfx and sfx[Sound.resolve(self.data, name)] then Sound.play(self.data, name) end
end

function ApricornMenu:finish(value)
  if self.done then return end
  self.done = true
  local stack = self.game and self.game.stack
  if stack and stack:top() == self then stack:pop() end
  if self.onDone then self.onDone(value) end
end

function ApricornMenu:update(_dt)
  if self.done then return end
  local input = self.game and self.game.input
  if not input then return end
  local answer = ApricornMenu.step(self, function(k) return input:wasPressed(k) end)
  if answer == nil then return end
  self:playSfx("Sfx_ReadText2")
  self:finish(answer)
end

function ApricornMenu:drawPanel()
  local Chrome = require("src.ui.gen2.Chrome")
  local M = ApricornMenu
  local B = M.BOX
  Chrome.box(B.x, B.y, B.w, B.h)
  for _, row in ipairs(M.view(self)) do
    if row.picked then Chrome.cursor(M.CURSOR_X, row.y + 1) end
    if row.cancel then
      Chrome.print(row.name, M.NAME_X, row.y + 1)
    else
      if self.icon and row.n then
        self.icon(row.n, M.ICON_X * 8, row.y * 8 + M.ICON_DY)
        love.graphics.setColor(1, 1, 1, 1)
      end
      Chrome.print(row.name, M.NAME_X, row.y + 0.5)
      if row.count then Chrome.print(TIMES .. ("%2d"):format(row.count), M.COUNT_X, row.y + 1.5) end
    end
  end
  if self.scroll > 0 then Chrome.print(UP_ARROW, M.ARROW_X, M.UP_Y) end
  if self.scroll + M.VISIBLE < M.total(self) then Chrome.print(DOWN_ARROW, M.ARROW_X, M.DOWN_Y) end
  love.graphics.setColor(1, 1, 1, 1)
end

function ApricornMenu:draw()
  self:drawPanel()
end

return ApricornMenu
