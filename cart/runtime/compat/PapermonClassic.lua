-- PapermonClassic.lua: what the cart knows, on Papermon's own battle cards
-- (BATTLE HUD: CLASSIC, the default with it; compat/Papermon.lua installs it).
--
-- Papermon's cards show the type and the PP of the picked move only.  Here
-- they also say each move's PP and effectiveness, the picked one's category,
-- power and accuracy, and on the cards the shiny star, the stat stages, the
-- weather and SELECT's item.
--
-- Drawn with Papermon's own `label`, `plate` and `grid`, found as upvalues of
-- its functions, so the fonts and the plates are the ones around them.
local ROOT = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. "."
local BattleCards = require(ROOT .. "ui.BattleCards")
local Hud = require(ROOT .. "ui.Hud")
local StatTags = require(ROOT .. "ui.StatTags")
local InfoPanel = require(ROOT .. "battle.InfoPanel")
local Classic = {}

Classic.TOOLS = { "label", "plate", "grid" }
Classic.STATS = {
  attack = "ATK", defense = "DEF", specialAttack = "SPA", specialDefense = "SPD",
  speed = "SPE", accuracy = "ACC", evasion = "EVA",
}
-- Names too long for the weather's plate.
Classic.WEATHER = { sandstorm = "SAND" }
Classic.GOLD = { 1, .86, .42 }
Classic.LOW = { 1, .62, .40 }
Classic.GREY = { .62, .66, .74 }
Classic.UP = { .42, .92, .46 }
Classic.DOWN = { 1, .45, .40 }
Classic.NONE = { .78, .80, .86 }
Classic.PLATE = { .045, .065, .125, .90 }
-- A move held for a swap.
Classic.HELD = { .46, .34, .08, .96 }
Classic.BUTTON_W, Classic.BUTTON_H = 218, 46
Classic.PANEL_W, Classic.PANEL_H = 184, 100
-- The types Papermon has no colour for.
Classic.TYPES = { FAIRY = { .93, .52, .72 }, UNKNOWN_T = { .40, .56, .52 } }
Classic.state = { tools = nil }

-- The INFO panel on these cards; it draws with this module's pieces.
function Classic.info() return require(ROOT .. "compat.PapermonInfo") end

-- Papermon's drawing functions among the upvalues of its `moves`, or nil.
function Classic.toolsOf(moves)
  local found, i = {}, 1
  while true do
    local name, value = debug.getupvalue(moves, i)
    if not name then break end
    found[name] = value
    i = i + 1
  end
  for _, name in ipairs(Classic.TOOLS) do
    if type(found[name]) ~= "function" then return nil end
  end
  return found
end

-- A parallelogram leaning as Papermon's do, `lean` pixels over its height.
function Classic.slanted(x, y, w, h, lean)
  return { x + lean, y, x + w, y, x + w - lean, y + h, x, y + h }
end
local slanted = Classic.slanted

-- ------------------------------------------------------------ the moves

local function colourOf(typeColor, id)
  return Classic.TYPES[id] or typeColor(id)
end

local function arrow(x, y, up, colour, size)
  local G, s = love.graphics, size or 5
  local d = up and -s or s
  G.setColor(.02, .03, .07, .9)
  G.polygon("fill", x - s - 2.5, y - d * .8 - (up and -2 or 2), x + s + 2.5, y - d * .8 - (up and -2 or 2),
    x, y + d + (up and -3 or 3))
  G.setColor(colour)
  G.polygon("fill", x - s, y - d * .8, x + s, y - d * .8, x, y + d)
end

Classic.arrow = arrow

local function cross(x, y)
  local G = love.graphics
  for pass = 1, 2 do
    G.setColor(pass == 1 and { .02, .03, .07, .9 } or Classic.NONE)
    G.setLineWidth(pass == 1 and 6 or 2.6)
    G.line(x - 5, y - 5, x + 5, y + 5)
    G.line(x - 5, y + 5, x + 5, y - 5)
  end
end

-- The effectiveness of `id` on the foe, ending at `x`.
local function drawMark(state, id, x, y)
  local marks, battle = BattleCards.state.marks, state.battle
  if not (marks and marks.on() and battle and battle.player and battle.enemy) then return end
  local ok, sign, key = pcall(marks.forMove, battle, battle.player, battle.enemy, id)
  if not ok or not sign then return end
  if key == "none" then return cross(x - 7, y) end
  local up = key == "up"
  local twice = sign == "▲▲" or sign == "▼▼"
  for i = 1, twice and 2 or 1 do arrow(x - 7 - (i - 1) * 14, y, up, up and Classic.UP or Classic.DOWN, 6) end
end

