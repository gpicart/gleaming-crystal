-- Playtest (2026-12-03): "El pasto se ve cuadrado".  On the Orange Islands
-- (and National Park, Faraway Island, part of the Safari Zone) the tall
-- grass stood in 3D as rows of solid rectangular slabs.
--
-- Gmarc's Structures.buildGrass stands each tall-grass tile up as a thin
-- slab cut to the tile's drawing: every pixel that is not white stands.
-- Johto's and Kanto's grass is a few blades on white, so the cut leaves
-- tufts.  Polished's island, park and jungle grass is a DENSE drawing (a
-- bush of leaves with no white at all), so nothing is cut away and the
-- whole 8x8 tile stands as a block: a wall of boxes, row after row.
--
-- The cart builds those dense tiles itself (his sparse tiles are left to
-- him): the same drawing, but each tile is split into two or three clumps
-- that stand at slightly different depths, and each column of a clump is
-- cut down to a blade tip, so the top edge is a row of points rather than
-- a straight line.  Three cut patterns, picked by the tile's position, so
-- a field does not repeat one stamp.  The clumps are lower on the edges,
-- so the player standing in the grass still shows from the waist up.
local VoxelGrass = {}

-- A grass tile is dense when at least this many of its 64 pixels stand
-- (his rule: not white).  Johto 35, Kanto 41, Ilex 45; the islands 54-64.
VoxelGrass.DENSE = 50

-- Each pattern: the clumps as column ranges, how far each column's tip is
-- cut down from the top (pixels), and each clump's depth offset (pixels,
-- from the tile's middle).
VoxelGrass.PATTERNS = {
  { clumps = { { 0, 2 }, { 3, 5 }, { 6, 7 } },
    cut = { 3, 0, 2, 4, 1, 3, 1, 4 }, dz = { -1, 1, 0 } },
  { clumps = { { 0, 1 }, { 2, 4 }, { 5, 7 } },
    cut = { 2, 4, 3, 0, 2, 4, 1, 3 }, dz = { 1, -1, 0.5 } },
  { clumps = { { 0, 2 }, { 3, 4 }, { 5, 7 } },
    cut = { 4, 1, 3, 2, 0, 3, 0, 2 }, dz = { 0, 1, -1 } },
}

local THICK = 2
local SHADE = { front = 1.0, back = 0.68, side = 0.78, top = 1.0, bottom = 0.55 }

local function keyOf(tx, ty) return (ty + 64) * 4096 + (tx + 64) end

-- The pattern a tile at (tx, ty) wears: neighbours along a row and down a
-- column differ.
function VoxelGrass.patternAt(tx, ty)
  return (tx + ty * 2) % #VoxelGrass.PATTERNS + 1
end

-- Whether pixel (px, py) of the tile stands by his rule.
local function standsFn(data, ax0, ay0)
  return function(px, py)
    if px < 0 or px > 7 or py < 0 or py > 7 then return false end
    local r, g, b, a = data:getPixel(ax0 + px, ay0 + py)
    return a > 0 and math.min(r, g, b) <= 0.83
  end
end

local function origin(tileset, tileId)
  local perRow = tileset.tilesPerRow or 16
  return (tileId % perRow) * 8, math.floor(tileId / perRow) * 8,
    tileset.imageWidth or 128, tileset.imageHeight or 48
end

-- How many of the tile's pixels stand.
function VoxelGrass.density(tileset, data, tileId)
  local ax0, ay0 = origin(tileset, tileId)
  local stands, n = standsFn(data, ax0, ay0), 0
  for py = 0, 7 do
    for px = 0, 7 do
      if stands(px, py) then n = n + 1 end
    end
  end
  return n
end

-- The column -> clump index of a pattern.
local function clumpOf(pattern)
  local of = {}
  for i, c in ipairs(pattern.clumps) do
    for px = c[1], c[2] do of[px] = i end
  end
  return of
end

