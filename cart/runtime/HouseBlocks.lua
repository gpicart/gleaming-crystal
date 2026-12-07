-- The house's pieces drawn in one column (or one cell) of their block,
-- and the cart's shifted copies of those blocks.
--
-- Playtest (gpicart, 2026-11-25): a bed, a palm, the TV or a poster is a
-- whole block of TILESET_JOHTO_HOUSE (2 by 2 cells), but the ROM draws it in
-- one column of the block, the other column plain floor (or plain wall).
-- Set up from the cursor, the piece went to the block's own column, a cell
-- to the left of (or above) the one chosen, and the empty half still
-- counted as the piece's.  So every such block gets copies with its halves
-- swapped (Tilesets.EXTRA_BLOCKS: the same tiles moved, no new art), and
-- the decorating mode picks the copy that draws the piece on the cell the
-- cursor is on (HouseDecor.variantFor).
--
--   ART[block]       the cells the block draws its piece on, { dx, dy }
--                    in the block
--   VARIANTS[block]  { h = id, v = id, hv = id }: the copies' block ids.
--                    h swaps the left and right halves, v the top and
--                    bottom ones (a piece of one cell only).
--
-- Pure: HouseDecor (the model) and Tilesets (the conversion) both read it.
local HouseBlocks = {}

local LEFT = { { 0, 0 }, { 0, 1 } }
local RIGHT = { { 1, 0 }, { 1, 1 } }
local TOP_RIGHT = { { 1, 0 } }

-- In the order their copies are numbered.  `swaps`: the copies made.
HouseBlocks.LIST = {
  -- The beds (the decorations' and the furniture's: the same blocks).
  { block = 0x77, art = LEFT, swaps = { "h" } },
  { block = 0x7b, art = LEFT, swaps = { "h" } },
  { block = 0x7f, art = LEFT, swaps = { "h" } },
  { block = 0x83, art = LEFT, swaps = { "h" } },
  -- The palm, the flower box, the fern (the Jumbo Plant too).
  { block = 0x02, art = LEFT, swaps = { "h" } },
  { block = 0x53, art = LEFT, swaps = { "h" } },
  { block = 0x73, art = RIGHT, swaps = { "h" } },
  -- One cell: the pot plant, the Magna and the Tropic plants.  Their
  -- drawing is three tile rows, the leaves on the cell's two and the pot
  -- on the top row of the cell under it (walked past).  `vShift` 1: the
  -- "v" copies move the tiles down one row, not two, so the pot stays
  -- under the leaves, on the block's last row (playtest, gpicart,
  -- 2026-11-26: moved two rows the pot wrapped round to the block's top,
  -- over the leaves, and in 3D no plant matched: a box of leaves).
  { block = 0x90, art = TOP_RIGHT, swaps = { "h", "v", "hv" }, vShift = 1 },
  { block = 0x71, art = TOP_RIGHT, swaps = { "h", "v", "hv" }, vShift = 1 },
  { block = 0x72, art = TOP_RIGHT, swaps = { "h", "v", "hv" }, vShift = 1 },
  -- Against the north wall: the TV, the radio, the fridge, the stove, the
  -- bookcase, the dresser (the wall's row and the floor's row under it).
  { block = 0x9e, art = RIGHT, swaps = { "h" } },
  { block = 0x39, art = RIGHT, swaps = { "h" } },
  { block = 0x38, art = RIGHT, swaps = { "h" } },
  { block = 0xa0, art = RIGHT, swaps = { "h" } },
  { block = 0x3b, art = RIGHT, swaps = { "h" } },
  { block = 0x9f, art = RIGHT, swaps = { "h" } },
  -- The pictures and the posters, on the wall's row only.
  { block = 0x3a, art = TOP_RIGHT, swaps = { "h" } },
  { block = 0xa1, art = TOP_RIGHT, swaps = { "h" } },
  { block = 0xa2, art = TOP_RIGHT, swaps = { "h" } },
  { block = 0xa3, art = TOP_RIGHT, swaps = { "h" } },
  { block = 0xa4, art = TOP_RIGHT, swaps = { "h" } },
  { block = 0xa5, art = TOP_RIGHT, swaps = { "h" } },
}
-- The first copy's id: right after the cart's last block of the house
-- (Tilesets.EXTRA_BLOCKS, $a5).
HouseBlocks.FIRST = 0xa6

