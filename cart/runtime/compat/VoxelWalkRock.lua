-- Playtest (2026-12-02): on Route 23, above the Victory Road gate, the rock
-- the player walks on climbed in steps like a pyramid.  Mountain ground you
-- walk on should be flat; only the rock you cannot walk on rises in peaks.
--
-- Gmarc's MountainShape raises every cell of a mountain class by its
-- distance from the class's edge (rise per tile, up to maxHeight).  Polished
-- walks ON mountain rock in many places (Route 23, Pewter, the Snorlax
-- plateau in Vermilion...), so the walked cells took those steps too.
--
-- This wraps MountainShape.at: a cell of a mountain class the player can
-- walk on (land collision, reachable: see reach below) keeps its own flat height, and the height field sees it as
-- the mountain's edge, so the rock around it rises from the walkable floor
-- instead of from the map's edges.  Maps whose floors stand at heights of
-- their own (compat/VoxelLevels.lua) are left to that solver.
local VoxelWalkRock = {}

local top = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".")

-- The class a walkable mountain cell wears while the field is built: not one
-- of the mountain's classes, so it is an edge the rock rises from.
VoxelWalkRock.CLASS = "cart_walkrock"

-- Playtest (2026-12-02): flat only where the player can get.  Many maps
-- (Cianwood, Blackthorn, Silver Cave, the edges of Route 45...) ring the
-- place with rock whose collision is land but that no path reaches: the
-- mountain around the town.  That rock keeps its peaks.
--
-- Playtest (2026-12-06): Route 22, beside Viridian City.  Kanto's rock is
-- land by collision, and the flood found all of it: it crossed the one-way
-- walls (COLL_UP_WALL under the road and on the plateau's lip, which the
-- player cannot step down over) and it started from every passable cell on
-- a connection edge, so the scenery rock bands touching the map's edge
-- counted as reached.  All of it lay flat at 16 px, a slab like a wall.
-- Now a step follows the engine's own rule (Permissions.stepPermitted), and
-- a connection edge cell is a start only where the cell across it, in the
-- next map, is reached from that map's own warps and objects.
--
-- The cells of `map` the player can reach: a flood from its warps, its
-- objects and the edge cells toward its connections, over land, water
-- (Surf), ledges and cut trees.  `perm(c)` gives a collision byte's
-- permission ("land", "water" or "wall").  Keys cy * w + cx.
VoxelWalkRock.CUT_TREE = 0x12
-- The engine's step rule (one-way walls), when it loads.
local okStep, Permissions = pcall(require, "src.world.gen2.Permissions")
VoxelWalkRock.stepPermitted = okStep and type(Permissions) == "table" and Permissions.stepPermitted or nil
-- Playtest (2026-12-07): Route 45's grass under its ledges.  A floor the
-- player only gets to by jumping a ledge (two cells, over a wall) counted
-- as unreached, so the levels solver (`solveReached`) took it for rock.
-- The flood hops ledges the way the engine does.
VoxelWalkRock.ledgeFacings = okStep and type(Permissions) == "table" and Permissions.ledgeFacings or nil
-- { maps, tilesets, make = Map.new }: the world, to look across a
-- connection (bound by install from his MountainShape.bind).
VoxelWalkRock.world = nil

local DIRS = { { 1, 0, "right" }, { -1, 0, "left" }, { 0, 1, "down" }, { 0, -1, "up" } }

