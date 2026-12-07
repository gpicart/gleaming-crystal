-- A `rockWalls` cave in 3D (cart/runtime/compat/VoxelLevels.lua, playtest
-- 2026-12-03, Diglett's Cave): the corridors the player reaches are one
-- level, the rock masses no path reaches stand the wall height over them,
-- the rims stand it over the lowest floor beside them, and a stair between
-- two floors of one level is plain ground.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

-- listed before the module reads the groups
local data = require("cart.runtime.voxel.mountain_levels")
table.insert(data.groups, { "CART_TEST_CAVE" })
data.maps.CART_TEST_CAVE = { pins = {}, scale = 1, floor0 = true, rocksLow = true, rockWalls = 16 }
local VoxelLevels = require("cart.runtime.compat.VoxelLevels")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- Cells: '.' raised cave floor ($13), 'R' a rim (wall), 'D' dark floor ($01),
-- 'S' a stair ($34) from the corridor down into the dark room.
local CELL = {
  ["."] = { 0x00, 0x13 }, R = { 0x07, 0x12 }, D = { 0x00, 0x01 }, S = { 0x00, 0x34 },
}
-- The corridor (row 0 and column 0, warp at 0,0) rings a rock mass (the
-- floor inside the rims, which no path reaches); a stair leads down into a
-- dark room drawn one face lower.
local rows = {
  ".....",
  ".RRR.",
  ".R.R.",
  ".RRR.",
  "S....",
  "DDDDD",
}
local map = {
  id = "CART_TEST_CAVE",
  def = { id = "CART_TEST_CAVE", width = 2.5, height = 3, connections = {},
    warps = { { x = 0, y = 0 } }, objects = {} },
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
eq(type(info), "table", "the test cave is listed")
if type(info) == "table" then
  local k, h = VoxelLevels.heightAt(info, 0, 0)
  eq(k .. h, "floor0", "the corridor at 0")
  k, h = VoxelLevels.heightAt(info, 0, 10)
  eq(k .. h, "floor0", "the dark room: one level with the corridor")
  k, h = VoxelLevels.heightAt(info, 4, 4)
  eq(k .. h, "floor16", "the rock mass no path reaches: the wall height")

  local rim = { class = "gleaming_cave_rim", art = "flat", base = "wall", h = 16, flat = true }
  local plateau = { class = "gleaming_cave_plateau", art = "flat", base = "wall", h = 16, flat = true }
  eq(VoxelLevels.shape(info, rim, 2, 2).h, 16, "a rim between the corridor and the mass: 16 over the corridor")
  eq(VoxelLevels.shape(info, plateau, 2, 2).h, 16, "a plateau tile on a rim cell: the same")
  eq(VoxelLevels.shape(info, plateau, 0, 0).h, 0, "the corridor's own floor tile lies at the corridor's level")
  eq(VoxelLevels.shape(info, rim, 0, 0).h, 0, "a rim drawn on a floor cell lies on it")
  local stair = { class = "stair_n", art = "stair", base = "stair_n", h = 16 }
  local st = VoxelLevels.shape(info, stair, 0, 8)
  eq(st.art .. st.h, "flat0", "a stair between floors of one level: plain ground")
  eq(info.stairRise[4 * info.W], nil, "and no flight")
  local step = { class = "wall", art = "upright", base = "wall", h = 16 }
  eq(VoxelLevels.shape(info, step, 2, 2).art, "flat", "the step under an exit mat: plain ground")
end

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
