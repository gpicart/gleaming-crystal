-- Polished's dual map connections (data/maps/dual_connections.asm).
--
-- Three map edges touch two maps each.  A map header can name only one
-- neighbour per edge, so Polished names a filler map that only draws the seam
-- (OLIVINE_CITY_ROUTE_35_COAST_DUAL, ROUTE_14_LUCKY_ISLAND_DUAL,
-- CHERRYGROVE_TRAIN_TRACK), and EnterMapConnection
-- (engine/overworld/warp_connection.asm) swaps in the real neighbour when the
-- player steps across, by their column or row against a split.
--
-- The engine's World:tryConnection reads the header alone, so the player
-- landed on the filler map, a few cells deep with nothing beyond: north of
-- Route 35 Coast South the ground "turned into water", and surfing east from
-- Cherrygrove Bay stopped short of Cherrygrove City's beach.  The cart picks
-- the neighbour the same way the ROM does, for the crossing only; the filler
-- stays the neighbour the screen draws.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local DualConnections = {}

-- map id -> header direction -> { split, lesser, greater }; split is the
-- cell column (wXCoord) for north/south, the cell row (wYCoord) for east/west.
-- These are all the rows of the ROM's DualMapConnections.
DualConnections.TABLE = {
  ROUTE_35_COAST_SOUTH = {
    north = {
      split = 30,
      lesser = { mapId = "OLIVINE_CITY", offset = -7 },
      greater = { mapId = "ROUTE_35_COAST_NORTH", offset = 15 },
    },
  },
  ROUTE_13 = {
    south = {
      split = 18,
      lesser = { mapId = "ROUTE_14", offset = 0 },
      greater = { mapId = "LUCKY_ISLAND", offset = 9 },
    },
  },
  CHERRYGROVE_BAY = {
    east = {
      split = 30,
      lesser = { mapId = "CHERRYGROVE_TRAIN_TRACK", offset = 0 },
      greater = { mapId = "CHERRYGROVE_CITY", offset = 15 },
    },
  },
}

local VERTICAL = { north = true, south = true }

-- The connection the ROM would enter from cell (cx, cy) of map `mapId` going
-- out its `dir` edge ("north", ...), built like the header's own entries, or
-- nil when that edge is not dual.  `maps` is the world's map defs.
function DualConnections.resolve(maps, mapId, dir, cx, cy)
  local byDir = DualConnections.TABLE[mapId]
  local dual = byDir and byDir[dir]
  if not dual then return nil end
  local at = VERTICAL[dir] and cx or cy
  if type(at) ~= "number" then return nil end
  local pick = at < dual.split and dual.lesser or dual.greater
  local def = maps and maps[pick.mapId]
  if not def then return nil end
  local conn = { mapId = pick.mapId, offset = pick.offset, map = def.map, group = def.group }
  -- xOffset/yOffset as the cache writes them for a plain connection
  if VERTICAL[dir] then
    conn.xOffset = -2 * pick.offset
    conn.yOffset = dir == "north" and def.height * 2 - 1 or 0
  else
    conn.yOffset = -2 * pick.offset
    conn.xOffset = dir == "west" and def.width * 2 - 1 or 0
  end
  return conn
end

local DIR_CONN = { up = "north", down = "south", left = "west", right = "east" }

-- Runs fn with map's `dir` connection swapped for the dual pick at (cx, cy).
local function withDual(world, map, moveDir, cx, cy, fn)
  local dir = DIR_CONN[moveDir]
  local conns = map and map.connections
  local conn = dir and conns and map.id
    and DualConnections.resolve(world.maps, map.id, dir, cx, cy)
  if not conn then return fn() end
  local saved = conns[dir]
  conns[dir] = conn
  local ok, a, b = pcall(fn)
  conns[dir] = saved
  if not ok then error(a, 0) end
  return a, b
end

function DualConnections.apply(Log)
  local World = require("src.world.gen2.World")
  local tryConnection = Patch.original(World, "tryConnection")
  Patch.wrap(World, "tryConnection", function(self, dir, ...)
    local p, map = self.player, self.map
    if not (p and map) then return tryConnection(self, dir, ...) end
    local extra = { ... }
    return withDual(self, map, dir, p.cellX, p.cellY, function()
      return tryConnection(self, dir, unpack(extra))
    end)
  end)
  local across = Patch.original(World, "cellCollisionAcross")
  Patch.wrap(World, "cellCollisionAcross", function(self, map, cx, cy)
    local moveDir
    if map and map.inBounds and not map:inBounds(cx, cy) then
      if cy < 0 then moveDir = "up"
      elseif cy >= map.heightCells then moveDir = "down"
      elseif cx < 0 then moveDir = "left"
      else moveDir = "right" end
    end
    if not moveDir then return across(self, map, cx, cy) end
    return withDual(self, map, moveDir, cx, cy, function()
      return across(self, map, cx, cy)
    end)
  end)
  if Log then Log.say("dual connections: Route 35 Coast South, Route 13 and Cherrygrove Bay") end
end

return DualConnections
