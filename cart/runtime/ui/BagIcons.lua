-- The bag's pocket tiles (docs/dev/bag-plan.md, PR 2).
--
-- One 10x10 drawing a pocket ('#' white, anything else clear) and one
-- colour, in the shape of ui/PhoneIcons.lua's drawings (which are 16x16:
-- the bar's tiles are 14 px high).  The cart's drawings, made with AI as the
-- README's "Use of AI" section covers.  Without LOVE but for BagIcons.image.
local BagIcons = {}

BagIcons.SIZE = 10

-- By pocket id: the name the open tile shows, the colour, the drawing.
BagIcons.POCKETS = {
  ITEM = { name = "Items", colour = { 176, 112, 48 }, rows = {
    "...####...",
    "..#....#..",
    ".########.",
    ".#......#.",
    ".#.####.#.",
    ".#.#..#.#.",
    ".#.####.#.",
    ".#......#.",
    ".########.",
    "..........",
  } },
  HELD = { name = "Held items", colour = { 48, 112, 208 }, rows = {
    ".#......#.",
    ".#......#.",
    "..#....#..",
    "...#..#...",
    "....##....",
    "...####...",
    "..#.##.#..",
    "..##..##..",
    "..#.##.#..",
    "...####...",
  } },
  MEDICINE = { name = "Medicine", colour = { 40, 152, 96 }, rows = {
    "..........",
    "...####...",
    "...####...",
    ".########.",
    ".########.",
    ".########.",
    ".########.",
    "...####...",
    "...####...",
    "..........",
  } },
  BALL = { name = "Balls", colour = { 216, 56, 48 }, rows = {
    "...####...",
    ".##....##.",
    ".#......#.",
    "#...##...#",
    "####..####",
    "#...##...#",
    "#........#",
    ".#......#.",
    ".##....##.",
    "...####...",
  } },
  TM_HM = { name = "TM/HM", colour = { 136, 88, 200 }, rows = {
    "...####...",
    ".########.",
    ".########.",
    "####..####",
    "###....###",
    "###....###",
    "####..####",
    ".########.",
    ".########.",
    "...####...",
  } },
  BERRIES = { name = "Berries", colour = { 208, 72, 136 }, rows = {
    "....#.....",
    "....#.##..",
    "....###...",
    "..######..",
    ".########.",
    ".########.",
    ".########.",
    ".########.",
    "..######..",
    "...####...",
  } },
  KEY_ITEM = { name = "Key items", colour = { 232, 152, 24 }, rows = {
    "..........",
    "..........",
    ".###......",
    "#...#.....",
    "#...######",
    "#...#..#.#",
    ".###...#.#",
    "..........",
    "..........",
    "..........",
  } },
}

-- Not a pocket: the party menu's tile (docs/dev/party-summary-plan.md),
-- the Balls pocket's drawing and colour.
BagIcons.POCKETS.PARTY = { name = "Party", colour = BagIcons.POCKETS.BALL.colour, rows = BagIcons.POCKETS.BALL.rows }

-- Not pockets either: the summary's tabs (docs/dev/party-summary-plan.md,
-- PR 2), in Polished's page colours.
BagIcons.POCKETS.S_INFO = { name = "Info", colour = { 216, 96, 168 }, rows = {
  "..........", "...###....", "...###....", "..........", "..####....",
  "...###....", "...###....", "...###....", "..#####...", "..........",
} }
BagIcons.POCKETS.S_STATS = { name = "Stats", colour = { 48, 144, 216 }, rows = {
  "..........", "......##..", "......##..", "...##.##..", "...##.##..",
  "##.##.##..", "##.##.##..", "##.##.##..", "########..", "..........",
} }
BagIcons.POCKETS.S_MOVES = { name = "Moves", colour = { 40, 152, 96 }, rows = {
  "....#.....", "....#.....", "...###....", "#########.", ".#######..",
  "..#####...", "..#####...", ".###.###..", ".#.....#..", "..........",
} }

