-- The floor under a stamped model at a cliff's foot
-- (cart/runtime/compat/VoxelTreeGround.lua): the mod's vote counts the
-- cliff top as a flat tile, so a tree row with the cliff north and grass
-- south took the rock; the ground's tile wins instead.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local T = dofile("cart/runtime/compat/VoxelTreeGround.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local function keyOf(tx, ty) return (ty + 64) * 4096 + (tx + 64) end
local ROCK, GRASS, WATER = 0x11, 0x01, 0x20
local cliff = { class = "gleaming_johto_cliff", flat = true, h = 16 }
local grass = { class = "ground", flat = true, h = 0 }
local water = { class = "water", flat = true, h = -2 }
local tree = { class = "building", flat = false, h = 0 }
local function baseClass(s) return s.class end

-- A 2x4 model at 10,4: rows 0-3 cliff, 4-7 the model, 8 `south`.
local function scene(south, southTile, sides)
  local S = { shapeAt = {}, tileAt = {}, ground = {}, skip = {} }
  for x = 8, 13 do
    for y = 2, 3 do S.shapeAt[keyOf(x, y)] = cliff; S.tileAt[keyOf(x, y)] = ROCK end
    S.shapeAt[keyOf(x, 8)] = south; S.tileAt[keyOf(x, 8)] = southTile
    for y = 4, 7 do
      local side = sides or tree
      S.shapeAt[keyOf(x, y)] = side; S.tileAt[keyOf(x, y)] = 3
    end
  end
  for x = 10, 11 do
    for y = 4, 7 do S.shapeAt[keyOf(x, y)] = tree; S.skip[keyOf(x, y)] = true; S.ground[keyOf(x, y)] = ROCK end
  end
  return S
end

local S = scene(grass, GRASS)
T.fix(S, { id = "ROUTE_44" }, 10, 4, 2, 4, nil, baseClass)
eq(S.ground[keyOf(10, 4)], GRASS, "cliff north, grass south: the tree's floor is grass")
eq(S.ground[keyOf(11, 7)], GRASS, "every claimed cell")

S = scene(water, WATER)
T.fix(S, { id = "X" }, 10, 4, 2, 4, nil, baseClass)
eq(S.ground[keyOf(10, 4)], ROCK, "water is not a floor: the mod's answer stays")

S = scene(cliff, ROCK)
T.fix(S, { id = "X" }, 10, 4, 2, 4, nil, baseClass)
eq(S.ground[keyOf(10, 4)], ROCK, "only raised tiles around: the mod's answer stays")

-- the model beside it already painted grass (a tree row whose south is
-- another tree)
S = scene({ class = "building", flat = false, h = 0 }, 3)
S.skip[keyOf(9, 5)] = true; S.ground[keyOf(9, 5)] = GRASS
T.fix(S, { id = "X" }, 10, 4, 2, 4, nil, baseClass)
eq(S.ground[keyOf(10, 4)], GRASS, "a neighbour model's floor counts")

S = scene(grass, GRASS)
S.ground[keyOf(10, 4)] = GRASS
for x = 10, 11 do for y = 4, 7 do S.ground[keyOf(x, y)] = GRASS end end
T.fix(S, { id = "X" }, 10, 4, 2, 4, nil, baseClass)
eq(S.ground[keyOf(10, 4)], GRASS, "a grass floor is left alone")

S = scene(grass, GRASS)
T.fix(S, { id = "ROUTE_47" }, 10, 4, 2, 4, nil, baseClass, function(map) return map.id == "ROUTE_47" end)
eq(S.ground[keyOf(10, 4)], ROCK, "a mountain-levels map keeps its rock floors")

S = scene(grass, GRASS)
T.fix(S, { id = "X" }, 10, 4, 2, 4, { groundTile = ROCK }, baseClass)
eq(S.ground[keyOf(10, 4)], ROCK, "a template's own groundTile stays")

-- the wrap
local stamped = 0
local Buildings = { stamp = function(_S2) stamped = stamped + 1 end }
local V = { require = function(name)
  if name == "Buildings" then return Buildings end
  if name == "TileShape" then return { baseClass = baseClass } end
  error(name)
end }
eq(T.install(V), true, "installs")
S = scene(grass, GRASS)
Buildings.stamp(S, { id = "ROUTE_44" }, {}, 10, 4, 2, 4, nil)
eq(stamped, 1, "the mod's stamp runs")
eq(S.ground[keyOf(10, 4)], GRASS, "and the floor is fixed after it")
T.install(V)
Buildings.stamp(S, { id = "ROUTE_44" }, {}, 10, 4, 2, 4, nil)
eq(stamped, 2, "installing twice wraps once")

