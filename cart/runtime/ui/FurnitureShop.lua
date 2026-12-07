-- The estate agent's furniture catalogue (docs/dev/furniture-plan.md,
-- PR 1).  Not Polished's: the house's furniture (HouseFurniture.lua) is the
-- mod's.  Drawn in the extras' look (ui/ExtrasBar.lua):
--
--   the bar     the house's tile, "Furniture", at the right the money
--   the rows    eight of 12 px from y 21: the piece's name, at the right
--               its price, or "Owned"
--   the footer  what happened last (bought, owned, short of money), then
--               the keys
--
-- A buys the row (once each), B leaves.  `press(key)` is the whole input,
-- so the unit test drives it without a window.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.FurnitureShop"):gsub("ui%.FurnitureShop$", "")
local PageJump = require(ROOT .. "ui.PageJump")
local ExtrasBar = require(ROOT .. "ui.ExtrasBar")
local MonCard = require(ROOT .. "ui.MonCard")

local Shop = {}
Shop.__index = Shop
Shop.isOpaque = true

Shop.ROWS = 8
Shop.ROW_Y, Shop.ROW_H = 21, 12
Shop.TITLE = "Furniture"
Shop.OWNED = "Owned"
-- The footer's lines (the small font, 152 px; not a text box).
Shop.FOOTER = {
  hello = "Which piece would you like?",
  bought = "The %s is yours!",
  owned = "You have that one already.",
  poor = "You don't have enough money.",
  keys = "A: buy   B: back",
}

local function yen(n)
  local s = tostring(math.floor(n or 0))
  return "\xc2\xa5" .. (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end
Shop.yen = yen

function Shop.scrollFor(index, offset, n)
  local rows = Shop.ROWS
  if index <= offset then offset = index - 1 end
  if index > offset + rows then offset = index - rows end
  return math.max(0, math.min(offset, math.max(0, n - rows)))
end

-- view: { rows ({ name, price, owned }), index, offset, money, line }.
function Shop.layout(view)
  local out = {}
  local COL = ExtrasBar.COL
  local rows = view.rows or {}
  local offset = view.offset or 0
  ExtrasBar.paper(out, ExtrasBar.FOOT_Y)
  for k = 1, Shop.ROWS do
    local i = offset + k
    local r = rows[i]
    if not r then break end
    local y = Shop.ROW_Y + (k - 1) * Shop.ROW_H
    if i == view.index then ExtrasBar.hot(out, y, Shop.ROW_H) end
    local right = r.owned and Shop.OWNED or yen(r.price)
    out[#out + 1] = { small = MonCard.fit(r.name, 90), x = 8, y = y + 2, colour = r.owned and COL.grey or COL.ink }
    ExtrasBar.right(out, right, ExtrasBar.RIGHT, y + 2, r.owned and COL.grey or COL.ink)
  end
  if offset > 0 then out[#out + 1] = { glyph = ExtrasBar.UP, x = 76, y = 22, colour = COL.ink } end
  if offset + Shop.ROWS < #rows then out[#out + 1] = { glyph = ExtrasBar.DOWN, x = 76, y = 115, colour = COL.ink } end
  ExtrasBar.footer(out, { view.line or Shop.FOOTER.hello, Shop.FOOTER.keys })
  ExtrasBar.title(out, "X_FURNITURE", Shop.TITLE, yen(view.money or 0))
  return out
end

-- opts: rows() -> rows, money() -> n, buy(id) -> ok, why; sfx(name);
-- onClose().
function Shop.new(game, opts)
  local self = setmetatable({}, Shop)
  self.game, self.opts = game, opts or {}
  self.index, self.offset = 1, 0
  self.line = nil
  self.delay = 10
  self.screenId = "GleamingFurnitureShop"
  return self
end

function Shop:rows() return self.opts.rows and self.opts.rows() or {} end
function Shop:sfx(name) if self.opts.sfx then self.opts.sfx(name) end end

-- One key: "up", "down", "left", "right" (a page, ui/PageJump.lua), "a",
-- "b".
function Shop:press(key)
  if self.done then return end
  local rows = self:rows()
  local n = #rows
  if key == "left" or key == "right" then
    local to, offset = PageJump.step(self.index, self.offset, n, Shop.ROWS, key == "left" and -1 or 1)
    if to then self.index, self.offset = to, offset end
  elseif key == "up" and n > 0 then
    self.index = self.index > 1 and self.index - 1 or n
  elseif key == "down" and n > 0 then
    self.index = self.index < n and self.index + 1 or 1
  elseif key == "a" then
    local r = rows[self.index]
    if not r then return end
    local ok, why = false, "none"
    if self.opts.buy then ok, why = self.opts.buy(r.id) end
    if ok then
      self:sfx("Sfx_Transaction")
      self.line = Shop.FOOTER.bought:format(r.name)
    else
      self:sfx("Sfx_Wrong")
      self.line = why == "owned" and Shop.FOOTER.owned or Shop.FOOTER.poor
    end
    self.last = ok and ("bought:" .. r.id) or why
  elseif key == "b" then
    self.done = true
  end
  self.offset = Shop.scrollFor(self.index, self.offset, n)
end

Shop.INPUT = { "up", "down", "left", "right", "a", "b" }

function Shop:update(_dt)
  if self.done then return end
  if self.delay > 0 then
    self.delay = self.delay - 1
    return
  end
  local input = self.game and self.game.input
  if input then
    for _, k in ipairs(Shop.INPUT) do
      if input:wasPressed(k) then
        self:press(k)
        break
      end
    end
  end
  if self.done then
    local stack = self.game and self.game.stack
    if stack and stack:top() == self then stack:pop() end
    if self.opts.onClose then self.opts.onClose() end
  end
end

function Shop.wantsFillScale() return true end
function Shop.drawsWidescreen() return true end

function Shop:drawPanel()
  ExtrasBar.draw(Shop.layout({ rows = self:rows(), index = self.index, offset = self.offset,
    money = self.opts.money and self.opts.money() or 0, line = self.line }), {})
end

function Shop:draw()
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withClip(function() self:drawPanel() end)
end

function Shop:drawWidescreen(winW, winH)
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withPanel(winW, winH, 1, 1, 1, function() self:drawPanel() end)
end

return Shop
