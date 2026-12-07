-- The phone START menu's icons (docs/dev/phone-menu-plan.md, PR 2).
--
-- One 16x16 drawing a row ('#' white, anything else clear) and one colour a
-- tile.  The cart's drawings, made with AI as the README's "Use of AI"
-- section covers.  Without LOVE but for PhoneIcons.image.
--
-- A row finds its icon by, in order:
--   * its `icon` field: the key of a drawing here ("dexnav", "box"), or a
--     mod's own drawing, { rows = { 16 strings of 16 }, colour = { r, g, b } }
--     (or the 16 strings alone, on the default grey);
--   * its engine id (`value`: pokedex, pokemon, pack, pokegear, status, save,
--     option, mods, quit, quitContest).
-- Any other row gets the default: a grey tile with the first letter of its
-- label.
local PhoneIcons = {}

PhoneIcons.DEFAULT_COLOUR = { 136, 136, 144 }

PhoneIcons.ICONS = {
  pokedex = { colour = { 216, 56, 48 }, rows = {
    "................",
    "..############..",
    "..#..........#..",
    "..#..###.....#..",
    "..#.#####.##.#..",
    "..#.#####....#..",
    "..#.#####....#..",
    "..#..###.....#..",
    "..#..........#..",
    "..#.########.#..",
    "..#.#......#.#..",
    "..#.#......#.#..",
    "..#.########.#..",
    "..#..........#..",
    "..############..",
    "................",
  } },
  dexnav = { colour = { 40, 152, 96 }, rows = {
    "................",
    "......####......",
    "....##....###...",
    "...#.......##...",
    "..#.......#..#..",
    "..#....###...#..",
    ".#....#.##....#.",
    ".#...#.#..#...#.",
    ".#...#....#...#.",
    ".#....#..#....#.",
    "..###..##..#.#..",
    "..###........#..",
    "...#........#...",
    "....##....##....",
    "......####......",
    "................",
  } },
  pokemon = { colour = { 232, 120, 40 }, rows = {
    "................",
    "......####......",
    "....########....",
    "...##########...",
    "..############..",
    "..############..",
    ".######..######.",
    ".#####.##.#####.",
    ".#####.##.#####.",
    ".#....#..#....#.",
    "..#....##....#..",
    "..#..........#..",
    "...#........#...",
    "....##....##....",
    "......####......",
    "................",
  } },
  pack = { colour = { 176, 112, 48 }, rows = {
    ".......##.......",
    "......#..#......",
    ".....#....#.....",
    ".....#....#.....",
    "...##########...",
    "..#..........#..",
    "..#..........#..",
    "..############..",
    "..#...####...#..",
    "..#...####...#..",
    "..#...####...#..",
    "..#..........#..",
    "..#..........#..",
    "..#..........#..",
    "...##########...",
    "................",
  } },
  pokegear = { colour = { 48, 112, 208 }, rows = {
    "................",
    "....###......##.",
    "..##.#.##..##.#.",
    ".#...#...##...#.",
    ".#...#....#...#.",
    ".#...#....#...#.",
    ".#...#.##.#...#.",
    ".#...#.##.#...#.",
    ".#...#....#...#.",
    ".#...#....#...#.",
    ".#...#....#...#.",
    ".#...#....#...#.",
    ".#...##...#...#.",
    ".#.##..##.#.##..",
    ".##......###....",
    "................",
  } },
  box = { colour = { 112, 88, 184 }, rows = {
    "................",
    "................",
    ".##############.",
    ".#............#.",
    ".#.##########.#.",
    ".#.##########.#.",
    ".#.##########.#.",
    ".#.##########.#.",
    ".#.##########.#.",
    ".#............#.",
    ".##############.",
    "......####......",
    "......####......",
    "...##########...",
    "...##########...",
    "................",
  } },
  status = { colour = { 208, 72, 136 }, rows = {
    "................",
    "................",
    ".##############.",
    ".#............#.",
    ".#..###.......#.",
    ".#.#####.####.#.",
    ".#.#####......#.",
    ".#.#####......#.",
    ".#..###..####.#.",
    ".#.#####......#.",
    ".#.#####......#.",
    ".#.#####.####.#.",
    ".#............#.",
    ".##############.",
    "................",
    "................",
  } },
  save = { colour = { 56, 160, 184 }, rows = {
    "................",
    ".############...",
    ".#..####..#..#..",
    ".#..####..#...#.",
    ".#..####..#...#.",
    ".#..#######...#.",
    ".#............#.",
    ".#............#.",
    ".#.##########.#.",
    ".#.#........#.#.",
    ".#.#.######.#.#.",
    ".#.#........#.#.",
    ".#.#.######.#.#.",
    ".#.#........#.#.",
    ".##############.",
    "................",
  } },
  option = { colour = { 104, 112, 128 }, rows = {
    "......####......",
    "......####......",
    "..###.####.###..",
    "..############..",
    "..############..",
    "...####..####...",
    "######....######",
    "#####......#####",
    "#####......#####",
    "######....######",
    "...####..####...",
    "..############..",
    "..############..",
    "..###.####.###..",
    "......####......",
    "......####......",
  } },
  mods = { colour = { 152, 160, 56 }, rows = {
    "................",
    "................",
    ".....##.........",
    "....####........",
    "....####........",
    ".##########.....",
    ".##########.....",
    ".##########.....",
    ".#.##########...",
    "....##########..",
    "....##########..",
    ".#.###########..",
    ".############...",
    ".##########.....",
    ".##########.....",
    "................",
  } },
  quit = { colour = { 72, 72, 88 }, rows = {
    "................",
    ".......##.......",
    ".......##.......",
    ".......##.......",
    "....##.##.##....",
    "...###.##.###...",
    "...##..##..##...",
    "..##...##...##..",
    "..##...##...##..",
    "..##........##..",
    "..##........##..",
    "...##......##...",
    "...###....###...",
    "....########....",
    "......####......",
    "................",
  } },
}
PhoneIcons.ICONS.quitContest = PhoneIcons.ICONS.quit

