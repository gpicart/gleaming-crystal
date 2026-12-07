-- The honey tree's menu (docs/dev/garden-honey-plan.md, decision 8).  Not
-- Polished's; drawn in the extras' look (ui/ExtrasBar.lua):
--
--   the bar     the pen's tile, "Honey tree", at the right the money
--   the rows    eight of 12 px from y 21, one per GardenPen.HONEYS: a drop
--               in the honey's colour, its name, at the right how many are
--               in the bag (Sweet Honey, grey at none) or its price; the
--               honey on the tree says how many visits it has left; a
--               group not reached is a grey drop and "???"
--   the footer  who the picked honey draws (or what went wrong), then the
--               keys and, in orange, the rare chance it gives
--
-- A picks the row (the tree's script asks yes or no and spreads it), B
-- leaves.  `press(key)` is the whole input, so the unit test drives it
-- without a window.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.HoneyMenu"):gsub("ui%.HoneyMenu$", "")
local ExtrasBar = require(ROOT .. "ui.ExtrasBar")
local MonCard = require(ROOT .. "ui.MonCard")

local Menu = {}
Menu.__index = Menu
Menu.isOpaque = true

Menu.ROWS = 8
Menu.ROW_Y, Menu.ROW_H = 21, 12
Menu.TITLE = "Honey tree"
Menu.LOCKED = "???"
Menu.RARE_COL = { 232, 120, 24 }
Menu.ON_COL = { 200, 136, 16 }
Menu.DROP = { ".###.", "#####", "#####", "#####", ".###." }
Menu.FOOTER = {
  any = "Any rare visitor",
  locked = "Not yet...",
  noHoney = "You have no Sweet Honey.",
  poor = "You don't have enough money.",
  keys = "A: spread   B: back",
  rare = "Rare %d%%",
  bag = "In bag: %d",
  left = "On: %d left",
}

local function yen(n)
  local s = tostring(math.floor(n or 0))
  return "\xc2\xa5" .. (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end
Menu.yen = yen

-- A row's text at the right and its colour: the visits left of the honey
-- on the tree, Sweet Honey's count or the price (nothing for "???").
function Menu.rightText(r)
  local COL = ExtrasBar.COL
  if r.left then return Menu.FOOTER.left:format(r.left), Menu.ON_COL end
  if r.locked then return nil end
  if r.bag ~= nil then return Menu.FOOTER.bag:format(r.bag), COL.grey end
  return yen(r.price), COL.ink
end

-- view: { rows, index, money, rare (percent), line }.  A row:
-- { key, label, colour, locked, price, bag (Sweet Honey's count), left
-- (the visits left when it is the one on the tree), draws (the footer's
-- text) }.
function Menu.layout(view)
  local out = {}
  local COL = ExtrasBar.COL
  local rows = view.rows or {}
  ExtrasBar.paper(out, ExtrasBar.FOOT_Y)
  for i = 1, math.min(#rows, Menu.ROWS) do
    local r = rows[i]
    local y = Menu.ROW_Y + (i - 1) * Menu.ROW_H
    if i == view.index then ExtrasBar.hot(out, y, Menu.ROW_H) end
    local dim = r.locked or (r.bag ~= nil and r.bag <= 0)
    out[#out + 1] = { glyph = Menu.DROP, x = 8, y = y + 3, colour = r.locked and COL.faint or r.colour }
    out[#out + 1] = { small = r.locked and Menu.LOCKED or MonCard.fit(r.label, 80), x = 16, y = y + 2,
      colour = r.locked and COL.faint or (dim and COL.grey or COL.ink) }
    local right, col = Menu.rightText(r)
    if right then ExtrasBar.right(out, right, ExtrasBar.RIGHT, y + 2, col) end
  end
  local r = rows[view.index or 1] or {}
  local first = view.line or (r.locked and Menu.FOOTER.locked) or r.draws or ""
  ExtrasBar.footer(out, { first, Menu.FOOTER.keys })
  if not r.locked then
    ExtrasBar.right(out, Menu.FOOTER.rare:format(view.rare or 0), ExtrasBar.RIGHT, ExtrasBar.FOOT_Y + 13,
      Menu.RARE_COL)
  end
  ExtrasBar.title(out, "X_PEN", Menu.TITLE, yen(view.money or 0))
  return out
end

-- opts: rows() -> rows, money() -> n, rare -> percent, sfx(name),
-- onClose(key) (the honey picked, or nil for B).
function Menu.new(game, opts)
  local self = setmetatable({}, Menu)
  self.game, self.opts = game, opts or {}
  self.index = 1
  self.line = nil
  self.delay = 10
  self.screenId = "GleamingHoneyMenu"
  -- The cursor starts on the honey on the tree, if any.
  for i, r in ipairs(self:rows()) do
    if r.left then self.index = i break end
  end
  return self
end

function Menu:rows() return self.opts.rows and self.opts.rows() or {} end
function Menu:sfx(name) if self.opts.sfx then self.opts.sfx(name) end end

-- One key: "up", "down", "a", "b".
function Menu:press(key)
  if self.done then return end
  local rows = self:rows()
  local n = #rows
  if key == "up" and n > 0 then
    self.index = self.index > 1 and self.index - 1 or n
    self.line = nil
  elseif key == "down" and n > 0 then
    self.index = self.index < n and self.index + 1 or 1
    self.line = nil
  elseif key == "a" then
    local r = rows[self.index]
    if not r then return end
    local why
    if r.locked then
      why = Menu.FOOTER.locked
    elseif r.bag ~= nil and r.bag <= 0 then
      why = Menu.FOOTER.noHoney
    elseif r.price and (self.opts.money and self.opts.money() or 0) < r.price then
      why = Menu.FOOTER.poor
    end
    if why then
      self:sfx("Sfx_Wrong")
      self.line = why
      self.last = why
      return
    end
    self.picked = r.key
    self.done = true
  elseif key == "b" then
    self.done = true
  end
end

Menu.INPUT = { "up", "down", "a", "b" }

function Menu:update(_dt)
  if self.done then return end
  if self.delay > 0 then
    self.delay = self.delay - 1
    return
  end
  local input = self.game and self.game.input
  if input then
    for _, k in ipairs(Menu.INPUT) do
      if input:wasPressed(k) then
        self:press(k)
        break
      end
    end
  end
  if self.done then
    local stack = self.game and self.game.stack
    if stack and stack:top() == self then stack:pop() end
    if self.opts.onClose then self.opts.onClose(self.picked) end
  end
end

function Menu.wantsFillScale() return true end
function Menu.drawsWidescreen() return true end

function Menu:drawPanel()
  ExtrasBar.draw(Menu.layout({ rows = self:rows(), index = self.index, line = self.line, rare = self.opts.rare,
    money = self.opts.money and self.opts.money() or 0 }), {})
end

function Menu:draw()
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withClip(function() self:drawPanel() end)
end

function Menu:drawWidescreen(winW, winH)
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withPanel(winW, winH, 1, 1, 1, function() self:drawPanel() end)
end

return Menu