local function flood(map, perm, seeds)
  local def = map.def
  local w, h = def.width * 2, def.height * 2
  local function collOf(cx, cy)
    if cx < 0 or cy < 0 or cx >= w or cy >= h then return 0x07 end
    local ok, c = pcall(map.cellCollision, map, cx, cy)
    return ok and c or 0x07
  end
  local function passable(cx, cy)
    local ok, c = pcall(map.cellCollision, map, cx, cy)
    if not ok or c == nil then return false end
    if c % 256 == VoxelWalkRock.CUT_TREE then return true end
    return perm(c) ~= "wall"
  end
  local step = VoxelWalkRock.stepPermitted
  local function allowed(cx, cy, dir)
    if not step then return true end
    local ok, yes = pcall(step, collOf, cx, cy, dir)
    return not ok or yes
  end
  local hops = VoxelWalkRock.ledgeFacings
  local seen, queue = {}, {}
  for _, s in ipairs(seeds) do
    local cx, cy = s[1], s[2]
    if type(cx) == "number" and type(cy) == "number" then
      cx, cy = math.floor(cx), math.floor(cy)
      if cx >= 0 and cy >= 0 and cx < w and cy < h and (not s.passable or passable(cx, cy)) then
        local k = cy * w + cx
        if not seen[k] then seen[k] = true; queue[#queue + 1] = k end
      end
    end
  end
  local head = 1
  while head <= #queue do
    local k = queue[head]; head = head + 1
    local cx, cy = k % w, math.floor(k / w)
    for _, d in ipairs(DIRS) do
      local nx, ny = cx + d[1], cy + d[2]
      local n = ny * w + nx
      if nx >= 0 and ny >= 0 and nx < w and ny < h and not seen[n] and passable(nx, ny)
          and allowed(cx, cy, d[3]) then
        seen[n] = true; queue[#queue + 1] = n
      end
    end
    -- A ledge the player stands on hops two cells its way (World:tryLedgeJump).
    local okH, facings = false, nil
    if hops then okH, facings = pcall(hops, collOf(cx, cy)) end
    if okH and facings then
      for _, d in ipairs(DIRS) do
        local nx, ny = cx + d[1] * 2, cy + d[2] * 2
        local n = ny * w + nx
        if facings[d[3]] and nx >= 0 and ny >= 0 and nx < w and ny < h and not seen[n] and passable(nx, ny) then
          seen[n] = true; queue[#queue + 1] = n
        end
      end
    end
  end
  return seen
end

local function ownSeeds(def)
  local seeds = {}
  for _, warp in ipairs(def.warps or {}) do seeds[#seeds + 1] = { warp.x, warp.y } end
  for _, obj in ipairs(def.objects or {}) do seeds[#seeds + 1] = { obj.x, obj.y } end
  return seeds
end

-- The next map's own reach (its warps and objects only), by map id.
local innerCache = setmetatable({}, { __mode = "k" })
local function innerReach(id, perm)
  local world = VoxelWalkRock.world
  local def = world and type(id) == "string" and world.maps[id]
  if type(def) ~= "table" then return nil end
  local byId = innerCache[world.maps]
  if not byId then byId = {}; innerCache[world.maps] = byId end
  if byId[id] == nil then
    local ok, other = pcall(world.make, def, world.tilesets[def.tileset])
    byId[id] = ok and other and { map = other, seen = flood(other, perm, ownSeeds(def)) } or false
  end
  return byId[id] or nil
end

function VoxelWalkRock.reach(map, perm)
  local def = map.def
  local w, h = def.width * 2, def.height * 2
  local seeds = ownSeeds(def)
  for dir, conn in pairs(def.connections or {}) do
    local vertical = dir == "north" or dir == "south"
    local n = vertical and w or h
    local other = innerReach(type(conn) == "table" and (conn.mapId or conn.map), perm)
    local off = (type(conn) == "table" and conn.offset or 0) * 2
    for i = 0, n - 1 do
      local cx = vertical and i or (dir == "west" and 0 or w - 1)
      local cy = vertical and (dir == "north" and 0 or h - 1) or i
      local take = true
      if other then
        local ow, oh = other.map.def.width * 2, other.map.def.height * 2
        local ox = vertical and i - off or (dir == "west" and ow - 1 or 0)
        local oy = vertical and (dir == "north" and oh - 1 or 0) or i - off
        take = ox >= 0 and oy >= 0 and ox < ow and oy < oh and other.seen[oy * ow + ox] and true or false
      end
      if take then seeds[#seeds + 1] = { cx, cy, passable = true } end
    end
  end
  return flood(map, perm, seeds)
end

local reachCache = setmetatable({}, { __mode = "k" })

-- True when the 16 px collision cell under 8 px tile (tx, ty) is land the
-- player can reach.  `perm(c)` judges a collision byte (see reach).
function VoxelWalkRock.walkable(map, tx, ty, perm)
  if type(map) ~= "table" or type(map.cellCollision) ~= "function" or type(map.def) ~= "table" then
    return false
  end
  local cx, cy = math.floor(tx / 2), math.floor(ty / 2)
  local ok, c = pcall(map.cellCollision, map, cx, cy)
  if not (ok and c ~= nil and perm(c) == "land") then return false end
  local seen = reachCache[map]
  if not seen then seen = VoxelWalkRock.reach(map, perm); reachCache[map] = seen end
  return seen[cy * map.def.width * 2 + cx] and true or false
end

local function namesOf(shapes)
  local names = {}
  for _, v in ipairs(shapes.mountain.classes or {}) do names[v] = true end
  return names
end

-- The wrapped MountainShape.at.  `original` is his; `levelsOn(map)` true
-- leaves the map to the levels solver; `perm(c)` judges a collision.
function VoxelWalkRock.at(original, levelsOn, perm)
  return function(map, shapes, s, tx, ty, raw)
    local c = shapes and shapes.mountain
    if not (c and s and map and map.def) or (levelsOn and levelsOn(map)) then
      return original(map, shapes, s, tx, ty, raw)
    end
    local names = namesOf(shapes)
    local W, H = map.def.width * 4, map.def.height * 4
    if tx >= 0 and ty >= 0 and tx < W and ty < H and names[s.class]
        and VoxelWalkRock.walkable(map, tx, ty, perm) then
      return s
    end
    local raw2 = raw and function(m, sh, tile, x, y)
      local r = raw(m, sh, tile, x, y)
      if r and sh and sh.mountain and namesOf(sh)[r.class] and not (levelsOn and levelsOn(m))
          and VoxelWalkRock.walkable(m, x, y, perm) then
        return { class = VoxelWalkRock.CLASS, h = r.h }
      end
      return r
    end
    return original(map, shapes, s, tx, ty, raw2)
  end
end

-- Wraps the mod's MountainShape.at (V: the mod's lib).
function VoxelWalkRock.install(V)
  local ok, M = pcall(V.require, "MountainShape")
  if not (ok and type(M) == "table" and type(M.at) == "function") then return false end
  if M.cartWalkRockWrapped then return true end
  local okC, Coll = pcall(require, "src.core.CollPermissions")
  if not (okC and type(Coll) == "table" and type(Coll.of) == "function") then return false end
  local function perm(c)
    local p = Coll.of(c)
    return p == Coll.LAND and "land" or p == Coll.WATER and "water" or "wall"
  end
  local okL, VoxelLevels = pcall(require, top .. ".compat.VoxelLevels")
  local levelsOn = okL and type(VoxelLevels) == "table" and VoxelLevels.forMap
    and function(map) return VoxelLevels.forMap(map) end or nil
  if type(M.bind) == "function" and not M.cartWalkRockBind then
    local bind = M.bind
    M.bind = function(maps, tilesets, makeMap, ...)
      if type(maps) == "table" and type(tilesets) == "table" and type(makeMap) == "function" then
        VoxelWalkRock.world = { maps = maps, tilesets = tilesets, make = makeMap }
      end
      return bind(maps, tilesets, makeMap, ...)
    end
    M.cartWalkRockBind = true
  end
  M.cartWalkRockOriginal = M.at
  M.at = VoxelWalkRock.at(M.at, levelsOn, perm)
  M.cartWalkRockWrapped = true
  return true
end

return VoxelWalkRock