HouseBlocks.ART, HouseBlocks.VARIANTS = {}, {}
-- id -> { base, swap }, the copies in their order.
HouseBlocks.COPIES = {}
do
  local id = HouseBlocks.FIRST
  for _, e in ipairs(HouseBlocks.LIST) do
    HouseBlocks.ART[e.block] = e.art
    HouseBlocks.VARIANTS[e.block] = {}
    for _, s in ipairs(e.swaps) do
      HouseBlocks.VARIANTS[e.block][s] = id
      HouseBlocks.COPIES[#HouseBlocks.COPIES + 1] = { id = id, base = e.block, swap = s, vShift = e.vShift }
      id = id + 1
    end
  end
end

-- A cell of the block after `swap` ("h", "v", "hv" or nil).
function HouseBlocks.swapCell(dx, dy, swap)
  if swap == "h" or swap == "hv" then dx = 1 - dx end
  if swap == "v" or swap == "hv" then dy = 1 - dy end
  return dx, dy
end

-- A mask ({ { dx, dy } }) after `swap`.
function HouseBlocks.swapMask(mask, swap)
  if not swap then return mask end
  local out = {}
  for i, c in ipairs(mask) do
    local dx, dy = HouseBlocks.swapCell(c[1], c[2], swap)
    out[i] = { dx, dy }
  end
  return out
end

-- The block painted for `block` with `swap`.
function HouseBlocks.blockFor(block, swap)
  local v = swap and HouseBlocks.VARIANTS[block]
  return v and v[swap] or block
end

-- The swap that draws `block`'s piece on the block's cell (lx, ly) (0 or
-- 1 each): the piece on that very cell if a copy can, else in its column,
-- else none.  nil (the block as it is) when the block has no copies.
function HouseBlocks.swapFor(block, lx, ly)
  local art, v = HouseBlocks.ART[block], HouseBlocks.VARIANTS[block]
  if not (art and v) then return nil end
  local options = { false }
  for _, s in ipairs({ "h", "v", "hv" }) do if v[s] then options[#options + 1] = s end end
  for pass = 1, 2 do
    for _, s in ipairs(options) do
      for _, c in ipairs(art) do
        local dx, dy = HouseBlocks.swapCell(c[1], c[2], s or nil)
        if dx == lx and (pass == 2 or dy == ly) then return s or nil end
      end
    end
  end
  return nil
end

-- The cart's drawn pieces (HouseArt.lua, Tilesets.EXTRA_BLOCKS $c4-$c6,
-- after the crib's $c2 $c3): the champion's photo across the wall's row
-- ($c4, no copy), the trophy case in the block's left column ($c5) and
-- its copy in the right one ($c6, HouseBlocks.LATE).
HouseBlocks.PHOTO, HouseBlocks.CASE = 0xc4, 0xc5
HouseBlocks.ART[0xc4] = { { 0, 0 }, { 1, 0 } }
HouseBlocks.ART[0xc5] = LEFT
HouseBlocks.VARIANTS[0xc5] = { h = 0xc6 }
HouseBlocks.LATE = { { id = 0xc6, base = 0xc5, swap = "h" } }
-- Playtest (gpicart, 2026-11-30): the trophy case against the north
-- wall too, on a free wall slot as the fridge stands: $c7 its drawing in
-- the block's left column over the wall's row and the floor's row under
-- it, the plain wall beside it; $c8 its copy in the right column.
HouseBlocks.CASE_WALL = 0xc7
HouseBlocks.ART[0xc7] = LEFT
HouseBlocks.VARIANTS[0xc7] = { h = 0xc8 }
HouseBlocks.LATE[#HouseBlocks.LATE + 1] = { id = 0xc8, base = 0xc7, swap = "h" }

-- Two wall pieces in one block (playtest, gpicart, 2026-12-07: "the
-- trophy case there, and beside it no TV").  A block is the least the map
-- can change, so a wall slot held one piece and the other column, plain
-- wall, was taken too.  The tall wall pieces (each drawn on one column
-- over the wall's row and the floor's row under it) get a block for each
-- pair: `left`'s column on the left, `right`'s on the right, each column's
-- tiles and collision taken from the copy that draws its piece there (no
-- new art, the 3D shapes are the same tiles).  The pictures and posters
-- (the wall's row only) do not pair.
HouseBlocks.PAIRS_FIRST = 0xc9
HouseBlocks.PAIRED = { 0x9e, 0x39, 0x38, 0xa0, 0x3b, 0x9f, HouseBlocks.CASE_WALL }
HouseBlocks.PAIR = {}       -- left block -> right block -> id
HouseBlocks.PAIR_LIST = {}  -- { id, left, right }, in id order
do
  local id = HouseBlocks.PAIRS_FIRST
  for _, l in ipairs(HouseBlocks.PAIRED) do
    HouseBlocks.PAIR[l] = {}
    for _, r in ipairs(HouseBlocks.PAIRED) do
      if l ~= r then
        HouseBlocks.PAIR[l][r] = id
        HouseBlocks.PAIR_LIST[#HouseBlocks.PAIR_LIST + 1] = { id = id, left = l, right = r }
        id = id + 1
      end
    end
  end
end

-- Whether `block` (a base block) is a wall piece that pairs.
function HouseBlocks.pairs(block)
  return HouseBlocks.PAIR[block] ~= nil
end

-- The column (0 or 1) `block`'s piece is drawn on with `swap`.
function HouseBlocks.column(block, swap)
  local art = HouseBlocks.ART[block]
  if not art then return nil end
  local dx = HouseBlocks.swapCell(art[1][1], art[1][2], swap)
  return dx
end

-- The block drawing `block`'s piece on column `col` (0 or 1).
function HouseBlocks.onColumn(block, col)
  if HouseBlocks.column(block, nil) == col then return block end
  return HouseBlocks.blockFor(block, "h")
end

-- The pair block for two pieces sharing a slot: { block, swap } each, in
-- any order; nil when they do not pair or take the same column.
function HouseBlocks.pairFor(a, aSwap, b, bSwap)
  if not (HouseBlocks.pairs(a) and HouseBlocks.pairs(b)) or a == b then return nil end
  local ca, cb = HouseBlocks.column(a, aSwap), HouseBlocks.column(b, bSwap)
  if ca == cb then return nil end
  if ca == 0 then return HouseBlocks.PAIR[a][b] end
  return HouseBlocks.PAIR[b][a]
end

-- The pair blocks as Tilesets.EXTRA_BLOCKS rows.
function HouseBlocks.pairRows()
  local out = {}
  for _, e in ipairs(HouseBlocks.PAIR_LIST) do
    local L, R = HouseBlocks.onColumn(e.left, 0), HouseBlocks.onColumn(e.right, 1)
    local tiles = {}
    for r = 0, 3 do
      for col = 0, 3 do
        local i = r * 4 + col + 1
        tiles[i] = { col < 2 and L or R, i }
      end
    end
    local coll = { { L, 1 }, { R, 2 }, { L, 3 }, { R, 4 } }
    out[#out + 1] = { id = e.id, tiles = tiles, coll = coll }
  end
  return out
end

-- One copy `c` ({ id, base, swap, vShift }) as a Tilesets.EXTRA_BLOCKS row:
-- each tile and each collision quadrant taken from the base block's
-- swapped place.
function HouseBlocks.copyRow(c)
  local tiles, coll = {}, {}
  for r = 0, 3 do
    for col = 0, 3 do
      local sr, sc = r, col
      if c.swap == "h" or c.swap == "hv" then sc = (col + 2) % 4 end
      if c.swap == "v" or c.swap == "hv" then sr = (r - (c.vShift or 2)) % 4 end
      tiles[r * 4 + col + 1] = { c.base, sr * 4 + sc + 1 }
    end
  end
  for q = 0, 3 do
    local qr, qc = math.floor(q / 2), q % 2
    local dx, dy = HouseBlocks.swapCell(qc, qr, c.swap)
    coll[q + 1] = { c.base, dy * 2 + dx + 1 }
  end
  return { id = c.id, tiles = tiles, coll = coll }
end

-- The copies as Tilesets.EXTRA_BLOCKS rows.
function HouseBlocks.extraBlocks()
  local out = {}
  for _, c in ipairs(HouseBlocks.COPIES) do out[#out + 1] = HouseBlocks.copyRow(c) end
  return out
end

return HouseBlocks
