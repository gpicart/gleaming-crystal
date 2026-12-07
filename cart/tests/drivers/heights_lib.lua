-- The 3D height audit (playtest 2026-11-27, Rugged Road and Snowtop): where
-- the heights Gmarc's Voxel Mod (and the cart's mountain floors) give a map
-- disagree with what its 2D drawing says.  Plain Lua, no mod and no game:
-- voxelheights.lua feeds it each map, tests/polished_cart_voxel_heights_test.lua
-- a fixture.
--
-- The checks (the tsv's `check` column):
--
--   step     two walkable cells side by side, with no wall edge, ledge or
--            stairs between them, more than Heights.STEP px apart in 3D: the
--            player walks across a drop the 2D does not draw (the Rugged
--            Road's sand "pits")
--   face     a cliff face N tile rows tall (drawn south of its floor) whose
--            floor above stands more than 8 px short of N x 8 px over the
--            floor below
--   rim      a side rim (the rock edge drawn on the high side of a drop to
--            the west or east) whose high side does not stand over its low
--            side (Snowtop's plateaus)
--   ledge    a jump ledge whose landing stands over its take-off
--   sunk     a tree, rock or other stamped model whose base is under the
--            lowest floor or water beside it (the trees "under the water")
--
-- Cases of one map within Heights.NEAR cells of each other make a zone; the
-- zone is what gets a picture.
local Heights = {}

Heights.STEP = 4
Heights.NEAR = 3
Heights.CHECKS = { "step", "face", "rim", "ledge", "sunk" }

-- Polished's collision bytes (constants/collision_constants.asm).
local LEDGE = { [0xa0] = { 1, 0 }, [0xa1] = { -1, 0 }, [0xa2] = { 0, -1 }, [0xa3] = { 0, 1 },
  [0xa4] = { 1, 1 }, [0xa5] = { -1, 1 } }
Heights.LEDGE = LEDGE
-- One-side walls: the cell's edges that are blocked.
local DWALL = {
  [0xb0] = { { 1, 0 } }, [0xb1] = { { -1, 0 } }, [0xb2] = { { 0, -1 } }, [0xb3] = { { 0, 1 } },
  [0xb4] = { { 0, 1 }, { 1, 0 } }, [0xb5] = { { 0, 1 }, { -1, 0 } },
  [0xb6] = { { 0, -1 }, { 1, 0 } }, [0xb7] = { { 0, -1 }, { -1, 0 } },
}
local WATER = { [0x24] = true, [0x27] = true, [0x29] = true, [0x38] = true, [0x39] = true, [0x3a] = true,
  [0x3b] = true }

-- Side rims per tileset: source tiles of Polished's sheet drawn on the high
-- side of a drop to the west (`west`) or to the east (`east`).
Heights.RIMS = {
  TILESET_JOHTO_OVERCAST = { west = { 0x39 }, east = { 0x3b } },
  TILESET_JOHTO_MODERN = { west = { 0x39 }, east = { 0x3b } },
  TILESET_JOHTO_TRADITIONAL = { west = { 0x39 }, east = { 0x3b } },
  TILESET_FOREST = { west = { 0x36 }, east = { 0x38 } },
}

local function set(list)
  local s = {}
  for _, v in ipairs(list or {}) do s[v] = true end
  return s
end

-- Whether moving from cell c (collision byte) by (dx, dy) is blocked by its
-- one-side walls.
local function edgeBlocked(c, dx, dy)
  for _, e in ipairs(DWALL[c] or {}) do
    if e[1] == dx and e[2] == dy then return true end
  end
  return false
end

-- `m`: { id, tileset, W, H (cells),
--   coll(cx, cy) -> collision byte or nil,
--   walkable(cx, cy) -> bool (land the player stands on),
--   tile(tx, ty) -> source tile of Polished's sheet or nil,
--   h(tx, ty) -> the tile's ground height in 3D (px),
--   stamps = { { x0, z0, x1, z1 (world px, 8 a tile), base (px) }, ... },
--   data = { face = {[t] = true}, stair = {[t] = true} } or nil (the
--     mountain-levels tile lists of its tileset) }
-- Returns a list of cases { map, check, cx, cy, want, got, note }.
function Heights.forMap(m)
  local out = {}
  local W, H = m.W, m.H
  local data = m.data or {}
  local face, stair = data.face or {}, data.stair or {}
  local rims = Heights.RIMS[m.tileset] or {}
  local rimW, rimE = set(rims.west), set(rims.east)
  local function inside(x, y) return x >= 0 and y >= 0 and x < W and y < H end
  local function walk(x, y) return inside(x, y) and m.walkable(x, y) and not WATER[m.coll(x, y) or 0] end
  local function hc(x, y)
    local best
    for t = 0, 3 do
      local v = m.h(x * 2 + t % 2, y * 2 + math.floor(t / 2))
      if v and (not best or v > best) then best = v end
    end
    return best or 0
  end
  local function hasTile(x, y, sset)
    for t = 0, 3 do
      local s = m.tile(x * 2 + t % 2, y * 2 + math.floor(t / 2))
      if s and sset[s] then return s end
    end
    return nil
  end
  local function add(check, x, y, want, got, note)
    out[#out + 1] = { map = m.id, check = check, cx = x, cy = y, want = want, got = got, note = note or "" }
  end

  -- step
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      if walk(x, y) and not LEDGE[m.coll(x, y)] and not hasTile(x, y, stair) then
        for _, d in ipairs({ { 1, 0 }, { 0, 1 } }) do
          local nx, ny = x + d[1], y + d[2]
          if walk(nx, ny) and not LEDGE[m.coll(nx, ny)] and not hasTile(nx, ny, stair)
              and not edgeBlocked(m.coll(x, y), d[1], d[2]) and not edgeBlocked(m.coll(nx, ny), -d[1], -d[2]) then
            local a, b = hc(x, y), hc(nx, ny)
            if math.abs(a - b) > Heights.STEP then
              add("step", x, y, 0, a - b, ("to %d,%d"):format(nx, ny))
            end
          end
        end
      end
    end
  end

  -- face: per tile column, each run of face tiles between two walkable cells
  for tx = 0, W * 2 - 1 do
    local ty = 0
    while ty < H * 2 do
      local s = m.tile(tx, ty)
      if s and face[s] then
        local y0 = ty
        while ty < H * 2 and m.tile(tx, ty) and face[m.tile(tx, ty)] do ty = ty + 1 end
        local cx = math.floor(tx / 2)
        local above, below = math.floor((y0 - 1) / 2), math.floor(ty / 2)
        if walk(cx, above) and walk(cx, below) then
          local want, got = (ty - y0) * 8, hc(cx, above) - hc(cx, below)
          if got < want - 8 then add("face", cx, math.floor(y0 / 2), want, got, ("%d rows"):format(ty - y0)) end
        end
      else
        ty = ty + 1
      end
    end
  end

  -- rim: the nearest walkable cell (two at most) each side of the rim
  local function nearest(x, y, dx)
    for i = 1, 2 do
      if walk(x + dx * i, y) then return x + dx * i end
      if not inside(x + dx * i, y) then return nil end
    end
    return nil
  end
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      if not walk(x, y) then
        local west, east = hasTile(x, y, rimW), hasTile(x, y, rimE)
        if west or east then
          local lowDx = west and -1 or 1
          local lo, hi = nearest(x, y, lowDx), nearest(x, y, -lowDx)
          if lo and hi then
            local got = hc(hi, y) - hc(lo, y)
            if got < Heights.STEP then add("rim", x, y, 16, got, west and "drop west" or "drop east") end
          end
        end
      end
    end
  end

  -- ledge
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local d = LEDGE[m.coll(x, y) or 0]
      if d then
        local from = hc(x, y)
        if walk(x - d[1], y - d[2]) then from = math.max(from, hc(x - d[1], y - d[2])) end
        local lx, ly = x + d[1], y + d[2]
        if not walk(lx, ly) then lx, ly = x + 2 * d[1], y + 2 * d[2] end
        if walk(lx, ly) and hc(lx, ly) > from + Heights.STEP then
          add("ledge", x, y, 0, hc(lx, ly) - from, ("lands %d,%d"):format(lx, ly))
        end
      end
    end
  end

  -- sunk: a stamp's base under every floor and water beside its footprint
  for _, st in ipairs(m.stamps or {}) do
    local cx0, cz0 = math.floor(st[1] / 16), math.floor(st[2] / 16)
    local cx1, cz1 = math.floor((st[3] - 0.01) / 16), math.floor((st[4] - 0.01) / 16)
    local low
    for y = cz0 - 1, cz1 + 1 do
      for x = cx0 - 1, cx1 + 1 do
        local ring = x < cx0 or x > cx1 or y < cz0 or y > cz1
        if ring and inside(x, y) and (walk(x, y) or WATER[m.coll(x, y) or 0]) then
          local v = hc(x, y)
          if not low or v < low then low = v end
        end
      end
    end
    if low and st[5] < low - Heights.STEP then
      add("sunk", math.floor((cx0 + cx1) / 2), math.floor((cz0 + cz1) / 2), low, st[5], st.what or "")
    end
  end
  return out
end

-- The zones of one map's cases: cases within Heights.NEAR cells of a zone's
-- case join it.  Each zone: { map, cases = n, checks = {check = n}, cx, cy
-- (its first case), x0, y0, x1, y1 }.
function Heights.zones(cases)
  local zones = {}
  for _, c in ipairs(cases) do
    local hit
    for _, z in ipairs(zones) do
      if z.map == c.map and c.cx >= z.x0 - Heights.NEAR and c.cx <= z.x1 + Heights.NEAR
          and c.cy >= z.y0 - Heights.NEAR and c.cy <= z.y1 + Heights.NEAR then
        hit = z
        break
      end
    end
    if not hit then
      hit = { map = c.map, cases = 0, checks = {}, cx = c.cx, cy = c.cy, x0 = c.cx, y0 = c.cy, x1 = c.cx, y1 = c.cy }
      zones[#zones + 1] = hit
    end
    hit.cases = hit.cases + 1
    hit.checks[c.check] = (hit.checks[c.check] or 0) + 1
    hit.x0, hit.x1 = math.min(hit.x0, c.cx), math.max(hit.x1, c.cx)
    hit.y0, hit.y1 = math.min(hit.y0, c.cy), math.max(hit.y1, c.cy)
  end
  return zones
end

-- A zone's checks as text: "step=4 rim=2", in Heights.CHECKS order.
function Heights.checkList(z)
  local parts = {}
  for _, k in ipairs(Heights.CHECKS) do
    if z.checks[k] then parts[#parts + 1] = k .. "=" .. z.checks[k] end
  end
  return table.concat(parts, " ")
end

return Heights
