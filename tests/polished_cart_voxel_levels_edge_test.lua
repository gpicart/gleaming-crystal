-- Playtest (2026-12-07): Silver Cave Room 2 in 3D (cart/runtime/compat/VoxelLevels.lua).
-- A face run that starts at the map's top edge has no floor above it; on an
-- `edgeFaces` map it stands as drawn, 8 px a tile row over the floor below,
-- instead of lying flat at that floor.  A cave mouth in it keeps 8 px a
-- tile row from the floor below.
package.path = "./?.lua;./?/init.lua;" .. package.path

local VoxelLevels = require("cart.runtime.compat.VoxelLevels")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- Cells: '.' cave floor, 'F' rock face ($23), 'D' a cave mouth's tile ($30).
local CELL = { ["."] = { 0x00, 0x01 }, F = { 0x07, 0x23 }, D = { 0x07, 0x30 } }
local rows = {
  "FFF",
  "FDF",
  "...",
  "...",
}
local map = {
  id = "SILVER_CAVE_ROOM_2",
  def = { id = "SILVER_CAVE_ROOM_2", width = 1.5, height = 2, connections = {} },
  tileset = { base = "TILESET_CAVE" },
  cellCollision = function(_, x, y)
    local r = rows[y + 1]
    return r and CELL[r:sub(x + 1, x + 1)] and CELL[r:sub(x + 1, x + 1)][1]
  end,
  tileAt = function(_, tx, ty)
    local r = rows[math.floor(ty / 2) + 1]
    local ch = r and r:sub(math.floor(tx / 2) + 1, math.floor(tx / 2) + 1)
    return ch and CELL[ch] and CELL[ch][2]
  end,
}

local info = VoxelLevels.forMap(map)
eq(type(info), "table", "Silver Cave Room 2 is listed")
local _, floor = VoxelLevels.heightAt(info, 0, 4)
-- the face beside the mouth: four tile rows over the floor, 8 px each
for i, want in ipairs({ 32, 24, 16, 8 }) do
  local k, h = VoxelLevels.heightAt(info, 0, i - 1)
  eq(k .. (h - floor), "terrain" .. want, "edge face row " .. i)
end
-- the mouth's own rows keep their drawing's height over the floor
local k, h = VoxelLevels.heightAt(info, 2, 2)
eq(k .. (h - floor), "terrain16", "the mouth's top row")
k, h = VoxelLevels.heightAt(info, 2, 3)
eq(k .. (h - floor), "terrain8", "the mouth's bottom row")

print(("polished_cart_voxel_levels_edge_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
