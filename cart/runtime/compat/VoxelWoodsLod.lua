-- 2D vs 3D audit (2026-12-01): the woods the cart models tree by tree (the
-- Safari Zone's, the National Park's, the Noisy Forest's, Faraway Island's
-- jungle: voxel/props.lua, `lod = true`) cost five thousand faces a tree, and
-- a wood is a thousand trees.
--
-- Gmarc's mod already has a cheaper tree for the ones nobody walks near
-- (BorderTreeLOD: 2 px voxels, the same colours), but only for his own trees
-- and only past the map's edge.  This gives it to the cart's woods too, and
-- inside the map: a tree with no cell a person can stand or surf on within
-- two cells of it is a far tree.
local VoxelWoodsLod = {}

VoxelWoodsLod.REACH = 2

-- Whether the model at tx, ty (bw x bh tiles) is deep in the wood.
-- `open(cx, cy)`: true for a cell a person can be on, false for one nobody
-- can, nil past the map (the mod's own rule answers there).
function VoxelWoodsLod.deep(tx, ty, bw, bh, open, reach)
  reach = reach or VoxelWoodsLod.REACH
  local x0, y0 = math.floor(tx / 2) - reach, math.floor(ty / 2) - reach
  local x1, y1 = math.floor((tx + bw - 1) / 2) + reach, math.floor((ty + bh - 1) / 2) + reach
  for cy = y0, y1 do
    for cx = x0, x1 do
      if open(cx, cy) ~= false then return false end
    end
  end
  return true
end

local function opener(map)
  local W, H = (map.def.width or 0) * 2, (map.def.height or 0) * 2
  return function(cx, cy)
    if cx < 0 or cy < 0 or cx >= W or cy >= H then return nil end
    return (map:isWalkableCell(cx, cy) or map:isWaterCell(cx, cy)) and true or false
  end
end

function VoxelWoodsLod.install(V)
  local okB, Buildings = pcall(V.require, "Buildings")
  local okL, Lod = pcall(V.require, "BorderTreeLOD")
  if not (okB and okL and type(Buildings) == "table" and type(Lod) == "table") then return false end
  if type(Buildings.build) ~= "function" or type(Lod.eligible) ~= "function"
      or type(Lod.distant) ~= "function" then
    return false
  end
  if Lod.cartWoodsWrapped then return true end
  Lod.cartWoodsWrapped = true
  -- The map being built and the model being asked about: the mod asks
  -- `eligible(t)` and then `distant(...)` for the same placement.
  local map, asked = nil, nil
  local build = Buildings.build
  Buildings.build = function(S, m, ...)
    local before = map
    map = (type(m) == "table" and m.def and m.isWalkableCell and m.isWaterCell) and m or nil
    local a, b, c = build(S, m, ...)
    map = before
    return a, b, c
  end
  local eligible = Lod.eligible
  Lod.eligible = function(t)
    asked = t
    return eligible(t)
  end
  local distant = Lod.distant
  Lod.distant = function(tx, ty, bw, bh, ...)
    if distant(tx, ty, bw, bh, ...) then return true end
    if not (map and asked and asked.lodTree == true and tostring(asked.id):find("^gleaming_prop_")) then
      return false
    end
    return VoxelWoodsLod.deep(tx, ty, bw, bh, opener(map))
  end
  return true
end

return VoxelWoodsLod
