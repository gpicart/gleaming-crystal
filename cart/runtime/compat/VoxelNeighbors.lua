-- Playtest (2026-12-07): in the Ruins of Alph, the Kabuto chamber's ruin
-- stood with no door in 3D, its front and roof under steps of rock.
--
-- The engine draws the maps around the one the player is on by walking the
-- connections out from it (World.computeNeighbors) and placing each map by
-- the offsets on the way.  Polished's connections do not always add up to
-- one flat plan: from the Ruins, Magnet Tunnel East -> Route 32 -> Violet
-- City lands Route 32, Violet City and Route 36 partly ON the Ruins.  In 2D
-- the map the player is on is drawn last and hides them; in 3D every map is
-- a mesh of its own, so Violet's rock walls stood up through the Kabuto
-- ruin and Route 32's rock arched over the Aerodactyl one.  The same happens
-- round Cerulean City / Route 25, Viridian City / Route 16, Olivine City /
-- Route 35's coast and Route 16's two halves.
--
-- This wraps the mod's Gen2.neighborsOf (VoxelScene reads the map of each
-- neighbour from the list it returns): a neighbour whose rectangle overlaps
-- the map the player is on is meshed from a copy of itself that has no
-- tiles where that map is (VoxelNeighbors.masked), as the 2D drawing shows
-- it.  The rest of it still stands round the map.  The list's entries keep
-- their id, offsets and 2D image: only the 3D `map` changes, so the 2D
-- view and everything the engine reads from the list stay as they were.
local VoxelNeighbors = {}

local BLOCK = 32 -- pixels in a block
local TILE = 8 -- pixels in a tile

-- The overlap of neighbour `nb` ({ ox, oy } in pixels, its def `nbDef`)
-- with the root map `rootDef`, in the neighbour's tiles:
-- { x0, y0, x1, y1 } (x1/y1 exclusive), or nil when they do not overlap.
function VoxelNeighbors.overlap(rootDef, nb, nbDef)
  if not (rootDef and nb and nbDef) then return nil end
  local ox, oy = tonumber(nb.ox), tonumber(nb.oy)
  local w, h = tonumber(nbDef.width), tonumber(nbDef.height)
  if not (ox and oy and w and h and rootDef.width and rootDef.height) then return nil end
  local x0 = math.max(0, -ox)
  local y0 = math.max(0, -oy)
  local x1 = math.min(w * BLOCK, rootDef.width * BLOCK - ox)
  local y1 = math.min(h * BLOCK, rootDef.height * BLOCK - oy)
  if x0 >= x1 or y0 >= y1 then return nil end
  return { math.floor(x0 / TILE), math.floor(y0 / TILE), math.ceil(x1 / TILE), math.ceil(y1 / TILE) }
end

-- The masked copies, by root map, neighbour and offset: one Map each, so
-- the mod's caches (keyed by the map's id) build it once.
VoxelNeighbors.cache = {}

-- A copy of neighbour map `nbMap` with no tiles inside `rect` (its own
-- tiles): its def's id is its own plus the root's, so its mesh is cached
-- apart from the map's real one, and it has no connections (the mod's
-- mountain field would read across them into the map that is hidden).
-- The mod's mesh builder takes a tile it gets no answer for as nothing
-- there, as past a map's edge with no border (lib Structures.forMap).
function VoxelNeighbors.masked(nbMap, rect, rootId, Map)
  local def = nbMap.def
  local copy = {}
  for k, v in pairs(def) do copy[k] = v end
  copy.id = tostring(def.id) .. "@" .. tostring(rootId)
  copy.connections = {}
  local m = Map.new(copy, nbMap.tileset)
  local tileAt = Map.tileAt
  function m:tileAt(tx, ty)
    if tx >= rect[1] and tx < rect[3] and ty >= rect[2] and ty < rect[4] then return nil end
    return tileAt(self, tx, ty)
  end
  m.cartMaskedOf = def.id
  return m
end

-- Gives each entry of `list` that overlaps the map `state` stands on its
-- masked map.  `Map` is the engine's map class (src/world/Map.lua).
function VoxelNeighbors.apply(state, list, Map)
  local root = state and state.map and state.map.def
  if type(list) ~= "table" or not root or not Map then return list end
  for _, nb in ipairs(list) do
    local m = nb.map
    local def = m and m.def
    if def and not m.cartMaskedOf then
      local rect = VoxelNeighbors.overlap(root, nb, def)
      if rect then
        local key = ("%s|%s|%d|%d"):format(tostring(root.id), tostring(nb.id), nb.ox, nb.oy)
        local masked = VoxelNeighbors.cache[key]
        if not masked then
          masked = VoxelNeighbors.masked(m, rect, root.id, Map)
          VoxelNeighbors.cache[key] = masked
        end
        nb.map = masked
      end
    end
  end
  return list
end

-- Wraps the mod's Gen2.neighborsOf (V: the mod's exported lib).
function VoxelNeighbors.install(V)
  local ok, Gen2 = pcall(V.require, "Gen2")
  if not (ok and type(Gen2) == "table" and type(Gen2.neighborsOf) == "function") then return false end
  if Gen2.cartNeighborsWrapped then return true end
  local okMap, Map = pcall(require, "src.world.Map")
  if not (okMap and type(Map) == "table" and type(Map.new) == "function") then return false end
  local original = Gen2.neighborsOf
  Gen2.neighborsOf = function(state, ...)
    return VoxelNeighbors.apply(state, original(state, ...), Map)
  end
  Gen2.cartNeighborsWrapped = true
  return true
end

return VoxelNeighbors
