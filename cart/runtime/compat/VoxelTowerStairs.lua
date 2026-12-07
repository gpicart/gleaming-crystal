-- Playtest (2026-12-07, "in the Bell Tower every broken floor looks like a
-- square"): the stairs down of the Bell Tower's floors ($0e $0f over
-- $1e $1f, a warp with collision $72) stood as black square pits in 3D.
-- reuse.lua stood Gmarc's Tin Tower stairwell (tower_stairs_down, made for
-- Crystal's art) on them, and under Polished's art it showed no steps; the
-- 2D drawing alone, on his stair classes, is mostly black and reads no
-- better.  tools/voxel_reuse.py leaves his model off the tileset
-- (NOT_REUSED) and the flight is drawn here instead (gpicart picked "a hole
-- with steps going down"):
--
--   * the cell's own tiles skipped, the floor framing the opening;
--   * `STEPS` treads of the floor's wood going down toward the camera
--     (south), darker the deeper, their risers facing it;
--   * the stairwell's walls in the tower's timber, in shadow.
--
-- Built at height 0 like the floor round it.  Every map drawn with
-- TILESET_SPROUT_TOWER takes it (Sprout Tower's and the Bell Tower's
-- floors), except the Bell Tower's roof, whose stairs lie painted on its
-- raised walkway (compat/VoxelTinRoof.lua).
local VoxelTowerStairs = {}

VoxelTowerStairs.BASE = "TILESET_SPROUT_TOWER"
VoxelTowerStairs.STAIRS = 0x0e      -- source tile at a stairs-down warp's top left
VoxelTowerStairs.COLL = 0x72
VoxelTowerStairs.FLOOR = 0x02       -- the floor's wood: the rim and the treads
VoxelTowerStairs.WALL = 0x1b        -- the tower's timber: the stairwell's walls
VoxelTowerStairs.SKIP_MAPS = { TIN_TOWER_ROOF = true }
VoxelTowerStairs.RIM = 1            -- px of floor round the opening
VoxelTowerStairs.STEPS = 4
VoxelTowerStairs.RISE = 5           -- px a step
VoxelTowerStairs.TREAD = { 1.1, 1, 0.9, 0.8 }
VoxelTowerStairs.RISER = { 0.55, 0.5, 0.45, 0.4 }
VoxelTowerStairs.WALL_SHADE = 0.6

local function base(record) return record and (record.base or record.id) end
local function idOf(map) return map and (map.id or (map.def and map.def.id)) end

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

-- The stairs-down warps of `map`: list of { x, y } cells.
function VoxelTowerStairs.cells(map)
  local out = {}
  if not (map and map.def and map.cellCollision and base(map.tileset) == VoxelTowerStairs.BASE) then return out end
  if VoxelTowerStairs.SKIP_MAPS[idOf(map)] then return out end
  for _, w in ipairs(map.def.warps or {}) do
    if map:cellCollision(w.x, w.y) == VoxelTowerStairs.COLL
        and sourceAt(map, w.x * 2, w.y * 2) == VoxelTowerStairs.STAIRS then
      out[#out + 1] = { w.x, w.y }
    end
  end
  return out
end

function VoxelTowerStairs.build(S, map, keyOf)
  local cells = VoxelTowerStairs.cells(map)
  if #cells == 0 or not S then return 0 end
  local record = map.tileset
  local aw, ah = record.imageWidth or 128, record.imageHeight or 64
  local stride = record.tilesPerRow or 16
  local floor = recordTile(record, VoxelTowerStairs.FLOOR) or 0
  local wall = recordTile(record, VoxelTowerStairs.WALL) or floor
  S.objectQuads = S.objectQuads or {}
  S.skip = S.skip or {}
  -- `rect` {u0, v0, u1, v1}: the tile's texels the face wears (0..8).
  local function face(points, tile, shade, rect)
    local r = rect or { 0, 0, 8, 8 }
    local u0, v0 = ((tile % stride) * 8 + r[1] + .05) / aw, (math.floor(tile / stride) * 8 + r[2] + .05) / ah
    local u1, v1 = ((tile % stride) * 8 + r[3] - .05) / aw, (math.floor(tile / stride) * 8 + r[4] - .05) / ah
    S.objectQuads[#S.objectQuads + 1] = { points[1], points[2], points[3], points[4],
      uv = { { u0, v1 }, { u1, v1 }, { u1, v0 }, { u0, v0 } },
      -- four corner shades: the mod's mesher darkens a quad under the floor
      -- by its height (ground AO) when given one number
      shade = { shade, shade, shade, shade }, cartTowerStairs = true }
  end
  -- a level face at height y over [x0, x1] x [z0, z1], cut at the tile seams
  local function level(x0, z0, x1, z1, y, tile, shade)
    local xs = { x0 }
    local mid = math.floor(x0 / 8) * 8 + 8
    if mid > x0 and mid < x1 then xs[#xs + 1] = mid end
    xs[#xs + 1] = x1
    for i = 1, #xs - 1 do
      local a, b = xs[i], xs[i + 1]
      local zs = { z0 }
      local zm = math.floor(z0 / 8) * 8 + 8
      if zm > z0 and zm < z1 then zs[#zs + 1] = zm end
      zs[#zs + 1] = z1
      for j = 1, #zs - 1 do
        local c, d = zs[j], zs[j + 1]
        face({ { a, y, d }, { b, y, d }, { b, y, c }, { a, y, c } }, tile, shade,
          { a % 8, c % 8, (b - 1) % 8 + 1, (d - 1) % 8 + 1 })
      end
    end
  end
  local R, N, RISE = VoxelTowerStairs.RIM, VoxelTowerStairs.STEPS, VoxelTowerStairs.RISE
  local deep = N * RISE
  for _, c in ipairs(cells) do
    local x, z = c[1] * 16, c[2] * 16
    for dy = 0, 1 do
      for dx = 0, 1 do
        local k = keyOf(c[1] * 2 + dx, c[2] * 2 + dy)
        S.skip[k] = true
        if S.ground then S.ground[k] = nil end
      end
    end
    local x0, x1, z0, z1 = x + R, x + 16 - R, z + R, z + 16 - R
    -- the floor round the opening
    level(x, z, x + 16, z0, 0, floor, 1)
    level(x, z1, x + 16, z + 16, 0, floor, 1)
    level(x, z0, x0, z1, 0, floor, 1)
    level(x1, z0, x + 16, z1, 0, floor, 1)
    -- the flight: tread i a run south of the last, a rise lower
    local run = (z1 - z0) / N
    for i = 0, N - 1 do
      local za, zb = z0 + i * run, z0 + (i + 1) * run
      local y, above = -(i + 1) * RISE, -i * RISE
      level(x0, za, x1, zb, y, floor, VoxelTowerStairs.TREAD[i + 1])
      -- its riser, facing south (the camera)
      for _, half in ipairs({ { x0, x + 8 }, { x + 8, x1 } }) do
        face({ { half[1], y, za }, { half[2], y, za }, { half[2], above, za }, { half[1], above, za } },
          floor, VoxelTowerStairs.RISER[i + 1], { half[1] % 8, 2, (half[2] - 1) % 8 + 1, 2 + RISE / 2 })
      end
    end
    -- the stairwell's walls, in shadow
    local s = VoxelTowerStairs.WALL_SHADE
    face({ { x0, -deep, z0 }, { x0, -deep, z1 }, { x0, 0, z1 }, { x0, 0, z0 } }, wall, s)
    face({ { x1, -deep, z1 }, { x1, -deep, z0 }, { x1, 0, z0 }, { x1, 0, z1 } }, wall, s)
    face({ { x1, -deep, z1 }, { x0, -deep, z1 }, { x0, 0, z1 }, { x1, 0, z1 } }, wall, s)
  end
  return #cells
end

-- Wraps the mod's CaveLadders.build (Structures.forMap calls it for every
-- map once the stairs are built).  V: the mod's lib.
function VoxelTowerStairs.install(V)
  local ok, CaveLadders = pcall(V.require, "CaveLadders")
  if not (ok and type(CaveLadders) == "table" and type(CaveLadders.build) == "function") then return false end
  if CaveLadders.cartTowerStairs then return true end
  local build = CaveLadders.build
  CaveLadders.build = function(S, map, keyOf, ...)
    local r = build(S, map, keyOf, ...)
    pcall(VoxelTowerStairs.build, S, map, keyOf)
    return r
  end
  CaveLadders.cartTowerStairs = true
  return true
end

return VoxelTowerStairs
