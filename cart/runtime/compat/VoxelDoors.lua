-- Playtest (2026-11-24): the player walked on top of Route 43 Gate's doors
-- in 3D.
--
-- A gate's doors are cut into its back wall: the door cells are warps the
-- player walks into, but Gmarc's Crystal profile gives the door tiles his
-- gate_wall class (16 px), so Gen2.groundHeightAt lifted whoever stood in a
-- door onto the top of the wall, on the step in and on the arrival before
-- the step out.
--
-- The cart answers, for a warp cell drawn raised, the height of the floor
-- the player walks to it from: the highest of its walkable neighbours that
-- are not warps themselves, when every one of them is lower than the warp.
-- A warp on a raised floor (a mountain level's ladder or cave mouth) has a
-- neighbour at that height and keeps it.
local VoxelDoors = {}

local SIDES = { { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } }

-- The height a warp cell at (cx, cy) stands at, given `h` (the mod's answer
-- for it) and `ground(x, y)` for the other cells.  `map` needs warpAt,
-- inBounds and isWalkable (src/world/gen2/Map.lua).
function VoxelDoors.height(map, cx, cy, h, ground)
  if type(h) ~= "number" or h <= 0 then return h end
  if not (map and map.warpAt and map:warpAt(cx, cy)) then return h end
  local high
  for _, d in ipairs(SIDES) do
    local x, y = cx + d[1], cy + d[2]
    if map:inBounds(x, y) and not map:warpAt(x, y) and map:isWalkable(x, y) then
      local g = ground(x, y)
      if type(g) == "number" and (high == nil or g > high) then high = g end
    end
  end
  if high == nil or high >= h then return h end
  return high
end

-- Wraps the mod's Gen2.groundHeightAt (V: the mod's exported lib).
function VoxelDoors.install(V)
  local ok, Gen2 = pcall(V.require, "Gen2")
  if not (ok and type(Gen2) == "table" and type(Gen2.groundHeightAt) == "function") then return false end
  if Gen2.cartDoorsWrapped then return true end
  local original = Gen2.groundHeightAt
  -- The answer before this wrap, for drivers that compare.
  VoxelDoors.original = original
  Gen2.groundHeightAt = function(map, shapes, cx, cy)
    local h = original(map, shapes, cx, cy)
    if not (map and map.warpAt and map.isWalkable and map.inBounds) then return h end
    return VoxelDoors.height(map, cx, cy, h, function(x, y) return original(map, shapes, x, y) end)
  end
  Gen2.cartDoorsWrapped = true
  return true
end

return VoxelDoors
