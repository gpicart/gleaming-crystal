-- The garden pen's list, from the sign outside its gate
-- (docs/dev/garden-pen-plan.md, PR 2, decision 16).  Not Polished's; drawn
-- in the extras' look:
--
--   the bar     the pen's tile, "N/M seen" at the right
--   the cards   four of 24 px from y 21, one per row of GardenPen.listRows:
--               the label in the small font ("Rare" in orange for the
--               stages, "Hidden ability" for Red's and the summit's), then
--               up to nine 16 px minis: in the species' colours once seen,
--               a grey silhouette before; a stage not reached shows "???";
--               "Honey" on the rows the group honey on the tree draws
--   the footer  the picked one's name (or "???"), and the pen's chances
--
-- Up and down step a row, left and right a Pokémon in it; B or A closes.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.PenList"):gsub("ui%.PenList$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local ExtrasBar = require(ROOT .. "ui.ExtrasBar")

local PenList = {}
PenList.__index = PenList
PenList.isOpaque = true

PenList.ROWS = 4
PenList.CARD_Y, PenList.CARD_H = 21, 24
PenList.ICON_X, PenList.ICON_W = 8, 16
PenList.TITLE = "Garden pen"
PenList.LOCKED = "???"
PenList.UNSEEN = "???"
PenList.RARE, PenList.HIDDEN = "Rare", "Hidden ability"
PenList.HONEY, PenList.HONEY_COL = "Honey", { 200, 136, 16 }
PenList.RARE_COL, PenList.HIDDEN_COL = { 232, 120, 24 }, { 136, 80, 192 }
PenList.SILHOUETTE = { 112, 116, 132 }

-- The seen count over the rows not locked: seen, total.
function PenList.count(rows)
  local seen, total = 0, 0
  for _, r in ipairs(rows or {}) do
    for _, m in ipairs(r.mons or {}) do
      total = total + 1
      if m.seen then seen = seen + 1 end
    end
  end
  return seen, total
end

-- The cursor { row, col } and the offset after `key`.
function PenList.step(row, col, offset, rows, key)
  local n = #rows
  if key == "up" then row = row - 1
  elseif key == "down" then row = row + 1
  elseif key == "left" then col = col - 1
  elseif key == "right" then col = col + 1 end
  row = math.max(1, math.min(n, row))
  local m = #((rows[row] or {}).mons or {})
  col = math.max(1, math.min(math.max(1, m), col))
  if row <= offset then offset = row - 1 end
  if row > offset + PenList.ROWS then offset = row - PenList.ROWS end
  return row, col, math.max(0, offset)
end

-- A row's tags at the right: `tag` ("Rare" or "Hidden ability"), and
-- "Honey" before it when the group honey on the tree draws the row's.
function PenList.tags(out, r, tag, y)
  if tag then
    ExtrasBar.right(out, tag, ExtrasBar.RIGHT, y + 2, r.hidden and PenList.HIDDEN_COL or PenList.RARE_COL)
  end
  if r.honey then
    local x = ExtrasBar.RIGHT - (tag and (SmallFont.width(tag) + 5) or 0)
    ExtrasBar.right(out, PenList.HONEY, x, y + 2, PenList.HONEY_COL)
  end
end

