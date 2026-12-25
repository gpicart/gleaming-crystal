-- Polished's tilesets in the shape Crystal's renderer draws.
--
-- Crystal's cache gives each TILE one set of GBC attributes (`tileAttrs`,
-- `tilePalettes`), and the renderer looks them up by tile id alone
-- (TileAttrs.forTile).  Polished, like the cartridge, gives the attributes
-- per BLOCK position: the same VRAM tile can be drawn with palette 2 in one
-- block and palette 5 in another, flipped in a third.  So the conversion
-- gives every distinct (VRAM tile, attributes) pair a tile of its own, in a
-- new sheet, and rewrites the blocks to use the new ids.  No engine code is
-- touched: the result is an ordinary Crystal-shaped tileset.
--
-- Outdoor tilesets leave VRAM tiles $0a-$12 to the map group's roof
-- (MapGroupRoofs).  Crystal's World pastes the roof over its own atlas, but
-- only for the tilesets in a `local` list (World.lua ROOF_TILESETS) that a
-- mod cannot reach, so the cart bakes one variant per (tileset, roof) pair
-- instead, named "<tileset>@<roof>", and points each map at its variant
-- (DataRouting).
--
-- The planning half (Tilesets.plan) is plain table work, so tests run it
-- without LOVE; Tilesets.build does the pixels.
-- (dofile in the tests passes no module name: the repository's path then.)
local here = ((...) or ""):match("^(.-)[^%.]+$") or ""
if here == "" then here = "cart.runtime." end
local TileAnims = require(here .. "TileAnims")
local Log = require(here .. "Log")
local HouseBlocks = require(here .. "HouseBlocks")
local HouseArt = require(here .. "HouseArt")
local TownArt = require(here .. "TownArt")

local Tilesets = {}

local BANK_BIT = 0x08
local XFLIP, YFLIP, PRIORITY = 0x20, 0x40, 0x80
local ROOF_FIRST, ROOF_COUNT = 0x0a, 9
Tilesets.VARIANT_SEPARATOR = "@"

local function bit(value, mask)
  return math.floor(value / mask) % 2 == 1
end

-- The source sheet index of a block's tile: bank * 256 + tile id (the
-- extractor's VRAM layout, src/polished/World.lua extractTilesets).
function Tilesets.sheetIndex(tile, attr)
  return (bit(attr, BANK_BIT) and 256 or 0) + tile
end

-- The most tiles one tileset may give a 3D shape: Gmarc's voxel mod takes
-- pins for tile numbers 0 to 255 only.
Tilesets.MAX_SHAPED = 256

-- One new tile per distinct (sheet index, attributes without the bank bit).
-- `shaped` (optional) is a set of source sheet indexes that have a
-- 3D shape (compat/VoxelShapes.lua): their new ids come first, so they are
-- all under Tilesets.MAX_SHAPED; the rest keep the order they are met in.
-- Returns:
--   blocks       the tileset's blocks with new tile ids (0-based, as before)
--   tileAttrs    new id + 1 -> { palette (1-based), vramBank = 0, flips, priority }
--   tilePalettes new id + 1 -> palette (1-based)
--   sources      new id + 1 -> source sheet index (0-based)
--   shaped       how many new ids have a shaped source (ids 0 .. shaped-1)
--
-- `used` (optional) is the set of block numbers (0-based) the maps drawing
-- this record lay out.  When more than MAX_SHAPED ids have a shaped source,
-- the ones in those blocks come first, so only tiles none of its maps draw
-- are pushed over 255, where they simply get no shape (playtest,
-- 2026-11-17: Ecruteak's Burned Tower; with Tilesets.SPLITS its tiles are
-- drawn on Ecruteak's own record only).  When the drawn ones alone are too
-- many the record gets no 3D shapes and `overShaped` says how many it had:
-- in 2D nothing depends on them.
function Tilesets.plan(def, shaped, used)
  local plan = Tilesets.planInOrder(def)
  if not shaped then
    plan.shaped = 0
    return plan
  end
  -- Second pass: shaped sources first, each group in first-met order.
  local count = #plan.sources
  local order, rest = {}, {}
  for old = 0, count - 1 do
    local src = plan.sources[old + 1]
    if shaped[src] or Tilesets.artClass(plan.composed, src) then order[#order + 1] = old else rest[#rest + 1] = old end
  end
  local nShaped = #order
  if nShaped > Tilesets.MAX_SHAPED and used then
    local drawn = {}
    for b, block in ipairs(plan.blocks) do
      if used[b - 1] then
        for i = 1, 16 do drawn[block[i]] = true end
      end
    end
    local first, later = {}, {}
    for _, old in ipairs(order) do
      if drawn[old] then first[#first + 1] = old else later[#later + 1] = old end
    end
    if #first <= Tilesets.MAX_SHAPED then
      for _, old in ipairs(later) do first[#first + 1] = old end
      order, nShaped = first, Tilesets.MAX_SHAPED
    end
  end
  if nShaped > Tilesets.MAX_SHAPED then
    plan.shaped, plan.overShaped = 0, nShaped
    return plan
  end
  for _, old in ipairs(rest) do order[#order + 1] = old end
  local newOf = {}
  local sources, tileAttrs, tilePalettes = {}, {}, {}
  for new, old in ipairs(order) do
    newOf[old] = new - 1
    sources[new], tileAttrs[new], tilePalettes[new] =
      plan.sources[old + 1], plan.tileAttrs[old + 1], plan.tilePalettes[old + 1]
  end
  for _, block in ipairs(plan.blocks) do
    for i = 1, 16 do block[i] = newOf[block[i]] end
  end
  plan.sources, plan.tileAttrs, plan.tilePalettes, plan.shaped = sources, tileAttrs, tilePalettes, nShaped
  return plan
end

-- The 3D class a drawn tile (an `art` pick with `voxel`) asks for, or nil.
function Tilesets.artClass(composed, source)
  local c = composed and composed[source]
  return c and c.art and c.voxel or nil
end

-- The first pass: ids in the order the blocks meet the tiles.
function Tilesets.planInOrder(def)
  local ids, sources, tileAttrs, tilePalettes = {}, {}, {}, {}
  local blocks = {}
  local attributes = def.attributes or {}
  for b, block in ipairs(def.blocks or {}) do
    local row = attributes[b] or {}
    local out = {}
    for i = 1, 16 do
      local tile = block[i] or 0
      local attr = row[i] or 0
      local index = Tilesets.sheetIndex(tile, attr)
      local style = attr - (bit(attr, BANK_BIT) and BANK_BIT or 0)
      local key = index * 256 + style
      local id = ids[key]
      if not id then
        id = #sources
        ids[key] = id
        sources[id + 1] = index
        local palette = style % 8 + 1
        tilePalettes[id + 1] = palette
        tileAttrs[id + 1] = {
          palette = palette, vramBank = 0,
          xFlip = bit(attr, XFLIP), yFlip = bit(attr, YFLIP), priority = bit(attr, PRIORITY),
        }
      end
      out[i] = id
    end
    blocks[b] = out
  end
  return { blocks = blocks, tileAttrs = tileAttrs, tilePalettes = tilePalettes, sources = sources,
    composed = def.composed }
end

-- True when sheet index `index` is one of the tiles the roof replaces.
function Tilesets.isRoofTile(def, index)
  local roof = def.roofTiles
  local first = roof and roof.first or ROOF_FIRST
  local count = roof and roof.count or ROOF_COUNT
  return def.roofTiles ~= nil and index >= first and index < first + count
end

-- The Crystal-shaped definition for `def` (optionally baked with `roofName`),
-- given its plan and where its new sheet will be.
-- `split` (optional) names a map's own copy (Tilesets.SPLITS), which takes
-- the place of the roof's name in the id.
function Tilesets.definition(def, plan, image, roofName, split)
  local count = #plan.sources
  local perRow = 16
  local suffix = split or roofName
  return {
    id = suffix and (def.id .. Tilesets.VARIANT_SEPARATOR .. suffix) or def.id,
    base = def.id, roof = roofName, index = def.index,
    generation = 2, engine = "polished",
    source = (def.source or "") .. " (converted by the cart: one tile per tile+attributes)",
    image = image, tilesPerRow = perRow,
    imageWidth = perRow * 8, imageHeight = math.max(1, math.ceil(count / perRow)) * 8,
    blocks = plan.blocks, collision = def.collision,
    tileAttrs = plan.tileAttrs, tilePalettes = plan.tilePalettes,
    -- New id + 1 -> source sheet index, for the voxel shapes
    -- (compat/Voxel.lua turns source tiles into these ids).
    sources = plan.sources, shaped = plan.shaped,
    -- New id + 1 -> the 3D class of a drawn tile (HouseArt.lua), whose
    -- source is a composed index no pin names (compat/VoxelShapes.entry).
    -- ("model": no class, the cart's prop of voxel/props.lua.)
    artClasses = (function()
      local out
      for n, src in ipairs(plan.sources) do
        local class = Tilesets.artClass(plan.composed, src)
        if class and class ~= "model" then
          out = out or {}
          out[n] = class
        end
      end
      return out
    end)(),
    -- New id + 1 -> a drawn tile's name ("case:2:1": the drawing, its tile
    -- row and column), which voxel/props.lua's grids may name.
    artNames = (function()
      local out
      for n, src in ipairs(plan.sources) do
        local c = plan.composed and plan.composed[src]
        if c and c.art and c.name then
          out = out or {}
          out[n] = c.name
        end
      end
      return out
    end)(),
  }
end

-- Polished's tile animations on the new ids (TileAnims.lua): the engine's
-- `anim` (its clock), and `cartAnim`, the animated tiles' layers ({ tile, sheet }, compat/TileAnimLayers.lua).  Returns the
-- layers with their frames, for Tilesets.convertAll to write the strips.
function Tilesets.animate(result, def, plan)
  local layers = TileAnims.layers(def.animProgram, plan.sources, plan.tileAttrs, result.image)
  local cart = nil
  for _, layer in ipairs(layers or {}) do
    layer.sheet = TileAnims.sheetPath(Tilesets.IMAGE_DIR, layer.key)
    cart = cart or {}
    cart[#cart + 1] = { tile = layer.tile, sheet = layer.sheet, frames = TileAnims.rows(layer.entry),
      gate = layer.entry.gate, fast = layer.entry.fast }
  end
  result.anim = TileAnims.convert(def.animProgram, layers)
  result.cartAnim = cart
  return layers
end

-- Pixels: copy every planned tile out of the source sheet (and the roof
-- sheet, for $0a-$12 of an outdoor variant) into a new ImageData.  Flips
-- stay in tileAttrs; the renderer applies them, as it does for Crystal.
--   source  ImageData of the extractor's 128-wide VRAM sheet
--   roof    ImageData of a 72x8 roof strip, or nil
--   sheetOf (optional) path -> ImageData, for a ball tile's gym sheet
function Tilesets.build(def, plan, source, roof, newImageData, sheetOf)
  local out = newImageData(def.imageWidth, def.imageHeight)
  local srcPerRow = math.floor(source:getWidth() / 8)
  for n, index in ipairs(plan.sources) do
    local id = n - 1
    local dx, dy = (id % def.tilesPerRow) * 8, math.floor(id / def.tilesPerRow) * 8
    local lines = plan.composed and plan.composed[index]
    if lines and lines.ball then
      Tilesets.pasteBall(out, dx, dy, source, lines, sheetOf and sheetOf(lines.image))
    elseif lines and lines.art then
      Tilesets.pasteArt(out, dx, dy, source, lines)
    elseif lines then
      -- A composed tile (Tilesets.addBlocks): row by row.
      for r = 1, 8 do
        local from = lines[r][1]
        out:paste(source, dx, dy + r - 1, (from % srcPerRow) * 8, math.floor(from / srcPerRow) * 8 + lines[r][2], 8, 1)
      end
    else
      local from, sx, sy = source, (index % srcPerRow) * 8, math.floor(index / srcPerRow) * 8
      if roof and index >= ROOF_FIRST and index < ROOF_FIRST + ROOF_COUNT then
        from, sx, sy = roof, (index - ROOF_FIRST) * 8, 0
      end
      out:paste(from, dx, dy, sx, sy, 8, 8)
    end
  end
  return out
end

-- The roof each map group gets, or nil (MapGroupRoofs, $ff = none).
-- The ball's pixels in its 32 by 64 area: { [y * 32 + x] = value } for
-- the ring and everything inside it, nothing for the court around.  The
-- court's light ground is flooded from the area's edge; what it does not
-- reach falls into pieces (the court's squares, the ball), and the ball is
-- the piece with the darkest pixel.
local ballMasks = {}
function Tilesets.ballMask(entry, gymSheet)
  local cached = ballMasks[entry.areaKey]
  if cached and cached.sheet == gymSheet then return cached.mask, cached.light end
  local W, H = 32, 64
  local per = math.floor(gymSheet:getWidth() / 8)
  local px = {}
  for n, t in ipairs(entry.area) do
    local ox, oy = ((n - 1) % 4) * 8, math.floor((n - 1) / 4) * 8
    local sx, sy = (t[1] % per) * 8, math.floor(t[1] / per) * 8
    for y = 0, 7 do
      for x = 0, 7 do
        px[(oy + y) * W + ox + x] = gymSheet:getPixel(sx + (t[2] and 7 - x or x), sy + (t[3] and 7 - y or y))
      end
    end
  end
  local light = 0
  for _, v in pairs(px) do if v > light then light = v end end
  local function flood(seed, test)
    local seen, stack = { [seed] = true }, { seed }
    while #stack > 0 do
      local p = table.remove(stack)
      local x, y = p % W, math.floor(p / W)
      for _, q in ipairs({ x > 0 and p - 1, x < W - 1 and p + 1, y > 0 and p - W, y < H - 1 and p + W }) do
        if q and not seen[q] and test(q) then seen[q] = true; stack[#stack + 1] = q end
      end
    end
    return seen
  end
  local outside = {}
  for p = 0, W * H - 1 do
    local x, y = p % W, math.floor(p / W)
    if (x == 0 or y == 0 or x == W - 1 or y == H - 1) and px[p] == light and not outside[p] then
      for q in pairs(flood(p, function(q) return px[q] == light end)) do outside[q] = true end
    end
  end
  local dark, at = light, nil
  for p = 0, W * H - 1 do
    if not outside[p] and px[p] < dark then dark, at = px[p], p end
  end
  local mask = at and flood(at, function(q) return not outside[q] end) or {}
  ballMasks[entry.areaKey] = { sheet = gymSheet, mask = mask, light = light }
  return mask, light
end

-- A ball tile (Tilesets.BALL) at dx, dy of `out`: the floor tile, then the
-- ball's pixels of this part of its area, written where the floor's flips
-- will show them.  Without the gym's sheet, the floor alone.
function Tilesets.pasteBall(out, dx, dy, source, entry, gymSheet)
  local per = math.floor(source:getWidth() / 8)
  local floor = entry.floor
  out:paste(source, dx, dy, (floor[1] % per) * 8, math.floor(floor[1] / per) * 8, 8, 8)
  if not gymSheet then return end
  local mask, light = Tilesets.ballMask(entry, gymSheet)
  -- `darker` shades darker: the sheet's four shades are light/3 apart.
  local step = entry.darker and (tonumber(entry.darker) or 1) * light / 3 or 0
  local t = entry.area[entry.pos]
  local gper = math.floor(gymSheet:getWidth() / 8)
  local sx, sy = (t[1] % gper) * 8, math.floor(t[1] / gper) * 8
  local ox, oy = ((entry.pos - 1) % 4) * 8, math.floor((entry.pos - 1) / 4) * 8
  for y = 0, 7 do
    for x = 0, 7 do
      if mask[(oy + y) * 32 + ox + x] then
        local r, g, b, a = gymSheet:getPixel(sx + (t[2] and 7 - x or x), sy + (t[3] and 7 - y or y))
        if step > 0 then
          r = math.max(0, r - step)
          g, b = g and math.max(0, g - step), b and math.max(0, b - step)
        end
        out:setPixel(dx + (floor[2] and 7 - x or x), dy + (floor[3] and 7 - y or y), r, g, b, a)
      end
    end
  end
end

-- The sheet's grey for each of a tile's four shades (0 the lightest).
Tilesets.SHADES = { 1, 2 / 3, 1 / 3, 0 }

-- A drawn tile (Tilesets.EXTRA_BLOCKS' `art` picks, HouseArt.lua) at dx,
-- dy of `out`: its `base` tile first (when it has one), then each pixel
-- the drawing gives a shade.
function Tilesets.pasteArt(out, dx, dy, source, entry)
  if entry.base then
    local per = math.floor(source:getWidth() / 8)
    out:paste(source, dx, dy, (entry.base % per) * 8, math.floor(entry.base / per) * 8, 8, 8)
  end
  for y = 0, 7 do
    local line = entry.art[y + 1] or ""
    for x = 0, 7 do
      local shade = HouseArt.shade(line:sub(x + 1, x + 1))
      if shade then
        local v = Tilesets.SHADES[shade + 1]
        out:setPixel(dx + x, dy + y, v, v, v, 1)
      end
    end
  end
end

function Tilesets.roofFor(roofs, group)
  return roofs and roofs.mapGroupRoofs and roofs.mapGroupRoofs[group] or nil
end

-- The (tileset, roof) pairs the maps use, so only those variants are baked.
function Tilesets.variantsUsed(maps, tilesets, roofs)
  local wanted = {}
  for _, def in pairs(maps) do
    if type(def) == "table" and def.tileset then
      local ts = tilesets[def.tileset]
      local roof = ts and ts.roofTiles and Tilesets.roofFor(roofs, def.group)
      if roof then
        wanted[def.tileset .. Tilesets.VARIANT_SEPARATOR .. roof] = { tileset = def.tileset, roof = roof }
      end
    end
  end
  return wanted
end

-- Maps that draw their own copy of their tileset: map id -> the copy's
-- name (its record is "<tileset>@<name>", baked with the group's roof if it
-- has one).  A copy numbers its tiles for its own blocks, so it has its own
-- 256 shaped tiles for the voxel mod (playtest, 2026-11-17: Ecruteak's
-- Burned Tower took Johto traditional past 256).
Tilesets.SPLITS = { ECRUTEAK_CITY = "ECRUTEAK" }

-- The record map `def` (a cache map, its tileset not retargeted) draws.
function Tilesets.recordFor(def, tilesets, roofs)
  local ts = tilesets and tilesets[def.tileset]
  local split = Tilesets.SPLITS[def.id]
  if split then return def.tileset .. Tilesets.VARIANT_SEPARATOR .. split end
  local roof = ts and ts.roofTiles and Tilesets.roofFor(roofs, def.group)
  return roof and (def.tileset .. Tilesets.VARIANT_SEPARATOR .. roof) or def.tileset
end

-- Blocks a map's scripts swap in (changeblock) that its own layout never
-- holds: map id -> { block, ... }; counted as drawn (usedBlocks).
-- Olivine's lighthouse lamp, lit at night (voxel/big.lua's `changed`).
-- The estate agent's reception desk on Goldenrod's Dept. Store 1F
-- (HouseAgentDesk.lua), drawn while she is there.
Tilesets.CHANGED_BLOCKS = { OLIVINE_CITY = { 0x92, 0x93 }, GOLDENROD_DEPT_STORE_1F = { 0x63, 0x64, 0x65 } }

-- The blocks the maps lay out, by the record they draw: record id ->
-- { [block number] = true } (the border block too).
function Tilesets.usedBlocks(maps, tilesets, roofs)
  local out = {}
  for _, def in pairs(maps or {}) do
    if type(def) == "table" and def.tileset then
      local id = Tilesets.recordFor(def, tilesets, roofs)
      local set = out[id] or {}
      out[id] = set
      for _, b in ipairs(def.blocks or {}) do set[b] = true end
      if def.borderBlock then set[def.borderBlock] = true end
      for _, b in ipairs(Tilesets.CHANGED_BLOCKS[def.id] or {}) do set[b] = true end
    end
  end
  return out
end

-- Points every map whose group has a roof at its baked variant, and every
-- map of Tilesets.SPLITS at its own copy.
function Tilesets.retarget(maps, tilesets, roofs)
  local changed = 0
  for _, def in pairs(maps) do
    if type(def) == "table" and def.tileset and not def.tileset:find(Tilesets.VARIANT_SEPARATOR, 1, true) then
      local roof = Tilesets.roofFor(roofs, def.group)
      local name = roof and (def.tileset .. Tilesets.VARIANT_SEPARATOR .. roof)
      local split = Tilesets.SPLITS[def.id]
      if split then name = def.tileset .. Tilesets.VARIANT_SEPARATOR .. split end
      if name and tilesets[name] then
        def.baseTileset = def.tileset
        def.tileset = name
        changed = changed + 1
      end
    end
  end
  return changed
end

-- Where the converted tilesets go in the cart's cache.  Under
-- assets/generated/ and data/generated/ like the extractor's own files, so
-- DataRouting rebases them the same way.
Tilesets.DATA = "cart_tilesets"
Tilesets.IMAGE_DIR = "assets/generated/cart/tilesets/"

-- Blocks the cart adds to a tileset, made of the tileset's own tiles: no new
-- tile and no new pixel, only arrangements the ROM never lays out.  Each
-- { id, tiles, coll }: `tiles` lists the 16 positions, left to right and
-- top to bottom, as { block, index } (the tile and its attributes at that
-- index, 1-16, of that ROM block); `coll` the 4 quadrants as { block,
-- quadrant }, "floor" (block $01's) or a collision code.  Ids are 0-based,
-- past the ROM's last block and in order (padBlocks fills the ids between).
local function rows(...)
  local out = {}
  for _, row in ipairs({ ... }) do
    for _, pick in ipairs(row) do out[#out + 1] = pick end
  end
  return out
end
-- One row of four tiles: row `r` (1-4) of `block`.
local function row(block, r)
  local base = (r - 1) * 4
  return { { block, base + 1 }, { block, base + 2 }, { block, base + 3 }, { block, base + 4 } }
end
Tilesets.blockRow, Tilesets.blockRows = row, rows

-- The door mat's tiles ($02's bottom half): 9 its left corner, 10 its
-- middle, 12 its right corner (mirrored); 13 / 14 / 16 the row under them.
-- Top to bottom a mat is: border, line, stripe, plain, plain, stripe, four
-- rows of checks, stripe, plain, plain, stripe, line, border.
local MAT = 0x02
-- A tile made of pixel rows of the tileset's own tiles: `rows` lists 8
-- { block, index, row } (row 0-7 of the tile at that index of that block);
-- the tile's attributes are those of `like`.
local function composed(like, lines) return { like[1], like[2], rows = lines } end
-- The rug's two inner tile rows for one column of the mat (`top`, `bottom`
-- its two tiles): the bottom tile's checks and stripe, then a plain field,
-- then a stripe and the top tile's checks, so the rug is one mat drawn
-- taller, not two stacked.
local function rugField(top, bottom)
  local function r(at, n) return { MAT, at, n } end
  local plain = r(bottom, 3)
  local upper = { r(bottom, 0), r(bottom, 1), r(bottom, 2), plain, plain, plain, plain, plain }
  local lower = { plain, plain, plain, plain, plain, r(bottom, 2), r(top, 6), r(top, 7) }
  return composed({ MAT, bottom }, upper), composed({ MAT, bottom }, lower)
end
-- One block of the rug, four tiles high: the mat's top row, the field's two,
-- the mat's bottom row.  `left` / `right`: the block holds that end.
local function rug(left, right)
  local cols = {}
  for c = 1, 4 do
    local top, bottom = 10, 14
    if c == 1 and left then top, bottom = 9, 13 elseif c == 4 and right then top, bottom = 12, 16 end
    local upper, lower = rugField(top, bottom)
    cols[c] = { { MAT, top }, upper, lower, { MAT, bottom } }
  end
  local out = {}
  for r = 1, 4 do
    for c = 1, 4 do out[#out + 1] = cols[c][r] end
  end
  return out
end
Tilesets.COMPOSED_BASE = 0x1000

-- The yard's tilled field's sixteen tiles (block $100, and the right half
-- of its west edge, $101): see EXTRA_BLOCKS.
Tilesets.EXTRA_BLOCKS_FIELD = (function()
  local top = composed({ 0x06, 1 }, { { 0x01, 1, 0 }, { 0x8f, 2, 1 }, { 0x8f, 2, 2 }, { 0x01, 1, 3 },
    { 0x8f, 2, 4 }, { 0x8f, 2, 5 }, { 0x01, 1, 6 }, { 0x8f, 2, 7 } })
  local bottom = composed({ 0x06, 1 }, { { 0x8f, 2, 0 }, { 0x01, 1, 1 }, { 0x8f, 2, 2 }, { 0x8f, 2, 3 },
    { 0x01, 1, 4 }, { 0x8f, 2, 5 }, { 0x8f, 2, 6 }, { 0x01, 1, 7 } })
  return { top, top, top, top, bottom, bottom, bottom, bottom,
    top, top, top, top, bottom, bottom, bottom, bottom }
end)()

-- The gym's Poke Ball (TILESET_GYM's block $40 over $41, drawn on the
-- court's plain tile, $38's) laid over another tileset's floor block, for
-- the battlefields whose gym has no ball of its own (GymFieldData.lua,
-- gpicart 2026-11-20: "all of them have to have one").  Each of the 16 tiles
-- is the floor's with the ball's pixels (those that differ from the plain
-- court's) pasted on, in the floor's palette, the way the gym's ball is the
-- court's colours.  No new art: the ball is the ROM's.
Tilesets.BALL = { tileset = "TILESET_GYM", top = 0x40, bottom = 0x41, plain = 0x38 }
-- The two blocks (ids `id` and `id` + 1, the ball's top and bottom) over
-- the floor block `floor` (or { floor, darker = n }), with the floor's
-- collision.  More pairs:
-- ballBlocks(floor, id, floor2, id2, ...), one list.
function Tilesets.ballBlocks(...)
  local args, out = { ... }, {}
  for k = 1, #args, 2 do
    local floor, id = args[k], args[k + 1]
    -- { block, darker = n }: the ball n shades darker, on a pale floor.
    local darker = type(floor) == "table" and floor.darker or nil
    if type(floor) == "table" then floor = floor[1] end
    for half, gymBlock in ipairs({ Tilesets.BALL.top, Tilesets.BALL.bottom }) do
      local tiles = {}
      for i = 1, 16 do tiles[i] = { floor, i, ball = { gymBlock, i }, darker = darker } end
      out[#out + 1] = { id = id + half - 1, tiles = tiles,
        coll = { { floor, 1 }, { floor, 2 }, { floor, 3 }, { floor, 4 } } }
    end
  end
  return out
end
local ballBlocks = Tilesets.ballBlocks

-- A block made of four quadrants of the tileset's own blocks: `quads` is
-- { { block, quadrant } x 4 } (top left, top right, bottom left, bottom
-- right; quadrants 1-4 the same way); each quadrant brings its collision
-- unless `coll` names one.
local QUADRANT_TILES = { { 1, 2, 5, 6 }, { 3, 4, 7, 8 }, { 9, 10, 13, 14 }, { 11, 12, 15, 16 } }
function Tilesets.quadBlock(id, quads, coll)
  local tiles, c = {}, {}
  for q = 1, 4 do
    local src = quads[q]
    for k = 1, 4 do tiles[QUADRANT_TILES[q][k]] = { src[1], QUADRANT_TILES[src[2]][k] } end
    c[q] = (coll and coll[q]) or { src[1], src[2] }
  end
  return { id = id, tiles = tiles, coll = c }
end

-- The garden pen's fence in the house's yard (garden-pen-plan.md,
-- GardenPen.lua), from $102 on (after the yard's field, $100 and $101):
-- the fence's own quadrants ($44 the west side, $49 the south side and its
-- corners, $46 the east side), the gate a cell of ground ($01's) in the
-- west side, the rest grass ($02's).
Tilesets.PEN_BLOCKS = (function()
  local V, G, D = { 0x44, 1 }, { 0x02, 1 }, { 0x01, 1 }
  local S = { 0x49, 3 }
  local Q = Tilesets.quadBlock
  return {
    Q(0x102, { V, G, D, G }),                                  -- (7, 4): the west side and the gate
    Q(0x103, { V, G, S, S }),                                  -- (7, 5): the west side, the south-west corner
    Q(0x104, { G, G, S, S }),                                  -- (8, 5) (9, 5): the south side
    Q(0x105, { { 0x46, 1 }, { 0x46, 2 }, S, S }),              -- (10, 5): the east side's corner
    Q(0x106, { G, { 0x45, 1 }, { 0x02, 3 }, { 0x02, 4 } }),    -- (6, 5): the pen's sign (the towns' wooden one, $45's)
  }
end)()

-- The garden pen's looks per level (garden-pen-plan.md, decision 3, the
-- mock approved at 09:09 UTC; GardenPen.dress): the eleven yard blocks that
-- hold the pen's cells, recomposed for PEN LVL 1 (grass all over, $02's), PEN
-- II (tall grass, $03's, with floor collision: decorative, no encounters;
-- the honey tree's cell kept grass, as tall grass is drawn over a
-- sprite's feet) and PEN LVL 3 (PEN LVL 2 with the small fountain, $35, in the
-- north-east corner, cells (19..20, 7..8)).  The fences, the gate and the
-- house's wall stay.  Ids from $107 on, eleven a level.
Tilesets.PEN_LEVEL_BLOCKS = { { 7, 4 }, { 8, 4 }, { 9, 4 }, { 7, 5 }, { 8, 5 }, { 9, 5 }, { 10, 5 },
  { 8, 3 }, { 9, 3 }, { 10, 3 }, { 10, 4 } }
Tilesets.PEN_LEVEL_FIRST = 0x107
function Tilesets.penLevelId(level, i)
  return Tilesets.PEN_LEVEL_FIRST + (level - 2) * #Tilesets.PEN_LEVEL_BLOCKS + (i - 1)
end
Tilesets.PEN_LEVELS = (function()
  local FIX = {
    ["14,8"] = { 0x44, 1 }, ["14,9"] = { 0x01, 1 }, ["14,10"] = { 0x44, 1 }, ["14,11"] = { 0x49, 3 },
    ["20,11"] = { 0x49, 3 }, ["21,11"] = { 0x49, 4 }, ["21,10"] = { 0x46, 2 }, ["21,8"] = { 0x46, 2 },
    ["21,9"] = { 0x46, 4 },
    ["16,6"] = { 0x41, 1 }, ["17,6"] = { 0x41, 2 }, ["18,6"] = { 0x41, 1 }, ["19,6"] = { 0x41, 2 },
    ["20,6"] = { 0x42, 1 }, ["21,6"] = { 0x42, 2 }, ["21,7"] = { 0x42, 4 },
  }
  for x = 15, 19 do FIX[x .. ",11"] = { 0x49, 3 } end
  local FOUNTAIN = { ["19,7"] = { 0x35, 1 }, ["20,7"] = { 0x35, 2 }, ["19,8"] = { 0x35, 3 }, ["20,8"] = { 0x35, 4 } }
  local TREE = "17,7"
  local function cell(level, x, y)
    local k = x .. "," .. y
    if level == 4 and FOUNTAIN[k] then return FOUNTAIN[k] end
    if FIX[k] then return FIX[k] end
    if level == 2 or k == TREE then return { 0x02, 1 } end
    return { 0x03, 1 }, "floor"
  end
  local out = {}
  for level = 2, 4 do
    for i, b in ipairs(Tilesets.PEN_LEVEL_BLOCKS) do
      local x, y = b[1] * 2, b[2] * 2
      local quads, coll = {}, {}
      for q, d in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
        quads[q], coll[q] = cell(level, x + d[1], y + d[2])
      end
      out[#out + 1] = Tilesets.quadBlock(Tilesets.penLevelId(level, i), quads, coll)
    end
  end
  return out
end)()

-- A block of the tileset's own tiles redrawn in another palette: every
-- tile of `block` whose palette is `from` in palette `to`, the collision
-- the block's.
function Tilesets.repaletted(id, block, from, to)
  local tiles = {}
  for i = 1, 16 do tiles[i] = { block, i, repalette = { from, to } } end
  return { id = id, tiles = tiles, coll = { { block, 1 }, { block, 2 }, { block, 3 }, { block, 4 } } }
end

-- The reception desk's top arm (HouseAgentDesk.lua), its top tile row:
-- the counter's bottom edge ($0e's top tiles) under the dark and grey edge
-- the corner beside it starts with, so the edge runs on from the bar to
-- the wall.  In the counter's palette ($0e's); in 3D a counter's box
-- (voxel/mart.lua's gleaming_desk_arm).
Tilesets.DESK_ARM = {
  { art = { "33333333", "11111111", "00000000", "00000000", "00000000", "00000000", "11111111", "33333333" },
    base = { 0x0e, 1 }, voxel = "gleaming_desk_arm" },
  { art = { "33333333", "11111113", "00000013", "00000013", "00000013", "00000013", "11111113", "33333333" },
    base = { 0x0e, 1 }, voxel = "gleaming_desk_arm" },
}
-- The bottom arm's end against the wall: Polished 3.3.0's counters have a
-- dark line along their back edge ($2e's third column), and no ROM tile has
-- both that line and the end's edge.
Tilesets.DESK_ARM_END = { base = { 0x0e, 1 }, voxel = "gleaming_desk_arm",
  art = { "33333333", "00000013", "00000013", "00000013", "00000013", "00000013", "00000013", "11111113" } }

Tilesets.EXTRA_BLOCKS = {
  -- The battlefields' balls (Tilesets.BALL), each pair right after the
  -- ROM's last block: Morty's, Chuck's and Brock's sprout tower floor;
  -- Jasmine's floor and Lance's carpet; Misty's pool side; Surge's and
  -- Sabrina's floors; Erika's and Blue's; Janine's; Blaine's cave; the
  -- shrine's stone path on Fire and Lightning Island's roofs; Mt. Silver's
  -- summit floor.
  TILESET_SPROUT_TOWER = ballBlocks(0x09, 0x95),
  TILESET_CHAMPIONS_ROOM = ballBlocks(0x10, 0x43, 0x31, 0x45),
  TILESET_PORT = ballBlocks(0x04, 0x62),
  TILESET_GAME_CORNER = ballBlocks(0x27, 0x4e, { 0x3d, darker = 1 }, 0x50),
  TILESET_MAGNET_TRAIN = ballBlocks(0x19, 0x73, 0x30, 0x75),
  TILESET_UNDERGROUND = ballBlocks({ 0x23, darker = 2 }, 0x6a),
  TILESET_CAVE = ballBlocks(0x02, 0xfc, 0x09, 0xfe),
  TILESET_SHAMOUTI_ISLAND = ballBlocks(0x06, 0xdb),
  -- Rudy's lagoon (orange/Gyms.lua): the walkway ($2d), the statues ($1d,
  -- $1e) and the door ($1c) with their floor (palette 6) in palette 5, so
  -- the walkway does not melt into the water.
  TILESET_GYM = {
    Tilesets.repaletted(0x54, 0x2d, 6, 5), Tilesets.repaletted(0x55, 0x1d, 6, 5),
    Tilesets.repaletted(0x56, 0x1e, 6, 5), Tilesets.repaletted(0x57, 0x1c, 6, 5),
  },
  -- The PokeCom Center's tables (pokecom-tables-plan.md, gpicart 2026-11-18).
  --   $100-$103 the big palms ($14, and $16 for the right end) against the
  --            back wall: the wall's foot ($0d's top) over the palms'
  --            leaves (their top half), then their pots over plain floor.
  --   $104-$106 one wide rug under the tables: the door mat's border and
  --            checks, its middle tiles repeated, drawn four tiles high
  --            with a plain field (rows of the mat's own tiles), on FLOOR.
  TILESET_POKECOM_CENTER = {
    { id = 0x100, tiles = rows(row(0x0d, 1), row(0x0d, 2), row(0x14, 1), row(0x14, 2)),
      coll = { { 0x0d, 1 }, { 0x0d, 2 }, { 0x14, 1 }, { 0x14, 2 } } },
    { id = 0x101, tiles = rows(row(0x14, 3), row(0x14, 4), row(0x01, 3), row(0x01, 4)),
      coll = { { 0x14, 3 }, { 0x14, 4 }, "floor", "floor" } },
    { id = 0x102, tiles = rows(row(0x0d, 1), row(0x0d, 2), row(0x16, 1), row(0x16, 2)),
      coll = { { 0x0d, 1 }, { 0x0d, 2 }, { 0x16, 1 }, { 0x16, 2 } } },
    { id = 0x103, tiles = rows(row(0x16, 3), row(0x16, 4), row(0x01, 3), row(0x01, 4)),
      coll = { { 0x16, 3 }, { 0x16, 4 }, "floor", "floor" } },
    { id = 0x104, tiles = rug(true, false), coll = { "floor", "floor", "floor", "floor" } },
    { id = 0x105, tiles = rug(false, false), coll = { "floor", "floor", "floor", "floor" } },
    { id = 0x106, tiles = rug(false, true), coll = { "floor", "floor", "floor", "floor" } },
  },
  -- The estate agent's reception desk (HouseAgentDesk.lua, gpicart
  -- 2026-11-26: "a reception, and she serves from behind it", "from the
  -- side: she faces left and the desk is on that side", "against the
  -- wall"): a U of the store's own counter on its side, the bar along her
  -- west and an arm above and below, its open side against the store's
  -- east wall.  Since the advisor (docs/dev/house-advisor-plan.md) it is a
  -- cell longer, two people behind it.  The service counter's pieces ($10
  -- the top left corner and the bar going down, $0e the bar's right end,
  -- $2e the bottom left corner) on the plain floor ($04), and the top arm's
  -- top, drawn (Tilesets.DESK_ARM: gpicart 2026-12-07, the service
  -- counter's piece there began with no edge and read as apart from the
  -- bar).
  --   $63  the bar going down, the two cells behind it plain floor;
  --   $64  the bottom corner and the bottom arm (its end drawn,
  --        Tilesets.DESK_ARM_END) over plain floor;
  --   $65  plain floor over the top corner and the top arm.
  TILESET_MART = {
    { id = 0x63, tiles = {
        { 0x10, 9 }, { 0x10, 10 }, { 0x04, 3 }, { 0x04, 4 },
        { 0x10, 13 }, { 0x10, 14 }, { 0x04, 7 }, { 0x04, 8 },
        { 0x10, 9 }, { 0x10, 10 }, { 0x04, 11 }, { 0x04, 12 },
        { 0x10, 13 }, { 0x10, 14 }, { 0x04, 15 }, { 0x04, 16 },
      }, coll = { { 0x10, 3 }, { 0x04, 2 }, { 0x10, 3 }, { 0x04, 4 } } },
    { id = 0x64, tiles = {
        { 0x2e, 9 }, { 0x2e, 10 }, { 0x2e, 11 }, Tilesets.DESK_ARM_END,
        { 0x2e, 13 }, { 0x2e, 14 }, { 0x0e, 5 }, { 0x0e, 6 },
        { 0x04, 9 }, { 0x04, 10 }, { 0x04, 11 }, { 0x04, 12 },
        { 0x04, 13 }, { 0x04, 14 }, { 0x04, 15 }, { 0x04, 16 },
      }, coll = { { 0x2e, 3 }, { 0x0e, 1 }, { 0x04, 3 }, { 0x04, 4 } } },
    { id = 0x65, tiles = {
        { 0x04, 1 }, { 0x04, 2 }, { 0x04, 3 }, { 0x04, 4 },
        { 0x04, 5 }, { 0x04, 6 }, { 0x04, 7 }, { 0x04, 8 },
        { 0x10, 1 }, { 0x10, 2 }, Tilesets.DESK_ARM[1], Tilesets.DESK_ARM[2],
        { 0x10, 5 }, { 0x10, 6 }, { 0x0e, 5 }, { 0x0e, 6 },
      }, coll = { { 0x04, 1 }, { 0x04, 2 }, { 0x10, 1 }, { 0x0e, 1 } } },
  },
  -- The yard's tilled field (house-yard-plan.md, gpicart 2026-11-18: "tipo
  -- tiles de harvest moon"): the town's ground ($01, tile $04) and its
  -- darker ground ($8f, tile $16) in the bridge planks' brown ($06), drawn
  -- as furrows, a light ridge between two dark rows, so every 16-pixel cell
  -- reads as one tilled square (gpicart 2026-11-19: the trees spaced
  -- evenly, so the field starts on an odd cell, $101).
  TILESET_JOHTO_TRADITIONAL = {
    { id = 0x100, tiles = Tilesets.EXTRA_BLOCKS_FIELD,
      coll = { "floor", "floor", "floor", "floor" } },
    -- The field's west edge: grass ($02) in the left cell, the field in
    -- the right one, so the field can start on an odd cell.
    { id = 0x101, tiles = (function()
        local field = Tilesets.EXTRA_BLOCKS_FIELD
        local out = {}
        for r = 1, 4 do
          out[#out + 1] = { 0x02, (r - 1) * 4 + 1 }
          out[#out + 1] = { 0x02, (r - 1) * 4 + 2 }
          out[#out + 1] = field[(r - 1) * 4 + 3]
          out[#out + 1] = field[(r - 1) * 4 + 4]
        end
        return out
      end)(),
      coll = { "floor", "floor", "floor", "floor" } },
    Tilesets.PEN_BLOCKS[1], Tilesets.PEN_BLOCKS[2], Tilesets.PEN_BLOCKS[3], Tilesets.PEN_BLOCKS[4],
    Tilesets.PEN_BLOCKS[5],
  },
  -- The house (TILESET_JOHTO_HOUSE):
  --   $9d  the back door (house-yard-plan.md, PR 1): the bare north wall
  --        ($04) with a wooden door in its left cell and a small mat in
  --        front of it (the door mat's corners, $08's).  The door is the
  --        wardrobe's plain panel ($3d's left half, tiles $04 $05 / $3a
  --        $3b): playtest (2026-11-25), the doorway was block $00's black
  --        tile, a black hole in the wall in 3D.  The doorway is a door
  --        (COLL_DOOR, a number: not a ROM block's quadrant).
  --   The wall furniture (docs/dev/furniture-plan.md, PR 2): pieces the ROM
  --   only draws beside another, set on the right half of a plain wall
  --   block ($04) as the ROM's own radio ($39), fridge ($38) and bookcase
  --   ($3b) are.
  --   $9e  the TV ($2f's right half)
  --   $9f  the dresser ($2d's left half)
  --   $a0  the stove ($34's left half)
  --   $a1-$a3  the Pikachu, Clefairy and blue pictures ($6d-$6f's left
  --            halves, beside the stairs there), on the wall's two rows
  --   $a4 $a5  playtest (2026-11-23): the Town Map poster ($6c) and the
  --            last poster ($9c) the same way.  The ROM's poster blocks
  --            hold the bedroom's window in their right half; the room
  --            paints these (and $a1-$a3) for the posters instead
  --            (HouseDecor.POSTER_BLOCKS).
  --   $a6-$c1  the one-column pieces' swapped copies (HouseBlocks.lua).
  --   $c2 $c3  the Day Care basement's crib against the north wall, over
  --            two blocks (HouseBasementDecor.lua).
  --   $c4-$c6  the champion's photo and the trophy case, drawn by the cart
  --            (HouseArt.lua).
  --   $c7 $c8  the trophy case against the north wall (HouseBlocks.CASE_WALL).
  --   $c9-$f2  two tall wall pieces in one slot (HouseBlocks.PAIR_LIST).
  TILESET_JOHTO_HOUSE = (function()
    local WALL = 0x04
    -- The block's left half the plain wall's, its right half `cols` (two
    -- columns of `from`) on the rows `rowsOf` lists (others the wall's).
    local function half(from, c1, onRows)
      local out = {}
      for r = 1, 4 do
        local base = (r - 1) * 4
        out[#out + 1] = { WALL, base + 1 }
        out[#out + 1] = { WALL, base + 2 }
        if onRows[r] then
          out[#out + 1] = { from, base + c1 }
          out[#out + 1] = { from, base + c1 + 1 }
        else
          out[#out + 1] = { WALL, base + 3 }
          out[#out + 1] = { WALL, base + 4 }
        end
      end
      return out
    end
    local ALL, TOP = { true, true, true, true }, { true, true, false, false }
    local function picture(id, from)
      return { id = id, tiles = half(from, 1, TOP), coll = { { WALL, 1 }, { WALL, 2 }, "floor", "floor" } }
    end
    -- The back door's tiles (playtest 2026-11-30): the wardrobe's panel
    -- ($3d's), copied as the cart's own named tiles ("door:<row>:<col>",
    -- nothing drawn over them, shaped by the cart's prop: "model", so
    -- they come under 255), so its 3D model (voxel/props.lua) knows
    -- the door by its own tiles and not by the plain wall on its left: a
    -- picture hung there (the champion's photo, a poster) left the door a
    -- tall plain box.
    local BLANK = { "........", "........", "........", "........", "........", "........", "........", "........" }
    local function door(at, r, c)
      return { art = BLANK, base = { 0x3d, at }, voxel = "model", name = ("door:%d:%d"):format(r, c) }
    end
    local list = {
      { id = 0x9d, tiles = rows(
          { door(5, 1, 1), door(6, 1, 2), { 0x04, 3 }, { 0x04, 4 } },
          { door(9, 2, 1), door(10, 2, 2), { 0x04, 7 }, { 0x04, 8 } },
          { { 0x08, 9 }, { 0x08, 12 }, { 0x04, 11 }, { 0x04, 12 } },
          { { 0x08, 13 }, { 0x08, 16 }, { 0x04, 15 }, { 0x04, 16 } }),
        coll = { 0x71, { 0x04, 2 }, "floor", "floor" } },
      { id = 0x9e, tiles = half(0x2f, 3, ALL), coll = { { WALL, 1 }, { 0x2f, 2 }, "floor", { 0x2f, 4 } } },
      { id = 0x9f, tiles = half(0x2d, 1, ALL), coll = { { WALL, 1 }, { 0x2d, 1 }, "floor", { 0x2d, 3 } } },
      -- (The stove's foot takes a wall's collision.)
      { id = 0xa0, tiles = half(0x34, 1, ALL), coll = { { WALL, 1 }, { 0x34, 1 }, "floor", { WALL, 1 } } },
      picture(0xa1, 0x6d),
      picture(0xa2, 0x6e),
      picture(0xa3, 0x6f),
      picture(0xa4, 0x6c),
      picture(0xa5, 0x9c),
    }
    -- $a6 and up (playtest, 2026-11-25): the pieces drawn in one column or
    -- one cell of their block, copied with the block's halves swapped, so
    -- a piece goes on the cell chosen (HouseBlocks.lua).
    for _, b in ipairs(HouseBlocks.extraBlocks()) do list[#list + 1] = b end
    -- $c2 $c3 (playtest, gpicart, 2026-11-26): the Day Care basement's
    -- crib (the pink bed, $77's left column) one cell up, its head against
    -- the north wall: the bed straddles two blocks.  $c2 is the wall block
    -- ($04) with the bed's top cell in its bottom-right cell, $c3 the
    -- floor ($01) with the bed's bottom cell in its top-right one
    -- (HouseBasementDecor.BLOCKS).
    local BED, FLOOR = 0x77, 0x01
    list[#list + 1] = { id = 0xc2, tiles = rows(
        { { WALL, 1 }, { WALL, 2 }, { WALL, 3 }, { WALL, 4 } },
        { { WALL, 5 }, { WALL, 6 }, { WALL, 7 }, { WALL, 8 } },
        { { WALL, 9 }, { WALL, 10 }, { BED, 1 }, { BED, 2 } },
        { { WALL, 13 }, { WALL, 14 }, { BED, 5 }, { BED, 6 } }),
      coll = { { WALL, 1 }, { WALL, 2 }, { WALL, 3 }, { BED, 1 } } }
    list[#list + 1] = { id = 0xc3, tiles = rows(
        { { FLOOR, 1 }, { FLOOR, 2 }, { BED, 9 }, { BED, 10 } },
        { { FLOOR, 5 }, { FLOOR, 6 }, { BED, 13 }, { BED, 14 } },
        { { FLOOR, 9 }, { FLOOR, 10 }, { FLOOR, 11 }, { FLOOR, 12 } },
        { { FLOOR, 13 }, { FLOOR, 14 }, { FLOOR, 15 }, { FLOOR, 16 } }),
      coll = { { FLOOR, 1 }, { BED, 3 }, { FLOOR, 3 }, { FLOOR, 4 } } }
    -- $c4-$c6 (docs/dev/house-life-plan.md, PR 6): the cart's drawn
    -- pieces (HouseArt.lua).  $c4 the champion's photo across the wall's
    -- row, on the plain wall's tiles; $c5 the trophy case in the left
    -- column, solid there as the palm is ($02's left quadrants), the floor
    -- in the right one; $c6 its copy in the right column (HouseBlocks.LATE).
    local P = HouseArt.PALETTE
    local photo = {}
    for r = 1, 4 do
      for c = 1, 4 do
        local at = (r - 1) * 4 + c
        if r <= 2 then
          photo[at] = { art = HouseArt.tile(HouseArt.PHOTO, c - 1, r - 1), palette = P[HouseArt.PHOTO_PALETTE],
            base = { WALL, at }, voxel = HouseArt.VOXEL.photo, name = ("photo:%d:%d"):format(r, c) }
        else
          photo[at] = { WALL, at }
        end
      end
    end
    list[#list + 1] = { id = HouseBlocks.PHOTO, tiles = photo,
      coll = { { WALL, 1 }, { WALL, 2 }, "floor", "floor" } }
    local case = {}
    for r = 1, 4 do
      for c = 1, 4 do
        local at = (r - 1) * 4 + c
        if c <= 2 then
          case[at] = { art = HouseArt.tile(HouseArt.CASE, c - 1, r - 1), palette = P[HouseArt.CASE_PALETTES[r]],
            voxel = HouseArt.VOXEL.case, name = ("case:%d:%d"):format(r, c) }
        else
          case[at] = { FLOOR, at }
        end
      end
    end
    list[#list + 1] = { id = HouseBlocks.CASE, tiles = case,
      coll = { { 0x02, 1 }, "floor", { 0x02, 3 }, "floor" } }
    -- $c7 (playtest 2026-11-30): the same case against the north wall,
    -- its top over the wall's row, the plain wall's right half beside it
    -- (the wall pieces' way, $9e-$a0): solid on its foot as they are.
    local caseWall = {}
    for at = 1, 16 do
      local c = (at - 1) % 4 + 1
      caseWall[at] = c <= 2 and case[at] or { WALL, at }
    end
    -- (Added in their ids' order: a block goes in only after the one
    -- before it.)
    local late = { { id = HouseBlocks.CASE_WALL, tiles = caseWall,
      coll = { { WALL, 1 }, { WALL, 2 }, { 0x02, 3 }, "floor" } } }
    for _, c in ipairs(HouseBlocks.LATE) do late[#late + 1] = HouseBlocks.copyRow(c) end
    table.sort(late, function(a, b) return a.id < b.id end)
    for _, b in ipairs(late) do list[#list + 1] = b end
    -- $c9 and up (playtest 2026-12-07): two tall wall pieces in one slot,
    -- one on each column (HouseBlocks.PAIR_LIST).
    for _, b in ipairs(HouseBlocks.pairRows()) do list[#list + 1] = b end
    return list
  end)(),
}
-- PEN III's fountain (gpicart 2026-11-27, the mock he chose): the cart's
-- stone fountain (HouseArt.FOUNTAIN) drawn over the four cells the rock
-- spring held, (19..20, 7..8); its tiles are named "fountain:<row>:<col>"
-- for its 3D model (voxel/props.lua).  The yard draws the pen's blocks only
-- once GardenPen.dress swaps them in, so they are counted as drawn
-- (CHANGED_BLOCKS, under New Bark: the yard is made from the town and
-- shares its record), or their shaped tiles would fall past 255.
Tilesets.FOUNTAIN_CELL = { 19, 7 }
do
  local fx, fy = Tilesets.FOUNTAIN_CELL[1] * 2, Tilesets.FOUNTAIN_CELL[2] * 2
  local changed = {}
  for i, b in ipairs(Tilesets.PEN_LEVEL_BLOCKS) do
    local id = Tilesets.penLevelId(4, i)
    local block
    for _, x in ipairs(Tilesets.PEN_LEVELS) do if x.id == id then block = x end end
    local drawn = false
    for ty = 0, 3 do
      for tx = 0, 3 do
        local px, py = b[1] * 4 + tx - fx, b[2] * 4 + ty - fy
        if px >= 0 and px < 4 and py >= 0 and py < 4 then
          block.tiles[ty * 4 + tx + 1] = { art = HouseArt.tile(HouseArt.FOUNTAIN, px, py),
            palette = HouseArt.FOUNTAIN_PALETTE, voxel = HouseArt.VOXEL.fountain,
            name = ("fountain:%d:%d"):format(py + 1, px + 1) }
          drawn = true
        end
      end
    end
    if drawn then changed[#changed + 1] = id end
  end
  Tilesets.CHANGED_BLOCKS.NEW_BARK_TOWN = changed
end

-- The pen's looks per level, after its sign ($107 on).
for _, b in ipairs(Tilesets.PEN_LEVELS) do
  local list = Tilesets.EXTRA_BLOCKS.TILESET_JOHTO_TRADITIONAL
  list[#list + 1] = b
end

-- The yard fence's two south corners: Polished 3.3.0 dropped them ($48 and
-- $4a are stone paving since).  A side of the fence over its south side.
Tilesets.FENCE_CORNERS = {
  Tilesets.quadBlock(0x128, { { 0x44, 1 }, { 0x01, 1 }, { 0x49, 3 }, { 0x49, 3 } }),
  Tilesets.quadBlock(0x129, { { 0x01, 1 }, { 0x46, 2 }, { 0x49, 3 }, { 0x49, 3 } }),
}
for _, b in ipairs(Tilesets.FENCE_CORNERS) do
  local list = Tilesets.EXTRA_BLOCKS.TILESET_JOHTO_TRADITIONAL
  list[#list + 1] = b
end

-- The sheet index of a composed tile (Tilesets.COMPOSED_BASE and up) in
-- `def.composed` (index -> { { sheet index, row } x 8 }), added once.
local function composedIndex(def, lines)
  def.composed = def.composed or {}
  local out, key = {}, {}
  for i, r in ipairs(lines) do
    local block, at = def.blocks[r[1] + 1] or {}, (def.attributes[r[1] + 1] or {})
    out[i] = { Tilesets.sheetIndex(block[r[2]] or 0, at[r[2]] or 0), r[3] }
    key[i] = out[i][1] .. ":" .. out[i][2]
  end
  key = table.concat(key, ",")
  for index, known in pairs(def.composed) do
    if known.key == key then return index end
  end
  local index = Tilesets.COMPOSED_BASE
  while def.composed[index] do index = index + 1 end
  out.key = key
  def.composed[index] = out
  return index
end

-- One tile of a block, as { sheet index, x flip, y flip }.
local function tileOf(def, block, at)
  local b, a = def.blocks[block + 1] or {}, def.attributes[block + 1] or {}
  local attr = a[at] or 0
  return { Tilesets.sheetIndex(b[at] or 0, attr), bit(attr, XFLIP), bit(attr, YFLIP) }
end

-- The composed tile of a ball pick (Tilesets.BALL), added once, or nil when
-- the gym's tile there is the plain court's (nothing of the ball on it).
local function ballIndex(def, gym, pick)
  if type(gym) ~= "table" or not gym.blocks then return nil end
  local ball = tileOf(gym, pick.ball[1], pick.ball[2])
  local plain = tileOf(gym, Tilesets.BALL.plain, pick.ball[2])
  if ball[1] == plain[1] and ball[2] == plain[2] and ball[3] == plain[3] then return nil end
  local floor = tileOf(def, pick[1], pick[2])
  -- The ball's whole area (the two gym blocks, 4 by 8 tiles), so the
  -- build can tell the ball from the court around it.
  local area, keys = {}, {}
  for half, block in ipairs({ Tilesets.BALL.top, Tilesets.BALL.bottom }) do
    for at = 1, 16 do
      local t = tileOf(gym, block, at)
      area[(half - 1) * 16 + at] = t
      keys[#keys + 1] = ("%d%s%s"):format(t[1], t[2] and "x" or "", t[3] and "y" or "")
    end
  end
  local pos = (pick.ball[1] == Tilesets.BALL.top and 0 or 16) + pick.ball[2]
  local entry = { image = gym.image, floor = floor, area = area, pos = pos, ball = true, darker = pick.darker }
  entry.areaKey = table.concat(keys, ",")
  entry.key = ("ball:%d,%s,%s:%d:%s:%s"):format(floor[1], tostring(floor[2]), tostring(floor[3]), pos,
    tostring(pick.darker), entry.areaKey)
  def.composed = def.composed or {}
  for index, known in pairs(def.composed) do
    if known.key == entry.key then return index end
  end
  local index = Tilesets.COMPOSED_BASE
  while def.composed[index] do index = index + 1 end
  def.composed[index] = entry
  return index
end

-- The composed tile of a drawn pick ({ art = 8 strings, palette, base =
-- { block, index } or nil }), added once.
local function artIndex(def, pick)
  local base
  if pick.base then
    local b, a = def.blocks[pick.base[1] + 1] or {}, def.attributes[pick.base[1] + 1] or {}
    base = Tilesets.sheetIndex(b[pick.base[2]] or 0, a[pick.base[2]] or 0)
  end
  local key = "art:" .. table.concat(pick.art, "/") .. ":" .. tostring(base) .. ":" .. tostring(pick.voxel) .. ":"
    .. tostring(pick.name)
  def.composed = def.composed or {}
  for index, known in pairs(def.composed) do
    if known.key == key then return index end
  end
  local index = Tilesets.COMPOSED_BASE
  while def.composed[index] do index = index + 1 end
  def.composed[index] = { art = pick.art, base = base, key = key, voxel = pick.voxel, name = pick.name,
    anim = pick.anim }
  return index
end

-- The tile and attributes of one pick of an added block.
local function pickTile(def, source, pick)
  if pick.art then
    -- (No palette of its own: its base tile's, as that tile is drawn.)
    local palette = pick.palette
    if palette == nil and pick.base then
      palette = ((def.attributes[pick.base[1] + 1] or {})[pick.base[2]] or 0) % 8
    end
    return artIndex(def, pick), palette or 0
  end
  local attr = (def.attributes[pick[1] + 1] or {})[pick[2]] or 0
  local own = (def.blocks[pick[1] + 1] or {})[pick[2]] or 0
  -- A composed tile: its index as the tile, the bank bit off.  A ball
  -- pick is the floor's own tile where the gym's is the plain court.
  local index
  if pick.ball then
    index = ballIndex(def, source[Tilesets.BALL.tileset], pick)
  elseif pick.rows then
    index = composedIndex(def, pick.rows)
  end
  -- { block, index, repalette = { from, to } }: that tile, when drawn in
  -- palette `from` (0-7), in palette `to` instead, its flips and bank kept.
  if pick.repalette and attr % 8 == pick.repalette[1] then attr = attr - attr % 8 + pick.repalette[2] end
  if not index then return own, attr end
  if bit(attr, BANK_BIT) then attr = attr - BANK_BIT end
  return index, attr
end

-- Copies of the tileset's first block up to the id `upTo`: no map lays them
-- out.  So the cart's ids can start at a round number past the ROM's last
-- block and keep it when a new Polished version adds blocks.
local function padBlocks(def, upTo)
  for id = #def.blocks, upTo - 1 do
    def.blocks[id + 1] = def.blocks[1]
    def.attributes[id + 1] = def.attributes[1]
    def.collision[id + 1] = def.collision[1]
  end
end

-- The added blocks into the source tilesets (once: a block already there
-- is left alone).  Returns how many went in.
function Tilesets.addBlocks(source)
  local added = 0
  for tilesetId, list in pairs(Tilesets.EXTRA_BLOCKS) do
    local def = source and source[tilesetId]
    if type(def) == "table" and def.blocks then
      def.attributes = def.attributes or {}
      local floor = (def.collision[0x01 + 1] or {})[1] or 0
      for _, spec in ipairs(list) do
        if not def.blocks[spec.id + 1] then
          padBlocks(def, spec.id)
          local tiles, attrs, coll = {}, {}, {}
          for i, pick in ipairs(spec.tiles) do
            tiles[i], attrs[i] = pickTile(def, source, pick)
          end
          for i, q in ipairs(spec.coll) do
            if type(q) == "number" then
              coll[i] = q
            else
              coll[i] = q == "floor" and floor or (def.collision[q[1] + 1] or {})[q[2]] or floor
            end
          end
          def.blocks[spec.id + 1], def.attributes[spec.id + 1], def.collision[spec.id + 1] = tiles, attrs, coll
          added = added + 1
        end
      end
    end
  end
  return added
end

-- Polished tiles the cart draws over wherever a block of their tileset
-- holds them (not one block: every block): tileset id -> { [source sheet
-- index] = an `art` pick (pickTile's), with `anim` = { an 8-string tile
-- per timer value 0-7 } when it moves }.
-- Playtest (2026-12-02): Cerulean's and Celadon's fountain (TownArt.lua).
Tilesets.REDRAWN = { TILESET_KANTO = (function()
  local out = {}
  for r, tiles in ipairs(TownArt.KANTO_FOUNTAIN_TILES) do
    for c, index in ipairs(tiles) do
      local anim = {}
      for t = 0, 7 do anim[t + 1] = HouseArt.tile(TownArt.KANTO_FOUNTAIN[TownArt.frame(t)], c - 1, r - 1) end
      out[index] = { art = anim[1], anim = anim, palette = TownArt.KANTO_FOUNTAIN_PALETTE,
        voxel = "model", name = ("kfountain:%d:%d"):format(r, c) }
    end
  end
  return out
end)() }

-- Draws Tilesets.REDRAWN over the source tilesets' blocks (once: a redrawn
-- tile is a composed index, which no pick names).  Returns how many tiles
-- were redrawn.
function Tilesets.redraw(source)
  local n = 0
  for tilesetId, picks in pairs(Tilesets.REDRAWN) do
    local def = source and source[tilesetId]
    if type(def) == "table" and def.blocks then
      def.attributes = def.attributes or {}
      for b, block in ipairs(def.blocks) do
        local attrs = def.attributes[b] or {}
        def.attributes[b] = attrs
        for i = 1, 16 do
          local pick = picks[Tilesets.sheetIndex(block[i] or 0, attrs[i] or 0)]
          if pick then
            block[i], attrs[i] = pickTile(def, source, pick)
            n = n + 1
          end
        end
      end
    end
  end
  return n
end

-- A drawn tile's animation strip (TileAnims.buildStrip's form: 8 by 64,
-- one 8 by 8 row per timer value, in the sheet's greys).
function Tilesets.artStrip(entry, newImageData)
  local out = newImageData(8, 64)
  for p = 1, 8 do
    local art = entry.anim[p] or entry.art
    for y = 0, 7 do
      local line = art[y + 1] or ""
      for x = 0, 7 do
        local v = Tilesets.SHADES[(HouseArt.shade(line:sub(x + 1, x + 1)) or 0) + 1]
        out:setPixel(x, (p - 1) * 8 + y, v, v, v, 1)
      end
    end
  end
  return out
end

-- Converts every tileset and the roof variants the maps use, writing the
-- sheets and the table into the cart's cache.  Convert.lua runs it once per
-- cache.  `shapedFor(tilesetId)` (optional) gives a tileset's set of shaped
-- source tiles (compat/VoxelShapes.lua).  Returns the table and how many
-- sheets were written.
function Tilesets.convertAll(cache, encodeLua, shapedFor)
  local source = cache:data("tilesets")
  local roofs = cache:data("roofs")
  local maps = cache:data("maps")
  local out, converted = {}, 0
  local images, written = {}, {}
  Tilesets.addBlocks(source)
  Tilesets.redraw(source)
  local used = Tilesets.usedBlocks(maps, source, roofs)
  local function sheet(path)
    -- Paths in the cache point at a game cache ("assets/generated/...");
    -- the files are in the cart's, under the same relative path.
    if not images[path] then images[path] = love.image.newImageData(cache:assetPath(path)) end
    return images[path]
  end
  local function convert(def, roofName, split)
    local suffix = split or roofName
    local id = suffix and (def.id .. Tilesets.VARIANT_SEPARATOR .. suffix) or def.id
    local plan = Tilesets.plan(def, shapedFor and shapedFor(def.id) or nil, used[id] or {})
    if plan.overShaped then
      Log.say("%s stays flat in 3D: %d tiles have a shape, the voxel mod takes %d", id, plan.overShaped,
        Tilesets.MAX_SHAPED)
    end
    local base = def.id:lower():gsub("^tileset_", "")
      .. (suffix and (Tilesets.VARIANT_SEPARATOR .. suffix:lower()) or "")
    local image = Tilesets.IMAGE_DIR .. base .. ".png"
    local result = Tilesets.definition(def, plan, image, roofName, split)
    local layers = Tilesets.animate(result, def, plan)
    -- The drawn tiles that move (Tilesets.REDRAWN), as cart layers.
    local artStrips = {}
    for n, src in ipairs(plan.sources) do
      local entry = plan.composed and plan.composed[src]
      if entry and entry.art and entry.anim then
        local path = TileAnims.sheetPath(Tilesets.IMAGE_DIR, "art|" .. entry.key)
        result.cartAnim = result.cartAnim or {}
        result.cartAnim[#result.cartAnim + 1] = { tile = n - 1, sheet = path, frames = 8 }
        artStrips[path] = entry
      end
    end
    local roofSpec = roofName and roofs.roofs and roofs.roofs[roofName]
    local roofImage = roofSpec and sheet(roofSpec.image)
    local pixels = Tilesets.build(result, plan, sheet(def.image), roofImage, love.image.newImageData, sheet)
    cache:write(image, pixels:encode("png"):getString())
    for path, entry in pairs(artStrips) do
      if not written[path] then
        written[path] = true
        cache:write(path, Tilesets.artStrip(entry, love.image.newImageData):encode("png"):getString())
      end
    end
    for _, layer in ipairs(layers or {}) do
      if not written[layer.sheet] then
        written[layer.sheet] = true
        local per = result.tilesPerRow
        local own = { image = pixels, x = (layer.tile % per) * 8, y = math.floor(layer.tile / per) * 8 }
        local frames = layer.entry.strip and sheet(layer.entry.strip)
        local strip = TileAnims.buildStrip(layer.entry, layer.attrs, frames, love.image.newImageData, own)
        cache:write(layer.sheet, strip:encode("png"):getString())
      end
    end
    out[result.id] = result
    converted = converted + 1
  end
  for _, def in pairs(source) do
    if type(def) == "table" and def.blocks then convert(def) end
  end
  for _, pair in pairs(Tilesets.variantsUsed(maps, source, roofs)) do
    convert(source[pair.tileset], pair.roof)
  end
  for mapId, split in pairs(Tilesets.SPLITS) do
    local def = maps[mapId]
    local ts = def and source[def.tileset]
    if ts and ts.blocks then
      convert(ts, ts.roofTiles and Tilesets.roofFor(roofs, def.group) or nil, split)
    end
  end
  cache:write("data/generated/" .. Tilesets.DATA .. ".lua", encodeLua(out))
  return out, converted
end

return Tilesets
