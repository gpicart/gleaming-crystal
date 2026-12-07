-- The AGENDA's icons (docs/dev/pokegear-agenda-plan.md, "Icons").
--
-- Not Polished's: the cart's drawings, made with AI as the README's "Use
-- of AI" section covers.  8x8 drawings by name: the map card's day icons
-- first (ui/DayIcons.lua, so the map and the agenda mark a thing the same
-- way), the phone list's present (ui/PhoneList.lua's mark; its rematch
-- mark is 11x11, so the swords are drawn here), then the agenda's own.
-- Each has one of DayIcons' four palettes or a grey one.
--
--   AgendaIcons.tile(name)   the 16x16 tile for a row: a rounded square in
--                            the palette's light colour with the icon in it
--   AgendaIcons.small(name)  the bare 8x8 (the Week page)
--
-- An unknown name draws "note".  Plain Lua but for the two drawing calls.
local MODULE = ...
local DayIcons = require((MODULE or "cart.runtime.ui.AgendaIcons"):gsub("AgendaIcons$", "DayIcons"))
local PhoneList = require((MODULE or "cart.runtime.ui.AgendaIcons"):gsub("AgendaIcons$", "PhoneList"))

local AgendaIcons = {}

-- 8x8 each: ' ' clear, '.' white, '+' the palette's mid colour, '#' ink.
AgendaIcons.ART = {
  market = { "########", "#+.+.+.#", "########", " #    # ", " # ## # ", " # ## # ", " ###### ", "        " },
  egg = { "   ##   ", "  #..#  ", " #....# ", " #.+..# ", "#..+.+.#", "#......#", " #....# ", "  ####  " },
  sprout = { "  #  #  ", " #+##+# ", "  #+#   ", "   ##   ", "   #    ", " ###### ", " #++++# ", "  ####  " },
  honey = { "  ####  ", " #....# ", "########", "#++++++#", "#+.++++#", "#++++++#", " #++++# ", "  ####  " },
  dojo = { " #####  ", "#+#+#+# ", "#+#+#+##", "#++++++#", "#++++++#", " #+++++#", "  #+++# ", "  ##### " },
  cup = { "########", "#+....+#", " #+..+# ", "  #++#  ", "   ##   ", "   ##   ", "  ####  ", " ###### " },
  visitor = { "  ###   ", " #...#  ", "  ###   ", " #+++#  ", "#+++++# ", "#+++++# ", " #+#+#  ", " ## ##  " },
  prize = { "#+#  #+#", " #+##+# ", "  #++#  ", "  ####  ", " #....# ", "#..+...#", " #....# ", "  ####  " },
  house = { "   ##   ", "  #++#  ", " #++++# ", "########", " #....# ", " #.##.# ", " #.##.# ", " ###### " },
  daycare = { "  ####  ", " #++++# ", "#++##++#", "###..###", "#..##..#", "#......#", " #....# ", "  ####  " },
  mountain = { "        ", "   ##   ", "  #..#  ", "  #++#  ", " #++++# ", " #+#++# ", "#++++++#", "########" },
  -- The map card's bar (ui/MapBar.lua): the trainers, the items, Fly.
  cap = { "  ###   ", " #+++#  ", "#+++++##", "########", " #...#  ", " #...#  ", "  ###   ", "        " },
  ball = { "  ####  ", " #++++# ", "#++++++#", "###..###", "#..##..#", "#......#", " #....# ", "  ####  " },
  wing = { "      ##", "    ##+#", "  ##+++#", " #++++# ", "#+++##  ", " ###    ", "        ", "        " },
  -- The radio's stations (ui/RadioDial.lua).
  dex = { "####### ", "#+++++# ", "#+...+# ", "#+...+# ", "#+++++# ", "#+#+#+# ", "#+++++# ", "####### " },
  music = { "   #### ", "   #++# ", "   #### ", "   #    ", "   #    ", " ###    ", "#++#    ", " ##     " },
  clover = { " ## ##  ", "#++#++# ", "#+++++# ", " #+++#  ", "#+++++# ", "#++#++# ", " ## ##  ", "    #   " },
  key = { "  ###   ", " #+++#  ", " #+.+#  ", " #+++#  ", "  ###   ", "   #    ", "   ##   ", "   ##   " },
  pin = { "  ####  ", " #++++# ", "#++..++#", "#++..++#", " #++++# ", "  #++#  ", "   ##   ", "   ##   " },
  mic = { "  ###   ", " #+++#  ", " #+++#  ", " #+++#  ", "# ### # ", " #   #  ", "  ###   ", "   #    " },
  flute = { "      ##", "     #+#", "    #+# ", "   #+#  ", "  #+#   ", " #.#    ", "#+#     ", "##      " },
  eye = { "        ", "  ####  ", " #....# ", "#..##..#", "#..##..#", " #....# ", "  ####  ", "        " },
  sibling = { "  ####  ", " #....# ", " #.##.# ", "  #..#  ", " ##++## ", "#++++++#", " #+##+# ", " ##  ## " },
  wave = { "        ", "   ###  ", "  #...# ", " #.++#  ", "#.++#  #", "#++++##.", "#+++++++", "########" },
  moon = { "   ###  ", "  #..#  ", " #..#   ", " #.#    ", " #.#    ", " #..#   ", "  #..#  ", "   ###  " },
  scissors = { " ##   # ", "#..# #  ", " ##.#   ", "   #    ", " ##.#   ", "#..# #  ", " ##   # ", "        " },
  ship = { "   #    ", "   ##   ", "   #+#  ", "   #++# ", "   #    ", "########", " #....# ", "  ####  " },
  phone = { "  ####  ", " #....# ", " #.##.# ", " #....# ", " #.+.+# ", " #+.+.# ", " #....# ", "  ####  " },
  note = { " ###### ", " #....# ", " #.##.# ", " #....# ", " #.##.# ", " #....# ", " ###### ", "        " },
}

