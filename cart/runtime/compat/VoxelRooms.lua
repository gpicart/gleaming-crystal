-- Playtest (2026-11-30): the League rooms lay flat in 3D.  The pool in
-- Will's room, the lava in Bruno's and the void in Karen's stood at the
-- arena's height with the brick walls between them painted on the floor;
-- the landing up the stairs to the next door was flat too, and Lance's
-- dais sat sunk between two 48 px boxes.
--
-- On the rooms voxel/league_rooms.lua lists, this wraps the mod's
-- TileShape.at (the one entry the mesher and the actors' ground height both
-- read) and answers each tile's height:
-- * a pit tile: `depth` deeper than the mod's own recess;
-- * a face tile: a step a tile row from the arena down to the pit;
-- * the landing (and the back wall behind it): `h` higher; its face and
--   the stairs step down to the arena;
-- * Lance's dais: up a step a ring of its frame;
-- * Lance's back wall, its gate and the hall's statues: compat/VoxelHall.lua.
-- It also wraps Structures.forMap to stand the back door 28 px tall:
-- closed, its leaves in the opening; open (the room's script swaps the door
-- block for floor once its trainer is beaten), its leaves against the
-- opening's sides and a dark passage behind.  The gym battlefields built
-- from these rooms are other maps and keep their flat floor.
local VoxelRooms = {}

local top = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".")
VoxelRooms.data = require(top .. ".voxel.league_rooms")
local VoxelHall = require(top .. ".compat.VoxelHall")
VoxelRooms.Hall = VoxelHall

local function set(list)
  local s = {}
  for _, v in ipairs(list or {}) do s[v] = true end
  return s
end

local specs = {}
for id, r in pairs(VoxelRooms.data.rooms) do
  specs[id] = { pits = set(r.pits), faces = set(r.faces), depth = r.depth or 0, landing = r.landing, dais = r.dais,
    hall = r.hall }
end
VoxelRooms.specs = specs

local function idOf(map) return map and (map.id or (map.def and map.def.id)) end

-- The source tile at (tx, ty) of `map`.
local function source(map, tx, ty)
  local t = map:tileAt(tx, ty)
  if t == nil then return nil end
  local rec = map.tileset
  return rec and rec.sources and rec.sources[t + 1] or t
end
VoxelRooms.source = source

-- Pits and faces of `map`: tile index -> { h, kind }.  Cached per map
-- object (the blocks a script swaps never touch them).
local pitCache = setmetatable({}, { __mode = "k" })
function VoxelRooms.pits(_map, spec, W, H, src)
  local out = {}
  if spec.depth <= 0 then return out end
  for tx = 0, W - 1 do
    local ty = 0
    while ty < H do
      local t = src(tx, ty)
      if spec.pits[t] then
        out[ty * W + tx] = { -spec.depth, "pit" }
        ty = ty + 1
      elseif spec.faces[t] then
        local y0 = ty
        while ty < H and spec.faces[src(tx, ty)] do ty = ty + 1 end
        local k = ty - y0
        local b = (ty < H and spec.pits[src(tx, ty)]) and -spec.depth or 0
        for i = 0, k - 1 do out[(y0 + i) * W + tx] = { b * i / k, "face" } end
      else
        ty = ty + 1
      end
    end
  end
  return out
end

-- The landing's answer at (tx, ty): height and kind, or nil below it.
function VoxelRooms.landingAt(tx, ty, L)
  L = L or VoxelRooms.data.landing
  local s, h = L.stairs, L.h
  if tx >= s.x0 and tx <= s.x1 and ty >= s.y0 and ty <= s.y1 then
    return h * (s.y1 + 1 - ty) / (s.y1 - s.y0 + 1), "stair"
  end
  if ty <= L.lastRow then return h, "up" end
  local i = ty - L.lastRow - 1
  if i < L.faceRows then return h - h * i / L.faceRows, "face" end
  return nil
end

