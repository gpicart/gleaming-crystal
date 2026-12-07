-- The DexNav's way tiles (docs/dev/dexnav-plan.md, PR 2): one per way
-- of meeting a Pokemon, at the start of its row on the area screen.
--
-- One 10x10 drawing ('#' white, anything else clear) and one colour, in
-- ui/BagIcons.lua's format, drawn on a 14x14 tile.  The cart's drawings,
-- made with AI as the README's "Use of AI" section covers.  Without LOVE but
-- for DexNavIcons.image.
local DexNavIcons = {}

DexNavIcons.SIZE = 10

DexNavIcons.WAYS = {
  grass = { name = "Grass", colour = { 64, 152, 56 }, rows = {
    "..........",
    "..#....#..",
    "..#...##..",
    ".##.#.#..#",
    ".#..#.#.##",
    "##.##.#.#.",
    "#..#.##.#.",
    "#.##.#..##",
    "##########",
    "..........",
  } },
  cave = { name = "Cave", colour = { 152, 104, 64 }, rows = {
    "..........",
    "...####...",
    "..######..",
    ".###..###.",
    ".##....##.",
    ".##....##.",
    ".##....##.",
    ".##....##.",
    "..........",
    "..........",
  } },
  floor = { name = "Floor", colour = { 128, 104, 168 }, rows = {
    "..........",
    ".########.",
    ".#...#..#.",
    ".#...#..#.",
    ".########.",
    ".#..#...#.",
    ".#..#...#.",
    ".########.",
    "..........",
    "..........",
  } },
  surf = { name = "Surf", colour = { 48, 112, 208 }, rows = {
    "..........",
    "...##.....",
    "..#..#..#.",
    ".#....##..",
    "..........",
    "...##.....",
    "..#..#..#.",
    ".#....##..",
    "..........",
    "..........",
  } },
  rod = { name = "Rod", colour = { 32, 152, 168 }, rows = {
    "........#.",
    ".......##.",
    "......#.#.",
    ".....#..#.",
    "....#...#.",
    "...#....#.",
    "..#...#.#.",
    ".#.....#..",
    "..........",
    "..........",
  } },
  tree = { name = "Tree", colour = { 40, 120, 72 }, rows = {
    "...####...",
    "..######..",
    ".########.",
    ".########.",
    ".########.",
    "..######..",
    "....##....",
    "....##....",
    "...####...",
    "..........",
  } },
  rock = { name = "Rock", colour = { 120, 128, 144 }, rows = {
    "..........",
    "....###...",
    "...#####..",
    "..###.###.",
    ".########.",
    ".###.####.",
    ".########.",
    "..######..",
    "..........",
    "..........",
  } },
}

DexNavIcons.ORDER = { "grass", "cave", "floor", "surf", "rod", "tree", "rock" }

-- The tile of a page: the land by the place's word, the others by way.
local BY_PAGE = { SURF = "surf", OLD_ROD = "rod", GOOD_ROD = "rod", SUPER_ROD = "rod", HEADBUTT = "tree",
  ROCK_SMASH = "rock" }
function DexNavIcons.forPage(id, land)
  if BY_PAGE[id] then return BY_PAGE[id] end
  local word = tostring(land or "Grass"):lower()
  if DexNavIcons.WAYS[word] then return word end
  return "grass"
end

function DexNavIcons.valid(rows)
  if type(rows) ~= "table" or #rows ~= DexNavIcons.SIZE then return false end
  for _, row in ipairs(rows) do
    if type(row) ~= "string" or #row ~= DexNavIcons.SIZE then return false end
  end
  return true
end

local images = {}
function DexNavIcons.image(id)
  local def = DexNavIcons.WAYS[id]
  if not def then return nil end
  if images[id] then return images[id] end
  local n = DexNavIcons.SIZE
  local data = love.image.newImageData(n, n)
  for y = 1, n do
    local row = def.rows[y]
    for x = 1, n do
      if row:sub(x, x) == "#" then data:setPixel(x - 1, y - 1, 1, 1, 1, 1)
      else data:setPixel(x - 1, y - 1, 0, 0, 0, 0) end
    end
  end
  local img = love.graphics.newImage(data)
  img:setFilter("nearest", "nearest")
  images[id] = img
  return img
end

return DexNavIcons
