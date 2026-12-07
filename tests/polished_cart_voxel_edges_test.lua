-- The snow and ice caves drawn flat past their edge (cart/runtime/compat/
-- VoxelEdges.lua), and the shape files of the 3D suspects review
-- (2026-11-19): Snowtop's snow and Fire Island's lava pinned as ground.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local VoxelEdges = require("cart.runtime.compat.VoxelEdges")
local VoxelShapes = require("cart.runtime.compat.VoxelShapes")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a),
    tostring(b))) end
end

local own = { tiles = {} }
local maps = {
  SEAFOAM_ISLANDS_B2F = {}, ICE_PATH_1F = { voxelShapes = own }, ICE_ISLAND = { voxelShapes = { outside = "kept" } },
  ROUTE_29 = {},
}
eq(VoxelEdges.install(maps), 2, "two maps set (the others are absent or set)")
eq(maps.SEAFOAM_ISLANDS_B2F.voxelShapes.outside, VoxelEdges.FLAT, "Seafoam: flat past the edge")
eq(maps.SEAFOAM_ISLANDS_B2F.voxelShapes.walkable, nil, "and its own cells left to the tileset")
eq(maps.ICE_PATH_1F.voxelShapes, own, "a map's own shapes kept")
eq(own.outside, VoxelEdges.FLAT, "with the outside added")
eq(maps.ICE_ISLAND.voxelShapes.outside, "kept", "an outside already there is kept")
eq(maps.ROUTE_29.voxelShapes, nil, "other maps untouched")
eq(VoxelEdges.FLAT.flat and VoxelEdges.FLAT.h, 0, "flat, at the floor")
eq(VoxelEdges.install(nil), 0, "no maps: nothing")

-- Playtest (2026-12-01): the sea past a map's edge is water, not a slab.
do
  local function isWater(byte) return byte == 0x29 end
  -- 4x4 cells; the border is sea, the map's own east column too.
  local map = { id = "ROUTE_X", widthCells = 4, heightCells = 4 }
  function map.cellCollision(_, cx, cy)
    if cx < 0 or cy < 0 or cx >= 4 or cy >= 4 then return 0x29 end
    return cx == 3 and 0x29 or 0x00
  end
  eq(VoxelEdges.seaPast(map, -1, 3, isWater), true, "west of the map: sea")
  eq(VoxelEdges.seaPast(map, 8, 0, isWater), true, "east of the map: sea")
  eq(VoxelEdges.seaPast(map, 2, -5, isWater), true, "north of the map: sea")
  eq(VoxelEdges.seaPast(map, 7, 3, isWater), false, "the map's own water is the mod's to answer")
  eq(VoxelEdges.seaPast(map, 0, 0, isWater), false, "and so is its land")
  local land = { id = "ROUTE_Y", widthCells = 4, heightCells = 4, cellCollision = function() return 0x07 end }
  eq(VoxelEdges.seaPast(land, -1, 0, isWater), false, "a border of trees stays what it was")
  eq(VoxelEdges.seaPast({ id = "OLD" }, -1, 0, isWater), false, "a map with no collision: nothing")
  local water, wall = { class = "water" }, { class = "wall" }
  local TileShape = { at = function() return wall end }
  local V = { require = function() return TileShape end }
  eq(VoxelEdges.installSea(V, isWater), true, "the wrap goes on the mod's TileShape.at")
  local shapes = { classes = { water = water } }
  eq(TileShape.at(map, shapes, 5, -1, 3), water, "past the edge: the water class")
  eq(TileShape.at(map, shapes, 5, 0, 0), wall, "inside: the mod's answer")
  eq(TileShape.at(land, shapes, 5, -1, 0), wall, "a land border: the mod's answer")
  eq(TileShape.at(map, { classes = { water = water }, borderBlocks = { ROUTE_X = 3 } }, 5, -1, 3), wall,
    "a map with its own border block in the profile is left alone")
  local once = TileShape.at
  VoxelEdges.installSea(V, isWater)
  eq(TileShape.at, once, "installed once")
end

for _, case in ipairs({
  { "TILESET_SNOWTOP_MOUNTAIN", { 0x61, 0x63, 0x64 } },
  { "TILESET_QUIET_CAVE", { 0x11, 0x2c, 0x3c, 0x3d } },
}) do
  local shape = VoxelShapes.load(case[1])
  eq(type(shape), "table", case[1] .. ": a shape file")
  eq(#VoxelShapes.check(shape), 0, case[1] .. ": the file checks")
  local ground = {}
  for _, t in ipairs(shape.pins.ground or {}) do ground[t] = true end
  for _, t in ipairs(case[2]) do eq(ground[t], true, ("%s: $%02x is ground"):format(case[1], t)) end
end

print(("polished_cart_voxel_edges_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