-- The dais's answer at (tx, ty): height and whether it is the frame.
function VoxelRooms.daisAt(d, tx, ty)
  if tx < d.x0 or tx > d.x1 or ty < d.y0 or ty > d.y1 then return nil end
  local ring = math.min(tx - d.x0, d.x1 - tx, d.y1 - ty)
  return math.min(d.steps, ring + 1) * d.step, ring < d.steps - 1
end

-- A copy of shape `s` with height `h` (the mod's shapes are shared tables:
-- never write into one), cached per shape and height.
local copies = setmetatable({}, { __mode = "k" })
local function withH(s, h, flat)
  local per = copies[s]
  if not per then per = {}; copies[s] = per end
  local key = flat and (-h - 100000) or h
  local c = per[key]
  if not c then
    c = {}
    for k, v in pairs(s) do c[k] = v end
    c.h = h
    c.authored = true
    if flat then c.flat = true end
    per[key] = c
  end
  return c
end
VoxelRooms.withH = withH

-- Something standing on the floor (a box, a pedestal) rather than the
-- floor itself.
local function standing(s) return (s.h or 0) > 0 and s.class ~= "ground" end

-- `s` (the mod's shape for tile tx, ty) as it stands on a listed map.
function VoxelRooms.shape(map, s, tx, ty)
  local spec = specs[idOf(map)]
  if not spec or type(s) ~= "table" then return s end
  local def = map.def
  local W, H = def.width * 4, def.height * 4
  if tx < 0 or ty < 0 or tx >= W or ty >= H then return s end
  if spec.hall then
    local hs = VoxelHall.shape(spec.hall, s, tx, ty, withH)
    if hs then return hs end
  end
  if spec.dais then
    local h, frame = VoxelRooms.daisAt(spec.dais, tx, ty)
    if not h then return s end
    if frame or not standing(s) then return withH(s, h, true) end
    -- the orbs' pedestals: their models stand on the dais, not a box
    return withH(s, h)
  end
  if spec.landing then
    local h, kind = VoxelRooms.landingAt(tx, ty)
    if h then
      if kind == "up" and standing(s) then return withH(s, h + s.h) end
      return withH(s, math.floor(h + 0.5), true)
    end
  end
  local per = pitCache[map]
  if not per then
    per = VoxelRooms.pits(map, spec, W, H, function(x, y) return source(map, x, y) end)
    pitCache[map] = per
  end
  local e = per[ty * W + tx]
  if not e then return s end
  if e[2] == "pit" then return withH(s, e[1] + math.min(0, s.h or 0)) end
  return withH(s, math.floor(e[1] + 0.5), true)
end

-- The atlas uv of tile `t` (the map's own number), mirrored with `flip`.
local function uvOf(rec, t, flip)
  local perRow = rec.tilesPerRow or 16
  local aw, ah = rec.imageWidth or perRow * 8, rec.imageHeight or 48
  local ax, ay = (t % perRow) * 8, math.floor(t / perRow) * 8
  local u0, u1 = (ax + 0.02) / aw, (ax + 7.98) / aw
  local v0, v1 = (ay + 0.02) / ah, (ay + 7.98) / ah
  if flip then u0, u1 = u1, u0 end
  return { { u0, v0 }, { u1, v0 }, { u1, v1 }, { u0, v1 } }
end

local function numberOf(rec, src)
  for i, s in ipairs(rec.sources or {}) do
    if s == src then return i - 1 end
  end
  return src
end

VoxelRooms.SHADE = 0.85

-- The back door's quads on scene `S` of `map`: { quads }, or nil.
function VoxelRooms.doorQuads(map)
  local spec = specs[idOf(map)]
  if not (spec and spec.landing and map.tileset) then return nil end
  local L = VoxelRooms.data.landing
  local d, rec = L.door, map.tileset
  local x0, x1 = d.x0 * 8, (d.x1 + 1) * 8
  local zBack = d.y0 * 8
  local base, DH = L.h, d.height
  local tops = { numberOf(rec, d.top[1]), numberOf(rec, d.top[2]) }
  local bottom = numberOf(rec, d.bottom)
  local q = {}
  local closed = source(map, d.x0, d.y0) == d.top[1]
  local half = DH / 2
  if closed then
    -- the two leaves in the opening, in front of the mod's low model
    local z = zBack + 4.2
    for c = 0, d.x1 - d.x0 do
      local xa, xb = x0 + c * 8, x0 + c * 8 + 8
      local odd = c % 2 == 1
      q[#q + 1] = { { xa, base + DH, z }, { xb, base + DH, z }, { xb, base + half, z }, { xa, base + half, z },
        uv = uvOf(rec, tops[c % 2 + 1]), shade = VoxelRooms.SHADE, cartRoomDoor = true }
      q[#q + 1] = { { xa, base + half, z }, { xb, base + half, z }, { xb, base, z }, { xa, base, z },
        uv = uvOf(rec, bottom, odd), shade = VoxelRooms.SHADE, cartRoomDoor = true }
    end
    return q
  end
  -- open: a dark passage in the wall behind the opening
  local black = uvOf(rec, bottom)
  local zb = zBack + 0.05
  q[#q + 1] = { { x0, base + DH, zb }, { x1, base + DH, zb }, { x1, base, zb }, { x0, base, zb },
    uv = black, shade = 0, cartRoomDoor = true }
  q[#q + 1] = { { x0, base + 0.05, zBack }, { x1, base + 0.05, zBack }, { x1, base + 0.05, zBack + 8 },
    { x0, base + 0.05, zBack + 8 }, uv = black, shade = 0.15, cartRoomDoor = true }
  -- the leaves against the opening's sides, two tiles deep
  local depth = (d.y1 - d.y0 + 1) * 8
  for side = 0, 1 do
    local x = side == 0 and x0 + 0.3 or x1 - 0.3
    for c = 0, 1 do
      local za, zb2 = zBack + c * depth / 2, zBack + (c + 1) * depth / 2
      local rows = { { tops[c + 1], base + DH, base + half }, { bottom, base + half, base } }
      for _, r in ipairs(rows) do
        local uv = uvOf(rec, r[1], c == 1)
        if side == 0 then
          q[#q + 1] = { { x, r[2], za }, { x, r[2], zb2 }, { x, r[3], zb2 }, { x, r[3], za },
            uv = uv, shade = VoxelRooms.SHADE, cartRoomDoor = true }
        else
          q[#q + 1] = { { x, r[2], zb2 }, { x, r[2], za }, { x, r[3], za }, { x, r[3], zb2 },
            uv = uv, shade = VoxelRooms.SHADE, cartRoomDoor = true }
        end
      end
    end
  end
  return q
end

function VoxelRooms.addDoor(S, map)
  if type(S) ~= "table" or S.cartRoomDoor or type(S.objectQuads) ~= "table" then return S end
  S.cartRoomDoor = true
  for _, quad in ipairs(VoxelRooms.doorQuads(map) or {}) do S.objectQuads[#S.objectQuads + 1] = quad end
  return S
end

-- Wraps the mod's TileShape.at and Structures.forMap (V: the mod's lib).
function VoxelRooms.install(V)
  local okT, TileShape = pcall(V.require, "TileShape")
  if not (okT and type(TileShape) == "table" and type(TileShape.at) == "function") then return false end
  if TileShape.cartRoomsWrapped then return true end
  local at = TileShape.at
  TileShape.at = function(map, shapes, tile, tx, ty)
    local s = at(map, shapes, tile, tx, ty)
    if not specs[idOf(map)] then return s end
    return VoxelRooms.shape(map, s, tx, ty)
  end
  TileShape.cartRoomsWrapped = true
  local okS, Structures = pcall(V.require, "Structures")
  if okS and type(Structures) == "table" and type(Structures.forMap) == "function" then
    local forMap = Structures.forMap
    Structures.forMap = function(map, ...)
      local S = forMap(map, ...)
      local spec = specs[idOf(map)]
      if spec then pcall(VoxelRooms.addDoor, S, map) end
      if spec and spec.hall then pcall(VoxelHall.add, S, map, spec.hall) end
      return S
    end
  end
  return true
end

return VoxelRooms
