-- The Pokegear as an app (docs/dev/pokegear-app-plan.md): the four
-- cards' app buttons and the title bar that replaces Crystal's icon strip.
--
-- A button is a drawing in ui/PhoneIcons.lua's format (sixteen strings of
-- sixteen, '#' white) on a rounded tile in the card's colour with a darker
-- foot, painted the way the START phone paints its tiles, at 20 px on the
-- home's dock and at 16 px on the bar.  The drawings keep to columns and
-- rows 2 to 13, so they sit in the middle of either size.  The cart's
-- drawings, made with AI as the README's "Use of AI" section covers.
--
-- The bar, over the tile layer's first two rows (black):
--
--   [btn] Phone                    (the card's own right half)
--
-- the button at (1, 0), the name in the game's font from x 20; the home
-- has no button and its name ("Pokégear", Polished's two-tile "Poké") from
-- x 4.  The right half (from x 84) is each card's and is not drawn here.
--
-- Plain Lua but for the draw functions.
local MODULE = ...
local PhoneIcons = require((MODULE or "cart.runtime.ui.GearApps"):gsub("GearApps$", "PhoneIcons"))

local GearApps = {}

-- The cards with a button, in the dock's order.
GearApps.ORDER = { "map", "phone", "radio", "agenda" }

GearApps.NAMES = { clock = "<PO><KE>gear", map = "Map", phone = "Phone", radio = "Radio", agenda = "AGENDA" }

GearApps.APPS = {
  map = { colour = { 48, 152, 64 }, rows = {
    "................",
    "................",
    "......####......",
    ".....######.....",
    "....###..###....",
    "....##....##....",
    "....##....##....",
    "....###..###....",
    ".....######.....",
    ".....######.....",
    "......####......",
    ".......##.......",
    "................",
    "....########....",
    "................",
    "................",
  } },
  phone = { colour = { 104, 88, 216 }, rows = {
    "................",
    "................",
    ".........#......",
    ".........#......",
    "....#######.....",
    "....#.....#.....",
    "....#.....#.....",
    "....#.....#.....",
    "....#######.....",
    "....#.#.#.#.....",
    "....#######.....",
    "....#.#.#.#.....",
    "....#######.....",
    "................",
    "................",
    "................",
  } },
  radio = { colour = { 216, 56, 48 }, rows = {
    "................",
    "................",
    ".........##.....",
    ".......##.......",
    ".....##.........",
    "..############..",
    "..#..........#..",
    "..#.#.#..##..#..",
    "..#.....#..#.#..",
    "..#.#.#.#..#.#..",
    "..#......##..#..",
    "..#.#.#......#..",
    "..############..",
    "................",
    "................",
    "................",
  } },
  agenda = { colour = { 224, 152, 16 }, rows = {
    "................",
    "................",
    ".....#....#.....",
    "..############..",
    "..############..",
    "..#..........#..",
    "..#.##.##.##.#..",
    "..#..........#..",
    "..#.##.##.##.#..",
    "..#..........#..",
    "..#.##.##....#..",
    "..#..........#..",
    "..############..",
    "................",
    "................",
    "................",
  } },
}

-- Pixels.
GearApps.DOCK_SIZE, GearApps.BAR_SIZE = 20, 16
GearApps.BAR_TILE_X, GearApps.BAR_TILE_Y = 1, 0
GearApps.NAME_X, GearApps.HOME_NAME_X, GearApps.NAME_Y = 20, 4, 4
-- Where every card's right half starts (GearHome.WEEKDAY_X, MapBar.STRIP_X,
-- the phone's hint, AgendaList.STRIP_X): the names end before it.
GearApps.RIGHT_HALF = 84
GearApps.COLOURS = { name = { 248, 248, 248 }, black = { 0, 0, 0 } }

-- The app's drawing for PhoneIcons.image: { key, rows, colour }.
function GearApps.icon(card)
  local def = GearApps.APPS[card]
  if not def then return nil end
  return { key = "gear:" .. card, rows = def.rows, colour = def.colour }
end

-- The name's width in the game's font: a tile a character, "<PO>" and
-- "<KE>" one tile each.
function GearApps.nameTiles(name)
  local n = 0
  local s = (name or ""):gsub("<[^>]*>", "x")
  for _ in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do n = n + 1 end
  return n
end

-- The bar of `card`: { tile = { x, y, size } or nil, name, nameX, nameY,
-- nameEnd, lineFrom }.  `lineFrom` is where a line under the bar may start
-- without crossing the button (the map card's frame, MapBar.frame).
function GearApps.bar(card)
  local name = GearApps.NAMES[card] or ""
  local tile = GearApps.APPS[card] and { x = GearApps.BAR_TILE_X, y = GearApps.BAR_TILE_Y,
    size = GearApps.BAR_SIZE } or nil
  local nameX = tile and GearApps.NAME_X or GearApps.HOME_NAME_X
  return { card = card, tile = tile, name = name, nameX = nameX, nameY = GearApps.NAME_Y,
    nameEnd = nameX + 8 * GearApps.nameTiles(name),
    lineFrom = tile and (tile.x + tile.size) or 0 }
end

-- ------------------------------------------------------------ LOVE

local function setColour(c)
  love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
end

-- The button of `card` at (x, y), `size` 20 or 16.
function GearApps.drawTile(card, x, y, size)
  local icon = GearApps.icon(card)
  if not icon then return end
  local G = love.graphics
  size = size or GearApps.DOCK_SIZE
  local c = icon.colour
  local r = size >= 20 and 3 or 2
  setColour({ math.floor(c[1] * 0.6), math.floor(c[2] * 0.6), math.floor(c[3] * 0.6) })
  G.rectangle("fill", x, y, size, size, r, r)
  setColour(c)
  G.rectangle("fill", x, y, size, size - 2, r, r)
  local img = PhoneIcons.image(icon)
  if img then
    G.setColor(1, 1, 1, 1)
    local o = (size - 16) / 2
    G.draw(img, x + o, y + o - 1)
  end
  G.setColor(1, 1, 1, 1)
end

-- The game's font at a pixel position, white on black.
local function text(str, px, py)
  local Chrome = require("src.ui.gen2.Chrome")
  local paper, ink = GearApps.COLOURS.black, GearApps.COLOURS.name
  love.graphics.push()
  love.graphics.translate(px, py)
  Chrome.printThrough(str, 0, 0, { paper, paper, paper, ink }, false, true)
  love.graphics.pop()
end

-- The bar of `card` (GearApps.bar) over the tile layer's black.
function GearApps.drawBar(bar)
  if type(bar) ~= "table" then bar = GearApps.bar(bar) end
  if bar.tile then GearApps.drawTile(bar.card, bar.tile.x, bar.tile.y, bar.tile.size) end
  text(bar.name, bar.nameX, bar.nameY)
  love.graphics.setColor(1, 1, 1, 1)
end

return GearApps