local function ppOf(state, move)
  local most = move.maxPp or require("src.battle.gen2.Mon").maxPpOf(move, state.game and state.game.data)
  local pp = move.pp or 0
  return pp, most, most and most > 0 and pp <= most / 4
end

local function drawButton(state, move, typeColor, l, t, held)
  local label = Classic.state.tools.label
  if held then
    Classic.state.tools.plate(slanted(l, t, Classic.BUTTON_W, Classic.BUTTON_H, 12), Classic.HELD, Classic.GOLD)
  end
  if not (move and move.id and move.id ~= "") then return label("-", l + 109, t + 11, 19, .5) end
  local def = state.game.data.moves[move.id]
  local info = BattleCards.moveInfo(state, move, BattleCards.state.hud)
  local colour = colourOf(typeColor, info.type)
  love.graphics.setColor(colour[1], colour[2], colour[3], 1)
  love.graphics.polygon("fill", l + 13.5, t + 2, l + 25, t + 2, l + 13, t + 44, l + 1.5, t + 44)
  local pp, most, low = ppOf(state, move)
  local off = pp <= 0 or info.disabled
  label((def and def.name) or move.id, l + 32, t + 3, 18, 0, Classic.BUTTON_W - 44, off and Classic.GREY or nil)
  label("PP", l + 27, t + 26, 12, 0, nil, off and Classic.GREY or Classic.GOLD)
  local ink = off and Classic.GREY or low and Classic.LOW or nil
  label(pp .. "/" .. tostring(most or pp), l + 48, t + 25, 13, 0, nil, ink)
  drawMark(state, move.id, l + Classic.BUTTON_W - 16, t + 33)
end

local function drawCategory(category, typeName, x, y)
  local hud = BattleCards.state.hud
  local index = ({ PHYSICAL = 0, SPECIAL = 1, STATUS = 2 })[category] or 0
  local colours = Hud.typeCatColors(hud.ui, category, typeName)
  love.graphics.push()
  love.graphics.translate(x, y)
  love.graphics.scale(2)
  love.graphics.setColor(1, 1, 1, 1)
  hud:drawTileOf("CategoryIconGFX", index * 2, 2, 0, 0, colours)
  hud:drawTileOf("CategoryIconGFX", index * 2 + 1, 2, 1, 0, colours)
  love.graphics.pop()
end

local function typeName(id)
  local ok, name = pcall(function()
    return require("src.battle.TypeChart").displayName(id)
  end)
  if id == "UNKNOWN_T" then return "???" end
  return ok and name and name ~= "" and name or (tostring(id):gsub("_TYPE$", ""))
end

-- The picked move: type, category, power and accuracy, left of the list.
local function drawPanel(state, move, typeColor, right, bottom)
  local tools, label = Classic.state.tools, Classic.state.tools.label
  local info = BattleCards.moveInfo(state, move, BattleCards.state.hud)
  local w, h = Classic.PANEL_W, Classic.PANEL_H
  local x, y = right - w - 26, bottom - h
  tools.plate(slanted(x, y, w + 18, h, 26), Classic.PLATE)
  local colour = colourOf(typeColor, info.type)
  love.graphics.setColor(colour[1], colour[2], colour[3], 1)
  love.graphics.polygon("fill", slanted(x + 25, y + 8, w - 16, 26, 7))
  label(typeName(info.type), x + 25 + (w - 16) / 2, y + 10, 17, .5, w - 40)
  drawCategory(info.category, info.type, x + 24, y + 42)
  if info.disabled then
    label("DISABLED", x + 64, y + 41, 15, 0, 104, Classic.LOW)
  else
    label(info.category, x + 64, y + 41, 15, 0, 104)
  end
  label("POW", x + 16, y + 72, 12, 0, nil, Classic.GOLD)
  label((info.power or 0) > 1 and tostring(info.power) or "--", x + 49, y + 69, 16, 0)
  label("ACC", x + 90, y + 72, 12, 0, nil, Classic.GOLD)
  label(info.accuracy and tostring(info.accuracy) or "--", x + 121, y + 69, 16, 0)
end

-- Papermon's `moves`: its grid, with the cart's buttons and panel; `held` is
-- the row picked with SELECT.
function Classic.moves(state, x, y, typeColor, held)
  local moves, slot = state:playerMoves() or {}, state.moveIndex or 1
  local left = Classic.state.tools.grid(x, y, Classic.BUTTON_W, Classic.BUTTON_H, slot, function(i, l, t)
    drawButton(state, moves[i], typeColor, l, t, i == held)
  end)
  local move = moves[slot]
  if move and move.id and move.id ~= "" then drawPanel(state, move, typeColor, left, y) end
end

-- ------------------------------------------------------------ the cards

