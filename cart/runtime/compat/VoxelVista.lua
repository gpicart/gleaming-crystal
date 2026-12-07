-- A view drawn into a map, for Gmarc's Gen 2 Voxel Mod (installed by
-- compat/VoxelBattle.lua beside the mountain levels).
--
-- Snowtop Mountain's summit looks north over Olivine City: Polished draws
-- the town below as a picture beyond the summit's edge ("I can see Olivine
-- City from here!"), walkable floor nobody reaches.  The mod laid it out
-- flat at the summit's own height, a town the size of the player beside the
-- peak (gpicart 2026-11-19).  Here the picture sinks far below the edge, so
-- it reads as a landscape seen from above.
--
-- The picture's sea is walkable floor too (no water collision), so the mod
-- drew it as flat ground: a purple plain with no waves or reflections
-- (gpicart 2026-11-24).  The view's sea tiles take the mod's water class
-- instead, sunk with the rest, so its reflective pass draws them.
--
-- Playtest (2026-11-27): seen from the summit the picture was still a flat
-- drawing, the lighthouse a painting on the ground.  The town is now the
-- real Olivine City's 3D scene, the same models the player walks among
-- there, built as one more neighbour of the summit's map, turned half round
-- (the sea far off, as the picture draws it), at 60% and sunk under the
-- edge.  The picture sinks out of sight under it (`hide`).  The scene draws
-- every neighbour at Mat4.translate(nb.ox, 0, nb.oy); the town's record
-- carries an offset no map ever has, and that one call answers the town's
-- placement instead.  The engine's own neighbour list (which the 2D draws)
-- never sees the town: the 3D gets a copy of it.
local VoxelVista = {}

