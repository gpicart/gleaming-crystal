-- The Type Chart key item, as a look-up (docs/dev/last-screens-plan.md,
-- "The Type Chart").
--
-- Polished's screen (engine/items/type_chart.asm) was a picture of the
-- 18 by 18 table, read by counting rows and columns.  The cart draws, in
-- pixels:
--
--   the bar     the bag's dark bar: a "Type Chart" tile, then two tabs,
--               Attacking and Defending, the open one white
--   the board   the 18 types as tags of three letters, 6 by 3, in Polished's
--               type order; the picked one outlined
--   the panel   "Fire attacks" (or "Steel is hit by") and three lines: 2x,
--               1/2x and 0x, each a list of tags ("None" when empty)
--   the hint    SEL Attack/Defend, B Close
--
-- The numbers are the table battles use (game.data.type_chart's matchups,
-- the normal rows, not Foresight's), read when the screen opens; the
-- Inverse rule of a cup is not applied.  Single types only.  The tags'
-- colours are the battle UI's (battle_ui.types), the summary's pills'.
--
-- Keys: the d-pad moves on the board (wrapping), SELECT flips the side, B
-- closes, A does nothing.  Plain Lua but for the drawing.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.TypeChart"):gsub("ui%.TypeChart$", "")
local HookOrder = require(ROOT .. "HookOrder")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")

local TypeChart = {}

-- Polished's type order (constants/type_constants.asm, the chart's rows).
TypeChart.ORDER = { "NORMAL", "FIGHTING", "FLYING", "POISON", "GROUND", "ROCK", "BUG", "GHOST", "STEEL",
  "FIRE", "WATER", "GRASS", "ELECTRIC", "PSYCHIC_TYPE", "ICE", "DRAGON", "DARK", "FAIRY" }
TypeChart.SHORT = { NORMAL = "Nor", FIGHTING = "Fig", FLYING = "Fly", POISON = "Poi", GROUND = "Gro",
  ROCK = "Roc", BUG = "Bug", GHOST = "Gho", STEEL = "Ste", FIRE = "Fir", WATER = "Wat", GRASS = "Gra",
  ELECTRIC = "Ele", PSYCHIC_TYPE = "Psy", ICE = "Ice", DRAGON = "Dra", DARK = "Dar", FAIRY = "Fai" }
TypeChart.COLS, TypeChart.ROWS = 6, 3
-- The bar's tile: "Type Chart" leaves no room for the two tabs.
TypeChart.TITLE = "Types"

-- Pixels.
TypeChart.W, TypeChart.H = 160, 144
TypeChart.BAR_H = 20
TypeChart.BOARD_X, TypeChart.BOARD_Y, TypeChart.CELL_W, TypeChart.CELL_H = 3, 23, 26, 13
TypeChart.TAG_W = 24
TypeChart.PANEL_Y = 63
TypeChart.HEAD_Y = 66
TypeChart.LIST_Y, TypeChart.LINE_H = 80, 12
TypeChart.LABEL_X, TypeChart.LIST_X, TypeChart.RIGHT = 4, 26, 157
TypeChart.HINT_Y = 135
TypeChart.LABELS = { { key = "double", text = "2×" }, { key = "half", text = "1/2×" }, { key = "none", text = "0×" } }
TypeChart.LABEL_COLOURS = { double = { 48, 168, 72 }, half = { 216, 72, 56 }, none = { 120, 128, 144 } }
TypeChart.COLOURS = {
  paper = { 248, 248, 248 }, panel = { 236, 240, 246 }, ink = { 24, 24, 32 }, grey = { 120, 128, 144 },
  bar = { 32, 36, 56 }, barRule = { 72, 78, 104 }, white = { 248, 248, 248 }, tabOff = { 72, 78, 104 },
  tabOffInk = { 168, 172, 196 }, outline = { 24, 24, 32 }, key = { 240, 128, 32 }, rule = { 200, 208, 220 },
  tag = { 136, 136, 144 },
}

-- ------------------------------------------------------------ pure parts

-- "PSYCHIC_TYPE" -> "Psychic".
function TypeChart.fullName(t)
  return MonCard.typeName(t)
end

