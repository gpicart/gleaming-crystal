-- The cart's own 3D models of the houses Polished drew (PR 7;
-- docs/dev/phase23-plan.md).  Gmarc's models of Crystal's houses do
-- not fit Polished's drawings, so each house drawing on Polished's maps
-- (voxel/HouseScan.lua, from the cache at boot; VoxelShapes.houses) gets a model
-- built here, in the API's format: a tile grid, one surface and voxel
-- edits.  Every voxel is coloured by a pixel of the drawing (`i`, the texel
-- index in the W x H pixels of the grid), as the mod does for its own.
--
-- The shape, in pixels, for a drawing W wide and H tall whose top R rows
-- are roof (F = H - R rows of facade):
--   * the footprint is the drawing's: x 0..W-1, z 0..H-1 (z grows toward
--     the front, as the drawing's rows do);
--   * the facade stands at the front (z = H-1), F high, its pixels as
--     drawn; the back wall wears them too, and the side walls their edge
--     column;
--   * the roof lies over the whole footprint as a gable: its height rises
--     from F at the back and the front to F + R/2 at the middle, and its
--     rows are the roof's drawn rows spread over the depth;
--   * the gable ends (x = 0 and x = W-1) are filled up to the roof with the
--     roof's edge pixels.
local VoxelHouses = {}