-- The quads of one dense grass tile (tile-local: x, z in 0..8, y up from
-- the ground), with `pattern` (an entry of PATTERNS).  Same quad layout as
-- the mod's grass template: { 4 corners, uv = 4 uvs, shade = n }.
function VoxelGrass.template(tileset, data, tileId, pattern)
  local ax0, ay0, atlasW, atlasH = origin(tileset, tileId)
  local stands = standsFn(data, ax0, ay0)
  local of = clumpOf(pattern)
  local function on(px, py)
    if px < 0 or px > 7 or py < 0 or py > 7 then return false end
    return py >= pattern.cut[px + 1] and stands(px, py)
  end
  -- a neighbour counts only inside the same clump: clumps stand apart
  local function onIn(px, py, clump)
    return of[px] == clump and on(px, py)
  end
  local quads = {}
  local function texel(px, py)
    return (ax0 + px + 0.5) / atlasW, (ay0 + py + 0.5) / atlasH
  end
  for ci, c in ipairs(pattern.clumps) do
    local zMid = 4 + (pattern.dz[ci] or 0)
    local zB, zF = zMid - THICK / 2, zMid + THICK / 2
    for py = 0, 7 do
      local yTop, yBot = 8 - py, 7 - py
      local ix = c[1]
      while ix <= c[2] do
        if on(ix, py) then
          local ix2 = ix
          while ix2 + 1 <= c[2] and on(ix2 + 1, py) do ix2 = ix2 + 1 end
          local u0 = (ax0 + ix + 0.05) / atlasW
          local u1 = (ax0 + ix2 + 0.95) / atlasW
          local v0 = (ay0 + py + 0.05) / atlasH
          local v1 = (ay0 + py + 0.95) / atlasH
          quads[#quads + 1] = {           -- front
            { ix, yBot, zF }, { ix2 + 1, yBot, zF },
            { ix2 + 1, yTop, zF }, { ix, yTop, zF },
            uv = { { u0, v1 }, { u1, v1 }, { u1, v0 }, { u0, v0 } },
            shade = SHADE.front,
          }
          quads[#quads + 1] = {           -- back
            { ix2 + 1, yBot, zB }, { ix, yBot, zB },
            { ix, yTop, zB }, { ix2 + 1, yTop, zB },
            uv = { { u1, v1 }, { u0, v1 }, { u0, v0 }, { u1, v0 } },
            shade = SHADE.back,
          }
          -- tops and bottoms, pixel by pixel: the tips are ragged
          for px = ix, ix2 do
            local u, v = texel(px, py)
            if not onIn(px, py - 1, ci) then
              quads[#quads + 1] = {
                { px, yTop, zB }, { px + 1, yTop, zB },
                { px + 1, yTop, zF }, { px, yTop, zF },
                uv = { { u, v }, { u, v }, { u, v }, { u, v } },
                shade = SHADE.top,
              }
            end
            if py < 7 and not onIn(px, py + 1, ci) then
              quads[#quads + 1] = {
                { px, yBot, zF }, { px + 1, yBot, zF },
                { px + 1, yBot, zB }, { px, yBot, zB },
                uv = { { u, v }, { u, v }, { u, v }, { u, v } },
                shade = SHADE.bottom,
              }
            end
          end
          -- the run's end walls
          do
            local u, v = texel(ix, py)
            quads[#quads + 1] = {         -- facing -X
              { ix, yBot, zB }, { ix, yBot, zF },
              { ix, yTop, zF }, { ix, yTop, zB },
              uv = { { u, v }, { u, v }, { u, v }, { u, v } },
              shade = SHADE.side,
            }
            u, v = texel(ix2, py)
            quads[#quads + 1] = {         -- facing +X
              { ix2 + 1, yBot, zF }, { ix2 + 1, yBot, zB },
              { ix2 + 1, yTop, zB }, { ix2 + 1, yTop, zF },
              uv = { { u, v }, { u, v }, { u, v }, { u, v } },
              shade = SHADE.side,
            }
          end
          ix = ix2 + 1
        else
          ix = ix + 1
        end
      end
    end
  end
  return quads
end

-- Wraps the mod's Structures.buildGrass (V: the mod's exported lib).  While
-- his pass runs, the dense tiles' shapes read as something other than
-- grass, so he skips them; the cart then stamps its own clumps there.
function VoxelGrass.install(V)
  local ok, Structures = pcall(V.require, "Structures")
  if not (ok and type(Structures) == "table" and type(Structures.buildGrass) == "function") then return false end
  if Structures.cartGrassWrapped then return true end
  local original = Structures.buildGrass
  local hidden = setmetatable({}, { __mode = "k" })
  Structures.buildGrass = function(S, map, x0, x1, y0, y1, data)
    if not (S and S.shapeAt and S.tileAt and S.grassQuads and data and map and map.tileset
      and map.isGrassCell) then
      return original(S, map, x0, x1, y0, y1, data)
    end
    local tileset = map.tileset
    local dense = {}
    local mine = {}
    for ty = y0, y1 do
      for tx = x0, x1 do
        local k = keyOf(tx, ty)
        local s = S.shapeAt[k]
        if s and s.art == "grass" and map:isGrassCell(math.floor(tx / 2), math.floor(ty / 2)) then
          local tileId = S.tileAt[k]
          if dense[tileId] == nil then
            local okD, n = pcall(VoxelGrass.density, tileset, data, tileId)
            dense[tileId] = okD and n >= VoxelGrass.DENSE or false
          end
          if dense[tileId] then
            local proxy = hidden[s]
            if not proxy then
              proxy = setmetatable({ art = "cart_grass" }, { __index = s })
              hidden[s] = proxy
            end
            mine[#mine + 1] = { k = k, s = s, tx = tx, ty = ty, tile = tileId }
            S.shapeAt[k] = proxy
          end
        end
      end
    end
    local results = { pcall(original, S, map, x0, x1, y0, y1, data) }
    for _, m in ipairs(mine) do S.shapeAt[m.k] = m.s end
    if not results[1] then error(results[2], 0) end
    local templates = {}
    local quads = S.grassQuads
    for _, m in ipairs(mine) do
      local p = VoxelGrass.patternAt(m.tx, m.ty)
      local key = m.tile * 8 + p
      local tpl = templates[key]
      if not tpl then
        tpl = VoxelGrass.template(tileset, data, m.tile, VoxelGrass.PATTERNS[p])
        templates[key] = tpl
      end
      local wx, wz = m.tx * 8, m.ty * 8
      for _, q in ipairs(tpl) do
        quads[#quads + 1] = {
          { q[1][1] + wx, q[1][2], q[1][3] + wz },
          { q[2][1] + wx, q[2][2], q[2][3] + wz },
          { q[3][1] + wx, q[3][2], q[3][3] + wz },
          { q[4][1] + wx, q[4][2], q[4][3] + wz },
          uv = q.uv, shade = q.shade,
        }
      end
    end
    return (table.unpack or unpack)(results, 2)
  end
  Structures.cartGrassWrapped = true
  return true
end

return VoxelGrass
