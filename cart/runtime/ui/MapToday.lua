-- The map card's "Today" panel (docs/dev/pokegear-map-radio-plan.md,
-- PR 3).
--
-- Not Polished's: the cart's.  SELECT on the map card opens a panel over
-- half the map with the day's marks in the region (ui/DayIcons.lua's
-- marks), north to south, in rows like the AGENDA's (the icon tile, the
-- word in the game's font, the place in the small font):
--
--   Today          5 marks
--   [!] Yanma
--       Route 35
--   [*] Sunny               <- the picked row; the map's cursor is on its
--       Route 30               landmark
--
-- Up and down pick a row and the cursor follows; A or SELECT close the
-- panel with the cursor there, B closes it and puts the cursor back.  The
-- panel sits over the right half, or over the left when the picked
-- landmark is under the right one.  With no mark today it says so.
--
-- Plain Lua but for MapToday.draw.
local MODULE = ...
local SmallFont = require((MODULE or "cart.runtime.ui.MapToday"):gsub("MapToday$", "SmallFont"))
local AgendaIcons = require((MODULE or "cart.runtime.ui.MapToday"):gsub("MapToday$", "AgendaIcons"))
local PhoneList = require((MODULE or "cart.runtime.ui.MapToday"):gsub("MapToday$", "PhoneList"))

local MapToday = {}

MapToday.W, MapToday.TOP, MapToday.BOTTOM = 96, 18, 127
MapToday.SIDES = { right = 62, left = 2 }
MapToday.HEAD_Y = 22
MapToday.LINE_Y = 31
MapToday.Y = 34
MapToday.ROW_H = 18
MapToday.ROWS = 5
MapToday.TEXT_DX = 24
MapToday.TITLE = "Today"
MapToday.EMPTY = "Nothing today."

MapToday.COLOURS = {
  paper = PhoneList.COLOURS.paper, ink = PhoneList.COLOURS.ink, grey = PhoneList.COLOURS.grey,
  rule = PhoneList.COLOURS.rule, picked = PhoneList.COLOURS.picked, title = { 136, 72, 0 },
}

-- ------------------------------------------------------------ pure parts

-- The rows: `marks` (DayIcons.marks: { icon, word, landmark, x, y }) north
-- to south, then west to east; `placeOf(landmark)` the place's name.
function MapToday.rows(marks, placeOf)
  local out = {}
  for i, m in ipairs(marks or {}) do
    out[#out + 1] = { icon = m.icon, title = m.word or "", place = placeOf and placeOf(m.landmark) or "",
      landmark = m.landmark, x = m.x or 0, y = m.y or 0, order = i }
  end
  table.sort(out, function(a, b)
    if a.y ~= b.y then return a.y < b.y end
    if a.x ~= b.x then return a.x < b.x end
    return a.order < b.order
  end)
  return out
end

-- The panel's state when SELECT opens it: the row on the cursor's
-- landmark if any, else the first; `back` the cursor to restore.
function MapToday.open(rows, cursorLandmark)
  local pick = 0
  for i, r in ipairs(rows) do
    if r.landmark == cursorLandmark then pick = i - 1 break end
  end
  return { rows = rows, cursor = pick, scroll = math.max(0, pick - MapToday.ROWS + 1), back = cursorLandmark }
end

-- Moves the pick by `delta` (stops at the ends) and keeps it in view.
-- Answers the picked row's landmark, or nil with no rows.
function MapToday.move(state, delta)
  local n = #state.rows
  if n == 0 then return nil end
  state.cursor = math.max(0, math.min(n - 1, state.cursor + delta))
  if state.cursor < state.scroll then state.scroll = state.cursor end
  if state.cursor >= state.scroll + MapToday.ROWS then state.scroll = state.cursor - MapToday.ROWS + 1 end
  return state.rows[state.cursor + 1].landmark
end

-- The picked row, or nil.
function MapToday.picked(state)
  return state.rows[state.cursor + 1]
end