-- view: { rows, row, col, offset, names (species -> name), odds (the
-- chances' line) }.  The minis are { call = "mini", mon, silhouette }.
function PenList.layout(view)
  local out = {}
  local COL = ExtrasBar.COL
  local rows = view.rows or {}
  local offset = view.offset or 0
  ExtrasBar.paper(out, ExtrasBar.FOOT_Y)
  for k = 1, PenList.ROWS do
    local i = offset + k
    local r = rows[i]
    if not r then break end
    local y = PenList.CARD_Y + (k - 1) * PenList.CARD_H
    if k > 1 then ExtrasBar.rule(out, y) end
    out[#out + 1] = { small = r.label, x = PenList.ICON_X, y = y + 2, colour = COL.ink }
    local tag = r.hidden and PenList.HIDDEN or (r.rare and PenList.RARE) or nil
    PenList.tags(out, r, tag, y)
    if r.locked then
      out[#out + 1] = { small = PenList.LOCKED, x = PenList.ICON_X + 2, y = y + 13, colour = COL.faint }
    end
    for j, m in ipairs(r.mons or {}) do
      local x = PenList.ICON_X + (j - 1) * PenList.ICON_W
      if i == view.row and j == view.col then
        out[#out + 1] = { rect = COL.picked, x = x - 1, y = y + 8, w = PenList.ICON_W + 2, h = 16, r = 2 }
      end
      out[#out + 1] = { call = "mini", mon = m, silhouette = not m.seen, x = x, y = y + 8 }
    end
    if i == view.row and r.locked then
      out[#out + 1] = { glyph = ExtrasBar.CURSOR, x = 2, y = y + 13, colour = COL.ink }
    end
  end
  if offset > 0 then out[#out + 1] = { glyph = ExtrasBar.UP, x = 76, y = 21, colour = COL.ink } end
  if offset + PenList.ROWS < #rows then
    out[#out + 1] = { glyph = ExtrasBar.DOWN, x = 76, y = 115, colour = COL.ink }
  end
  local r = rows[view.row or 1] or {}
  local m = (r.mons or {})[view.col or 1]
  local name
  if r.locked then name = PenList.LOCKED
  elseif m then name = m.seen and ((view.names and view.names(m)) or m.species) or PenList.UNSEEN end
  ExtrasBar.footer(out, { name or "", view.odds })
  local seen, total = PenList.count(rows)
  ExtrasBar.title(out, "X_PEN", PenList.TITLE, ("%d/%d seen"):format(seen, total))
  return out
end

function PenList:wantsFillScale() return true end
function PenList:drawsWidescreen() return true end

-- opts: rows (GardenPen.listRows), odds (text), names(mon), onClose().
function PenList.new(ctx, game, opts)
  opts = opts or {}
  local self = setmetatable({}, PenList)
  self.ctx, self.game = ctx, game
  self.rows = opts.rows or {}
  self.odds = opts.odds
  self.names = opts.names
  self.onClose = opts.onClose
  self.row, self.col, self.offset = 1, 1, 0
  self.screenId = "GleamingPenList"
  return self
end

function PenList:playSfx(name)
  local data = self.game and self.game.data
  pcall(function() require("src.core.Sound").play(data, name) end)
end

function PenList:update(_dt)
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
      self.row, self.col, self.offset = PenList.step(self.row, self.col, self.offset, self.rows, key)
      return
    end
  end
end

-- A mini, in the species' (or form's) colours or as a grey silhouette.
function PenList:drawMini(d)
  local ctx = self.ctx
  if not (ctx and ctx.cache and ctx.icons) then return end
  local Party = require(ROOT .. "ui.Party")
  local mon = { species = d.mon.species, form = d.mon.form, dvs = { form = d.mon.form } }
  if not d.silhouette then
    local data = self.game and self.game.data or {}
    Party.drawMini(ctx, mon, data.gen2Palettes, data, d.x, d.y)
    return
  end
  local img = Party.miniImage(ctx, mon)
  if not img then return end
  local G = love.graphics
  local GbcPalette = require("src.render.GbcPalette")
  local s = PenList.SILHOUETTE
  local c = { s[1], s[2], s[3] }
  local iw, ih = img:getDimensions()
  self.quad = self.quad or G.newQuad(0, 0, 16, 16, iw, ih)
  self.quad:setViewport(0, 0, 16, 16, iw, ih)
  G.setColor(1, 1, 1, 1)
  local function body() G.draw(img, self.quad, d.x, d.y) end
  if GbcPalette.available() then GbcPalette.with({ c, c, c, c }, body) else body() end
end

function PenList:drawPanel()
  ExtrasBar.draw(PenList.layout({ rows = self.rows, row = self.row, col = self.col, offset = self.offset,
    names = self.names, odds = self.odds }), {
    mini = function(d) self:drawMini(d) end,
  })
end

function PenList:draw()
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withClip(function() self:drawPanel() end)
end

function PenList:drawWidescreen(winW, winH)
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withPanel(winW, winH, 1, 1, 1, function() self:drawPanel() end)
end

return PenList