-- Route 27 (2026-11-27): trees by the water took the water as their floor
local function wet()
  local S2 = { shapeAt = {}, tileAt = {}, ground = {}, skip = {} }
  for x = 0, 11 do
    for y = 0, 5 do S2.shapeAt[keyOf(x, y)] = water; S2.tileAt[keyOf(x, y)] = WATER end
  end
  -- grass at the west end of a row of tree cells 1..10, row 2
  S2.shapeAt[keyOf(0, 2)] = grass; S2.tileAt[keyOf(0, 2)] = GRASS
  for x = 1, 10 do
    S2.shapeAt[keyOf(x, 2)] = tree; S2.tileAt[keyOf(x, 2)] = 3
    S2.skip[keyOf(x, 2)] = true; S2.ground[keyOf(x, 2)] = WATER
  end
  return S2
end
-- isWater: the row of trees is land, the rest water
local function rowLand(tx, ty) if tx < 0 or tx > 11 then return nil end return ty ~= 2 end
S = wet()
local n = T.dry(S, rowLand, baseClass)
eq(S.ground[keyOf(1, 2)], GRASS, "the tree next to the grass stands on it")
eq(S.ground[keyOf(10, 2)], GRASS, "and the row passes it along")
eq(n, 10, "every tree cell")
eq(S.ground[keyOf(5, 0)], nil, "the water itself is left alone")

S = wet()
T.dry(S, function() return true end, baseClass)
eq(S.ground[keyOf(1, 2)], WATER, "a model standing in the water keeps it")

S = wet()
T.dry(S, function() return nil end, baseClass)
eq(S.ground[keyOf(1, 2)], WATER, "off the map: left alone")

S = wet()
S.shapeAt[keyOf(0, 2)] = water; S.tileAt[keyOf(0, 2)] = WATER
eq(T.dry(S, rowLand, baseClass), 0, "no land around: the mod's answer stays")

S = wet()
S.shapeAt[keyOf(0, 2)] = cliff; S.tileAt[keyOf(0, 2)] = ROCK
T.dry(S, rowLand, baseClass)
eq(S.ground[keyOf(1, 2)], WATER, "a raised floor is not taken either")

-- the scene wrap
local built = 0
local scene27 = wet()
local Structures = { forMap = function() built = built + 1; return scene27 end }
local V2 = { require = function(name)
  if name == "Buildings" then return { stamp = function() end } end
  if name == "Structures" then return Structures end
  if name == "TileShape" then return { baseClass = baseClass } end
  error(name)
end }
T.install(V2)
local map27 = { def = { width = 3, height = 2 }, isWaterCell = function(_, _cx, cy) return cy ~= 1 end }
Structures.forMap(map27)
eq(scene27.ground[keyOf(4, 2)], GRASS, "the built scene is dried")
Structures.forMap(map27)
eq(built, 2, "the mod builds the scene")

-- A wood: a row of grass (y 0), then four rows of 2x2 trees (y 1-8); only
-- the first row of trees touches the grass.
local function wood()
  local S2 = { shapeAt = {}, tileAt = {}, ground = {}, skip = {} }
  for x = 0, 7 do S2.shapeAt[keyOf(x, 0)] = grass; S2.tileAt[keyOf(x, 0)] = GRASS end
  return S2
end
local function plant(S2, stamp)
  for ty = 1, 7, 2 do
    for tx = 0, 6, 2 do stamp(S2, {}, {}, tx, ty, 2, 2, nil) end
  end
end
-- the mod's stamp: the vote of the flat tiles around, else no floor
local function modStamp(S2, _, _, tx, ty, bw, bh)
  local best = nil
  for x = tx, tx + bw - 1 do
    local below = S2.shapeAt[keyOf(x, ty - 1)]
    if below and below.flat then best = S2.tileAt[keyOf(x, ty - 1)] end
  end
  for y = ty, ty + bh - 1 do
    for x = tx, tx + bw - 1 do
      local k = keyOf(x, y)
      S2.shapeAt[k] = tree; S2.skip[k] = true; S2.ground[k] = best or false
    end
  end
