-- Playtest (2026-11-26): Ice Path's ladders up stood as a thin flat
-- ladder floating over the floor.  Gmarc's mod draws a cave's ladder up as
-- a free-standing ladder (lib/CaveLadders.lua: two rails and rungs up to
-- the ceiling), but only on the tilesets it knows by id, and it leaves
-- Crystal's Ice Path to that sheet's authored ladder.  Polished's Ice Path
-- ladder stands in the middle of the floor, so the authored one (a flat
-- picture against a wall in Crystal) floated.
--
-- On a map whose record is converted from TILESET_ICE_PATH, each ladder
-- up warp (collision $72, source tile $06 at its top left) is drawn here
-- the mod's way: the cell's own tiles skipped, a floor under it, two rails
-- and rungs.  Built at height 0: on a map with floors at their own heights
-- (compat/VoxelLevels.lua) the lift raises it with the floor it stands on.
local VoxelIceLadders = {}
local HERE = (...) or "cart.runtime.compat.VoxelIceLadders"

-- Playtest (2026-11-30): the caves' ladders (Victory Road) lay flat on the
-- floor too.  The mod's CaveLadders keys on Crystal's tile ids under the
-- record id TILESET_CAVE; the cart's cave records are GLEAMING_CAVE and draw
-- Polished's sheet, whose ladders stand in the middle of the floor: up
-- ($06, $08 on the raised floor) and down into a hole ($0a, $0c).  They are
-- drawn the mod's way here: a free-standing ladder up, and a framed shaft
-- with the ladder's top for a ladder down.
--
-- Per base tileset: the source tiles at a ladder warp's top left (up,
-- down), the texel the rails are painted with (source tile, x, y), the
-- floor under a ladder up, and the dark texel of a shaft.
--
-- Playtest (2026-12-03): Seafoam's ladders.  The ice sheet's ladder up
-- stood as a 48 px pole in the middle of an ice platform; it is drawn as
-- the 2D art draws it, leaning back (`lean`: its height and how far back
-- its top stands, px), and shorter.  Its ladder down ($08, a dark hole)
-- lay as a flat black square: it is a shaft as the caves' is.
VoxelIceLadders.BASES = {
  TILESET_ICE_PATH = { up = { [0x06] = true }, down = { [0x08] = true }, rail = { 0x06, 3, 2 }, floor = 0x3c,
    dark = { 0x08, 2, 3 }, lean = { h = 28, back = 10 } },
  TILESET_CAVE = { up = { [0x06] = true, [0x08] = true }, down = { [0x0a] = true, [0x0c] = true },
    rail = { 0x06, 4, 4 }, dark = { 0x0a, 2, 6 } },
  TILESET_QUIET_CAVE = { up = { [0x06] = true, [0x08] = true }, down = { [0x0a] = true, [0x0c] = true },
    rail = { 0x06, 4, 4 }, dark = { 0x0a, 2, 6 } },
}
VoxelIceLadders.BASE = "TILESET_ICE_PATH"
VoxelIceLadders.LADDER_COLL = 0x72
VoxelIceLadders.UP = 0x06       -- source tile: the ladder up's top left (Ice Path)
VoxelIceLadders.HEIGHT = 48     -- the rails' height (the mod's)
VoxelIceLadders.SHAFT = 12      -- a ladder down's hole depth (the mod's)
-- Ice Path's texels (kept for callers): the ladder's own wood, the snow.
VoxelIceLadders.RAIL = VoxelIceLadders.BASES.TILESET_ICE_PATH.rail
VoxelIceLadders.FLOOR = VoxelIceLadders.BASES.TILESET_ICE_PATH.floor

local function base(record) return record and (record.base or record.id) end

-- The record tile drawing source tile `src` (the first one).
local function recordTile(record, src)
  local sources = record.sources
  if not sources then return src end
  for i, s in ipairs(sources) do
    if s == src then return i - 1 end
  end
  return nil
end

local function sourceAt(map, tx, ty)
  local t = map:tileAt(tx, ty)
  local sources = map.tileset and map.tileset.sources
  return t and sources and sources[t + 1] or t
end

