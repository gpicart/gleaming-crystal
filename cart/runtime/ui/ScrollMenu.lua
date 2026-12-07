-- A text menu that scrolls, for the cart's people whose rows outgrow the
-- engine's script menu (docs/dev/house-life-plan.md, decision 4).
--
-- The engine's vertical script menu draws every row it is given, two tiles
-- apart, from the top of the screen; past five rows and Cancel its frame
-- runs into the text box under it (rows 12-17), which holds the question.
-- This one keeps the script menu's look (a frame at the screen's right
-- edge, as wide as the longest label, the rows two tiles apart, the cursor
-- a column left of the label) and shows five rows at most, scrolling with
-- the cursor: ▲ once the list is scrolled, ▼ while there is more below, as
-- ui/ApricornMenu.lua does.  No wrap.  A answers the row, B answers 0.
--
-- The box and the text go through Chrome, so GleamingUI's cards restyle it
-- like any engine menu.  The pure parts (the scroll, the rows in view, the
-- box) work without LOVE, for the tests.
local MODULE = ...
local PageJump = require((MODULE or "cart.runtime.ui.ScrollMenu"):gsub("ui%.ScrollMenu$", "") .. "ui.PageJump")
local ScrollMenu = {}
ScrollMenu.__index = ScrollMenu
ScrollMenu.isOpaque = false

ScrollMenu.VISIBLE = 5
ScrollMenu.RIGHT = 19
ScrollMenu.SPACING = 2

local UP_ARROW = "\xe2\x96\xb2"
local DOWN_ARROW = "\xe2\x96\xbc"

-- opts: labels (every row, Cancel included, as shown), cursor (default 1),
-- onDone(row or 0).
function ScrollMenu.new(game, opts)
  opts = opts or {}
  local self = setmetatable({}, ScrollMenu)
  self.game = game
  self.data = (game and game.data) or {}
  self.labels = opts.labels or {}
  self.onDone = opts.onDone
  self.index = math.max(1, math.min(#self.labels, tonumber(opts.cursor) or 1))
  self.scroll = 0
  ScrollMenu.ensureVisible(self)
  self.screenId = "GleamingScrollMenu"
  return self
end

function ScrollMenu.wantsFillScale(_) return true end

-- How many rows show at once.
function ScrollMenu.view(menu)
  return math.min(ScrollMenu.VISIBLE, #(menu.labels or {}))
end

-- The frame: { x, y, w, h } in tiles.  As the script menu's header (People
-- .menuHeader): the labels' width plus the cursor's column and the
-- borders, against the right edge; two tiles a row plus the borders.
function ScrollMenu.box(menu)
  local width = 0
  for _, label in ipairs(menu.labels or {}) do
    width = math.max(width, #label)
  end
  local left = ScrollMenu.RIGHT - width - 2
  return { x = left, y = 0, w = ScrollMenu.RIGHT - left + 1, h = ScrollMenu.view(menu) * ScrollMenu.SPACING + 2 }
end

-- The least scroll that keeps the cursor's row in view.
function ScrollMenu.ensureVisible(menu)
  local total = #(menu.labels or {})
  local view = ScrollMenu.view(menu)
  if menu.index <= menu.scroll then
    menu.scroll = menu.index - 1
  elseif menu.index > menu.scroll + view then
    menu.scroll = menu.index - view
  end
  menu.scroll = math.max(0, math.min(menu.scroll, total - view))
end

-- One input step: answers the row (0 for B), or nil.
function ScrollMenu.step(menu, pressed)
  local total = #(menu.labels or {})
  local dir = PageJump.dir(pressed)
  if dir then
    -- A page (ui/PageJump.lua).
    local to, scroll = PageJump.step(menu.index, menu.scroll, total, ScrollMenu.view(menu), dir)
    if to then menu.index, menu.scroll = to, scroll end
  elseif pressed("up") then
    if menu.index > 1 then menu.index = menu.index - 1 end
  elseif pressed("down") then
    if menu.index < total then menu.index = menu.index + 1 end
  elseif pressed("a") then
    return menu.index
  elseif pressed("b") then
    return 0
  end
  ScrollMenu.ensureVisible(menu)
  return nil
end

-- The rows in view: { y (the row's tile line), label, picked }.
function ScrollMenu.rows(menu)
  local out = {}
  for k = 1, ScrollMenu.view(menu) do
    local i = menu.scroll + k
    out[#out + 1] = { y = k * ScrollMenu.SPACING, label = menu.labels[i], picked = i == menu.index, index = i }
  end
  return out
end

-- The arrows to draw: up, down.
function ScrollMenu.arrows(menu)
  return menu.scroll > 0, menu.scroll + ScrollMenu.view(menu) < #(menu.labels or {})
end

function ScrollMenu:playSfx(name)
  local Sound = require("src.core.Sound")
  local sfx = self.data.audio and self.data.audio.sfx
  if sfx and sfx[Sound.resolve(self.data, name)] then Sound.play(self.data, name) end
end

function ScrollMenu:finish(value)
  if self.done then return end
  self.done = true
  local stack = self.game and self.game.stack
  if stack and stack:top() == self then stack:pop() end
  if self.onDone then self.onDone(value) end
end

-- The row under the cursor (drivers read it as they read the script
-- menu's `row`).
function ScrollMenu:currentRow() return self.index end

function ScrollMenu:update(_dt)
  if self.done then return end
  local input = self.game and self.game.input
  if not input then return end
  local answer = ScrollMenu.step(self, function(k) return input:wasPressed(k) end)
  self.row = self.index
  if answer == nil then return end
  self:playSfx("Sfx_ReadText2")
  self:finish(answer)
end

function ScrollMenu:draw()
  local Chrome = require("src.ui.gen2.Chrome")
  local B = ScrollMenu.box(self)
  Chrome.box(B.x, B.y, B.w, B.h)
  for _, row in ipairs(ScrollMenu.rows(self)) do
    if row.picked then Chrome.cursor(B.x + 1, row.y) end
    Chrome.print(row.label or "", B.x + 2, row.y)
  end
  local up, down = ScrollMenu.arrows(self)
  if up then Chrome.print(UP_ARROW, ScrollMenu.RIGHT - 1, 1) end
  if down then Chrome.print(DOWN_ARROW, ScrollMenu.RIGHT - 1, B.h - 2) end
  love.graphics.setColor(1, 1, 1, 1)
end

return ScrollMenu
