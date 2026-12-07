-- Playtest (2026-12-07, "when you walk on the Bell Tower's roof you float,
-- and the stairs float too"): the Bell Tower's roof
-- (TIN_TOWER_ROOF) in 3D.
--
-- Gmarc's mod stands everyone on that map 48 px up (Gen2.groundHeightAt
-- answers 48 for any cell of TIN_TOWER_ROOF) and raises his roof to meet
-- them, but only on Crystal's tileset (TinTowerInterior.at asks for
-- TILESET_TOWER): Polished draws the roof with TILESET_SPROUT_TOWER, so the
-- roof kept its plain heights, the walkway lay on the floor and the player
-- floated 48 px over it.
--
-- Here, on that map alone, the roof is raised to meet them: the walkway
-- along the ridge (with its stairs down and the ridge's ends) lies flat
-- `TOP` px up, where Gen2.groundHeightAt already stands the player, and
-- the roof falls away from it on both sides, `STEP` px lower a tile
-- column, never under `LOW`.  The sky round the roof stays at the floor.
local VoxelTinRoof = {}

local top = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".")
local VoxelRooms = require(top .. ".compat.VoxelRooms")

VoxelTinRoof.MAP = "TIN_TOWER_ROOF"
-- The walkway's tile columns (cells 6 and 7).
VoxelTinRoof.X0, VoxelTinRoof.X1 = 12, 15
VoxelTinRoof.TOP = 48
VoxelTinRoof.STEP = 3
VoxelTinRoof.LOW = 12
-- The sky round the roof: $01, and the roof's slanted edge against it.
VoxelTinRoof.SKY_TILES = { [0x01] = true, [0x120] = true, [0x121] = true, [0x122] = true, [0x123] = true,
  [0x124] = true }

-- Playtest (2026-12-07, "these square floors should be floors, with no
-- height"): the floors' lattice of timber ($03 $0b $1a
-- $1b, with the white edges $46 $47 $56 $57) stood as 16 px boxes.
-- Gmarc sinks it into a shaft on Crystal's tileset (TinTowerInterior's
-- pits, again only for TILESET_TOWER); here it lies flat as the floor, on
-- the tower's floors (TIN_TOWER_2F and up, not the roof).
VoxelTinRoof.LATTICE = { [0x03] = true, [0x0b] = true, [0x1a] = true, [0x1b] = true,
  [0x46] = true, [0x47] = true, [0x56] = true, [0x57] = true }
VoxelTinRoof.MIRRORED = 0x1000

function VoxelTinRoof.isFloor(id)
  return type(id) == "string" and id:match("^TIN_TOWER_%d+F$") ~= nil and id ~= "TIN_TOWER_1F"
end

local function idOf(map) return map and (map.id or (map.def and map.def.id)) end

-- The height of tile (tx, ty) whose source tile is `src`: `TOP` on the
-- walkway, the roof lower a column away from it; nil for the sky.
function VoxelTinRoof.heightAt(tx, src)
  if VoxelTinRoof.SKY_TILES[src] then return nil end
  local d = math.max(0, VoxelTinRoof.X0 - tx, tx - VoxelTinRoof.X1)
  return math.max(VoxelTinRoof.LOW, VoxelTinRoof.TOP - VoxelTinRoof.STEP * d)
end

function VoxelTinRoof.install(V)
  local okT, TileShape = pcall(V.require, "TileShape")
  if not (okT and type(TileShape) == "table" and type(TileShape.at) == "function") then return false end
  if TileShape.cartTinRoofWrapped then return true end
  local at = TileShape.at
  TileShape.at = function(map, shapes, tile, tx, ty)
    local s = at(map, shapes, tile, tx, ty)
    local id = idOf(map)
    if type(s) ~= "table" then return s end
    if VoxelTinRoof.isFloor(id) then
      local src = VoxelRooms.source(map, tx, ty)
      if src and VoxelTinRoof.LATTICE[src % VoxelTinRoof.MIRRORED] then return VoxelRooms.withH(s, 0, true) end
      return s
    end
    if id ~= VoxelTinRoof.MAP then return s end
    local def = map.def
    if not def or tx < 0 or ty < 0 or tx >= def.width * 4 or ty >= def.height * 4 then return s end
    local h = VoxelTinRoof.heightAt(tx, VoxelRooms.source(map, tx, ty))
    if not h then return s end
    -- the stairs down lie painted on the walkway, as in 2D: a stairwell
    -- would open under the walkway's floor, 48 px below it
    if s.art == "stair" or tostring(s.class):find("^stair") then
      s = shapes and shapes.classes and shapes.classes.ground or s
    end
    return VoxelRooms.withH(s, h, true)
  end
  TileShape.cartTinRoofWrapped = true
  return true
end

return VoxelTinRoof
