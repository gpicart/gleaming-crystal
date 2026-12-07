-- Playtest (2026-11-16, the voxel audit): the cart's own 3D models of a few
-- Polished drawings no model of Gmarc's fits (runtime/voxel/props.lua, by
-- hand), in the API's format like compat/VoxelHouses.lua: a tile grid, one
-- surface and voxel edits, every voxel coloured by a pixel of the drawing
-- (`i`, the texel index in the W x H pixels of the grid).  The mod reads
-- the colours from the atlas; nothing here has pixels.
--
--   desk   a desk seen from above with something standing on it (Elm's
--          PC): see VoxelProps.desk.  Texels on `floor` tiles are left out.
--   front  a drawing seen face-on, standing at the front of its cells
--          (a machine against the wall): see VoxelProps.front.
--   wallpicture  a picture on the plain wall, drawn on the wall's front
--          face only: see VoxelProps.wallpicture.
--   door   a door in the plain wall, its panel set back in its frame
--          with a knob: see VoxelProps.door.
--   cabinet  a box drawn top first, then its front (a shelf, a glass case,
--          a vending machine): see VoxelProps.cabinet.
--   frame  a drawing seen face-on that stands upright in one plane of its
--          cells, only the listed pixel rectangles of it (a torii's posts
--          and beams, over the path it frames): see VoxelProps.frame.
--   table  a table seen from above, its top's front edge drawn below it
--          (the cafes' round tables with a cloth): see VoxelProps.table.
--   tree   a round tree drawn from the front (Cherrygrove's cherry trees):
--          an ellipsoid canopy over a short trunk, each voxel wearing the
--          drawing's pixel in front of it.
--   palm   a potted palm drawn from the front: a round pot, a thin stem
--          and fronds arching out and down (VoxelProps.palm).
--   walltrees  potted plants drawn over the back wall, the plain wall
--          beside them going on behind them: see VoxelProps.walltrees.
--   shrine a small shrine drawn from the front and above, its pointed roof
--          over its front: a box under a roof (VoxelProps.shrine).
--   cavemouth  a cave mouth in a mountain's rock face, bigger than its
--          cell, in a buttress of rock: see VoxelProps.cavemouth.
--   tiered a round fountain drawn from above, a basin of water with an
--          upper bowl and a jet: see VoxelProps.tiered.
--   column a round pillar drawn from the front, its flat top seen from
--          above over it (Shamouti's stone pillars): see VoxelProps.column.
local VoxelProps = {}

VoxelProps.MIRRORED = 0x1000
-- A Y-flipped copy of a source tile (Goldenrod Game Corner's display case
-- draws its glass top's middle row upside down): FLIPPED_Y + source.
VoxelProps.FLIPPED_Y = 0x2000

local function cell(cells, at, x, y, z, i)
  local k = (y * 512 + z) * 512 + x
  if at[k] then return end
  at[k] = true
  cells[#cells + 1] = { x = x, y = y, z = z, i = i }
end

-- `flipped(sx, sy)` is the texel index of the drawing's pixel (sx, sy); an
-- X-flipped tile is the record's mirrored id, whose pixels the atlas holds
-- mirrored (compat/VoxelAtlas.lua).
--
-- The desk's drawing, top to bottom: `standRows` tile rows of what stands
-- on it (drawn over the floor behind it), `topRows` of its top seen from
-- above, `frontRows` of its front face.  In 3D its body fills the bottom
-- `topRows` rows of the grid (the cells the game blocks): the top lies
-- there 1:1 at `height` voxels, the front face and both ends hang from it
-- (only a skirt and corner legs `legs` voxels wide when set), and the
-- standing rows rise from its back edge, `standDepth` deep.
--
-- `frontOut`: the front rows are drawn on the walkable cells in front of
-- the desk (someone sits there, as at the PokeCom Center office's
-- computers): the body ends one front's depth earlier, so the front face
-- hangs at the edge of the blocked cells and the front rows' cells stay
-- floor.  `backFill` (voxels): the standing rows' own cells are a low box
-- of that height (the partition the desk is pushed against), its top the
-- drawing of the `floor` tiles there, which the standing rows are then
-- drawn over.
local function deskRows(spec)
  return spec.topPixels or (spec.topRows or 2) * 8, spec.frontPixels or (spec.frontRows or 1) * 8
end
-- The desk's `backFill`: a box over the standing rows' cells (the
-- partition behind it), its top and front the floor tiles' drawing; under
-- what stands, the nearest floor tile's pixels at the same place in the tile.
local function deskBack(cells, at, W, S, Z0, fill, flipped, floorAt)
  if not fill or fill <= 0 or Z0 <= 0 then return end
  local function backPixel(sx, sy)
    if floorAt(sx, sy) then return flipped(sx, sy) end
    local tx = sx % 8
    for d = 8, W, 8 do
      for _, px in ipairs({ sx - d, sx + d }) do
        if px >= 0 and px < W and floorAt(px - px % 8 + tx, sy) then return flipped(px - px % 8 + tx, sy) end
      end
    end
    return flipped(sx, sy)
  end
  for z = 0, Z0 - 1 do
    local sy = math.min(S - 1, math.floor(z * S / Z0))
    for x = 0, W - 1 do
      for y = 0, fill - 1 do cell(cells, at, x, y, z, backPixel(x, sy)) end
    end
  end
end
function VoxelProps.desk(w, h, spec, flipped, floorAt)
  local W, H = w * 8, h * 8
  -- (`topPixels` / `frontPixels`: the top and front in pixel rows, for a
  -- drawing whose top's front edge is not on a tile's edge)
  local S = (spec.standRows or 1) * 8
  local TOP, F = deskRows(spec)
  local T = spec.height or F
  local SD = spec.standDepth or 4
  local B = spec.frontOut and H - F or H
  local Z0 = B - TOP
  local cells, at = {}, {}
  -- the top, a second layer under it so it is not paper thin
  for z = Z0, B - 1 do
    local sy = S + (z - Z0)
    for x = 0, W - 1 do
      cell(cells, at, x, T - 1, z, flipped(x, sy))
      cell(cells, at, x, T - 2, z, flipped(x, sy))
    end
  end
  -- the front face and the two ends, coloured by the front rows; with
  -- `legs` (a width), only a skirt under the top and a leg at each corner
  -- (`legSpans`: the legs stand where the drawing has them, inset pixel
  -- columns { x0, x1 }, at the front and the back; the ends are only skirt)
  local legs, spans = spec.legs, spec.legSpans
  local function spanLeg(x)
    for _, s in ipairs(spans) do
      if x >= s[1] and x <= s[2] then return true end
    end
    return false
  end
  for y = 0, T - 3 do
    local sy = S + TOP + math.min(F - 1, math.floor((T - 3 - y) * F / (T - 2)))
    local skirt = not (legs or spans) or y >= T - 4
    for x = 0, W - 1 do
      local leg
      if spans then leg = spanLeg(x) else leg = legs and (x < legs or x >= W - legs) end
      if skirt or leg then cell(cells, at, x, y, B - 1, flipped(x, sy)) end
      if spans and leg then cell(cells, at, x, y, Z0, flipped(x, sy)) end
    end
    for z = Z0, B - 2 do
      local leg = not spans and legs and (z < Z0 + legs or z >= B - 1 - legs)
      if skirt or leg then
        cell(cells, at, 0, y, z, flipped(0, sy))
        cell(cells, at, W - 1, y, z, flipped(W - 1, sy))
      end
    end
  end
  -- what stands on it, on the back edge
  for sy = 0, S - 1 do
    local y = T + (S - 1 - sy)
    for sx = 0, W - 1 do
      if not floorAt(sx, sy) then
        for z = Z0, Z0 + SD - 1 do cell(cells, at, sx, y, z, flipped(sx, sy)) end
      end
    end
  end
  deskBack(cells, at, W, S, Z0, spec.backFill, flipped, floorAt)
  local surfaces = { { rect = { 0, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = H - 1 } }
  return surfaces, cells
end

-- A drawing seen face-on (a machine against the wall): each pixel a
-- column `depth` voxels deep at the front of the grid's cells, the bottom
-- row on the floor.
--
-- Playtest (2026-11-23): `parts` instead shapes it, so it is not one slab
-- with the wall's pixels round it: a list of pixel rectangles { x0, y0,
-- x1, y1 (inclusive), depth = n, back = m }, each `depth` voxels deep with
-- its face `back` voxels behind the grid's front (a monitor on its desk,
-- a radio's aerial), `rise` voxels higher (negative: lower; a window
-- drawn over the rows above a speaker, standing on the floor), and with
-- `top` = { y0, y1 } its top layer wears those pixel rows, back to front
-- (a window's frame seen from above).  Pixels in no rectangle are left
-- out.  (2026-12-07) `src` = { dx, dy }: the part wears the pixels that
-- far from its own (Silver Cave's mouth: the rim's rock stacked over the
-- arch, drawn from the rim tile beside it).
function VoxelProps.front(w, h, spec, flipped)
  local W, H = w * 8, h * 8
  local D = spec.depth or 12
  local cells, at = {}, {}
  if spec.parts then
    for _, r in ipairs(spec.parts) do
      local face, rise = H - 1 - (r.back or 0), r.rise or 0
      local depth = r.depth or D
      local dx, dy = r.src and r.src[1] or 0, r.src and r.src[2] or 0
      if r.top then
        -- the top layer first (the first voxel placed wins): those rows,
        -- back to front, over the part's depth
        local y, n = H - 1 - r[2] + rise, r.top[2] - r.top[1] + 1
        for k = 0, depth - 1 do
          local sy = r.top[1] + math.floor(k * n / depth)
          for sx = r[1], r[3] do cell(cells, at, sx, y, face - depth + 1 + k, flipped(sx + dx, sy + dy)) end
        end
      end
      for sy = r[2], r[4] do
        for sx = r[1], r[3] do
          for z = face - depth + 1, face do cell(cells, at, sx, H - 1 - sy + rise, z, flipped(sx + dx, sy + dy)) end
        end
      end
    end
  else
    -- `topTexel` = { x, y }: the top layer behind the face wears that one
    -- pixel (a deep machine's top showed its first row's pixels drawn out
    -- into stripes).
    local top = spec.topTexel
    for sy = 0, H - 1 do
      for sx = 0, W - 1 do
        for z = H - D, H - 1 do
          local i = (top and sy == 0 and z < H - 1) and flipped(top[1], top[2]) or flipped(sx, sy)
          cell(cells, at, sx, H - 1 - sy, z, i)
        end
      end
    end
  end
  local surfaces = { { rect = { 0, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = H - 1 } }
  return surfaces, cells
end

-- Playtest (2026-11-23): a picture hanging on the plain wall.  The grid
-- is the wall's two tile rows, `wallCols` tile columns of plain wall
-- (default 2) then the picture.  It stands as the wall does, a box as
-- deep as the grid, but only its front face wears the picture: behind it
-- (and on the top) are the plain wall's pixels, from the same place in
-- the wall's own columns.  Pinned as wall, a picture's tiles drew it again
-- on the wall's top.  `wallCols = 0`: the grid is the picture alone (hung
-- over furniture, no plain wall beside it); its pixel column `plainCol`
-- (default 0, the frame's margin, drawn as the wall is) stands for the
-- plain wall.
--
-- `height` (voxels, a multiple of the grid's): a wall the mod stands
-- taller than its drawing (the Underground's crate walls, 32), its rows
-- repeating the drawing from the top as his do; the picture is on the
-- bottom copy only, the copies above it plain wall.  `topTexel` = { x, y }
-- (a pixel of the grid): the box's top wears that one pixel, where the
-- plain wall's columns striped it (the crate wall's top is plain grey).
function VoxelProps.wallpicture(w, h, spec, flipped)
  local W, H = w * 8, h * 8
  local T = spec.height or H
  local WALL = (spec.wallCols or 2) * 8
  local cells, at = {}, {}
  local top = spec.topTexel
  if top then
    for sx = 0, W - 1 do
      for z = 0, H - 2 do cell(cells, at, sx, T - 1, z, flipped(top[1], top[2])) end
    end
  end
  for y = 0, T - 1 do
    local sy = (T - 1 - y) % H
    for sx = 0, W - 1 do
      local plain = WALL == 0 and (spec.plainCol or 0) or (sx < WALL and sx or (sx - WALL) % WALL)
      cell(cells, at, sx, y, H - 1, flipped(y < H and sx or plain, sy))
      for z = 0, H - 2 do cell(cells, at, sx, y, z, flipped(plain, sy)) end
    end
  end
  local surfaces = { { rect = { 0, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = H - 1 } }
  return surfaces, cells
end

-- Playtest (2026-11-25): a door in the plain wall (the house's back
-- door).  The grid as wallpicture's: `wallCols` tile columns of plain wall
-- (default 2), then the door's drawing.  The wall stands as wallpicture's
-- box; the door's panel, inside a `frame` pixels wide border (default 2)
-- that stays flush with the wall, is set `inset` voxels back (default 3),
-- and a knob, the `knob` = { x, y, w, h } pixels of the door's drawing
-- wearing the drawing's pixel `knobTexel` = { x, y } (the door's own
-- coordinates), stands one voxel out of the panel.  A wallpicture's door
-- read as a painted rectangle (gpicart: "no parece puerta").  `wallCols =
-- 0`: the grid is the door alone.
--
-- (2026-11-30, the League gate) `panels` = { { x0, x1 }, ... }: the door's
-- drawing holds several leaves side by side (pixels of the door's drawing,
-- x1 excluded), each with its own frame; default one leaf, the whole
-- drawing.  `knobs` = { { x, y, w, h, texel = { x, y } }, ... }: one knob
-- per leaf.  `height` (voxels, over the grid's): a wall the mod stands
-- taller than its drawing; above the drawing it repeats the plain wall's
-- bottom tile row, as his walls fold theirs, and its top wears the plain
-- wall's pixel `topTexel` = { x, y }.
--
-- (2026-11-30, the house's back door) `wallRight`: the plain wall's
-- columns are on the door's right, not its left (the door known by its own
-- tiles and the wall of its own block, whatever hangs on its left).
function VoxelProps.door(w, h, spec, flipped)
  local W, H = w * 8, h * 8
  local WALL = (spec.wallCols or 2) * 8
  local F, INSET = spec.frame or 2, spec.inset or 3
  local cells, at = {}, {}
  -- Where the door's drawing starts, and how wide it is.
  local D0, DW = spec.wallRight and 0 or WALL, W - WALL
  -- (`wallCols = 0`: the door alone, its own pixels standing for the wall
  -- behind the panel)
  local function plain(sx)
    if WALL == 0 then return sx end
    if spec.wallRight then return sx >= DW and sx or DW + sx % WALL end
    return sx < WALL and sx or (sx - WALL) % WALL
  end
  local panels = spec.panels or { { 0, DW } }
  local function inPanel(dx)
    for _, p in ipairs(panels) do
      if dx >= p[1] + F and dx < p[2] - F then return true end
    end
    return false
  end
  for sy = 0, H - 1 do
    for sx = 0, W - 1 do
      local dx = sx - D0
      local inDoor = dx >= 0 and dx < DW
      local panel = inDoor and inPanel(dx) and sy >= F
      local y = H - 1 - sy
      if panel then
        cell(cells, at, sx, y, H - 1 - INSET, flipped(sx, sy))
        for z = 0, H - 2 - INSET do cell(cells, at, sx, y, z, flipped(plain(sx), sy)) end
      elseif inDoor then
        -- the frame: the door's drawing on its front and inner sides
        for z = 0, H - 1 do
          cell(cells, at, sx, y, z, z >= H - 1 - INSET and flipped(sx, sy) or flipped(plain(sx), sy))
        end
      else
        cell(cells, at, sx, y, H - 1, flipped(sx, sy))
        for z = 0, H - 2 do cell(cells, at, sx, y, z, flipped(sx, sy)) end
      end
    end
  end
  local knobs = spec.knobs or {}
  if spec.knob and spec.knobTexel then
    local k = spec.knob
    knobs = { { k[1], k[2], k[3], k[4], texel = spec.knobTexel } }
  end
  for _, k in ipairs(knobs) do
    local t = k.texel
    for sy = k[2], k[2] + (k[4] or 1) - 1 do
      for sx = k[1], k[1] + (k[3] or 1) - 1 do
        cell(cells, at, D0 + sx, H - 1 - sy, H - INSET, flipped(D0 + t[1], t[2]))
      end
    end
  end
  -- above the drawing, the plain wall's bottom row again, band by band
  local T = spec.height or H
  for y = H, T - 1 do
    local sy = H - 1 - (y % 8)
    for sx = 0, W - 1 do
      local top = y == T - 1 and spec.topTexel
      for z = 0, H - 1 do
        cell(cells, at, sx, y, z, (top and z < H - 1) and flipped(top[1], top[2]) or flipped(plain(sx), sy))
      end
    end
  end
  -- `depth` (voxels): only the door's front that deep, standing at the back
  -- of its cells against the wall behind them (a door at the end of a
  -- corridor, where a whole cell's box showed its dark top).
  local D = spec.depth
  if D and D < H then
    local thin = {}
    for _, c in ipairs(cells) do
      if c.z >= H - D then thin[#thin + 1] = { x = c.x, y = c.y, z = c.z - (H - D), i = c.i } end
    end
    cells = thin
    return { { rect = { 0, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = D - 1 } }, cells
  end
  local surfaces = { { rect = { 0, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = H - 1 } }
  return surfaces, cells
end

-- Playtest (2026-12-02, Celadon Mansion's name plate): a sign hung on one
-- of his flat walls (a pinned class with art "flat": every cell a box
-- `height` voxels high, default 16, its top the cell's own tile lying flat
-- and each 8 px band of its face the same tile again).  The grid as
-- wallpicture's: `wallCols` tile columns of plain wall (default 2), then
-- the sign.  The box is his wall's, drawn the same way, except that the
-- sign is on the face's top band only (hung up the wall: on the bottom one
-- it lay by the floor, gpicart: "it is on the floor"): the bands below it and
-- the top of the grid's bottom row wear the plain wall, so the sign is
-- drawn once (his fold showed it three times).
function VoxelProps.flatwall(w, h, spec, flipped)
  local W, H = w * 8, h * 8
  local T = spec.height or 16
  local WALL = (spec.wallCols or 2) * 8
  local cells, at = {}, {}
  local function plain(sx) return sx < WALL and sx or (sx - WALL) % WALL end
  for sx = 0, W - 1 do
    -- the top: each row's tile lying flat, the bottom row's plain
    for z = 0, H - 1 do
      cell(cells, at, sx, T - 1, z, flipped(z >= H - 8 and plain(sx) or sx, z))
    end
    -- the face and both ends: the bottom row, band by band
    for y = 0, T - 2 do
      local sy = H - 1 - y % 8
      local i = flipped(y >= T - 8 and sx or plain(sx), sy)
      cell(cells, at, sx, y, H - 1, i)
      if sx == 0 or sx == W - 1 then
        for z = 0, H - 2 do cell(cells, at, sx, y, z, i) end
      end
    end
  end
  local surfaces = { { rect = { 0, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = H - 1 } }
  return surfaces, cells
end

-- cabinet's `backFill`: the wall's box behind it, z 0..Z0-1, FT high,
-- wearing the drawing's pixel row `row`.
local function backFill(cells, at, W, Z0, FT, row, flipped)
  for z = 0, Z0 - 1 do
    for x = 0, W - 1 do
      local i = flipped(x, row)
      cell(cells, at, x, FT - 1, z, i)
      cell(cells, at, x, FT - 2, z, i)
      if z == 0 or x == 0 or x == W - 1 then
        for y = 0, FT - 3 do cell(cells, at, x, y, z, i) end
      end
    end
  end
end

-- A box drawn the way the 2D game draws furniture: `topRows` tile rows of
-- its top seen from above, then its front face.  In 3D it stands at the
-- front of the grid's cells, `depth` voxels deep (the top's rows spread
-- over that depth) and as tall as the front rows (1:1); both ends and the
-- back wear the front's edge pixels.
--
-- `topRow` (a pixel row of the drawing): the top wears that row's pixels
-- instead of the top rows' (gpicart, 2026-11-25: the facility's machines
-- and shelves, whose top row is the wall's trim, drawn in each map's own
-- colour).  `lift` / `back` (voxels): it stands that high (on a counter)
-- and that far behind the grid's front.
--
-- `backFill` = { x, y, h } (2026-12-02, the Kanto homes' sideboards): the
-- grid's cells behind the box are the back wall's (the drawing starts in
-- the wall's own rows): a box as tall as the cabinet (or `h` voxels: the
-- wall's height, behind a taller bookshelf) fills them, wearing the
-- drawing's pixel row `y` (the wall's) column by column, so the wall goes
-- on behind it instead of a gap.
function VoxelProps.cabinet(w, h, spec, flipped)
  local W, H = w * 8, h * 8
  local TOP = (spec.topRows or 1) * 8
  local T = spec.height or (H - TOP)
  local D = math.min(H, spec.depth or 16)
  local Z0 = H - D
  local F = H - TOP
  local cells, at = {}, {}
  local LIFT, BACK = spec.lift or 0, spec.back or 0
  local function put(x, y, z, i) cell(cells, at, x, y + LIFT, z - BACK, i) end
  local function frontRow(y) return TOP + math.min(F - 1, math.floor((T - 1 - y) * F / T)) end
  local function frontPixel(x, y) return flipped(x, frontRow(y)) end
  -- the top, two layers
  for z = Z0, H - 1 do
    local sy = spec.topRow or math.min(TOP - 1, math.floor((z - Z0) * TOP / D))
    for x = 0, W - 1 do
      put(x, T - 1, z, flipped(x, sy))
      put(x, T - 2, z, flipped(x, sy))
    end
  end
  for y = 0, T - 3 do
    for x = 0, W - 1 do
      put(x, y, H - 1, frontPixel(x, y))
      put(x, y, Z0, frontPixel(x, y))
    end
    for z = Z0 + 1, H - 2 do
      put(0, y, z, frontPixel(0, y))
      put(W - 1, y, z, frontPixel(W - 1, y))
    end
  end
  if spec.backFill and Z0 > 0 then backFill(cells, at, W, Z0, spec.backFill[3] or T, spec.backFill[2], flipped) end
  -- `base` = { rows, top = { x, y }, front = { x, y } }: under a lifted
  -- box, the counter it stands on, a box over the grid's first `rows`
  -- pixel rows of depth, `lift` high, its top and front wearing those
  -- pixels of the drawing (the counter's own tiles are the box's).
  local b = spec.base
  if b then
    for z = 0, b.rows - 1 do
      for x = 0, W - 1 do
        cell(cells, at, x, LIFT - 1, z, flipped(b.top[1], b.top[2]))
        if z == b.rows - 1 then
          for y = 0, LIFT - 2 do cell(cells, at, x, y, z, flipped(b.front[1], b.front[2])) end
        end
      end
    end
  end
  local surfaces = { { rect = { 0, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = H - 1 } }
  return surfaces, cells
end

-- Playtest (2026-11-18): a table seen from above (the cafes' round tables
-- under a checked cloth).  The drawing's first `topRows` pixel rows are its
-- top, cut to an octagon: `chamfer` = { back, front } pixels off each
-- corner (the floor around it is left to the ground under the model); the
-- next `rimRows` rows are the top's front edge.  In 3D the top lies 1:1 in
-- the middle of the cells, `height` voxels up, the edge hangs `drop` voxels
-- under it all round (the front edge's rows in front, the top's own border
-- pixel elsewhere), and one pedestal, `pedestal` = { x, y } the pixel it
-- wears, stands under the middle on a square foot.  `back`: the voxels
-- between the cells' back edge and the top (the middle when unset).
-- `topStart`: the pixel row the top starts at (default 0; a stool drawn
-- with floor above its cushion).  With `shadow` = { x, y }, the cells' floor is laid one voxel thick as the
-- drawing frames it: its two outer pixel rings as drawn (the floor's
-- border), that pixel inside (the table's shadow), so the floor under the
-- table is not one tile of the room's repeated.
local function tableFloor(cells, at, W, H, flipped, shadow)
  local si = flipped(shadow[1], shadow[2])
  for z = 0, H - 1 do
    for x = 0, W - 1 do
      local edge = x <= 1 or x >= W - 2 or z <= 1 or z >= H - 2
      cell(cells, at, x, 0, z, edge and flipped(x, z) or si)
    end
  end
end
function VoxelProps.table(w, h, spec, flipped)
  local W, H = w * 8, h * 8
  local TOP, RIM = spec.topRows, spec.rimRows or 3
  local T = spec.height or 12
  local DROP = spec.drop or 3
  local cb, cf = spec.chamfer[1], spec.chamfer[2]
  local Z0 = spec.back or math.floor((H - TOP) / 2)
  local R0 = spec.topStart or 0
  local function cut(r) return math.max(0, cb - r, cf - (TOP - 1 - r)) end
  local function inTop(x, r)
    return r >= 0 and r < TOP and x >= cut(r) and x <= W - 1 - cut(r)
  end
  local cells, at = {}, {}
  for r = 0, TOP - 1 do
    local z = Z0 + r
    for x = cut(r), W - 1 - cut(r) do
      cell(cells, at, x, T - 1, z, flipped(x, R0 + r))
      cell(cells, at, x, T - 2, z, flipped(x, R0 + r))
      -- the edge hanging from the border
      if not (inTop(x - 1, r) and inTop(x + 1, r) and inTop(x, r - 1) and inTop(x, r + 1)) then
        local front = not inTop(x, r + 1)
        for k = 1, DROP do
          local i = flipped(x, R0 + r)
          if front then
            local rx = math.max(cut(TOP - 1), math.min(W - 1 - cut(TOP - 1), x))
            i = flipped(rx, R0 + TOP + math.min(RIM - 1, math.floor((k - 1) * RIM / DROP)))
          end
          cell(cells, at, x, T - 2 - k, z, i)
        end
      end
    end
  end
  local ped = spec.pedestal or { math.floor(W / 2), R0 + TOP + RIM + 1 }
  local pi = flipped(ped[1], ped[2])
  local cx, cz = math.floor(W / 2), Z0 + math.floor(TOP / 2)
  if spec.legs then
    -- `legs` = { x, z, size } (playtest 2026-12-03: the houses' stools
    -- stood as square boxes): four square legs, `size` voxels thick, under
    -- the top instead of the one pedestal, `x` voxels in from the grid's
    -- sides and `z` in from the top's back and front rows.
    local lx0, lz0, size = spec.legs[1], spec.legs[2], spec.legs[3]
    local xs = { lx0, W - lx0 - size }
    local zs = { Z0 + lz0, Z0 + TOP - lz0 - size }
    for _, lx in ipairs(xs) do
      for _, lz in ipairs(zs) do
        for y = 0, T - 3 - DROP do
          for z = lz, lz + size - 1 do
            for x = lx, lx + size - 1 do cell(cells, at, x, y, z, pi) end
          end
        end
      end
    end
  else
    for y = 0, T - 3 do
      for z = cz - 2, cz + 1 do
        for x = cx - 2, cx + 1 do cell(cells, at, x, y, z, pi) end
      end
    end
    for z = cz - 5, cz + 4 do
      for x = cx - 5, cx + 4 do cell(cells, at, x, 0, z, pi) end
    end
  end
  if spec.shadow then tableFloor(cells, at, W, H, flipped, spec.shadow) end
  local surfaces = { { rect = { cx, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = cz } }
  return surfaces, cells
end

-- Playtest (2026-11-17): the torii of Ecruteak and of the shrine.  The
-- 2D drawing shows the gate standing up, its posts' feet on pixel row
-- `foot`; in 3D each pixel of the spec's `pieces` ({ x0, y0, x1, y1 },
-- inclusive, in the grid's pixels) stands at height foot - y, `z` = { z0,
-- z1 } deep (voxels from the grid's top edge, past its bottom edge when
-- the drawing's foot is on a row below the grid: a beam's end).  Every
-- other pixel of the grid is left to the ground under the model.
--
-- `posts` (2D vs 3D audit, 2026-12-01: Cycling Road's street lamps, drawn
-- over a bollard): round posts standing with the frame.  Each is { x, z,
-- radius = , top = , art = { x0, y0 }, half = "left" | "right" }: a
-- cylinder about (x, z), `top` voxels tall, wearing the 16 px square
-- drawing at `art` as the mod's bollards do (its first six rows the top
-- seen from above, the rest its side); `half`: only that half of the
-- drawing is the post's own (the frame covers the other), mirrored.
local function framePosts(cells, at, posts, flipped)
  for _, p in ipairs(posts or {}) do
    local R, top = p.radius or 7, p.top or 12
    local ax, ay = p.art[1], p.art[2]
    local function column(x)
      local mx = math.max(0, math.min(15, math.floor(x - (p.x - 7.5) + 0.5)))
      if p.half == "left" then mx = math.min(mx, 15 - mx) end
      if p.half == "right" then mx = math.max(mx, 15 - mx) end
      return ax + mx
    end
    for y = 0, top do
      for z = math.floor(p.z - R), math.ceil(p.z + R) do
        for x = math.floor(p.x - R), math.ceil(p.x + R) do
          local dx, dz = (x - p.x) / R, (z - p.z) / R
          local d = dx * dx + dz * dz
          if d <= 1 and (d >= 0.6 or y == top) then
            local sy = ay + 15 - math.floor(y * 9 / top + 0.5)
            if y == top then sy = ay + math.max(0, math.min(5, math.floor((dz + 1) / 2 * 5 + 0.5))) end
            cell(cells, at, x, y, z, flipped(column(x), sy))
          end
        end
      end
    end
  end
end

function VoxelProps.frame(_, h, spec, flipped)
  local foot = spec.foot or (h * 8 - 1)
  local z0, z1 = spec.z[1], spec.z[2]
  local cells, at = {}, {}
  framePosts(cells, at, spec.posts, flipped)
  for _, p in ipairs(spec.pieces or {}) do
    for sy = p[2], p[4] do
      for sx = p[1], p[3] do
        for z = z0, z1 do cell(cells, at, sx, foot - sy, z, flipped(sx, sy)) end
      end
    end
  end
  local first = (spec.pieces or {})[1] or { 0 }
  local surfaces = { { rect = { first[1], h * 8 - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = z0 } }
  return surfaces, cells
end

-- A round pot: a cylinder `pot` voxels tall and `potR` round about (cx,
-- cz), wearing the drawing's last rows from the front.
local function potCylinder(cells, at, W, H, cx, cz, pot, potR, flipped)
  local z0 = math.floor(cz - potR)
  for y = 0, pot - 1 do
    for z = z0, z0 + math.ceil(2 * potR) do
      for x = 0, W - 1 do
        local dx, dz = x - cx, z - cz
        if dx * dx + dz * dz <= potR * potR then cell(cells, at, x, y, z, flipped(x, H - 1 - y)) end
      end
    end
  end
end

-- `pot` (optional, a radius): the tree stands in a round pot `potHeight`
-- voxels tall (default: its bare trunk), wearing the drawn pot (the gates'
-- potted tree).
function VoxelProps.tree(w, h, spec, flipped)
  local W, H = w * 8, h * 8
  -- `z`: the trunk's depth row when the drawing does not stand in the
  -- middle of its rows (a plant drawn against the back wall).
  local cx, cz = (W - 1) / 2, spec.z or (H - 1) / 2
  local R = spec.radius or (W / 2 - 2)
  -- `radiusZ`: the canopy's radius in depth when the drawing is wider than
  -- it is deep (a crown among others, two tile rows of a wood's canopy).
  local RZ = spec.radiusZ or R
  local trunk = spec.trunk or 8           -- voxels of bare trunk under the canopy
  local top = spec.top or (trunk + 2 * R) -- the canopy's top
  local cy = (top + trunk) / 2
  local ry = (top - trunk) / 2
  -- The drawn canopy, a disc: centre and a radius kept inside its leaves,
  -- so no voxel takes a pixel of the ground around the drawing.
  local art = spec.art or {}
  local ax, ay = art[1] or (W - 1) / 2, art[2] or (H - 6) / 2
  local ar = art[3] or ((H - 6) / 2 - 3)
  -- `shell`: how thin the canopy's shell is (a wood of hundreds of crowns
  -- builds faster with a thinner one).
  local shell = spec.shell or 0.7
  -- `tilt` (0 to 1): from where the drawn canopy is worn.  0, the default,
  -- is from the front: every voxel of a column of depth wears the same
  -- pixel, and from the game's camera, which looks down on the canopy, the
  -- drawing shows as stripes running back over its top (a watermelon).
  -- With a tilt the drawing is worn as seen from that far above the front
  -- (0.7: the camera's own slope), so from the camera the canopy shows the
  -- drawing as the 2D map does.
  local tiltS = spec.tilt or 0
  local tiltC = math.sqrt(1 - tiltS * tiltS)
  local cells, at = {}, {}
  for y = trunk, top do
    for z = 0, H - 1 do
      for x = 0, W - 1 do
        local dx, dy, dz = (x - cx) / R, (y - cy) / ry, (z - cz) / RZ
        local d = dx * dx + dy * dy + dz * dz
        -- a shell two voxels thick is enough: nothing sees inside.  Each
        -- voxel wears the drawn pixel in its direction from the centre,
        -- seen from the front.
        if d <= 1 and d >= shell then
          local sx = math.floor(ax + dx * ar + 0.5)
          local sy = math.floor(ay - (dy * tiltC - dz * tiltS) * ar + 0.5)
          cell(cells, at, x, y, z, flipped(sx, sy))
        end
      end
    end
  end
  if spec.pot then potCylinder(cells, at, W, H, cx, cz, spec.potHeight or trunk, spec.pot, flipped) end
  local trunkTexel = spec.trunkTexel or { math.floor(W / 2), H - 6 }
  local tx, ty = trunkTexel[1], trunkTexel[2]
  local half = spec.trunkHalf or 2         -- a pot is wider than a trunk
  for y = 0, trunk + 2 do
    for z = math.floor(cz) + 1 - half, math.floor(cz) + half do
      for x = math.floor(cx) + 1 - half, math.floor(cx) + half do cell(cells, at, x, y, z, flipped(tx, ty)) end
    end
  end
  local surfaces = { { rect = { math.floor(cx), H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1,
    z = math.floor(cz) } }
  return surfaces, cells
end

-- Playtest (2026-12-01, Celadon's hotel): a potted palm as a `tree` was a
-- striped ball on a box ("a watermelon").  Here the pot is a cylinder
-- wearing the drawn pot from the front (`pot` voxels tall, `potRadius`
-- round, the drawing's last rows), a thin stem goes up to `stem`, and
-- `fronds` leaves leave it all round: each rises a little, then droops,
-- `radius` voxels out, three voxels wide and one at its tip.  The fronds
-- wear the drawn leaves as if seen from above: the disc `art` (centre x,
-- y and radius, as the tree's), a frond's pixels along its own direction.
-- `z`: the depth row the pot stands on (as the tree's).
function VoxelProps.palm(w, h, spec, flipped)
  local W, H = w * 8, h * 8
  local cx, cz = (W - 1) / 2, spec.z or (H - 1) / 2
  local pot, potR = spec.pot or 9, spec.potRadius or 4.5
  local stem, R = spec.stem or 19, spec.radius or 8
  local art = spec.art or {}
  local ax, ay, ar = art[1] or (W - 1) / 2, art[2] or 7.5, art[3] or 6
  local cells, at = {}, {}
  potCylinder(cells, at, W, H, cx, cz, pot, potR, flipped)
  local stemTexel = spec.stemTexel or { math.floor(W / 2), H - 1 - pot - 1 }
  local sx0, sz0 = math.floor(cx), math.floor(cz)
  for y = pot, stem do
    for z = sz0, sz0 + 1 do
      for x = sx0, sx0 + 1 do cell(cells, at, x, y, z, flipped(stemTexel[1], stemTexel[2])) end
    end
  end
  local n = spec.fronds or 8
  local rise, droop = spec.rise or 7, spec.droop or 12
  for k = 0, n - 1 do
    local a = (k + 0.5) * 2 * math.pi / n
    local ca, sa = math.cos(a), math.sin(a)
    for step = 0, 3 * R do
      local t = step / (3 * R)
      local y = math.floor(stem + rise * t - droop * t * t + 0.5)
      local half = t < 0.8 and 1 or 0
      for o = -half, half do
        local x = math.floor(cx + ca * t * R - sa * o + 0.5)
        local z = math.floor(cz + sa * t * R + ca * o + 0.5)
        local px = math.floor(ax + (ca * t - sa * o / R) * ar + 0.5)
        local py = math.floor(ay + (sa * t + ca * o / R) * ar + 0.5)
        if x >= 0 and x < W then
          cell(cells, at, x, y, z, flipped(px, py))
          cell(cells, at, x, y - 1, z, flipped(px, py))
        end
      end
    end
  end
  local surfaces = { { rect = { math.floor(cx), H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1,
    z = math.floor(cz) } }
  return surfaces, cells
end

-- gpicart (2026-11-25): potted plants drawn over the back wall (the
-- Radio Tower's: their top rows on the wall's two rows, their pots on the
-- blocked cell below).  The grid is `wallCols` tile columns of plain wall
-- (default 2), on the `wallSide` ("left", the default, or "right"), then
-- the plants, two tile columns each.  The wall's `wallRows` tile rows
-- (default 2) stand as the plain wall does, a box as deep as they are,
-- wearing the plain wall's pixels from the same place in its columns all
-- along (so the wall goes on behind the plants instead of a hole); each
-- plant is a `tree` (the same fields) in front of it.
function VoxelProps.walltrees(w, h, spec, flipped)
  local W = w * 8
  local WALL = (spec.wallCols or 2) * 8
  local WR = (spec.wallRows or 2) * 8
  local right = spec.wallSide == "right"
  local x0 = right and W - WALL or 0
  local cells, at = {}, {}
  for sy = 0, WR - 1 do
    for x = 0, W - 1 do
      local plain = x0 + (right and (x - x0) % WALL or x % WALL)
      if right and x >= x0 then plain = x end
      for z = 0, WR - 1 do cell(cells, at, x, WR - 1 - sy, z, flipped(plain, sy)) end
    end
  end
  local first = right and 0 or WALL
  local surfaces
  for off = first, first + (W - WALL) - 16, 16 do
    local s, plant = VoxelProps.tree(2, h, spec, function(sx, sy) return flipped(sx + off, sy) end)
    for _, c in ipairs(plant) do cell(cells, at, c.x + off, c.y, c.z, c.i) end
    if not surfaces then
      surfaces = s
      surfaces[1].rect[1] = surfaces[1].rect[1] + off
    end
  end
  return surfaces, cells
end

-- Playtest (2026-11-17): a low relief (the flowers): `mask` is one string
-- per pixel row of the drawing, a digit per pixel giving how many voxels
-- that pixel stands, base 36 so a rock can pass 9 ("." for none, which
-- the ground the mod lays under a model shows through).  Each column wears
-- its own pixel.
function VoxelProps.relief(w, h, spec, flipped)
  local W, H = w * 8, h * 8
  local cells, at = {}, {}
  for sy = 0, H - 1 do
    local row = spec.mask and spec.mask[sy + 1] or ""
    for sx = 0, W - 1 do
      local n = tonumber(row:sub(sx + 1, sx + 1), 36) or 0
      for y = 0, n - 1 do cell(cells, at, sx, y, sy, flipped(sx, sy)) end
    end
  end
  local surfaces = { { rect = { 0, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = H - 1 } }
  return surfaces, cells
end

-- The 3D shape audit (2026-11-19): a round pillar drawn from the front,
-- `cap` pixel rows of its flat top seen from above, the rest its side
-- (Shamouti's stone pillars on the Fire Island battlefield stood as square
-- boxes).  In 3D a cylinder `radius` voxels round and `top` tall, standing
-- with its axis on depth row `z` (default the last cell's middle); its side
-- wears the side rows from the foot (y = 0) to the top, each voxel the
-- pixel of its column; its top is a disc wearing the cap rows.
function VoxelProps.column(w, h, spec, flipped)
  local W, H = w * 8, h * 8
  local cx, cz = (W - 1) / 2, spec.z or (H - 9)
  local R = spec.radius or (W / 2 - 1)
  local top = spec.top or 24
  local cap = spec.cap or 8
  local cells, at = {}, {}
  local function clampX(v) return math.max(0, math.min(W - 1, math.floor(v + 0.5))) end
  for y = 0, top do
    local sy = H - 1 - math.floor((H - 1 - cap) * y / top + 0.5)
    for z = math.floor(cz - R), math.ceil(cz + R) do
      for x = 0, W - 1 do
        local dx, dz = (x - cx) / R, (z - cz) / R
        local d = dx * dx + dz * dz
        if d <= 1 and (d >= 0.6 or y == top) then
          local sx, sy2 = clampX(x), sy
          -- the top: the cap's ellipse, back to front
          if y == top then sy2 = math.max(0, math.min(cap - 1, math.floor((dz + 1) / 2 * (cap - 1) + 0.5))) end
          cell(cells, at, x, y, z, flipped(sx, sy2))
        end
      end
    end
  end
  local surfaces = { { rect = { math.floor(cx), H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1,
    z = math.floor(cz) } }
  return surfaces, cells
end

-- Playtest (2026-11-18): a small shrine drawn from the front and above
-- (Ilex Forest's): `roofRows` tile rows of a pointed roof, under it the
-- body's front.  In 3D the body is a box `bodyDepth` voxels deep and as
-- tall as its front rows, columns `body` = { x0, x1 } of the drawing, its
-- front wearing the front rows; the roof lies over it, row 0 of the drawing
-- at the back and its last row at the eave, inside the drawn outline (half
-- `narrow` pixels wide at row 0, `wide` at the eave), rising `rise` voxels
-- from the eaves to the ridge.  Everything stands `back` voxels behind the
-- grid's bottom edge: Polished draws the shrine's foot on the walkable row
-- in front of it.
function VoxelProps.shrine(w, h, spec, flipped)
  local W, H = w * 8, h * 8
  local R = (spec.roofRows or 3) * 8
  local F = H - R
  local zf = H - 1 - (spec.back or 0)
  local cx = (W - 1) / 2
  local narrow, wide = spec.narrow or 4, spec.wide or (W / 2 - 4)
  local rise = spec.rise or 10
  local bx0, bx1 = spec.body[1], spec.body[2]
  local depth = spec.bodyDepth or 12
  local cells, at = {}, {}
  -- the body: its front and back wear the front rows, its ends the edge
  -- columns of them
  for y = 0, F - 1 do
    local sy = H - 1 - y
    for x = bx0, bx1 do
      cell(cells, at, x, y, zf, flipped(x, sy))
      cell(cells, at, x, y, zf - depth + 1, flipped(x, sy))
    end
    for z = zf - depth + 2, zf - 1 do
      cell(cells, at, bx0, y, z, flipped(bx0, sy))
      cell(cells, at, bx1, y, z, flipped(bx1, sy))
    end
  end
  -- the roof: solid from the eave line up to its slope
  for sy = 0, R - 1 do
    local z = zf - (R - 1) + sy
    local half = narrow + (wide - narrow) * sy / (R - 1)
    local fall = (R - 1 - sy) / (R - 1)
    for x = 0, W - 1 do
      local d = math.abs(x - cx)
      if d <= half then
        local top = F + math.floor(rise * math.min(1 - d / (half + 1), 0.25 + 0.75 * fall) + 0.5)
        for y = F, top do cell(cells, at, x, y, z, flipped(x, sy)) end
      end
    end
  end
  local surfaces = { { rect = { bx0, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = zf } }
  return surfaces, cells
end

-- gpicart (2026-12-03): the Orange Islands' roof shrines read as a flat
-- smear: the shrine above cut the drawing at a tile row, so the eave's
-- shingles were painted on the box and the box's foot lay on the ground,
-- and box and roof were 8 voxels high.  Here the drawing is cut where it
-- is drawn: `roofPx` pixel rows of roof (narrow at the back, `narrow`
-- pixels either side of the middle, widening to `wide` over `taper` rows),
-- under them the box's front (the rest of the drawing) stretched over
-- `bodyHeight` voxels, columns `body` = { x0, x1 }, `bodyDepth` deep, its
-- front `back` voxels behind the grid's bottom edge.  The roof is a gable
-- whose ridge runs front to back down the drawing's middle, `rise` voxels
-- over the box, its eave `eave` voxels in front of the box.
function VoxelProps.gableShrine(w, h, spec, flipped)
  local W, H = w * 8, h * 8
  local R = spec.roofPx
  local F = H - R
  local zf = H - 1 - (spec.back or 0)
  local eave = spec.eave or 0
  local cx = (W - 1) / 2
  local narrow, wide, taper = spec.narrow, spec.wide, spec.taper or 1
  local rise = spec.rise or 10
  local bx0, bx1 = spec.body[1], spec.body[2]
  local depth = spec.bodyDepth or 12
  local BH = spec.bodyHeight or F
  local cells, at = {}, {}
  for y = 0, BH - 1 do
    local sy = H - 1 - math.floor(y * F / BH)
    for x = bx0, bx1 do
      cell(cells, at, x, y, zf, flipped(x, sy))
      cell(cells, at, x, y, zf - depth + 1, flipped(x, sy))
    end
    for z = zf - depth + 2, zf - 1 do
      cell(cells, at, bx0, y, z, flipped(bx0, sy))
      cell(cells, at, bx1, y, z, flipped(bx1, sy))
    end
  end
  -- the roof: row 0 of the drawing at the back, its last row at the eave
  local zr = math.min(H - 1, zf + eave)
  for sy = 0, R - 1 do
    local z = zr - (R - 1) + sy
    local half = narrow + (wide - narrow) * math.min(1, sy / taper)
    for x = 0, W - 1 do
      local d = math.abs(x - cx)
      if d <= half + 0.5 then
        local top = BH + math.floor(rise * (1 - d / (wide + 1)) + 0.5)
        for y = BH, top do
          -- the gable at the eave wears the roof's drawing read up from
          -- the eave, as the Game Boy draws the roof over the box
          local ty = sy
          if sy == R - 1 and y < top then ty = math.max(0, R - 1 - math.floor((y - BH) * R / (rise + 1))) end
          cell(cells, at, x, y, z, flipped(x, ty))
        end
      end
    end
  end
  local surfaces = { { rect = { bx0, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = zf } }
  return surfaces, cells
end

-- gpicart (2026-11-27): the garden pen's stone fountain (HouseArt.FOUNTAIN,
-- the mock he chose), drawn as the Game Boy draws things: its top an
-- ellipse `top` = { cx, cy, rx, ry } of the drawing, its front face `face` rows under it, the upper bowl the
-- ellipse `bowl`.  In 3D a round basin `rim` voxels high round water at
-- `water`, on a one-voxel paving; a pedestal to the upper bowl and a jet.
-- A voxel on a top wears the ellipse's pixel above it; the basin's wall
-- wears the face rows, top to bottom.
function VoxelProps.fountain(w, h, spec, flipped)
  local W, H = w * 8, h * 8
  local c = (W - 1) / 2
  local R = spec.radius or (W / 2 - 0.7)
  local T, B = spec.top, spec.bowl
  local rim, water, F = spec.rim or 6, spec.water or 4, spec.face or 6
  local cells, at = {}, {}
  local function clamp(v, hi) return math.max(0, math.min(hi, math.floor(v + 0.5))) end
  local function topTexel(x, z, e, r)
    return flipped(clamp(e[1] + (x - c) * e[3] / r, W - 1), clamp(e[2] + (z - c) * e[4] / r, H - 1))
  end
  local function col(x, z, y0, y1, i) for y = y0, y1 do cell(cells, at, x, y, z, i) end end
  local paving = flipped(spec.paving[1], spec.paving[2])
  local jet = flipped(spec.jet[1], spec.jet[2])
  for z = 0, H - 1 do
    for x = 0, W - 1 do
      local r = math.sqrt((x - c) ^ 2 + (z - c) ^ 2)
      if r < 1.6 then col(x, z, 0, 18, jet)
      elseif r < B[3] then
        col(x, z, 0, water - 1, topTexel(x, z, T, R))
        col(x, z, 11, 12, topTexel(x, z, B, B[3]))
        if r < 2.6 then col(x, z, water, 10, topTexel(x, z, B, B[3])) end
      elseif r < R - 1 then col(x, z, 0, water - 1, topTexel(x, z, T, R))
      elseif r < R then
        col(x, z, rim - 1, rim - 1, topTexel(x, z, T, R))
        -- the wall: the face rows under the top's edge at this column
        local sx = clamp(T[1] + (x - c) * T[3] / R, W - 1)
        local t = 1 - ((sx - T[1]) / T[3]) ^ 2
        local yb = T[2] + T[4] * math.sqrt(math.max(0, t))
        for y = 0, rim - 2 do
          cell(cells, at, x, y, z, flipped(sx, clamp(yb + 1 + (rim - 2 - y) * (F - 1) / math.max(1, rim - 2), H - 1)))
        end
      else col(x, z, 0, 0, paving) end
    end
  end
  local surfaces = { { rect = { 0, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = H - 1 } }
  return surfaces, cells
end

-- Playtest (2026-12-02): Cerulean's and Celadon's fountain (TownArt.lua's
-- drawing): a round basin `radius` voxels round about the grid's middle,
-- its wall `rim` high round water at `water`, a pedestal to an upper bowl
-- at `bowlY`, `bowl` round, and a jet `jet` voxels over it.  Each part
-- wears its part of the drawing: `art` names the drawing's rows and
-- ellipses ({ cx, cy, rx, ry } in pixels) for the water (`pool`), the
-- basin's rim (`rimTop`), the bowl's water (`bowlPool`) and rim
-- (`bowlRim`); `face` the wall's rows, foot first; `pedestal`, `under`
-- (the bowl's underside) and `spout` a pixel each.
function VoxelProps.tiered(w, h, spec, flipped)
  local W, H = w * 8, h * 8
  local cx, cz = (W - 1) / 2, spec.z or (H - 1) / 2
  local R, rim, water = spec.radius or 10, spec.rim or 5, spec.water or 3
  local B, by, jet = spec.bowl or 4.5, spec.bowlY or 9, spec.jet or 6
  local A = spec.art
  local cells, at = {}, {}
  local function clampX(v) return math.max(0, math.min(W - 1, math.floor(v + 0.5))) end
  local function clampY(v) return math.max(0, math.min(H - 1, math.floor(v + 0.5))) end
  -- (`e[5]`: pixels either side of the middle column left out, where the
  -- drawing has the pedestal standing in the water)
  local function on(e, dx, dz, r)
    local ox = dx / r * e[3]
    if e[5] and math.abs(ox) < e[5] then ox = (ox < 0 and -1 or 1) * (e[5] + math.abs(ox) * (e[3] - e[5]) / e[3]) end
    return flipped(clampX(e[1] + ox), clampY(e[2] + dz / r * e[4]))
  end
  local function px(p) return flipped(p[1], p[2]) end
  for z = math.floor(cz - R - 1), math.ceil(cz + R + 1) do
    for x = math.floor(cx - R - 1), math.ceil(cx + R + 1) do
      local dx, dz = x - cx, z - cz
      local r = math.sqrt(dx * dx + dz * dz)
      if r <= R then
        if r > R - 1.3 then
          -- the basin's wall: its face rows up the side, the rim on top
          local fx = clampX(cx + dx / R * (A.faceHalf or 10.5))
          for y = 0, rim - 1 do
            local row = A.face[math.min(#A.face, 1 + math.floor(y * #A.face / rim))]
            cell(cells, at, x, y, z, flipped(fx, row))
          end
          cell(cells, at, x, rim, z, on(A.rimTop, dx, dz, R))
        elseif r < 1.6 then
          for y = 0, by - 1 do cell(cells, at, x, y, z, px(A.pedestal)) end
        else
          for y = 0, water do cell(cells, at, x, y, z, on(A.pool, dx, dz, R - 1.3)) end
        end
      end
      if r <= B then
        -- the upper bowl: its underside, its water and rim, the jet
        cell(cells, at, x, by, z, px(A.under))
        if r > B - 1.2 then
          cell(cells, at, x, by + 1, z, on(A.bowlRim, dx, dz, B))
          cell(cells, at, x, by + 2, z, on(A.bowlRim, dx, dz, B))
        else
          cell(cells, at, x, by + 1, z, on(A.bowlPool, dx, dz, B - 1.2))
        end
        if r < 1.2 then
          for y = by + 2, by + 1 + jet do cell(cells, at, x, y, z, px(A.spout)) end
        end
      end
    end
  end
  local surfaces = { { rect = { 0, H - 1, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = H - 1 } }
  return surfaces, cells
end

-- gpicart (2026-11-27): Johto's cave mouths into the mountains.  Polished
-- draws the mouth in a one-cell rock face, and in 3D it was an arch the
-- size of the player in a low step of rock.  The grid is the mouth with the
-- face beside it and two rows of the rock over it; the model is a rock
-- buttress wider and taller than the grid (the API takes voxels outside
-- it), highest over the mouth, its top sloping back into the mountain
-- (VoxelShapes.MOUNTAIN_HEIGHTS), with an arched opening `openHalf` voxels
-- either side of the middle and `openTop` high, a passage `deep` voxels
-- into the rock.  The rock wears the face's tiles (the bottom tile row of
-- the grid's left end), the top voxel of each column the rock over it.
function VoxelProps.cavemouth(w, h, spec, flipped)
  local cells, at = {}, {}
  local W, H = w * 8, h * 8
  local cx, front = (W - 1) / 2, H - 1
  local half, back = spec.half or 30, spec.back or 30
  local top, base, backTop = spec.top or 50, spec.base or 16, spec.backTop or 40
  local ow, oh, deep = spec.openHalf or 15, spec.openTop or 38, spec.deep or 20
  local arch = spec.arch or 16
  local face0 = H - 16
  local function face(x, y) return flipped(x % 16, face0 + 15 - y % 16) end
  local function lid(x, z) return flipped(x % 16, z % 16) end
  local dark, floor = flipped(math.floor(cx), H - 8), flipped(math.floor(cx), H - 2)
  for z = front - back, front do
    for x = math.floor(cx - half), math.ceil(cx + half) do
      local dx = math.abs(x - cx) / half
      if dx <= 1 then
        -- the front: highest over the mouth, down to the face at the ends
        local hf = base + (top - base) * (0.5 + 0.5 * math.cos(math.pi * dx))
        local hh = math.floor(hf + (backTop - hf) * (front - z) / back)
        local ex = math.abs(x - cx) / ow
        local open = ex < 1 and z > front - deep
        local ceil = open and math.floor(oh - arch + arch * math.sqrt(1 - ex * ex)) or -1
        for y = 0, hh - 1 do
          if open and y < ceil then
            if y == 0 then cell(cells, at, x, y, z, floor) end
          else
            cell(cells, at, x, y, z, y == hh - 1 and lid(x, z) or face(x, y))
          end
        end
        if open then
          for y = 1, ceil - 1 do cell(cells, at, x, y, front - deep, dark) end
        end
      end
    end
  end
  local surfaces = { { rect = { 0, 0, 1, 1 }, orientation = "vertical", height = 0, depth = 1, z = 0 } }
  return surfaces, cells
end

-- The API model for one prop of props.lua on a record: `number(source,
-- xflip, yflip)` gives the record's tile id (nil when it has none under
-- 256).  The prop's tiles are source tiles, MIRRORED + source for an
-- X-flipped one, FLIPPED_Y + source for a Y-flipped one.
function VoxelProps.model(prop, number)
  local rows = prop.tiles
  local h, w = #rows, #rows[1]
  local tiles, floor = {}, {}
  for _, t in ipairs(prop.floor or {}) do floor[t] = true end
  for r, row in ipairs(rows) do
    if #row ~= w then return nil end
    tiles[r] = {}
    for c, t in ipairs(row) do
      -- A name ("case:1:1"): one of the cart's drawn tiles (HouseArt.lua).
      local flipY = type(t) == "number" and t >= VoxelProps.FLIPPED_Y
      local raw = type(t) == "number" and t % VoxelProps.FLIPPED_Y or t
      local flip = type(raw) == "number" and raw >= VoxelProps.MIRRORED
      local id = number(type(raw) == "number" and raw % VoxelProps.MIRRORED or raw, flip, flipY, r, c)
      if not id then return nil end
      tiles[r][c] = id
    end
  end
  local W = w * 8
  -- The texel index.  The atlas holds every tile as the map draws it,
  -- flips applied (compat/VoxelAtlas.lua), so an X-flipped tile's pixels
  -- are already mirrored.
  local function flipped(sx, sy)
    return sy * W + sx
  end
  local function floorAt(sx, sy)
    local t = rows[math.floor(sy / 8) + 1][math.floor(sx / 8) + 1]
    return floor[t] == true
  end
  local surfaces, edits
  if prop.kind == "desk" then
    surfaces, edits = VoxelProps.desk(w, h, prop, flipped, floorAt)
  elseif prop.kind == "front" then
    surfaces, edits = VoxelProps.front(w, h, prop, flipped)
  elseif prop.kind == "wallpicture" then
    surfaces, edits = VoxelProps.wallpicture(w, h, prop, flipped)
  elseif prop.kind == "door" then
    surfaces, edits = VoxelProps.door(w, h, prop, flipped)
  elseif prop.kind == "flatwall" then
    surfaces, edits = VoxelProps.flatwall(w, h, prop, flipped)
  elseif prop.kind == "cabinet" then
    surfaces, edits = VoxelProps.cabinet(w, h, prop, flipped)
  elseif prop.kind == "table" then
    surfaces, edits = VoxelProps.table(w, h, prop, flipped)
  elseif prop.kind == "tree" then
    surfaces, edits = VoxelProps.tree(w, h, prop, flipped)
  elseif prop.kind == "palm" then
    surfaces, edits = VoxelProps.palm(w, h, prop, flipped)
  elseif prop.kind == "walltrees" then
    surfaces, edits = VoxelProps.walltrees(w, h, prop, flipped)
  elseif prop.kind == "frame" then
    surfaces, edits = VoxelProps.frame(w, h, prop, flipped)
  elseif prop.kind == "relief" then
    surfaces, edits = VoxelProps.relief(w, h, prop, flipped)
  elseif prop.kind == "shrine" then
    surfaces, edits = VoxelProps.shrine(w, h, prop, flipped)
  elseif prop.kind == "gableshrine" then
    surfaces, edits = VoxelProps.gableShrine(w, h, prop, flipped)
  elseif prop.kind == "fountain" then
    surfaces, edits = VoxelProps.fountain(w, h, prop, flipped)
  elseif prop.kind == "tiered" then
    surfaces, edits = VoxelProps.tiered(w, h, prop, flipped)
  elseif prop.kind == "cavemouth" then
    surfaces, edits = VoxelProps.cavemouth(w, h, prop, flipped)
  elseif prop.kind == "column" then
    surfaces, edits = VoxelProps.column(w, h, prop, flipped)
  else
    return nil
  end
  if #edits > 65536 then return nil end
  -- `ground` (a source tile): the floor the mod lays under the model, when
  -- the ground around it votes for another (a torii on the grass among
  -- trees on a stone town's ground).
  local groundTile = prop.ground and number(prop.ground) or nil
  -- `map`: only on that map (the mod's own field).  `support`: the height
  -- (voxels) the mod stands people on over the model's cells (a cushion
  -- the player can walk onto).
  return { id = "gleaming_prop_" .. tostring(prop.id), map = prop.map, tiles = tiles, surfaces = surfaces, voxelEdits = edits,
    support = prop.support, border = (prop.kind == "tree" or prop.kind == "palm" or prop.kind == "walltrees") or nil, groundTile = groundTile,
    -- `lod`: a wood's tree, the cheaper model deep in it (compat/VoxelWoodsLod.lua).
    lodTree = prop.lod and true or nil }
end

return VoxelProps
