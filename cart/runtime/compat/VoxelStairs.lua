-- Playtest (2026-11-17): the stairs of the Department Stores, the houses
-- and the gates stood as flat tiles in 3D.
--
-- Gmarc's Crystal profile pins each staircase to one of his stair classes
-- (stair_e, stair_w, stair_n and their stair_down_ twins), whose models draw
-- the flight.  The cart left those pins out (VoxelShapes.inherited) because
-- his ground height lifted whoever stood on a stair by the class's height:
-- Gen2.groundHeightAt skips the stairs by comparing class names with the
-- shape's art ("stair"), so the check never matches, and the player who
-- arrived on Sprout Tower's stairs stood a tile above them.
--
-- The cart answers floor level (0) for a cell whose tile is in a stair
-- class, as the 2D game shows the player on a staircase, and keeps his
-- pins, so the flights are drawn again.
--
-- Playtest (2026-11-17): a cave's stairs climb from one floor to a higher
-- one (Mt. Mortar, Mt. Moon, Cerulean Cave...: TILESET_CAVE's $34/$35),
-- so floor level drew the player sunk into the flight.  When the cells at
-- the two ends of the flight stand at different heights, the stair answers
-- halfway between them; a building's stairs (a warp at one end, floor at
-- the other, or a wall behind the warp) keep floor level: only an end the
-- player can walk on counts.
local VoxelStairs = {}

-- Polished's walkable collision codes (voxel/HouseScan.lua's list).
VoxelStairs.WALKABLE = {}
for _, c in ipairs({ 0x00, 0x01, 0x18, 0x14, 0x24, 0x27, 0x29, 0x70, 0x71, 0x72, 0x76, 0x7a, 0x7b, 0x7e,
  0xa0, 0xa1, 0xa2, 0xa3, 0xa4, 0xa5, 0xa6, 0xa7, 0xb0, 0xb1, 0xb2, 0xb3 }) do VoxelStairs.WALKABLE[c] = true end

-- The flight's axis from the class name: "ns" for stair_n / stair_s and
-- their down twins, "ew" for east and west, nil when the name does not say.
function VoxelStairs.axis(class)
  if type(class) ~= "string" then return nil end
  local dir = class:match("^stair_down_(%a)") or class:match("^stair_(%a)")
  if dir == "n" or dir == "s" then return "ns" end
  if dir == "e" or dir == "w" then return "ew" end
  return nil
end

-- The stair cell's height: halfway between the ends' heights `a` and `b`
-- when they differ, floor level otherwise.
function VoxelStairs.between(a, b)
  if type(a) ~= "number" or type(b) ~= "number" or a == b then return 0 end
  return math.floor((a + b) / 2 + 0.5)
end

-- Whether TileShape's shape `s` is one of the mod's stair classes.
function VoxelStairs.isStair(s, baseClass)
  if type(s) ~= "table" then return false end
  if s.art == "stair" then return true end
  local base = baseClass and baseClass(s) or s.class
  return type(base) == "string" and base:find("^stair") ~= nil
end

-- Wraps the mod's Gen2.groundHeightAt (V: the mod's exported lib).
function VoxelStairs.install(V)
  local ok, Gen2 = pcall(V.require, "Gen2")
  if not (ok and type(Gen2) == "table" and type(Gen2.groundHeightAt) == "function") then return false end
  if Gen2.cartStairsWrapped then return true end
  local okShape, TileShape = pcall(V.require, "TileShape")
  if not (okShape and type(TileShape) == "table" and type(TileShape.at) == "function") then return false end
  local original = Gen2.groundHeightAt
  Gen2.groundHeightAt = function(map, shapes, cx, cy)
    local h = original(map, shapes, cx, cy)
    if not h or h <= 0 or not (map and map.tileAt) then return h end
    local tx, ty = cx * 2, cy * 2
    local tile = map:tileAt(tx, ty)
    if tile == nil then return h end
    local okAt, s = pcall(TileShape.at, map, shapes, tile, tx, ty)
    if not (okAt and VoxelStairs.isStair(s, TileShape.baseClass)) then return h end
    local function at(x, y)
      local c = map.cellCollision and map:cellCollision(x, y)
      if c == nil or not VoxelStairs.WALKABLE[c] then return nil end
      return original(map, shapes, x, y)
    end
    local base = TileShape.baseClass and TileShape.baseClass(s) or s.class
    local axis = VoxelStairs.axis(base) or VoxelStairs.axis(s.class)
    if axis == "ns" then
      return VoxelStairs.between(at(cx, cy - 1), at(cx, cy + 1))
    elseif axis == "ew" then
      return VoxelStairs.between(at(cx - 1, cy), at(cx + 1, cy))
    end
    return 0
  end
  Gen2.cartStairsWrapped = true
  VoxelStairs.installWells(V)
  return true
end

