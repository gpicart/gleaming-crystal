-- The new game's clock, and Mom's weekday wheel, as one card
-- (docs/dev/last-screens-plan.md, "The new game").
--
-- The engine's InitClock keeps the model: the hour, the minutes and the
-- day, their wraparound, the pages of Elm's lines, Clock.setTime and
-- Clock.setWeekday.  The cart:
--
--   accept    skips the two yes/no rounds: A on the hour moves to the
--             minutes, A on the minutes goes to Elm's answer ("I
--             overslept!"); A on Mom's weekday ends it
--   update    B on the minutes goes back to the hour
--   drawPanel the clock: the bag's dark bar ("New game", "Clock"), a card
--             with the four digit cells (the hour's or the minutes' lit,
--             arrows over and under them) and the period's tag (Morning,
--             Day, Evening, Night by Polished's hours); Elm's lines in the
--             speech box with a "???" tab.  Mom's wheel: the card with the
--             weekday alone over the room, her question in the box
--
-- Pure but for the drawing and ClockCard.apply.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.ClockCard"):gsub("ui%.ClockCard$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")
local MomentView = require(ROOT .. "ui.MomentView")

local ClockCard = {}

ClockCard.SPEAKER = "???"
ClockCard.PROMPTS = { hour = "What time is it?", minute = "What time is it?", day = "What day is it?" }
ClockCard.PERIODS = {
  MORN = { label = "Morning", colour = { 248, 200, 64 } },
  DAY = { label = "Day", colour = { 96, 176, 232 } },
  EVE = { label = "Evening", colour = { 232, 128, 72 } },
  NITE = { label = "Night", colour = { 88, 88, 168 } },
}
-- Polished's hours (MapPalettes.HOURS, the words InitClock prints: MORN
-- from 5, DAY from 9, EVE from 17, NITE from 21), when they are not given.
ClockCard.HOURS = { MORN = 5, DAY = 9, EVE = 17, NITE = 21 }
ClockCard.COL = {
  back = { 32, 36, 56 }, paper = MonCard.COL.paper, ink = MonCard.COL.ink, grey = MonCard.COL.grey,
  rule = MonCard.COL.rule, cell = { 236, 240, 246 }, lit = { 255, 232, 160 }, litEdge = { 216, 168, 64 },
  arrow = { 240, 128, 32 },
}
-- Pixels.
ClockCard.CARD = { x = 12, y = 26, w = 136, h = 62 }
ClockCard.DAY_CARD = { x = 28, y = 22, w = 104, h = 50 }
ClockCard.CELL_W, ClockCard.CELL_H, ClockCard.CELL_GAP = 11, 14, 1

-- The period of an hour: Polished's ladder.
function ClockCard.period(hour, hours)
  local h = hours or ClockCard.HOURS
  hour = math.floor(hour or 0) % 24
  local key = "NITE"
  if hour >= h.MORN and hour < h.DAY then key = "MORN"
  elseif hour >= h.DAY and hour < h.EVE then key = "DAY"
  elseif hour >= h.EVE and hour < h.NITE then key = "EVE" end
  return ClockCard.PERIODS[key], key
end

-- What the card shows for the engine's screen `menu`: { cells (four
-- digits), hot ("hour", "minute", "day" or nil), day (the weekday's name,
-- day mode) }.
function ClockCard.cells(menu, dayName)
  if menu.mode == "day" then
    return { day = dayName or "", hot = menu.phase == "day" and "day" or nil }
  end
  local text = ("%02d%02d"):format(math.floor(menu.hour or 0) % 24, math.floor(menu.minute or 0) % 60)
  local cells = {}
  for i = 1, 4 do cells[i] = text:sub(i, i) end
  local hot
  if menu.phase == "hour" then hot = "hour" elseif menu.phase == "minute" then hot = "minute" end
  return { cells = cells, hot = hot }
end

