-- Route 45 in 3D (playtest 2026-12-07, cart/runtime/voxel/mountain_levels.lua):
-- the route climbs down from Blackthorn City in terraces, one step a jump
-- ledge, and Blackthorn stands at the top of them; the rock no path reaches
-- rises in peaks while the rims and the cells a ledge jumps keep their own
-- heights (`peaks.rockOnly`, compat/VoxelLevels.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local data = require("cart.runtime.voxel.mountain_levels")
local VoxelLevels = require("cart.runtime.compat.VoxelLevels")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- The group: Blackthorn (Route 45's only other end) solved with the route.
local grouped = false
for _, g in ipairs(data.groups) do
  if #g == 2 and g[1] == "BLACKTHORN_CITY" and g[2] == "ROUTE_45" then grouped = true end
end
eq(grouped, true, "Blackthorn City and Route 45 are solved as one grid")
local r45 = data.maps.ROUTE_45 or {}
eq(r45.solveReached, true, "Route 45: only the floors the player reaches")
eq(r45.floor0, nil, "Route 45: no floor0 (the exit to Route 46 is the 0)")
eq((data.maps.BLACKTHORN_CITY or {}).solveReached, true, "Blackthorn: only the floors the player reaches")
local at = {}
for _, p in ipairs(r45.pins or {}) do at[p[1] .. "," .. p[2]] = p[3] end
eq(at["14,0"], 208, "the top floor, at Blackthorn's seam")
eq(at["0,78"], 0, "the floor at the exit to Route 46")
eq(at["11,0"], 192, "the river at the seam: Blackthorn's pond")
-- every ledge is a step down: the floors under the first ledges
eq(at["14,10"] < at["14,0"], true, "the grass under the first ledge is lower")
eq(at["12,16"] < at["14,10"], true, "and the pocket under the next one lower still")

-- the river steps down beside the terraces instead of under a bridge
local steps = {}
for _, b in ipairs(r45.waterAt or {}) do steps[#steps + 1] = b[5] end
eq(#steps >= 3, true, "the river has water steps of its own")
for i = 2, 3 do eq(steps[i] < steps[i - 1], true, "each water step lower than the last (" .. i .. ")") end

-- `rockOnly` peaks: a 4x1 strip, a walked floor (warp) at cell 0, a rim
-- (wall) at 1, rock (land no path reaches) at 2 and 3.
local coll = { [0] = 0, [1] = 7, [2] = 0, [3] = 0 }
local map = {
  def = { id = "CART_TEST_PEAKS", width = 2, height = 0.5, warps = { { x = 0, y = 0 } }, objects = {},
    connections = {}, blocks = { 1, 1 } },
  cellCollision = function(_, x, y) return y == 0 and coll[x] or nil end,
}
local info = { W = 4, H = 1, floor = { [0] = 0 } }
local cfg = { first = 16, step = 12, max = 80, jag = 0, front = 16 }
local all = VoxelLevels.peaks(info, map, cfg)
eq(all[1], 16, "plain peaks: the rim rises too")
cfg.rockOnly = true
local rock = VoxelLevels.peaks(info, map, cfg)
eq(rock[1], nil, "rockOnly: the rim keeps its own height")
eq(rock[2], 28, "rockOnly: the rock beside it rises")
eq(rock[3], 40, "and keeps rising away from the floor")

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
