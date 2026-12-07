-- The house's trophy case (docs/dev/house-life-plan.md, PR 5, decision 8;
-- the look gpicart approved on the mock, 2026-11-26): a drawn shelf in the
-- extras' look.
--
--   the bar     the trophy tile, "Trophies", the pages as three dots and
--               the trophies won out of all at the right
--   the case    a wooden back from y 20 to 103, three boards of four, each
--               trophy its own figure (ui/TrophyFigures.lua) on a pedestal
--               in its colours: gold for a mark, bronze to crystal for a
--               tier; one not won yet is a dark silhouette
--   the cursor  an orange frame round the trophy
--   the footer  the trophy's name, its tier ("Won", "Gold", "Not yet"),
--               what it is for and, for a tiered one, "137/150" and a bar
--               to the next tier
--
-- Arrows move the cursor (left and right past the boards' ends turn the
-- page); A or B closes it.  Pure but for draw and update.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.TrophyCase"):gsub("ui%.TrophyCase$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local ExtrasBar = require(ROOT .. "ui.ExtrasBar")
local Trophies = require(ROOT .. "Trophies")
local Figures = require(ROOT .. "ui.TrophyFigures")

local TrophyCase = {}
TrophyCase.__index = TrophyCase
TrophyCase.isOpaque = true

TrophyCase.TITLE = "Trophies"
TrophyCase.CASE_Y, TrophyCase.CASE_END = 20, 103
TrophyCase.BOARD_Y, TrophyCase.BOARD_GAP = 45, 28
TrophyCase.COL_X, TrophyCase.COL_GAP = 20, 40
TrophyCase.FOOT_Y = 104

local WALL, WALL2 = { 92, 60, 40 }, { 80, 52, 34 }
local PLANK, PLANK2 = { 168, 112, 64 }, { 124, 80, 44 }
local SIL, SIL2 = { 54, 36, 26 }, { 66, 44, 32 }
TrophyCase.PALETTES = {
  bronze = { { 120, 64, 24 }, { 196, 120, 56 }, { 236, 176, 112 } },
  silver = { { 80, 88, 104 }, { 150, 158, 174 }, { 220, 224, 232 } },
  gold = { { 150, 96, 0 }, { 232, 176, 32 }, { 255, 236, 140 } },
  platinum = { { 130, 120, 160 }, { 236, 232, 250 }, { 255, 255, 255 } },
  crystal = { { 40, 120, 200 }, { 120, 200, 255 }, { 232, 250, 255 } },
}
local FIXED = { r = { 208, 48, 48 }, w = { 248, 248, 248 }, o = { 240, 128, 32 }, y = { 255, 224, 96 } }
TrophyCase.GOLD_TEXT = { 200, 140, 0 }

-- The inks of a figure in `colour` (nil: the silhouette).
function TrophyCase.inks(colour)
  local p = colour and TrophyCase.PALETTES[colour]
  if not p then return { ["1"] = SIL, ["2"] = SIL2, ["3"] = SIL2, r = SIL2, w = SIL2, o = SIL, y = SIL2 } end
  return { ["1"] = p[1], ["2"] = p[2], ["3"] = p[3], r = FIXED.r, w = FIXED.w, o = FIXED.o, y = FIXED.y }
end

-- Slot k of a page (1..12): the figure's centre x and its board's top y.
function TrophyCase.slot(k)
  local col, row = (k - 1) % 4, math.floor((k - 1) / 4)
  return TrophyCase.COL_X + col * TrophyCase.COL_GAP, TrophyCase.BOARD_Y + row * TrophyCase.BOARD_GAP
end

-- The tier's word on the footer.
function TrophyCase.tierLabel(s)
  if not s.won then return "Not yet" end
  if s.trophy.kind == "mark" then return "Won" end
  return Trophies.TIER_NAMES[s.colour] or "Won"
end

-- The progress line of a tiered trophy: "137/150", or the value alone once
-- the last tier is reached.
function TrophyCase.progress(s)
  if s.trophy.kind ~= "tier" then return nil end
  local v = Trophies.number(s.value or 0)
  if s.nextAt then return v .. "/" .. Trophies.number(s.nextAt) end
  return v
end

