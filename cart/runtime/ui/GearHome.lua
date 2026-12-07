-- The Pokegear's clock card as the gear's home
-- (docs/dev/pokegear-clock-plan.md).
--
-- The card keeps the strip and the phone card's box (tile rows 3 to 17,
-- ui/Pokegear.lua PHONE_BOX); inside it, in pixels over the tile layer:
--
--   +--------------------------------+
--   |  sky of the period, sun/moon   |   the body's x is the hour on the
--   |~~~~~~~~~ hills ~~~~~~~~~~~~~~~~|   bar under it (6 px an hour)
--   |NITE|MORN| DAY      |EVE |NITE  |   24 h, the periods in their colours
--   |     5 AM  9 AM   ^  5 PM  9 PM |
--   | Day          Evening in 7h 00m |   the period, the next one,
--   | 10:00 AM          New day in   |   the clock at twice its size,
--   |                      14h 00m   |   the new day (the daily reset)
--   |--------------------------------|
--   |  [map]  [ph]³  [rad]  [ag]⁶    |   the dock (docs/dev/pokegear-
--   +--------------------------------+   app-plan.md): the apps' buttons
--
-- The dock: the four apps' buttons (ui/GearApps.lua) in fixed places, a
-- hole for a card the player does not own; a cursor (the START phone's
-- outline) that left and right move and A opens; a red bubble with the
-- number of what waits on the phone (calls) and the AGENDA (to do).
-- The weekday goes in the title bar's free half in the small font.
--
-- Plain Lua but for GearHome.draw.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.GearHome"):gsub("ui%.GearHome$", "")
local MapPalettes = require(ROOT .. "MapPalettes")
local SmallFont = require((MODULE or "cart.runtime.ui.GearHome"):gsub("GearHome$", "SmallFont"))

local GearHome = {}

GearHome.TEXTS = {
  MORN = "Morning", DAY = "Day", EVE = "Evening", NITE = "Night",
  next = "%s in %dh %02dm", newDay = "New day in", left = "%dh %02dm",
  calls = "calls", todo = "to do", dock = "dock",
}

-- The periods in the order of the day, from MapPalettes.HOURS.
GearHome.ORDER = { "MORN", "DAY", "EVE", "NITE" }

-- Pixels: the sky, the bar under it, the "now" block, the dock.
GearHome.X0, GearHome.W, GearHome.PX_HOUR = 8, 144, 6
GearHome.SKY_TOP, GearHome.SKY_BOTTOM = 33, 64
GearHome.BAR_Y = 66
GearHome.NOW_Y = 85
GearHome.RULE_Y = 113
GearHome.DOCK_Y = 116
GearHome.DOCK_X = { 16, 52, 88, 124 }
GearHome.DOCK_SIZE = 20
GearHome.BUBBLE_MAX = 99
GearHome.RIGHT = 151
GearHome.WEEKDAY_X, GearHome.WEEKDAY_Y = 86, 4

-- Colours (the mock-ups'): per period the sky's top and low halves and the
-- bar's (also the period's name).
GearHome.COLOURS = {
  paper = { 248, 248, 248 }, ink = { 24, 24, 32 }, grey = { 120, 128, 144 }, rule = { 200, 208, 220 },
  dim = { 176, 184, 196 }, white = { 248, 248, 248 }, bubble = { 224, 48, 40 }, cursor = { 248, 200, 48 },
  sun = { 255, 232, 88 }, sunEdge = { 240, 152, 24 }, moon = { 248, 248, 216 }, moonEdge = { 176, 176, 144 },
}
GearHome.PERIOD_COLOURS = {
  NITE = { top = { 24, 32, 88 }, low = { 56, 64, 136 }, bar = { 56, 64, 136 },
    hill = { 24, 72, 64 }, hill2 = { 16, 48, 56 } },
  MORN = { top = { 248, 176, 160 }, low = { 255, 228, 176 }, bar = { 248, 168, 152 },
    hill = { 56, 136, 72 }, hill2 = { 88, 176, 88 } },
  DAY = { top = { 96, 168, 248 }, low = { 176, 220, 255 }, bar = { 96, 168, 248 },
    hill = { 56, 136, 72 }, hill2 = { 88, 176, 88 } },
  EVE = { top = { 232, 112, 72 }, low = { 255, 196, 112 }, bar = { 240, 136, 64 },
    hill = { 72, 112, 64 }, hill2 = { 104, 136, 64 } },
}

-- The night's stars (x, y from the sky's top left), fixed.
GearHome.STARS = { { 14, 4 }, { 31, 9 }, { 52, 3 }, { 77, 7 }, { 96, 12 }, { 118, 5 }, { 137, 10 },
  { 64, 15 }, { 24, 17 }, { 108, 18 } }

