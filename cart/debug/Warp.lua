-- Warp to any map (docs/dev/debug-menu-plan.md, decision 5).
--
-- The maps come from the cache (data.gen2Maps), grouped by their landmark,
-- the Town Map's names, in the Town Map's order (data.gen2Landmarks.order):
--
--   Johto      the landmarks before Pallet Town (RegionCheck's KANTO_LANDMARK)
--   Kanto      from Pallet Town to before Shamouti Island
--   Islands    from Shamouti Island on (the Orange Islands)
--   Other      the maps with no landmark of their own (SPECIAL_MAP), one
--              row each: the player's house, the Battle Tower's rooms...
--
-- A landmark with one map warps at once; one with more opens its maps, the
-- outside ones first.  Every map of the cache is in exactly one row.
--
-- The landing: the map's fly spot when it has one (data.gen2Landmarks
-- .spawns), else the walkable cell nearest its first warp that is not a
-- warp tile nor an NPC's place (so the player stands beside the door, not
-- in it), else the walkable cell nearest the map's middle.  The player lands
-- facing down and on foot.
--
-- Pure: groups, names and landings are tested without LOVE
-- (tests/polished_cart_debugmenu_test.lua); Warp.go is the one call into
-- the world.
local Warp = {}

Warp.REGIONS = { "johto", "kanto", "islands", "other" }
Warp.TABS = { "Johto", "Kanto", "Islands", "Other" }
Warp.OUTSIDE = { TOWN = true, ROUTE = true }
Warp.RADIUS = 8