-- Playtest (2026-11-25): the house's stairs down (to the basement, and
-- from it to the Day Care) were a black hole in 3D.  gpicart wants them a
-- stairwell, a pit going down, but one that shows its steps.  Gmarc's
-- stair_down_ classes dig that pit one cell wide below the floor; three
-- things made it black:
-- * its far end (the wall the flight runs under, facing the camera on a
--   flight going north) is drawn at 15% light on purpose, a dark opening;
-- * the end, the risers and the side walls wear one pixel column or a
--   slice of the 2D drawing, and Polished's drawing of the stairs down is
--   mostly black (the dark below the first step);
-- * his mesher's floor contact shading (ChunkMesher's groundShades)
--   darkens a corner by its height under 6 px, and below the floor the
--   factor goes under zero.
-- On the cart's own house maps the cart dresses the pit in the same
-- tileset's stairs up (a light flight with a line per step): the treads
-- wear its bands, the walls, risers and end one light pixel of it, and
-- every quad gets its own corner shades (a table, which groundShades
-- keeps as it is), darker with depth.  Polished's own maps keep his pit.
--
-- Map id prefix -> record id prefix -> { down = { [stairs down source
-- tile] = stairs up source tile }, light = { source tile, x, y } (a light
-- pixel of the stairs up) }.
VoxelStairs.WELLS = {
  CART_HOUSE = {
    GLEAMING_JOHTO_HOUSE = {
      down = { [0x2e] = 0x2c, [0x2f] = 0x2d, [0x3e] = 0x3c, [0x3f] = 0x3d },
      light = { 0x2c, 3, 1 },
    },
  },
}
-- His stairwell shades (lib/Structures.lua, STAIR_SHADE): the tread's
-- keeps its art; every other face is relit to the cart's.
VoxelStairs.WELL_TREAD = 0.8
VoxelStairs.WELL_FACES = { [0.9] = 0.9, [0.55] = 0.7, [0.82] = 0.78, [0.15] = 0.62 }

-- The mod's Structures key of tile (tx, ty) (lib/Structures.lua, keyOf).
local function keyOf(tx, ty)
  return (ty + 64) * 4096 + (tx + 64)
end

local function prefixed(t, name)
  for prefix, v in pairs(t) do
    if tostring(name or ""):sub(1, #prefix) == prefix then return v end
  end
  return nil
end

-- `map`'s well: { swaps = { [down tile id] = up tile id }, light = { tile
-- id, x, y } }, or nil when it has none.
function VoxelStairs.wellOf(map)
  local record = map and map.tileset
  if type(record) ~= "table" or type(record.sources) ~= "table" then return nil end
  local spec = prefixed(prefixed(VoxelStairs.WELLS, map.id) or {}, record.id)
  if not spec then return nil end
  local idOf = {}
  for n, source in ipairs(record.sources) do
    local a = record.tileAttrs and record.tileAttrs[n]
    if not (a and (a.xFlip or a.yFlip)) and idOf[source] == nil then idOf[source] = n - 1 end
  end
  local swaps, any = {}, false
  for down, up in pairs(spec.down) do
    if idOf[down] and idOf[up] then swaps[idOf[down]] = idOf[up] any = true end
  end
  local light = spec.light and idOf[spec.light[1]]
  if not (any and light) then return nil end
  return { swaps = swaps, light = { light, spec.light[2], spec.light[3] } }
end

-- A corner's shade at height `y` (under 0: below the floor): `shade`,
-- down to 55% of it 16 px deep.
function VoxelStairs.wellShade(shade, y)
  if type(y) ~= "number" or y >= 0 then return shade end
  return shade * math.max(0.55, 1 + y * 0.45 / 16)
end

-- Relights the quads of `quads` from index `from` that reach under the
-- floor: `uv` = { u, v } of the light pixel for every face but a tread.
function VoxelStairs.relight(quads, from, uv)
  for i = from, #(quads or {}) do
    local q = quads[i]
    if type(q) == "table" and type(q.shade) == "number" then
      local low = false
      for c = 1, 4 do
        if type(q[c]) == "table" and type(q[c][2]) == "number" and q[c][2] < 0 then low = true end
      end
      if low then
        local base = q.shade
        if base ~= VoxelStairs.WELL_TREAD then
          base = VoxelStairs.WELL_FACES[base] or base
          if uv then q.uv = { { uv[1], uv[2] }, { uv[1], uv[2] }, { uv[1], uv[2] }, { uv[1], uv[2] } } end
        end
        q.shade = { VoxelStairs.wellShade(base, q[1][2]), VoxelStairs.wellShade(base, q[2][2]),
          VoxelStairs.wellShade(base, q[3][2]), VoxelStairs.wellShade(base, q[4][2]) }
      end
    end
  end
end

-- The atlas uv of pixel (x, y) of tile `tile` on `record` (as the mod's
-- stairCell reads it).
function VoxelStairs.pixelUV(record, tile, x, y)
  local perRow = record.tilesPerRow or 16
  local w, h = record.imageWidth or 128, record.imageHeight or 48
  return { ((tile % perRow) * 8 + x + 0.5) / w, (math.floor(tile / perRow) * 8 + y + 0.5) / h }
end

-- Wraps the mod's Structures.buildStairs: on a map with a well, while it
-- builds, its stairs down cells' tiles read as the stairs up (its tiles
-- only feed the drawing), then are given back and the pit is relit.
function VoxelStairs.installWells(V)
  local ok, Structures = pcall(V.require, "Structures")
  if not (ok and type(Structures) == "table" and type(Structures.buildStairs) == "function") then return false end
  if Structures.cartWellsWrapped then return true end
  local original = Structures.buildStairs
  Structures.buildStairs = function(S, map, x0, x1, y0, y1)
    local well = S and S.tileAt and S.objectQuads and VoxelStairs.wellOf(map)
    if not well then return original(S, map, x0, x1, y0, y1) end
    local from = #S.objectQuads + 1
    local tiles = {}
    for ty = y0, y1 do
      for tx = x0, x1 do
        local k = keyOf(tx, ty)
        local up = well.swaps[S.tileAt[k]]
        if up then tiles[k] = S.tileAt[k] S.tileAt[k] = up end
      end
    end
    local results = { pcall(original, S, map, x0, x1, y0, y1) }
    for k, tile in pairs(tiles) do S.tileAt[k] = tile end
    if not results[1] then error(results[2], 0) end
    if next(tiles) then
      local l = well.light
      VoxelStairs.relight(S.objectQuads, from, VoxelStairs.pixelUV(map.tileset, l[1], l[2], l[3]))
    end
    return unpack(results, 2)
  end
  Structures.cartWellsWrapped = true
  return true
end

return VoxelStairs