-- The move screens' mode tiles (docs/dev/move-screens-plan.md): the
-- Moves tab's drawing, a colour per mode.
for id, def in pairs({
  M_LEARN = { name = "Learn", colour = { 40, 152, 96 } },
  M_REMIND = { name = "Remind", colour = { 48, 144, 216 } },
  M_TEACH = { name = "Teach", colour = { 48, 144, 216 } },
  M_FORGET = { name = "Forget", colour = { 208, 72, 64 } },
}) do
  def.rows = BagIcons.POCKETS.S_MOVES.rows
  BagIcons.POCKETS[id] = def
end

-- Not a pocket: the mart's pill (docs/dev/mart-plan.md), a basket.
BagIcons.POCKETS.MART = { name = "Pok\xc3\xa9 Mart", colour = { 48, 112, 208 }, rows = {
  "..........", ".#......#.", "..#....#..", "##########", "#.#.##.#.#",
  "#.#.##.#.#", ".#.#..#.#.", ".########.", "..........", "..........",
} }

-- Not pockets either: the naming screen's bar tiles (docs/dev/naming-plan.md),
-- a pen for a name and a box for a box's; the screen sets the colour and the label.
BagIcons.POCKETS.N_PEN = { name = "Name", colour = { 48, 144, 216 }, rows = {
  "..........", "......##..", ".....###..", "....###...", "...###....",
  "..###.....", ".###......", ".##.......", "#.........", "..........",
} }
BagIcons.POCKETS.N_BOX = { name = "Box name", colour = { 58, 150, 84 }, rows = {
  "..........", ".########.", ".#......#.", ".########.", ".#..##..#.",
  ".#......#.", ".#......#.", ".########.", "..........", "..........",
} }

-- Not pockets: the service screens' bar tiles (docs/dev/services-plan.md),
-- the elevator's up and down.
BagIcons.POCKETS.LIFT = { name = "Elevator", colour = { 104, 120, 152 }, rows = {
  "..........", "....#.....", "...###....", "..#####...", "..........",
  "..........", "..#####...", "...###....", "....#.....", "..........",
} }

-- The Bug-Catching Contest's net, the decorations' lamp and the Day-Care's
-- egg (the same plan).
BagIcons.POCKETS.NET = { name = "Bug Contest", colour = { 72, 160, 72 }, rows = {
  "..........", "..####....", ".#.#.##...", ".##.#.#...", ".#.#.##...",
  "..####....", "......#...", ".......#..", "........#.", "..........",
} }
BagIcons.POCKETS.LAMP = { name = "Decoration", colour = { 40, 160, 168 }, rows = {
  "..........", "...###....", "..#####...", ".#######..", ".#######..",
  "....#.....", "....#.....", "....#.....", "..#####...", "..........",
} }
BagIcons.POCKETS.EGG = { name = "Day-Care", colour = { 232, 104, 152 }, rows = {
  "..........", "...###....", "..#####...", ".###.###..", ".#######..",
  ".##.####..", ".#######..", "..#####...", "...###....", "..........",
} }

-- The mail's envelope (the same plan, PR 3).
BagIcons.POCKETS.MAIL = { name = "Mail", colour = { 232, 104, 152 }, rows = {
  "..........", "..........", "#########.", "##.....##.", "#.#...#.#.",
  "#..#.#..#.", "#...#...#.", "#.......#.", "#########.", "..........",
} }

-- Not a pocket: the Pokedex's tile on its bar (docs/dev/
-- pokedex-restyle-plan.md, PR 1).
BagIcons.POCKETS.DEX = { name = "Pok\xc3\xa9dex", colour = { 216, 56, 48 }, rows = BagIcons.POCKETS.BALL.rows }

