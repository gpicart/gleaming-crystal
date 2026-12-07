-- The house's guest book: one card per person who has visited the house
-- (HouseVisitors.lua), opened from the table's menu.  Not Polished's; drawn
-- in the extras' look (docs/dev/extras-plan.md, PR 2, decision 10):
--
--   the bar    the guest book's tile, "N guests" at the right
--   the cards  five of 24 px from y 21: the visitor's overworld sprite
--              (facing down, in its palette), the name in the game's font,
--              "Visits N" in the small font, and for the four who fight two
--              pills, wins (green) and losses (red; grey at zero)
--   empty      "Nobody yet." in the middle
--
-- No cursor: up and down scroll a card, left and right a page; A or B
-- closes it.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.GuestBook"):gsub("ui%.GuestBook$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local ExtrasBar = require(ROOT .. "ui.ExtrasBar")

local GuestBook = {}
GuestBook.__index = GuestBook
GuestBook.isOpaque = true

GuestBook.ROWS = 5
GuestBook.CARD_Y, GuestBook.CARD_H = 21, 24
GuestBook.SPRITE_X, GuestBook.TEXT_X = 6, 28
GuestBook.TITLE = "Guest book"
GuestBook.EMPTY = "Nobody yet."
-- Out of everybody who can come (docs/dev/house-life-plan.md, decision 19).
GuestBook.COUNT = "%d/%d guests"
GuestBook.VISITS = "Visits %d"
GuestBook.WIN, GuestBook.LOSS = { 48, 168, 72 }, { 216, 64, 48 }

function GuestBook.countText(n, total)
  return GuestBook.COUNT:format(n, total)
end

-- "PROF.ELM" -> "Prof.Elm": the people's names in mixed case.
function GuestBook.mixed(name)
  name = tostring(name or "")
  if name:upper() ~= name then return name end
  return (name:lower():gsub("(%f[%a]%a)", string.upper))
end

-- The rows from the save's guests, in the people's order: { name, visits,
-- wins, losses (nil for a visitor who does not fight), sprite, rival }.
-- `people`: the visitors' list (HouseVisitors.PEOPLE), `guests`:
-- save.gleamingHouse.guests.
function GuestBook.rows(people, guests)
  local out = {}
  for _, p in ipairs(people or {}) do
    local g = guests and guests[p.key]
    if type(g) == "table" and (tonumber(g.visits) or 0) > 0 then
      out[#out + 1] = { name = GuestBook.mixed(p.name), visits = tonumber(g.visits) or 0,
        wins = p.fight and (tonumber(g.wins) or 0) or nil, losses = p.fight and (tonumber(g.losses) or 0) or nil,
        sprite = p.sprite, rival = p.rival }
    end
  end
  return out
end

-- A row's texts: the name, the visits line, the record ("W2 L1") or nil.
function GuestBook.lines(r)
  local second = GuestBook.VISITS:format(r.visits)
  local record = r.wins and ("W%d L%d"):format(r.wins, r.losses or 0) or nil
  return r.name, second, record
end

-- The offset after `key` on `n` rows.
function GuestBook.step(offset, n, key)
  local rows = GuestBook.ROWS
  if key == "up" then offset = offset - 1
  elseif key == "down" then offset = offset + 1
  elseif key == "left" then offset = offset - rows
  elseif key == "right" then offset = offset + rows end
  return math.max(0, math.min(offset, math.max(0, n - rows)))
end