-- The ladder warps of `map` going `way` ("up" or "down"): list of { x, y }.
function VoxelIceLadders.ladders(map, way)
  local out = {}
  local conf = map and map.tileset and VoxelIceLadders.BASES[base(map.tileset)]
  local set = conf and conf[way]
  if not (set and map.def and map.cellCollision) then return out end
  for _, w in ipairs(map.def.warps or {}) do
    if map:cellCollision(w.x, w.y) == VoxelIceLadders.LADDER_COLL and set[sourceAt(map, w.x * 2, w.y * 2)] then
      out[#out + 1] = { w.x, w.y }
    end
  end
  return out
end

-- The ladder up warps of `map`: list of { x, y } cells.
function VoxelIceLadders.ups(map) return VoxelIceLadders.ladders(map, "up") end
function VoxelIceLadders.downs(map) return VoxelIceLadders.ladders(map, "down") end

-- The floor tile a ladder's cell stands on: the conf's, else the top left
-- tile of the first plain walkable cell beside it.
local function floorTile(map, conf, x, y)
  if conf.floor then return recordTile(map.tileset, conf.floor) or 0 end
  for _, d in ipairs({ { 0, 1 }, { -1, 0 }, { 1, 0 }, { 0, -1 } }) do
    local cx, cy = x + d[1], y + d[2]
    if map.cellCollision and map:cellCollision(cx, cy) == 0x00 then
      local t = map:tileAt(cx * 2, cy * 2)
      if t then return t end
    end
  end
  return map:tileAt(x * 2, y * 2 + 1) or 0
end

-- The floor height a ladder in cell (x, y) is built at.  0 on a map with
-- floors at their own heights (compat/VoxelLevels.lua): its lift raises
-- the ladder with the floor.  Elsewhere the lowest of the mod's walkable
-- floors beside it (a cave's raised floor stands 16 px up).
local function levelOf(S, map, keyOf, x, y)
  local ok, VoxelLevels = pcall(require, (HERE:gsub("VoxelIceLadders$", "VoxelLevels")))
  if ok and type(VoxelLevels) == "table" and VoxelLevels.forMap and VoxelLevels.forMap(map) then return 0 end
  local low
  for _, d in ipairs({ { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } }) do
    local cx, cy = x + d[1], y + d[2]
    local shape = S.shapeAt and S.shapeAt[keyOf(cx * 2, cy * 2)]
    if type(shape) == "table" and shape.art ~= "stair" and map.cellCollision and map:cellCollision(cx, cy) == 0x00 then
      local h = math.max(0, tonumber(shape.h) or 0)
      if not low or h < low then low = h end
    end
  end
  return low or 0
end
VoxelIceLadders.levelOf = levelOf

local function raise(S, from, h)
  if h == 0 then return end
  for i = from, #S.objectQuads do
    local q = S.objectQuads[i]
    for j = 1, 4 do q[j] = { q[j][1], q[j][2] + h, q[j][3] } end
  end
end

function VoxelIceLadders.build(S, map, keyOf)
  local ups, downs = VoxelIceLadders.ups(map), VoxelIceLadders.downs(map)
  if #ups + #downs == 0 or not S then return 0 end
  local record = map.tileset
  local conf = VoxelIceLadders.BASES[base(record)]
  local aw, ah = record.imageWidth or 128, record.imageHeight or 64
  local stride = record.tilesPerRow or 16
  local rail = recordTile(record, conf.rail[1]) or 0
  local dark = conf.dark and recordTile(record, conf.dark[1]) or rail
  local function uv(tile, px, py) return ((tile % stride) * 8 + px) / aw, (math.floor(tile / stride) * 8 + py) / ah end
  S.objectQuads = S.objectQuads or {}
  local shear
  local function face(points, tile, shade, texel)
    local q = { uv = {}, shade = shade or 1 }
    if shear then
      for i, p in ipairs(points) do points[i] = { p[1], p[2], p[3] - p[2] * shear } end
    end
    local corners = { { .05, 7.95 }, { 7.95, 7.95 }, { 7.95, .05 }, { .05, .05 } }
    for i, p in ipairs(points) do
      local u, v
      if texel then u, v = uv(tile, texel[1] + .5, texel[2] + .5) else u, v = uv(tile, corners[i][1], corners[i][2]) end
      q[i] = { p[1], p[2], p[3] }
      q.uv[i] = { u, v }
    end
    S.objectQuads[#S.objectQuads + 1] = q
  end
  local railTx = { conf.rail[2], conf.rail[3] }
  local function box(x, y, z, w, h, d, tile, texel)
    tile, texel = tile or rail, texel or railTx
    face({ { x, y, z + d }, { x + w, y, z + d }, { x + w, y + h, z + d }, { x, y + h, z + d } }, tile, .9, texel)
    face({ { x + w, y, z }, { x, y, z }, { x, y + h, z }, { x + w, y + h, z } }, tile, .8, texel)
    face({ { x, y, z }, { x, y, z + d }, { x, y + h, z + d }, { x, y + h, z } }, tile, .75, texel)
    face({ { x + w, y, z + d }, { x + w, y, z }, { x + w, y + h, z }, { x + w, y + h, z + d } }, tile, .75, texel)
    face({ { x, y + h, z + d }, { x + w, y + h, z + d }, { x + w, y + h, z }, { x, y + h, z } }, tile, 1, texel)
  end
  local function clear(c)
    for dy = 0, 1 do
      for dx = 0, 1 do
        local k = keyOf(c[1] * 2 + dx, c[2] * 2 + dy)
        S.skip[k] = true
        if S.ground then S.ground[k] = nil end
      end
    end
  end
  for _, c in ipairs(ups) do
    local x, z = c[1] * 16, c[2] * 16
    local from, level = #S.objectQuads + 1, levelOf(S, map, keyOf, c[1], c[2])
    clear(c)
    local floor = floorTile(map, conf, c[1], c[2])
    for dy = 0, 1 do
      for dx = 0, 1 do
        local fx, fz = x + dx * 8, z + dy * 8
        face({ { fx, 0, fz + 8 }, { fx + 8, 0, fz + 8 }, { fx + 8, 0, fz }, { fx, 0, fz } }, floor, 1)
      end
    end
    local top, zr = VoxelIceLadders.HEIGHT, z + 4
    if conf.lean then
      top, zr, shear = conf.lean.h, z + 4 + conf.lean.back, conf.lean.back / conf.lean.h
    end
    box(x + 3, 0, zr, 1, top, 2)
    box(x + 12, 0, zr, 1, top, 2)
    for y = 2, top - 1, 4 do box(x + 4, y, zr, 8, 1, 2) end
    shear = nil
    raise(S, from, level)
  end
  -- A ladder down: the floor framing a 10 px hole, the hole's dark walls
  -- and bottom, and the ladder's top standing out of it (the mod's shaft).
  local deep = VoxelIceLadders.SHAFT
  local darkTx = conf.dark and { conf.dark[2], conf.dark[3] } or railTx
  for _, c in ipairs(downs) do
    local x, z = c[1] * 16, c[2] * 16
    local from, level = #S.objectQuads + 1, levelOf(S, map, keyOf, c[1], c[2])
    clear(c)
    local floor = floorTile(map, conf, c[1], c[2])
    local function lid(x0, z0, x1, z1)
      face({ { x0, 0, z1 }, { x1, 0, z1 }, { x1, 0, z0 }, { x0, 0, z0 } }, floor, 1, { 3, 3 })
    end
    lid(x, z, x + 16, z + 3)
    lid(x, z + 13, x + 16, z + 16)
    lid(x, z + 3, x + 3, z + 13)
    lid(x + 13, z + 3, x + 16, z + 13)
    face({ { x + 3, -deep, z + 13 }, { x + 13, -deep, z + 13 }, { x + 13, -deep, z + 3 }, { x + 3, -deep, z + 3 } },
      dark, .5, darkTx)
    face({ { x + 3, -deep, z + 3 }, { x + 13, -deep, z + 3 }, { x + 13, 0, z + 3 }, { x + 3, 0, z + 3 } }, dark, .7, darkTx)
    face({ { x + 3, -deep, z + 13 }, { x + 3, -deep, z + 3 }, { x + 3, 0, z + 3 }, { x + 3, 0, z + 13 } }, dark, .7, darkTx)
    face({ { x + 13, -deep, z + 3 }, { x + 13, -deep, z + 13 }, { x + 13, 0, z + 13 }, { x + 13, 0, z + 3 } }, dark, .7, darkTx)
    face({ { x + 13, -deep, z + 13 }, { x + 3, -deep, z + 13 }, { x + 3, 0, z + 13 }, { x + 13, 0, z + 13 } }, dark, .6, darkTx)
    box(x + 3, -deep, z + 4, 1, deep + 3, 2)
    box(x + 12, -deep, z + 4, 1, deep + 3, 2)
    for y = -deep + 2, 2, 4 do box(x + 4, y, z + 4, 8, 1, 2) end
    raise(S, from, level)
  end
  return #ups + #downs
end

-- Wraps the mod's CaveLadders.build (Structures.forMap calls it once the
-- stairs are built).  V: the mod's lib.
function VoxelIceLadders.install(V)
  local ok, CaveLadders = pcall(V.require, "CaveLadders")
  if not (ok and type(CaveLadders) == "table" and type(CaveLadders.build) == "function") then return false end
  if CaveLadders.cartIceLadders then return true end
  local build = CaveLadders.build
  CaveLadders.build = function(S, map, keyOf, ...)
    local r = build(S, map, keyOf, ...)
    pcall(VoxelIceLadders.build, S, map, keyOf)
    return r
  end
  CaveLadders.cartIceLadders = true
  return true
end

return VoxelIceLadders
