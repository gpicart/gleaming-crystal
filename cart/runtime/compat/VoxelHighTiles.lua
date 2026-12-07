-- The cart's pinned tiles past id 255 (playtest 2026-12-01: Olivine's south
-- pier and the rocks along it stood as walls of water up to 48 px).
--
-- The mod's API takes tile ids 0..255 (lib/ProfileExtensions.lua), but a
-- converted record with more than 256 tiles numbers some drawn tiles past
-- 255: Olivine's variant of Johto modern has 330, and the pier's planks,
-- its edge posts and the sea rocks are among them.  Those fell to
-- TileShape.forMap's guess, a 16 px wall, and the volume pass read the long
-- columns of them up to 48 px.  This wraps TileShape.forMap and gives those
-- ids the class the cart's shape file pins on their source tile
-- (VoxelShapes.entry's third value, by the record's voxel id).
local VoxelHighTiles = {}

-- `shapes` is TileShape.forMap's table for one tileset, `high` that
-- tileset's { [id] = class }.  A class the mod does not know is left out.
-- Returns how many ids took a class.
function VoxelHighTiles.apply(shapes, high)
  local n = 0
  for id, class in pairs(high or {}) do
    local canonical = shapes.classes and shapes.classes[class]
    if canonical then
      local s = {}
      for k, v in pairs(canonical) do s[k] = v end
      s.authored = true
      shapes[id] = s
      n = n + 1
    end
  end
  return n
end

-- V: the mod's lib; byTileset: { [voxel tileset id] = { [id] = class } }.
function VoxelHighTiles.install(V, byTileset)
  if type(byTileset) ~= "table" or not next(byTileset) then return false end
  local TileShape = V.require("TileShape")
  if type(TileShape) ~= "table" or type(TileShape.forMap) ~= "function" then return false end
  VoxelHighTiles.byTileset = byTileset
  if TileShape.cartHighWrapped then return true end
  local forMap = TileShape.forMap
  TileShape.forMap = function(map, ...)
    local shapes = forMap(map, ...)
    local id = type(map) == "table" and type(map.tileset) == "table" and map.tileset.id
    local high = id and VoxelHighTiles.byTileset[id]
    if high and type(shapes) == "table" and not shapes.cartHigh then
      shapes.cartHigh = true
      VoxelHighTiles.apply(shapes, high)
    end
    return shapes
  end
  TileShape.cartHighWrapped = true
  if type(TileShape.invalidate) == "function" then pcall(TileShape.invalidate) end
  return true
end

return VoxelHighTiles
