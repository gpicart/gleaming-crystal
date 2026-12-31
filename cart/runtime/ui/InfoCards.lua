-- The INFO panel in the cart's own look (battle/InfoPanel.lua has what it
-- says): over the scene in 2D, a card a Pokemon and the message box; beside
-- the battle cards on BATTLE HUD: 3D.
--
-- The functions answer draw lists of ui/BattleCards.lua.
local here = ((...) or "cart.runtime.ui.InfoCards"):match("^(.-)InfoCards$") or "cart.runtime.ui."
local BattleCards = require(here .. "BattleCards")
local SmallFont = require(here .. "SmallFont")
local InfoPanel = require((here:gsub("ui%.$", "")) .. "battle.InfoPanel")
local InfoCards = {}

InfoCards.UP, InfoCards.DOWN = { 40, 144, 64 }, { 208, 64, 56 }
InfoCards.MORE = { 112, 120, 140 }
InfoCards.NOTE = { 168, 176, 196 }
InfoCards.UNKNOWN = "Ability ?"
InfoCards.NOTHING = "No changes"
InfoCards.KEY = "START"
InfoCards.PAGE = { 255, 255, 255 }
-- A card, and the width of the ones beside the battle cards.
InfoCards.H, InfoCards.W = 44, 152
-- The pills: two rows, or three thin ones when they do not fit in two.
InfoCards.ROOMY = { h = 11, pitch = 13, pad = 4, gap = 2, top = 3, rows = 2, r = 4 }
InfoCards.THIN = { h = 9, pitch = 10, pad = 3, gap = 1, top = 1, rows = 3, r = 3 }

local C = BattleCards.COL

-- ------------------------------------------------------------ the pills

-- { text, colour } of a changed stat and of an effect.
function InfoCards.statPill(stat)
  return { text = ("%s%+d"):format(stat.label, stat.stage), colour = stat.stage > 0 and InfoCards.UP or InfoCards.DOWN }
end

function InfoCards.effectPill(effect)
  local count = InfoPanel.count(effect)
  return { text = count and effect.text .. " " .. count or effect.text, colour = effect.colour }
end

