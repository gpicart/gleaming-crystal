-- The INFO panel (battle/InfoPanel.lua) on Papermon's own battle cards
-- (BATTLE HUD: CLASSIC): a plate hanging from each card with the ability, the
-- changed stats and the effects, the weather's turns on its plate, and START
-- beside SELECT's item.  Drawn with PapermonClassic's tools, in the scene's
-- 1280x720 units.
local ROOT = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. "."
local Classic = require(ROOT .. "compat.PapermonClassic")
local InfoPanel = require(ROOT .. "battle.InfoPanel")
local Info = {}

Info.W = 316
-- A stat's plate, an effect's, and the panel's first row.
Info.STAT_W, Info.STAT_H = 66, 22
Info.EFFECT_H = 24
Info.HEAD_H = 34
Info.ROW_GAP = 6
Info.UP = { .10, .30, .14, .95 }
Info.DOWN = { .36, .10, .10, .95 }
Info.KEY = { .80, .24, .20, .96 }
Info.KEY_H = 30

local slanted = Classic.slanted

-- ------------------------------------------------------------ the layout

local function effectWidth(effect)
  local count = InfoPanel.count(effect)
  return math.floor(#effect.text * 7.6 + 20 + (count and #count * 9 + 12 or 0))
end

-- `side`'s rows and the plate's height.
function Info.layout(side)
  local room = Info.W - 36
  local stats = InfoPanel.flow(side.stats, function() return Info.STAT_W end, room, 4)
  local effects = InfoPanel.flow(side.effects, effectWidth, room, 4)
  local rows = #stats * (Info.STAT_H + Info.ROW_GAP) + #effects * (Info.EFFECT_H + Info.ROW_GAP)
  if #stats + #effects == 0 then rows = 24 end
  return { stats = stats, effects = effects, h = Info.HEAD_H + rows + 4 }
end

-- ------------------------------------------------------------ a side

local function drawStat(stat, x, y)
  local tools, up = Classic.state.tools, stat.stage > 0
  local ink = up and Classic.UP or Classic.DOWN
  tools.plate(slanted(x, y, Info.STAT_W, Info.STAT_H, 6), up and Info.UP or Info.DOWN)
  tools.label(stat.label:upper(), x + 9, y + 3, 12, 0)
  Classic.arrow(x + 44, y + 11, up, ink, 4)
  tools.label(tostring(math.abs(stat.stage)), x + 51, y + 2, 14, 0, nil, ink)
end

local function drawEffect(effect, x, y, w)
  local tools, c, count = Classic.state.tools, effect.colour, InfoPanel.count(effect)
  tools.plate(slanted(x, y, w, Info.EFFECT_H, 6), { c[1] / 300, c[2] / 300, c[3] / 300, .96 })
  tools.label(effect.text, x + 10, y + 3, 13, 0, w - 20 - (count and #count * 9 + 6 or 0))
  if count then tools.label(count, x + w - 10, y + 2, 15, 1, nil, Classic.GOLD) end
end

local function drawRows(L, x, y)
  for _, row in ipairs(L.stats) do
    for _, p in ipairs(row) do drawStat(p.item, x + p.x, y) end
    y = y + Info.STAT_H + Info.ROW_GAP
  end
  for _, row in ipairs(L.effects) do
    for _, p in ipairs(row) do drawEffect(p.item, x + p.x, y, p.w) end
    y = y + Info.EFFECT_H + Info.ROW_GAP
  end
  if #L.stats + #L.effects == 0 then
    Classic.state.tools.label("No changes", x, y, 13, 0, nil, Classic.GREY)
  end
end

-- `side`'s plate at (x, y); its slanted edge faces the middle.
function Info.panel(side, x, y, foe)
  local tools, L, w = Classic.state.tools, Info.layout(side), Info.W
  tools.plate(foe and { x, y, x + w, y, x + w, y + L.h, x + 16, y + L.h }
    or { x, y, x + w, y, x + w - 16, y + L.h, x, y + L.h }, Classic.PLATE)
  local left = x + (foe and 24 or 12)
  tools.label("ABILITY", left, y + 10, 12, 0, nil, Classic.GOLD)
  tools.label(side.ability or (side.known and "None" or "?"), left + 62, y + 6, 17, 0, 210)
  drawRows(L, left, y + Info.HEAD_H)
end

-- In place of the stat stages of Classic.overCard: under the card of `side`,
-- whose lower edge is at `bottom`.
function Info.underCard(state, side, edge, bottom)
  local foe = side == "enemy"
  Info.panel(InfoPanel.model(state)[side], foe and edge - 92 - Info.W or edge + 92, bottom - 2, foe)
end

-- ------------------------------------------------------------ the field and START

-- The weather's plate with its turns, and Trick Room's under it.
function Info.field(state, middle, top)
  local tools = Classic.state.tools
  local w, y = 172, top + 8
  for _, f in ipairs(InfoPanel.field(state.battle)) do
    local x, weather = middle - w / 2, f.id == "weather"
    tools.plate(slanted(x, y, w, 40, 10), Classic.PLATE)
    if weather then Classic.weatherIcon(state, x + 14, y + 4) end
    local left = weather and x + 52 or x + 20
    tools.label(f.name:upper(), left, y + 4, 13, 0, nil, Classic.GOLD)
    tools.label(InfoPanel.turnsText(f.turns), left, y + 20, 12, 0, w - 66)
    y = y + 46
  end
end

-- START's plate with `word`, ending at `right`.
function Info.key(word, right, y)
  local tools, w = Classic.state.tools, 84 + #word * 11
  local x = right - w
  tools.plate(slanted(x, y, w, Info.KEY_H, 8), Classic.PLATE)
  love.graphics.setColor(Info.KEY)
  love.graphics.polygon("fill", slanted(x + 3, y + 3, 66, 24, 6))
  tools.label("START", x + 36, y + 7, 13, .5)
  tools.label(word, x + 78, y + 5, 16, 0)
end

-- START's hint over the buttons that end at (x, y), left of SELECT's item.
function Info.hint(state, x, y)
  if not InfoPanel.hint(state) then return end
  local left = Classic.quickLeft(state, x)
  Info.key("Info", left and left - 4 or x - 8, Classic.quickTop(y))
end

-- What stands where the buttons were while the panel is open.
function Info.back(_, x, y) Info.key("Back", x, y - Info.KEY_H) end

return Info
