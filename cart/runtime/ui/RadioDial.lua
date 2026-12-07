-- The radio card's dial (docs/dev/pokegear-map-radio-plan.md, "The
-- radio").
--
-- Not Polished's: the cart's.  The card keeps the strip and the text box
-- (tile rows 12 to 17); a second box (tile rows 3 to 11) holds, in pixels:
--
--      5    10    15    20         the scale, 0.5 to 20.5
--   ---|-----|-----|-----|---
--      o  o O     o     o          a dot for each station heard here and
--                                  now, the tuned one larger, the needle
--   Lucky Channel                  the game's font
--   [icon] Reed                    the small font: who is on or what plays,
--          FM 8.5     2 of 6 here  the frequency, the station's place
--
-- Up and down jump from station to station (RadioDial.step), no dead air
-- between them; the knob stays the engine's (0 to 80, the save keeps it).
-- Below the lowest station is OFF (knob 0, dead air under the scale): the
-- radio plays nothing and closing the gear brings the map's music back
-- (gpicart's playtest, 2026-11-17: there was no way to turn it off).  With no
-- station in range, the dial has no needle and says "No signal".
--
-- Plain Lua but for RadioDial.draw.
local MODULE = ...
local SmallFont = require((MODULE or "cart.runtime.ui.RadioDial"):gsub("RadioDial$", "SmallFont"))
local AgendaIcons = require((MODULE or "cart.runtime.ui.RadioDial"):gsub("RadioDial$", "AgendaIcons"))
local PhoneList = require((MODULE or "cart.runtime.ui.RadioDial"):gsub("RadioDial$", "PhoneList"))

local RadioDial = {}

-- The box (tile rows 3 to 11) and what is in it.
RadioDial.BOX = { x = 0, y = 3, rows = 7, cols = 18 }
RadioDial.KNOB_MAX = 80
RadioDial.LINE_Y = 44
RadioDial.LINE_X0, RadioDial.LINE_X1 = 13, 146
RadioDial.LABEL_Y = 33
RadioDial.DOT_Y = 50
RadioDial.RULE_Y = 57
RadioDial.NAME_X, RadioDial.NAME_Y = 11, 60
RadioDial.ICON_X, RadioDial.ICON_Y = 11, 70
RadioDial.TEXT_X = 30
RadioDial.WHO_Y, RadioDial.FM_Y = 71, 80
RadioDial.RIGHT = 149
RadioDial.NO_SIGNAL = "No signal"
RadioDial.OFF = 0
RadioDial.OFF_TEXT = "Radio off"
RadioDial.OFF_HINT = "Up: turn on"

-- By the engine's station id and the cart's: the icon (ui/AgendaIcons.lua),
-- whose palette colours the dot, and the "who" line.  The hosts are the
-- ones Polished's radio text names (DJ Ben's and DJ Fern's intros are both
-- Pokemon Music's; Let's All Sing names nobody).
RadioDial.STATIONS = {
  OAKS_POKEMON_TALK = { icon = "ball", who = "Mary & Prof.Oak" },
  POKEDEX_SHOW = { icon = "dex", who = "Mornings" },
  POKEMON_MUSIC = { icon = "music", who = "DJ Ben & DJ Fern" },
  LUCKY_CHANNEL = { icon = "clover", who = "Reed" },
  BUENAS_PASSWORD = { icon = "key", who = "DJ Buena - nights" },
  PLACES_AND_PEOPLE = { icon = "pin", who = "DJ Lily" },
  LETS_ALL_SING = { icon = "mic", who = "Songs all day" },
  POKE_FLUTE_RADIO = { icon = "flute", who = "The Poké Flute" },
  UNOWN_RADIO = { icon = "eye", who = "???" },
  EVOLUTION_RADIO = { icon = "eye", who = "???" },
  ROCKET_RADIO = { icon = "rocket", who = "???" },
  GLEAMING_CHILL = { icon = "wave", who = "Calm themes" },
  GLEAMING_BATTLE = { icon = "swords", who = "Battle themes" },
  GLEAMING_NEWS = { icon = "note", who = "Today's news" },
}
-- A station a mod adds: a grey dot and this.
RadioDial.DEFAULT = { icon = "note", who = "" }

