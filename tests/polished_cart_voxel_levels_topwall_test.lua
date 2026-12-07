-- Playtest (2026-12-07): Snowtop Mountain's snow terraces in 3D
-- (cart/runtime/voxel/Levels.lua's `steps`, compat/VoxelLevels.lua).  Its
-- sheet draws a raised floor's north edge as a dashed line on a one-side
-- wall (Polished's TOP_WALL), with small stairs set into the line, and no
-- face: on a `topWallStep` map the floor south of the line stands a step
-- over the floor north of it, a stair in the line stands halfway, and a
-- tall stair through a rock band climbs one step, not 8 px a tile row.
package.path = "./?.lua;./?/init.lua;" .. package.path

local VoxelLevels = require("cart.runtime.compat.VoxelLevels")
local Levels = require("cart.runtime.voxel.Levels")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- Cells: '.' snow, 'T' the dashed edge (TOP_WALL), '^' a small stair in
-- the edge ($186), '#' a rock band's face ($49), 'H' a tall stair ($2c).
local CELL = { ["."] = { 0x00, 0x01 }, T = { 0xb2, 0x14b }, ["^"] = { 0x00, 0x186 }, ["#"] = { 0x07, 0x49 },
  H = { 0x00, 0x2c } }
local rows = {
  ".....",
  "TT^TT",
  ".....",
  "##H##",
  "##H##",
  ".....",
}
local function mapOf(id)
  return {
    id = id,
    def = { id = id, width = 2.5, height = 3, connections = {} },
    tileset = { base = "TILESET_JOHTO_OVERCAST" },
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
end

local info = VoxelLevels.forMap(mapOf("SNOWTOP_MOUNTAIN_INSIDE"))
eq(type(info), "table", "Snowtop Mountain is listed")
local function at(x, y)
  local k, h = VoxelLevels.heightAt(info, x * 2, y * 2)
  return k .. h
end
eq(at(0, 0), "floor0", "the floor north of the edge")
eq(at(0, 1), "floor16", "the dashed edge stands with the floor south of it")
eq(at(4, 2), "floor16", "the floor south of the edge, a step up")
eq(at(2, 1), "floor8", "the small stair in the edge, halfway")
eq(at(0, 5), "floor0", "the tall stair climbs one step")
local _, top = VoxelLevels.heightAt(info, 4, 6)
local _, foot = VoxelLevels.heightAt(info, 4, 9)
eq(top > foot, true, "the tall stair runs down to the south")

-- The solver itself: no contradiction, and without the map's option the
-- small stair joins both floors into one.
local grid = Levels.gridOf(mapOf("X"), nil)
local data = VoxelLevels.dataFor("SNOWTOP_MOUNTAIN_INSIDE", "TILESET_JOHTO_OVERCAST")
local r = Levels.solve(grid, data, { { 0, 5, 0 } })
eq(#r.dropped, 0, "no constraint dropped")
eq(r.level(0, 2) - r.level(0, 0), 16, "the step")
local plain = Levels.solve(grid, VoxelLevels.dataFor("ROUTE_42", "TILESET_JOHTO_OVERCAST"), { { 0, 5, 0 } })
eq(plain.area[0] == plain.area[2 * grid.W], true, "without the option the stair is floor")

print(("polished_cart_voxel_levels_topwall_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