-- True for 16 strings of 16 characters.
function PhoneIcons.valid(rows)
  if type(rows) ~= "table" or #rows ~= 16 then return false end
  for _, row in ipairs(rows) do
    if type(row) ~= "string" or #row ~= 16 then return false end
  end
  return true
end

local function colourOk(c)
  return type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and type(c[3]) == "number"
end

-- The icon of a START row: { key, rows (nil: the default tile's letter),
-- colour }.  `key` names the drawing for PhoneIcons.image's cache.
function PhoneIcons.lookup(item)
  if type(item) ~= "table" then return { key = "default", colour = PhoneIcons.DEFAULT_COLOUR } end
  local icon = item.icon
  if type(icon) == "string" and PhoneIcons.ICONS[icon] then
    local def = PhoneIcons.ICONS[icon]
    return { key = icon, rows = def.rows, colour = def.colour }
  end
  if type(icon) == "table" then
    local rows = PhoneIcons.valid(icon.rows) and icon.rows or (PhoneIcons.valid(icon) and icon) or nil
    if rows then
      return { key = rows, rows = rows,
        colour = colourOk(icon.colour) and icon.colour or PhoneIcons.DEFAULT_COLOUR }
    end
  end
  local def = item.value ~= nil and PhoneIcons.ICONS[tostring(item.value)]
  if def then return { key = tostring(item.value), rows = def.rows, colour = def.colour } end
  return { key = "default", colour = PhoneIcons.DEFAULT_COLOUR }
end

-- The drawing as a LOVE image, white on clear, made once a key.
local images = setmetatable({}, { __mode = "k" })
local named = {}
function PhoneIcons.image(icon)
  if not (icon and icon.rows) then return nil end
  local cache = type(icon.key) == "table" and images or named
  local hit = cache[icon.key]
  if hit then return hit end
  local data = love.image.newImageData(16, 16)
  for y = 1, 16 do
    local row = icon.rows[y]
    for x = 1, 16 do
      if row:sub(x, x) == "#" then data:setPixel(x - 1, y - 1, 1, 1, 1, 1)
      else data:setPixel(x - 1, y - 1, 0, 0, 0, 0) end
    end
  end
  local img = love.graphics.newImage(data)
  img:setFilter("nearest", "nearest")
  cache[icon.key] = img
  return img
end

return PhoneIcons
