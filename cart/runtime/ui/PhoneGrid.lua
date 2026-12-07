-- The phone START menu's grid, without LOVE (docs/dev/phone-menu-plan.md).
--
-- Three icons a row, three rows in view.  It stands in for the engine's
-- Chrome.List on the START menu object, so it keeps the fields the engine's
-- StartMenu and the cart's modules read from `menu.list`: `items`, `index`
-- and :current().  `cols` tells a driver that up and down move a row.
--
-- The moves:
--   left / right   the icon before / after, wrapping across rows and ends
--   up / down      the icon above / below; down on a row with no icon right
--                  under the cursor lands on the last icon (a short last
--                  row), down on the last row wraps to the first row's same
--                  column, up on the first row to the last row's (or the
--                  last icon when that column is empty)
-- The view scrolls a row at a time to keep the cursor in it.
local PhoneGrid = {}
PhoneGrid.__index = PhoneGrid

PhoneGrid.COLS = 3
PhoneGrid.ROWS = 3

-- opts: items, index, cols, rows, onChoose(value, index), onCancel(), onMove()
function PhoneGrid.new(opts)
  local self = setmetatable({}, PhoneGrid)
  self.items = opts.items or {}
  self.cols = opts.cols or PhoneGrid.COLS
  self.rows = opts.rows or PhoneGrid.ROWS
  self.onChoose = opts.onChoose
  self.onCancel = opts.onCancel
  self.onMove = opts.onMove
  self.index = math.max(1, math.min(opts.index or 1, math.max(1, #self.items)))
  self.scroll = 0
  self:ensureVisible()
  return self
end

function PhoneGrid:current()
  return self.items[self.index]
end

-- 0-based row and column of item `i`.
function PhoneGrid:rowOf(i) return math.floor((i - 1) / self.cols) end
function PhoneGrid:colOf(i) return (i - 1) % self.cols end
function PhoneGrid:rowCount() return math.ceil(#self.items / self.cols) end

function PhoneGrid:ensureVisible()
  local row = self:rowOf(self.index)
  if row < self.scroll then
    self.scroll = row
  elseif row >= self.scroll + self.rows then
    self.scroll = row - self.rows + 1
  end
  self.scroll = math.max(0, math.min(self.scroll, math.max(0, self:rowCount() - self.rows)))
end

-- Where `dir` takes the cursor from `index`, or nil when it stays.
function PhoneGrid:target(dir)
  local n = #self.items
  if n == 0 then return nil end
  local i, cols = self.index, self.cols
  local lastRow = self:rowCount() - 1
  if dir == "left" then
    return i > 1 and i - 1 or n
  elseif dir == "right" then
    return i < n and i + 1 or 1
  elseif dir == "down" then
    if i + cols <= n then return i + cols end
    if self:rowOf(i) < lastRow then return n end
    return self:colOf(i) + 1
  elseif dir == "up" then
    if i - cols >= 1 then return i - cols end
    return math.min(lastRow * cols + self:colOf(i) + 1, n)
  end
  return nil
end

function PhoneGrid:move(dir)
  local to = self:target(dir)
  if not to or to == self.index then return false end
  self.index = to
  self:ensureVisible()
  if self.onMove then self.onMove(self:current() and self:current().value, self.index) end
  return true
end

-- The engine's List:update shape: true when the press was consumed.
function PhoneGrid:update(input)
  if not input then return false end
  for _, dir in ipairs({ "up", "down", "left", "right" }) do
    if input:wasPressed(dir) then
      self:move(dir)
      return true
    end
  end
  if input:wasPressed("a") then
    local item = self:current()
    if item and not item.disabled and self.onChoose then
      self.onChoose(item.value, self.index)
    end
    return true
  elseif input:wasPressed("b") then
    if self.onCancel then self.onCancel() end
    return true
  end
  return false
end

-- The items in view, as { index, row, col } (row and col 0-based in view).
function PhoneGrid:visible()
  local out = {}
  local first = self.scroll * self.cols + 1
  for i = first, math.min(#self.items, first + self.rows * self.cols - 1) do
    out[#out + 1] = { index = i, row = self:rowOf(i) - self.scroll, col = self:colOf(i) }
  end
  return out
end

function PhoneGrid:moreAbove() return self.scroll > 0 end
function PhoneGrid:moreBelow() return self.scroll + self.rows < self:rowCount() end

return PhoneGrid
