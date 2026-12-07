-- Playtest (2026-11-27): an interior's back wall wore its windows, curtains
-- and pictures twice in 3D, on its front and again on its top (gpicart:
-- "they must not repeat on the top of the tile").  Gmarc's mesher tops a
-- pinned wall box with the drawing's northmost row, and a wall run with its
-- own top rows, so a two-row wall lays its upper row flat on top; for the
-- plain wall that is its plain band, for a window it is the window again.
-- His mesher is one closed function, so the cart lays a lid over each
-- decorated column instead (as compat/VoxelLevels.lua's lids): a quad a
-- hair over the box's top wearing what the plain wall wears there.
--
-- Which columns: on an indoor map, every column of wall-class cells (his
-- pinned wall boxes and wall runs) one or two tiles deep and at least the
-- wall's 16 px tall (lower boxes are furniture: a lid on a cupboard covered
-- its top).  Columns starting on the same row with the same depth are one
-- wall; the tops most of them wear are the plain wall's, and each other
-- column gets lids with those tiles.  Deeper runs (the Ruins' and the
-- Museum's walls, the towers) are structures drawn whole, left as they are.
local VoxelWallTops = {}

local here = ((...) or "cart.runtime.compat.VoxelWallTops"):match("^(.-)[^%.]+$")

-- Over the box's own top, so the lid wins the depth test.
VoxelWallTops.RAISE = 0.05
-- The lid's light: his VOLUME_TOP_SHADE (lib/ChunkMesher.lua).
VoxelWallTops.SHADE = 0.86
VoxelWallTops.MIN_HEIGHT = 16
VoxelWallTops.MAX_DEPTH = 2
VoxelWallTops.ENVIRONMENTS = { INDOOR = true, GATE = true }

-- The mod's Structures key of tile (tx, ty) (lib/Structures.lua, keyOf).
local function keyOf(tx, ty)
  return (ty + 64) * 4096 + (tx + 64)
end
VoxelWallTops.keyOf = keyOf

-- The tile his mesher lays on the top of the wall cell (tx, ty) and the
-- cell's height (lib/ChunkMesher.lua, "Top art for a pinned box" and the
-- run's "Flat-topped volumes wear their top rows").
function VoxelWallTops.topOf(S, map, tx, ty)
  local k = keyOf(tx, ty)
  local run, s = S.runs[k], S.shapeAt[k]
  if run then
    return map:tileAt(tx, run.north + ((ty - run.north) % math.min(2, run.extent))), run.h or 0
  end
  local h = s.h or 0
  local function same(y)
    local bs = S.shapeAt[keyOf(tx, y)]
    return bs and bs.authored and bs.class == s.class
  end
  local north, front = ty, ty
  while ty - north < 6 and same(north - 1) do north = north - 1 end
  while front - ty < 6 and same(front + 1) do front = front + 1 end
  local row = math.min(ty, front - math.floor(h / 8))
  if row < north then
    local above = S.shapeAt[keyOf(tx, north - 1)]
    row = (above and above.authored and above.art == "upright") and (north - 1) or north
  end
  return S.tileAt[keyOf(tx, row)], h
end

-- `baseClass(shape)`: the mod's TileShape.baseClass.
local function isWall(S, k, baseClass)
  local s = S.shapeAt[k]
  if not s or S.skip[k] or baseClass(s) ~= "wall" then return false end
  return S.runs[k] ~= nil or (s.art == "upright" and s.authored == true)
end

-- One column of wall cells, rows y0 .. y1 - 1 of column tx, into `walls`
-- (start row and depth -> { count, columns, order, tops }) and `seen` (top
-- tile -> how many wall cells wear it).  Columns deeper than MAX_DEPTH or
-- lower than MIN_HEIGHT are left out.
local function addColumn(S, map, tx, y0, y1, walls, seen)
  local depth = y1 - y0
  if depth > VoxelWallTops.MAX_DEPTH then return end
  local tops, hs = {}, {}
  for y = y0, y1 - 1 do
    local tile, h = VoxelWallTops.topOf(S, map, tx, y)
    if tile == nil or h < VoxelWallTops.MIN_HEIGHT then return end
    tops[#tops + 1], hs[#hs + 1] = tile, h
  end
  local key = y0 .. ":" .. depth
  local wall = walls[key]
  if not wall then
    wall = { count = {}, columns = {}, order = {}, tops = {} }
    walls[key] = wall
  end
  local sig = table.concat(tops, ",")
  if not wall.count[sig] then
    wall.order[#wall.order + 1] = sig
    wall.tops[sig] = tops
  end
  wall.count[sig] = (wall.count[sig] or 0) + 1
  for _, t in ipairs(tops) do seen[t] = (seen[t] or 0) + 1 end
  wall.columns[#wall.columns + 1] = { tx = tx, y0 = y0, tops = tops, hs = hs, sig = sig }
end

-- The plain wall of one wall: the tops most of its columns wear; on a tie
-- the ones the room's walls wear most (a lone curtain beside a lone plain
-- column).
local function plainOf(wall, seen)
  local plain, best = nil, -1
  for _, sig in ipairs(wall.order) do
    local score = wall.count[sig] * 100000
    for _, t in ipairs(wall.tops[sig]) do score = score + (seen[t] or 0) end
    if score > best then plain, best = sig, score end
  end
  return plain, wall.tops[plain]
end

-- The lids of `map` (whose scene is `S`): a list of { tx, ty, h, tile }.
function VoxelWallTops.plan(S, map, baseClass)
  local def = map.def
  local tw, th = def.width * 4, def.height * 4
  local walls, seen = {}, {}
  for tx = 0, tw - 1 do
    local ty = 0
    while ty < th do
      if isWall(S, keyOf(tx, ty), baseClass) then
        local y0 = ty
        while ty < th and isWall(S, keyOf(tx, ty), baseClass) do ty = ty + 1 end
        addColumn(S, map, tx, y0, ty, walls, seen)
      else
        ty = ty + 1
      end
    end
  end
  local lids, keys = {}, {}
  for key in pairs(walls) do keys[#keys + 1] = key end
  table.sort(keys)
  for _, key in ipairs(keys) do
    local plain, tiles = plainOf(walls[key], seen)
    for _, c in ipairs(walls[key].columns) do
      if c.sig ~= plain then
        for i = 1, #c.tops do
          lids[#lids + 1] = { tx = c.tx, ty = c.y0 + i - 1, h = c.hs[i], tile = tiles[i] }
        end
      end
    end
  end
  return lids
end

-- Adds `lids` to S.objectQuads.  `tileset`: the map's atlas record.
function VoxelWallTops.add(S, lids, tileset)
  local perRow = tileset.tilesPerRow or 16
  local aw, ah = tileset.imageWidth or perRow * 8, tileset.imageHeight or 48
  local inset = 0.02
  for _, lid in ipairs(lids) do
    local t, h = lid.tile, lid.h + VoxelWallTops.RAISE
    local x0, z0 = lid.tx * 8, lid.ty * 8
    local ax, ay = (t % perRow) * 8, math.floor(t / perRow) * 8
    local u0, u1 = (ax + inset) / aw, (ax + 8 - inset) / aw
    local v0, v1 = (ay + inset) / ah, (ay + 8 - inset) / ah
    S.objectQuads[#S.objectQuads + 1] = {
      { x0, h, z0 }, { x0 + 8, h, z0 }, { x0 + 8, h, z0 + 8 }, { x0, h, z0 + 8 },
      uv = { { u0, v0 }, { u1, v0 }, { u1, v1 }, { u0, v1 } }, shade = VoxelWallTops.SHADE, cartWallTop = true,
    }
  end
end

-- The lids on one built scene, once (his Structures caches it per map).
function VoxelWallTops.apply(S, map, baseClass)
  if type(S) ~= "table" or S.cartWallTops or type(S.objectQuads) ~= "table" then return 0 end
  S.cartWallTops = true
  local def = map and map.def
  if not (def and VoxelWallTops.ENVIRONMENTS[def.environment] and map.tileset) then return 0 end
  local lids = VoxelWallTops.plan(S, map, baseClass)
  VoxelWallTops.add(S, lids, map.tileset)
  return #lids
end

-- Wraps the mod's Structures.forMap (V: the mod's exported lib).
function VoxelWallTops.install(V)
  local okS, Structures = pcall(V.require, "Structures")
  local okT, TileShape = pcall(V.require, "TileShape")
  if not (okS and type(Structures) == "table" and type(Structures.forMap) == "function") then return false end
  if not (okT and type(TileShape) == "table" and type(TileShape.baseClass) == "function") then return false end
  if Structures.cartWallTopsWrapped then return true end
  local forMap = Structures.forMap
  Structures.forMap = function(map, ...)
    local S = forMap(map, ...)
    -- The back wall behind furniture first (compat/VoxelWallBacks.lua):
    -- the raised runs then take lids as the other wall columns do.
    local okB, Backs = pcall(require, here .. "VoxelWallBacks")
    if okB and type(Backs) == "table" and type(S) == "table" and map then
      pcall(Backs.apply, S, map, TileShape.baseClass, Backs.walkableOf(map))
    end
    pcall(VoxelWallTops.apply, S, map, TileShape.baseClass)
    return S
  end
  Structures.cartWallTopsWrapped = true
  return true
end

return VoxelWallTops