-- A pill with its right edge at `xr`; returns its left x.
local function pill(out, label, xr, y, colour)
  local w = SmallFont.width(label) + 6
  out[#out + 1] = { rect = colour, x = xr - w, y = y, w = w, h = 11, r = 4 }
  out[#out + 1] = { small = label, x = xr - w + 3, y = y + 2, colour = ExtrasBar.COL.white }
  return xr - w
end

-- view: { rows, offset, total }.  The draw list (ui/MonCard.lua's format; the
-- sprites are { call = "sprite", row } entries the screen draws).
function GuestBook.layout(view)
  local out = {}
  local COL = ExtrasBar.COL
  ExtrasBar.paper(out)
  local rows = view.rows or {}
  local offset = view.offset or 0
  if #rows == 0 then
    out[#out + 1] = { small = GuestBook.EMPTY, x = math.floor((ExtrasBar.W - SmallFont.width(GuestBook.EMPTY)) / 2),
      y = 76, colour = COL.grey }
  end
  for k = 1, GuestBook.ROWS do
    local r = rows[offset + k]
    if not r then break end
    local y = GuestBook.CARD_Y + (k - 1) * GuestBook.CARD_H
    if k > 1 then ExtrasBar.rule(out, y) end
    out[#out + 1] = { call = "sprite", row = r, x = GuestBook.SPRITE_X, y = y + 4 }
    local name, second = GuestBook.lines(r)
    out[#out + 1] = { text = name, x = GuestBook.TEXT_X, y = y + 3, paper = COL.paper, ink = COL.ink }
    out[#out + 1] = { small = second, x = GuestBook.TEXT_X, y = y + 13, colour = COL.grey }
    if r.wins then
      local x = pill(out, "L" .. tostring(r.losses or 0), ExtrasBar.RIGHT, y + 7,
        (r.losses or 0) > 0 and GuestBook.LOSS or COL.faint)
      pill(out, "W" .. tostring(r.wins), x - 3, y + 7, r.wins > 0 and GuestBook.WIN or COL.faint)
    end
  end
  if offset > 0 then out[#out + 1] = { glyph = ExtrasBar.UP, x = 76, y = 21, colour = COL.ink } end
  if offset + GuestBook.ROWS < #rows then
    out[#out + 1] = { glyph = ExtrasBar.DOWN, x = 76, y = 139, colour = COL.ink }
  end
  ExtrasBar.title(out, "X_GUEST", GuestBook.TITLE,
    GuestBook.countText(#rows, view.total or #rows))
  return out
end

function GuestBook:wantsFillScale() return true end
function GuestBook:drawsWidescreen() return true end

-- opts: rows (GuestBook.rows), total (everybody who can come), onClose().
function GuestBook.new(ctx, game, opts)
  opts = opts or {}
  local self = setmetatable({}, GuestBook)
  self.ctx, self.game = ctx, game
  self.rowsList = opts.rows or {}
  self.total = opts.total
  self.onClose = opts.onClose
  self.offset = 0
  self.sprites = {}
  self.screenId = "GleamingGuestBook"
  return self
end

function GuestBook:playSfx(name)
  local data = self.game and self.game.data
  pcall(function() require("src.core.Sound").play(data, name) end)
end

function GuestBook:update(_dt)
  if self.done then return end
  local input = self.game and self.game.input
  if not input then return end
  if input:wasPressed("a") or input:wasPressed("b") then
    self:playSfx("Sfx_ReadText2")
    self.done = true
    if self.onClose then self.onClose() end
    return
  end
  for _, key in ipairs({ "up", "down", "left", "right" }) do
    if input:wasPressed(key) then
      self.offset = GuestBook.step(self.offset, #self.rowsList, key)
      return
    end
  end
end

-- A visitor's overworld sprite, as the phone list draws a caller's.
function GuestBook:spriteFor(r)
  local name = r.sprite
  if not name and r.rival then
    local ok, Rivals = pcall(require, ROOT .. "Rivals")
    local rival = ok and Rivals.byKey(r.rival)
    name = rival and rival.sprite
  end
  if not name then return nil end
  local hit = self.sprites[name]
  if hit ~= nil then return hit or nil end
  self.sprites[name] = false
  local data = self.game and self.game.data or {}
  local def = data.gen2Sprites and data.gen2Sprites[name]
  if not (def and def.image) then return nil end
  local SpriteRenderer = require("src.render.SpriteRenderer")
  local ok, renderer = pcall(SpriteRenderer.new, def, "guestbook:" .. name)
  if not (ok and renderer) then return nil end
  local Palettes = require("src.world.gen2.Palettes")
  local colors = data.gen2Palettes and Palettes.spritePalette(data.gen2Palettes, "day", def)
  if colors then renderer:setObjPalette(colors, "gen2:day:" .. tostring(def.paletteId or 0)) end
  self.sprites[name] = renderer
  return renderer
end

function GuestBook:drawPanel()
  ExtrasBar.draw(GuestBook.layout({ rows = self.rowsList, offset = self.offset, total = self.total }), {
    sprite = function(d)
      local r = self:spriteFor(d.row)
      if r then
        love.graphics.setColor(1, 1, 1, 1)
        r:draw(d.x, d.y, 0, -4, "down", 0, false)
      end
    end,
  })
end

function GuestBook:draw()
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withClip(function() self:drawPanel() end)
end

function GuestBook:drawWidescreen(winW, winH)
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withPanel(winW, winH, 1, 1, 1, function() self:drawPanel() end)
end

return GuestBook