end
local S3 = wood()
eq(T.lone(S3, 0, 1, 2, 2), false, "a tree by the grass has a vote")
eq(T.lone(S3, 0, 3, 2, 2), true, "a tree with nothing flat around has none")
local B3 = { stamp = modStamp }
T.install({ require = function(name)
  if name == "Buildings" then return B3 end
  if name == "TileShape" then return { baseClass = baseClass } end
  error(name)
end })
plant(S3, B3.stamp)
eq(S3.ground[keyOf(0, 1)], GRASS, "the first row keeps the mod's floor")
eq(S3.ground[keyOf(0, 5)], false, "the mod gives the wood's inside no floor")
eq(S3.cartLoneFloor[keyOf(0, 5)], true, "and the wrap notes it")
eq(S3.cartLoneFloor[keyOf(0, 1)], nil, "not the first row")
eq(T.spread(S3, baseClass), 48, "every cell of the three rows inside")
eq(S3.ground[keyOf(0, 3)], GRASS, "the second row takes the first's floor")
eq(S3.ground[keyOf(7, 8)], GRASS, "and the last row too")
eq(T.spread(S3, baseClass), 0, "nothing left")
-- trees of the same drawing: the floor most of them took, not the paving
-- of the path one row stands by
local PATH = 0x05
local S6 = wood()
for x = 0, 7 do S6.tileAt[keyOf(x, 0)] = PATH end
for x = 0, 7 do S6.shapeAt[keyOf(x, 9)] = grass; S6.tileAt[keyOf(x, 9)] = GRASS end
plant(S6, function(S2, a, b, tx, ty, bw, bh)
  B3.stamp(S2, a, b, tx, ty, bw, bh)
  for y = ty, ty + bh - 1 do for x = tx, tx + bw - 1 do S2.tileAt[keyOf(x, y)] = 0x40 end end
end)
-- (a second wood elsewhere on the map, on grass: the drawing's usual floor)
for x = 20, 29 do
  for y = 1, 2 do
    local k = keyOf(x, y)
    S6.shapeAt[k] = tree; S6.skip[k] = true; S6.ground[k] = GRASS; S6.tileAt[k] = 0x40
  end
end
T.spread(S6, baseClass)
eq(S6.ground[keyOf(0, 1)], PATH, "the row by the path keeps the mod's floor")
eq(S6.ground[keyOf(0, 3)], GRASS, "the wood behind takes the drawing's usual floor")
-- a tree by a path: the paving wears another palette than the tree, the
-- map's grass wears the tree's
local S7 = wood()
for x = 0, 7 do S7.tileAt[keyOf(x, 0)] = PATH end
for x = 0, 9 do S7.shapeAt[keyOf(x, 20)] = grass; S7.tileAt[keyOf(x, 20)] = GRASS end
S7.shapeAt[keyOf(0, 21)] = water; S7.tileAt[keyOf(0, 21)] = WATER
for x = 0, 1 do for y = 1, 2 do S7.tileAt[keyOf(x, y)] = 0x40; S7.ground[keyOf(x, y)] = PATH end end
local PAL = { [PATH] = 1, [GRASS] = 3, [0x40] = 3, [WATER] = 3, [ROCK] = 3 }
local function paletteOf(tile) return PAL[tile] end
eq(T.paletteFloor(S7, 0, 1, 2, 2, paletteOf, baseClass), GRASS, "the grass, in the tree's palette")
S7.ground[keyOf(0, 1)] = GRASS
eq(T.paletteFloor(S7, 0, 1, 2, 2, paletteOf, baseClass), nil, "a floor in the tree's palette stays")
S7.ground[keyOf(0, 1)] = false
eq(T.paletteFloor(S7, 0, 1, 2, 2, paletteOf, baseClass), GRASS, "a tree with no floor takes it too")
PAL[GRASS] = 2
S7.cartPaletteFloors = nil
eq(T.paletteFloor(S7, 0, 1, 2, 2, paletteOf, baseClass), nil, "no ground in its palette (water is none): the mod's")
PAL[GRASS] = 3
-- through the stamp's wrap: only for the models marked `border`
local S8 = wood()
for x = 0, 7 do S8.tileAt[keyOf(x, 0)] = PATH end
for x = 0, 9 do S8.shapeAt[keyOf(x, 20)] = grass; S8.tileAt[keyOf(x, 20)] = GRASS end
for x = 0, 3 do for y = 1, 2 do S8.tileAt[keyOf(x, y)] = 0x40 end end
local map8 = { tileset = { tilePalettes = {} } }
for tile, pal in pairs(PAL) do map8.tileset.tilePalettes[tile + 1] = pal end
B3.stamp(S8, map8, {}, 0, 1, 2, 2, { border = true })
B3.stamp(S8, map8, {}, 2, 1, 2, 2, {})
eq(S8.ground[keyOf(0, 1)], GRASS, "a tree by the path stands on the grass")
eq(S8.ground[keyOf(2, 1)], PATH, "a house by the path keeps the path")
-- a wood with no floor anywhere keeps the mod's answer
local S4 = { shapeAt = {}, tileAt = {}, ground = {}, skip = {} }
plant(S4, B3.stamp)
eq(T.spread(S4, baseClass), 0, "no floor to take: left alone")
eq(S4.ground[keyOf(0, 3)], false, "the mod's answer stays")
-- water is not a floor for a wood
local S5 = { shapeAt = {}, tileAt = {}, ground = {}, skip = {} }
for x = 0, 7 do S5.shapeAt[keyOf(x, 0)] = water; S5.tileAt[keyOf(x, 0)] = WATER end
plant(S5, B3.stamp)
S5.cartLoneFloor = S5.cartLoneFloor or {}
for x = 0, 7 do for y = 1, 2 do S5.cartLoneFloor[keyOf(x, y)] = true; S5.ground[keyOf(x, y)] = false end end
eq(T.spread(S5, baseClass), 0, "water around: not taken")

-- The big boulder (`openFloor`, VoxelTreeGround.open): a 2x2 rock with the
-- sea south and west, a wood north and a raised rock lip east took the
-- wood's grass (or the rock's own palette floor); its floor is the open
-- ground at its feet, water included, and `dry` leaves it wet.
local function boulder()
  local S9 = { shapeAt = {}, tileAt = {}, ground = {}, skip = {} }
  for x = 9, 12 do for y = 3, 6 do S9.shapeAt[keyOf(x, y)] = water; S9.tileAt[keyOf(x, y)] = WATER end end
  for x = 10, 11 do
    S9.shapeAt[keyOf(x, 3)] = tree; S9.skip[keyOf(x, 3)] = true; S9.ground[keyOf(x, 3)] = GRASS
    for y = 4, 5 do S9.shapeAt[keyOf(x, y)] = tree; S9.skip[keyOf(x, y)] = true; S9.ground[keyOf(x, y)] = ROCK end
  end
  for y = 4, 5 do S9.shapeAt[keyOf(12, y)] = cliff; S9.tileAt[keyOf(12, y)] = ROCK end
  return S9