RadioDial.COLOURS = {
  paper = PhoneList.COLOURS.paper, ink = PhoneList.COLOURS.ink, grey = PhoneList.COLOURS.grey,
  rule = PhoneList.COLOURS.rule, fm = { 136, 72, 0 }, dim = { 176, 184, 196 }, needle = { 224, 48, 40 },
}

-- ------------------------------------------------------------ pure parts

-- The knob's x on the scale.
function RadioDial.x(knob)
  return 16 + math.floor(knob * 1.55 + 0.5)
end

-- The rows of `stations` (Pokegear:stations()) with a station, by knob.
function RadioDial.heard(stations)
  local out = {}
  for _, row in ipairs(stations or {}) do
    if row.station then out[#out + 1] = row end
  end
  table.sort(out, function(a, b) return a.knob < b.knob end)
  return out
end

-- The knob of the next station from `knob` in the direction of `delta`
-- (+1 up the dial, -1 down), or `knob` when there is none.
-- Down from the lowest station is OFF; up from OFF is the lowest station.
function RadioDial.step(stations, knob, delta)
  local heard = RadioDial.heard(stations)
  knob = knob or RadioDial.OFF
  if delta > 0 then
    for _, row in ipairs(heard) do
      if row.knob > knob then return row.knob end
    end
  elseif delta < 0 then
    for i = #heard, 1, -1 do
      if heard[i].knob < knob then return heard[i].knob end
    end
    if knob ~= RadioDial.OFF then return RadioDial.OFF end
  end
  return knob
end

-- The knob to tune when the card opens on `knob`: the same on a station
-- or OFF, else the nearest station (the lower on a tie), else nil.
function RadioDial.snap(stations, knob)
  local best, gap
  knob = knob or RadioDial.OFF
  if knob == RadioDial.OFF then return knob end
  for _, row in ipairs(RadioDial.heard(stations)) do
    if row.knob == knob then return knob end
    local d = math.abs(row.knob - knob)
    if not gap or d < gap then best, gap = row.knob, d end
  end
  return best
end

-- The station's entry: { icon, who }.
function RadioDial.entry(station)
  return RadioDial.STATIONS[station] or RadioDial.DEFAULT
end

-- "04.5" -> "4.5".
function RadioDial.frequency(row)
  local f = tostring(row and row.frequency or "")
  return (f:gsub("^0(%d)", "%1"))
end

-- What the dial draws: { dots = { { x, icon, tuned } }, needle (x or nil),
-- block = { name, icon, who, fm, index, count, place } or nil, off }.  `who`
-- overrides the table's line (the cart's stations name their songs).
function RadioDial.view(stations, knob, who)
  local heard = RadioDial.heard(stations)
  local out = { dots = {}, off = knob == RadioDial.OFF or nil }
  if out.off then out.needle = RadioDial.x(RadioDial.OFF) end
  for i, row in ipairs(heard) do
    local tuned = row.knob == knob
    local e = RadioDial.entry(row.station)
    out.dots[#out.dots + 1] = { x = RadioDial.x(row.knob), icon = RadioDial.STATIONS[row.station] and e.icon or nil,
      tuned = tuned }
    if tuned then
      out.needle = RadioDial.x(row.knob)
      out.block = { name = row.name or "", icon = e.icon, who = who or e.who, fm = "FM " .. RadioDial.frequency(row),
        index = i, count = #heard, place = ("%d of %d here"):format(i, #heard) }
    end
  end
  return out
end

-- ------------------------------------------------------------ LOVE

local function setColour(c)
  love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
end

local function text(str, px, py, paper, ink)
  local Chrome = require("src.ui.gen2.Chrome")
  love.graphics.push()
  love.graphics.translate(px, py)
  Chrome.printThrough(str, 0, 0, { paper, paper, paper, ink }, false, true)
  love.graphics.pop()
end

-- A dot's colour: its icon's mid colour, grey for a mod's station.
local function dotColour(icon)
  if not icon then return AgendaIcons.PALETTES.grey[3] end
  return AgendaIcons.palette(icon)[3]
end

-- `view` is RadioDial.view's answer; `paper` the box's colour (the
-- interface palette's first), under the game font's letters.
function RadioDial.draw(view, paper)
  local G = love.graphics
  local C = RadioDial.COLOURS
  paper = paper or C.paper
  -- The scale.
  setColour(C.ink)
  G.rectangle("fill", RadioDial.LINE_X0, RadioDial.LINE_Y, RadioDial.LINE_X1 - RadioDial.LINE_X0 + 1, 1)
  for k = 2, RadioDial.KNOB_MAX, 4 do
    local tall = (k - 2) % 20 == 18
    local h = tall and 4 or 2
    G.rectangle("fill", RadioDial.x(k), RadioDial.LINE_Y - h, 1, h)
  end
  for _, f in ipairs({ 5, 10, 15, 20 }) do
    local s = tostring(f)
    SmallFont.print(s, RadioDial.x(f * 4 - 2) - math.floor(SmallFont.width(s) / 2), RadioDial.LABEL_Y, C.grey)
  end
  -- The dots.
  for _, d in ipairs(view.dots or {}) do
    if d.tuned then
      setColour(C.ink)
      G.rectangle("fill", d.x - 3, RadioDial.DOT_Y - 3, 7, 7)
      setColour(dotColour(d.icon))
      G.rectangle("fill", d.x - 2, RadioDial.DOT_Y - 2, 5, 5)
    else
      setColour(dotColour(d.icon))
      G.rectangle("fill", d.x - 2, RadioDial.DOT_Y - 2, 5, 5)
    end
  end
  -- The needle (grey, at the scale's start, when off).
  if view.needle then
    local x = view.needle
    setColour(view.off and C.dim or C.needle)
    G.rectangle("fill", x, RadioDial.LABEL_Y + 2, 1, RadioDial.LINE_Y + 2 - RadioDial.LABEL_Y - 1)
    G.rectangle("fill", x - 2, RadioDial.LABEL_Y, 5, 1)
    G.rectangle("fill", x - 1, RadioDial.LABEL_Y + 1, 3, 1)
  end
  setColour(C.rule)
  G.rectangle("fill", 10, RadioDial.RULE_Y, RadioDial.RIGHT - 10 + 1, 1)
  -- The station.
  local b = view.block
  if b then
    text(b.name, RadioDial.NAME_X, RadioDial.NAME_Y, paper, C.ink)
    AgendaIcons.tile(b.icon, RadioDial.ICON_X, RadioDial.ICON_Y)
    SmallFont.print(SmallFont.fit(b.who or "", RadioDial.RIGHT - RadioDial.TEXT_X), RadioDial.TEXT_X,
      RadioDial.WHO_Y, C.grey)
    SmallFont.print(b.fm, RadioDial.TEXT_X, RadioDial.FM_Y, C.fm)
    SmallFont.print(b.place, RadioDial.RIGHT - SmallFont.width(b.place), RadioDial.FM_Y, C.dim)
  elseif view.off then
    text(RadioDial.OFF_TEXT, RadioDial.NAME_X, RadioDial.NAME_Y, paper, C.grey)
    SmallFont.print(RadioDial.OFF_HINT, RadioDial.NAME_X, RadioDial.WHO_Y, C.dim)
  else
    text(RadioDial.NO_SIGNAL, RadioDial.NAME_X, RadioDial.NAME_Y, paper, C.grey)
  end
  G.setColor(1, 1, 1, 1)
end

return RadioDial