VoxelHouses.MAX_CELLS = 65536
-- The largest z a surface may have (ProfileExtensions' validateAsset).
VoxelHouses.SURFACE_Z_MAX = 128

-- The model's surfaces and voxel edits for a drawing of `w` x `h` tiles
-- whose top `roofRows` are roof.
-- How far a door's panel sits back from the facade, in voxels, and where
-- the panel is in a door's 16 px: inside a frame of DOOR_FRAME pixels at the
-- sides and the top, over the DOOR_STEP bottom rows (the step).
VoxelHouses.DOOR_DEPTH = 2
VoxelHouses.DOOR_FRAME = 3
VoxelHouses.DOOR_STEP = 2

-- `doors`: { { first tile column (0-based), width in tiles } } of the
-- drawing's bottom row.  `flat`: the roof lies flat at the
-- facade's top, one voxel thick, and there are no gable ends; the big
-- buildings (Goldenrod's and Celadon's Dept. Stores, Vermilion's and the
-- National Park's large blocks) take it because their gable would pass the
-- mod's 65536 cells a model (ProfileExtensions), and a tall body with a
-- flat roof is what those drawings show anyway.
function VoxelHouses.shape(w, h, roofRows, doors, flat)
  local W, H, R = w * 8, h * 8, roofRows * 8
  local F = H - R
  local D = H
  local ridge = math.max(4, math.floor(R / 2))
  local cells, at = {}, {}
  local function put(x, y, z, sx, sy)
    local k = (y * 512 + z) * 512 + x
    if at[k] then return end
    at[k] = true
    cells[#cells + 1] = { x = x, y = y, z = z, i = sy * W + sx }
  end
  -- the roof's height over depth z
  local function roofY(z)
    local mid = (D - 1) / 2
    return F + math.floor(ridge * (1 - math.abs(z - mid) / mid) + 0.5)
  end
  -- A door's panel: x and y (from the ground) inside a door's frame; the
  -- second value says the pixel is on the panel's edge.
  local FR, ST = VoxelHouses.DOOR_FRAME, VoxelHouses.DOOR_STEP
  local function panel(x, y)
    if y < ST or y > 15 - FR or y >= F then return false end
    for _, d in ipairs(doors or {}) do
      local x0, x1 = d[1] * 8 + FR, (d[1] + d[2]) * 8 - 1 - FR
      if x >= x0 and x <= x1 then
        return true, x == x0 or x == x1 or y == 15 - FR
      end
    end
    return false
  end
  -- walls: the front and the back as drawn, the sides by their edge column;
  -- a door's panel set back from the front.  Playtest (2026-12-02, Route
  -- 16): the back wall wore the front's doors, a door seen from behind the
  -- house; there it takes the nearest wall column's pixels instead.
  local doorCol = {}
  for _, d in ipairs(doors or {}) do
    for c = d[1], d[1] + d[2] - 1 do doorCol[c] = true end
  end
  local function backX(x, y)
    if y >= 16 or not doorCol[math.floor(x / 8)] then return x end
    local c = math.floor(x / 8)
    for k = 1, w do
      if c - k >= 0 and not doorCol[c - k] then return (c - k) * 8 + x % 8 end
      if c + k < w and not doorCol[c + k] then return (c + k) * 8 + x % 8 end
    end
    return x
  end
  for y = 0, F - 1 do
    local sy = H - 1 - y
    for x = 0, W - 1 do
      local inDoor, edge = panel(x, y)
      if inDoor then
        put(x, y, D - 1 - VoxelHouses.DOOR_DEPTH, x, sy)
        if edge then put(x, y, D - 2, x, sy) end
      else
        put(x, y, D - 1, x, sy)
      end
      put(x, y, 0, backX(x, y), sy)
    end
    for z = 1, D - 2 do
      put(0, y, z, backX(0, y), sy)
      put(W - 1, y, z, backX(W - 1, y), sy)
    end
  end
  if flat then
    -- the flat roof, the roof's drawn rows spread over the depth
    for z = 0, D - 1 do
      local sy = math.min(R - 1, math.floor(z * R / D))
      for x = 0, W - 1 do put(x, F, z, x, sy) end
    end
    local surfaces = { { rect = { 0, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = D - 1 } }
    return surfaces, cells
  end
  -- the roof, two voxels thick so a step never leaves a gap
  for z = 0, D - 1 do
    local sy = math.min(R - 1, math.floor(z * R / D))
    local top = roofY(z)
    for x = 0, W - 1 do
      put(x, top, z, x, sy)
      if top - 1 >= F then put(x, top - 1, z, x, sy) end
    end
    -- the gable ends
    for y = F, top - 2 do
      put(0, y, z, 0, sy)
      put(W - 1, y, z, W - 1, sy)
    end
  end
  -- One surface is required; a one-pixel one at the facade's foot, which
  -- the front wall's cell already covers.
  local surfaces = { { rect = { 0, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = D - 1 } }
  return surfaces, cells
end

-- A tower (phase 28: voxel/big.lua's Radio Tower and lighthouse): the
-- drawing is the building's whole front elevation.  Its rows below the top
-- `roofRows` stand up as the facade (F = (h - roofRows) * 8 high) at the
-- front of the box; the body is `depth` tiles deep (`fill`: the whole box);
-- the roof rows lie flat on top over that depth; the back wall wears the
-- facade, the side walls their edge column.
-- Playtest (2026-12-02): the rest of the box behind a shallow body was the
-- mod's ground (Buildings: every tile a model claims gets a floor), a strip
-- that looked walkable and was not ("every tall building leaves that gap
-- behind").  A block fills its box (`fill`); a slender tower keeps its
-- depth and `base` stands the rest as a low base, BASE pixels high: its
-- walls wear the facade's ground storey, its top the roof's rows.
VoxelHouses.BASE = 16

-- The roof's drawn row (0 .. R-1, back to front) over depth z of a roof
-- `D` deep whose drawing spans `S` pixels at its own scale.  gpicart
-- (2026-12-02): a roof spread over a whole box "looks horribly
-- stretched": the front S pixels wear the drawing as before, the back
-- edge (its first tile row) closes the back, and the rows between repeat
-- the drawing's middle rows at their own scale.
function VoxelHouses.roofRow(z, D, R, S)
  local front = D - S
  if z >= front then return math.min(R - 1, math.floor((z - front) * R / S)) end
  local edge = math.ceil(8 * S / R)
  if z < edge then return math.min(R - 1, math.floor(z * R / S)) end
  local b0, b1 = 0, R
  if R >= 24 then b0, b1 = 8, R - 8 end
  local period = (b1 - b0) * S / R
  return math.min(R - 1, b0 + math.floor(((z - edge) % period) * R / S))
end

function VoxelHouses.tower(w, h, roofRows, depth, doors, base, fill, lid)
  local W, H, R = w * 8, h * 8, roofRows * 8
  local F = H - R
  -- S: the depth the roof's drawing spans at its own scale
  local S = math.min(H, depth * 8)
  local D = fill and H or S
  local z0 = H - D
  local cells, at = {}, {}
  local function put(x, y, z, sx, sy)
    local k = (y * 512 + z) * 512 + x
    if at[k] then return end
    at[k] = true
    cells[#cells + 1] = { x = x, y = y, z = z, i = sy * W + sx }
  end
  local FR, ST = VoxelHouses.DOOR_FRAME, VoxelHouses.DOOR_STEP
  local function panel(x, y)
    if y < ST or y > 15 - FR or y >= F then return false end
    for _, d in ipairs(doors or {}) do
      local x0, x1 = d[1] * 8 + FR, (d[1] + d[2]) * 8 - 1 - FR
      if x >= x0 and x <= x1 then return true, x == x0 or x == x1 or y == 15 - FR end
    end
    return false
  end
  for y = 0, F - 1 do
    local sy = H - 1 - y
    for x = 0, W - 1 do
      local inDoor, edge = panel(x, y)
      if inDoor then
        put(x, y, H - 1 - VoxelHouses.DOOR_DEPTH, x, sy)
        if edge then put(x, y, H - 2, x, sy) end
      else
        put(x, y, H - 1, x, sy)
      end
      put(x, y, z0, x, sy)
    end
    for z = z0 + 1, H - 2 do
      put(0, y, z, 0, sy)
      put(W - 1, y, z, W - 1, sy)
    end
  end
  for z = z0, H - 1 do
    local sy = R > 0 and VoxelHouses.roofRow(z, H, R, S) or 0
    for x = 0, W - 1 do
      if lid then put(x, F, z, lid[1], lid[2]) else put(x, F, z, x, sy) end
    end
  end
  if base and z0 > 0 then
    local B = math.min(VoxelHouses.BASE, F)
    -- its top wears the roof's rows spread over its depth, as the body's
    -- roof does (a facade row spread back read as painted stripes)
    for z = 0, z0 - 1 do
      local sy = R > 0 and VoxelHouses.roofRow(z, z0, R, math.min(z0, S)) or H - B
      for x = 0, W - 1 do put(x, B - 1, z, x, sy) end
    end
    for y = 0, B - 2 do
      local sy = H - 1 - y
      for x = 0, W - 1 do put(x, y, 0, x, sy) end
      for z = 1, z0 - 1 do
        put(0, y, z, 0, sy)
        put(W - 1, y, z, W - 1, sy)
      end
    end
  end
  -- The required surface: one pixel at (0, 0, z).  The API takes a
  -- surface's z only up to 128, short of a tall tower's front (z = H - 1):
  -- where that cell is none of the body's, an edit removes it again.
  local sz = math.min(H - 1, VoxelHouses.SURFACE_Z_MAX)
  local surfaces = { { rect = { 0, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = sz } }
  if not at[sz * 512] then cells[#cells + 1] = { x = 0, y = 0, z = sz, remove = true } end
  return surfaces, cells
end

-- A building whose drawing is its front elevation with a shaped outline
-- (Ecruteak's Dance Theatre: the tiered gables step up to a point).  `open`
-- lists the drawing's tiles { column, row } (0-based) that are ground drawn
-- around it, not building.  Every pixel of the other tiles stands up as
-- drawn; the outline is pushed back `depth` tiles, its edges wearing their
-- own pixel, so the roof's steps run back over the body.
VoxelHouses.SKIN = 3
function VoxelHouses.elevation(w, h, depth, doors, open)
  local W, H = w * 8, h * 8
  local D = math.min(H, depth * 8)
  local z0 = H - D
  local closed = {}
  for _, t in ipairs(open or {}) do closed[t[2] * w + t[1]] = true end
  local function solid(x, y)
    if x < 0 or x >= W or y < 0 or y >= H then return false end
    local sy = H - 1 - y
    return not closed[math.floor(sy / 8) * w + math.floor(x / 8)]
  end
  local cells, at = {}, {}
  local function put(x, y, z, sx, sy)
    local k = (y * 512 + z) * 512 + x
    if at[k] then return end
    at[k] = true
    cells[#cells + 1] = { x = x, y = y, z = z, i = sy * W + sx }
  end
  local FR, ST = VoxelHouses.DOOR_FRAME, VoxelHouses.DOOR_STEP
  local function panel(x, y)
    if y < ST or y > 15 - FR then return false end
    for _, d in ipairs(doors or {}) do
      local x0, x1 = d[1] * 8 + FR, (d[1] + d[2]) * 8 - 1 - FR
      if x >= x0 and x <= x1 then return true, x == x0 or x == x1 or y == 15 - FR end
    end
    return false
  end
  for y = 0, H - 1 do
    local sy = H - 1 - y
    for x = 0, W - 1 do
      if solid(x, y) then
        local inDoor, edge = panel(x, y)
        if inDoor then
          put(x, y, H - 1 - VoxelHouses.DOOR_DEPTH, x, sy)
          if edge then put(x, y, H - 2, x, sy) end
        else
          put(x, y, H - 1, x, sy)
        end
        put(x, y, z0, x, sy)
        if not (solid(x - 1, y) and solid(x + 1, y) and solid(x, y + 1) and solid(x, y - 1)) then
          -- the run back wears the pixel SKIN rows inside the outline (the
          -- roof's boards), not the outline's own dark and light lines
          local ey = solid(x, y - VoxelHouses.SKIN) and sy + VoxelHouses.SKIN or sy
          for z = z0 + 1, H - 2 do put(x, y, z, x, ey) end
        end
      end
    end
  end
  local sz = math.min(H - 1, VoxelHouses.SURFACE_Z_MAX)
  local surfaces = { { rect = { 0, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = sz } }
  if not at[sz * 512] then cells[#cells + 1] = { x = 0, y = 0, z = sz, remove = true } end
  return surfaces, cells
end

-- Playtest (2026-11-18): the elevation above read as a flat front pasted
-- on ("as if it were 2D stuck on the front").  A temple whose drawing is a
-- gable seen from the front and above (Ecruteak's Dance Theatre: the
-- ridge runs back from the front, the eaves step out on both sides): the
-- bottom rows below the top `roofRows` stand up as the facade (F high);
-- the roof rows lie on a gable roof over the body, the drawing's top row
-- at the back, its last roof row at the eave; the roof rises `rise`
-- pixels from the eaves to the ridge in the middle.  The roof's front is
-- the drawing as an elevation (the gable end), its sides and back wear the
-- roof pixel over them.  `open` tiles (ground drawn around the outline)
-- stay ground, so the back corners step in as drawn.
function VoxelHouses.gable(w, h, roofRows, doors, open, rise)
  local W, H, R = w * 8, h * 8, roofRows * 8
  local F = H - R
  local z0 = H - R
  local closed = {}
  for _, t in ipairs(open or {}) do closed[t[2] * w + t[1]] = true end
  -- (x, sy) of the drawing is building, not ground drawn around it
  local function drawn(x, sy)
    if x < 0 or x >= W or sy < 0 or sy >= H then return false end
    return not closed[math.floor(sy / 8) * w + math.floor(x / 8)]
  end
  -- the roof over the column (x, z): its height and the drawing's row
  local half = (W - 1) / 2
  local function top(x) return F + math.floor(rise * (1 - math.abs(x - half) / half) + 0.5) end
  local function inside(x, z)
    if z < z0 or z > H - 1 then return false end
    return drawn(x, z - z0)
  end
  local cells, at = {}, {}
  local function put(x, y, z, sx, sy)
    local k = (y * 512 + z) * 512 + x
    if at[k] then return end
    at[k] = true
    cells[#cells + 1] = { x = x, y = y, z = z, i = sy * W + sx }
  end
  local FR, ST = VoxelHouses.DOOR_FRAME, VoxelHouses.DOOR_STEP
  local function panel(x, y)
    if y < ST or y > 15 - FR or y >= F then return false end
    for _, d in ipairs(doors or {}) do
      local x0, x1 = d[1] * 8 + FR, (d[1] + d[2]) * 8 - 1 - FR
      if x >= x0 and x <= x1 then return true, x == x0 or x == x1 or y == 15 - FR end
    end
    return false
  end
  for z = z0, H - 1 do
    local sy = z - z0
    for x = 0, W - 1 do
      if inside(x, z) then
        local t = top(x)
        -- the roof's skin: its top, and down to the neighbours' tops
        local low = t
        for _, n in ipairs({ { x - 1, z }, { x + 1, z }, { x, z - 1 }, { x, z + 1 } }) do
          local nt = inside(n[1], n[2]) and top(n[1]) or (n[2] > H - 1 and t or 0)
          if nt < low then low = nt end
        end
        for y = math.max(F, low), t do put(x, y, z, x, sy) end
        if z == H - 1 then
          -- the front: the facade under the eave, the gable end over it
          for y = 0, t do
            local esy = H - 1 - y
            if y < F then
              local inDoor, edge = panel(x, y)
              if inDoor then
                put(x, y, z - VoxelHouses.DOOR_DEPTH, x, esy)
                if edge then put(x, y, z - 1, x, esy) end
              else
                put(x, y, z, x, esy)
              end
            elseif drawn(x, esy) then
              put(x, y, z, x, esy)
            else
              put(x, y, z, x, sy)
            end
          end
        elseif low < F then
          -- a side or the back below the eave: the facade's edge column
          for y = 0, F - 1 do put(x, y, z, x, H - 1 - y) end
        end
      end
    end
  end
  local sz = math.min(H - 1, VoxelHouses.SURFACE_Z_MAX)
  local surfaces = { { rect = { 0, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = sz } }
  if not at[sz * 512] then cells[#cells + 1] = { x = 0, y = 0, z = sz, remove = true } end
  return surfaces, cells
end

-- Playtest (2026-11-30): Bellchime Trail's Bell Tower stood as a low house
-- with its storeys painted flat on the ground behind it ("the bell tower is
-- flat").  A pagoda (voxel/big.lua's `pagoda`): the drawing is the tower's
-- front elevation, a stack of storeys and eaves under a pointed roof.  It
-- stands as a square tower `size` pixels a side at the front of the box,
-- turned round its middle: each of the drawing's pixel rows is a square
-- ring whose half-width comes from `profile`, top to bottom, segments of
-- { rows, from, to [, src] } (the half-width runs from `from` at the
-- segment's top row to `to` at its bottom one, so an eave flares out to its
-- drip edge).  Every face wears the drawing's row, its columns spread over
-- the face (`src`: the drawing's half-width to read instead, for the
-- spire's rows, whose sides are trees).  Where a row is wider than the one
-- over it, the step's top is filled with the row's colours.  `door`:
-- { first column, last column, height } in pixels of the drawing, set back
-- in the front of the bottom storey.  A tower drawn over two maps (the
-- Sprout Tower: its storeys in Violet City, its top in Violet Outskirts) is
-- two pagodas, one per map: `center` is the square's middle in pixels of
-- the box from its top (the box's front edge less half the square by
-- default), `lift` how high the part stands, in pixels.
function VoxelHouses.pagoda(w, h, p)
  local W, H = w * 8, h * 8
  local size = p.size or W
  local half = size / 2
  local cx = W / 2
  local cz = p.center or (H - half)
  local lift = p.lift or 0
  -- the half-width and source half-width of each row, top (sy 0) down
  local hw, src = {}, {}
  local sy = 0
  for _, seg in ipairs(p.profile) do
    local n, a, b = seg[1], seg[2], seg[3]
    for i = 0, n - 1 do
      local t = n > 1 and i / (n - 1) or 1
      hw[sy] = math.floor(a + (b - a) * t + 0.5)
      src[sy] = seg[4] or half
      sy = sy + 1
    end
  end
  local cells, at = {}, {}
  local function put(x, y, z, px, py)
    y = y + lift
    local k = (y * 512 + z) * 512 + x
    if at[k] then return end
    at[k] = true
    px = math.max(0, math.min(W - 1, px))
    cells[#cells + 1] = { x = x, y = y, z = z, i = py * W + px }
  end
  local door = p.door
  -- the drawing's column for position u (-r .. r - 1) across a face r wide
  local function column(u, r, s)
    return math.floor(cx + (u + 0.5) * s / r)
  end
  for y = 0, H - 1 do
    local row = H - 1 - y
    local r = hw[row]
    if r and r > 0 then
      local s = src[row]
      local above = (row > 0 and hw[row - 1]) or 0
      -- the ring's walls
      for u = -r, r - 1 do
        local px = column(u, r, s)
        local inDoor = door and y < door[3] and px >= door[1] and px <= door[2]
        if inDoor then
          local edge = px == door[1] or px == door[2] or y == door[3] - 1
          put(cx + u, y, cz + r - 1 - VoxelHouses.DOOR_DEPTH, px, row)
          if edge then put(cx + u, y, cz + r - 2, px, row) end
        else
          put(cx + u, y, cz + r - 1, px, row)
        end
        put(cx + u, y, cz - r, px, row)
        put(cx - r, y, cz + u, px, row)
        put(cx + r - 1, y, cz + u, px, row)
      end
      -- the step's top: the ring between this row and the narrower one on it
      if above < r then
        for dz = -r, r - 1 do
          for dx = -r, r - 1 do
            local inner = dx >= -above and dx < above and dz >= -above and dz < above
            if not inner then
              local u = math.abs(dz + 0.5) >= math.abs(dx + 0.5) and dx or dz
              put(cx + dx, y, cz + dz, column(u, r, s), row)
            end
          end
        end
      end
    end
  end
  -- `base` (playtest 2026-12-02): the box's rows behind the square stand
  -- as a low base (VoxelHouses.BASE high, the ground storey's pixels), not
  -- ground that looks walkable.  Not lifted: it stands on the ground.
  local back = math.floor(cz - half)
  if p.base and back > 0 then
    local B = VoxelHouses.BASE
    local x0, x1 = math.floor(cx - half), math.floor(cx + half) - 1
    local function low(x, y, z, py)
      local k = (y * 512 + z) * 512 + x
      if at[k] then return end
      at[k] = true
      cells[#cells + 1] = { x = x, y = y, z = z, i = py * W + math.max(0, math.min(W - 1, x)) }
    end
    for z = 0, back - 1 do
      for x = x0, x1 do low(x, B - 1, z, H - B) end
    end
    for y = 0, B - 2 do
      for x = x0, x1 do low(x, y, 0, H - 1 - y) end
      for z = 1, back - 1 do
        low(x0, y, z, H - 1 - y)
        low(x1, y, z, H - 1 - y)
      end
    end
  end
  local sz = math.min(H - 1, VoxelHouses.SURFACE_Z_MAX)
  local surfaces = { { rect = { 0, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = sz } }
  if not at[sz * 512] then cells[#cells + 1] = { x = 0, y = 0, z = sz, remove = true } end
  return surfaces, cells
end

-- A signboard (a 2 x 2 tile drawing: the board over two posts) as a thin
-- board standing up in the middle of its block, the drawing upright: the
-- board's rows (0 to 12) whole, below them only the posts (columns 2-5 and
-- 10-13), so the ground drawn around the posts is not raised.
VoxelHouses.SIGN_BOARD_ROWS = 13
-- The other boards (voxel/signs.lua, playtest 2026-12-02): `spec` is one
-- of its entries, the "#" pixels of its mask standing `depth` voxels thick.
function VoxelHouses.sign(spec)
  local W, cells = 16, {}
  local function post(sx) return (sx >= 2 and sx <= 5) or (sx >= 10 and sx <= 13) end
  local depth = spec and spec.depth or 2
  local z0 = 8 - math.floor(depth / 2)
  for sy = 0, 15 do
    local row = spec and spec.mask[sy + 1]
    for sx = 0, 15 do
      local solid
      if row then solid = row:sub(sx + 1, sx + 1) == "#"
      else solid = sy < VoxelHouses.SIGN_BOARD_ROWS or post(sx) end
      if solid then
        for z = z0, z0 + depth - 1 do
          cells[#cells + 1] = { x = sx, y = 15 - sy, z = z, i = sy * W + sx }
        end
      end
    end
  end
  local surfaces = { { rect = { 2, 15, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = z0 } }
  return surfaces, cells
end

-- voxel/signs.lua's entry by name (nil for Polished's common board).
local here = ((...) or "cart.runtime.compat.VoxelHouses"):match("^(.-)[^%.]+$")
local signSpecs
function VoxelHouses.signSpec(name)
  if type(name) ~= "string" then return nil end
  if signSpecs == nil then
    local ok, t = pcall(require, here:gsub("compat%.$", "") .. "voxel.signs")
    signSpecs = {}
    for _, e in ipairs(ok and type(t) == "table" and t or {}) do signSpecs[e.name] = e end
  end
  return signSpecs[name]
end

-- The record's tile ids by source tile * 256 + attributes (palette - 1,
-- X flip $20, Y flip $40, priority $80), the key Tilesets.planInOrder gives
-- one id per.
-- gpicart (2026-11-30): an entrance standing out of a tower's front
-- (voxel/big.lua's `porch`: the League's canopy was paint on its flat
-- front).  Added to the tower's `cells`: an arch, a half-elliptical ring
-- `outerHalf` x `outerTop` round an opening `innerHalf` x `innerTop`
-- (pixels, from the ground at the drawing's column `cx`), whose front
-- stands `out` voxels before the facade and whose shell runs back to it.
-- The ring's front wears the canopy band's rows (`bandX`, `bandTop` at the
-- outer edge .. `bandBot` at the inner one), its top the same rows along
-- the depth, the vault's inside the doorway's stripes (`vaultX`,
-- `vaultY`).  `columns`: { x0, x1, z0, z1, height } boxes beside it, in
-- the canopy legs' stripes (`columnX` + `columnW` pixels of row `columnY`),
-- their top `capRows` a capital in the band's rows.  The
-- API takes voxels outside the grid, so the arch may stand on the cells in
-- front of the building; it only draws, the cells stay walkable.
function VoxelHouses.porch(w, h, p, cells)
  local W, H = w * 8, h * 8
  local at = {}
  for _, c in ipairs(cells) do
    if not c.remove then at[(c.y * 512 + c.z) * 512 + c.x] = true end
  end
  local function put(x, y, z, sx, sy)
    if x < 0 or x >= W or y < 0 then return end
    local k = (y * 512 + z) * 512 + x
    if at[k] then return end
    at[k] = true
    cells[#cells + 1] = { x = x, y = y, z = z, i = sy * W + sx }
  end
  local cx, Ao, Ho, Ai, Hi = p.cx, p.outerHalf, p.outerTop, p.innerHalf, p.innerTop
  local front, back = H - 1 + p.out, H - 1
  -- nil outside the arch, false in its opening, else where across the ring
  -- (0 at the opening's edge, 1 at the outer edge)
  local function ring(x, y)
    local dx = x - cx
    local eo = (dx / Ao) ^ 2 + (y / Ho) ^ 2
    if eo > 1 or y < 0 then return nil end
    local ei = (dx / Ai) ^ 2 + (y / Hi) ^ 2
    if ei < 1 then return false end
    local din, dout = (math.sqrt(ei) - 1) * Ai, (1 - math.sqrt(eo)) * Ao
    return din / math.max(1e-6, din + dout)
  end
  local bandTop, bandBot = p.bandTop, p.bandBot
  for x = math.floor(cx - Ao), math.ceil(cx + Ao) do
    for y = 0, Ho do
      local t = ring(x, y)
      if t then
        put(x, y, front, p.bandX, math.floor(bandBot - t * (bandBot - bandTop) + 0.5))
        local outer = ring(x, y + 1) == nil or ring(x - 1, y) == nil or ring(x + 1, y) == nil
        local inner = ring(x, y - 1) == false or ring(x - 1, y) == false or ring(x + 1, y) == false
        for z = back, front - 1 do
          if outer then
            put(x, y, z, p.bandX, bandTop + (front - z) % (bandBot - bandTop + 1))
          elseif inner then
            put(x, y, z, p.vaultX + x % 2, p.vaultY)
          end
        end
      end
    end
  end
  for _, c in ipairs(p.columns or {}) do
    local x0, x1, z0, z1, top = c[1], c[2], c[3], c[4], c[5]
    for y = 0, top - 1 do
      local cap = y >= top - (p.capRows or 0)
      for z = z0, z1 do
        for x = x0, x1 do
          if x == x0 or x == x1 or z == z0 or z == z1 or y == top - 1 then
            if cap then put(x, y, z, p.bandX, bandTop + (top - 1 - y))
            else put(x, y, z, p.columnX + (x - x0) % (p.columnW or 1), p.columnY) end
          end
        end
      end
    end
  end
  return cells
end

-- gpicart (2026-12-03, Cinnabar's burnt Pokemon Mansion): "make a half-broken
-- house".  A ruin whose drawing is seen from above (voxel/big.lua's
-- `ruin`): every pixel column wears its own pixel on its top, as the map
-- draws it, and stands as high as the spec says (pixels):
--   floor   every column not named below: one voxel, the drawing lying flat
--   walls   { x0, z0, x1, z1, h }: a wall h high whose top is broken off
--           (VoxelHouses.jag), its sides the stone tile's rows stood up
--   rubble  { x0, z0, x1, z1, h }: a heap of fallen stone up to h
--   facade  { x0, x1, z0, z1, door = { x0, x1 }, h }: the front wall, its
--           drawing (rows z0..z1) stood up at its front with the door's
--           panel set back; over the drawing the stone again up to a broken
--           top h high, and over the door a lintel
--   stone   { x, z }: the top-left pixel of a stone tile in the drawing
--   lift    pixels the whole ruin stands up (default 0)
-- Only the voxels a face shows are put (the top, and the sides over a
-- lower neighbour), so a ruin as big as a house stays under MAX_CELLS.
local function hash(a, b)
  local n = (a * 73856093 + b * 19349663) % 2147483647
  n = (n * 1103515245 + 12345) % 2147483648
  return math.floor(n / 65536) % 32768
end

-- The broken top of a wall h high at pixel `along` its length: whole for
-- stretches, chipped, and here and there a deep gap.
VoxelHouses.JAG = { 0, 0, 0, 2, 0, 4, 1, 0, 8, 3, 0, 0, 14, 6, 0, 2 }
function VoxelHouses.jag(h, along, seed)
  local k = hash(math.floor(along / 3), seed or 0) % #VoxelHouses.JAG + 1
  return math.max(1, h - VoxelHouses.JAG[k])
end

-- The ruin's height over each pixel column (z * W + x): the floor's one
-- voxel, the rubble's heaps, the walls' broken tops.
local function ruinHeights(W, H, spec)
  local top = {}
  for k = 0, W * H - 1 do top[k] = 1 end
  for n, r in ipairs(spec.rubble or {}) do
    for z = r[2], r[4] do
      for x = r[1], r[3] do
        local a = hash(math.floor(x / 3), math.floor(z / 3) + 1000 * n) % r[5]
        local b = hash(math.floor((x + 1) / 2), math.floor((z + 2) / 2) + 500 * n) % 3
        top[z * W + x] = math.max(top[z * W + x], 1 + math.max(0, a - b))
      end
    end
  end
  for n, r in ipairs(spec.walls or {}) do
    local long = (r[3] - r[1]) >= (r[4] - r[2])
    for z = r[2], r[4] do
      for x = r[1], r[3] do
        top[z * W + x] = math.max(top[z * W + x], VoxelHouses.jag(r[5], long and x or z, n))
      end
    end
  end
  return top
end

-- The front wall: its drawing stood up, the door's panel set back in its
-- frame under a lintel, the stone over the drawing up to a broken top.
local function ruinFacade(f, put, stoneAt)
  local F = f[4] - f[3] + 1
  local d0, d1 = f.door and f.door[1], f.door and f.door[2]
  local FR, ST, DD = VoxelHouses.DOOR_FRAME, VoxelHouses.DOOR_STEP, VoxelHouses.DOOR_DEPTH
  local LINTEL = 4
  for x = f[1], f[2] do
    local door = d0 and x >= d0 and x <= d1
    local tall = door and F + LINTEL or math.max(F, VoxelHouses.jag(f.h, x, 99))
    for y = 0, tall - 1 do
      local sx, sy
      if y < F then sx, sy = x, f[4] - y else sx, sy = stoneAt(x, y) end
      local panel = door and y >= ST and y < F - FR and x >= d0 + FR and x <= d1 - FR
      if panel then
        put(x, y, f[4] - DD, sx, sy)
        if x == d0 + FR or x == d1 - FR or y == F - FR - 1 then put(x, y, f[4] - 1, sx, sy) end
      else
        put(x, y, f[4], sx, sy)
      end
      put(x, y, f[3], sx, sy)
      if x == f[1] or x == f[2] then
        for z = f[3] + 1, f[4] - 1 do put(x, y, z, sx, sy) end
      end
    end
    for z = f[3], f[4] do
      local sx, sy = stoneAt(x, z)
      put(x, tall - 1, z, sx, sy)
    end
  end
end

function VoxelHouses.ruin(w, h, spec)
  local W, H = w * 8, h * 8
  local lift = spec.lift or 0
  local stone = spec.stone or { 0, 0 }
  local top = ruinHeights(W, H, spec)
  local cells, at = {}, {}
  local function put(x, y, z, sx, sy)
    local k = (y * 512 + z) * 512 + x
    if at[k] then return end
    at[k] = true
    cells[#cells + 1] = { x = x, y = y + lift, z = z, i = sy * W + sx }
  end
  local f = spec.facade
  local function inFacade(x, z) return f and x >= f[1] and x <= f[2] and z >= f[3] and z <= f[4] end
  local function heightAt(x, z)
    if x < 0 or z < 0 or x >= W or z >= H then return -lift end
    if inFacade(x, z) then return f.h end
    return top[z * W + x]
  end
  -- the stone's pixel for a side voxel at height y
  local function stoneAt(x, y) return stone[1] + x % 8, stone[2] + 7 - y % 8 end
  for z = 0, H - 1 do
    for x = 0, W - 1 do
      if not inFacade(x, z) then
        local t = top[z * W + x]
        put(x, t - 1, z, x, z)
        local low = math.min(heightAt(x - 1, z), heightAt(x + 1, z), heightAt(x, z - 1), heightAt(x, z + 1))
        for y = math.max(0, low), t - 2 do put(x, y, z, stoneAt(x + z, y)) end
      end
    end
  end
  if f then ruinFacade(f, put, stoneAt) end
  local surfaces = { { rect = { 0, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = H - 1 } }
  if lift > 0 or not at[(H - 1) * 512] then cells[#cells + 1] = { x = 0, y = 0, z = H - 1, remove = true } end
  return surfaces, cells
end

function VoxelHouses.keys(record)
  local out = {}
  for n, source in ipairs(record.sources or {}) do
    local a = record.tileAttrs and record.tileAttrs[n] or {}
    local style = ((a.palette or 1) - 1) + (a.xFlip and 0x20 or 0) + (a.yFlip and 0x40 or 0)
      + (a.priority and 0x80 or 0)
    local key = source * 256 + style
    if out[key] == nil then out[key] = n - 1 end
  end
  return out
end

-- A building drawn over an east-west seam (HouseScan's `full`: the two
-- maps' drawings side by side; `part`: this map's first column and width):
-- the whole house is built and this map takes the voxels that wear its own
-- columns, moved to its grid.  The two parts meet on the seam.
local function seamModel(drawing, index, tiles, w, h)
  if not drawing.map then return nil end
  local fw, first = #drawing.full[1], drawing.part[1] * 8
  local FW, PW = fw * 8, w * 8
  local surfaces, whole = VoxelHouses.shape(fw, h, drawing.roofRows, drawing.doors)
  if #whole > VoxelHouses.MAX_CELLS then
    surfaces, whole = VoxelHouses.shape(fw, h, drawing.roofRows, drawing.doors, true)
  end
  local edits = {}
  for _, e in ipairs(whole) do
    local sx = e.i and e.i % FW
    if sx and sx >= first and sx < first + PW then
      edits[#edits + 1] = { x = e.x - first, y = e.y, z = e.z, i = (e.i - sx) / FW * PW + sx - first }
    end
  end
  if #edits > VoxelHouses.MAX_CELLS then return nil end
  return { id = ("gleaming_seam_%d"):format(index), tiles = tiles, map = drawing.map, surfaces = surfaces,
    voxelEdits = edits }
end

-- A tower too big for one model (Silph Co. filling its 16 x 24 box) cut by
-- depth into parts the mod places side by side, each under MAX_CELLS.  A
-- part claims its rows r0..r1-1 of the box and carries the rows above as
-- topRows (the mod composites them into the part's drawing but matches the
-- part by its own rows), so its texels are the drawing's rows 0..r1-1: a
-- cell wearing a lower row (the facade's ground storeys, on a part behind
-- the front) folds back into the facade rows it has.  `edits` are the
-- whole tower's, z from the box's back; the front part comes first.
function VoxelHouses.parts(tiles, edits, W, R, index)
  local h = #tiles
  local function rowOf(z) return math.max(0, math.min(h - 1, math.floor(z / 8))) end
  local perRow = {}
  for r = 0, h - 1 do perRow[r] = 0 end
  for _, e in ipairs(edits) do
    if not e.remove then perRow[rowOf(e.z)] = perRow[rowOf(e.z)] + 1 end
  end
  local cuts, r1, n = {}, h, 0
  for r = h - 1, 0, -1 do
    if n + perRow[r] > VoxelHouses.MAX_CELLS then
      cuts[#cuts + 1] = { r + 1, r1 }
      r1, n = r + 1, 0
    end
    n = n + perRow[r]
  end
  cuts[#cuts + 1] = { 0, r1 }
  local out = {}
  for k, cut in ipairs(cuts) do
    local r0, rEnd = cut[1], cut[2]
    local have, back = rEnd * 8, r0 * 8
    local mine = {}
    for _, e in ipairs(edits) do
      local r = rowOf(e.z)
      if not e.remove and r >= r0 and r < rEnd then
        local sx, sy = e.i % W, math.floor(e.i / W)
        if sy >= have then
          if have > R then sy = R + (sy - R) % (have - R) else sy = sy % have end
        end
        mine[#mine + 1] = { x = e.x, y = e.y, z = e.z - back, i = sy * W + sx }
      end
    end
    local own, top = {}, {}
    for r = 1, h do
      if r <= r0 then top[#top + 1] = tiles[r] elseif r <= rEnd then own[#own + 1] = tiles[r] end
    end
    -- The required surface: the side wall's foot at the part's back
    -- (0, 0, 0), a cell of the body whose edit gives its texel.
    local surfaces = { { rect = { 0, have - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = 0 } }
    local m = { id = ("gleaming_house_%d_%d"):format(index, k), tiles = own, surfaces = surfaces, voxelEdits = mine }
    if #top > 0 then m.topRows = top end
    out[#out + 1] = m
  end
  return out
end

-- The API model for one drawing of houses.lua on a record: `number(key)`
-- gives the record's tile id (nil when it has none under 256).  Nil when a
-- tile has no number or the model is too big.  A tower cut into parts
-- (VoxelHouses.parts) returns its front part and the list of every part.
function VoxelHouses.model(drawing, index, number)
  local rows = drawing.tiles
  local h, w = #rows, #rows[1]
  local function numbered(list)
    local out = {}
    for r, row in ipairs(list) do
      if #row ~= w then return nil end
      out[r] = {}
      for c, source in ipairs(row) do
        local id = number(source)
        if not id then return nil end
        out[r][c] = id
      end
    end
    return out
  end
  local tiles = numbered(rows)
  if not tiles then return nil end
  -- A building drawn over two maps (HouseScan's `top`: its roof, on the
  -- map to the north): the mod matches the front alone and composites
  -- the roof above it (its topRows), so the texels are the whole
  -- drawing's; the house is built whole and set back by the roof's
  -- depth, its front on the front's last row.
  if drawing.top then
    local topRows = numbered(drawing.top)
    if not topRows or not drawing.map then return nil end
    local full, back = h + #topRows, #topRows * 8
    local surfaces, edits = VoxelHouses.shape(w, full, #topRows, drawing.doors)
    if #edits > VoxelHouses.MAX_CELLS then
      surfaces, edits = VoxelHouses.shape(w, full, #topRows, drawing.doors, true)
    end
    if #edits > VoxelHouses.MAX_CELLS then return nil end
    for _, e in ipairs(edits) do e.z = e.z - back end
    for _, sf in ipairs(surfaces) do sf.z = (sf.z or 0) - back end
    return { id = ("gleaming_split_%d"):format(index), tiles = tiles, topRows = topRows, map = drawing.map,
      surfaces = surfaces, voxelEdits = edits }
  end
  if drawing.full and drawing.part then return seamModel(drawing, index, tiles, w, h) end
  local surfaces, edits
  if drawing.sign then
    if w ~= 2 or h ~= 2 then return nil end
    surfaces, edits = VoxelHouses.sign(VoxelHouses.signSpec(drawing.sign))
  elseif drawing.pagoda then
    surfaces, edits = VoxelHouses.pagoda(w, h, drawing.pagoda)
  elseif drawing.ruin then
    surfaces, edits = VoxelHouses.ruin(w, h, drawing.ruin)
  elseif drawing.gable then
    surfaces, edits = VoxelHouses.gable(w, h, drawing.roofRows, drawing.doors, drawing.open, drawing.gable)
  elseif drawing.tower and drawing.open then
    surfaces, edits = VoxelHouses.elevation(w, h, drawing.tower, drawing.doors, drawing.open)
  elseif drawing.tower then
    local slim = drawing.slim
    surfaces, edits = VoxelHouses.tower(w, h, drawing.roofRows, drawing.tower, drawing.doors, slim, not slim,
      drawing.lid)
    if drawing.porch then VoxelHouses.porch(w, h, drawing.porch, edits) end
    if #edits > VoxelHouses.MAX_CELLS then
      local parts = VoxelHouses.parts(tiles, edits, w * 8, drawing.roofRows * 8, index)
      for _, m in ipairs(parts) do
        if #m.voxelEdits > VoxelHouses.MAX_CELLS then return nil end
      end
      return parts[1], parts
    end
  else
    surfaces, edits = VoxelHouses.shape(w, h, drawing.roofRows, drawing.doors)
    if #edits > VoxelHouses.MAX_CELLS then
      surfaces, edits = VoxelHouses.shape(w, h, drawing.roofRows, drawing.doors, true)
    end
  end
  if #edits > VoxelHouses.MAX_CELLS then return nil end
  local name = drawing.sign and "gleaming_sign_%d" or "gleaming_house_%d"
  return { id = name:format(index), tiles = tiles, surfaces = surfaces, voxelEdits = edits }
end

return VoxelHouses
