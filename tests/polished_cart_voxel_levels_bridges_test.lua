-- The mountain floors' bridges in 3D (cart/runtime/compat/VoxelLevels.lua,
-- docs/dev/mountain-levels-plan.md, PR 4): a deck over a river between two
-- raised banks, on a small hand-made map.
package.path = "./?.lua;./?/init.lua;" .. package.path

package.loaded["cart.runtime.voxel.mountain_levels"] = {
  tilesets = { TILESET_JOHTO_OVERCAST = { face = { 0x4a }, stair = { 0x2c } } },
  groups = { { "ROUTE_47" } },
  maps = { ROUTE_47 = { pins = { { 0, 0, 32 }, { 3, 0, 32 }, { 2, 5, 0 } }, scale = 1, bridges = { { 2, 1, 2, 1 } } } },
}
local VoxelLevels = require("cart.runtime.compat.VoxelLevels")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- '.' floor, 'F' face, '~' water; the bridge's deck is cell (2,1).
local CELL = { ["."] = { 0x00, 0x3a }, F = { 0x07, 0x4a }, ["~"] = { 0x29, 0x14 } }
local rows = {
  "..~..",
  "..~..",
  "FF~FF",
  "FF~FF",
  "..~..",
  "~~~~~",
}
local over = false
local map = {
  id = "ROUTE_47",
  def = { id = "ROUTE_47", width = 2.5, height = 3, connections = {} },
  tileset = { base = "TILESET_JOHTO_OVERCAST", tilesPerRow = 16, imageWidth = 128, imageHeight = 64 },
  cellCollision = function(_, x, y)
    local r = rows[y + 1]
    return r and CELL[r:sub(x + 1, x + 1)] and CELL[r:sub(x + 1, x + 1)][1]
  end,
  tileAt = function(_, tx, ty)
    local r = rows[math.floor(ty / 2) + 1]
    local ch = r and r:sub(math.floor(tx / 2) + 1, math.floor(tx / 2) + 1)
    return ch and CELL[ch] and CELL[ch][2]
  end,
  -- the deck cell is land while the walk-over blocks are in
  isWaterCell = function(self, x, y)
    if x == 2 and y == 1 then return not over end
    return self:cellCollision(x, y) == 0x29
  end,
}

local info = VoxelLevels.forMap(map)
eq(type(info), "table", "solved")
local k, h = VoxelLevels.heightAt(info, 4, 2)
eq(k .. h, "water0", "the river under the deck")
eq(info.deck[1 * 5 + 2], 32, "the deck at the banks' level")

local water = { class = "water", base = "water", art = "flat", flat = true, h = -2 }
eq(VoxelLevels.shape(info, water, 4, 2, map).h, -2, "walking under: the water")
over = true
eq(VoxelLevels.shape(info, water, 4, 2, map).h, 32, "walking over: the deck")
over = false

local S = { skip = {}, ground = {}, objectQuads = {}, grassQuads = {} }
VoxelLevels.lift(S, map)
local key = function(tx, ty) return (ty + 64) * 4096 + (tx + 64) end
eq(S.skip[key(4, 2)], true, "the deck's tiles are claimed")
eq(S.ground[key(4, 2)], 0x14, "with the river's water under them")
local top, sides = 0, 0
for _, q in ipairs(S.objectQuads) do
  if q.cartDeck then
    if q[1][2] == 32 and q[3][2] == 32 then top = top + 1 else sides = sides + 1 end
  end
end
eq(top, 4, "a deck top on each of the cell's four tiles")
eq(sides, 4, "and its open north and south sides")

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