-- Not pockets: the moment screens' bar tiles (docs/dev/moment-screens-plan.md);
-- ui/MomentView.lua sets the colour and the label.
BagIcons.POCKETS.MO_SAVE = { name = "Save", colour = { 48, 144, 216 }, rows = {
  "#########.", "#.#####.#.", "#.#####.#.", "#.#####.#.", "#########.",
  "#########.", "##.....##.", "##.....##.", "##.....##.", "#########.",
} }
BagIcons.POCKETS.MO_EVOLVE = { name = "Evolution", colour = { 144, 96, 216 }, rows = {
  "....#.....", "...###....", "..#####...", ".#######..", "....#.....",
  "...###....", "..#####...", ".#######..", "...###....", "...###....",
} }
BagIcons.POCKETS.MO_EGG = { name = "Egg", colour = { 40, 152, 96 }, rows = {
  "...###....", "..#####...", ".#######..", ".#######..", "#########.",
  "###.#####.", "##.#.#.##.", "#########.", ".#######..", "..#####...",
} }
BagIcons.POCKETS.MO_TRADE = { name = "Trade", colour = { 32, 160, 168 }, rows = {
  "......#...", "......##..", "########..", "......##..", "..#...#...",
  ".##.......", "########..", ".##.......", "..#.......", "..........",
} }
BagIcons.POCKETS.MO_HALL = { name = "Hall of Fame", colour = { 200, 148, 32 }, rows = {
  "..........", "#...#...#.", "#...#...#.", "##.###.##.", "#########.",
  "#########.", "#########.", "..........", "#########.", "..........",
} }
BagIcons.POCKETS.MO_HOME = { name = "Gleaming Crystal", colour = { 200, 148, 32 }, rows = {
  "....#.....", "...###....", "..#####...", ".#######..", "#########.",
  ".#######..", ".##...##..", ".##...##..", ".##...##..", "..........",
} }

-- Not pockets either: the extras' screens (docs/dev/extras-plan.md),
-- the title tile of each.
BagIcons.POCKETS.X_EV = { name = "EV training", colour = { 136, 88, 200 }, rows = {
  "..........", "........##", "........##", ".....##.##", ".....##.##",
  "..##.##.##", "..##.##.##", "..##.##.##", "##########", "..........",
} }
BagIcons.POCKETS.X_WING = { name = "Wing Case", colour = { 40, 160, 168 }, rows = {
  "..........", "........##", "......####", "....#####.", "..######..",
  ".######...", "#####.....", "###.......", "#.........", "..........",
} }
BagIcons.POCKETS.X_CANDY = { name = "Candy Jar", colour = { 216, 72, 120 }, rows = {
  "..........", "#........#", "##.####.##", "####..####", "###....###",
  "####..####", "##.####.##", "#........#", "..........", "..........",
} }

-- Not pockets either: the Pokedex entry's Bio and Area tabs
-- (pokedex-restyle-plan.md, PR 2); Info, Stats and Moves are the summary's.
BagIcons.POCKETS.D_BIO = { name = "Bio", colour = { 232, 136, 48 }, rows = {
  "..........", "...###....", "..#####...", ".###.###..", ".#######..",
  ".##.####..", ".#######..", "..#####...", "...###....", "..........",
} }
BagIcons.POCKETS.D_AREA = { name = "Area", colour = { 64, 168, 176 }, rows = {
  "..........", "...###....", "..#####...", "..##.##...", "..#####...",
  "...###....", "...###....", "....#.....", "....#.....", "..........",
} }

-- The lists' tiles (extras plan, PR 2): the guest book's house, the
-- starter list's ball.
BagIcons.POCKETS.X_GUEST = { name = "Guest book", colour = { 40, 152, 96 }, rows = {
  "....##....", "...####...", "..######..", ".########.", "##########",
  ".#......#.", ".#.##.#.#.", ".#.##...#.", ".#.##...#.", "..........",
} }
-- The record player's song list (docs/dev/record-player-plan.md): a note.
BagIcons.POCKETS.X_MUSIC = { name = "Record player", colour = { 200, 120, 48 }, rows = {
  ".....##...", ".....###..", ".....#.##.", ".....#..#.", ".....#....",
  ".....#....", "..####....", ".#####....", ".####.....", "..##......",
} }
-- The trophy case (docs/dev/house-life-plan.md, PR 5): a cup.
BagIcons.POCKETS.X_TROPHY = { name = "Trophies", colour = { 200, 140, 0 }, rows = {
  "##########", "##########", ".########.", ".########.", "..######..",
  "...####...", "....##....", "....##....", "..######..", "..######..",
} }
-- The furniture catalogue (docs/dev/furniture-plan.md): a chair.
BagIcons.POCKETS.X_FURNITURE = { name = "Furniture", colour = { 168, 112, 56 }, rows = {
  ".##.......", ".##.......", ".##.......", ".##.......", ".########.",
  ".########.", ".##....##.", ".##....##.", ".##....##.", "..........",
} }
-- The garden pen's list (docs/dev/garden-pen-plan.md, PR 2): a fence.
BagIcons.POCKETS.X_PEN = { name = "Garden pen", colour = { 88, 152, 48 }, rows = {
  "..........", ".#...#...#", "##########", ".#...#...#", ".#...#...#",
  "##########", ".#...#...#", ".#...#...#", ".#...#...#", "..........",
} }
BagIcons.POCKETS.X_STARTER = { name = "Choose a starter", colour = { 216, 56, 48 }, rows = BagIcons.POCKETS.BALL.rows }

