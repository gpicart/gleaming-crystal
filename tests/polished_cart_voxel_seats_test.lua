-- People sitting on seats in 3D (cart/runtime/compat/VoxelSeats.lua): a
-- cell an object starts on that a model claims with no height answers the
-- model's flat top over the cell's middle, when it is a seat's height.
--   luajit tests/polished_cart_voxel_seats_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local VoxelSeats = dofile("cart/runtime/compat/VoxelSeats.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local function flat(x0, z0, x1, z1, y)
  return { { x0, y, z0 }, { x1, y, z0 }, { x1, y, z1 }, { x0, y, z1 } }
end
local function wall(x0, z, x1, y0, y1)
  return { { x0, y0, z }, { x1, y0, z }, { x1, y1, z }, { x0, y1, z } }
end

-- topAt: the highest horizontal quad over the point, stamps placed at mx/mz
local seat = { mx = 32, mz = 48, quads = { flat(2, 2, 14, 14, 9), flat(2, 2, 14, 14, 0), wall(2, 14, 14, 0, 9) } }
local backed = { mx = 64, mz = 48, quads = { flat(1, 4, 15, 15, 7), flat(1, 0, 15, 3, 20) } }
eq(VoxelSeats.topAt({ seat }, 40, 56), 9, "a seat's top over the cell's middle")
eq(VoxelSeats.topAt({ seat }, 8, 8), nil, "nothing over another cell")
eq(VoxelSeats.topAt({ backed }, 72, 56), 7, "a chair's back stands behind the middle")
eq(VoxelSeats.topAt({ { mx = 0, mz = 0, my = 4, quads = { flat(0, 0, 16, 16, 3) } } }, 8, 8), 7, "a raised stamp")

-- measure: only claimed cells with no height, under an object, seat high
local function keyOf(tx, ty) return (ty + 64) * 4096 + (tx + 64) end
local building = { class = "building", h = 0 }
local S = { skip = {}, shapeAt = {}, assetStamps = {
  seat,
  { mx = 96, mz = 48, quads = { flat(0, 0, 16, 16, 24) } },      -- a counter
  { mx = 128, mz = 48, quads = { flat(0, 0, 16, 16, 8) } },      -- a table with support
} }
for _, cx in ipairs({ 2, 6, 8 }) do
  S.skip[keyOf(cx * 2, 6)], S.shapeAt[keyOf(cx * 2, 6)] = true, building
end
S.shapeAt[keyOf(16, 6)] = { class = "building", h = 8 }
local def = { objects = {
  { x = 2, y = 3, sprite = "SPRITE_GENTLEMAN" },
  { x = 6, y = 3, sprite = "SPRITE_CLERK" },
  { x = 8, y = 3, sprite = "SPRITE_LASS" },
  { x = 4, y = 3, sprite = "SPRITE_YOUNGSTER" },
  { x = 2, y = 3, cartFruitTree = 1 },
} }
local cells = VoxelSeats.measure(def, S)
eq(cells and cells[3 * 4096 + 2], 9, "the person on the seat sits at its top")
eq(cells and cells[3 * 4096 + 6], nil, "a counter is too high to be a seat")
eq(cells and cells[3 * 4096 + 8], nil, "a model with its own support keeps the mod's answer")
eq(cells and cells[3 * 4096 + 4], nil, "a cell no model claims")
eq(VoxelSeats.measure({ objects = {} }, S), nil, "no objects, no seats")
-- The house's dolls on furniture (furniture-plan.md, PR 3): any top.
local onTop = VoxelSeats.measure({ objects = { { x = 6, y = 3, cartOnTop = true } } }, S)
eq(onTop and onTop[3 * 4096 + 6], 24, "a doll on a counter stands on its top")

-- the wraps
local forMapCalls, groundCalls = 0, 0
local Structures = { forMap = function() forMapCalls = forMapCalls + 1 return S end }
local Gen2 = { groundHeightAt = function() groundCalls = groundCalls + 1 return 0 end }
local V = { require = function(name) return ({ Structures = Structures, Gen2 = Gen2 })[name] end }
eq(VoxelSeats.install(V), true, "installs")
local map = { id = "AZALEA_POKECENTER_1F", def = def }
eq(Gen2.groundHeightAt(map, {}, 2, 3), 0, "before the map is built the mod answers")
Structures.forMap(map)
eq(Gen2.groundHeightAt(map, {}, 2, 3), 9, "after, the seat's height")
eq(Gen2.groundHeightAt(map, {}, 4, 3), 0, "other cells ask the mod")
eq(Gen2.groundHeightAt({ id = map.id, def = {} }, {}, 2, 3), 0, "another def under the same id is not trusted")
VoxelSeats.install(V)
Structures.forMap(map)
eq(forMapCalls, 2, "installing twice wraps once")
eq(groundCalls, 3, "one call per question the cart does not answer")

print(("polished_cart_voxel_seats_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
