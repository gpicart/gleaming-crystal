-- The Battle Arcade's roulette: sixteen panels on a 4x4 board, a cursor
-- that runs over them, A stops it.  The cart's own screen, in the extras'
-- look (docs/dev/extras-plan.md, PR 3, decision 15):
--
--   the bar    the Arcade's tile, "Battle N of 7" at the right
--   the board  four rows of four cards, 37x22 at a pitch of 39x24 from
--              (3, 23): the effect's label (the data's, Arcade.EFFECTS)
--              over a pill with whom it hits ("YOU", "FOE" or "ALL"); the
--              card's colour by whom it is good for: blue when it hits the
--              foe or helps the player, red when it hurts the player, grey
--              when it is neutral
--   the cursor a gold ring around the card filled in its ink, the label
--              white; it steps in reading order every `speed` frames
--   footer     what the cursor's panel does, "A: stop!" at the right
--
-- A stops the cursor (SFX_READ_TEXT_2); the landed panel blinks three
-- times, then onStop(panelId).
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.ArcadeBoard"):gsub("ui%.ArcadeBoard$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local ExtrasBar = require(ROOT .. "ui.ExtrasBar")
local Party = require(ROOT .. "ui.Party")
local Arcade = require(ROOT .. "annex.Arcade")
local L = require(ROOT .. "annex.Lines")

local ArcadeBoard = {}
ArcadeBoard.__index = ArcadeBoard
ArcadeBoard.isOpaque = true

ArcadeBoard.COLS, ArcadeBoard.ROWS = 4, 4
ArcadeBoard.X, ArcadeBoard.Y = 3, 23
ArcadeBoard.CELL_W, ArcadeBoard.CELL_H, ArcadeBoard.PITCH_X, ArcadeBoard.PITCH_Y = 37, 22, 39, 24
-- The cards' colours by lean: { ground, ink }.
ArcadeBoard.PAL = {
  good = { { 224, 236, 255 }, { 48, 96, 208 } },
  bad = { { 255, 226, 222 }, { 208, 56, 48 } },
  neutral = { { 232, 234, 240 }, { 96, 104, 120 } },
}
ArcadeBoard.BLINKS = 3
ArcadeBoard.BLINK_FRAMES = 8

local function fill(text, values)
  return (text:gsub("{(%u+)}", function(k) return values[k] ~= nil and tostring(values[k]) or nil end))
end

-- Panel n (1..16) -> its card's top-left corner.
function ArcadeBoard.place(n)
  local i = n - 1
  local col, row = i % ArcadeBoard.COLS, math.floor(i / ArcadeBoard.COLS)
  return ArcadeBoard.X + col * ArcadeBoard.PITCH_X, ArcadeBoard.Y + row * ArcadeBoard.PITCH_Y
end

function ArcadeBoard.next(n, count)
  return n % (count or 16) + 1
end