end
local SB = boulder()
eq(T.open(SB, 10, 4, 2, 2, baseClass), WATER, "boulder in the sea: water floor")
eq(SB.ground[keyOf(11, 5)], WATER, "every cell of it")
eq(T.dry(SB, function() return false end, baseClass), 0, "dry leaves the boulder's water")
eq(SB.ground[keyOf(10, 4)], WATER, "still water")
SB = boulder()
for x = 9, 12 do for y = 3, 6 do
  if SB.shapeAt[keyOf(x, y)] == water then SB.shapeAt[keyOf(x, y)] = grass; SB.tileAt[keyOf(x, y)] = GRASS end
end end
eq(T.open(SB, 10, 4, 2, 2, baseClass), GRASS, "boulder on grass: grass floor")
SB = { shapeAt = {}, tileAt = {}, ground = {}, skip = {} }
for x = 9, 12 do for y = 3, 6 do
  SB.shapeAt[keyOf(x, y)] = tree; SB.skip[keyOf(x, y)] = true; SB.ground[keyOf(x, y)] = GRASS
end end
for x = 10, 11 do for y = 4, 5 do SB.ground[keyOf(x, y)] = ROCK end end
eq(T.open(SB, 10, 4, 2, 2, baseClass), GRASS, "only models around: their floor")

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