local function star(x, y, r)
  local points = {}
  for i = 0, 9 do
    local a, k = -math.pi / 2 + i * math.pi / 5, i % 2 == 0 and r or r * .46
    points[#points + 1] = x + math.cos(a) * k
    points[#points + 1] = y + math.sin(a) * k
  end
  return points
end

local function drawStar(x, y)
  local G = love.graphics
  for _, part in ipairs({ { 14, { .02, .03, .07, .95 } }, { 11, { 1, .84, .25, 1 } } }) do
    G.setColor(part[2])
    for _, t in ipairs(G and love.math.triangulate(star(x, y, part[1]))) do G.polygon("fill", t) end
  end
end

-- The stat stages under a card, from its name's column.
local function drawStages(state, side, x, y)
  local stages = state.battle and state.battle.stages and state.battle.stages[side]
  if not (stages and StatTags.enabled(state.game and state.game.save)) then return end
  local tools = Classic.state.tools
  for i, tag in ipairs(StatTags.select(stages)) do
    local l = x + (i - 1) * 66
    local up = tag.stage > 0
    tools.plate(slanted(l, y, 63, 20, 6), Classic.PLATE)
    tools.label(Classic.STATS[tag.stat], l + 8, y + 3, 11, 0)
    arrow(l + 41, y + 10, up, up and Classic.UP or Classic.DOWN, 4)
    tools.label(tostring(math.abs(tag.stage)), l + 48, y + 2, 13, 0, nil, up and Classic.UP or Classic.DOWN)
  end
end

-- Over Papermon's card of `side`, whose outer edge is at `edge`.
function Classic.overCard(state, side, edge, top)
  local mon = state.activeMon and state:activeMon(side)
  if not mon then return end
  local player = side == "player"
  if mon.shiny then drawStar(edge + (player and 100 or -100), top + 14) end
  -- The foe's card has its lower strip only for a status or the caught ball.
  local strip = player or (state.hudStatus and state:hudStatus(mon, side))
    or (state.caughtMarkerVisible and state:caughtMarkerVisible())
  if InfoPanel.isOpen(state) then return Classic.info().underCard(state, side, edge, top + (strip and 93 or 69)) end
  drawStages(state, side, player and edge + 112 or edge - 384, top + (strip and 93 or 69))
end

-- The weather's icon at (x, y).
function Classic.weatherIcon(state, x, y)
  local G = love.graphics
  G.push()
  G.translate(x, y)
  G.scale(2)
  G.setColor(1, 1, 1, 1)
  BattleCards.state.hud:drawWeather(state.battle.weather, state.palettes and state.palettes.battleObjects, 0, 0)
  G.pop()
end

-- The weather, between the two cards.
function Classic.weather(state, left, right, top)
  if InfoPanel.isOpen(state) then return Classic.info().field(state, (left + right) / 2, top) end
  local hud, weather = BattleCards.state.hud, state.battle and state.battle.weather
  if not (hud and weather and Hud.WEATHER[weather]) then return end
  local w = 112
  local x = (left + right) / 2 - w / 2
  Classic.state.tools.plate(slanted(x, top + 8, w, 40, 10), Classic.PLATE)
  Classic.weatherIcon(state, x + 14, top + 12)
  Classic.state.tools.label(Classic.WEATHER[weather] or tostring(weather):upper(), x + 50, top + 19, 14, 0, w - 60)
end

-- SELECT's item over the buttons, which end at (x, y): its top, and its left
-- edge when there is one.
Classic.QUICK_W = 268
function Classic.quickTop(y) return y - 2 * 46 - 8 - 38 end
function Classic.quickLeft(state, x)
  return BattleCards.quickHint(state) and x - Classic.QUICK_W or nil
end

function Classic.quick(state, x, y)
  local hint = BattleCards.quickHint(state)
  if not hint then return end
  local tools, w = Classic.state.tools, Classic.QUICK_W
  local l, t = x - w, Classic.quickTop(y)
  tools.plate(slanted(l, t, w, 30, 8), Classic.PLATE)
  love.graphics.setColor(.80, .24, .20, .96)
  love.graphics.polygon("fill", slanted(l + 3, t + 3, 74, 24, 6))
  tools.label("SELECT", l + 40, t + 7, 13, .5)
  tools.label(hint.name, l + 86, t + 5, 16, 0, 118)
  tools.label("×" .. tostring(hint.count), l + w - 14, t + 5, 16, 1, 44, Classic.GOLD)
end

-- START's hint over the buttons, and what stands there while INFO is open.
function Classic.start(state, x, y) Classic.info().hint(state, x, y) end
function Classic.back(state, x, y) Classic.info().back(state, x, y) end

return Classic