-- "GOLDENROD_DEPT_STORE_B1F" -> "Goldenrod Dept Store B1F".
function Warp.mapName(id)
  local words = {}
  for w in tostring(id or ""):gmatch("[^_]+") do
    if w:match("^B?%d+F$") or w:match("^%d") or #w == 1 then
      words[#words + 1] = w
    else
      words[#words + 1] = w:sub(1, 1) .. w:sub(2):lower()
    end
  end
  return table.concat(words, " ")
end

-- The landmark's index (0-based, as maps store it) in `order`.
local function indexOf(order, name)
  for i, n in ipairs(order or {}) do
    if n == name then return i - 1 end
  end
  return nil
end

-- The region of a landmark index: RegionCheck (home/map.asm), cut by
-- Pallet Town and Shamouti Island.
function Warp.regionOf(index, order)
  local name = order and order[(index or 0) + 1]
  if index == nil or name == nil or name == "SPECIAL_MAP" then return "other" end
  local kanto = indexOf(order, "PALLET_TOWN") or math.huge
  local orange = indexOf(order, "SHAMOUTI_ISLAND") or math.huge
  if index >= orange then return "islands" end
  if index >= kanto then return "kanto" end
  return "johto"
end

local function landmarkIndex(def, order)
  local lm = def.landmark
  if type(lm) == "string" then return indexOf(order, lm) end
  return tonumber(lm)
end

-- The landmark's name as its sign shows it.
function Warp.landmarkName(landmarks, name)
  local entry = type(landmarks) == "table" and type(landmarks.landmarks) == "table" and landmarks.landmarks[name]
  local text = type(entry) == "table" and entry.name
  if type(text) ~= "string" or text == "" then return Warp.mapName(name) end
  return (text:gsub("\n", " "))
end

local function byName(a, b) return Warp.mapName(a) < Warp.mapName(b) end

-- The rows of every region: { johto = { { landmark, name, maps }... },
-- kanto, islands, other }.  `maps` is data.gen2Maps, `landmarks`
-- data.gen2Landmarks.
function Warp.groups(maps, landmarks)
  local order = type(landmarks) == "table" and landmarks.order or {}
  local out = { johto = {}, kanto = {}, islands = {}, other = {} }
  local byLandmark = {}
  local ids = {}
  for id in pairs(maps or {}) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local def = maps[id]
    local index = type(def) == "table" and landmarkIndex(def, order) or nil
    local region = Warp.regionOf(index, order)
    if region == "other" then
      out.other[#out.other + 1] = { name = Warp.mapName(id), maps = { id } }
    else
      local entry = byLandmark[index]
      if not entry then
        local lm = order[index + 1]
        entry = { landmark = lm, index = index, name = Warp.landmarkName(landmarks, lm), maps = {}, region = region }
        byLandmark[index] = entry
        out[region][#out[region] + 1] = entry
      end
      entry.maps[#entry.maps + 1] = id
    end
  end
  for _, region in ipairs({ "johto", "kanto", "islands" }) do
    table.sort(out[region], function(a, b) return a.index < b.index end)
    for _, entry in ipairs(out[region]) do
      table.sort(entry.maps, function(a, b)
        local oa, ob = Warp.OUTSIDE[maps[a].environment] and 0 or 1, Warp.OUTSIDE[maps[b].environment] and 0 or 1
        if oa ~= ob then return oa < ob end
        return byName(a, b)
      end)
    end
  end
  table.sort(out.other, function(a, b) return a.name < b.name end)
  return out
end

-- How many maps the groups hold (each once).
function Warp.count(groups)
  local n = 0
  for _, region in ipairs(Warp.REGIONS) do
    for _, entry in ipairs(groups[region] or {}) do n = n + #entry.maps end
  end
  return n
end

-- The fly spot of a map: { x, y } from data.gen2Landmarks.spawns, or nil.
function Warp.spawnOf(landmarks, mapId)
  local spawns = type(landmarks) == "table" and landmarks.spawns
  local best
  for _, s in pairs(spawns or {}) do
    if type(s) == "table" and s.map == mapId and s.x and s.y then
      if not best or (s.index or 0) < (best.index or 0) then best = s end
    end
  end
  return best
end

-- The cells round (cx, cy) by distance, down first (the cell under a door
-- is the street).
local function ring(cx, cy, r)
  if r == 0 then return { { cx, cy } } end
  local out = { { cx, cy + r }, { cx, cy - r }, { cx - r, cy }, { cx + r, cy } }
  for dx = -(r - 1), r - 1 do
    if dx ~= 0 then
      local dy = r - math.abs(dx)
      out[#out + 1] = { cx + dx, cy + dy }
      out[#out + 1] = { cx + dx, cy - dy }
    end
  end
  return out
end
Warp.ring = ring

-- Whether a cell is a fair place to stand: on the map, walkable, not a
-- warp tile, no NPC on it.  `map` is the engine's gen2 Map (or anything
-- answering inBounds, isWalkableCell and isWarpTileCell).
function Warp.fair(map, cx, cy, taken)
  if not map:inBounds(cx, cy) then return false end
  if taken and taken[cy * 1024 + cx] then return false end
  return map:isWalkableCell(cx, cy) and not map:isWarpTileCell(cx, cy)
end

local function nearest(map, cx, cy, radius, taken)
  for r = 0, radius do
    for _, c in ipairs(ring(cx, cy, r)) do
      if Warp.fair(map, c[1], c[2], taken) then return c[1], c[2] end
    end
  end
  return nil
end

-- The landing on a map: x, y and how it was found ("spawn", "warp",
-- "middle"), or nil.  `map` as Warp.fair; `def` the map's record; `spawn`
-- Warp.spawnOf's answer.
function Warp.landing(map, def, spawn)
  if spawn and map:inBounds(spawn.x, spawn.y) and map:isWalkableCell(spawn.x, spawn.y) then
    return spawn.x, spawn.y, "spawn"
  end
  local taken = {}
  for _, o in ipairs(def.objects or {}) do
    if type(o) == "table" and o.x and o.y then taken[o.y * 1024 + o.x] = true end
  end
  for _, w in ipairs(def.warps or {}) do
    if w.x and w.y then
      local x, y = nearest(map, w.x, w.y, Warp.RADIUS, taken)
      if x then return x, y, "warp" end
    end
  end
  local w, h = (def.width or 0) * 2, (def.height or 0) * 2
  local x, y = nearest(map, math.floor(w / 2), math.floor(h / 2), math.max(w, h), taken)
  if x then return x, y, "middle" end
  -- An NPC on every fair cell: any walkable one.
  x, y = nearest(map, math.floor(w / 2), math.floor(h / 2), math.max(w, h), nil)
  if x then return x, y, "middle" end
  return nil
end

-- The engine's Map for a map id, built from the world's tilesets (the way
-- World:connectionMap builds a neighbour's).
function Warp.mapFor(world, mapId)
  local def = world and world.maps and world.maps[mapId]
  local tileset = def and world.tilesets and world.tilesets[def.tileset]
  if not (def and tileset) then return nil end
  local Map = require("src.world.gen2.Map")
  return Map.new(def, tileset), def
end

-- The landing for a map id in the running game: x, y, how.
function Warp.landingFor(game, mapId)
  local map, def = Warp.mapFor(game.world, mapId)
  if not map then return nil end
  local landmarks = game.data and game.data.gen2Landmarks
  return Warp.landing(map, def, Warp.spawnOf(landmarks, mapId))
end

-- Warps the player: the menus closed, on foot, facing down.  Answers
-- whether the warp started.
function Warp.go(game, mapId)
  local world = game and game.world
  if not world then return false, "no world" end
  local x, y = Warp.landingFor(game, mapId)
  if not x then return false, "no landing on " .. tostring(mapId) end
  if game.stack and game.stack.clear then game.stack:clear() end
  local okF, FieldMoves = pcall(require, "src.world.gen2.FieldMoves")
  if okF and world.applyPlayerState and FieldMoves.PLAYER_NORMAL then
    world:applyPlayerState(FieldMoves.PLAYER_NORMAL)
  end
  return world:warpToMapId(mapId, x, y, "down") ~= false
end

return Warp