-- The hills' heights by column: two rows of waves, worked out once.
GearHome.HILLS, GearHome.HILLS2 = {}, {}
local function round(v) return math.floor(v + 0.5) end
for px = 0, GearHome.W - 1 do
  GearHome.HILLS[px] = round(3 + 3 * math.sin(px / 17) + 2 * math.sin(px / 7 + 1))
  GearHome.HILLS2[px] = round(2 + 2 * math.sin(px / 11 + 2))
end

-- ------------------------------------------------------------ rules

-- The period at `hour` and the hour the next one starts.
function GearHome.period(hour)
  hour = math.floor(hour or 0) % 24
  local key = MapPalettes.clockDaytime(hour)
  local h = MapPalettes.HOURS
  local nextOf = { MORN = "DAY", DAY = "EVE", EVE = "NITE", NITE = "MORN" }
  local nxt = nextOf[key]
  return key, h[nxt], nxt
end

-- Minutes from (hour, minute) until `to` o'clock, 1 to 1440.
function GearHome.until_(hour, minute, to)
  local mins = (to * 60 - (hour * 60 + minute)) % 1440
  if mins == 0 then mins = 1440 end
  return mins
end

function GearHome.duration(mins)
  return GearHome.TEXTS.left:format(math.floor(mins / 60), mins % 60)
end

-- "22:30": the game's clock is 24-hour.
function GearHome.clockText(hour, minute)
  return ("%d:%02d"):format(hour, minute)
end

-- A tick's label on the bar: "17".
function GearHome.hourText(hour)
  return tostring(hour)
end

-- The body in the sky: the sun from 5:00 to 21:00, the moon the rest; x on
-- the bar (the minute of the day), y the arc's height from the sky's top.
function GearHome.body(hour, minute)
  local t = hour + minute / 60
  local x = GearHome.X0 + round(t * GearHome.PX_HOUR)
  local amp = (GearHome.SKY_BOTTOM - GearHome.SKY_TOP) - 15
  local h = MapPalettes.HOURS
  local base = GearHome.SKY_BOTTOM - 7
  if t >= h.MORN and t < h.NITE then
    local span = h.NITE - h.MORN
    return "sun", x, base - round(math.sin(math.pi * (t - h.MORN) / span) * amp)
  end
  local span = 24 - h.NITE + h.MORN
  local u = (t - h.NITE) % 24
  return "moon", x, base - round(math.sin(math.pi * u / span) * amp)
end

-- The bar's spans: { from, to, period } over 0 to 24.
function GearHome.bar()
  local h = MapPalettes.HOURS
  return {
    { from = 0, to = h.MORN, period = "NITE" },
    { from = h.MORN, to = h.DAY, period = "MORN" },
    { from = h.DAY, to = h.EVE, period = "DAY" },
    { from = h.EVE, to = h.NITE, period = "EVE" },
    { from = h.NITE, to = 24, period = "NITE" },
  }
end

-- The dock's apps in their places, and which count lights each one's
-- bubble.  The map has none (its "today" is not something waiting).
GearHome.DOCK = { { card = "map" }, { card = "phone", key = "calls" }, { card = "radio" },
  { card = "agenda", key = "todo" } }

-- A bubble's text: nil for nothing waiting, the number up to 99.
function GearHome.bubbleText(n)
  if type(n) ~= "number" or n <= 0 then return nil end
  return tostring(math.min(n, GearHome.BUBBLE_MAX))
end

