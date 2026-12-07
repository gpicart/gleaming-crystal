-- The flat ground past the edge of the snow and ice caves, for Gmarc's Gen 2
-- Voxel Mod (installed by compat/Voxel.lua when the mod is there).
--
-- Seafoam Islands and Ice Path 1F border on block $09 of TILESET_ICE_PATH,
-- plain ice floor.  Past the map there is no collision, so the mod's
-- fallback read the border as wall and stood it up as a row of pale slabs
-- along the map's edge (3D suspects review 2026-11-19, cases 115, 168, 203
-- and 690).  The same tiles are walls inside these maps, so they cannot be
-- pinned: the mod's map-local shapes (`def.voxelShapes`, lib/TileShape.lua's
-- TileShape.at) draw only the outside flat and leave the map's own cells to
-- the tileset's shapes.
local VoxelEdges = {}

VoxelEdges.MAPS = {
  "SEAFOAM_ISLANDS_B1F", "SEAFOAM_ISLANDS_B2F", "SEAFOAM_ISLANDS_B3F", "SEAFOAM_ISLANDS_B4F",
  "ICE_PATH_1F", "ICE_ISLAND",
  -- The shrine roofs' battlefields border on the sea, which stood up as a
  -- wall of water past the map's edge (gpicart 2026-11-20).
  "CART_GYM_FIELD_FIRE_ISLAND", "CART_GYM_FIELD_LIGHTNING_ISLAND",
  -- Celadon Mansion's floors border on its dark block $00, whose tile $10
  -- is the roof's stairwell too (voxel/celadon_mansion.lua): the dark past
  -- the walls stood as a grid of stairwells (playtest 2026-12-01).
  "CELADON_MANSION_1F", "CELADON_MANSION_2F", "CELADON_MANSION_3F",
}

-- The shape of a cell past the edge: ground, flat, at the floor.
VoxelEdges.FLAT = { class = "ground", base = "ground", h = 0, art = "flat", flat = true, authored = true }

-- Sets the outside of each map of `maps` (data.gen2Maps) to FLAT, keeping
-- any map-local shapes a map already has.  Returns how many it set.
function VoxelEdges.install(maps)
  local n = 0
  if type(maps) ~= "table" then return n end
  for _, id in ipairs(VoxelEdges.MAPS) do
    local def = maps[id]
    if type(def) == "table" then
      def.voxelShapes = def.voxelShapes or {}
      if def.voxelShapes.outside == nil then
        def.voxelShapes.outside = VoxelEdges.FLAT
        n = n + 1
      end
    end
  end
  return n
end

-- Playtest (2026-12-01, full 2D/3D audit): the sea past the edge of a map.
-- The engine's Map:isWaterCell answers false for every cell out of bounds,
-- so the mod never read the border block as water: where the tileset's
-- profile does not pin the water tile (Kanto's and the Indigo sheet's sea:
-- Routes 12 to 21, the Uraga Channel, Lucky Island, Navel Rock), the sea
-- past the map stood up as a 16 px slab all along its edge.
--
-- `map`'s cell collision border-extends (Map:cellCollision reads the
-- border block out of bounds): a tile past the edge whose cell is water
-- there is water, at the level of the water inside.

-- Whether tile tx, ty is past `map`'s edge on a water cell of its border.
-- `isWater(byte)`: the engine's Permissions.isWater.
function VoxelEdges.seaPast(map, tx, ty, isWater)
  if type(map) ~= "table" or type(map.cellCollision) ~= "function" then return false end
  local w, h = (map.widthCells or 0) * 2, (map.heightCells or 0) * 2
  if w == 0 or h == 0 then return false end
  if tx >= 0 and ty >= 0 and tx < w and ty < h then return false end
  return isWater(map:cellCollision(math.floor(tx / 2), math.floor(ty / 2))) and true or false
end

-- Wraps the mod's TileShape.at: the sea past a map's edge is water.  A map
-- with a border block of its own in the mod's profile (`borderBlocks`) is
-- left alone: its ring is not the block the collision answers for.
function VoxelEdges.installSea(V, isWater)
  local ok, TileShape = pcall(V.require, "TileShape")
  if not (ok and type(TileShape) == "table" and type(TileShape.at) == "function") then return false end
  if TileShape.cartSeaWrapped then return true end
  local at = TileShape.at
  TileShape.at = function(map, shapes, tile, tx, ty)
    local s = at(map, shapes, tile, tx, ty)
    local water = shapes and shapes.classes and shapes.classes.water
    if water and s ~= water and not (shapes.borderBlocks and shapes.borderBlocks[map.id] ~= nil)
        and VoxelEdges.seaPast(map, tx, ty, isWater) then
      return water
    end
    return s
  end
  TileShape.cartSeaWrapped = true
  return true
end

return VoxelEdges
