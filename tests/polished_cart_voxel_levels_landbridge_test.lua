-- A bridge over a path, not water (cart/runtime/compat/VoxelLevels.lua;
-- playtest 2026-11-27, the Rugged Road's bridge sank in 3D): the deck stands
-- at the floors either end while its walk-over blocks are in (COLL_TOP_WALL /
-- COLL_BOTTOM_WALL on its cells), the path runs under it otherwise, and the
-- path under the deck takes the rock of the bridge's west end.
package.path = "./?.lua;./?/init.lua;" .. package.path

package.loaded["cart.runtime.voxel.mountain_levels"] = {
  tilesets = { TILESET_JOHTO_OVERCAST = { face = { 0x4a }, stair = { 0x2c } } },
  groups = { { "RUGGED_ROAD_SOUTH" } },
  maps = { RUGGED_ROAD_SOUTH = { pins = { { 2, 5, 0 } }, scale = 1, bridges = { { 1, 1, 3, 1, land = true } } } },
}
local VoxelLevels = require("cart.runtime.compat.VoxelLevels")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- '.' rock floor, 'F' face, ',' the path (sand); the deck is cells 1-3 of
-- row 1, its sides walled from the path under it as the walk-under blocks
-- draw them (L: COLL_RIGHT_WALL, R: COLL_LEFT_WALL).  The path runs down
-- column 2 from under the deck to the bottom floor.
local CELL = { ["."] = { 0x00, 0x3a }, F = { 0x07, 0x4a }, [","] = { 0x00, 0x14f }, B = { 0x00, 0x12e },
  L = { 0xb0, 0x12e }, R = { 0xb1, 0x12e } }
local rows = {
  "##,##",
  ".LBR.",
  "FF,FF",
  "FF,FF",
  "..,..",
  ".....",
}
CELL["#"] = { 0x07, 0x4a }
local over = false
local map = {
  id = "RUGGED_ROAD_SOUTH",
  def = { id = "RUGGED_ROAD_SOUTH", width = 2.5, height = 3, connections = {} },
  tileset = { base = "TILESET_JOHTO_OVERCAST", tilesPerRow = 16, imageWidth = 128, imageHeight = 64 },
  cellCollision = function(_, x, y)
    if over and x >= 1 and x <= 3 and y == 1 then return 0xb2 end
    local r = rows[y + 1]
    return r and CELL[r:sub(x + 1, x + 1)] and CELL[r:sub(x + 1, x + 1)][1]
  end,
  tileAt = function(_, tx, ty)
    local r = rows[math.floor(ty / 2) + 1]
    local ch = r and r:sub(math.floor(tx / 2) + 1, math.floor(tx / 2) + 1)
    return ch and CELL[ch] and CELL[ch][2]
  end,
  isWaterCell = function() return false end,
}

local info = VoxelLevels.forMap(map)
eq(type(info), "table", "solved")
eq(info.deck[1 * 5 + 2], 32, "the deck at its ends' level")
local k, h = VoxelLevels.heightAt(info, 4, 2)
eq(k .. h, "floor0", "the path under the deck is the bottom floor's")

local rock = { class = "gleaming_johto_cliff", base = "wall", art = "flat", flat = true, h = 16 }
eq(VoxelLevels.shape(info, rock, 4, 2, map).h, 0, "walking under: the path")
over = true
eq(VoxelLevels.shape(info, rock, 4, 2, map).h, 32, "walking over: the deck")
over = false

local S = { skip = {}, ground = {}, objectQuads = {}, grassQuads = {} }
VoxelLevels.lift(S, map)
local key = function(tx, ty) return (ty + 64) * 4096 + (tx + 64) end
eq(S.skip[key(4, 2)], nil, "the path under the deck stays the mod's")
local top, under = 0, 0
for _, q in ipairs(S.objectQuads) do
  if q.cartDeck then
    if q[1][2] == 32 and q[3][2] == 32 then top = top + 1 end
    if q[1][2] == 0.05 and q[3][2] == 0.05 then under = under + 1 end
  end
end
eq(top, 12, "a deck top on each tile of its three cells")
eq(under, 4, "and the rock laid on the path under it (not on its walled sides, at the deck)")

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
