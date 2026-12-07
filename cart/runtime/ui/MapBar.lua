-- The map card's info bar (docs/dev/pokegear-map-radio-plan.md, "The
-- map").
--
-- Not Polished's: the cart's.  The card draws the town map one tile row
-- higher with a thin line for a frame (ui/Pokegear.lua mapCard), and this
-- module paints, in pixels over the tile layer, as the phone and the AGENDA
-- paint their bodies:
--
--   Route 30                  ★ [wing]   the game's font; the star when the
--   [sun]Sunny [crown]Alpha  [cap]1/3 [ball]0/1   place is complete, the
--                                         wing when A flies there
--
-- the second line in the small font (ui/SmallFont.lua): on a square with
-- several places, which one the cursor names ("1/3", START picks the
-- next; docs/dev/pokegear-free-cursor-plan.md); the day's marks at
-- the cursor's place, an icon and a word each (ui/DayIcons.lua), as many as
-- fit and "+n" for the rest; at the right the trainers and the items
-- (MapMarks.counts), green when complete.  Over the strip's black: the
-- region's name, and the SELECT hint when the card has one.
--
-- Plain Lua but for MapBar.draw.
local MODULE = ...
local SmallFont = require((MODULE or "cart.runtime.ui.MapBar"):gsub("MapBar$", "SmallFont"))
local AgendaIcons = require((MODULE or "cart.runtime.ui.MapBar"):gsub("MapBar$", "AgendaIcons"))
local PhoneList = require((MODULE or "cart.runtime.ui.MapBar"):gsub("MapBar$", "PhoneList"))

local MapBar = {}

-- The map's box: tile rows 2 to 15, columns 1 to 18, a one-pixel line
-- around it; the bar under it (tile rows 16 and 17).
MapBar.FRAME = { left = 7, top = 15, right = 152 }
MapBar.Y = 128
MapBar.NAME_X, MapBar.NAME_Y = 3, 128
MapBar.LINE_Y = 137
MapBar.ICON_Y = 136
MapBar.LEFT, MapBar.RIGHT = 3, 157
MapBar.WING_X = 150
MapBar.STAR_X = 140
-- An icon, two pixels, its word, five pixels to the next.
MapBar.ICON_W, MapBar.ICON_GAP, MapBar.GAP = 8, 2, 5
-- The strip's free half.
MapBar.STRIP_X, MapBar.STRIP_Y = 86, 4
MapBar.REGIONS = { johto = "Johto", kanto = "Kanto", orange = "Orange" }
MapBar.COUNT_ICONS = { trainers = "cap", items = "ball" }

MapBar.COLOURS = {
  paper = PhoneList.COLOURS.paper, ink = PhoneList.COLOURS.ink, grey = PhoneList.COLOURS.grey,
  done = { 56, 152, 56 }, frame = { 107, 107, 107 }, strip = { 248, 248, 248 }, hint = { 176, 184, 196 },
  hintKey = { 240, 128, 32 }, ring = { 120, 200, 240 }, ringHere = { 248, 128, 16 },
}

-- ------------------------------------------------------------ pure parts

local function countText(c)
  return ("%d/%d"):format(c[1], c[2])
end

-- The counts at the right, laid out from MapBar.RIGHT leftwards:
-- { { icon, text, done, x, iconX } } in the order given, and the left
-- edge they leave.
function MapBar.layoutCounts(counts)
  local out, right = {}, MapBar.RIGHT
  for i = #(counts or {}), 1, -1 do
    local c = counts[i]
    local text = countText(c)
    local w = SmallFont.width(text)
    local x = right - w
    local iconX = x - MapBar.ICON_GAP - MapBar.ICON_W
    table.insert(out, 1, { icon = c.icon, text = text, done = c.done, x = x, iconX = iconX })
    right = iconX - MapBar.GAP
  end
  return out, right
end