-- What a panel does, on one line (the stop's lines, Annex.panelLines).
function ArcadeBoard.describe(panel)
  if not panel then return "" end
  local e = L.effect[panel.effect] or ""
  local def, lead = panel.def, ""
  if def.mons or def.level then lead = (L.who[panel.who] or "") .. " "
  elseif def.stage then lead = (L.lead[panel.who] or "") .. " " end
  return ((lead .. e):gsub("\n", " "))
end

-- view: { board = { ids }, index, lit (the cursor drawn), battle, stopped }.
-- The draw list (ui/MonCard.lua's format).
function ArcadeBoard.layout(view)
  local out = {}
  local COL = ExtrasBar.COL
  ExtrasBar.paper(out, ExtrasBar.FOOT_Y)
  for n, id in ipairs(view.board or {}) do
    local panel = Arcade.panel(id)
    if panel then
      local x, y = ArcadeBoard.place(n)
      local pal = ArcadeBoard.PAL[Arcade.lean(panel)]
      local ground, ink, label, pill, word = pal[1], pal[2], pal[2], pal[2], COL.white
      local w, h = ArcadeBoard.CELL_W, ArcadeBoard.CELL_H
      if n == view.index and view.lit ~= false then
        out[#out + 1] = { rect = COL.gold, x = x - 1, y = y - 1, w = w + 2, h = h + 2, r = 4 }
        out[#out + 1] = { rect = ink, x = x + 1, y = y + 1, w = w - 2, h = h - 2, r = 3 }
        label, pill, word = COL.white, COL.white, ink
      else
        out[#out + 1] = { rect = ground, x = x, y = y, w = w, h = h, r = 3 }
      end
      local text = panel.def.label
      out[#out + 1] = { small = text, x = x + math.floor((w - SmallFont.width(text)) / 2), y = y + 3,
        colour = label }
      local whom = L.whom[panel.who] or ""
      local pw = SmallFont.width(whom) + 6
      local px = x + math.floor((w - pw) / 2)
      out[#out + 1] = { rect = pill, x = px, y = y + 11, w = pw, h = 9, r = 3 }
      out[#out + 1] = { small = whom, x = px + 3, y = y + 12, colour = word }
    end
  end
  local board = view.board or {}
  ExtrasBar.footer(out, { ArcadeBoard.describe(Arcade.panel(board[view.index or 1])) })
  if not view.stopped then ExtrasBar.right(out, L.boardStop, ExtrasBar.RIGHT, ExtrasBar.FOOT_Y + 13, COL.grey) end
  ExtrasBar.title(out, "X_ARCADE", nil, fill(L.boardBattle, { N = view.battle or 1 }))
  return out
end

function ArcadeBoard:wantsFillScale() return true end
function ArcadeBoard:drawsWidescreen() return true end

-- opts: board (sixteen ids), speed (frames a step), battle, start (the
-- cursor's first panel), onStop(id)
function ArcadeBoard.new(ctx, game, opts)
  opts = opts or {}
  local self = setmetatable({}, ArcadeBoard)
  self.ctx = ctx
  self.game = game
  self.board = opts.board or Arcade.BOARD
  self.speed = opts.speed or Arcade.SPEEDS[1]
  self.battle = opts.battle or 1
  self.index = opts.start or 1
  self.onStop = opts.onStop
  self.frames = 0
  return self
end

function ArcadeBoard:view()
  local lit = true
  if self.stopped then
    lit = math.floor(self.frames / ArcadeBoard.BLINK_FRAMES) % 2 == 0
  end
  return {
    board = self.board, index = self.index, lit = lit, battle = self.battle, stopped = self.stopped,
  }
end

function ArcadeBoard:playSfx(name)
  local world = self.game and self.game.world
  if world and world.playSfxNamed then world:playSfxNamed(name) end
end

-- One frame: the cursor's step, A, the blinks.
function ArcadeBoard:tick(pressedA)
  if self.done then return end
  self.frames = self.frames + 1
  if self.stopped then
    if self.frames >= ArcadeBoard.BLINKS * 2 * ArcadeBoard.BLINK_FRAMES then
      self.done = true
      if self.onStop then self.onStop(self.board[self.index]) end
    end
    return
  end
  if pressedA then
    self:playSfx("Sfx_ReadText2")
    self.stopped, self.frames = true, 0
    return
  end
  if self.frames >= self.speed then
    self.frames = 0
    self.index = ArcadeBoard.next(self.index, #self.board)
  end
end

function ArcadeBoard:update(dt)
  local input = self.game and self.game.input
  local steps = math.max(1, math.floor((dt or 1 / 60) * 60 + 0.5))
  local a = input and input:wasPressed("a") or false
  for i = 1, steps do self:tick(a and i == 1) end
end

function ArcadeBoard:drawPanel()
  ExtrasBar.draw(ArcadeBoard.layout(self:view()))
end

function ArcadeBoard:draw()
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withClip(function() self:drawPanel() end)
end

function ArcadeBoard:drawWidescreen(winW, winH)
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withPanel(winW, winH, 1, 1, 1, function() self:drawPanel() end)
end

function ArcadeBoard.apply(mod, cache, Log)
  local ctx = Party.context(cache)
  mod.content.screens:register("GleamingArcadeBoard", {
    new = function(game, opts) return ArcadeBoard.new(ctx, game, opts) end,
  })
  if Log then Log.say("arcade board: the Battle Arcade's roulette") end
end

return ArcadeBoard
