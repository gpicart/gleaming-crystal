-- The Bell Tower's stairs down and its roof in 3D
-- (cart/runtime/compat/VoxelTowerStairs.lua, compat/VoxelTinRoof.lua).
package.path = "./?.lua;./?/init.lua;" .. package.path

local VoxelTowerStairs = require("cart.runtime.compat.VoxelTowerStairs")
local VoxelTinRoof = require("cart.runtime.compat.VoxelTinRoof")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- Record tile n draws source tile sources[n + 1]: 5 = the stairs down's
-- top left ($0e), 6 = the floor ($02), 7 = the timber ($1b).
local sources = {}
for i = 0, 0xff do sources[i + 1] = 0xff end
sources[0x05 + 1], sources[0x06 + 1], sources[0x07 + 1] = 0x0e, 0x02, 0x1b
local cells = { ["1,1"] = { 0x72, 0x05 }, ["3,1"] = { 0x72, 0x06 }, ["5,1"] = { 0x00, 0x05 } }
local function map(id, base)
  return {
    id = id,
    def = { id = id, warps = { { x = 1, y = 1 }, { x = 3, y = 1 }, { x = 5, y = 1 } } },
    tileset = { base = base, sources = sources, tilesPerRow = 16, imageWidth = 128, imageHeight = 256 },
    cellCollision = function(_, x, y) local c = cells[x .. "," .. y]; return c and c[1] or 0x00 end,
    tileAt = function(_, tx, ty)
      local c = cells[math.floor(tx / 2) .. "," .. math.floor(ty / 2)]
      return c and c[2] or 0x06
    end,
  }
end

local floor3 = map("TIN_TOWER_3F", "TILESET_SPROUT_TOWER")
local list = VoxelTowerStairs.cells(floor3)
eq(#list, 1, "one stairs down: a warp on other art and the art off a warp are not")
eq(list[1] and (list[1][1] .. "," .. list[1][2]), "1,1", "at its warp cell")
eq(#VoxelTowerStairs.cells(map("TIN_TOWER_ROOF", "TILESET_SPROUT_TOWER")), 0,
  "the roof's stairs lie painted on its walkway")
eq(#VoxelTowerStairs.cells(map("ICE_PATH_B1F", "TILESET_ICE_PATH")), 0, "other tilesets are the mod's")

local key = function(tx, ty) return (ty + 64) * 4096 + (tx + 64) end
local S = { skip = {}, ground = { [key(2, 2)] = 0x05 }, objectQuads = {} }
eq(VoxelTowerStairs.build(S, floor3, key), 1, "built")
eq(S.skip[key(2, 2)] and S.skip[key(3, 3)], true, "the cell's four tiles are skipped")
eq(S.ground[key(2, 2)], nil, "and no longer claimed ground")

-- The treads: level quads under the floor, each lower than the one north
-- of it, the deepest STEPS rises down, all inside the cell.
local N, RISE = VoxelTowerStairs.STEPS, VoxelTowerStairs.RISE
local treads, inside, shaded = {}, true, true
for _, q in ipairs(S.objectQuads) do
  local y = q[1][2]
  local level = y == q[2][2] and y == q[3][2] and y == q[4][2]
  if level and y < 0 then
    local z = math.min(q[1][3], q[3][3])
    treads[y] = math.min(treads[y] or math.huge, z)
  end
  for i = 1, 4 do
    if q[i][1] < 16 or q[i][1] > 32 or q[i][3] < 16 or q[i][3] > 32 then inside = false end
  end
  if type(q.shade) ~= "table" or #q.shade ~= 4 then shaded = false end
end
local depths = {}
for y in pairs(treads) do depths[#depths + 1] = y end
table.sort(depths, function(a, b) return a > b end)
eq(#depths, N, "one level a step")
eq(depths[#depths], -N * RISE, "the deepest a flight down")
local south = true
for i = 2, #depths do
  if treads[depths[i]] <= treads[depths[i - 1]] then south = false end
end
eq(south, true, "each step lower toward the camera (south)")
eq(inside, true, "the flight stays inside its cell")
-- Playtest (2026-12-07): one shade number let the mesher darken the
-- flight to black by its depth.
eq(shaded, true, "every quad carries its four corner shades")

-- The roof: the walkway at TOP, the roof lower a column away from it down
-- to LOW, the sky left to the mod.
local X0, X1 = VoxelTinRoof.X0, VoxelTinRoof.X1
eq(VoxelTinRoof.heightAt(X0, 0x02), VoxelTinRoof.TOP, "the walkway's west column at the top")
eq(VoxelTinRoof.heightAt(X1, 0x50), VoxelTinRoof.TOP, "the ridge's east column too")
eq(VoxelTinRoof.heightAt(X0 - 1, 0x06), VoxelTinRoof.TOP - VoxelTinRoof.STEP, "the roof a step lower beside it")
eq(VoxelTinRoof.heightAt(X1 + 2, 0x35), VoxelTinRoof.TOP - 2 * VoxelTinRoof.STEP, "two columns out two steps")
eq(VoxelTinRoof.heightAt(0, 0x16), VoxelTinRoof.LOW, "the eaves never under LOW")
eq(VoxelTinRoof.heightAt(0, 0x01), nil, "the sky is the mod's")
eq(VoxelTinRoof.heightAt(5, 0x122), nil, "and so is the roof's slanted edge against it")

-- The floors' timber lattice lies flat (playtest 2026-12-07).
eq(VoxelTinRoof.isFloor("TIN_TOWER_3F"), true, "a floor of the tower")
eq(VoxelTinRoof.isFloor("TIN_TOWER_10F"), true, "the top floor too")
eq(VoxelTinRoof.isFloor("TIN_TOWER_1F"), false, "not the ground floor")
eq(VoxelTinRoof.isFloor("TIN_TOWER_ROOF"), false, "nor the roof")
eq(VoxelTinRoof.isFloor("SPROUT_TOWER_2F"), false, "nor Sprout Tower")
eq(VoxelTinRoof.LATTICE[0x1b] and VoxelTinRoof.LATTICE[0x46], true, "the lattice and its white edge")

print(("polished_cart_voxel_tower_stairs_test: %d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
