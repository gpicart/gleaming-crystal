-- Playtest (2026-12-02): on Celadon Mansion's roof the player walked on top
-- of a grey block beside the penthouse in 3D.
--
-- The grey strip there is the penthouse's shadow painted on the floor
-- (Polished's tile $47), and the player walks on it in 2D.  voxel/inherit.lua
-- gives $47 Gmarc's TILESET_MANSION class mansion_roof (a 24 px wall top),
-- which is right everywhere else the tile is drawn: the roof's stairwells,
-- the Mansion's floors, Silph Co.'s walls.  So the tile cannot be pinned flat.
--
-- This wraps the mod's TileShape.at (the one entry the mesher and the
-- actors' ground height both read): on the maps listed, a tile of one of the
-- listed classes lies flat when the player can walk on its cell.  The same
-- tile on a blocked cell keeps its height.
local VoxelWalkFlat = {}

-- Map id -> the classes (as TileShape.at names them) that lie flat on the
-- map's walkable cells.
--
-- A sweep of every map (walkable cells the 3D lifts, 2026-12-02) found the
-- same thing elsewhere: a piece of furniture drawn a row taller than the
-- cells it blocks, the player standing on its top in the row in front.
-- The mart counters' front, the Radio Tower's desks, the PokeCom Center
-- office's counters, Goldenrod Dept. Store's roof railing (its back row is
-- walked along) and the link rooms' table (32 px slabs over the floor the
-- players stand on).
VoxelWalkFlat.MAPS = {
  CELADON_MANSION_ROOF = { gleaming_mansion_roof = true },
  CELADON_DEPT_STORE_2F = { gleaming_mart_counter = true },
  CELADON_DEPT_STORE_3F = { gleaming_mart_counter = true },
  CELADON_HOME_DECOR_STORE_1F = { gleaming_mart_counter = true },
  RADIO_TOWER_2F = { gleaming_radio_partition = true },
  RADIO_TOWER_4F = { gleaming_radio_partition = true },
  RADIO_TOWER_5F = { gleaming_radio_partition = true },
  LAV_RADIO_TOWER_1F = { gleaming_radio_partition = true },
  LAV_RADIO_TOWER_2F = { gleaming_radio_partition = true },
  LAV_RADIO_TOWER_4F = { gleaming_radio_partition = true },
  LAV_RADIO_TOWER_5F = { gleaming_radio_partition = true },
  HAUNTED_RADIO_TOWER_2F = { gleaming_radio_partition = true },
  GOLDENROD_POKECOM_CENTER_OFFICE = { counter = true },
  GOLDENROD_DEPT_STORE_ROOF = { fence = true },
  TRADE_CENTER = { gleaming_tall_wall = true },
  COLOSSEUM = { gleaming_tall_wall = true },
}

-- The flat floor a walkable cell gets when the tileset has no ground class.
VoxelWalkFlat.FLAT = { class = "ground", base = "ground", h = 0, art = "flat", flat = true, authored = true }

-- The shape tile tx, ty of `map` takes, given `s` (the mod's answer).
-- `map` needs id, widthCells, heightCells and isWalkableCell
-- (src/world/gen2/Map.lua).
function VoxelWalkFlat.shape(map, shapes, s, tx, ty)
  if type(s) ~= "table" or not s.h or s.h <= 0 then return s end
  local classes = type(map) == "table" and VoxelWalkFlat.MAPS[map.id]
  if not (classes and classes[s.class]) then return s end
  if tx < 0 or ty < 0 or tx >= (map.widthCells or 0) * 2 or ty >= (map.heightCells or 0) * 2 then return s end
  if type(map.isWalkableCell) ~= "function" or not map:isWalkableCell(math.floor(tx / 2), math.floor(ty / 2)) then
    return s
  end
  return shapes and shapes.classes and shapes.classes.ground or VoxelWalkFlat.FLAT
end

-- Wraps the mod's TileShape.at (V: the mod's exported lib).
function VoxelWalkFlat.install(V)
  local ok, TileShape = pcall(V.require, "TileShape")
  if not (ok and type(TileShape) == "table" and type(TileShape.at) == "function") then return false end
  if TileShape.cartWalkFlatWrapped then return true end
  local at = TileShape.at
  TileShape.at = function(map, shapes, tile, tx, ty)
    return VoxelWalkFlat.shape(map, shapes, at(map, shapes, tile, tx, ty), tx, ty)
  end
  TileShape.cartWalkFlatWrapped = true
  return true
end

return VoxelWalkFlat