-- view: { states (Trophies.state), page, index }.  The draw list.
function TrophyCase.layout(view)
  local out = {}
  local COL = ExtrasBar.COL
  local states = view.states or {}
  local page, index = view.page or 1, view.index or 1
  local pages = math.max(1, math.ceil(#states / Trophies.PER_PAGE))
  -- The case.
  out[#out + 1] = { rect = WALL, x = 0, y = TrophyCase.CASE_Y, w = 160, h = TrophyCase.CASE_END - TrophyCase.CASE_Y + 1 }
  for x = 0, 159, 8 do
    out[#out + 1] = { rect = WALL2, x = x, y = TrophyCase.CASE_Y, w = 1, h = TrophyCase.CASE_END - TrophyCase.CASE_Y + 1 }
  end
  out[#out + 1] = { rect = PLANK2, x = 0, y = TrophyCase.CASE_Y, w = 4, h = TrophyCase.CASE_END - TrophyCase.CASE_Y + 1 }
  out[#out + 1] = { rect = PLANK2, x = 156, y = TrophyCase.CASE_Y, w = 4, h = TrophyCase.CASE_END - TrophyCase.CASE_Y + 1 }
  local first = (page - 1) * Trophies.PER_PAGE
  for k = 1, Trophies.PER_PAGE do
    local s = states[first + k]
    if not s then break end
    local cx, by = TrophyCase.slot(k)
    local ped = s.won and PLANK2 or SIL
    out[#out + 1] = { rect = ped, x = cx - 6, y = by - 4, w = 12, h = 3 }
    out[#out + 1] = { rect = ped, x = cx - 4, y = by - 6, w = 8, h = 2 }
    local rows = Figures[s.trophy.figure]
    if rows then
      out[#out + 1] = { glyph = rows, x = cx - 9, y = by - 24, inks = TrophyCase.inks(s.colour) }
    end
  end
  for row = 0, 2 do
    local y = TrophyCase.BOARD_Y + row * TrophyCase.BOARD_GAP - 1
    out[#out + 1] = { rect = PLANK, x = 0, y = y, w = 160, h = 3 }
    out[#out + 1] = { rect = PLANK2, x = 0, y = y + 3, w = 160, h = 1 }
  end
  local cx, by = TrophyCase.slot(index)
  -- From the case's top (y 20 on the first board, under the bar) to the
  -- board's edge.
  out[#out + 1] = { outline = COL.outline, x = cx - 17, y = by - 25, w = 34, h = 27 }
  out[#out + 1] = { outline = COL.outline, x = cx - 16, y = by - 24, w = 32, h = 25 }
  -- The footer.
  out[#out + 1] = { rect = COL.paper, x = 0, y = TrophyCase.FOOT_Y, w = 160, h = 144 - TrophyCase.FOOT_Y }
  out[#out + 1] = { rect = COL.barRule, x = 0, y = TrophyCase.FOOT_Y, w = 160, h = 1 }
  local s = states[first + index]
  if s then
    out[#out + 1] = { text = s.trophy.name, x = 6, y = TrophyCase.FOOT_Y + 4, paper = COL.paper, ink = COL.ink }
    ExtrasBar.right(out, TrophyCase.tierLabel(s), ExtrasBar.RIGHT, TrophyCase.FOOT_Y + 5,
      s.won and TrophyCase.GOLD_TEXT or COL.grey)
    out[#out + 1] = { small = s.trophy.what, x = 6, y = TrophyCase.FOOT_Y + 16, colour = COL.grey }
    local p = TrophyCase.progress(s)
    if p then
      out[#out + 1] = { small = p, x = 6, y = TrophyCase.FOOT_Y + 27, colour = COL.ink }
      if s.nextAt then
        local span = s.nextAt - (s.prevAt or 0)
        ExtrasBar.meter(out, 52, TrophyCase.FOOT_Y + 29, 102, (s.value or 0) - (s.prevAt or 0), span, COL.outline)
      end
    end
  end
  -- The bar last, over everything.
  ExtrasBar.title(out, "X_TROPHY", TrophyCase.TITLE, ("%d/%d"):format(Trophies.wonCount(states), #states))
  for p = 1, pages do
    out[#out + 1] = { rect = p == page and COL.outline or COL.barRule, x = 92 + (p - 1) * 7, y = 8, w = 4, h = 4 }
  end
  return out
end

function TrophyCase:wantsFillScale() return true end
function TrophyCase:drawsWidescreen() return true end

-- opts: states (Trophies.state), onClose().
function TrophyCase.new(game, opts)
  opts = opts or {}
  local self = setmetatable({}, TrophyCase)
  self.game = game
  self.states = opts.states or {}
  self.onClose = opts.onClose
  self.page, self.index = 1, 1
  self.screenId = "GleamingTrophyCase"
  return self
end

function TrophyCase:playSfx(name)
  local data = self.game and self.game.data
  pcall(function() require("src.core.Sound").play(data, name) end)
end

function TrophyCase:update(_dt)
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
      local page, index = Trophies.step(self.page, self.index, key, #self.states)
      if page ~= self.page or index ~= self.index then
        self.page, self.index = page, index
        self:playSfx("Sfx_Select")
      end
      return
    end
  end
end

function TrophyCase:drawPanel()
  ExtrasBar.draw(TrophyCase.layout({ states = self.states, page = self.page, index = self.index }), {})
end

function TrophyCase:draw()
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withClip(function() self:drawPanel() end)
end

function TrophyCase:drawWidescreen(winW, winH)
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withPanel(winW, winH, 1, 1, 1, function() self:drawPanel() end)
end

return TrophyCase