-- The facilities' tiles (extras plan, PR 3): the Hall's sword, the
-- Arcade's die.
BagIcons.POCKETS.X_HALL = { name = "Battle Hall", colour = { 216, 72, 56 }, rows = {
  "........##", ".......###", "......###.", ".....###..", "#...###...",
  ".#.###....", "..###.....", ".#.#......", "#...#.....", "..........",
} }
BagIcons.POCKETS.X_ARCADE = { name = "Battle Arcade", colour = { 136, 80, 192 }, rows = {
  "..........", ".########.", ".#......#.", ".#.#..#.#.", ".#......#.",
  ".#......#.", ".#.#..#.#.", ".#......#.", ".########.", "..........",
} }

-- The last screens (docs/dev/last-screens-plan.md): Fly's title and
-- the Type Chart's.
BagIcons.POCKETS.FLY = { name = "Fly", colour = { 48, 144, 216 }, rows = {
  "..........", "......###.", "....#####.", "..#######.", ".########.",
  "#######...", "#####.....", "###.......", "#.........", ".........." } }
BagIcons.POCKETS.TYPES = { name = "Type Chart", colour = { 144, 96, 216 }, rows = {
  "..........", ".##.##.##.", ".##.##.##.", "..........", ".##.##.##.",
  ".##.##.##.", "..........", ".##.##.##.", ".##.##.##.", ".........." } }
-- The item PC's Withdraw and Toss, the retry card.
BagIcons.POCKETS.ITEM_PC = { name = "Item PC", colour = { 64, 112, 168 }, rows = {
  "..........", "#########.", "#.......#.", "#.......#.", "#.......#.",
  "#########.", "....#.....", "..#####...", "..........", ".........." } }
BagIcons.POCKETS.RETRY = { name = "Defeated", colour = { 200, 56, 56 }, rows = {
  "..........", "...####...", "..#....#..", ".#.......#", ".#......##",
  ".#.....###", ".#........", "..#....#..", "...####...", ".........." } }
-- The new game's bar (the clock, the photo).
BagIcons.POCKETS.NEW_GAME = { name = "New game", colour = { 48, 136, 216 }, rows = {
  "....##....", "....##....", "...####...", "##########", ".########.",
  "..######..", "..######..", ".###..###.", ".##....##.", ".........." } }

BagIcons.DEFAULT = { name = "?", colour = { 136, 136, 144 } }

-- True for SIZE strings of SIZE characters.
function BagIcons.valid(rows)
  if type(rows) ~= "table" or #rows ~= BagIcons.SIZE then return false end
  for _, row in ipairs(rows) do
    if type(row) ~= "string" or #row ~= BagIcons.SIZE then return false end
  end
  return true
end

-- A pocket's tile: { id, name, colour, rows (nil: none) }.  A pocket the
-- cart does not know (a mod's) gets the default grey and its id as name.
function BagIcons.lookup(id)
  local def = BagIcons.POCKETS[id]
  if def then return { id = id, name = def.name, colour = def.colour, rows = def.rows } end
  return { id = id, name = tostring(id or BagIcons.DEFAULT.name), colour = BagIcons.DEFAULT.colour }
end

-- The drawing as a LOVE image, white on clear, made once a pocket.
local images = {}
function BagIcons.image(id)
  local def = BagIcons.POCKETS[id]
  if not def then return nil end
  if images[id] then return images[id] end
  local n = BagIcons.SIZE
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

return BagIcons