-- The panel's left edge: over the right half, or over the left one when
-- the picked landmark (its x, the cursor's centre) is in the right half.
-- The panel is wider than half the map, so a landmark near the middle is
-- partly under it either way; the cursor is a sprite and stays on top.
MapToday.MIDDLE = 80
function MapToday.left(state)
  local r = MapToday.picked(state)
  if r and r.x >= MapToday.MIDDLE then return MapToday.SIDES.left end
  return MapToday.SIDES.right
end

-- What the panel draws: { x, count, rows = { { icon, title, place,
-- picked } }, up, down }.
function MapToday.view(state)
  local x = MapToday.left(state)
  local out = { x = x, count = #state.rows, rows = {} }
  local room = MapToday.W - MapToday.TEXT_DX - 6
  for i = 1, MapToday.ROWS do
    local r = state.rows[state.scroll + i]
    if not r then break end
    local title = r.title
    if 8 * #title > room then title = title:sub(1, math.floor(room / 8)) end
    out.rows[i] = { icon = r.icon, title = title, place = SmallFont.fit(r.place, room),
      picked = state.scroll + i - 1 == state.cursor }
  end
  out.up = state.scroll > 0
  out.down = state.scroll + MapToday.ROWS < #state.rows
  return out
end

-- The panel's box on the screen: x0, y0, x1, y1 (for the sprites it
-- hides).
function MapToday.box(view)
  return view.x, MapToday.TOP, view.x + MapToday.W - 1, MapToday.BOTTOM
end

-- "5 marks", "1 mark".
function MapToday.countText(n)
  return ("%d mark%s"):format(n, n == 1 and "" or "s")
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

function MapToday.draw(view)
  local G = love.graphics
  local C = MapToday.COLOURS
  local x0, y0, x1, y1 = MapToday.box(view)
  local w, h = x1 - x0 + 1, y1 - y0 + 1
  setColour(C.ink)
  G.rectangle("fill", x0, y0, w, h)
  setColour(C.paper)
  G.rectangle("fill", x0 + 2, y0 + 2, w - 4, h - 4)
  text(MapToday.TITLE, x0 + 6, MapToday.HEAD_Y, C.paper, C.title)
  local count = MapToday.countText(view.count)
  SmallFont.print(count, x1 - 10 - SmallFont.width(count), MapToday.HEAD_Y + 1, C.grey)
  setColour(C.ink)
  G.rectangle("fill", x0 + 4, MapToday.LINE_Y, w - 8, 1)
  if #view.rows == 0 then
    text(MapToday.EMPTY, x0 + 6, MapToday.Y + 4, C.paper, C.grey)
  end
  for i, row in ipairs(view.rows) do
    local y = MapToday.Y + (i - 1) * MapToday.ROW_H
    local bg = row.picked and C.picked or C.paper
    setColour(bg)
    G.rectangle("fill", x0 + 3, y - 1, w - 6, MapToday.ROW_H)
    if i > 1 and not row.picked and not view.rows[i - 1].picked then
      setColour(C.rule)
      G.rectangle("fill", x0 + 4, y - 1, w - 8, 1)
    end
    AgendaIcons.tile(row.icon, x0 + 5, y)
    text(row.title, x0 + MapToday.TEXT_DX, y, bg, C.ink)
    SmallFont.print(row.place, x0 + MapToday.TEXT_DX, y + 9, C.grey)
  end
  -- More above or below: a small triangle at the right edge.
  setColour(C.ink)
  if view.up then
    G.rectangle("fill", x1 - 6, MapToday.HEAD_Y + 2, 1, 1)
    G.rectangle("fill", x1 - 7, MapToday.HEAD_Y + 3, 3, 1)
  end
  if view.down then
    G.rectangle("fill", x1 - 7, y1 - 3, 3, 1)
    G.rectangle("fill", x1 - 6, y1 - 2, 1, 1)
  end
  G.setColor(1, 1, 1, 1)
end

return MapToday
