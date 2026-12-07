-- Playtest (2026-12-04, "a worthy entrance"): the way into the Hall of Fame
-- did not look like one in 3D.  The mod stood Lance's back wall as a low
-- box with its art lying on the roof, so the door could not be seen, and
-- every dragon statue of the room was a square block with the statue's
-- picture repeated on its faces.
--
-- For the room voxel/league_rooms.lua gives a `hall`, this answers:
-- * shape: the back wall's tiles as one flat-topped block (taller between
--   the two dragons, where the gate is), and the statues' tiles as floor;
-- * quads: the wall's own art standing upright on its front, the door
--   block's tiles (closed or open, as the room's script left them) between
--   the dragons, the two dragons as half columns engaged in the wall (the
--   cell in front of each is walkable) and the hall's eight statues as
--   round columns on a low plinth the size of the two cells they block.
-- compat/VoxelRooms.lua calls both from its wraps.  The 2D room, its
-- blocks and its collisions are untouched.
local VoxelHall = {}

VoxelHall.SHADE = 0.9

local function source(map, tx, ty)
  local t = map:tileAt(tx, ty)
  if t == nil then return nil end
  local rec = map.tileset
  return rec and rec.sources and rec.sources[t + 1] or t
end

-- The first tile of the sheet drawn from source tile `src` (the sheet has a
-- tile per source and palette; the first is the wall's own).
local function numberOf(rec, src)
  for i, s in ipairs(rec.sources or {}) do
    if s == src then return i - 1 end
  end
  return src
end

-- The atlas uv of the part u0f..u1f, v0f..v1f of tile `t`.
local function uvOf(rec, t, u0f, u1f, v0f, v1f)
  local perRow = rec.tilesPerRow or 16
  local aw, ah = rec.imageWidth or perRow * 8, rec.imageHeight or 48
  local ax, ay = (t % perRow) * 8, math.floor(t / perRow) * 8
  local e = 0.02
  local w = 8 - 2 * e
  local u0, u1 = (ax + e + w * (u0f or 0)) / aw, (ax + e + w * (u1f or 1)) / aw
  local v0, v1 = (ay + e + w * (v0f or 0)) / ah, (ay + e + w * (v1f or 1)) / ah
  return { { u0, v0 }, { u1, v0 }, { u1, v1 }, { u0, v1 } }
end

local function inRange(v, a, b) return v >= a and v <= b end

-- Whether (tx, ty) is a tile of one of the hall's statues.
function VoxelHall.statueAt(hall, tx, ty)
  local st = hall.statues
  if not st then return false end
  for _, c in ipairs(st.cols) do
    if tx == c or tx == c + 1 then
      for _, r in ipairs(st.rows) do
        if inRange(ty, r, r + st.tiles - 1) then return true end
      end
    end
  end
  return false
end

-- The height the hall gives tile (tx, ty), or nil where it says nothing.
function VoxelHall.heightAt(hall, tx, ty)
  local w, g, c = hall.wall, hall.gate, hall.columns
  if inRange(tx, w.x0, w.x1) and inRange(ty, w.y0, w.y1) then
    return hall.base + (inRange(tx, g.x0, g.x1) and g.h or w.h)
  end
  -- the dragons' feet, on the dais's first row
  if ty == w.y1 + 1 then
    for _, col in ipairs(c.cols) do
      if tx == col or tx == col + 1 then return hall.base end
    end
  end
  if VoxelHall.statueAt(hall, tx, ty) then return 0 end
  return nil
end

-- `s` as the hall stands it; `withH` is VoxelRooms' shape copier.
function VoxelHall.shape(hall, s, tx, ty, withH)
  local h = VoxelHall.heightAt(hall, tx, ty)
  if h == nil then return nil end
  return withH(s, h, true)
end

-- Whether the door stands open (the room's script swapped its block).
function VoxelHall.isOpen(map, hall)
  local d = hall.door
  return source(map, d.x0, d.y0 + 1) ~= d.closed[2][1]
end

-- A round column of `sides` faces around (cx, cz), `rows` tile rows of the
-- 16 px wide art at tile (col0, row0) wrapped on it from `base` up to
-- `base + height`.  `half`: only the faces towards the camera, for a
-- column engaged in a wall.
local function column(add, rec, tileAt, o)
  local N, R = o.sides, o.radius
  local rowH = o.height / o.rows
  for k = 0, N - 1 do
    local a0, a1 = (k / N) * 2 * math.pi, ((k + 1) / N) * 2 * math.pi
    local mid = (a0 + a1) / 2
    local front = math.sin(mid) > 0
    if front or not o.half then
      local xa, za = math.cos(a0) * R, math.sin(a0) * R
      local xb, zb = math.cos(a1) * R, math.sin(a1) * R
      local shade = 0.72 + 0.28 * math.max(0, math.sin(mid)) + 0.08 * math.cos(mid)
      -- the art's x (0..16) each edge of the face shows; the back faces
      -- show it mirrored
      local ua, ub = xa / R * 8 + 8, xb / R * 8 + 8
      if not front then ua, ub = 16 - ua, 16 - ub end
      local tcol = math.min(ua, ub) >= 8 - 1e-6 and 1 or 0
      local fa = math.max(0, math.min(1, (ua - tcol * 8) / 8))
      local fb = math.max(0, math.min(1, (ub - tcol * 8) / 8))
      for r = 0, o.rows - 1 do
        local top, bot = o.base + (o.rows - r) * rowH, o.base + (o.rows - 1 - r) * rowH
        add({ o.cx + xb, top, o.cz + zb }, { o.cx + xa, top, o.cz + za }, { o.cx + xa, bot, o.cz + za },
          { o.cx + xb, bot, o.cz + zb }, uvOf(rec, tileAt(o.col0 + tcol, o.row0 + r), fb, fa), shade)
      end
    end
  end
  local hTop, back = o.base + o.height, o.half and 0 or 1
  local uv = uvOf(rec, o.capTile, 0.45, 0.55, 0.45, 0.55)
  for k = 0, N / 2 - 1 do
    local a0, a1 = (k / N) * 2 * math.pi, ((k + 1) / N) * 2 * math.pi
    add({ o.cx + math.cos(a0) * R, hTop, o.cz - math.sin(a0) * R * back },
      { o.cx + math.cos(a1) * R, hTop, o.cz - math.sin(a1) * R * back },
      { o.cx + math.cos(a1) * R, hTop, o.cz + math.sin(a1) * R },
      { o.cx + math.cos(a0) * R, hTop, o.cz + math.sin(a0) * R }, uv, 1)
  end
end

-- The back wall and the gate's block.
local function wallQuads(hall, c)
  local rec, add, front, T, raw = c.rec, c.add, c.front, c.T, c.raw
  local D, w, g, z, SH = hall.base, hall.wall, hall.gate, c.z, VoxelHall.SHADE
  local artRows = w.y1 - w.y0 + 1
  for tx = w.x0, w.x1 do
    local x0, x1 = tx * 8, tx * 8 + 8
    local inGate = inRange(tx, g.x0, g.x1)
    local H = inGate and g.h or w.h
    if inGate then
      -- the gate's block: its trim on top, plain wall under it
      c.part = "gate"
      local rows = math.floor(H / 8 + 0.5)
      for i = 1, rows do
        local t = (i == 1 and g.cap) or (i == rows and g.foot) or g.fill
        front(x0, x1, D + H - (i - 1) * 8, D + H - i * 8, z, uvOf(rec, T(t)), SH)
      end
    else
      -- the wall: its own art upright at the top, plain wall under it
      c.part = "wall"
      for i = 0, artRows - 1 do
        front(x0, x1, D + H - i * 8, D + H - (i + 1) * 8, z, uvOf(rec, raw(tx, w.y0 + i)), SH)
      end
      local y = D + H - artRows * 8
      while y > D + 0.01 do
        front(x0, x1, y, math.max(D, y - 8), z, uvOf(rec, T(w.fill)), SH)
        y = y - 8
      end
    end
    -- its top, dark (the mod would lay the wall's art on it)
    c.part = "top"
    for ty = w.y0, w.y1 do
      add({ x0, D + H + 0.06, ty * 8 }, { x1, D + H + 0.06, ty * 8 }, { x1, D + H + 0.06, ty * 8 + 8 },
        { x0, D + H + 0.06, ty * 8 + 8 }, uvOf(rec, T(hall.top)), 0.6)
    end
  end
  -- the gate's sides, where it stands over the wall
  c.part = "gate"
  for ty = w.y0, w.y1 do
    local hh = w.h
    while hh < g.h - 0.01 do
      local top, bot = D + math.min(g.h, hh + 8), D + hh
      local xl, xr = g.x0 * 8, g.x1 * 8 + 8
      local za, zb, uv = ty * 8, ty * 8 + 8, uvOf(rec, T(g.fill))
      add({ xl, top, za }, { xl, top, zb }, { xl, bot, zb }, { xl, bot, za }, uv, 0.7)
      add({ xr, top, zb }, { xr, top, za }, { xr, bot, za }, { xr, bot, zb }, uv, 0.7)
      hh = hh + 8
    end
  end
end

-- The door in the gate, shut or open.
local function doorQuads(map, hall, c)
  local rec, add, front, T, raw = c.rec, c.add, c.front, c.T, c.raw
  local D, d, z = hall.base, hall.door, c.z
  -- the door: the block's own tiles, `height` tall
  local open = VoxelHall.isOpen(map, hall)
  local cols, rows = d.x1 - d.x0 + 1, d.y1 - d.y0 + 1
  local rowH = d.height / rows
  local zd = z + 0.1
  c.part = "door"
  for i = 0, cols - 1 do
    for r = 0, rows - 1 do
      local dark = open and source(map, d.x0 + i, d.y0 + r) == d.passage
      front((d.x0 + i) * 8, (d.x0 + i + 1) * 8, D + (rows - r) * rowH, D + (rows - 1 - r) * rowH, zd,
        uvOf(rec, raw(d.x0 + i, d.y0 + r)), dark and 0 or 1)
    end
  end
  if open then
    -- its leaves swung out against the dragons
    c.part = "leaf"
    local half = cols / 2
    for side = 0, 1 do
      local x = side == 0 and d.x0 * 8 + 2 or (d.x1 + 1) * 8 - 2
      for i = 0, half - 1 do
        for r = 1, rows - 1 do
          local za, zb = zd + i * 8, zd + (i + 1) * 8
          local top, bot = D + (rows - r) * rowH, D + (rows - 1 - r) * rowH
          if r == 1 then top = top - rowH / 4 end
          local col = side == 0 and (half - i) or (half + 1 + i)
          add({ x, top, za }, { x, top, zb }, { x, bot, zb }, { x, bot, za }, uvOf(rec, T(d.closed[r + 1][col])), 0.8)
        end
      end
    end
  end
end

-- The gate's dragons and the hall's statues.
local function dragonQuads(hall, c)
  local rec, add, front, T, raw = c.rec, c.add, c.front, c.T, c.raw
  local D, w = hall.base, hall.wall
  local capTile = T(hall.gold)
  -- the gate's dragons
  local cs = hall.columns
  c.part = "column"
  for _, col in ipairs(cs.cols) do
    column(add, rec, raw, { sides = cs.sides, radius = cs.radius, half = true, cx = col * 8 + 8,
      cz = (w.y1 + 1) * 8, base = D, height = cs.height, rows = cs.rows, col0 = col, row0 = cs.y0, capTile = capTile })
  end

  -- the hall's statues, each on its plinth
  local st = hall.statues
  local gold = uvOf(rec, capTile)
  for _, row0 in ipairs(st.rows) do
    for _, col in ipairs(st.cols) do
      local x0, x1, z0, z1, ph = col * 8, col * 8 + 16, row0 * 8, (row0 + st.tiles) * 8, st.plinth
      local footL, footR = raw(col, row0 + st.tiles - 1), raw(col + 1, row0 + st.tiles - 1)
      local band = 1 - ph / 8
      c.part = "plinth"
      for i = 0, 1 do
        for j = 0, st.tiles - 1 do
          local xa, za = x0 + i * 8, z0 + j * 8
          add({ xa, ph, za }, { xa + 8, ph, za }, { xa + 8, ph, za + 8 }, { xa, ph, za + 8 }, gold, 1)
        end
        front(x0 + i * 8, x0 + i * 8 + 8, ph, 0, z1, uvOf(rec, i == 0 and footL or footR, 0, 1, band, 1), 0.95)
      end
      for j = 0, st.tiles - 1 do
        local za, zb = z0 + j * 8, z0 + j * 8 + 8
        add({ x0, ph, za }, { x0, ph, zb }, { x0, 0, zb }, { x0, 0, za }, uvOf(rec, footL, 0, 1, band, 1), 0.7)
        add({ x1, ph, zb }, { x1, ph, za }, { x1, 0, za }, { x1, 0, zb }, uvOf(rec, footR, 0, 1, band, 1), 0.8)
      end
      c.part = "statue"
      column(add, rec, raw, { sides = st.sides, radius = st.radius, half = false, cx = col * 8 + 8,
        cz = (z0 + z1) / 2, base = ph, height = st.height, rows = st.tiles, col0 = col, row0 = row0,
        capTile = capTile })
    end
  end
end

-- The hall's quads on `map`, each tagged with its `part` (wall, top, gate,
-- door, leaf, column, plinth, statue).
function VoxelHall.quads(map, hall)
  local rec = map.tileset
  if not rec then return nil end
  local q = {}
  local c = { rec = rec, z = (hall.wall.y1 + 1) * 8 + 0.06 }
  function c.add(a, b, cc, d, uv, shade)
    q[#q + 1] = { a, b, cc, d, uv = uv, shade = shade or 1, own = true, cartHall = c.part }
  end
  function c.front(x0, x1, top, bot, zz, uv, shade)
    c.add({ x0, top, zz }, { x1, top, zz }, { x1, bot, zz }, { x0, bot, zz }, uv, shade)
  end
  function c.T(src) return numberOf(rec, src) end
  function c.raw(tx, ty) return map:tileAt(tx, ty) end
  wallQuads(hall, c)
  doorQuads(map, hall, c)
  dragonQuads(hall, c)
  return q
end

-- Adds the hall's quads to scene `S` of `map`, once.
function VoxelHall.add(S, map, hall)
  if type(S) ~= "table" or S.cartHall or type(S.objectQuads) ~= "table" then return S end
  S.cartHall = true
  for _, quad in ipairs(VoxelHall.quads(map, hall) or {}) do S.objectQuads[#S.objectQuads + 1] = quad end
  return S
end

return VoxelHall