-- The events from the left (`from`, MapBar.LEFT by default) that fit
-- before `limit`; "+n" for the rest.
function MapBar.layoutEvents(events, limit, from)
  local out, x = {}, from or MapBar.LEFT
  local list = events or {}
  for i, e in ipairs(list) do
    local w = MapBar.ICON_W + MapBar.ICON_GAP + SmallFont.width(e.word or "")
    local rest = #list - i
    local more = rest > 0 and (MapBar.GAP + SmallFont.width("+" .. rest)) or 0
    if x + w + more > limit then
      return out, #list - i + 1, x
    end
    out[#out + 1] = { icon = e.icon, word = e.word or "", iconX = x, x = x + MapBar.ICON_W + MapBar.ICON_GAP }
    x = x + w + MapBar.GAP
  end
  return out, 0, x
end

-- What the bar shows.  `name` the place (its '\n' a space), `events`
-- { { icon, word } } at it, `counts` MapMarks.counts' answer (or nil),
-- `fly` A flies there, `stack` { index, count } the cursor's place among
-- its square's (nil for one).  Answers { name, events, more, moreX,
-- counts, star, fly, stack }, `stack` { text, x }.
function MapBar.view(name, events, counts, fly, stack)
  local list, all = {}, true
  for _, kind in ipairs({ "trainers", "items" }) do
    local c = counts and counts[kind]
    if c and c[2] > 0 then
      local done = c[1] >= c[2]
      list[#list + 1] = { c[1], c[2], icon = MapBar.COUNT_ICONS[kind], done = done }
      if not done then all = false end
    end
  end
  local laid, left = MapBar.layoutCounts(list)
  local pick, from
  if stack and (stack.count or 0) > 1 then
    pick = { text = ("%d/%d"):format(stack.index or 1, stack.count), x = MapBar.LEFT }
    from = MapBar.LEFT + SmallFont.width(pick.text) + MapBar.GAP
  end
  local shown, more, moreX = MapBar.layoutEvents(events, left - MapBar.GAP, from)
  return { name = (tostring(name or ""):gsub("\n", " ")), events = shown, more = more, moreX = moreX,
    counts = laid, star = #list > 0 and all, fly = fly and true or false, stack = pick }
end

-- The Fly screen's title over the strip's black
-- (docs/dev/last-screens-plan.md, decision 15): a "Fly" tile and the
-- region, at the right.  The cursor is free since
-- docs/dev/pokegear-free-cursor-plan.md: no "3/12" count.  Answers { tile,
-- tileX, tileW, region, regionX, lineFrom }.
MapBar.FLY_TILE_X, MapBar.FLY_TILE_Y = 3, 1
-- `nextRegion`, with Super Fly (docs/dev/super-fly-plan.md): the region
-- START goes to, shown as "START Kanto" after the tile (`nextKey`,
-- `nextName`, `nextX`, `nextNameX`).
function MapBar.title(region, nextRegion)
  local name = MapBar.REGIONS[region] or ""
  local tileW = 15 + SmallFont.width("Fly") + 5
  local t = { tile = "FLY", tileX = MapBar.FLY_TILE_X, tileW = tileW, region = name,
    regionX = MapBar.RIGHT - SmallFont.width(name), lineFrom = MapBar.FLY_TILE_X + tileW }
  local nextName = nextRegion and MapBar.REGIONS[nextRegion]
  if nextName then
    t.nextKey, t.nextName = "START", nextName
    t.nextX = t.lineFrom + MapBar.NEXT_GAP
    t.nextNameX = t.nextX + SmallFont.width("START ")
  end
  return t
end
MapBar.NEXT_GAP = 6

-- The rings on the places the player can fly to: { { x, y, here } } in
-- screen pixels, `dy` the map card's shift.  `rows` are the engine's fly
-- rows ({ landmark }), `landmarks` the cache's by key, `index` the row
-- under the cursor (nil: none).
function MapBar.rings(rows, landmarks, index, dy)
  local out = {}
  for i, row in ipairs(rows or {}) do
    local entry = landmarks and landmarks[row.landmark]
    if entry and entry.x and entry.y then
      out[#out + 1] = { x = entry.x, y = entry.y + (dy or 0), here = i == index }
    end
  end
  return out
end

-- ------------------------------------------------------------ LOVE

local function setColour(c)
  love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
end

-- The game's font at a pixel position, `ink` on `paper`.
local function text(str, px, py, paper, ink)
  local Chrome = require("src.ui.gen2.Chrome")
  love.graphics.push()
  love.graphics.translate(px, py)
  Chrome.printThrough(str, 0, 0, { paper, paper, paper, ink }, false, true)
  love.graphics.pop()
end
MapBar.text = text

-- The thin frame round the map; `stripEnd` the strip's last icon's right
-- edge, where the top line starts.
function MapBar.frame(stripEnd)
  local G = love.graphics
  local f = MapBar.FRAME
  setColour(MapBar.COLOURS.frame)
  G.rectangle("fill", f.left, f.top, 1, MapBar.Y - f.top)
  G.rectangle("fill", f.right, f.top, 1, MapBar.Y - f.top)
  local x0 = math.max(f.left, stripEnd or f.left)
  if x0 < f.right then G.rectangle("fill", x0, f.top, f.right - x0, 1) end
  G.setColor(1, 1, 1, 1)
end

-- The region's name over the strip's black, `hint` at the right.
-- `nextRegion`, with Super Fly: "START Kanto" after the card's name in
-- place of the region's, as on the Fly screen (the map shows the region).
MapBar.NEXT_X = 48
function MapBar.strip(region, hint, nextRegion)
  local nextName = nextRegion and MapBar.REGIONS[nextRegion]
  if nextName then
    SmallFont.print("START", MapBar.NEXT_X, MapBar.STRIP_Y, MapBar.COLOURS.hintKey)
    SmallFont.print(nextName, MapBar.NEXT_X + SmallFont.width("START "), MapBar.STRIP_Y, MapBar.COLOURS.strip)
  else
    SmallFont.print(MapBar.REGIONS[region] or "", MapBar.STRIP_X, MapBar.STRIP_Y, MapBar.COLOURS.strip)
  end
  if hint and hint ~= "" then
    SmallFont.print(hint, MapBar.RIGHT - SmallFont.width(hint), MapBar.STRIP_Y, MapBar.COLOURS.hint)
  end
  love.graphics.setColor(1, 1, 1, 1)
end

-- The Fly title (MapBar.title's answer).
function MapBar.drawTitle(t)
  local BagView = require((MODULE or "cart.runtime.ui.MapBar"):gsub("MapBar$", "BagView"))
  BagView.drawTile(t.tile, t.tileX, MapBar.FLY_TILE_Y, t.tileW, true)
  SmallFont.print(t.region, t.regionX, MapBar.STRIP_Y, MapBar.COLOURS.strip)
  if t.nextName then
    SmallFont.print(t.nextKey, t.nextX, MapBar.STRIP_Y, MapBar.COLOURS.hintKey)
    SmallFont.print(t.nextName, t.nextNameX, MapBar.STRIP_Y, MapBar.COLOURS.strip)
  end
  love.graphics.setColor(1, 1, 1, 1)
end

-- The rings (MapBar.rings' answer): a hollow circle round each place.
function MapBar.drawRings(rings)
  local G = love.graphics
  G.setLineWidth(1)
  for _, r in ipairs(rings or {}) do
    setColour(r.here and MapBar.COLOURS.ringHere or MapBar.COLOURS.ring)
    G.circle("line", r.x + 0.5, r.y + 0.5, r.here and 7 or 6, 16)
  end
  G.setColor(1, 1, 1, 1)
end

-- The bar: `view` is MapBar.view's answer.
function MapBar.draw(view)
  local G = love.graphics
  local C = MapBar.COLOURS
  setColour(C.paper)
  G.rectangle("fill", 0, MapBar.Y + 1, 160, 144 - MapBar.Y - 1)
  G.rectangle("fill", 1, MapBar.Y, 158, 1)
  text(view.name or "", MapBar.NAME_X, MapBar.NAME_Y, C.paper, C.ink)
  if view.star then text("★", MapBar.STAR_X, MapBar.NAME_Y, C.paper, C.ink) end
  if view.flyHint then
    local x = MapBar.RIGHT - SmallFont.width("A Fly")
    SmallFont.print("A", x, MapBar.NAME_Y + 2, C.hintKey)
    SmallFont.print("Fly", x + SmallFont.width("A "), MapBar.NAME_Y + 2, C.ink)
  elseif view.fly then
    AgendaIcons.small("wing", MapBar.WING_X, MapBar.NAME_Y)
  end
  if view.stack then SmallFont.print(view.stack.text, view.stack.x, MapBar.LINE_Y, C.hintKey) end
  for _, e in ipairs(view.events or {}) do
    AgendaIcons.small(e.icon, e.iconX, MapBar.ICON_Y)
    SmallFont.print(e.word, e.x, MapBar.LINE_Y, C.ink)
  end
  if (view.more or 0) > 0 then SmallFont.print("+" .. view.more, view.moreX, MapBar.LINE_Y, C.grey) end
  for _, c in ipairs(view.counts or {}) do
    AgendaIcons.small(c.icon, c.iconX, MapBar.ICON_Y)
    SmallFont.print(c.text, c.x, MapBar.LINE_Y, c.done and C.done or C.grey)
  end
  G.setColor(1, 1, 1, 1)
end

return MapBar