-- The palettes: DayIcons' four by number, and grey.
local W, K = { 255, 255, 255 }, { 0, 0, 0 }
AgendaIcons.PALETTES = {
  red = DayIcons.PALETTES[4], blue = DayIcons.PALETTES[5], yellow = DayIcons.PALETTES[6],
  green = DayIcons.PALETTES[7], grey = { W, { 216, 216, 216 }, { 128, 128, 128 }, K },
}
local BY_NUMBER = { [4] = "red", [5] = "blue", [6] = "yellow", [7] = "green" }
AgendaIcons.PAL = { swords = "red", present = "yellow", market = "green", egg = "grey", sprout = "green",
  honey = "yellow", dojo = "red", cup = "yellow", visitor = "blue", prize = "yellow", house = "green",
  daycare = "red", mountain = "grey", note = "grey", sibling = "blue", wave = "blue",
  moon = "yellow", scissors = "grey", ship = "blue", phone = "green",
  cap = "blue", ball = "red", wing = "blue", dex = "red", music = "blue", clover = "green", key = "yellow",
  pin = "red", mic = "yellow", flute = "blue", eye = "grey" }
for name, n in pairs(DayIcons.PAL) do AgendaIcons.PAL[name] = BY_NUMBER[n] end

-- A phone mark (7x7: 'o' ink, '#' colour, 'w' white) as an 8x8 drawing.
local function fromMark(mark)
  local out = {}
  for y = 1, 8 do
    local row = mark.rows[y] or ""
    local line = ""
    for x = 1, 8 do
      local c = row:sub(x, x)
      line = line .. (c == "o" and "#" or c == "#" and "+" or c == "w" and "." or " ")
    end
    out[y] = line
  end
  return out
end
-- The phone's rematch mark is 11x11: the swords are their own 8x8 here.
AgendaIcons.ART.swords = { "#      #", "+#    #+", " +#  #+ ", "  +##+  ",
  "   ##   ", " ##++## ", " #+  +# ", "##    ##" }
AgendaIcons.ART.present = fromMark(PhoneList.MARKS.item)
for name, art in pairs(DayIcons.ART) do AgendaIcons.ART[name] = art end

function AgendaIcons.known(name)
  return AgendaIcons.ART[name] ~= nil
end

local function resolve(name)
  if AgendaIcons.ART[name] then return name end
  return "note"
end

-- The palette's four colours for an icon.
function AgendaIcons.palette(name)
  return AgendaIcons.PALETTES[AgendaIcons.PAL[resolve(name)] or "grey"] or AgendaIcons.PALETTES.grey
end

-- The 8x8 as colours: out[y][x] = { r, g, b } or false (clear).
function AgendaIcons.pixels(name)
  name = resolve(name)
  local art, pal = AgendaIcons.ART[name], AgendaIcons.palette(name)
  local colour = { ["."] = pal[1], ["+"] = pal[3], ["#"] = pal[4] }
  local out = {}
  for y = 1, 8 do
    out[y] = {}
    for x = 1, 8 do out[y][x] = colour[art[y]:sub(x, x)] or false end
  end
  return out
end

-- The 16x16 tile as colours: the rounded square (the palette's light
-- colour inside a border of its mid colour, the corners clear) with the
-- icon at (4, 4).
function AgendaIcons.tilePixels(name)
  local pal = AgendaIcons.palette(name)
  local out = {}
  for y = 1, 16 do
    out[y] = {}
    for x = 1, 16 do
      local edgeX, edgeY = x == 1 or x == 16, y == 1 or y == 16
      if edgeX and edgeY then
        out[y][x] = false
      elseif edgeX or edgeY or ((x == 2 or x == 15) and (y == 2 or y == 15)) then
        out[y][x] = pal[3]
      else
        out[y][x] = pal[2]
      end
    end
  end
  local icon = AgendaIcons.pixels(name)
  for y = 1, 8 do
    for x = 1, 8 do
      if icon[y][x] then out[y + 4][x + 4] = icon[y][x] end
    end
  end
  return out
end

-- ------------------------------------------------------------ LOVE

local images = {}

local function image(key, pixels, size)
  if images[key] then return images[key] end
  local data = love.image.newImageData(size, size)
  for y = 1, size do
    for x = 1, size do
      local c = pixels[y][x]
      if c then data:setPixel(x - 1, y - 1, c[1] / 255, c[2] / 255, c[3] / 255, 1) end
    end
  end
  local img = love.graphics.newImage(data)
  img:setFilter("nearest", "nearest")
  images[key] = img
  return img
end

function AgendaIcons.tile(name, x, y)
  name = resolve(name)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(image("tile:" .. name, AgendaIcons.tilePixels(name), 16), x, y)
end

function AgendaIcons.small(name, x, y)
  name = resolve(name)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(image("small:" .. name, AgendaIcons.pixels(name), 8), x, y)
end

return AgendaIcons
