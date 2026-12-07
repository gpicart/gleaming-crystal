-- The Battle Hall's type list: the eighteen types with their ranks, picked
-- before each battle.  The cart's own screen, in the extras' look
-- (docs/dev/extras-plan.md, PR 3, decision 14):
--
--   the bar    the Hall's tile, "Pick a type" at the right
--   the grid   three columns of six cells, 52x16 from (2, 22), filled
--              column by column (Normal to Rock, Bug to Grass, Electric to
--              Fairy): the type's pill (36 px, the summary's type colours)
--              and its rank at the right, a star at rank 10; the cursor's
--              cell on the picked colour with an orange ring
--   footer     the type, its rank and the foe's level; "A: battle   B:
--              save and end"
--
-- Up and down step within a column (wrapping), left and right change
-- column (wrapping), A picks (SFX_READ_TEXT_2), B leaves (onCancel).
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.HallTypes"):gsub("ui%.HallTypes$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")
local ExtrasBar = require(ROOT .. "ui.ExtrasBar")
local Party = require(ROOT .. "ui.Party")
local Hall = require(ROOT .. "annex.Hall")

local HallTypes = {}
HallTypes.__index = HallTypes
HallTypes.isOpaque = true

HallTypes.ROWS, HallTypes.COLS = 6, 3
HallTypes.X, HallTypes.Y, HallTypes.CELL_W, HallTypes.CELL_H = 2, 22, 52, 16
HallTypes.PILL_W = 36
HallTypes.HINT = "Pick a type"
HallTypes.HELP = "A: battle   B: save and end"
HallTypes.LINE = "%s   Rank %d   Foe Lv%d"

-- (column 0-2, row 0-5) -> 1..18, and back.
function HallTypes.indexOf(col, row) return col * HallTypes.ROWS + row + 1 end
function HallTypes.place(index)
  local i = index - 1
  return math.floor(i / HallTypes.ROWS), i % HallTypes.ROWS
end

function HallTypes.step(index, key)
  local col, row = HallTypes.place(index)
  if key == "up" then row = (row - 1) % HallTypes.ROWS
  elseif key == "down" then row = (row + 1) % HallTypes.ROWS
  elseif key == "left" then col = (col - 1) % HallTypes.COLS
  elseif key == "right" then col = (col + 1) % HallTypes.COLS end
  return HallTypes.indexOf(col, row)
end

-- The footer's first line for the type at `index`.
function HallTypes.line(ranks, index)
  local id = Hall.TYPES[index or 1]
  local rank = Hall.clampRank((ranks or {})[id] or 1)
  return HallTypes.LINE:format(MonCard.typeName(id), rank, Hall.level(rank))
end

-- view: { ranks = { [typeId] = n }, index, colours = { [typeId] = rgb } }.
-- The draw list (ui/MonCard.lua's format).
function HallTypes.layout(view)
  local out = {}
  local COL = ExtrasBar.COL
  ExtrasBar.paper(out, ExtrasBar.FOOT_Y)
  local colours = view.colours or {}
  for i, id in ipairs(Hall.TYPES) do
    local col, row = HallTypes.place(i)
    local x = HallTypes.X + col * HallTypes.CELL_W
    local y = HallTypes.Y + row * HallTypes.CELL_H
    if i == view.index then
      out[#out + 1] = { rect = COL.outline, x = x, y = y, w = HallTypes.CELL_W, h = HallTypes.CELL_H - 1, r = 3 }
      out[#out + 1] = { rect = COL.picked, x = x + 1, y = y + 1, w = HallTypes.CELL_W - 2, h = HallTypes.CELL_H - 3,
        r = 2 }
    end
    local colour = colours[id] or COL.grey
    local label = MonCard.typeName(id)
    out[#out + 1] = { rect = colour, x = x + 2, y = y + 2, w = HallTypes.PILL_W, h = MonCard.PILL_H, r = 4 }
    out[#out + 1] = { small = label, x = x + 2 + math.floor((HallTypes.PILL_W - SmallFont.width(label)) / 2),
      y = y + 4, colour = MonCard.inkOn(colour) }
    local rank = Hall.clampRank((view.ranks or {})[id] or 1)
    if rank >= Hall.MAX_RANK then
      out[#out + 1] = { star = true, x = x + 41, y = y + 4, colour = COL.gold }
    else
      ExtrasBar.right(out, tostring(rank), x + 48, y + 4, COL.ink)
    end
  end
  ExtrasBar.footer(out, { HallTypes.line(view.ranks, view.index), HallTypes.HELP })
  ExtrasBar.title(out, "X_HALL", nil, HallTypes.HINT)
  return out
end

function HallTypes:wantsFillScale() return true end
function HallTypes:drawsWidescreen() return true end

-- opts: ranks, index, onChoose(typeId), onCancel()
function HallTypes.new(ctx, game, opts)
  opts = opts or {}
  local self = setmetatable({}, HallTypes)
  self.ctx = ctx
  self.game = game
  self.ranks = opts.ranks or {}
  self.index = opts.index or 1
  self.onChoose, self.onCancel = opts.onChoose, opts.onCancel
  return self
end

function HallTypes:view()
  return { ranks = self.ranks, index = self.index, colours = (self.ctx.battleUi or {}).types }
end

function HallTypes:playSfx(name)
  local world = self.game and self.game.world
  if world and world.playSfxNamed then world:playSfxNamed(name) end
end

function HallTypes:update(_dt)
  if self.done then return end
  local input = self.game and self.game.input
  if not input then return end
  if input:wasPressed("a") then
    self:playSfx("Sfx_ReadText2")
    self.done = true
    if self.onChoose then self.onChoose(Hall.TYPES[self.index]) end
    return
  elseif input:wasPressed("b") then
    self:playSfx("Sfx_ReadText2")
    self.done = true
    if self.onCancel then self.onCancel() end
    return
  end
  for _, key in ipairs({ "up", "down", "left", "right" }) do
    if input:wasPressed(key) then
      self.index = HallTypes.step(self.index, key)
      return
    end
  end
end

function HallTypes:drawPanel()
  ExtrasBar.draw(HallTypes.layout(self:view()))
end

function HallTypes:draw()
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withClip(function() self:drawPanel() end)
end

function HallTypes:drawWidescreen(winW, winH)
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withPanel(winW, winH, 1, 1, 1, function() self:drawPanel() end)
end

function HallTypes.apply(mod, cache, Log)
  local ctx = Party.context(cache)
  mod.content.screens:register("GleamingHallTypes", {
    new = function(game, opts) return HallTypes.new(ctx, game, opts) end,
  })
  if Log then Log.say("hall types: the Battle Hall's type list") end
end

return HallTypes