-- Map id -> { rows = tile rows from the top that are the view, drop = px,
-- water = the view's sea tiles (cart ids) }.
VoxelVista.MAPS = {
  -- 0x03 the open sea, 0x3b 0x52 its edges by the shore: the tiles
  -- Polished animates with AnimateTinyWaterTile.
  SNOWTOP_MOUNTAIN_OUTSIDE = { rows = 56, drop = 160, water = { [0x03] = true, [0x3b] = true, [0x52] = true },
    -- the town under the view: its id, scale, the x (px) its middle stands
    -- at, `turn` = half round; its near edge lies on the view's south edge
    town = { id = "OLIVINE_CITY", scale = 0.6, x = 256, turn = true }, hide = 3000 },
}

-- The neighbour offsets that mean "the town of map id": no map stands there.
local SENTINEL_X, SENTINEL_Z = -987654.5, -987654.25
-- Maps whose town is drawn (the picture then sinks by `hide`).
VoxelVista.towns = {}

local copies = setmetatable({}, { __mode = "k" })
local OUTSIDE = { class = "ground", base = "ground", art = "flat", flat = true, authored = true }

-- `s` (the mod's shape for tile `tile` at tx, ty) lowered into the view,
-- or nil when the tile is not in one.  `water` is the mod's water class
-- (its shapes.classes.water), which the view's sea tiles take.
function VoxelVista.shape(map, s, tx, ty, tile, water)
  local id = map and (map.id or (map.def and map.def.id))
  local v = id and VoxelVista.MAPS[id]
  if not v or ty >= v.rows then return nil end
  if ty < 0 or tx < 0 or (map.widthCells and tx >= map.widthCells * 2) then
    s = OUTSIDE
  elseif v.water and type(tile) == "number" and v.water[tile % 0x1000] and type(water) == "table" then
    s = water
  end
  if type(s) ~= "table" then return nil end
  local drop = (VoxelVista.towns[id] and v.hide) or v.drop
  local per = copies[s]
  if not per then per = {}; copies[s] = per end
  local c = per[drop]
  if not c then
    c = {}
    for k, val in pairs(s) do c[k] = val end
    -- water too, level with the picture: its usual recess below the shore
    -- stood as a ledge under Polished's pale horizon band at the far edge
    c.h = -drop
    c.flat, c.art, c.authored = true, "flat", true
    per[drop] = c
  end
  return c
end

-- The town's model matrix (Mat4: the mod's): scaled, turned about its
-- middle, its near edge on the view's south edge, `drop` px down.  `def`:
-- the town map's def (width, height in blocks of 32 px).
function VoxelVista.townMatrix(v, def, Mat4)
  local t = v.town
  local k = t.scale or 1
  local W, H = def.width * 32, def.height * 32
  local zMid = v.rows * 8 - H * k / 2
  return Mat4.mul(Mat4.translate(t.x or 0, -v.drop, zMid),
    Mat4.mul(Mat4.rotateY(t.turn and math.pi or 0),
      Mat4.mul(Mat4.scale(k, k, k), Mat4.translate(-W / 2, 0, -H / 2))))
end

-- `list` (the summit's neighbours) with the town after them, as a copy;
-- `town` the town's neighbour record, or nil to leave the list as it is.
local listCopies = setmetatable({}, { __mode = "k" })
function VoxelVista.withTown(list, town)
  if not town then return list end
  list = list or {}
  if list.cartVista then return list end
  local c = listCopies[list]
  if not c or c[#c] ~= town then
    c = { cartVista = true, __gen2maps = list.__gen2maps }
    for i, nb in ipairs(list) do c[i] = nb end
    c[#c + 1] = town
    listCopies[list] = c
  end
  return c
end

-- The town's neighbour record for the summit's map (state: the world the
-- scene draws), built once.  Map.new: the engine's map constructor.
local towns = {}
local function townFor(state, MapNew)
  local id = state and state.map and state.map.id
  local v = id and VoxelVista.MAPS[id]
  if not (v and v.town and VoxelVista.towns[id]) then return nil end
  local rec = towns[id]
  if rec == nil then
    rec = false
    local def = state.maps and state.maps[v.town.id]
    local tset = def and state.tilesets and state.tilesets[def.tileset]
    if def and tset then
      local ok, map = pcall(MapNew, def, tset)
      if ok and map then
        -- its own id: the mod caches meshes and scenes by map id, and the
        -- real town's (when the player stands there) stays its own
        map.id = v.town.id .. "_VISTA"
        rec = { id = v.town.id, map = map, ox = SENTINEL_X, oy = SENTINEL_Z, cartVistaOf = id }
      end
    end
    towns[id] = rec
  end
  return rec or nil
end

-- Draws each view's town (V: the mod's lib).  False when the scene's
-- entries are not there; the picture then stays in its place.
local function installTown(V)
  local okG, Gen2 = pcall(V.require, "Gen2")
  local okM, Mat4 = pcall(V.require, "Mat4")
  local okS, VoxelScene = pcall(V.require, "VoxelScene")
  local okN, Map = pcall(require, "src.world.Map")
  if not (okG and okM and okS and okN and type(Gen2) == "table" and type(Gen2.neighborsOf) == "function"
          and type(Mat4) == "table" and type(Mat4.translate) == "function" and type(VoxelScene) == "table"
          and type(VoxelScene.prefetch) == "function" and type(VoxelScene.render) == "function"
          and type(Map) == "table" and type(Map.new) == "function") then
    return false
  end
  local current
  local translate = Mat4.translate
  Mat4.translate = function(x, y, z)
    if x == SENTINEL_X and z == SENTINEL_Z and current then return current end
    return translate(x, y, z)
  end
  local neighborsOf = Gen2.neighborsOf
  Gen2.neighborsOf = function(state, ...)
    local list = neighborsOf(state, ...)
    local town = townFor(state, Map.new)
    if not town then return list end
    local v = VoxelVista.MAPS[town.cartVistaOf]
    town.matrix = town.matrix or VoxelVista.townMatrix(v, town.map.def, Mat4)
    current = town.matrix
    return VoxelVista.withTown(list, town)
  end
  -- The scene sets state.neighbors to the list it draws; the engine's own
  -- list comes back once the outermost of prefetch/render returns.
  local depth = 0
  for _, name in ipairs({ "prefetch", "render" }) do
    local f = VoxelScene[name]
    VoxelScene[name] = function(state, ...)
      local keep = type(state) == "table" and state.neighbors
      depth = depth + 1
      local ok, a, b, c, d = pcall(f, state, ...)
      depth = depth - 1
      if depth == 0 and type(state) == "table" then state.neighbors = keep end
      if not ok then error(a, 0) end
      return a, b, c, d
    end
  end
  return true
end

-- Wraps the mod's TileShape.at (V: the mod's lib).
function VoxelVista.install(V)
  local ok, TileShape = pcall(V.require, "TileShape")
  if not (ok and type(TileShape) == "table" and type(TileShape.at) == "function") then return false end
  if TileShape.cartVistaWrapped then return true end
  local original = TileShape.at
  TileShape.at = function(map, shapes, tile, tx, ty)
    local s = original(map, shapes, tile, tx, ty)
    return VoxelVista.shape(map, s, tx, ty, tile, shapes and shapes.classes and shapes.classes.water) or s
  end
  TileShape.cartVistaWrapped = true
  if installTown(V) then
    for id, v in pairs(VoxelVista.MAPS) do
      if v.town then VoxelVista.towns[id] = true end
    end
  end
  return true
end

return VoxelVista
