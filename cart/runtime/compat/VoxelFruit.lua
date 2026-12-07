-- Playtest (2026-11-17): in 3D a fruit tree's fruit floated high over
-- the tree.  The fruit is an object on the tree's cell (FruitTrees.lua:
-- a 16x16 card with only the fruit drawn, at the facing's offset), and the
-- mod stands every card on its cell's ground height, which for a tree cell
-- is the tree class's full height (32 px), so the card stood on the
-- tree's top and the fruit hovered over the small fruit-tree model.
--
-- The cart answers a lower ground for the cells that hold a fruit object
-- (Gmarc's Gen2.groundHeightAt, wrapped at run time), so the fruit's
-- bottom sits about FRUIT_TOP px up, on the crown's front.  Only those
-- cells: nobody can stand on a tree, and the battle arena never picks one.
local VoxelFruit = {}

-- How high a fruit's lowest pixel should sit, and where it is on the card
-- (FruitTrees.KINDS: the berry's tile at y 10 reaches the card's bottom
-- row, the apricorn's at y 0 ends 8 rows up).  Playtest (2026-11-17): the
-- fruit trees are the cart's round tree, 19 px tall (runtime/voxel/
-- props.lua): a berry sits on the crown's front; an apricorn, at the top
-- of its card, leans back with the card into the crown, so it sits on the
-- crown's top instead.
VoxelFruit.FRUIT_TOP = { BERRY = 10, APRICORN = 16 }
VoxelFruit.CARD_LIFT = { BERRY = 0, APRICORN = 8 }

local function kindOf(obj)
  local s = obj.cartFruitSprite
  if type(s) ~= "string" then return nil end
  return s:match("^SPRITE_CART_FRUIT_(.+)$")
end

-- def -> { [cy * 4096 + cx] = ground height } for its fruit objects.
local cache = setmetatable({}, { __mode = "k" })
function VoxelFruit.cells(def)
  if type(def) ~= "table" then return nil end
  local cells = cache[def]
  if cells ~= nil then return cells or nil end
  cells = false
  for _, obj in ipairs(def.objects or {}) do
    local kind = obj.cartFruitTree ~= nil and kindOf(obj)
    if kind and type(obj.x) == "number" and type(obj.y) == "number" then
      cells = cells or {}
      local lift = VoxelFruit.CARD_LIFT[kind] or 0
      local top = VoxelFruit.FRUIT_TOP[kind] or VoxelFruit.FRUIT_TOP.BERRY
      cells[obj.y * 4096 + obj.x] = math.max(0, top - lift)
    end
  end
  cache[def] = cells
  return cells or nil
end

function VoxelFruit.heightAt(map, cx, cy)
  local cells = map and VoxelFruit.cells(map.def)
  return cells and cells[cy * 4096 + cx] or nil
end

-- On a map with mountain floors (compat/VoxelLevels.lua) a tree stands on
-- its floor, so the fruit's height is over that floor, not over 0.
local top = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".")
function VoxelFruit.floorAt(map, cx, cy)
  local ok, VoxelLevels = pcall(require, top .. ".compat.VoxelLevels")
  local info = ok and VoxelLevels.forMap(map)
  if not info then return 0 end
  local _, h = VoxelLevels.heightAt(info, cx * 2, cy * 2)
  return h or 0
end

-- Wraps the mod's Gen2.groundHeightAt (V: the mod's exported lib).
function VoxelFruit.install(V)
  local ok, Gen2 = pcall(V.require, "Gen2")
  if not (ok and type(Gen2) == "table" and type(Gen2.groundHeightAt) == "function") then return false end
  if Gen2.cartFruitWrapped then return true end
  local original = Gen2.groundHeightAt
  Gen2.groundHeightAt = function(map, shapes, cx, cy)
    local h = VoxelFruit.heightAt(map, cx, cy)
    if h then return h + VoxelFruit.floorAt(map, cx, cy) end
    return original(map, shapes, cx, cy)
  end
  Gen2.cartFruitWrapped = true
  return true
end

return VoxelFruit