-- The phase A leads to, or nil to leave it to the engine: the two yes/no
-- rounds are skipped.  "finish" ends Mom's wheel.
function ClockCard.next(menu)
  if menu.phase == "hour" then return "minute" end
  if menu.phase == "minute" then return "response" end
  if menu.phase == "day" then return "finish" end
  return nil
end

local function triangle(out, cx, y, up)
  local rows = up and { ".#.", "###" } or { "###", ".#." }
  out[#out + 1] = { glyph = rows, x = cx - 1, y = y, colour = ClockCard.COL.arrow }
end

-- Mom's weekday wheel: the card alone, over the room.
function ClockCard.dayList(view)
  local C = ClockCard.COL
  local out = {}
  local K = ClockCard.DAY_CARD
  MomentView.card(out, K.x, K.y, K.w, K.h, C.paper, C.rule)
  local prompt = view.prompt or ClockCard.PROMPTS.day
  out[#out + 1] = { small = prompt, x = K.x + math.floor((K.w - SmallFont.width(prompt)) / 2), y = K.y + 5,
    colour = C.grey }
  local w = 84
  local x = K.x + math.floor((K.w - w) / 2)
  local y = K.y + 22
  out[#out + 1] = { rect = view.hot and C.litEdge or C.rule, x = x, y = y, w = w, h = 16, r = 3 }
  out[#out + 1] = { rect = view.hot and C.lit or C.cell, x = x + 1, y = y + 1, w = w - 2, h = 14, r = 2 }
  local name = view.day or ""
  out[#out + 1] = { text = name, x = x + math.floor((w - 8 * #name) / 2), y = y + 4,
    paper = view.hot and C.lit or C.cell, ink = C.ink }
  if view.hot then
    triangle(out, x + w / 2, y - 5, true)
    triangle(out, x + w / 2, y + 18, false)
  end
  return out
end

-- The draw list (ui/MonCard.lua's format).  `view` = ClockCard.cells' answer
-- plus { mode, hour, prompt, period }.
function ClockCard.list(view)
  local C = ClockCard.COL
  local out = {}
  if view.mode == "day" then return ClockCard.dayList(view) end
  out[#out + 1] = { rect = C.back, x = 0, y = 0, w = MomentView.W, h = MomentView.H }
  local label = "New game"
  out[#out + 1] = { rect = MomentView.COL.barRule, x = 0, y = MomentView.BAR_H - 1, w = MomentView.W, h = 1 }
  out[#out + 1] = { tile = "NEW_GAME", x = MomentView.TILE_X, y = MomentView.TILE_Y, w = MomentView.tileWidth(label),
    open = true, label = label }
  out[#out + 1] = { small = "Clock", x = MomentView.NOTE_RIGHT - SmallFont.width("Clock"), y = MomentView.NOTE_Y,
    colour = MomentView.COL.note }
  local K = ClockCard.CARD
  MomentView.card(out, K.x, K.y, K.w, K.h, C.paper, C.rule)
  local prompt = view.prompt or ClockCard.PROMPTS.hour
  out[#out + 1] = { small = prompt, x = K.x + math.floor((K.w - SmallFont.width(prompt)) / 2), y = K.y + 5,
    colour = C.grey }
  local cw, gap = ClockCard.CELL_W, ClockCard.CELL_GAP
  local colon = 6
  local total = 4 * cw + 2 * gap + colon
  local x0 = K.x + math.floor((K.w - total) / 2)
  local y = K.y + 21
  local xs = { x0, x0 + cw + gap, x0 + 2 * cw + gap + colon, x0 + 3 * cw + 2 * gap + colon }
  for i, d in ipairs(view.cells or {}) do
    local lit = (view.hot == "hour" and i <= 2) or (view.hot == "minute" and i >= 3)
    out[#out + 1] = { rect = lit and C.litEdge or C.rule, x = xs[i], y = y, w = cw, h = ClockCard.CELL_H, r = 2 }
    out[#out + 1] = { rect = lit and C.lit or C.cell, x = xs[i] + 1, y = y + 1, w = cw - 2, h = ClockCard.CELL_H - 2,
      r = 1 }
    out[#out + 1] = { text = d, x = xs[i] + 2, y = y + 3, paper = lit and C.lit or C.cell, ink = C.ink }
  end
  out[#out + 1] = { rect = C.ink, x = xs[2] + cw + gap + 2, y = y + 4, w = 2, h = 2 }
  out[#out + 1] = { rect = C.ink, x = xs[2] + cw + gap + 2, y = y + 9, w = 2, h = 2 }
  if view.hot then
    local cx = view.hot == "hour" and (xs[1] + cw + math.floor(gap / 2)) or (xs[3] + cw + math.floor(gap / 2))
    triangle(out, cx, y - 5, true)
    triangle(out, cx, y + ClockCard.CELL_H + 2, false)
  end
  local period = view.period or ClockCard.period(view.hour)
  local w = SmallFont.width(period.label) + 12
  local px = K.x + math.floor((K.w - w) / 2)
  out[#out + 1] = { rect = period.colour, x = px, y = K.y + 45, w = w, h = 11, r = 5 }
  out[#out + 1] = { small = period.label, x = px + 6, y = K.y + 47, colour = MonCard.inkOn(period.colour) }
  return out
end

-- ------------------------------------------------------------ apply

function ClockCard.apply(Patch, Log)
  local InitClock = require("src.ui.gen2.InitClock")
  local Chrome = require("src.ui.gen2.Chrome")
  local Typer = require("src.ui.gen2.Typer")
  local Clock = require("src.core.gen2.Clock")
  local okP, MapPalettes = pcall(require, ROOT .. "MapPalettes")
  local hours = okP and MapPalettes.HOURS or nil
  local SpeakerTab = require(ROOT .. "ui.SpeakerTab")

  local accept = Patch.original(InitClock, "accept")
  Patch.wrap(InitClock, "accept", function(self, ...)
    local nextPhase = not self:morePages() and ClockCard.next(self)
    if not nextPhase then return accept(self, ...) end
    self.page = 1
    if nextPhase == "finish" then return self:finish() end
    self.phase = nextPhase
    self:startText()
  end)
  local update = Patch.original(InitClock, "update")
  Patch.wrap(InitClock, "update", function(self, ...)
    local input = self.game and self.game.input
    if self.phase == "minute" and input and input:wasPressed("b") and not self.autoConfirm
        and not (self.typer and not self.typer:done()) then
      self.phase, self.page = "hour", 1
      self:startText()
      return
    end
    return update(self, ...)
  end)

  Patch.replace(InitClock, "drawPanel", function(self)
    local palette = Chrome.DEFAULT_BOX_PALETTE
    if self.blank then
      Chrome.paletteFill(0, 0, Chrome.SCREEN_W * 8, Chrome.SCREEN_H * 8, self:palette())
      love.graphics.setColor(1, 1, 1, 1)
      return
    end
    local data = self:romData()
    local view = ClockCard.cells(self, self.mode == "day" and Clock.setDayName(self.day + 1, data) or nil)
    view.mode, view.hour = self.mode, self.hour
    if self.mode ~= "day" then view.period = ClockCard.period(self.hour, hours) end
    MomentView.draw(ClockCard.list(view))
    love.graphics.setColor(1, 1, 1, 1)
    Chrome.paletteBox(0, 12, 20, 6, palette)
    Chrome.printWrapped(table.concat(Typer.text(self, {}), "\n"), 1, 14, 18, 2, 2, palette)
    if self.mode ~= "day" then pcall(SpeakerTab.draw, { boxTx = 0, boxTy = 12 }, ClockCard.SPEAKER) end
    love.graphics.setColor(1, 1, 1, 1)
  end)
  if Log then Log.say("clock: one card for the hour and the minutes, Mom's weekday on the same card") end
  return true
end

return ClockCard
