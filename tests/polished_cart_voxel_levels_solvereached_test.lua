-- A `solveReached` cave in 3D (cart/runtime/compat/VoxelLevels.lua,
-- playtest 2026-12-07, Cerulean Cave): the floors the player reaches take
-- the heights the art draws (faces, stairs), the rock masses no path
-- reaches are left out of the solve and stand as rock over the floors
-- beside them, so their faces can neither pull a floor out of place nor
-- leave the crystals and rocks among them in a pit.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

-- listed before the module reads the groups
local data = require("cart.runtime.voxel.mountain_levels")
table.insert(data.groups, { "CART_TEST_SOLVED_CAVE" })
data.maps.CART_TEST_SOLVED_CAVE = { pins = {}, scale = 1, floor0 = true, rocksLow = true, rockWalls = 16,
  solveReached = true }
local VoxelLevels = require("cart.runtime.compat.VoxelLevels")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- Cells: 'P' raised cave floor ($13), 'F' a face south of it ($23, wall),
-- 'S' a stair cut into the face ($34), 'D' the dark floor ($01), 'R' a rim
-- (wall), 'M' cave floor inside the rims that no path reaches (a rock
-- mass), 'G' that mass's own face south of it.
local CELL = {
  P = { 0x00, 0x13 }, F = { 0x07, 0x23 }, S = { 0x00, 0x34 }, D = { 0x00, 0x01 },
  R = { 0x07, 0x12 }, M = { 0x00, 0x13 }, G = { 0x07, 0x23 },
}
-- The platform (row 0, warp at 0,0) one face over the dark floor, a stair
-- between them; below, a rock mass ringed by rims, its face drawn three
-- rows tall over the dark floor (48 px: it would lift the whole cave).
local rows = {
  "PPPPP",
  "FFSFF",
  "DDDDD",
  "DRRRD",
  "DRMRD",
  "DRGRD",
  "DRGRD",
  "DRGRD",
  "DDDDD",
}
local map = {
  id = "CART_TEST_SOLVED_CAVE",
  def = { id = "CART_TEST_SOLVED_CAVE", width = 2.5, height = 4.5, connections = {},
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
  eq(k .. h, "floor16", "the platform: one face over the dark floor, as drawn")
  k, h = VoxelLevels.heightAt(info, 0, 4)
  eq(k .. h, "floor0", "the dark floor at 0")
  k, h = VoxelLevels.heightAt(info, 0, 16)
  eq(k .. h, "floor0", "the dark floor round the mass: one level")
  eq(info.stairRise[1 * info.W + 2], 16, "the stair climbs the face")
  k = VoxelLevels.heightAt(info, 4, 8)
  eq(k ~= "floor", true, "the rock mass is no floor")
  local plateau = { class = "gleaming_cave_plateau", art = "flat", base = "wall", h = 16, flat = true }
  eq(VoxelLevels.shape(info, plateau, 4, 8).h, 16, "the mass stands the wall height over the floor round it")
  eq(VoxelLevels.shape(info, plateau, 0, 0).h, 16, "the platform's own floor tile lies at its level")
end

-- Quiet Cave (playtest 2026-12-07): every floor solved the same way, on its
-- own sheet's cave lists.
do
  local qc = data.tilesets.TILESET_QUIET_CAVE
  eq(qc and qc.flatLedges, true, "Quiet Cave's sheet: the cave's lists")
  eq(qc and qc.stair[1], 0x34, "Quiet Cave's stairs")
  for _, id in ipairs({ "QUIET_CAVE_1F", "QUIET_CAVE_B1F", "QUIET_CAVE_B2F", "QUIET_CAVE_B3F" }) do
    local m = data.maps[id] or {}
    eq(m.solveReached and m.rockWalls, 16, id .. ": the rock mass 16 px over the corridors")
    local listed = false
    for _, g in ipairs(data.groups) do
      if g[1] == id and #g == 1 then listed = true end
    end
    eq(listed, true, id .. " solved on its own")
  end
end

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