-- What `t` hits (attacking) or what hits `t` (defending), by multiplier:
-- { double = {...}, half = {...}, none = {...} } in TypeChart.ORDER.
-- `chart` is the type_chart record (its `matchups`: attacker, defender,
-- multiplier x10).
function TypeChart.rows(chart, t, attacking)
  local found = {}
  for _, m in ipairs((chart and chart.matchups) or {}) do
    local other
    if attacking and m.attacker == t then other = m.defender end
    if not attacking and m.defender == t then other = m.attacker end
    if other then found[other] = m.multiplier end
  end
  local out = { double = {}, half = {}, none = {} }
  for _, id in ipairs(TypeChart.ORDER) do
    local mult = found[id]
    if mult == 20 then out.double[#out.double + 1] = id
    elseif mult == 5 then out.half[#out.half + 1] = id
    elseif mult == 0 then out.none[#out.none + 1] = id end
  end
  return out
end

-- The board's walk: `index` 1..18, `key` up/down/left/right, wrapping in
-- its row or column.
function TypeChart.move(index, key)
  local cols, rows = TypeChart.COLS, TypeChart.ROWS
  local i = (index or 1) - 1
  local x, y = i % cols, math.floor(i / cols)
  if key == "left" then x = (x - 1) % cols
  elseif key == "right" then x = (x + 1) % cols
  elseif key == "up" then y = (y - 1) % rows
  elseif key == "down" then y = (y + 1) % rows end
  return y * cols + x + 1
end

-- A type's colour: battle_ui keys Psychic as PSYCHIC, the chart as
-- PSYCHIC_TYPE.
function TypeChart.colour(colours, id)
  return colours[id] or colours[(tostring(id):gsub("_TYPE$", ""))] or TypeChart.COLOURS.tag
end

-- A tag: { rect } and { small } entries in MonCard's draw list, `w` wide
-- (nil: the label's own width).
local function tag(out, label, x, y, colour, w)
  local width = w or MonCard.pillWidth(label)
  out[#out + 1] = { rect = colour, x = x, y = y, w = width, h = MonCard.PILL_H, r = 4 }
  out[#out + 1] = { small = label, x = x + math.floor((width - SmallFont.width(label)) / 2), y = y + 2,
    colour = MonCard.inkOn(colour) }
  return width
end

-- The tags of a list from (x, y), wrapping at TypeChart.RIGHT back to
-- `x`.  Answers the y under the last line.
local function tags(out, list, colours, x, y)
  local cx, cy = x, y
  if #list == 0 then
    out[#out + 1] = { small = "None", x = x, y = y + 2, colour = TypeChart.COLOURS.grey }
    return y + TypeChart.LINE_H
  end
  for _, id in ipairs(list) do
    local label = TypeChart.SHORT[id] or MonCard.typeName(id):sub(1, 3)
    local w = MonCard.pillWidth(label)
    if cx + w > TypeChart.RIGHT then cx, cy = x, cy + TypeChart.LINE_H end
    tag(out, label, cx, cy, TypeChart.colour(colours, id))
    cx = cx + w + 2
  end
  return cy + TypeChart.LINE_H
end

-- The tab's width: the small font's label and four pixels a side.
function TypeChart.tabWidth(label)
  return SmallFont.width(label) + 6
end

-- The whole screen as a draw list (ui/MonCard.lua's format).  `view`:
-- { index, attacking, chart, colours }.
function TypeChart.list(view)
  local C = TypeChart.COLOURS
  local colours = view.colours or {}
  local out = {}
  out[#out + 1] = { rect = C.paper, x = 0, y = 0, w = TypeChart.W, h = TypeChart.H }
  out[#out + 1] = { rect = C.bar, x = 0, y = 0, w = TypeChart.W, h = TypeChart.BAR_H }
  out[#out + 1] = { rect = C.barRule, x = 0, y = TypeChart.BAR_H - 1, w = TypeChart.W, h = 1 }
  local tileW = 15 + SmallFont.width(TypeChart.TITLE) + 4
  out[#out + 1] = { tile = "TYPES", x = 3, y = 3, w = tileW, label = TypeChart.TITLE }
  local x = 3 + tileW + 3
  for _, side in ipairs({ { "Attacking", true }, { "Defending", false } }) do
    local w = TypeChart.tabWidth(side[1])
    local on = (view.attacking ~= false) == side[2]
    out[#out + 1] = { rect = on and C.white or C.tabOff, x = x, y = 5, w = w, h = 10, r = 3 }
    out[#out + 1] = { small = side[1], x = x + 3, y = 7, colour = on and C.ink or C.tabOffInk }
    x = x + w + 1
  end
  -- The board.
  for i, id in ipairs(TypeChart.ORDER) do
    local cx = TypeChart.BOARD_X + ((i - 1) % TypeChart.COLS) * TypeChart.CELL_W
    local cy = TypeChart.BOARD_Y + math.floor((i - 1) / TypeChart.COLS) * TypeChart.CELL_H
    if i == view.index then
      out[#out + 1] = { rect = C.outline, x = cx - 1, y = cy - 1, w = TypeChart.TAG_W + 2, h = MonCard.PILL_H + 2,
        r = 5 }
    end
    tag(out, TypeChart.SHORT[id], cx, cy, TypeChart.colour(colours, id), TypeChart.TAG_W)
  end
  -- The panel.
  out[#out + 1] = { rect = C.rule, x = 0, y = TypeChart.PANEL_Y - 1, w = TypeChart.W, h = 1 }
  out[#out + 1] = { rect = C.panel, x = 0, y = TypeChart.PANEL_Y, w = TypeChart.W, h = TypeChart.H - TypeChart.PANEL_Y }
  local picked = TypeChart.ORDER[view.index] or TypeChart.ORDER[1]
  local w = tag(out, TypeChart.fullName(picked), TypeChart.LABEL_X, TypeChart.HEAD_Y, TypeChart.colour(colours, picked))
  out[#out + 1] = { small = view.attacking ~= false and "attacks" or "is hit by", x = TypeChart.LABEL_X + w + 4,
    y = TypeChart.HEAD_Y + 2, colour = C.ink }
  local rows = TypeChart.rows(view.chart, picked, view.attacking ~= false)
  local y = TypeChart.LIST_Y
  for _, l in ipairs(TypeChart.LABELS) do
    tag(out, l.text, TypeChart.LABEL_X, y, TypeChart.LABEL_COLOURS[l.key], 20)
    y = tags(out, rows[l.key], colours, TypeChart.LIST_X, y)
  end
  -- The hint, when the lists left room for it.
  if y <= TypeChart.HINT_Y then
    local hint = { { "SEL", C.key }, { " Attack/Defend   ", C.grey }, { "B", C.key }, { " Close", C.grey } }
    local total = 0
    for _, p in ipairs(hint) do total = total + SmallFont.width(p[1]) end
    local hx = TypeChart.RIGHT - total
    for _, p in ipairs(hint) do
      out[#out + 1] = { small = p[1], x = hx, y = TypeChart.HINT_Y, colour = p[2] }
      hx = hx + SmallFont.width(p[1])
    end
  end
  return out, y
end

-- ------------------------------------------------------------ the screen

local Screen = {}
Screen.__index = Screen
Screen.isOpaque = true

function Screen:wantsFillScale() return true end

function Screen:update(_dt)
  local input = self.game and self.game.input
  if not input or self.done then return end
  if input:wasPressed("b") then
    self.done = true
    if self.game.stack:top() == self then self.game.stack:pop() end
    if self.onClose then self.onClose() end
    return
  end
  if input:wasPressed("select") then
    self.attacking = not self.attacking
    return
  end
  for _, key in ipairs({ "up", "down", "left", "right" }) do
    if input:wasPressed(key) then
      self.index = TypeChart.move(self.index, key)
      return
    end
  end
end

function Screen:view()
  return { index = self.index, attacking = self.attacking, chart = self.chart, colours = self.colours }
end

function Screen:draw()
  MonCard.draw((TypeChart.list(self:view())))
end

function TypeChart.new(game, chart, colours, onClose)
  local self = setmetatable({}, Screen)
  self.game, self.chart, self.colours, self.onClose = game, chart, colours or {}, onClose
  self.index, self.attacking = 10, true
  return self
end

-- The key item, used from the field pack: the screen over the pack, which
-- is back when it closes.
function TypeChart.apply(mod, cache, Log)
  local colours
  local function typeColours()
    if colours == nil then
      local ok, ui = pcall(cache.data, cache, "battle_ui")
      colours = (ok and type(ui) == "table" and ui.types) or {}
    end
    return colours
  end
  -- The field pack's `item.use`: the pack has already stored its cursor
  -- and turned away the give and the battle.  SELECT's use carries no pack
  -- and goes on to the engine, as before.
  mod.hooks:wrap("item.use", function(nextFn, game, battle, id, target, pack)
    if id == "TYPE_CHART" and not battle and pack and game then
      local chart = game.data and game.data.type_chart
      game.stack:push(TypeChart.new(game, chart, typeColours()))
      return
    end
    return nextFn(game, battle, id, target, pack)
  end, HookOrder.of("item.use", "TypeChart"))
  TypeChart.state = { cache = cache }
  if Log then Log.say("type chart: the cart's look-up from the pack") end
  return true
end

return TypeChart
