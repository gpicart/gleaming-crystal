-- Playtest (2026-11-16, the voxel audit): drawings of Polished's that no
-- model of Gmarc's fits, by hand; compat/VoxelProps.lua builds them.
-- Tileset -> { { id, kind, tiles = rows of source tiles (0x1000 + tile
-- when drawn X-flipped), and the kind's fields } }.
local M = 0x1000
-- A Y-flipped tile (compat/VoxelProps.lua, FLIPPED_Y).
local Y = 0x2000
-- The cherry trees of Cherrygrove, Ecruteak and the shrine (Johto's
-- tileset and the shrine's draw them with the same tiles).
local CHERRY_TREE = { id = "cherry_tree", kind = "tree", radius = 13, trunk = 6, tilt = 0.7, art = { 15.5, 13, 9 },
  trunkTexel = { 16, 26 },
  tiles = {
    { 0x146, 0x147, 0x148, 0x149 },
    { 0x156, 0x157, 0x158, 0x159 },
    { 0x14a, 0x14b, 0x14c, 0x14d },
    { 0x15a, 0x15b, 0x15c, 0x15d },
  } }
-- Playtest (2026-12-07): Cherrygrove Bay's Great Tree, the cherry tree's
-- tiles laid out three cells wide and three tall, stood as a pink box: the
-- cherry tree's model only fits its own 2x2 grid.  The same round tree,
-- bigger.  Its edges are drawn in other palettes than its middle
-- (`palettes`, 1-based, row by row), and its corners are the grass.
local GREAT_TREE = { id = "great_tree", kind = "tree", radius = 21, radiusZ = 19, trunk = 8, top = 50, tilt = 0.7,
  art = { 23.5, 20, 17 }, trunkTexel = { 24, 42 }, trunkHalf = 3, ground = 0x02,
  tiles = {
    { 0x02, 0x146, 0x147, 0x148, 0x149, 0x02 },
    { 0x146, 0x156, 0x157, 0x158, 0x159, 0x149 },
    { 0x156, 0x157, 0x158, 0x157, 0x158, 0x159 },
    { 0x14a, 0x14b, 0x157, 0x158, 0x14c, 0x14d },
    { 0x02, 0x14a, 0x14b, 0x14c, 0x14d, 0x02 },
    { 0x02, 0x15a, 0x15b, 0x15c, 0x15d, 0x02 },
  },
  palettes = {
    { 3, 3, 2, 2, 3, 3 },
    { 3, 2, 2, 2, 2, 3 },
    { 2, 2, 2, 2, 2, 2 },
    { 2, 2, 2, 2, 2, 2 },
    { 3, 2, 2, 2, 2, 3 },
    { 3, 3, 6, 6, 3, 3 },
  } }
-- Playtest (2026-11-19): the Yellow Forest's pink tree stood as a stack of
-- trunk rings, and his forest tree painted with it was a red ball with a
-- white cross (as the cherry trees were): the cherry tree's round model.
local PINK_TREE = { id = "pink_tree", kind = "tree", radius = 13, trunk = 6, tilt = 0.7, art = { 15.5, 13, 9 },
  trunkTexel = { 16, 26 },
  tiles = {
    { 0x110, 0x111, 0x112, 0x113 },
    { 0x120, 0x121, 0x122, 0x123 },
    { 0x130, 0x131, 0x132, 0x133 },
    { 0x100, 0x101, 0x102, 0x103 },
  } }
-- Playtest (2026-11-17): the fruit trees.  Polished draws every one the
-- same, a round crown on a short trunk ($4c $4d / $5c $5d; the apricorn
-- trees $100 $101 / $110 $111; Shamouti's in its own slots): his small
-- fruit tree fit only Johto's, the apricorn trees stood as boxes with the
-- drawing stacked on them, and Kanto's took his pine.  One round tree for
-- all, as tall as the drawing is wide, whose crown the fruit's card
-- stands in front of (compat/VoxelFruit.lua).
local function fruitTree(id, tiles, artY)
  return { id = id, kind = "tree", tilt = 0.7, radius = 7, trunk = 5, art = { 7.5, artY or 6, 5 },
    trunkTexel = { 8, 14 }, tiles = tiles }
end
local FRUIT_TREE = fruitTree("fruit_tree", { { 0x4c, 0x4d }, { 0x5c, 0x5d } })
-- (the apricorn tree's crown is drawn a row lower, under a dark rim)
local APRICORN_TREE = fruitTree("apricorn_tree", { { 0x100, 0x101 }, { 0x110, 0x111 } }, 7)
-- Playtest (2026-11-17): the flowers ($03), drawn flat since Gmarc's
-- cutout stood the whole tile up (VoxelShapes.DROPPED_CLASSES); gpicart wanted
-- a little height: the blossoms stand 2 voxels at their outline and 3
-- inside, on the grass the mod lays under a model.  Johto's drawing is
-- shared by the tilesets listed; Kanto's is its own.
-- The 3D shape audit (2026-11-19, docs/dev/voxel-shape-audit-plan.md): the
-- grey boulders of Johto's mountain roads (Rugged Road, Route 47, Magnet
-- Tunnel's mouths) stood as pale 16 px cubes.  A rounded rock, like the
-- cave boulders below.
local function boulder(id, tiles, ground)
  return { id = id, kind = "tree", radius = 7, trunk = 0, top = 12, art = { 7.5, 7.5, 6 },
    trunkTexel = { 7, 13 }, trunkHalf = 1, ground = ground, tiles = tiles }
end
local JOHTO_BOULDER = boulder("johto_boulder", { { 0x58, 0x59 }, { 0x5a, 0x5b } }, 0x3a)
local SNOW_BOULDER = boulder("snow_boulder", { { 0x188, 0x189 }, { 0x18a, 0x18b } }, 0x39)

-- Playtest (2026-12-07): the big brown boulder, one whole block (Cherrygrove,
-- the sea rocks of Routes 41 and 34, the Orange Islands' coves, Kanto's
-- coast), stood as a pile of 16 px cubes wearing the rock's drawing on
-- every face.  It is the mountains' rock drawn as one round rock: a wide,
-- low dome, the drawing worn as the camera sees it (`tilt`).  Johto's
-- sheets, Shamouti's, the Battle Tower's and Kanto's draw it with the same
-- tiles.
local BIG_BOULDER = { id = "big_boulder", kind = "tree", radius = 15, radiusZ = 14, trunk = 0, top = 22, tilt = 0.7,
  art = { 15.5, 15.5, 14.5 }, trunkTexel = { 15, 28 }, trunkHalf = 1, openFloor = true,
  tilesets = { "TILESET_JOHTO_MODERN", "TILESET_JOHTO_OVERCAST", "TILESET_SHAMOUTI_ISLAND",
    "TILESET_BATTLE_TOWER_OUTSIDE", "TILESET_KANTO", "TILESET_INDIGO_PLATEAU" },
  tiles = {
    { 0x29, 0x2a, 0x2a, 0x2b },
    { 0x39, 0x3a, 0x3a, 0x3b },
    { 0x39, 0x3a, 0x3a, 0x3b },
    { 0x49, 0x4a, 0x4a, 0x4b },
  } }

-- The caves' rubble heaps (TILESET_CAVE, and the tunnel sheet's, drawn the same).
local function rubble(id, tiles)
  return { id = id, kind = "relief", tiles = tiles or { { 0x28, 0x29 }, { 0x38, 0x39 } },
    mask = {
      "................",
      "..222...........",
      ".233322222......",
      "234443333322....",
      "2335544444332...",
      ".2245555554432..",
      "...23456665432..",
      "...23456665432..",
      "...2345665432...",
      "....23456665422.",
      "..22456666665332",
      ".233555566655432",
      "2344444455544432",
      "233333334443332.",
      ".2222222333222..",
      "........222.....",
    } }
end
local FLOWER = { id = "flower", kind = "relief", tiles = { { 0x03 } },
  tilesets = { "TILESET_JOHTO_OVERCAST", "TILESET_JOHTO_MODERN", "TILESET_SHAMOUTI_ISLAND", "TILESET_FOREST" },
  mask = { "....22..", "...2332.", "..232232", ".2232232", "2322332.", "232222..", ".2332...", "..22...." } }
local KANTO_FLOWER = { id = "kanto_flower", kind = "relief", tiles = { { 0x03 } },
  mask = { "........", "...22...", "..2332..", ".232232.", ".233332.", "23233232", ".222222.", "...22..." } }
-- The Radio Tower's potted plants over the back wall, `n` side by side
-- with the plain wall ($11 / $10 over the floor $01) on `side`.
local function PLANTS(n, side)
  local rows = { {}, {}, {}, {} }
  local wall = { { 0x11, 0x11 }, { 0x10, 0x10 }, { 0x01, 0x01 }, { 0x01, 0x01 } }
  local plant = { { 0x46, 0x47 }, { 0x48, 0x49 }, { 0x44, 0x45 }, { 0x4a, 0x4b } }
  for r = 1, 4 do
    if side == "left" then for _, t in ipairs(wall[r]) do rows[r][#rows[r] + 1] = t end end
    for _ = 1, n do for _, t in ipairs(plant[r]) do rows[r][#rows[r] + 1] = t end end
    if side == "right" then for _, t in ipairs(wall[r]) do rows[r][#rows[r] + 1] = t end end
  end
  return { id = ("radio_plants_%d_%s"):format(n, side), kind = "walltrees", wallSide = side,
    radius = 7, trunk = 6, top = 30, z = 23.5, trunkHalf = 4, art = { 7.5, 11, 7.5 }, trunkTexel = { 8, 28 },
    tiles = rows }
end

-- Playtest (2026-11-27): the houses' bookcase over a low cupboard (its
-- shelves $24 $25 over the cupboard's doors $104 ~$104, its top $04 $05):
-- his bookcase model took the two shelf rows only, the cupboard stood as a
-- low box and the top lay flat on the floor, so the bookcase stood a row
-- lower than the plain ones beside it with the dark void behind it.  The
-- whole drawing as one box, as tall as the plain bookcases, as deep as
-- its cells (the wall row behind it is its own top: shallower, it left a
-- hole in the back wall).
-- Playtest (2026-11-27): the houses' radio on a low cupboard ($64 $65 /
-- $74 $75 over $104 ~$104) took his house radio, drawn for his own room:
-- it stood sunk into the back wall.  Face-on like the bedroom radio, on
-- the cupboard as a box at the front of its cells.
local RADIO_CUPBOARD = { id = "radio_cupboard", kind = "front",
  parts = {
    { 11, 0, 12, 0, depth = 1, back = 10 },
    { 9, 1, 13, 1, depth = 1, back = 10 },
    { 7, 2, 12, 2, depth = 1, back = 10 },
    { 5, 3, 10, 3, depth = 1, back = 10 },
    { 1, 4, 13, 4, depth = 9, back = 6 },
    { 0, 5, 15, 15, depth = 9, back = 6 },
    { 0, 16, 15, 23, depth = 14, top = { 16, 16 } },
  },
  tiles = { { 0x64, 0x65 }, { 0x74, 0x75 }, { 0x104, M + 0x104 } } }

local function SHELF_CUPBOARD(id, second, third)
  return { id = id, kind = "cabinet", depth = 32,
    tiles = { { 0x04, 0x05 }, { 0x24, second }, { 0x24, third }, { 0x104, M + 0x104 } } }
end

-- Playtest (2026-11-30, Route 26's house): the potted palm of Kanto's
-- homes, its pot from `pot` ($4c: pot $4c $4d / $5c $5d).  2026-12-01: a
-- palm with fronds (VoxelProps.palm), as the hotels'; it was a striped ball.
local function PALM(id, tiles)
  return { id = id, kind = "palm", z = 22, pot = 11, potRadius = 5, stem = 20, radius = 8,
    art = { 7.5, 7.5, 6 }, stemTexel = { 7, 18 }, tiles = tiles }
end
local function KANTO_PALM(id, pot)
  return PALM(id, { { 0x116, 0x117 }, { 0x126, 0x127 }, { pot, pot + 1 }, { pot + 0x10, pot + 0x11 } })
end
-- Playtest (2026-12-01): the potted tree of Kanto's gates and of the
-- museum's tileset (Celadon University): the same drawing, two cells tall,
-- its pot's last row one tile and its mirror.  It stood as a square box: a
-- round crown on a thin trunk, in a round pot wearing the drawn one.
local function POTTED_TREE(id, tiles)
  return { id = id, kind = "tree", radius = 8, trunk = 12, top = 30, z = 22, pot = 6, potHeight = 11, tilt = 0.7,
    art = { 7.5, 8, 7 }, trunkTexel = { 8, 18 }, trunkHalf = 1, tiles = tiles }
end
local function DECOR_PLANT(id, pot)
  return { id = id, kind = "tree", radius = 8, trunk = 8, top = 24, z = 17, pot = 5, potHeight = 8, tilt = 0.7,
    art = { 7.5, 7.5, 7 }, trunkTexel = { 8, 17 }, trunkHalf = 1,
    tiles = { { 0x10, 0x11 }, { 0x20, 0x21 }, { pot, pot + 1 } } }
end
local function PLANTER(id, left, right)
  return { id = id, kind = "tree", radius = 7.5, trunk = 5, top = 15, pot = 7.5, potHeight = 7, tilt = 0.7,
    art = { 7.5, 4, 4 }, trunkTexel = { 8, 8 }, trunkHalf = 1, tiles = { { left, right }, { 0x17, 0x18 } } }
end
-- A dining chair of Kanto's homes, drawn from its side with its back on
-- `side`: the back, the seat and the two legs stand up as drawn
-- (VoxelProps.frame), eight voxels across.
local function KANTO_CHAIR(id, side, tiles)
  local pieces = side == "left"
    and { { 2, 1, 5, 13 }, { 6, 5, 13, 13 }, { 2, 14, 4, 15 }, { 11, 14, 13, 15 } }
    or { { 10, 1, 13, 13 }, { 2, 5, 9, 13 }, { 11, 14, 13, 15 }, { 2, 14, 4, 15 } }
  return { id = id, kind = "frame", foot = 15, z = { 4, 11 }, pieces = pieces, tiles = tiles }
end

-- A house's stool, drawn from above: its round cushion (pixel rows 3-10),
-- the cushion's dark side (11-13), the feet (14).  The cushion lies 1:1
-- `height` voxels up, its side hanging under it, on four short legs
-- (VoxelProps.table's `legs`) of the feet's dark line.
local function HOUSE_STOOL(id, tiles)
  return { id = id, kind = "table", topStart = 3, topRows = 8, rimRows = 3, chamfer = { 3, 3 }, height = 9,
    drop = 3, pedestal = { 3, 14 }, legs = { 3, 1, 2 }, tiles = tiles }
end

-- The armchair of the gates' lookout floors, drawn from its side with its
-- back on `side`: the back, the seat with its arm and the two legs stand up
-- as drawn (VoxelProps.frame).
local function GATE_CHAIR(id, side, tiles)
  local pieces = side == "left"
    and { { 2, 1, 5, 13 }, { 6, 5, 14, 13 }, { 2, 14, 4, 15 }, { 11, 14, 13, 15 } }
    or { { 10, 1, 13, 13 }, { 1, 5, 9, 13 }, { 11, 14, 13, 15 }, { 2, 14, 4, 15 } }
  return { id = id, kind = "frame", foot = 15, z = { 3, 12 }, pieces = pieces, tiles = tiles }
end

-- gpicart (2026-11-27): the cave mouths in Johto's mountain faces, a big
-- arch in a rock buttress (VoxelProps.cavemouth).  Polished draws them in
-- the face ($4a) under the rock ($3a); Route 32's south mouth and Route
-- 45's have the face's corner ($3b) at the bottom left.  Mouths drawn
-- otherwise (Ruins of Alph, Route 47's tall faces, Cianwood, Cherrygrove
-- Bay) keep Gmarc's.
local function CAVE_MOUTH(id, corner, tilesets)
  return { id = id, kind = "cavemouth", tilesets = tilesets or { "TILESET_JOHTO_MODERN", "TILESET_JOHTO_OVERCAST" },
    tiles = {
      { 0x3a, 0x3a, 0x3a, 0x3a, 0x3a, 0x3a },
      { 0x3a, 0x3a, 0x3a, 0x3a, 0x3a, 0x3a },
      { 0x4a, 0x4a, 0x4e, 0x4f, 0x4a, 0x4a },
      { corner or 0x4a, 0x4a, 0x5e, 0x5f, 0x4a, 0x4a },
    } }
end

-- Playtest (2026-12-03): the Orange Islands draw the same mouth in their own
-- slots ($6d $6e over $7d $7e) in the face ($4a) under the rock ($3a):
-- Shamouti Tunnel's (the corner $3b at the bottom left), Warm Beach's and
-- the coast's island caves stood as a dark slot in a flat wall, the
-- Rattata hiding in Shamouti's half sunk in it.  Johto's arch.  The mouths
-- under grass (Navel Rock, three on Shamouti Coast) keep Gmarc's.
-- Playtest (2026-12-03): not on the islands' roofs, where the rock over the
-- mouth is a terrace the player walks on (voxel/mountain_levels.lua): the
-- buttress stood over it and hid the player.  `notOn` (map ids): the maps
-- a prop is never stamped on (compat/VoxelTreeGround.lua).
local ROOFS = { "FIRE_ISLAND_ROOF", "ICE_ISLAND_ROOF", "LIGHTNING_ISLAND_ROOF" }
-- On the roofs the mouth is the one-cell face's own: stood up as drawn, a
-- box the cell's size (VoxelProps.front), on the floor in front of the face
-- (`foot`).  The face's terrain drew it on two 8 px steps, the mouth twice.
local function ROOF_CAVE_MOUTH(map)
  return { id = "roof_cave_mouth_" .. map:lower(), kind = "front", depth = 16, map = map, foot = "front",
    -- (the drawing's top rows spread over the box's top came out striped:
    -- one rock pixel)
    topTexel = { 2, 0 },
    tiles = { { 0x6d, 0x6e }, { 0x7d, 0x7e } } }
end
-- Playtest (2026-12-07): Silver Cave's mouths ($20 $21 over $30 $31) in
-- faces taller than their drawing (voxel/mountain_levels.lua): the face's
-- terrain drew the mouth's tiles as steps, each with the arch on its top
-- and its front, the mouth stacked two and three times up the wall.  Stood
-- up as drawn, as the Orange roofs' are.
-- The grid takes the face tile east of the mouth ($23): the box's top
-- wears its rock (`src`, laid first: the first voxel placed wins), not a
-- flat patch of one pixel.
local function SILVER_CAVE_MOUTH(map)
  return { id = "silver_cave_mouth_" .. map:lower(), kind = "front", depth = 16, map = map, foot = "front",
    tiles = { { 0x20, 0x21, 0x23 }, { 0x30, 0x31, 0x23 } },
    parts = {
      { 0, 0, 7, 0, src = { 16, 0 }, top = { 0, 15 } },
      { 8, 0, 15, 0, src = { 8, 0 }, top = { 0, 15 } },
      { 0, 0, 15, 15 },
      { 16, 0, 23, 15, top = { 0, 15 } },
    } }
end
-- Room 1's mouth: the rim beside it stands two faces over the corridor, the
-- mouth drawn in one.  The grid takes the rim tile east of it ($23): the
-- arch at the bottom, the rim's rock stacked 16 px over it (`src`: drawn
-- from the rim tile), and the rim's own column the box's full height, its
-- front flush with the mouth's.
local function SILVER_CAVE_MOUTH_TALL(map)
  return { id = "silver_cave_mouth_tall_" .. map:lower(), kind = "front", depth = 16, map = map, foot = "front",
    tiles = { { 0x20, 0x21, 0x23 }, { 0x30, 0x31, 0x23 } },
    parts = {
      { 0, 0, 15, 15 },
      { 0, 0, 7, 15, rise = 16, src = { 16, 0 }, top = { 0, 15 } },
      { 8, 0, 15, 15, rise = 16, src = { 8, 0 }, top = { 0, 15 } },
      { 16, 0, 23, 15 },
      { 16, 0, 23, 15, rise = 16, top = { 0, 15 } },
    } }
end
local function SHAMOUTI_CAVE_MOUTH(id, corner)
  return { id = id, kind = "cavemouth", notOn = ROOFS,
    tiles = {
      { 0x3a, 0x3a, 0x3a, 0x3a, 0x3a, 0x3a },
      { 0x3a, 0x3a, 0x3a, 0x3a, 0x3a, 0x3a },
      { 0x4a, 0x4a, 0x6d, 0x6e, 0x4a, 0x4a },
      { corner or 0x4a, 0x4a, 0x7d, 0x7e, 0x4a, 0x4a },
    } }
end

-- The 2D vs 3D audit (2026-12-01): the woods of the Safari Zone and the
-- National Park.  Both draw one big tree (four tiles each way: $0c-$0f
-- over $1c-$1f, its trunk $2c-$3f) and, for a wood, only its crown again and
-- again, each row of crowns half a tree aside of the one behind, a crown's
-- outer tiles redrawn where the next crown covers them.  Pinned `tree`, a
-- wood stood as one flat slab wearing the leaves and a lone tree as a
-- square box.  A crown is a round canopy as wide as the drawing and two tile
-- rows deep, up where the big tree's is; `left` and `right` are its two
-- halves' tiles (top row, then bottom row).
local function CROWN(id, left, right)
  return { id = id, kind = "tree", radius = 15, radiusZ = 8.5, trunk = 12, top = 34, shell = 0.8, tilt = 0.7,
    lod = true, art = { 15.5, 8, 7 }, trunkTexel = { 16, 14 }, trunkHalf = 2,
    tiles = {
      { left[1], left[2], right[1], right[2] },
      { left[3], left[4], right[3], right[4] },
    } }
end
local function CROWNS(prefix, lefts, rights)
  local out = {}
  for i, l in ipairs(lefts) do
    for j, r in ipairs(rights) do out[#out + 1] = CROWN(("%s_%d%d"):format(prefix, i, j), l, r) end
  end
  return out
end
-- The whole tree: a crown's two halves over the trunk's rows.
local TRUNK = { { 0x2c, 0x2d, 0x2e, 0x2f }, { 0x3c, 0x3d, 0x3e, 0x3f } }
local function WOODS(prefix, lefts, rights, trunk)
  trunk = trunk or TRUNK
  local out = {}
  for i, l in ipairs(lefts) do
    for j, r in ipairs(rights) do
      out[#out + 1] = { id = ("%s_tree_%d%d"):format(prefix, i, j), kind = "tree", radius = 14, trunk = 8,
        shell = 0.84, tilt = 0.7, lod = true, art = { 15.5, 11, 10 }, trunkTexel = { 16, 27 },
        tiles = { { l[1], l[2], r[1], r[2] }, { l[3], l[4], r[3], r[4] }, trunk[1], trunk[2] } }
    end
  end
  for _, c in ipairs(CROWNS(prefix .. "_crown", lefts, rights)) do out[#out + 1] = c end
  return out
end
local SAFARI = WOODS("safari",
  { { 0x0c, 0x0d, 0x1c, 0x1d }, { 0x4c, 0x4d, 0x59, 0x1d } },
  { { 0x0e, 0x0f, 0x1e, 0x1f }, { 0x4e, 0x4f, 0x1e, 0x5a } })
-- (the park's whole tree was Gmarc's own model, a ball with a pale cross on
-- it next to these: the same tree for all)
local PARK = WOODS("park",
  { { 0x0c, 0x0d, 0x1c, 0x1d }, { 0x5a, 0x0d, 0x4f, 0x1d } },
  { { 0x0e, 0x0f, 0x1e, 0x1f }, { 0x0e, 0x5b, 0x1e, 0x56 } })
-- Shamouti's woods (the Noisy Forest) the same way: its tree's crown halves
-- are redrawn where the trees of the next row, half a tree aside, cover them.
local SHAMOUTI_WOODS = WOODS("shamouti",
  { { 0x10c, 0x10d, 0x11c, 0x11d }, { M + 0x11e, 0x10e, M + 0x11f, 0x11d } },
  { { M + 0x10d, 0x10f, M + 0x11d, M + 0x11c }, { 0x13e, 0x11e, M + 0x11d, 0x11f } },
  { { 0x12c, 0x12d, 0x12e, 0x12f }, { 0x13c, 0x13d, M + 0x13d, 0x13f } })
-- (`whole`: with its trunk's rows under it, a wood's front row: the tree
-- stands in line with the rows behind it, its trunk's rows the grass before it)
local function SHAMOUTI_TREE(id, left, right, whole)
  local tiles = { { left, right }, { 0x2e, M + 0x2e } }
  if whole then
    tiles[3], tiles[4] = { 0x3e, M + 0x3e }, { 0x4e, M + 0x4e }
  end
  return { id = id, kind = "tree", radius = 7, trunk = 8, top = 23, tilt = 0.7, z = whole and 10 or nil,
    lod = true, art = { 7.5, 7.5, 6.5 }, trunkTexel = whole and { 7, 25 } or { 7, 15 }, tiles = tiles }
end
-- Valencia Island's palms (the same audit): the big one (four tiles each
-- way, a bulb of a trunk under its fronds) and the thin ones of the rows
-- (two tiles wide, four tall) stood as square boxes wearing the leaves, a
-- row of them as a hedge.  Palms with fronds (VoxelProps.palm), the bulb as
-- the pot.  The bushes ($06 $07 / $16 $17) a low dome, each column wearing its own
-- pixel (as a round `tree` they were striped balls).
local VALENCIA = {
  { id = "valencia_palm_big", kind = "palm", z = 26, pot = 8, potRadius = 7, stem = 22, radius = 15, fronds = 10,
    rise = 9, droop = 16, art = { 15.5, 11, 11 }, stemTexel = { 15, 22 },
    tiles = {
      { 0x0a, 0x0b, 0x0c, 0x0d },
      { 0x1a, 0x1b, M + 0x1b, 0x1d },
      { 0x2a, 0x2b, 0x2c, 0x2d },
      { 0x3a, 0x3b, M + 0x3b, 0x3d },
    } },
  { id = "valencia_palm", kind = "palm", z = 26, pot = 0, potRadius = 1, stem = 22, radius = 8, fronds = 8,
    art = { 7.5, 7.5, 7 }, stemTexel = { 7, 20 },
    tiles = {
      { 0x0e, 0x0f },
      { 0x1e, 0x1f },
      { 0x2e, 0x2f },
      { 0x3e, 0x3f },
    } },
  { id = "valencia_bush", kind = "relief", tiles = { { 0x06, 0x07 }, { 0x16, 0x17 } },
    mask = {
      ".......11.......",
      "....24455442....",
      "...3556666553...",
      "..356777777653..",
      ".25677888877652.",
      ".45778888887754.",
      ".46788999988764.",
      "1567889999887651",
      "1567889999887651",
      ".46788999988764.",
      ".45778888887754.",
      ".25677888877652.",
      "..356777777653..",
      "...3556666553...",
      "....24455442....",
      ".......11.......",
    } },
}

return {
  TILESET_LAB = {
    -- Playtest (2026-12-08): Elm's healing machine ($42-$45 / $52 $53 ~$53
    -- $54 / $46 $00 $00 ~$46 / $55 $56 ~$56 $57) took Gmarc's model of
    -- Crystal's machine: an arch whose lower half lay flat on the floor,
    -- and the balls never came up on it (compat/VoxelHeal.lua).  Face-on
    -- by its drawing's parts: the housing on top, set back and taller than
    -- the wall behind it, the two pillars coming forward to the front, the
    -- dark mouth with its light at the back, and the low tray at the
    -- bottom where the balls are laid.
    { id = "lab_heal_machine", kind = "front",
      parts = {
        { 0, 0, 31, 10, depth = 12, back = 20, top = { 0, 1 } },
        { 0, 11, 6, 31, depth = 30, top = { 11, 11 } },
        { 25, 11, 31, 31, depth = 30, top = { 11, 11 } },
        { 7, 11, 24, 23, depth = 4, back = 20 },
        { 7, 24, 24, 31, depth = 22, top = { 24, 24 } },
      },
      tiles = {
        { 0x42, 0x43, 0x44, 0x45 },
        { 0x52, 0x53, M + 0x53, 0x54 },
        { 0x46, 0x00, 0x00, M + 0x46 },
        { 0x55, 0x56, M + 0x56, 0x57 },
      } },
    -- Playtest (2026-12-08): the bookcases along the back wall ($05 ~$05
    -- over $03 $04 twice over $13 ~$13) took Gmarc's lab bookcase, which
    -- stands in its drawing's top row: the wall's own row, so the wall
    -- stopped where they began (gpicart: "the shelves eat the wall").  Each
    -- stands in the cell in front of the wall, taller than it, and the
    -- wall's row behind it is a stretch of wall as high as the rest
    -- (the same as Celadon Mansion's bookshelves).
    { id = "lab_bookcase", kind = "cabinet", depth = 12, back = 2, height = 24, backFill = { 0, 1, 16 },
      tiles = { { 0x05, M + 0x05 }, { 0x03, 0x04 }, { 0x03, 0x04 }, { 0x13, M + 0x13 } } },
    -- The same bookcase on its plinth ($35 $36 at the bottom: Oak's lab,
    -- Earl's academy).
    { id = "lab_bookcase_plinth", kind = "cabinet", depth = 12, back = 2, height = 24, backFill = { 0, 1, 16 },
      tiles = { { 0x05, M + 0x05 }, { 0x03, 0x04 }, { 0x03, 0x04 }, { 0x35, 0x36 } } },
    -- Playtest (2026-12-08): Oak's green table (the starters' table in
    -- his lab, $07 $2c.. ~$07 / $47 $114.. ~$47 / $17 $3c.. ~$17) had no
    -- model: each tile stood as a box of its own height, steps over a top
    -- that is flat (gpicart: "it should be flat").  A table: the top flat
    -- over the cells the game blocks, its front drawn on the walkable row.
    { id = "oak_table", kind = "desk", standRows = 0, topRows = 2, frontRows = 1, height = 8, frontOut = true,
      tiles = {
        { 0x07, 0x2c, 0x2c, 0x2c, 0x2c, M + 0x07 },
        { 0x47, 0x114, 0x114, 0x114, 0x114, M + 0x47 },
        { 0x17, 0x3c, 0x3c, 0x3c, 0x3c, M + 0x17 },
      } },
    -- Elm's desk: the monitor ($64/$65) stands on the floor row behind
    -- it, the top ($60-$73) runs over that row too, the front is $100-$103.
    { id = "elm_desk", kind = "desk", standRows = 1, topRows = 2, frontRows = 1, height = 8, standDepth = 4,
      floor = { 0x10 },
      tiles = {
        { 0x10, 0x10, 0x64, 0x65 },
        { 0x60, 0x61, 0x62, 0x63 },
        { 0x70, 0x71, 0x72, 0x73 },
        { 0x100, 0x101, 0x102, 0x103 },
      } },
  },
  -- Playtest (2026-11-23): the bedroom's PC and radio (block $69, the
  -- player's and Lyra's bedrooms and the house's room).  Gmarc's models of
  -- them lean on his own bedroom passes, so they are not reused: the PC
  -- ($66 $67 over $76 $77 over $106 $107) stood as a box with its top on
  -- it, and the radio ($64 $65 over $74 $75, on the floor) as two stacked.
  -- Both face-on, shaped by their drawing's parts (gpicart: a flat slab
  -- "still looks square"): the PC a monitor set back on its case, the
  -- radio a body with a thin aerial.  The radio is `late`: the houses'
  -- radio on its table (his, reuse.lua) claims the same four tiles first.
  --
  -- And the pictures on the plain wall (the ROM's framed picture $3a, the
  -- house's posters and pictures $a1-$a5): pinned as wall, each drew its
  -- picture again on the wall's top (gpicart: "I don't like that it
  -- repeats on top").  Now only the wall's front face wears it.
  -- Playtest (2026-12-01, the S.S. Aqua): the cabin's PC ($2d $3d over
  -- $52 $53 over $5c $5d, its top in the back wall's lower row) stood as a
  -- box in the wall's line, sunk into it.  Face-on like the bedroom PC: its
  -- monitor set back on a cabinet that stands at the front of its cells.
  TILESET_LIGHTHOUSE = {
    { id = "ship_pc", kind = "front",
      parts = {
        { 2, 0, 13, 6, depth = 10, back = 4, top = { 1, 1 } },
        { 0, 7, 15, 23, depth = 14 },
        { 0, 0, 15, 6, depth = 10, back = 14, top = { 4, 4 } },
        { 0, 7, 15, 23, depth = 10, back = 14 },
      },
      tiles = {
        { 0x2d, 0x3d },
        { 0x52, 0x53 },
        { 0x5c, 0x5d },
      } },
  },
  TILESET_JOHTO_HOUSE = {
    RADIO_CUPBOARD,
    -- Playtest (2026-12-08, Mr. Pokemon's house): the sideboard against the
    -- back wall ($43 $44 ~$43 / $53 $54 $55 over glass doors $49-$5b or
    -- drawers $46 $47 ~$46 / $56 $57 ~$56; 20 homes, the Day-Care, Bill's)
    -- stood as a column of boxes rising over the wall, the Kanto homes'
    -- sideboard before #868.  The same box: its top seen from above, its
    -- front the rest.
    { id = "house_sideboard_glass", kind = "cabinet", topRows = 2, backFill = { 0, 0 },
      tiles = { { 0x43, 0x44, M + 0x43 }, { 0x53, 0x54, 0x55 }, { 0x49, 0x4a, 0x4b }, { 0x59, 0x5a, 0x5b } } },
    { id = "house_sideboard_drawers", kind = "cabinet", topRows = 2, backFill = { 0, 0 },
      tiles = { { 0x43, 0x44, M + 0x43 }, { 0x53, 0x54, 0x55 }, { 0x46, 0x47, M + 0x46 }, { 0x56, 0x57, M + 0x56 } } },
    -- The same playtest: the potted palm of Johto's homes ($130-$133 over
    -- the pot $4c $4d / $5c $5d; 24 homes) stood as two boxes of leaves
    -- side by side: a palm with fronds, as the Kanto homes' one.
    PALM("house_palm", { { 0x130, 0x131 }, { 0x132, 0x133 }, { 0x4c, 0x4d }, { 0x5c, 0x5d } }),
    -- The same playtest: the PC beside the sideboard ($48 / $58, a gray
    -- tower seen from above) stood as a plain box as wide as its cell: the
    -- tower as drawn, its top (rows 0-7) seen from above, its front the
    -- rest, at the front of the cell.
    { id = "house_tower_pc", kind = "front",
      parts = { { 1, 8, 6, 15, depth = 8, back = 2, top = { 0, 7 } } },
      tiles = { { 0x48 }, { 0x58 } } },
    -- The same playtest: Mr. Pokemon's radio and TV on their counter
    -- ($118-$11b / $128-$12b over the legs $139 $13a $13a $13b) stood as
    -- wall boxes, their top row run on over his table as a rim: face-on,
    -- the radio and the TV on a shelf at the back of a low cabinet.
    { id = "house_radio_counter", kind = "front",
      parts = { { 0, 0, 31, 14, depth = 6, back = 6 }, { 0, 15, 31, 23, depth = 12, top = { 15, 16 } } },
      tiles = { { 0x118, 0x119, 0x11a, 0x11b }, { 0x128, 0x129, 0x12a, 0x12b }, { 0x139, 0x13a, 0x13a, 0x13b } } },
    -- The same playtest: the homes' table ($20 $21 $21 ~$20 / $30 $02 $02
    -- ~$30 / $40 $41 $41 ~$40 / $50 $51 $51 $52; Mr. Pokemon's, Lyra's,
    -- nine more) as Gmarc's medium table wore a raised rim along its back:
    -- its top lies flat, its front edge (rows 24-26) under it, on four legs.
    { id = "house_table", kind = "table", topRows = 24, rimRows = 3, chamfer = { 1, 1 }, height = 12,
      drop = 3, legs = { 2, 2, 3 },
      tiles = {
        { 0x20, 0x21, 0x21, M + 0x20 },
        { 0x30, 0x02, 0x02, M + 0x30 },
        { 0x40, 0x41, 0x41, M + 0x40 },
        { 0x50, 0x51, 0x51, 0x52 },
      } },
    -- Playtest (2026-12-03, Valencia Island's houses): the stools round
    -- the dining tables (the round cushion $6a / $7a, mirrored on the
    -- right; the green one on the rug, $12c $12d / $13c $13d) stood as
    -- square boxes.  The cushion as drawn on four short legs.
    HOUSE_STOOL("house_stool", { { 0x6a, M + 0x6a }, { 0x7a, M + 0x7a } }),
    HOUSE_STOOL("house_stool_green", { { 0x12c, 0x12d }, { 0x13c, 0x13d } }),
    SHELF_CUPBOARD("shelf_cupboard", 0x25, 0x45),
    SHELF_CUPBOARD("shelf_cupboard_b", 0x45, 0x25),
    { id = "bedroom_pc", kind = "front",
      parts = {
        { 2, 0, 13, 13, depth = 10, back = 4 },
        { 0, 14, 15, 23, depth = 14 },
      },
      tiles = {
        { 0x66, 0x67 },
        { 0x76, 0x77 },
        { 0x106, 0x107 },
      } },
    -- Review of the 3D suspects (2026-11-25): the dresser of Polished's
    -- houses ($62 $63 / $72 $73 / $102 ~$102, under the back wall; Elm's
    -- house, the Day-Care, the Name Rater, the flower shop...) was pinned
    -- desk and stood as a tall plain box, its drawers lost on a beige
    -- block.  Face-on like the bedroom PC: the drawing as drawn, a slab at
    -- the front of the cell the game blocks.
    { id = "house_dresser", kind = "front", depth = 12,
      tiles = {
        { 0x62, 0x63 },
        { 0x72, 0x73 },
        { 0x102, M + 0x102 },
      } },
    -- The potted plant of the houses ($71/$72: its leaves $135-$138 over
    -- the pot $5c $5d), against no wall.  As a planter it stood as a box
    -- of leaves as tall as the people (gpicart, 2026-11-25, the house's
    -- basements: "the plants look bad"): a round bush on its pot, as the
    -- Centers' plant.
    { id = "house_plant", kind = "tree", tilt = 0.7, radius = 6, trunk = 5, z = 12, trunkHalf = 3,
      art = { 7.5, 7.5, 6 }, trunkTexel = { 8, 19 },
      tiles = {
        { 0x135, 0x136 },
        { 0x137, 0x138 },
        { 0x5c, 0x5d },
      } },
    { id = "bedroom_radio", kind = "front", late = true,
      parts = {
        { 11, 0, 12, 0, depth = 1, back = 10 },
        { 9, 1, 13, 1, depth = 1, back = 10 },
        { 7, 2, 12, 2, depth = 1, back = 10 },
        { 5, 3, 10, 3, depth = 1, back = 10 },
        { 1, 4, 13, 4, depth = 9, back = 6 },
        { 0, 5, 15, 15, depth = 9, back = 6 },
      },
      tiles = {
        { 0x64, 0x65 },
        { 0x74, 0x75 },
      } },
    { id = "wall_picture", kind = "wallpicture",
      tiles = { { 0x02, 0x02, 0x0e, 0x0f }, { 0x12, 0x12, 0x1e, 0x1f } } },
    { id = "wall_poster", kind = "wallpicture",
      tiles = { { 0x02, 0x02, 0x0c, 0x0d }, { 0x12, 0x12, 0x1c, 0x1d } } },
    { id = "wall_pikachu", kind = "wallpicture",
      tiles = { { 0x02, 0x02, 0x6b, 0x7b }, { 0x12, 0x12, 0x103, 0x105 } } },
    { id = "wall_clefairy", kind = "wallpicture",
      tiles = { { 0x02, 0x02, 0x14a, 0x14b }, { 0x12, 0x12, 0x14c, 0x14d } } },
    { id = "wall_marill", kind = "wallpicture",
      tiles = { { 0x02, 0x02, 0x150, 0x151 }, { 0x12, 0x12, 0x154, 0x155 } } },
    -- Playtest (2026-11-25): the house's back door (the cart's block $9d,
    -- the wardrobe's plain panel in the wall beside the plain wall of the
    -- block on its left): its panel set back in its frame, with a knob of
    -- the frame's dark line (pixel 0, 4) on the right.  Its doorway was a
    -- black hole in the wall.
    -- (2026-11-30) By its own named tiles (Tilesets.lua) and the plain
    -- wall of its own block, on its right: matched with the plain wall on
    -- its left, a picture hung there (the champion's photo) left the door
    -- a tall plain box.
    { id = "house_back_door", kind = "door", wallRight = true, inset = 3, frame = 2,
      knob = { 11, 8, 2, 2 }, knobTexel = { 0, 4 },
      tiles = { { "door:1:1", "door:1:2", 0x02, 0x02 }, { "door:2:1", "door:2:2", 0x12, 0x12 } } },
    -- (gpicart: "add them") Polished's own houses hang the framed
    -- picture over a dresser or the kitchen counter too (blocks $36, $49),
    -- with no plain wall beside it: the picture alone, its frame's margin
    -- standing for the wall.  After the ones above, which claim it first
    -- where the plain wall is there.
    { id = "wall_picture_alone", kind = "wallpicture", wallCols = 0,
      tiles = { { 0x0e, 0x0f }, { 0x1e, 0x1f } } },
    { id = "wall_poster_alone", kind = "wallpicture", wallCols = 0,
      tiles = { { 0x0c, 0x0d }, { 0x1c, 0x1d } } },
    -- (The Clefairy picture beside the TV, block $88: its margin is white.)
    { id = "wall_clefairy_alone", kind = "wallpicture", wallCols = 0,
      tiles = { { 0x14a, 0x14b }, { 0x14c, 0x14d } } },
    -- docs/dev/house-life-plan.md, PR 6 (gpicart, 2026-11-26: "fix it in
    -- 3D"): the cart's drawn pieces (HouseArt.lua), by their tiles' names.
    -- The champion's photo on the wall's front only, the plain wall
    -- (its drawing's first column, its top row the wall's) on top; the
    -- trophy case a glass box at the front of its two cells, as tall as
    -- it is drawn, the whole drawing on its front and its frame's dark
    -- line on top.
    { id = "champion_photo", kind = "wallpicture", wallCols = 0, plainCol = 0,
      tiles = {
        { "photo:1:1", "photo:1:2", "photo:1:3", "photo:1:4" },
        { "photo:2:1", "photo:2:2", "photo:2:3", "photo:2:4" },
      } },
    { id = "trophy_case", kind = "cabinet", topRows = 0, topRow = 0, depth = 14, height = 32,
      tiles = {
        { "case:1:1", "case:1:2" },
        { "case:2:1", "case:2:2" },
        { "case:3:1", "case:3:2" },
        { "case:4:1", "case:4:2" },
      } },
  },
  TILESET_POKECENTER = {
    -- The PC on its desk, against the back wall (the healing machine is
    -- his, reuse.lua).
    { id = "center_pc", kind = "front", depth = 10,
      tiles = {
        { 0x16, 0x17 },
        { 0x26, 0x27 },
        { 0x36, M + 0x36 },
      } },
    -- The terminal at the counter's right end ($40 $41 / $50 $110): it
    -- stood as a dark box.
    { id = "center_terminal", kind = "front", depth = 12, palette = 1,
      tiles = {
        { 0x40, 0x41 },
        { 0x50, 0x110 },
      } },
    -- The potted plant in the corner ($0a-$3b, leaves over a pot): it
    -- stood as a box with leaves on its top.
    { id = "center_plant", kind = "tree", tilt = 0.7, radius = 7, trunk = 7, z = 22, trunkHalf = 4,
      art = { 7.5, 7.5, 6 }, trunkTexel = { 8, 25 },
      tiles = {
        { 0x0a, 0x0b },
        { 0x1a, 0x1b },
        { 0x2a, 0x2b },
        { 0x3a, 0x3b },
      } },
    -- The Centers' glass table ($0c-$3f): its top seen from above, the
    -- bottom row its front with a leg at each end.
    { id = "center_table", kind = "desk", standRows = 0, topRows = 3, frontRows = 1, height = 8, legs = 3,
      tiles = {
        { 0x0c, 0x0d, 0x0e, 0x0f },
        { 0x1c, 0x1d, 0x1e, 0x1f },
        { 0x2c, 0x2d, 0x2e, 0x2f },
        { 0x3c, 0x3d, 0x3d, 0x3f },
      } },
  },
  -- Playtest (2026-11-17): Goldenrod's Pokemon Center (Polished's PokeCom
  -- tileset, which Gmarc's profile does not know) stood as plain boxes.
  TILESET_POKECOM_CENTER = {
    -- (The Judge Machine on the right was a desk prop here until
    -- pokecom-tables-plan.md took the machine out: its corner now holds
    -- the room's glass tables, pokecom_table below.)
    -- (The healing machine behind the left counter is his, as in the
    -- other Centers: reuse.lua.  Playtest 2026-11-18: it stood as a flat
    -- front here while the other Centers had his model.)
    -- The first-aid box beside it.
    { id = "pokecom_aid_box", kind = "front", depth = 8,
      tiles = {
        { 0x4e, 0x4f },
        { 0x5e, 0x5f },
      } },
    -- The terminal at the left counter's end and the PC beside it.
    { id = "pokecom_terminal", kind = "front", depth = 12,
      tiles = {
        { 0x100, M + 0x100 },
        { 0x110, 0x111 },
      } },
    { id = "pokecom_pc", kind = "front", depth = 10,
      tiles = {
        { 0x6d, 0x6e },
        { 0x7d, 0x7e },
        { 0x6f, M + 0x6f },
      } },
    -- The trade corner's two machines and the screen between them.
    { id = "pokecom_trade_machine", kind = "front", depth = 12,
      tiles = {
        { 0x40, 0x41 },
        { 0x50, 0x51 },
        { 0x60, 0x61 },
        { 0x70, 0x71 },
      } },
    { id = "pokecom_trade_screen", kind = "front", depth = 8,
      tiles = {
        { 0x42, 0x43 },
        { 0x52, 0x53 },
        { 0x38, 0x39 },
      } },
    -- Playtest (2026-11-18): the glass tables ($10c-$13f, the Centers'
    -- table drawn again, its right leg $48) stood as tall boxes, and the
    -- potted palms along the bottom wall ($06 $07 over $16 $17, $26 $27,
    -- $36 $37: the Centers' plant) as boxes with leaves on their tops.
    -- The table as the Centers' one; each palm as the Centers' plant, in
    -- the three drawings the map uses (the leaves row twice, or the leaves
    -- straight on the pot).
    { id = "pokecom_table", kind = "desk", standRows = 0, topRows = 3, frontRows = 1, height = 8, legs = 3,
      tiles = {
        { 0x10c, 0x10d, 0x10e, 0x10f },
        { 0x11c, 0x11d, 0x11e, 0x11f },
        { 0x12c, 0x12d, 0x12e, 0x12f },
        { 0x13c, 0x13d, 0x13d, 0x48 },
      } },
    { id = "pokecom_palm", kind = "tree", tilt = 0.7, radius = 7, trunk = 7, z = 22, trunkHalf = 4,
      art = { 7.5, 7.5, 6 }, trunkTexel = { 8, 25 },
      tiles = {
        { 0x06, 0x07 },
        { 0x16, 0x17 },
        { 0x26, 0x27 },
        { 0x36, 0x37 },
      } },
    { id = "pokecom_palm_bushy", kind = "tree", tilt = 0.7, radius = 7, trunk = 7, z = 22, trunkHalf = 4,
      art = { 7.5, 7.5, 6 }, trunkTexel = { 8, 28 },
      tiles = {
        { 0x06, 0x07 },
        { 0x16, 0x17 },
        { 0x16, 0x17 },
        { 0x36, 0x37 },
      } },
    { id = "pokecom_palm_short", kind = "tree", tilt = 0.7, radius = 6, trunk = 4, z = 8, trunkHalf = 4,
      art = { 7.5, 4, 3.5 }, trunkTexel = { 8, 12 },
      tiles = {
        { 0x06, 0x07 },
        { 0x36, 0x37 },
      } },
    -- Playtest (2026-11-18): the PokeCom Center's office upstairs
    -- (GOLDENROD_POKECOM_CENTER_OFFICE).  Its palms are a third drawing,
    -- the leaves once over the pot ($06 $07 / $16 $17 / $36 $37), and
    -- stood as tall pillars with leaves on their tops.
    { id = "pokecom_palm_mid", kind = "tree", tilt = 0.7, radius = 7, trunk = 6, z = 15, trunkHalf = 4,
      art = { 7.5, 7.5, 6 }, trunkTexel = { 8, 20 },
      tiles = {
        { 0x06, 0x07 },
        { 0x16, 0x17 },
        { 0x36, 0x37 },
      } },
    -- The office's computer desks stood as tall boxes.  Each is pushed
    -- against a partition (pinned counter, pokecom_center.lua): the
    -- monitor's top ($49 $4a, or $5a $4a at the partition's left end) is
    -- drawn on the partition's face row with its stripe ($34), the monitor's
    -- foot and the keyboard on the desk's top ($28-$2b), its front
    -- ($38-$3b) on the cell where the admin sits.  The desk stands on the
    -- blocked cells only, the monitor up from its back edge, the
    -- partition's stripe a counter-high box behind it.
    { id = "pokecom_computer_desk", kind = "desk", standRows = 1, topRows = 1, frontRows = 1, height = 8,
      standDepth = 5, floor = { 0x34 }, frontOut = true, backFill = 8,
      tiles = {
        { 0x49, 0x4a, 0x34, 0x34 },
        { 0x28, 0x29, 0x2a, 0x2b },
        { 0x38, 0x39, 0x3a, 0x3b },
      } },
    { id = "pokecom_computer_desk_end", kind = "desk", standRows = 1, topRows = 1, frontRows = 1, height = 8,
      standDepth = 5, floor = { 0x34 }, frontOut = true, backFill = 8,
      tiles = {
        { 0x5a, 0x4a, 0x34, 0x34 },
        { 0x28, 0x29, 0x2a, 0x2b },
        { 0x38, 0x39, 0x3a, 0x3b },
      } },
  },
  -- Playtest (2026-11-18): the Battle Tower's and Battle Factory's lobbies
  -- (runtime/voxel/battle_tower_inside.lua, battle_factory.lua): the
  -- terminal at each left counter's end, the first-aid box beside the
  -- healing machine, the Tower's two kiosks at the hall's mouth.
  TILESET_BATTLE_TOWER_INSIDE = {
    -- (and the potted palms in the lobby's corners, as the Centers' plant)
    { id = "tower_palm", kind = "tree", tilt = 0.7, radius = 7, trunk = 7, z = 22, trunkHalf = 4,
      art = { 7.5, 7.5, 6 }, trunkTexel = { 8, 25 },
      tiles = {
        { 0x28, 0x29 },
        { 0x38, 0x39 },
        { 0x48, 0x49 },
        { 0x58, 0x59 },
      } },
    { id = "tower_terminal", kind = "front", depth = 12,
      tiles = {
        { 0x26, M + 0x26 },
        { 0x36, 0x37 },
        { 0x46, 0x47 },
        { 0x56, 0x57 },
      } },
    { id = "tower_aid_box", kind = "front", depth = 8,
      tiles = {
        { 0x44, 0x45 },
        { 0x54, 0x55 },
      } },
    { id = "tower_kiosk", kind = "front", depth = 10,
      tiles = {
        { 0x2a, 0x2b },
        { 0x3a, 0x3b },
        { 0x4a, 0x4b },
        { 0x5a, M + 0x5a },
      } },
    -- (gpicart 2026-12-07: the lobby's purple cushions, two to a bench,
    -- lay flat on the floor; Trial Isle's lobby and the annex's are this
    -- one.)  A low pad, its top 1:1 and its front edge as drawn; it can be
    -- walked on in 2D, so `support` lifts whoever stands on it onto its top.
    { id = "tower_cushion", kind = "table", topStart = 0, topRows = 12, rimRows = 3, chamfer = { 2, 2 },
      height = 6, drop = 4, back = 1, pedestal = { 8, 13 }, support = 6, tiles = { { 0x0a, 0x0b }, { 0x1a, 0x1b } } },
    { id = "tower_kiosk_low", kind = "front", depth = 10,
      tiles = {
        { 0x69, 0x5b },
        { 0x3e, 0x3f },
        { 0x5a, M + 0x5a },
      } },
  },
  TILESET_BATTLE_FACTORY = {
    { id = "factory_palm", kind = "tree", tilt = 0.7, radius = 7, trunk = 7, z = 22, trunkHalf = 4,
      art = { 7.5, 7.5, 6 }, trunkTexel = { 8, 25 },
      tiles = {
        { 0x0e, 0x0f },
        { 0x1e, 0x1f },
        { 0x2e, 0x2f },
        { 0x3e, 0x3f },
      } },
    { id = "factory_terminal", kind = "front", depth = 12,
      tiles = {
        { 0x1a, M + 0x1a },
        { 0x2a, 0x2b },
        { 0x3a, 0x3b },
        { 0x4a, 0x4b },
      } },
    { id = "factory_aid_box", kind = "front", depth = 8,
      tiles = {
        { 0x32, 0x33 },
        { 0x42, 0x43 },
      } },
  },
  -- Playtest (2026-11-18): the hotels' potted palms ($0e $0f / $1e $1f over
  -- the pot, drawn two ways) stood as boxes with the leaves on their sides,
  -- the restaurant's and lobby's tables ($4c-$5f, a checked cloth) as tall
  -- boxes: the Centers' plant and a low table with legs.
  -- Playtest (2026-12-01): as the Centers' plant the palms were striped
  -- balls: a pot, a stem and drooping fronds (VoxelProps.palm).
  TILESET_HOTEL = {
    -- 2D vs 3D audit round 3 (2026-12-01): the corridors' room doors ($0c
    -- and its mirror over $1c $1d; $1c $0d once) lay flat, holes in the
    -- back wall.  A door set back in the wall.
    { id = "hotel_room_door", kind = "door", wallCols = 2, inset = 2, frame = 2,
      tiles = { { 0x05, 0x05, 0x0c, M + 0x0c }, { 0x15, 0x15, 0x1c, 0x1d } } },
    { id = "hotel_room_door_b", kind = "door", wallCols = 2, inset = 2, frame = 2,
      tiles = { { 0x05, 0x05, 0x0c, M + 0x0c }, { 0x15, 0x15, 0x1c, 0x0d } } },
    { id = "hotel_palm", kind = "palm", z = 22, pot = 11, potRadius = 5, stem = 20, radius = 8,
      art = { 7.5, 7.5, 6 }, stemTexel = { 7, 18 },
      tiles = {
        { 0x0e, 0x0f },
        { 0x1e, 0x1f },
        { 0x2c, 0x2d },
        { 0x3c, 0x3d },
      } },
    { id = "hotel_palm_dark", kind = "palm", z = 22, pot = 11, potRadius = 5, stem = 20, radius = 8,
      art = { 7.5, 7.5, 6 }, stemTexel = { 7, 18 },
      tiles = {
        { 0x0e, 0x0f },
        { 0x1e, 0x1f },
        { 0x2e, 0x2f },
        { 0x3e, 0x3f },
      } },
    -- (Shamouti's lobby draws one corner palm with its top-right leaves
    -- the top-left ones again)
    { id = "hotel_palm_corner", kind = "palm", z = 22, pot = 11, potRadius = 5, stem = 20, radius = 8,
      art = { 7.5, 7.5, 6 }, stemTexel = { 7, 18 },
      tiles = {
        { 0x0e, 0x0e },
        { 0x1e, 0x1f },
        { 0x2e, 0x2f },
        { 0x3e, 0x3f },
      } },
    { id = "hotel_table", kind = "desk", standRows = 0, topRows = 3, frontRows = 1, height = 10, legs = 3,
      tiles = {
        { 0x4c, 0x4d, M + 0x4d, M + 0x4c },
        { 0x5c, 0x5d, M + 0x5d, M + 0x5c },
        { 0x4e, 0x4f, M + 0x4f, M + 0x4e },
        { 0x5e, 0x5f, 0x5f, M + 0x5e },
      } },
  },
  -- Playtest (2026-11-18): the cafes' round tables (Olivine's, Celadon's),
  -- a checked cloth over an octagonal top ($7c-$7e / $10c-$10e, a plate
  -- in the middle or none), its front edge ($110-$112) and the pedestal's
  -- foot in its shadow ($113-$116): they stood as tall boxes with the
  -- drawing stacked on their faces.  ($7d is the bar's top too, in another
  -- palette: the tables take their own copy.)  The floor under them is
  -- the drawing's shadow in the floor's border (the mod laid the stool's
  -- tile there).
  TILESET_GAME_CORNER = {
    -- (and the arcade cabinets along the back wall, two tiles wide: their
    -- top row seen from above, the front under it; they stood as towers
    -- five blocks tall)
    { id = "corner_cabinet", kind = "cabinet", topRows = 1,
      tiles = { { 0x22, 0x23 }, { 0x32, M + 0x32 }, { 0x42, 0x43 }, { 0x52, 0x53 } } },
    { id = "corner_cabinet_b", kind = "cabinet", topRows = 1,
      tiles = { { 0x20, 0x21 }, { 0x30, 0x31 }, { 0x40, 0x41 }, { 0x50, 0x50 } } },
    { id = "corner_cabinet_c", kind = "cabinet", topRows = 1,
      tiles = { { 0x44, 0x45 }, { 0x54, 0x55 }, { 0x64, M + 0x64 } } },
    -- 2D vs 3D audit round 3 (2026-12-01): the prize room's shelves, four
    -- tiles square: the prizes on top seen from above (two rows), the
    -- cabinet's front under them.  Each tile stood as a box and the volume
    -- pass raised them into towers three blocks tall.  (Playtest
    -- 2026-12-02: as a cabinet its two top rows lay back as a slanted lid;
    -- the drawing is the shelf seen face-on, prizes on its shelves, so it
    -- stands face-on against the wall with a plain cream top.)
    { id = "prize_shelf", kind = "front", depth = 16, topTexel = { 3, 0 },
      tiles = {
        { 0x08, 0x09, 0x0a, 0x0b }, { 0x18, 0x19, 0x1a, 0x1b },
        { 0x28, 0x29, 0x2a, 0x2b }, { 0x38, 0x39, 0x3a, 0x3b },
      } },
    -- (Playtest 2026-12-02: the glass display case against Goldenrod's
    -- back wall, its glass top with two bottles over a grey stand, stood as
    -- blue wall towers three and four blocks tall.)
    { id = "corner_display_case", kind = "desk", standRows = 0, topRows = 2, frontRows = 1, height = 12, legs = 3,
      tiles = {
        { 0x4a, 0x7d, 0x7d, 0x4b },
        { 0x5a, Y + 0x7d, Y + 0x7d, 0x5b },
        { 0x68, 0x69, 0x6a, 0x6b },
      } },
    { id = "cafe_table_plate", kind = "table", topRows = 21, rimRows = 3, chamfer = { 7, 4 }, height = 12,
      drop = 3, pedestal = { 15, 25 }, back = 7, shadow = { 3, 29 }, palette = 2,
      tiles = {
        { 0x7c, 0x7a, 0x7b, 0x7e },
        { 0x10c, 0x10a, 0x10b, 0x10e },
        { 0x110, 0x111, 0x111, 0x112 },
        { 0x113, 0x114, 0x115, 0x116 },
      } },
    { id = "cafe_table", kind = "table", topRows = 21, rimRows = 3, chamfer = { 7, 4 }, height = 12,
      drop = 3, pedestal = { 15, 25 }, back = 7, shadow = { 3, 29 }, palette = 2,
      tiles = {
        { 0x7c, 0x7d, 0x7d, 0x7e },
        { 0x10c, 0x10d, 0x10d, 0x10e },
        { 0x110, 0x111, 0x111, 0x112 },
        { 0x113, 0x114, 0x115, 0x116 },
      } },
  },
  -- Playtest (2026-11-17): the Marts' and the Department Stores' furniture
  -- stood as tall boxes with the drawing smeared over every face.  Each is
  -- drawn top row first, then its front: a box at the front of its two
  -- cells.
  TILESET_MART = {
    -- The shelves of goods.
    { id = "mart_shelf", kind = "cabinet", depth = 20,
      tiles = {
        { 0x0c, M + 0x0c },
        { 0x50, 0x51 },
        { 0x50, 0x51 },
        { 0x5e, 0x5f },
      } },
    -- The glass cases.
    { id = "mart_glass_case", kind = "cabinet", depth = 20,
      tiles = {
        { 0x0c, M + 0x0c },
        { 0x56, 0x57 },
        { 0x58, 0x59 },
        { 0x5a, 0x5b },
      } },
    -- A shelf and the Poke Ball stand beside it.
    { id = "mart_ball_shelf", kind = "cabinet", depth = 20,
      tiles = {
        { 0x40, 0x41, 0x42, M + 0x2a },
        { 0x50, 0x51, 0x52, 0x45 },
        { 0x43, 0x44, 0x5c, 0x5d },
        { 0x53, 0x54, 0x1f, 0x55 },
      } },
    -- The front of the Department Stores' 5F counter, a glass case under
    -- the counter's last row: it stood as a wall.
    { id = "mart_counter_case", kind = "cabinet", topRows = 2, depth = 28, height = 16,
      tiles = {
        { 0x3e, M + 0x3e, 0x3a, 0x3a, 0x3a, 0x3a, 0x3e, M + 0x3e },
        { 0x0c, M + 0x0c, 0x0c, M + 0x0c, 0x0c, M + 0x0c, 0x0c, M + 0x0c },
        { 0x0e, 0x0f, 0x0e, 0x0f, 0x0e, 0x0f, 0x0e, 0x0f },
        { 0x1c, 0x1d, 0x1c, 0x1d, 0x1c, 0x1d, 0x1c, 0x1d },
      } },
    -- Goldenrod's rooftop planters: low boxes, the plants on top.
    { id = "mart_roof_planter", kind = "cabinet", depth = 12, height = 12,
      tiles = {
        { 0x63, 0x64, 0x65, 0x66 },
        { 0x73, 0x74, 0x74, 0x75 },
      } },
    -- The rooftop floors' vending machines.
    { id = "mart_vending", kind = "cabinet", depth = 20,
      tiles = {
        { 0x0c, M + 0x0c },
        { 0x4c, 0x4d },
        { 0x4c, 0x4d },
        { 0x4e, M + 0x4e },
      } },
  },
  TILESET_JOHTO_TRADITIONAL = {
    GREAT_TREE,
    CHERRY_TREE,
    BIG_BOULDER,
    CAVE_MOUTH("cave_mouth"),
    CAVE_MOUTH("cave_mouth_corner", 0x3b),
    -- Playtest (2026-11-17): half a round tree, where a gate or a building
    -- cuts the 2x2 tree in two (beside Ecruteak's torii, Bellchime Trail,
    -- Violet's outskirts): his tree model wants the whole tree, so the half
    -- stood as a two-block figure of leaves.  A small round crown, after
    -- his models (`late`).
    -- Playtest (2026-12-03, Violet Outskirts): the small crown read as a
    -- flat dark bush beside the full trees, two blocks tall: narrower and
    -- as tall as them.
    { id = "tree_half_left", kind = "tree", tilt = 0.7, late = true, radius = 5, radiusZ = 6, trunk = 6, top = 30,
      art = { 4, 6, 4 }, trunkTexel = { 4, 13 }, tiles = { { 0x1e }, { 0x3e } } },
    { id = "tree_half_right", kind = "tree", tilt = 0.7, late = true, radius = 5, radiusZ = 6, trunk = 6, top = 30,
      art = { 3, 6, 4 }, trunkTexel = { 3, 13 }, tiles = { { 0x1f }, { 0x3f } } },
    -- Playtest (2026-12-03): the bare trees round Violet Outskirts'
    -- cemetery (their only map), drawn from the front: branches ($10b
    -- $10c), trunk rows ($11b $11c) and roots ($12b $12c), two cells or one
    -- tall.  Pinned as a rail they lay as a low slab.  Each stands upright
    -- in its front cell as a `frame`: only the drawn pixels (not the white
    -- ground between the trunks; gaps of up to two pixels inside a trunk
    -- filled), taken from Polished's sheet.
    { id = "dead_tree_tall", kind = "frame", z = { 20, 23 }, pieces = {
        { 9, 0, 9, 0 }, { 12, 0, 14, 0 }, { 7, 1, 8, 1 }, { 10, 1, 11, 1 }, { 15, 1, 15, 1 },
        { 9, 2, 10, 2 }, { 13, 2, 14, 2 }, { 9, 3, 9, 3 }, { 12, 3, 12, 3 }, { 0, 4, 4, 4 }, { 8, 4, 8, 4 },
        { 11, 4, 11, 4 }, { 0, 5, 0, 5 }, { 5, 5, 8, 5 }, { 11, 5, 15, 5 }, { 1, 6, 3, 6 }, { 7, 6, 9, 6 },
        { 15, 6, 15, 6 }, { 1, 7, 1, 7 }, { 4, 7, 5, 7 }, { 8, 7, 8, 7 }, { 10, 7, 14, 7 }, { 6, 8, 7, 8 },
        { 9, 8, 10, 8 }, { 6, 9, 15, 9 }, { 4, 10, 7, 10 }, { 9, 10, 12, 10 }, { 14, 10, 14, 10 },
        { 5, 11, 6, 11 }, { 12, 11, 13, 11 }, { 4, 12, 6, 12 }, { 11, 12, 11, 12 }, { 5, 13, 7, 13 },
        { 9, 13, 10, 13 }, { 6, 14, 7, 14 }, { 9, 14, 10, 14 }, { 6, 15, 10, 15 }, { 6, 16, 7, 16 },
        { 9, 16, 10, 16 }, { 6, 17, 15, 17 }, { 4, 18, 7, 18 }, { 9, 18, 12, 18 }, { 14, 18, 14, 18 },
        { 5, 19, 6, 19 }, { 12, 19, 13, 19 }, { 4, 20, 6, 20 }, { 11, 20, 11, 20 }, { 5, 21, 7, 21 },
        { 9, 21, 10, 21 }, { 6, 22, 7, 22 }, { 9, 22, 10, 22 }, { 6, 23, 10, 23 }, { 5, 24, 10, 24 },
        { 5, 25, 10, 25 }, { 4, 26, 12, 26 }, { 2, 27, 13, 27 }, { 0, 28, 14, 28 }, { 1, 29, 15, 29 },
        { 2, 30, 13, 30 }, { 1, 31, 2, 31 }, { 4, 31, 11, 31 }
      },
      tiles = { { 0x10b, 0x10c }, { 0x11b, 0x11c }, { 0x11b, 0x11c }, { 0x12b, 0x12c } } },
    { id = "dead_tree_short", kind = "frame", z = { 5, 8 }, pieces = {
        { 9, 0, 9, 0 }, { 12, 0, 14, 0 }, { 7, 1, 8, 1 }, { 10, 1, 11, 1 }, { 15, 1, 15, 1 },
        { 9, 2, 10, 2 }, { 13, 2, 14, 2 }, { 9, 3, 9, 3 }, { 12, 3, 12, 3 }, { 0, 4, 4, 4 }, { 8, 4, 8, 4 },
        { 11, 4, 11, 4 }, { 0, 5, 0, 5 }, { 5, 5, 8, 5 }, { 11, 5, 15, 5 }, { 1, 6, 3, 6 }, { 7, 6, 9, 6 },
        { 15, 6, 15, 6 }, { 1, 7, 1, 7 }, { 4, 7, 5, 7 }, { 8, 7, 8, 7 }, { 10, 7, 14, 7 }, { 5, 8, 10, 8 },
        { 5, 9, 10, 9 }, { 4, 10, 12, 10 }, { 2, 11, 13, 11 }, { 0, 12, 14, 12 }, { 1, 13, 15, 13 },
        { 2, 14, 13, 14 }, { 1, 15, 2, 15 }, { 4, 15, 11, 15 }
      },
      tiles = { { 0x10b, 0x10c }, { 0x12b, 0x12c } } },
    FRUIT_TREE,
    APRICORN_TREE,
    FLOWER,
    JOHTO_BOULDER,
    -- gpicart (2026-11-27): the garden pen's PEN III fountain, drawn by
    -- the cart (HouseArt.FOUNTAIN): a round basin 7 voxels high round the
    -- water at 5, the upper bowl on its pedestal and the jet.  `top` and
    -- `bowl` are the drawing's ellipses, `face` its front rows, `paving`
    -- and `jet` the pixels those wear.
    { id = "stone_fountain", kind = "fountain", top = { 15.5, 11, 15, 10.5 }, bowl = { 15.5, 9, 6.5, 3.4 },
      face = 6, rim = 7, water = 5, paving = { 3, 30 }, jet = { 15, 4 },
      tiles = {
        { "fountain:1:1", "fountain:1:2", "fountain:1:3", "fountain:1:4" },
        { "fountain:2:1", "fountain:2:2", "fountain:2:3", "fountain:2:4" },
        { "fountain:3:1", "fountain:3:2", "fountain:3:3", "fountain:3:4" },
        { "fountain:4:1", "fountain:4:2", "fountain:4:3", "fountain:4:4" },
      } },
    -- Playtest (2026-11-27, "the fences look doubled"): a grey fence along
    -- a row is two tile rows, its caps ($08) over its posts ($18), and
    -- each stood as a fence of its own, two fences back to back.  One
    -- slab 16 voxels high (as the fence down a column, $09) and 6 deep in
    -- the middle of the cell, its face the whole drawing, its top the caps.
    -- Playtest (2026-11-27): the other Johto tilesets draw the same fence.
    { id = "fence_row", kind = "front", tiles = { { 0x08 }, { 0x18 } },
      tilesets = { "TILESET_JOHTO_MODERN", "TILESET_JOHTO_OVERCAST", "TILESET_BATTLE_TOWER_OUTSIDE" },
      parts = { { 0, 0, 7, 15, depth = 6, back = 5, top = { 0, 3 } } } },
    { id = "rock_spring", kind = "relief",
      tiles = { { 0x124, 0x125, 0x126, 0x127 }, { 0x134, 0x135, M + 0x135, 0x137 }, { 0x49, 0x35, 0x35, 0x4b }, { 0x14, 0x35, 0x35, 0x14 } },
      mask = {
      "dfdfdfddfffffffdddffffffdfffgfgd",
      "gdgdfdfdffddddfgggfdddffddfffgfg",
      "fgdfdfddfdgdffggggfdfddfddffgfff",
      "fffdfddddggdfggfgfffdfdffdgfffff",
      "gfffdddfdggfgffgfffdfdfddddffffg",
      "ffffddffggggdffffffddfdfdfddffff",
      "fffddffgfggffddffdddfdfdfffddfff",
      "ddddgdgffffdddfddddfdfdffdfddddd",
      "ddbeebdeaaaaaaaaaaaaaaaaddbdbddd",
      "dbbeededaaaaaaaaaaaaaaaadbdbdbbd",
      "dbeeeebdaaaaaaaaaaaaaaaadbbdbdbd",
      "bbdeeddbaaaaaaaaaaaaaaaabbdbdbdb",
      "bbdddbbbaaa9999999999aaabdbdbdbb",
      "bbddbdddaa888888888888aadbdbdbdb",
      "ebbbddbea77777777777777adbbdbdbb",
      "bddedddba66666666666666abbdbdbdb",
      "68889896555555555555555568686866",
      "66888989444444444444444496968686",
      "55778777333333333333333378575755",
      "75877777222222222222222277757557",
      "64666667111111111111111176664646",
      "66466666111111111111111166664466",
      "55533555111111111111111155533555",
      "55555333111111111111111133355556",
      "11111111111111111111111111111111",
      "11111111111111111111111111111111",
      "11111111111111111111111111111111",
      "11111111111111111111111111111111",
      "11111111111111111111111111111111",
      "11111111111111111111111111111111",
      "11111111111111111111111111111111",
      "11111111111111111111111111111111"
 } },
  },
  TILESET_JOHTO_OVERCAST = { FRUIT_TREE, APRICORN_TREE, JOHTO_BOULDER, SNOW_BOULDER,
    -- Playtest (2026-12-07): the Charcoal Kiln's two sacks by its door
    -- (Azalea only) stood half as his model, half as boxes: a round lump
    -- each, like the boulders, on the path's ground.
    { id = "charcoal_sack", kind = "tree", radius = 6.5, trunk = 0, top = 15, art = { 7.5, 8, 6 },
      trunkTexel = { 7, 14 }, trunkHalf = 1, ground = 0x04, tiles = { { 0x10a, 0x10b }, { 0x11a, 0x11b } } } },
  -- Playtest (2026-11-23): the benches on Olivine's and Goldenrod
  -- Harbor's boardwalks lay flat.  Polished draws a backless bench from
  -- above: a slatted seat (pixel rows 0-13, outline included) over a strip
  -- of skirt and two pairs of legs (rows 14-15, legs at x 5-10 and 37-42).
  -- A low seat on those legs; people drawn on it sit at its height
  -- (compat/VoxelSeats.lua).
  TILESET_JOHTO_MODERN = { FRUIT_TREE, JOHTO_BOULDER,
    -- The full-game 2D vs 3D audit, round 2 (2026-12-01): Goldenrod
    -- Harbor's market stalls: the awning's yellow stripes are tile $1b,
    -- pinned `roof` for the city's big flat roofs, so they stood as pegs
    -- twice as tall as the rest of the awning.  One striped canopy.
    { id = "harbor_awning", kind = "cabinet", topRows = 2, depth = 24, height = 24,
      tiles = {
        { 0x126, 0x127, 0x128, 0x127, 0x128, 0x127, 0x128, 0x129 },
        { 0x136, 0x137, 0x1b, 0x137, 0x1b, 0x137, 0x1b, 0x139 },
        { 0x146, 0x147, 0x148, 0x147, 0x148, 0x147, 0x148, 0x149 },
      } },
    { id = "boardwalk_bench", kind = "desk", standRows = 0, topPixels = 14, frontPixels = 2, height = 7,
      legSpans = { { 5, 10 }, { 37, 42 } },
      tiles = {
        { 0x15b, 0x15c, 0x15c, 0x15c, 0x15c, M + 0x15b },
        { 0x16b, 0x16c, 0x16d, 0x16d, 0x16e, 0x16f },
      } },
  },
  TILESET_KANTO = { FRUIT_TREE, KANTO_FLOWER,
    -- Playtest (2026-12-03): Kanto draws its cave mouths as Johto does
    -- (Cinnabar's volcano, Mt. Moon, Rock Tunnel, Cerulean Cave): on
    -- Cinnabar's terraces the mouth's tiles stood as a pillar of rock.
    CAVE_MOUTH("kanto_cave_mouth", nil, {}),
    CAVE_MOUTH("kanto_cave_mouth_corner", 0x3b, {}),
    -- Playtest (2026-11-27, the doubled fences): Kanto's fence is a row of
    -- round bollards, each its dome ($08) over its body ($18), and each
    -- tile stood as a fence of its own, two rows of posts.  One round post
    -- 14 voxels high in the middle of the cell, its dome seen from above.
    { id = "kanto_bollard", kind = "column", radius = 3, top = 14, cap = 6, z = 7,
      tiles = { { 0x08 }, { 0x18 } }, tilesets = { "TILESET_INDIGO_PLATEAU" } },
    -- Playtest (2026-12-02): Cerulean's and Celadon's fountain, which the
    -- cart redraws (TownArt.lua: a basin of water, an upper bowl, a jet,
    -- all moving).  It stood as two flat discs; a round stone basin with
    -- its water, a pedestal to the upper bowl and the jet over it.
    { id = "kanto_fountain", kind = "tiered", radius = 10, rim = 5, water = 3, bowl = 4.6, bowlY = 9, jet = 6,
      art = { pool = { 11.5, 8.6, 8.5, 2.0, 3 }, rimTop = { 11.5, 8.0, 10.6, 3.6 }, face = { 14, 13, 13, 12 },
        bowlPool = { 11.5, 4.0, 4.0, 0.4 }, bowlRim = { 11.5, 4.2, 5.6, 1.6 },
        pedestal = { 12, 9 }, under = { 12, 5 }, spout = { 11, 1 } },
      tiles = { { "kfountain:1:1", "kfountain:1:2", "kfountain:1:3" },
        { "kfountain:2:1", "kfountain:2:2", "kfountain:2:3" } } },
    -- Playtest (2026-12-02, "the benches are squashed"): the park benches
    -- beside it (Cerulean's), drawn from above, lay flat on the ground.  A
    -- seat on four legs, its slats on top, its front edge round the front.
    { id = "kanto_bench", kind = "desk", standRows = 0, topPixels = 12, frontPixels = 2, height = 7,
      legSpans = { { 3, 7 }, { 24, 28 } },
      tiles = { { 0x150, 0x151, 0x151, 0x152 }, { 0x153, 0x154, 0x154, 0x155 } } },
  },
  -- 2D vs 3D audit (2026-12-01): Cycling Road's street lamps (Route 17,
  -- this tileset), each drawn over one of the bollards lining the road: two
  -- tiles wide, four tall, the lamp's arm reaching over the road.  They
  -- stood as boxes wearing pieces of lamp and bollard.  The bollard stands
  -- as the others do and the lamp over it as drawn: arm and head, pole, the
  -- red base in front.
  TILESET_INDIGO_PLATEAU = { FRUIT_TREE,
    { id = "road_lamp_right", kind = "frame", foot = 31, z = { 27, 29 },
      pieces = { { 0, 0, 12, 8 }, { 10, 9, 13, 16 }, { 8, 17, 15, 31 } },
      posts = { { x = 7.5, z = 15.5, radius = 7, top = 12, art = { 0, 8 }, half = "left" } },
      tiles = { { 0x110, 0x111 }, { 0x60, 0x141 }, { 0x70, 0x121 }, { 0x136, M + 0x130 } } },
    { id = "road_lamp_left", kind = "frame", foot = 31, z = { 27, 29 },
      pieces = { { 3, 0, 15, 8 }, { 2, 9, 5, 16 }, { 0, 17, 7, 31 } },
      posts = { { x = 7.5, z = 15.5, radius = 7, top = 12, art = { 0, 8 }, half = "right" } },
      tiles = { { 0x100, 0x101 }, { 0x140, 0x61 }, { 0x120, 0x71 }, { 0x130, 0x136 } } },
  },
  -- Playtest (2026-11-18): Ilex Forest's shrine (Celebi's) stood as a tall
  -- box with its roof stacked up the faces.  Polished draws it on 4 x 4
  -- tiles, a pointed roof ($114-$137) over a short front between two posts
  -- ($126 ~$126), grass at the bottom corners; the front is on the walkable
  -- row the player reads it from, so the shrine stands a row back.
  TILESET_FOREST = {
    PINK_TREE,
    { id = "ilex_shrine", kind = "shrine", roofRows = 3, back = 8, body = { 8, 23 }, bodyDepth = 12,
      narrow = 4, wide = 12, rise = 10,
      tiles = {
        { 0x114, 0x115, 0x116, 0x117 },
        { 0x124, 0x125, M + 0x125, 0x127 },
        { 0x134, 0x135, 0x136, 0x137 },
        { 0x02, 0x126, M + 0x126, 0x02 },
      } },
  },
  TILESET_SHAMOUTI_ISLAND = {
    fruitTree("shamouti_fruit_tree", { { 0x102, 0x122 }, { 0x112, 0x132 } }),
    ROOF_CAVE_MOUTH(ROOFS[1]), ROOF_CAVE_MOUTH(ROOFS[2]), ROOF_CAVE_MOUTH(ROOFS[3]),
    SHAMOUTI_CAVE_MOUTH("shamouti_cave_mouth"),
    SHAMOUTI_CAVE_MOUTH("shamouti_cave_mouth_corner", 0x3b),
    -- 2D vs 3D audit (2026-12-01): the islands' small round tree ($1e over
    -- $2e, each with its mirror; $1f where it covers the trunk of the tree
    -- behind, $5e $5f on a wood's back row; the trunk's rows $3e $4e lie
    -- flat).  It wore Kanto's tree by reuse: a pale ball with green blots,
    -- its trunk's rows a second, black ball in front of every wood, a wood's
    -- back row a slab.
    SHAMOUTI_TREE("shamouti_tree_whole", 0x1e, M + 0x1e, true),
    SHAMOUTI_TREE("shamouti_tree_row_whole", 0x1f, M + 0x1f, true),
    SHAMOUTI_TREE("shamouti_tree_back_whole", 0x5e, 0x5f, true),
    SHAMOUTI_TREE("shamouti_tree", 0x1e, M + 0x1e),
    SHAMOUTI_TREE("shamouti_tree_row", 0x1f, M + 0x1f),
    SHAMOUTI_TREE("shamouti_tree_back", 0x5e, 0x5f),
    -- 2D vs 3D audit (2026-12-01): the Noisy Forest's small pines stood as
    -- flat slabs wearing the drawing.
    { id = "shamouti_pine", kind = "tree", radius = 7, trunk = 2, top = 20, tilt = 0.7,
      art = { 7.5, 7, 6 }, trunkTexel = { 8, 14 },
      tiles = { { 0x1c, 0x1d }, { 0x2c, 0x2d } } },
    -- (the sea rocks lining Beautiful Beach's channels stood as square
    -- boxes with the water drawn on their sides: a low rock on the water)
    { id = "shamouti_sea_rock", kind = "relief", tiles = { { 0x69, 0x6a }, { 0x79, 0x7a } },
      mask = {
        "........222.....",
        ".......23332....",
        "........2332....",
        ".........234222.",
        "........2345332.",
        ".......23455432.",
        ".22222234765432.",
        ".2333334565432..",
        ".23444456765432.",
        "..2345566665432.",
        ".23455555555432.",
        ".23444444444432.",
        "..233333333332..",
        "...22222222222..",
        "................",
        "................",
      } },
    -- (the fallen logs stood as boxes two blocks tall wearing the drawing)
    { id = "shamouti_log", kind = "relief", tiles = { { 0x4c, 0x4d }, { 0x5c, 0x5d } },
      mask = {
        "..2332..........",
        ".23455555432....",
        "234555555432....",
        "234555555432....",
        "23455555432.....",
        "23455555432.....",
        "2345555555432...",
        "23455555555432..",
        ".23455555555432.",
        "..2345555555432.",
        "...234555555432.",
        "....2345555432..",
        ".....234555432..",
        "......23455432..",
        ".......234432...",
        "................",
      } },
    -- gpicart (2026-11-19): the Fire Island battlefield's stone pillars and
    -- the little shrine between them stood as square boxes with the drawing
    -- on their faces.  A round pillar, its top seen from above.  The shrine
    -- (gpicart, 2026-12-03: it read as a flat smear): the 4 x 4 drawing cut
    -- where it is drawn, 22 pixel rows of roof over the box's front and its
    -- step, a box 14 voxels tall under a gabled roof (VoxelProps.gableShrine),
    -- standing on its three top rows: the row of its step is walkable.
    { id = "stone_pillar", kind = "column", radius = 7, top = 28, cap = 10,
      tiles = {
        { 0x107, 0x108 },
        { 0x117, 0x118 },
        { 0x109, 0x10a },
        { 0x119, 0x11a },
      } },
    { id = "island_shrine", kind = "gableshrine", roofPx = 22, back = 8, eave = 0, body = { 8, 23 }, ground = 0x27,
      bodyDepth = 14, bodyHeight = 14, narrow = 2, wide = 12, taper = 6, rise = 12,
      tiles = {
        { 0x103, 0x104, 0x105, 0x106 },
        { 0x113, 0x114, 0x115, 0x116 },
        { 0x123, 0x124, M + 0x124, 0x126 },
        { 0x27, 0x125, M + 0x125, 0x27 },
      } },
    SHAMOUTI_WOODS[1], SHAMOUTI_WOODS[2], SHAMOUTI_WOODS[3], SHAMOUTI_WOODS[4],
    SHAMOUTI_WOODS[5], SHAMOUTI_WOODS[6], SHAMOUTI_WOODS[7], SHAMOUTI_WOODS[8],
  },
  -- Audit (2026-11-17): Faraway Island's jungle stood as flat boxes.  Its
  -- canopy is drawn in 2x2 pieces, a crown over leaves ($27 ~$27 / $16 $17)
  -- or over a darker crown ($26 ~$26 / $36 ~$36): a round crown each, on a
  -- tall trunk, so the woods close up into one canopy.
  TILESET_SAFARI_ZONE = SAFARI,
  TILESET_PARK = PARK,
  TILESET_VALENCIA_ISLAND = VALENCIA,
  TILESET_FARAWAY_ISLAND = {
    { id = "jungle_crown", kind = "tree", radius = 8, trunk = 12, tilt = 0.7, art = { 7.5, 7.5, 7 },
      trunkTexel = { 8, 14 },
      tiles = {
        { 0x27, 0x1027 },
        { 0x16, 0x17 },
      } },
    { id = "jungle_crown_dark", kind = "tree", radius = 8, trunk = 12, tilt = 0.7, art = { 7.5, 7.5, 7 },
      trunkTexel = { 8, 14 },
      tiles = {
        { 0x26, 0x1026 },
        { 0x36, 0x1036 },
      } },
  -- 2D vs 3D audit (2026-12-01): the wood's back row is drawn with a
    -- lighter crown ($06 $07 over $16 $17) and the front row over the
    -- water's edge with another foot ($37): flat slabs among the trees.
    { id = "jungle_crown_back", kind = "tree", radius = 8, trunk = 12, tilt = 0.7, art = { 7.5, 7.5, 7 },
      trunkTexel = { 8, 14 },
      tiles = {
        { 0x06, 0x07 },
        { 0x16, 0x17 },
      } },
    { id = "jungle_crown_dark_edge", kind = "tree", radius = 8, trunk = 12, tilt = 0.7, art = { 7.5, 7.5, 7 },
      trunkTexel = { 8, 14 },
      tiles = {
        { 0x26, 0x1026 },
        { 0x37, 0x1037 },
      } },
  },
  -- Playtest (2026-11-18): Kanto's tables wider than four tiles stood as
  -- one tall block (his tables are four wide; the four-wide ones are his,
  -- reuse.lua).  Their top seen from above, the last row its front with a
  -- leg at each end, like the Centers' glass table.
  TILESET_KANTO_HOUSE = {
    RADIO_CUPBOARD,
    SHELF_CUPBOARD("shelf_cupboard", 0x25, 0x6f),
    -- Playtest (2026-12-02, Celadon Mansion's rooftop house): the Kanto
    -- homes' furniture against the back wall that no model claimed.  The
    -- TV ($60 $61 over $70 $71 / $100 $101, 30 homes) stood as a dark
    -- console with its top row a box over it; the sideboards ($43 $44
    -- ~$43 / $53 $54 ~$53 over glass doors $49-$5b or drawers $46-$58,
    -- 18 homes) were a column of boxes rising over the wall; the open
    -- shelf beside the TV ($62 $63 / $72 $73 / $102 $103, 22 homes) the
    -- same.  Each a box, its top seen from above, its front the rest.
    { id = "kanto_tv", kind = "cabinet", depth = 12,
      tiles = { { 0x60, 0x61 }, { 0x70, 0x71 }, { 0x100, 0x101 } } },
    { id = "kanto_open_shelf", kind = "cabinet", depth = 20,
      tiles = { { 0x62, 0x63 }, { 0x72, 0x73 }, { 0x102, 0x103 } } },
    { id = "kanto_sideboard_glass", kind = "cabinet", topRows = 2, backFill = { 0, 0 },
      tiles = { { 0x43, 0x44, M + 0x43 }, { 0x53, 0x54, M + 0x53 }, { 0x49, 0x4a, 0x4b }, { 0x59, 0x5a, 0x5b } } },
    { id = "kanto_sideboard_drawers", kind = "cabinet", topRows = 2, backFill = { 0, 0 },
      tiles = { { 0x43, 0x44, M + 0x43 }, { 0x53, 0x54, M + 0x53 }, { 0x46, 0x47, 0x48 }, { 0x56, 0x57, 0x58 } } },
    -- Celadon's chief's two display cabinets ($04 $05 over $0d ~$0d /
    -- $1d ~$1d / $14e $14f): each stood twice, one on the other.
    { id = "kanto_display_cabinet", kind = "cabinet", depth = 20,
      tiles = { { 0x04, 0x05 }, { 0x0d, M + 0x0d }, { 0x1d, M + 0x1d }, { 0x14e, 0x14f } } },
    -- The flower planters ($68 $69 over $105 ~$105: Mr. Fuji's house, the
    -- Fan Clubs, the Soul House) stood as 16 px boxes, against the back
    -- wall stacked over it: a low box.
    { id = "kanto_planter", kind = "cabinet", height = 8,
      tiles = { { 0x68, 0x69 }, { 0x105, M + 0x105 } } },
    -- Playtest (2026-11-30, Route 26's house): the kitchen of Kanto's
    -- homes.  The fridge ($06 ~$06 over $16 $17 / $26 $27 / $36 $37) was
    -- an unpinned run the mod stacked into a box with its drawing smeared
    -- backwards; it stands now as the bookcases beside it do, its top row
    -- seen from above, as deep as its two cells.
    { id = "kanto_fridge", kind = "cabinet", depth = 32,
      tiles = { { 0x06, M + 0x06 }, { 0x16, 0x17 }, { 0x26, 0x27 }, { 0x36, 0x37 } } },
    -- The counter with the sink and the stove ($18-$1b / $28-$2b /
    -- $38-$3b), pinned counter, wore its two top rows twice (two sinks,
    -- four burners): its top seen from above once, the doors its front.
    { id = "kanto_counter", kind = "cabinet", topRows = 2, depth = 24, height = 12,
      tiles = {
        { 0x18, 0x19, 0x1a, 0x1b },
        { 0x28, 0x29, 0x2a, 0x2b },
        { 0x38, 0x39, 0x3a, 0x3b },
      } },
    -- The potted palm in the corners ($116 $117 / $126 $127 over the pot
    -- $4c $4d / $5c $5d, or $4e $4f / $5e $5f on a checked floor; both
    -- cells blocked) stood as a box of leaves two cells tall: a round
    -- crown on its pot, as the facility's plant.
    KANTO_PALM("kanto_palm", 0x4c),
    KANTO_PALM("kanto_palm_checked", 0x4e),
    -- The dining chairs round the tables lay flat on the rug.  Each is
    -- drawn seen from its side, its back towards the wall of the room
    -- (blue $10a $10b / $11a $11b and mirrored, pink $12a / $12c, green
    -- $10e / $12e, the plain wood $6a / $6c): they stand up as drawn.
    KANTO_CHAIR("kanto_chair_blue_l", "left", { { 0x10a, 0x10b }, { 0x11a, 0x11b } }),
    KANTO_CHAIR("kanto_chair_blue_r", "right", { { M + 0x10b, M + 0x10a }, { M + 0x11b, M + 0x11a } }),
    KANTO_CHAIR("kanto_chair_pink_l", "left", { { 0x12a, 0x12b }, { 0x13a, 0x13b } }),
    KANTO_CHAIR("kanto_chair_pink_r", "right", { { 0x12c, 0x12d }, { 0x13c, 0x13d } }),
    KANTO_CHAIR("kanto_chair_green_l", "left", { { 0x10e, 0x10f }, { 0x11e, 0x11f } }),
    KANTO_CHAIR("kanto_chair_green_r", "right", { { 0x12e, 0x12f }, { 0x13e, 0x13f } }),
    KANTO_CHAIR("kanto_chair_wood_l", "left", { { 0x6a, 0x6b }, { 0x7a, 0x7b } }),
    KANTO_CHAIR("kanto_chair_wood_r", "right", { { 0x6c, 0x6d }, { 0x7c, 0x7d } }),
    -- Playtest (2026-11-27): the Kanto houses' PC ($66 $67 / $76 $77 /
    -- $106 $107, Bill's) took his bedroom computer, aligned to his own
    -- desk: it stood sunk into the back wall.  Johto's bedroom PC above.
    { id = "kanto_pc", kind = "front",
      parts = {
        { 2, 0, 13, 13, depth = 10, back = 4 },
        { 0, 14, 15, 23, depth = 14 },
      },
      tiles = {
        { 0x66, 0x67 },
        { 0x76, 0x77 },
        { 0x106, 0x107 },
      } },
    -- Celadon's chief's house: eight wide.
    { id = "kanto_table_8", kind = "desk", standRows = 0, topRows = 3, frontRows = 1, height = 8, legs = 3,
      tiles = {
        { 0x20, 0x21, 0x21, 0x21, 0x21, 0x21, 0x21, M + 0x20 },
        { 0x30, 0x7e, 0x7e, 0x7e, 0x7e, 0x7e, 0x7e, M + 0x30 },
        { 0x40, 0x41, 0x41, 0x41, 0x41, 0x41, 0x41, M + 0x40 },
        { 0x50, 0x51, 0x51, 0x51, 0x51, 0x51, 0x51, M + 0x50 },
      } },
    -- The Fan Club and the Safari warden's home: six wide, a ball on it.
    { id = "kanto_table_6_ball", kind = "desk", standRows = 0, topRows = 5, frontRows = 1, height = 8, legs = 3,
      tiles = {
        { 0x20, 0x21, 0x21, 0x21, 0x21, M + 0x20 },
        { 0x30, 0x7e, 0x14a, 0x14b, 0x7e, M + 0x30 },
        { 0x30, 0x7e, 0x14c, 0x14d, 0x7e, M + 0x30 },
        { 0x30, 0x7e, 0x7e, 0x7e, 0x7e, M + 0x30 },
        { 0x40, 0x41, 0x41, 0x41, 0x41, M + 0x40 },
        { 0x50, 0x51, 0x51, 0x51, 0x51, M + 0x50 },
      } },
    -- The Trainer Fan Club's long table.
    { id = "kanto_table_12", kind = "desk", standRows = 0, topRows = 5, frontRows = 1, height = 8, legs = 3,
      tiles = {
        { 0x20, 0x21, 0x21, 0x21, 0x21, 0x21, 0x21, 0x21, 0x21, 0x21, 0x21, M + 0x20 },
        { 0x30, 0x7e, 0x7e, 0x7e, 0x7e, 0x7e, 0x7e, 0x7e, 0x7e, 0x7e, 0x7e, M + 0x30 },
        { 0x30, 0x7e, 0x7e, 0x7e, 0x7e, 0x14a, 0x14b, 0x7e, 0x7e, 0x7e, 0x7e, M + 0x30 },
        { 0x30, 0x7e, 0x7e, 0x7e, 0x7e, 0x14c, 0x14d, 0x7e, 0x7e, 0x7e, 0x7e, M + 0x30 },
        { 0x40, 0x41, 0x41, 0x41, 0x41, 0x41, 0x41, 0x41, 0x41, 0x41, 0x41, M + 0x40 },
        { 0x50, 0x51, 0x51, 0x51, 0x51, 0x51, 0x51, 0x51, 0x51, 0x51, 0x51, M + 0x50 },
      } },
    -- The Trainer House: six wide, a trophy at its front.
    { id = "kanto_table_6_trophy", kind = "desk", standRows = 0, topRows = 5, frontRows = 1, height = 8, legs = 3,
      tiles = {
        { 0x20, 0x21, 0x21, 0x21, 0x21, M + 0x20 },
        { 0x30, 0x7e, 0x7e, 0x7e, 0x7e, M + 0x30 },
        { 0x30, 0x7e, 0x7e, 0x7e, 0x7e, M + 0x30 },
        { 0x30, 0x7e, 0x130, 0x131, 0x7e, M + 0x30 },
        { 0x40, 0x41, 0x140, 0x141, 0x41, M + 0x40 },
        { 0x50, 0x51, 0x51, 0x51, 0x51, M + 0x50 },
      } },
  },
  -- Playtest (2026-11-18): the low table of Ecruteak's (and Violet's)
  -- houses ($23 $22 $22 $24 / $33 $32 $32 $34 twice / $25 $51 $51 $26)
  -- stood as one table on another; then Gmarc's low table squeezed its
  -- front edge ("the start of the table is cut").  Its top is the
  -- drawing's first 27 pixel rows, the edge and legs the last 5.
  TILESET_TRADITIONAL_HOUSE = {
    { id = "low_table", kind = "desk", standRows = 0, topPixels = 27, frontPixels = 5, height = 8, legs = 3,
      tiles = {
        { 0x23, 0x22, 0x22, 0x24 },
        { 0x33, 0x32, 0x32, 0x34 },
        { 0x33, 0x32, 0x32, 0x34 },
        { 0x25, 0x51, 0x51, 0x26 },
      } },
    -- Playtest (2026-11-18): the other counters drawn with the low table's
    -- wood stood as boxes as tall as they are deep (the mod stacks an
    -- unpinned run of rows into a wall): Cianwood Pharmacy's U-shaped
    -- counter around the tatami, the Charcoal Kiln's bench, the L at the
    -- left of Kurt's house.  Each is the low table's desk (same top, edge
    -- and legs), cut in rectangles the mod can match: the U is two arms
    -- and the bar between them, the L an arm and the bar's end.  The kiln's
    -- bench goes first: the U's bar and the L's end match inside it.
    { id = "kiln_bench", kind = "desk", standRows = 0, topPixels = 11, frontPixels = 5, height = 8, legs = 3,
      tiles = {
        { 0x23, 0x22, 0x22, 0x22, 0x22, 0x24 },
        { 0x25, 0x51, 0x51, 0x51, 0x51, 0x26 },
      } },
    { id = "pharmacy_counter_left", kind = "desk", standRows = 0, topPixels = 67, frontPixels = 5, height = 8,
      legs = 3,
      tiles = {
        { 0x23, 0x24 },
        { 0x33, 0x34 }, { 0x33, 0x34 }, { 0x33, 0x34 }, { 0x33, 0x34 }, { 0x33, 0x34 }, { 0x33, 0x34 },
        { 0x33, 0x32 },
        { 0x25, 0x51 },
      } },
    { id = "pharmacy_counter_right", kind = "desk", standRows = 0, topPixels = 67, frontPixels = 5, height = 8,
      legs = 3,
      tiles = {
        { 0x23, 0x24 },
        { 0x33, 0x34 }, { 0x33, 0x34 }, { 0x33, 0x34 }, { 0x33, 0x34 }, { 0x33, 0x34 }, { 0x33, 0x34 },
        { 0x32, 0x34 },
        { 0x51, 0x26 },
      } },
    { id = "pharmacy_counter_bar", kind = "desk", standRows = 0, topPixels = 11, frontPixels = 5, height = 8,
      legs = 3,
      tiles = {
        { 0x22, 0x22, 0x22, 0x22 },
        { 0x51, 0x51, 0x51, 0x51 },
      } },
    { id = "kurt_counter_arm", kind = "desk", standRows = 0, topPixels = 27, frontPixels = 5, height = 8, legs = 3,
      tiles = {
        { 0x23, 0x22 },
        { 0x33, 0x05 },
        { 0x33, 0x34 },
        { 0x25, 0x26 },
      } },
    { id = "kurt_counter_end", kind = "desk", standRows = 0, topPixels = 11, frontPixels = 5, height = 8, legs = 3,
      tiles = {
        { 0x22, 0x24 },
        { 0x51, 0x26 },
      } },
  },
  -- Playtest (2026-11-17): the torii at Ecruteak's shrine path and at the
  -- shrine's own gate stood as two boxes with the beams lying on the
  -- ground.  Polished draws it the same in both tilesets: the beams over
  -- two tile rows ($180-$184 / $190-$193), the posts ($13c / $12d) beside
  -- the path, their feet ($13d), the beam's ends on the columns either
  -- side.  The posts stand in the middle of their (blocked) cells, the
  -- beams on top of them: frame pieces in the drawing's pixels, the posts'
  -- feet on pixel row 38.  `tilesets`: the other tilesets that draw it with
  -- the same tiles (VoxelShapes.props adds it to them).
  TILESET_ECRUTEAK_SHRINE = {
    { id = "torii", kind = "frame", foot = 38, z = { 21, 26 }, tilesets = { "TILESET_JOHTO_TRADITIONAL" },
      pieces = {
        { 1, 6, 6, 38 }, { 41, 6, 46, 38 },  -- the posts
        { 0, 3, 47, 4 }, { 0, 6, 47, 6 },    -- the top beam
        { 1, 7, 46, 14 },                    -- the tie beam and its plaque
      },
      tiles = {
        { 0x181, 0x182, 0x183, 0x183, M + 0x182, M + 0x181 },
        { 0x191, 0x192, 0x193, 0x193, M + 0x192, 0x184 },
        { 0x13c, 0x195, 0x195, 0x195, 0x195, 0x13c },
        { 0x12d, 0x195, 0x195, 0x195, 0x195, 0x12d },
        { 0x13d, 0x196, 0x196, 0x196, 0x196, 0x13d },
      } },
    -- Playtest (2026-11-18): Ecruteak's south entrance has the same torii
    -- over the grass ($02 between the posts, $61 at their feet), not over
    -- the stone path, and its posts are drawn over the people (`priority`):
    -- it still lay flat on the ground.
    { id = "torii_grass", kind = "frame", foot = 38, z = { 21, 26 }, tilesets = { "TILESET_JOHTO_TRADITIONAL" },
      priority = { 0x13c, 0x12d }, ground = 0x002,
      pieces = {
        { 1, 6, 6, 38 }, { 41, 6, 46, 38 },  -- the posts
        { 0, 3, 47, 4 }, { 0, 6, 47, 6 },    -- the top beam
        { 1, 7, 46, 14 },                    -- the tie beam and its plaque
      },
      tiles = {
        { 0x181, 0x182, 0x183, 0x183, M + 0x182, M + 0x181 },
        { 0x191, 0x192, 0x193, 0x193, M + 0x192, 0x184 },
        { 0x13c, 0x002, 0x002, 0x002, 0x002, 0x13c },
        { 0x12d, 0x002, 0x002, 0x002, 0x002, 0x12d },
        { 0x13d, 0x061, 0x061, 0x061, 0x061, 0x13d },
      } },
    { id = "torii_end_left", kind = "frame", foot = 38, z = { 21, 26 }, tilesets = { "TILESET_JOHTO_TRADITIONAL" },
      pieces = { { 1, 3, 7, 4 }, { 2, 6, 7, 6 } },
      tiles = { { 0x180 }, { 0x190 } } },
    { id = "torii_end_right", kind = "frame", foot = 38, z = { 21, 26 }, tilesets = { "TILESET_JOHTO_TRADITIONAL" },
      pieces = { { 0, 3, 6, 4 }, { 0, 6, 5, 6 } },
      tiles = { { M + 0x180 }, { M + 0x190 } } },
    -- Playtest (2026-11-17): the cherry trees beside the shrine stood as
    -- pink boxes (the prop was only on Johto's tileset).
    CHERRY_TREE,
  },
  -- gpicart (2026-11-25): Goldenrod's Radio Tower (Polished's tower,
  -- drawn over Crystal's sheet, so Gmarc's Crystal models claim its tiles).
  TILESET_RADIO_TOWER = {
    -- The potted plants along the back wall: three bushes stacked over a
    -- pot ($46 $47 / $48 $49 on the wall's two rows, $44 $45 / $4a $4b on
    -- the blocked cell below).  His model stood the bushes on the wall
    -- cell, in the wall, with a hole in the wall round them, and the pot
    -- alone was a grey box in front of them.  One tall plant on each pot's
    -- cell, the plain wall beside the row going on behind them (the rows
    -- the maps draw: 1, 3 plants with the wall on their left, 2, 4 with it
    -- on their right; a row with no plain wall beside it, at Lavender's
    -- tower, keeps the hole behind its plants).
    PLANTS(3, "left"), PLANTS(4, "right"), PLANTS(2, "right"), PLANTS(1, "left"),
    { id = "radio_plant", kind = "tree", tilt = 0.7, radius = 7, trunk = 6, top = 30, z = 23.5, trunkHalf = 4,
      art = { 7.5, 11, 7.5 }, trunkTexel = { 8, 28 },
      tiles = {
        { 0x46, 0x47 },
        { 0x48, 0x49 },
        { 0x44, 0x45 },
        { 0x4a, 0x4b },
      } },
    -- The stools ($2c $2d / $3c $3d: a round cushion on a short post):
    -- tall red barrels.  A round cushion on its post, as the tables.
    { id = "radio_stool", kind = "table", topStart = 2, topRows = 8, rimRows = 1, chamfer = { 3, 3 }, height = 8,
      drop = 2, pedestal = { 7, 12 }, back = 4,
      tiles = {
        { 0x2c, 0x2d },
        { 0x3c, 0x3d },
      } },
    -- The round white tables between two stools ($6f / $50, mirrored on
    -- the right): a tall box with the drawing on its faces.  A round top
    -- on one pedestal, as the cafes' tables.
    { id = "radio_round_table", kind = "table", topRows = 7, rimRows = 1, chamfer = { 3, 3 }, height = 11,
      drop = 2, pedestal = { 7, 11 }, back = 4,
      tiles = {
        { 0x6f, M + 0x6f },
        { 0x50, M + 0x50 },
      } },
    -- The signs on the back wall ($03 $04 / $13 $14, the floors'
    -- directories): the sign stood up out of the wall's top like a screen
    -- sunk into it.  Hung on the wall's face.
    { id = "radio_wall_sign", kind = "wallpicture",
      tiles = { { 0x11, 0x11, 0x03, 0x04 }, { 0x10, 0x10, 0x13, 0x14 } } },
    { id = "radio_wall_sign_right", kind = "wallpicture", wallCols = 0, plainCol = 0,
      tiles = { { 0x03, 0x04 }, { 0x13, 0x14 } } },
    -- 1F: the cash register in the reception counter's middle ($56 $57 /
    -- $58 $59 on the counter's cell, its foot $4c $4d on the top half of
    -- the cell behind): his model stood it on the floor behind the counter,
    -- its top just over the counter's, as if sunk into it.  A small box on
    -- the counter's top, the counter going on under it.
    { id = "radio_register", kind = "cabinet", topRows = 1, height = 10, depth = 10, lift = 8, back = 11,
      ground = 0x01, base = { rows = 16, top = { 3, 10 }, front = { 0, 11 } },
      tiles = {
        { 0x56, 0x57 },
        { 0x58, 0x59 },
        { 0x4c, 0x4d },
      } },
    -- 2F's studio: the dark console under the window ($22 $23 / $32 $33,
    -- its last row $32 $33 again on the top half of the cell below, where
    -- Buena stands).  His model filled both cells and hid her.  The
    -- console stands on its own cell, its face at that cell's front.
    { id = "radio_studio_console", kind = "front",
      parts = { { 0, 0, 15, 23, depth = 12, back = 8 } },
      tiles = {
        { 0x22, 0x23 },
        { 0x32, 0x33 },
        { 0x32, 0x33 },
      } },
    -- 2F and 5F's studios (gpicart, 2026-11-25): the stools round the desk
    -- ($27 $28 / $37 $38, a grey cushion on a short post) stood as brown
    -- barrels.  A round cushion on its post, as 1F's.
    { id = "radio_studio_stool", kind = "table", topStart = 1, topRows = 7, rimRows = 1, chamfer = { 3, 3 },
      height = 8, drop = 2, pedestal = { 7, 12 }, back = 4,
      tiles = {
        { 0x27, 0x28 },
        { 0x37, 0x38 },
      } },
    -- 2F, 4F and 5F's studio windows ($30 ~$30 on the top of the wall,
    -- the glass $20 $21 down to the sill on $29 $2a): his models stood
    -- them as thin panes at the back of the wall's cells, the floor in
    -- front of them the room's pink tiles where the 2D game draws the
    -- glass.  A glass wall over the back cell, 24 voxels tall (the glass's
    -- rows 1:1), its top the frame's top seen from above, and the studio's
    -- wood in front.  Over the console the glass is one tile row, over the
    -- desk two: the rows they have stack to the same height behind them.
    { id = "radio_studio_window", kind = "front", ground = 0x42,
      parts = { { 0, 8, 15, 31, depth = 16, back = 16, top = { 0, 7 } } },
      tiles = {
        { 0x30, M + 0x30 },
        { 0x20, 0x21 },
        { 0x20, 0x21 },
        { 0x29, 0x2a },
      } },
    -- The speakers either side of the window (one tile wide: the top $41,
    -- the grille $40 $40 down to the top of the cell below): his window
    -- model drew the speaker as a glass cube and his $40 tile model a dark
    -- block a whole cell wide on the floor in front (5F's Zoom Lens sat on
    -- it).  The window as the others, the speaker a box at its foot.
    { id = "radio_studio_speaker", kind = "front", ground = 0x42,
      parts = {
        { 8, 8, 15, 31, depth = 16, back = 24, rise = -8, top = { 0, 7 } },
        { 0, 8, 7, 15, depth = 16, back = 24, rise = -8, top = { 0, 7 } },
        { 0, 24, 7, 39, depth = 8, back = 16, top = { 16, 23 } },
      },
      tiles = {
        { 0x30, M + 0x30 },
        { 0x20, 0x21 },
        { 0x41, 0x21 },
        { 0x40, 0x2a },
        { 0x40, 0x43 },
      } },
    { id = "radio_studio_window_desk", kind = "front",
      parts = {
        { 0, 8, 15, 23, depth = 16, back = 8, rise = 8, top = { 0, 7 } },
        { 0, 16, 15, 23, depth = 16, back = 8 },
      },
      tiles = {
        { 0x30, M + 0x30 },
        { 0x20, 0x21 },
        { 0x20, 0x21 },
      } },
    { id = "radio_studio_window_console", kind = "front",
      parts = {
        { 0, 8, 15, 15, depth = 16, back = 0, rise = 16, top = { 0, 7 } },
        { 0, 8, 15, 15, depth = 16, back = 0, rise = 8 },
        { 0, 8, 15, 15, depth = 16, back = 0 },
      },
      tiles = {
        { 0x30, M + 0x30 },
        { 0x20, 0x21 },
      } },
    -- 3F: the card key reader beside the shutter ($5b over $5c, the right
    -- half of the cells under the wall): drawn flat at the wall's foot.  A
    -- small terminal on its stand against the wall.
    { id = "radio_card_reader", kind = "front",
      parts = { { 0, 0, 7, 10, depth = 5, back = 2 }, { 2, 11, 5, 15, depth = 2, back = 4 } },
      tiles = {
        { 0x5b },
        { 0x5c },
      } },
  },
  TILESET_PORT = {
    -- Playtest (2026-11-18): the buoys that line Olivine's and Vermilion's
    -- piers ($05 $06 / $15 $16) stood as 16 px blocks, a wall of water-
    -- coloured boxes along the dock.  A round float on the water instead,
    -- as tall as the drawing, the sea showing between them.
    { id = "buoy", kind = "tree", radius = 6, trunk = 0, top = 13, art = { 7.5, 7.5, 6 },
      trunkTexel = { 7, 13 }, trunkHalf = 1, ground = 0x14,
      tiles = {
        { 0x05, 0x06 },
        { 0x15, 0x16 },
      } },
    -- gpicart (2026-11-20): the Seagallop ferry berthed at the gates and at
    -- Valencia's port ($100-$13d, drawn from above on the water) stood as
    -- three 16 px boxes stacked on each other.  A low hull with the
    -- drawing on its deck, its last row the side.
    { id = "seagallop_ferry", kind = "desk", standRows = 0, topRows = 4, frontRows = 1, height = 12,
      ground = 0x14,
      tiles = {
        { 0x100, 0x101, 0x102, 0x103, 0x104, 0x105, 0x106, 0x107 },
        { 0x110, 0x111, 0x112, 0x113, 0x114, 0x115, 0x116, 0x117 },
        { 0x120, 0x121, 0x122, 0x123, 0x124, 0x125, 0x126, 0x127 },
        { 0x130, 0x131, 0x132, 0x133, 0x134, 0x135, 0x136, 0x137 },
        { 0x138, 0x139, 0x13a, 0x13a, 0x13a, 0x13b, 0x13c, 0x13d },
      } },
  },
  -- gpicart (2026-11-25): the Mahogany Rocket base's file shelves and
  -- grey machines (B2F, B3F) stand against the wall over two cells the game
  -- blocks: the top ($20 $22), then three rows of front (the shelf's
  -- drawers $47 $48 to its foot, $1b ~$1b on the short ones; the machine's
  -- dials $49 $4a and foot $4b $4c).  Gmarc's facility models stood them on
  -- the back cell only: the front cell showed floor (a white square under
  -- the short shelves) that nobody could walk on.  Boxes drawn top first,
  -- then the front, standing on the front cell at Gmarc's height and depth so
  -- they hide the blocked back cell; the top wears a row of the front, since
  -- the top row is the wall's trim, coloured map by map.
  TILESET_FACILITY = {
    { id = "facility_shelf", kind = "cabinet", depth = 12, topRow = 15,
      tiles = {
        { 0x20, 0x22 },
        { 0x47, 0x48 },
        { 0x47, 0x48 },
        { 0x47, 0x48 },
      } },
    { id = "facility_shelf_short", kind = "cabinet", depth = 12, topRow = 15,
      tiles = {
        { 0x20, 0x22 },
        { 0x47, 0x48 },
        { 0x47, 0x48 },
        { 0x1b, M + 0x1b },
      } },
    -- The potted trees beside them ($0e $0f / $1e $1f / $2e $2f / $3e ~$3e)
    -- too: Gmarc's facility_potted_tree stood in the back cell.
    { id = "facility_plant", kind = "tree", tilt = 0.7, radius = 7, trunk = 10, z = 15.5, trunkHalf = 4,
      art = { 7.5, 10, 8 }, trunkTexel = { 8, 28 },
      tiles = {
        { 0x0e, 0x0f },
        { 0x1e, 0x1f },
        { 0x2e, 0x2f },
        { 0x3e, M + 0x3e },
      } },
    { id = "facility_machine", kind = "cabinet", depth = 12, topRow = 8,
      tiles = {
        { 0x20, 0x22 },
        { 0x49, 0x4a },
        { 0x49, 0x4a },
        { 0x4b, 0x4c },
      } },
  },
  -- gpicart (2026-11-25): the potted plants of the Rocket hideouts, the
  -- Underground's warehouse and Fuchsia's gym ($0e $0f / $1e $1f / $2e $2f,
  -- always from the top of a cell).  The game blocks both cells under the
  -- drawing, but Gmarc's underground_plant stands its pot on the drawing's
  -- middle row, half a cell behind them: in 3D the plant looked a row back
  -- and the floor in front of its pot was a wall nobody could see.  The
  -- Centers' plant, its trunk in the middle of the two blocked cells.
  TILESET_UNDERGROUND = {
    { id = "underground_plant", kind = "tree", tilt = 0.7, radius = 7, trunk = 6, z = 15.5, trunkHalf = 4,
      art = { 7.5, 7.5, 6 }, trunkTexel = { 8, 20 },
      tiles = {
        { 0x0e, 0x0f },
        { 0x1e, 0x1f },
        { 0x2e, 0x2f },
      } },
  },
  -- Playtest (2026-11-25): the Underground switch room's crate walls.  The
  -- shutters' switches ($4c $4d over the crates' front $10, block $37, the
  -- emergency switch too) are on the wall's front row, but the wall stood
  -- as plain crate fronts and the switches were not there at all.  Hung on
  -- the wall's face, the crate front on their left standing for the wall,
  -- as tall as his crate wall (32), the switch on its bottom half, its top
  -- the crates' grey.
  -- The double door at the top of a corridor ($48 $49 / $4a, blocks $22
  -- $3c: the warehouse's door, the Elite Four's doors to the next room)
  -- lay flat on the floor: one leaf per cell, standing up 4 voxels thin
  -- against the wall at the back of its cell, its panel set back in its
  -- frame (the warp cells keep the floor's height, compat/VoxelDoors.lua).
  -- 2D vs 3D audit (2026-12-01): Silph Co.'s potted trees (the gates'
  -- drawing in this tileset's slots) stood as square boxes two cells tall.
  TILESET_CELADON_MANSION = {
    POTTED_TREE("mansion_plant", { { 0x2e, 0x2f }, { 0x3e, 0x3f }, { 0x4e, 0x4f }, { 0x5e, 0x5f } }),
    -- Playtest (2026-12-02): Celadon Mansion 1F's back door (~$21 $21 /
    -- ~$21 $31) took his elevator and lay squashed at the wall's foot: a
    -- door standing in the wall.
    { id = "mansion_back_door", kind = "door", wallCols = 2, inset = 2, frame = 2,
      tiles = { { 0x12, 0x12, M + 0x21, 0x21 }, { 0x12, 0x12, Y + M + 0x21, 0x31 } } },
    -- The bookshelves against the white wall ($03 over $13): the low ones
    -- ($36 $38 over $22 $23 / $32 $33) stood a row short, the floor in
    -- front of them a black hole; his tall one ($36 $38 over $20 ~$20 /
    -- $30 ~$30 / $32 $33) stood in the wall's own row, cutting it (gpicart:
    -- "the bookcase is INSIDE the wall").  Each stands in front of
    -- the wall, taller than it; the tall one's top row, in the wall's line,
    -- is a stretch of wall as high as the others behind it.
    -- Playtest (2026-12-02): the name plate at the east end of the
    -- floors' south partition ($14 $15 under $03 $05): his flat wall
    -- draws each cell's tile on its top and on every band of its face, so
    -- the plate showed three times.  The same wall, the plate once.
    { id = "mansion_name_plate", kind = "flatwall",
      tiles = { { 0x03, 0x03, 0x03, 0x05 }, { 0x13, 0x13, 0x14, 0x15 } } },
    { id = "mansion_bookshelf_tall", kind = "cabinet", depth = 24, height = 32, backFill = { 0, 1, 16 },
      tiles = { { 0x36, 0x38 }, { 0x20, M + 0x20 }, { 0x30, M + 0x30 }, { 0x32, 0x33 } } },
    { id = "mansion_bookshelf_low", kind = "cabinet", depth = 24, height = 24,
      tiles = { { 0x36, 0x38 }, { 0x22, 0x23 }, { 0x32, 0x33 } } },
  },
  -- (and the Home Decor Store's bush in its pot, three tiles tall, its
  -- last row drawn twice: a square box wearing the leaves)
  TILESET_HOME_DECOR_STORE = {
    DECOR_PLANT("decor_plant", 0x30),
    DECOR_PLANT("decor_plant_b", 0x40),
  },
  TILESET_GYM = {
    -- 2D vs 3D audit (2026-12-01): the gyms' planters (a bush or flowers
    -- over a round tub: Azalea's and Goldenrod's mazes) wore the Elite
    -- Four's planter by reuse, a lump with the drawing in stripes over its
    -- top (a watermelon).  A round tub wearing the drawn one, the plant a
    -- dome over it wearing its drawing as the camera sees it.
    PLANTER("gym_bush", 0x07, 0x08),
    PLANTER("gym_flowers", 0x3e, 0x3f),
    { id = "gym_wall_switch", kind = "wallpicture", height = 32, topTexel = { 1, 2 },
      tiles = { { 0x10, 0x10, 0x4c, 0x4d }, { 0x10, 0x10, 0x10, 0x10 } } },
    { id = "gym_double_door", kind = "door", wallCols = 0, inset = 2, frame = 2, depth = 4,
      tiles = { { 0x48, 0x49 }, { 0x4a, M + 0x4a } } },
  },
  -- Playtest (2026-11-30): the League gate's doors to Route 23 ($62 $63 /
  -- $72 $73, twice) in its 32 px back wall (voxel/gate.lua): his fold
  -- repeated the doors' top half above them.  Both leaves stand in the
  -- wall, each set back in its own frame with its handle, the plain wall
  -- on their left (and above them) standing for the wall.
  -- Playtest (2026-12-01, Kanto's route gates): the potted tree beside the
  -- counter ($60 $61 / $70 $71 over the pot $100 $101 / $7b and its
  -- mirror) stood as a
  -- square box two cells tall (POTTED_TREE).
  TILESET_GATE = {
    POTTED_TREE("gate_plant", { { 0x60, 0x61 }, { 0x70, 0x71 }, { 0x100, 0x101 }, { 0x7b, M + 0x7b } }),
    { id = "league_gate_doors", kind = "door", wallCols = 2, inset = 2, frame = 1, height = 32,
      panels = { { 0, 16 }, { 16, 32 } }, topTexel = { 0, 2 },
      knobs = { { 1, 10, 2, 1, texel = { 1, 10 } }, { 17, 10, 2, 1, texel = { 17, 10 } } },
      tiles = { { 0x07, 0x07, 0x62, 0x63, 0x62, 0x63 }, { 0x4c, 0x4c, 0x72, 0x73, 0x72, 0x73 } } },
    -- Playtest (2026-12-03): the lookout floors upstairs in Kanto's gates.
    -- The glass table ($64-$77, $5c $5d $6d $6a over its front $79 $7a $7a
    -- ~$79) stood as a tall blue box with the glass on its top: the glass
    -- top up on its front with a leg at each end.  The armchairs beside it
    -- ($5e $5f / $6e $6f, mirrored on the right) lay flat: they stand as
    -- drawn from the side.  The binoculars against the glass wall ($2f /
    -- $3f / $3e, two side by side) stood as a box wearing the drawing on
    -- its front and again on its top: they stand face-on, a plain top.
    GATE_CHAIR("gate_chair_l", "left", { { 0x5e, 0x5f }, { 0x6e, 0x6f } }),
    GATE_CHAIR("gate_chair_r", "right", { { M + 0x5f, M + 0x5e }, { M + 0x6f, M + 0x6e } }),
    { id = "gate_binoculars", kind = "front", depth = 8, topTexel = { 3, 0 },
      tiles = { { 0x2f, 0x2f }, { 0x3f, 0x3f }, { 0x3e, 0x3e } } },
    { id = "gate_table", kind = "desk", standRows = 0, topRows = 3, frontRows = 1, height = 14, legs = 3,
      tiles = {
        { 0x64, 0x65, 0x66, 0x67 },
        { 0x74, 0x75, 0x76, 0x77 },
        { 0x5c, 0x5d, 0x6d, 0x6a },
        { 0x79, 0x7a, 0x7a, M + 0x79 },
      } },
  },
  TILESET_MUSEUM = {
    POTTED_TREE("museum_plant", { { 0x0c, 0x0d }, { 0x1c, 0x1d }, { 0x0e, 0x0f }, { 0x1e, M + 0x1e } }),
  },
  -- Playtest (2026-12-01, Saffron's train station): Polished draws the
  -- stations' planters as flower beds seen from above ($38 $39 over $58
  -- $59, with $48 $49 once or twice between); they took the round
  -- potted shrub of Crystal's station and stood as striped balls.  A low
  -- box, the bed on its top, its last row the front.  Viridian's gym and
  -- the Fighting Dojo draw the same beds.
  TILESET_MAGNET_TRAIN = {
    -- 2D vs 3D audit (2026-12-01): Celadon Gym's round trees wore their
    -- drawing in stripes over the top.
    { id = "celadon_gym_tree", kind = "tree", radius = 7, trunk = 4, top = 18, tilt = 0.7,
      art = { 7.5, 7, 6.5 }, trunkTexel = { 8, 14 }, tiles = { { 0x4c, 0x4d }, { 0x5c, 0x5d } } },
    { id = "station_bed_tall", kind = "cabinet", topRows = 3, depth = 32, height = 8,
      tiles = { { 0x38, 0x39 }, { 0x48, 0x49 }, { 0x48, 0x49 }, { 0x58, 0x59 } } },
    { id = "station_bed_mid", kind = "cabinet", topRows = 2, depth = 24, height = 8,
      tiles = { { 0x38, 0x39 }, { 0x48, 0x49 }, { 0x58, 0x59 } } },
    { id = "station_bed", kind = "cabinet", topRows = 1, depth = 16, height = 8,
      tiles = { { 0x38, 0x39 }, { 0x58, 0x59 } } },
  },
  -- gpicart (2026-11-19): the cave boulders stood as 16 px cubes with the
  -- drawing on their faces (Quiet Cave, Fire Island).  A rounded rock, a
  -- little lower than wide, like the port's buoys.
  -- The full-game 2D vs 3D audit, round 2 (2026-12-01): Cerulean Cave's
  -- crystals stood as square boxes wearing the gem (a pointed gem), and the
  -- caves' rubble heaps as 16 px boxes (a low heap).
  TILESET_CAVE = {
    SILVER_CAVE_MOUTH_TALL("SILVER_CAVE_ROOM_1"), SILVER_CAVE_MOUTH("SILVER_CAVE_ROOM_2"),
    { id = "cave_crystal", kind = "relief", tiles = { { 0x68, 0x69 }, { 0x78, 0x79 } },
      mask = {
        "........4.......",
        ".......464......",
        "......46864.....",
        ".....468a864....",
        "....468aa864....",
        "444468aceca84444",
        "46668acegeca6664",
        "4688acegigec8864",
        "468acegiigeca864",
        "468acegggeca864.",
        ".468aceeeeca864.",
        ".468acccccca864.",
        "..468aaaaaaa844.",
        ".468888888864...",
        ".4666666666664..",
        "..444444444444..",
      } },
    rubble("cave_rubble"),
    -- Playtest (2026-12-07, Giovanni's cave in Celebi's trip): the radio
    -- on the cave floor ($48 $49 over $58 $59; Union Cave 1F has it too)
    -- stood as two boxes stacked, taller than Giovanni.  Face-on like the
    -- bedroom radio: the handle a thin bar over a low body.
    { id = "cave_radio", kind = "front",
      parts = {
        { 9, 1, 13, 2, depth = 1, back = 10 },
        { 5, 3, 11, 4, depth = 1, back = 10 },
        { 1, 5, 14, 5, depth = 9, back = 6 },
        { 0, 6, 15, 15, depth = 9, back = 6 },
      },
      tiles = {
        { 0x48, 0x49 },
        { 0x58, 0x59 },
      } },
  },
  TILESET_QUIET_CAVE = {
    { id = "cave_boulder", kind = "tree", radius = 7, trunk = 0, top = 12, art = { 7.5, 7.5, 6 },
      trunkTexel = { 7, 13 }, trunkHalf = 1, ground = 0x01,
      tiles = {
        { 0x0e, 0x0f },
        { 0x1e, 0x1f },
      } },
  },
  -- Playtest (2026-12-02): Rock Tunnel's boulders and rubble stood as
  -- cubes.  Polished's tunnel sheet draws them as the cave's do.
  TILESET_TUNNEL = {
    { id = "tunnel_boulder", kind = "tree", radius = 7, trunk = 0, top = 12, tilt = 0.7, art = { 7.5, 7.5, 6.5 },
      trunkTexel = { 7, 13 }, trunkHalf = 1, ground = 0x10,
      tiles = {
        { 0x0e, 0x0f },
        { 0x1e, 0x1f },
      } },
    rubble("tunnel_rubble"),
    -- Playtest (2026-12-07): Magnet Tunnel's machines lay flat on the floor.
    -- The console: its top (a disc) seen from above, its front under it;
    -- the row of shadow in front of it stays floor.  The drill: drawn
    -- face-on, its top one row.
    { id = "tunnel_console", kind = "cabinet", topRows = 2, depth = 28,
      tiles = {
        { 0x62, 0x63, 0x64, 0x65 },
        { 0x72, 0x73, 0x74, 0x75 },
        { 0x69, 0x6a, 0x6b, 0x6c },
        { 0x7c, 0x7b, 0x5f, 0x7c },
      } },
    { id = "tunnel_drill", kind = "cabinet", topRows = 1, depth = 20,
      tiles = {
        { 0x102, 0x105, 0x106, 0x10c },
        { 0x112, 0x115, 0x116, M + 0x112 },
        { 0x109, 0x10a, 0x10b, M + 0x109 },
        { 0x119, 0x11a, 0x11b, 0x11c },
      } },
  },
  -- The tileset audit (2026-12-02): the Pokemon Mansion's fallen stones
  -- stood as cubes: a low heap, like the caves' rubble.
  -- Playtest (2026-12-07, the Cinnabar Lab in Celebi's trip): the lab's
  -- doors ($0d $0d over $0e $0f, beside the room's sign $19 $19 over the
  -- wall's face $0c $0c) lay flat in the 32 px walls (voxel/pokemon_mansion.lua),
  -- a dark gap over them.  A door standing in the wall: its panel set back
  -- in its frame with its knob, the sign's wall beside it, the wall's
  -- stripes over both up to the walls' height.  The corridor's three have
  -- the sign on their left, the side room's on its right.
  TILESET_POKEMON_MANSION = {
    rubble("mansion_rubble", { { 0x43, 0x44 }, { 0x53, 0x54 } }),
    rubble("mansion_rubble_b", { { 0x45, 0x46 }, { 0x55, 0x56 } }),
    { id = "lab_door", kind = "door", wallCols = 2, inset = 2, frame = 1, height = 32,
      knob = { 11, 10, 2, 2 }, knobTexel = { 11, 10 }, topTexel = { 0, 8 },
      tiles = { { 0x19, 0x19, 0x0d, 0x0d }, { 0x0c, 0x0c, 0x0e, 0x0f } } },
    { id = "lab_door_b", kind = "door", wallRight = true, inset = 2, frame = 1, height = 32,
      knob = { 11, 10, 2, 2 }, knobTexel = { 11, 10 }, topTexel = { 16, 8 },
      tiles = { { 0x0d, 0x0d, 0x19, 0x19 }, { 0x0e, 0x0f, 0x0c, 0x0c } } },
  },
  -- Playtest (2026-12-07): the Embedded Tower's fallen stones (Steven's
  -- ruins off Route 47; Bell Tower's floors have them too) stood as 16 px
  -- cubes.  The heap ($60 $61 over $70 $71) a rounded pile, the four
  -- stones ($62 $63 over $72 $73) four low domes on the floor.  The masks
  -- follow the drawing: highest where the art is furthest from its edge.
  TILESET_SPROUT_TOWER = {
    { id = "tower_rubble", kind = "relief", tiles = { { 0x60, 0x61 }, { 0x70, 0x71 } },
      mask = {
        ".....35653......",
        "....34575433....",
        ".3334567655433..",
        ".3555678776553..",
        "345677888777543.",
        "5567788998876543",
        "5567899999887655",
        "3457789aa9987655",
        ".356789aa9877543",
        "345778999987653.",
        "5567898888877543",
        "3457787777887655",
        ".356777667776543",
        ".34556555566543.",
        "..334543345543..",
        "....353..3553...",
      } },
    { id = "tower_stones", kind = "relief", tiles = { { 0x62, 0x63 }, { 0x72, 0x73 } },
      mask = {
        "...11111.11111..",
        ".11133311133311.",
        "113344311344431.",
        "134444311344311.",
        "1345431113431311",
        "1344431.11343431",
        "1133311..1343311",
        ".11111...113111.",
        ".113311..11111..",
        "113443111133311.",
        "134443113344431.",
        "134331134443311.",
        "13311111333111..",
        "1111...11111....",
        "................",
        "................",
      } },
  },
  -- The same in Seafoam Islands: the ice boulders.
  TILESET_ICE_PATH = {
    { id = "ice_boulder", kind = "tree", radius = 7, trunk = 0, top = 12, art = { 7.5, 7.5, 6 },
      trunkTexel = { 7, 13 }, trunkHalf = 1, ground = 0x3c,
      tiles = {
        { 0x48, 0x49 },
        { 0x58, 0x59 },
      } },
    -- gpicart (2026-11-20): Ice Island's ice rocks stood as cubes too.
    { id = "ice_island_rock", kind = "tree", radius = 7, trunk = 0, top = 12, art = { 7.5, 7.5, 6 },
      trunkTexel = { 7, 13 }, trunkHalf = 1, ground = 0x3c,
      tiles = {
        { 0x22, 0x23 },
        { 0x32, 0x33 },
      } },
  },
}