local function rowsIn(style, side, room)
  local function width(pill) return SmallFont.width(pill.text) + 2 * style.pad end
  local rows = {}
  for _, group in ipairs({ { side.stats, InfoCards.statPill }, { side.effects, InfoCards.effectPill } }) do
    local pills = {}
    for i, item in ipairs(group[1]) do pills[i] = group[2](item) end
    for _, row in ipairs(InfoPanel.flow(pills, width, room, style.gap)) do rows[#rows + 1] = row end
  end
  return rows
end

-- `rows` cut to `most`, a "+2" at the end for the two pills left out.
local function cut(rows, most, style, room)
  local hidden, last = 0, rows[most]
  while #rows > most do hidden = hidden + #table.remove(rows) end
  if hidden == 0 then return rows end
  while true do
    local tail = last[#last]
    local x = tail and tail.x + tail.w + style.gap or 0
    local more = { text = "+" .. hidden, colour = InfoCards.MORE }
    local w = SmallFont.width(more.text) + 2 * style.pad
    if not tail or x + w <= room then
      last[#last + 1] = { item = more, x = x, w = w }
      return rows
    end
    table.remove(last)
    hidden = hidden + 1
  end
end

-- The rows of pills of `side` in `room` pixels, and their style.
function InfoCards.rows(side, room)
  local rows = rowsIn(InfoCards.ROOMY, side, room)
  if #rows <= InfoCards.ROOMY.rows then return rows, InfoCards.ROOMY end
  local thin = InfoCards.THIN
  return cut(rowsIn(thin, side, room), thin.rows, thin, room), thin
end

local function drawPills(out, side, x, y, room)
  local rows, style = InfoCards.rows(side, room)
  for i, row in ipairs(rows) do
    local ty = y + style.top + (i - 1) * style.pitch
    for _, p in ipairs(row) do
      out[#out + 1] = { rect = p.item.colour, x = x + p.x, y = ty, w = p.w, h = style.h, r = style.r,
        pill = p.item.text }
      out[#out + 1] = { small = p.item.text, x = x + p.x + style.pad, y = ty + math.floor((style.h - 7) / 2),
        colour = C.white }
    end
  end
  if #rows == 0 then
    out[#out + 1] = { small = InfoCards.NOTHING, x = x + 1, y = y + 5, colour = C.grey, none = true }
  end
end

-- ------------------------------------------------------------ the cards

-- The ability ending at `right`; `unknown` and `none` when it is not said.
local function drawAbility(out, side, right, y, unknown, none)
  local text = side.ability or (side.known and none or not side.known and unknown)
  if not text then return end
  out[#out + 1] = { small = text, x = right - SmallFont.width(text), y = y, ability = text,
    colour = side.ability and C.gold or InfoCards.NOTE }
end

-- `side`'s card at (x, y), `w` wide: its name on the bar, or the word
-- Ability where its battle card is right beside it (`named` false).
function InfoCards.card(out, side, x, y, w, named)
  BattleCards.parts.card(out, x, y, w, InfoCards.H)
  BattleCards.parts.bar(out, x, y, w)
  if named then
    BattleCards.parts.title(out, side, x, y)
    drawAbility(out, side, x + w - 5, y + 3, InfoCards.UNKNOWN)
  else
    out[#out + 1] = { small = "Ability", x = x + 5, y = y + 3, colour = InfoCards.NOTE }
    drawAbility(out, side, x + w - 5, y + 3, "?", "None")
  end
  drawPills(out, side, x + 5, y + BattleCards.BAR_H, w - 10)
  return out
end

-- START and what it does, ending at `right`; `col` as Hud.quickColours.
function InfoCards.key(out, word, right, y, col)
  local cap = SmallFont.width(InfoCards.KEY) + 6
  local x = right - cap - 3 - SmallFont.width(word)
  out[#out + 1] = { rect = col.cap, x = x, y = y, w = cap, h = 9, r = 3, key = true }
  out[#out + 1] = { small = InfoCards.KEY, x = x + 3, y = y + 1, colour = col.paper }
  out[#out + 1] = { small = word, x = x + cap + 3, y = y + 1, colour = col.ink }
  return x
end

function InfoCards.keyWidth(word) return SmallFont.width(InfoCards.KEY) + 9 + SmallFont.width(word) end

local INKS = { cap = C.bar, paper = C.white, ink = C.grey }

-- ------------------------------------------------------------ in 2D

-- The whole panel on a screen `w` wide.
function InfoCards.screen(model, w)
  local out = { { rect = InfoCards.PAGE, x = 0, y = 0, w = w, h = 144 } }
  InfoCards.card(out, model.enemy, 4, 3, w - 8, true)
  InfoCards.card(out, model.player, 4, 50, w - 8, true)
  BattleCards.parts.card(out, 4, 98, w - 8, 42)
  for i, line in ipairs(InfoPanel.lines(model.field)) do
    out[#out + 1] = { text = line, x = 8, y = 103 + (i - 1) * 11, paper = C.paper, ink = C.ink, line = i }
  end
  InfoCards.key(out, "Back", w - 10, 128, INKS)
  return out
end

function InfoCards.draw(state, ox)
  local G = love.graphics
  local shader = G.getShader()
  G.setShader()
  BattleCards.drawList(InfoCards.screen(InfoPanel.model(state), 160 + (ox or 0) * 8))
  G.setShader(shader)
end

-- ------------------------------------------------------------ beside the battle cards

-- A small card with START and `word`, its right edge at `right`.
function InfoCards.chip(out, word, right, y)
  local w = InfoCards.keyWidth(word) + 6
  BattleCards.parts.card(out, right - w, y, w, 13)
  InfoCards.key(out, word, right - 4, y + 2, { cap = C.bar, paper = C.white, ink = C.ink })
end

local function fieldChips(out, field, L)
  local x, y = L.weather.x + BattleCards.CHIP + 3, L.weather.y + 2
  for _, f in ipairs(field) do
    local text = f.turns and ("%d turn%s"):format(f.turns, f.turns == 1 and "" or "s")
    if f.id ~= "weather" then text = f.name .. ": " .. text end
    if text then
      out[#out + 1] = { rect = C.bar, x = x, y = y, w = SmallFont.width(text) + 8, h = 13, r = 4, field = f.id }
      out[#out + 1] = { small = text, x = x + 4, y = y + 3, colour = C.white }
      y = y + 15
    end
  end
end

-- In the layout `L` of BattleCards.layout3d: the foe's under its card, the
-- player's in the buttons' place.
function InfoCards.beside(model, L)
  local out = {}
  InfoCards.card(out, model.enemy, L.enemy.x, L.enemy.y + BattleCards.ENEMY_H + 3, InfoCards.W, false)
  local x = L.w - BattleCards.MARGIN - InfoCards.W
  InfoCards.card(out, model.player, x, L.buttons.y, InfoCards.W, false)
  InfoCards.chip(out, "Back", x - 4, L.buttons.y + BattleCards.BUTTONS_H - 13)
  fieldChips(out, model.field, L)
  return out
end

return InfoCards
