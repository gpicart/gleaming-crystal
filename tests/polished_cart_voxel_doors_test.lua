-- Doors in a wall in 3D: compat/VoxelDoors.lua answers a raised warp cell
-- the height of the floor in front of it (Route 43 Gate's doors lifted the
-- player onto the wall).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local VoxelDoors = dofile("cart/runtime/compat/VoxelDoors.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- A 4x3 room: a wall (16) along row 0 with two door warps at (1,0) and (2,0),
-- floor (0) below.  `walk` and `heights` are keyed "x,y".
local function room(heights, warps, walls)
  local m = { W = 4, H = 3 }
  function m:inBounds(x, y) return x >= 0 and y >= 0 and x < self.W and y < self.H end
  function m:warpAt(x, y) return warps[x .. "," .. y] end
  function m:isWalkable(x, y) return not walls[x .. "," .. y] end
  local Gen2 = { groundHeightAt = function(_, _, x, y) return heights[x .. "," .. y] or 0 end }
  return m, Gen2
end

do
  local heights = { ["0,0"] = 16, ["1,0"] = 16, ["2,0"] = 16, ["3,0"] = 16 }
  local warps = { ["1,0"] = { index = 1 }, ["2,0"] = { index = 2 } }
  local walls = { ["0,0"] = true, ["3,0"] = true }
  local map, Gen2 = room(heights, warps, walls)
  eq(VoxelDoors.install({ require = function() return Gen2 end }), true, "installed")
  eq(VoxelDoors.install({ require = function() return Gen2 end }), true, "installed once")
  eq(Gen2.groundHeightAt(map, {}, 1, 0), 0, "a door in the wall: the floor in front")
  eq(Gen2.groundHeightAt(map, {}, 2, 0), 0, "the other door too")
  eq(Gen2.groundHeightAt(map, {}, 0, 0), 16, "the wall keeps its height")
  eq(Gen2.groundHeightAt(map, {}, 1, 1), 0, "the floor stays floor")
end

do
  -- A ladder on a raised floor: every walkable neighbour is raised too.
  local heights = {}
  for x = 0, 3 do for y = 0, 2 do heights[x .. "," .. y] = 24 end end
  local map, Gen2 = room(heights, { ["1,1"] = { index = 1 } }, {})
  VoxelDoors.install({ require = function() return Gen2 end })
  eq(Gen2.groundHeightAt(map, {}, 1, 1), 24, "a warp on a raised floor keeps its height")
end

do
  -- A ladder at a plateau's edge: raised floor on one side, low floor on the other.
  local heights = { ["1,1"] = 24, ["0,1"] = 24, ["2,1"] = 0, ["1,0"] = 24, ["1,2"] = 0 }
  local map, Gen2 = room(heights, { ["1,1"] = {} }, {})
  VoxelDoors.install({ require = function() return Gen2 end })
  eq(Gen2.groundHeightAt(map, {}, 1, 1), 24, "a warp at a plateau's edge keeps the plateau's height")
end

do
  -- A raised warp with no walkable neighbour but other warps keeps its height.
  local heights = { ["1,0"] = 16, ["2,0"] = 16 }
  local map, Gen2 = room(heights, { ["1,0"] = {}, ["2,0"] = {} },
    { ["0,0"] = true, ["3,0"] = true, ["1,1"] = true, ["2,1"] = true })
  VoxelDoors.install({ require = function() return Gen2 end })
  eq(Gen2.groundHeightAt(map, {}, 1, 0), 16, "nowhere to walk from: unchanged")
end

print(("voxel doors: %d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
