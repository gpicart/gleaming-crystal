-- The Apricorn Box, used from the bag (gpicart, 2026-11-26): a full screen
-- in the bag's grid look (ui/BagView.lua) in place of Polished's two pages
-- of counts (ApricornBox in engine/items/item_effects.asm).
--
--   the bar     the bag's dark bar, the Key items tile open on "Apricorn
--               Box", the box's total at the right
--   the cells   all seven Apricorns, always, in two rows (four, then three
--               set between them): the Apricorn's icon and "×N" under it,
--               the icon greyed at zero and the count in gold at the cap
--               (99, no room for more); the picked cell outlined in orange
--   the footer  the picked Apricorn's name and count, and the ball Kurt
--               makes from it with that ball's icon
--
-- The arrows move the cursor (left and right through the seven, up and down
-- between the rows); B closes it and the bag is back.  A does nothing: the
-- screen is to look at.  The pure parts (the cells, the moves, the counts'
-- colours) work without LOVE, for the tests.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.ApricornBoxView"):gsub("ui%.ApricornBoxView$", "")

local View = {}
View.__index = View
View.isOpaque = true

View.W, View.H = 160, 144
View.BAR_H = 20
View.TITLE = "Apricorn Box"
View.COUNT, View.CAP = 7, 99
View.CELL_W, View.CELL_H = 32, 36
View.ICON_DX, View.ICON_DY, View.COUNT_DY = 4, 3, 27
View.FOOT_Y = 102
View.KURT = "Kurt makes it into a"
View.GOLD = { 200, 140, 0 }

local TIMES = "\xc3\x97"

-- The cells' top left corners: four from x 13 at y 25, three from x 30 at
-- y 63, 35 px apart.
View.CELLS = {}
for i = 1, 4 do View.CELLS[i] = { x = 13 + (i - 1) * 35, y = 25 } end
for i = 1, 3 do View.CELLS[4 + i] = { x = 30 + (i - 1) * 35, y = 63 } end

-- The cursor after `key` from cell `index`.
local DOWN = { 5, 6, 7, 7 }
function View.move(index, key)
  if key == "left" then return math.max(1, index - 1) end
  if key == "right" then return math.min(View.COUNT, index + 1) end
  if key == "down" then return DOWN[index] or index end
  if key == "up" then return index > 4 and index - 4 or index end
  return index
end

-- The cell to open on: the first Apricorn the box holds, else Red.
function View.firstHeld(counts)
  for i = 1, View.COUNT do
    if (tonumber(counts[i]) or 0) > 0 then return i end
  end
  return 1
end

function View.total(counts)
  local sum = 0
  for i = 1, View.COUNT do sum = sum + (tonumber(counts[i]) or 0) end
  return sum
end

-- A count's ink: "grey" at zero, "gold" at the cap, else "ink".
function View.countInk(n)
  n = tonumber(n) or 0
  if n <= 0 then return "grey" end
  if n >= View.CAP then return "gold" end
  return "ink"
end

-- An icon colour greyed toward the cell's paper (an empty slot).
function View.grey(c)
  local g = ((c[1] or 0) + (c[2] or 0) + (c[3] or 0)) / 3
  local v = math.floor(g * 0.35 + 200 * 0.65)
  return { v, v, v }
end

-- opts: counts (seven numbers), names (seven Apricorn names), balls (seven
-- ball names), icon(n, x, y, paper, dim) and ballIcon(n, x, y, paper)
-- (both optional), onClose().
function View.new(game, opts)
  opts = opts or {}
  local self = setmetatable({}, View)
  self.game = game
  self.counts = opts.counts or {}
  self.names = opts.names or {}
  self.balls = opts.balls or {}
  self.icon, self.ballIcon = opts.icon, opts.ballIcon
  self.onClose = opts.onClose
  self.index = View.firstHeld(self.counts)
  self.screenId = "GleamingApricornBox"
  return self
end

function View.wantsFillScale(_) return true end

-- One input step: true once closed.
function View.step(view, pressed)
  if pressed("b") then return true end
  for _, key in ipairs({ "left", "right", "up", "down" }) do
    if pressed(key) then
      view.index = View.move(view.index, key)
      return false
    end
  end
  return false
end

function View:close()
  if self.done then return end
  self.done = true
  local stack = self.game and self.game.stack
  if stack and stack:top() == self then stack:pop() end
  if self.onClose then self.onClose() end
end

function View:update(_dt)
  local input = self.game and self.game.input
  if self.done or not input then return end
  if View.step(self, function(k) return input:wasPressed(k) end) then self:close() end
end

function View:draw()
  local BagView = require(ROOT .. "ui.BagView")
  local SmallFont = require(ROOT .. "ui.SmallFont")
  local P = BagView.paint
  local COL = BagView.COLOURS
  -- The bar.
  P.fill(COL.bar, 0, 0, View.W, View.BAR_H)
  P.fill(COL.barRule, 0, View.BAR_H - 1, View.W, 1)
  BagView.drawTile("KEY_ITEM", BagView.BAR_X, BagView.TILE_Y,
    BagView.NAME_DX + SmallFont.width(View.TITLE) + 4, true, nil, View.TITLE)
  local total = ("%d in all"):format(View.total(self.counts))
  SmallFont.print(total, BagView.RIGHT - SmallFont.width(total), BagView.TILE_Y + 3, COL.dimGlyph)
  -- The cells.
  P.fill(COL.well, 0, View.BAR_H, View.W, View.FOOT_Y - View.BAR_H)
  local inks = { grey = COL.grey, gold = View.GOLD, ink = COL.ink }
  for i, c in ipairs(View.CELLS) do
    P.fill(COL.rule, c.x, c.y, View.CELL_W, View.CELL_H, 3)
    P.fill(COL.paper, c.x + 1, c.y + 1, View.CELL_W - 2, View.CELL_H - 2, 2)
    local n = tonumber(self.counts[i]) or 0
    if self.icon then
      pcall(self.icon, i, c.x + View.ICON_DX, c.y + View.ICON_DY, COL.paper, n <= 0)
      love.graphics.setColor(1, 1, 1, 1)
    end
    local label = TIMES .. n
    SmallFont.print(label, c.x + math.floor((View.CELL_W - SmallFont.width(label)) / 2), c.y + View.COUNT_DY,
      inks[View.countInk(n)])
  end
  local picked = View.CELLS[self.index]
  if picked then
    P.colour(COL.outline)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", picked.x - 0.5, picked.y - 0.5, View.CELL_W + 1, View.CELL_H + 1, 3, 3)
    love.graphics.setLineWidth(1)
  end
  -- The footer.
  P.fill(COL.paper, 0, View.FOOT_Y, View.W, View.H - View.FOOT_Y)
  P.fill(COL.grey, 0, View.FOOT_Y, View.W, 1)
  local y = View.FOOT_Y + 4
  P.text(tostring(self.names[self.index] or "?"), 6, y, COL.paper, COL.ink)
  local count = TIMES .. (tonumber(self.counts[self.index]) or 0)
  P.text(count, BagView.RIGHT - P.textWidth(count), y, COL.paper, COL.ink)
  if self.ballIcon then
    pcall(self.ballIcon, self.index, 4, y + 11, COL.paper)
    love.graphics.setColor(1, 1, 1, 1)
  end
  SmallFont.print(View.KURT, 30, y + 15, COL.grey)
  SmallFont.print(tostring(self.balls[self.index] or "?") .. ".", 30, y + 24, COL.ink)
  love.graphics.setColor(1, 1, 1, 1)
end

return View