-- The owned apps in the dock's order.
local function ownedOrder(owned)
  local out = {}
  for _, d in ipairs(GearHome.DOCK) do
    if owned and owned[d.card] then out[#out + 1] = d.card end
  end
  return out
end

-- Where the cursor starts: the first owned app (the map), else nil.  It
-- used to start on the card the gear was last closed from; gpicart asked
-- for the first every time (2026-11-25).
function GearHome.dockStart(owned)
  return ownedOrder(owned)[1]
end

-- The cursor `delta` places on over the owned apps, no wrap.
function GearHome.dockMove(owned, cursor, delta)
  local list = ownedOrder(owned)
  local at
  for i, c in ipairs(list) do
    if c == cursor then at = i end
  end
  if not at then return list[1] end
  return list[math.max(1, math.min(#list, at + delta))]
end

-- The dock: { { slot, card, x, y, n, bubble, on } }, an owned app a row.
-- `counts` = { calls = n|nil, todo = n|nil }, `owned` a set of card ids.
function GearHome.dock(counts, owned, cursor)
  local out = {}
  for i, d in ipairs(GearHome.DOCK) do
    if owned and owned[d.card] then
      local n = d.key and counts and counts[d.key] or nil
      out[#out + 1] = { slot = i, card = d.card, key = d.key, x = GearHome.DOCK_X[i], y = GearHome.DOCK_Y,
        n = n, bubble = GearHome.bubbleText(n), on = d.card == cursor }
    end
  end
  return out
end

-- What GearHome.draw paints.  `clock` = { hour, minute, weekdayName };
-- `counts` as GearHome.dock; `dock` = { owned = { [card] = true }, cursor }.
function GearHome.view(clock, counts, dock)
  local hour, minute = math.floor(clock.hour or 0) % 24, math.floor(clock.minute or 0) % 60
  local period, nextHour, nextPeriod = GearHome.period(hour)
  local time = GearHome.clockText(hour, minute)
  local body, x, y = GearHome.body(hour, minute)
  local toNext = GearHome.until_(hour, minute, nextHour)
  local toDay = GearHome.until_(hour, minute, 24)
  local ticks = {}
  local h = MapPalettes.HOURS
  for _, p in ipairs(GearHome.ORDER) do
    ticks[#ticks + 1] = { hour = h[p], x = GearHome.X0 + h[p] * GearHome.PX_HOUR,
      text = GearHome.hourText(h[p]) }
  end
  return {
    weekday = clock.weekdayName or "", period = period, periodName = GearHome.TEXTS[period],
    time = time,
    next = { period = nextPeriod, name = GearHome.TEXTS[nextPeriod], minutes = toNext,
      text = GearHome.TEXTS.next:format(GearHome.TEXTS[nextPeriod], math.floor(toNext / 60), toNext % 60) },
    newDay = GearHome.duration(toDay), newDayMinutes = toDay,
    body = body, x = x, y = y, bar = GearHome.bar(), ticks = ticks,
    counts = { calls = counts and counts.calls, todo = counts and counts.todo },
    cursor = dock and dock.cursor,
    dock = GearHome.dock(counts, dock and dock.owned, dock and dock.cursor),
  }
end

-- The one line the card logs and the driver reads.
function GearHome.line(v)
  local parts = { ("%s %s %s, %s, new day in %s"):format(v.weekday, v.time,
    v.periodName, v.next.text, v.newDay) }
  for _, key in ipairs({ "calls", "todo" }) do
    local n = v.counts and v.counts[key]
    if n then parts[#parts + 1] = ("%s %d"):format(GearHome.TEXTS[key], n) end
  end
  if v.cursor then parts[#parts + 1] = ("%s %s"):format(GearHome.TEXTS.dock, v.cursor) end
  return table.concat(parts, ", ")
end

-- ------------------------------------------------------------ LOVE

local function setColour(c)
  love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
end

local function rect(c, x, y, w, h)
  setColour(c)
  love.graphics.rectangle("fill", x, y, w, h)
end

local function outline(c, x0, y0, x1, y1)
  rect(c, x0, y0, x1 - x0 + 1, 1)
  rect(c, x0, y1, x1 - x0 + 1, 1)
  rect(c, x0, y0, 1, y1 - y0 + 1)
  rect(c, x1, y0, 1, y1 - y0 + 1)
end

-- A filled disc of radius r at (cx, cy), row by row, with an edge colour.
local function disc(cx, cy, r, fill, edge)
  for dy = -r, r do
    local w = math.floor(math.sqrt(r * r - dy * dy) + 0.5)
    rect(edge, cx - w, cy + dy, 2 * w + 1, 1)
    local inner = r - 1
    if math.abs(dy) <= inner then
      local wi = math.floor(math.sqrt(inner * inner - dy * dy) + 0.5)
      rect(fill, cx - wi, cy + dy, 2 * wi + 1, 1)
    end
  end
end

-- The game's font at a pixel position, `ink` on `paper`, at `scale`.
local function text(str, px, py, paper, ink, scale)
  local Chrome = require("src.ui.gen2.Chrome")
  love.graphics.push()
  love.graphics.translate(px, py)
  if scale and scale ~= 1 then love.graphics.scale(scale, scale) end
  Chrome.printThrough(str, 0, 0, { paper, paper, paper, ink }, false, true)
  love.graphics.pop()
end

local function textWidth(str)
  local n = 0
  for _ in SmallFont.chars(str) do n = n + 1 end
  return n * 8
end

local function small(str, x, y, colour) SmallFont.print(str, x, y, colour) end
local function smallRight(str, right, y, colour) SmallFont.print(str, right - SmallFont.width(str), y, colour) end
local function smallCentre(str, cx, y, colour)
  SmallFont.print(str, cx - math.floor(SmallFont.width(str) / 2), y, colour)
end

function GearHome.drawSky(v)
  local C = GearHome.COLOURS
  local P = GearHome.PERIOD_COLOURS[v.period]
  local X0, W = GearHome.X0, GearHome.W
  local y0, y1 = GearHome.SKY_TOP, GearHome.SKY_BOTTOM
  local mid = math.floor((y0 + y1) / 2)
  rect(P.top, X0, y0, W, mid - y0 + 1)
  rect(P.low, X0, mid + 1, W, y1 - mid)
  -- A dithered seam.
  for x = X0, X0 + W - 1, 2 do
    rect(P.low, x, mid, 1, 1)
    rect(P.top, x + 1, mid + 1, 1, 1)
  end
  if v.period == "NITE" then
    for _, s in ipairs(GearHome.STARS) do
      if y0 + s[2] < y1 - 9 then rect(C.white, X0 + s[1], y0 + s[2], 1, 1) end
    end
  end
  if v.body == "sun" then
    disc(v.x, v.y, 5, C.sun, C.sunEdge)
  else
    disc(v.x, v.y, 5, C.moon, C.moonEdge)
    -- The crescent: the sky's colour over the upper right.
    disc(v.x + 2, v.y - 2, 4, P.top, P.top)
  end
  for px = 0, W - 1 do
    local a, b = GearHome.HILLS[px], GearHome.HILLS2[px]
    rect(P.hill, X0 + px, y1 - 3 - a, 1, a + 4)
    rect(P.hill2, X0 + px, y1 - b, 1, b + 1)
  end
  outline(C.ink, X0 - 1, y0 - 1, X0 + W, y1 + 1)
end

function GearHome.drawBar(v)
  local C = GearHome.COLOURS
  local X0, PX = GearHome.X0, GearHome.PX_HOUR
  local by = GearHome.BAR_Y
  for _, span in ipairs(v.bar) do
    rect(GearHome.PERIOD_COLOURS[span.period].bar, X0 + span.from * PX, by, (span.to - span.from) * PX, 5)
  end
  outline(C.ink, X0 - 1, by - 1, X0 + GearHome.W, by + 5)
  for _, t in ipairs(v.ticks) do
    rect(C.ink, t.x, by, 1, 5)
    if math.abs(t.x - v.x) > 14 then smallCentre(t.text, t.x, by + 8, C.grey) end
  end
  -- The pointer under the bar, and its line through it.
  rect(C.ink, v.x, by, 1, 6)
  for i = 0, 3 do rect(C.ink, v.x - i, by + 6 + i, 2 * i + 1, 1) end
end

function GearHome.drawNow(v)
  local C = GearHome.COLOURS
  local y, R = GearHome.NOW_Y, GearHome.RIGHT
  local P = GearHome.PERIOD_COLOURS[v.period]
  text(v.periodName, GearHome.X0, y, C.paper, P.bar)
  smallRight(v.next.text, R, y + 1, C.grey)
  text(v.time, GearHome.X0, y + 10, C.paper, C.ink, 2)
  smallRight(GearHome.TEXTS.newDay, R, y + 11, C.grey)
  smallRight(v.newDay, R, y + 19, C.grey)
end

-- A red pill with a white edge and the number in the small font, its left
-- edge at x, its top at y.
local function bubble(str, x, y)
  local C = GearHome.COLOURS
  local w = SmallFont.width(str) + 6
  local h = SmallFont.HEIGHT + 3
  love.graphics.setColor(C.white[1] / 255, C.white[2] / 255, C.white[3] / 255, 1)
  love.graphics.rectangle("fill", x - 1, y - 1, w + 2, h + 2, 5, 5)
  setColour(C.bubble)
  love.graphics.rectangle("fill", x, y, w, h, 4, 4)
  small(str, x + 3, y + 2, C.white)
end

-- `icon(card, x, y, size)` draws a card's app button (ui/GearApps.lua).
function GearHome.drawDock(v, icon)
  local C = GearHome.COLOURS
  local S = GearHome.DOCK_SIZE
  rect(C.rule, GearHome.X0, GearHome.RULE_Y, GearHome.W, 1)
  for _, d in ipairs(v.dock or {}) do
    if icon then icon(d.card, d.x, d.y, S) end
    if d.on then
      love.graphics.setLineWidth(1)
      setColour(C.cursor)
      love.graphics.rectangle("line", d.x - 1.5, d.y - 1.5, S + 3, S + 3, 4, 4)
    end
  end
  -- The bubbles over the buttons and the cursor.
  for _, d in ipairs(v.dock or {}) do
    if d.bubble then bubble(d.bubble, d.x + S - 6, d.y - 4) end
  end
end

-- The whole body over the box, the weekday over the strip.
function GearHome.draw(v, icon)
  local C = GearHome.COLOURS
  rect(C.paper, 8, 32, 144, 104)
  GearHome.drawSky(v)
  GearHome.drawBar(v)
  GearHome.drawNow(v)
  GearHome.drawDock(v, icon)
  small(v.weekday, GearHome.WEEKDAY_X, GearHome.WEEKDAY_Y, C.white)
  love.graphics.setColor(1, 1, 1, 1)
end

return GearHome
