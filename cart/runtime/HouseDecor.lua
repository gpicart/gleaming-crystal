-- The house's decorations.
--
-- Not Polished's: the cart's.  The house's room (House.lua) holds the
-- decorations the player owns, placed freely as in Gen 3's secret bases:
--
--   * floor pieces (the dolls, the surfing Pikachu, the trophies, the
--     consoles, the big dolls) on any allowed floor cell; a big doll takes
--     two cells by two (the engine's BIGDOLL objects are that big);
--   * block pieces, each a whole block of the tileset: the beds and the
--     plants on any free floor block, as the furniture (since 2026-11-25;
--     they had anchors before); the posters on the north wall's slots and
--     the carpet on its anchor (painted as the bedroom paints it: its top
--     block on the wall and three blocks under it).  A piece drawn on one
--     column (or one cell) of its block is painted with a copy of the block
--     that puts it on the cell chosen (HouseBlocks.lua).
--
-- save.gleamingHouse.decor = { pieces = { { id, x, y, swap }, ... } }: `id`
-- a row of the decorations table, (x, y) a cell (a block piece's block
-- times two), `swap` the copy it is painted with (HouseBlocks, or nil).  What is owned is shared with the bedroom; what stands is
-- each room's own, and a decoration stands once in the house.
--
-- The model is pure (fits, place, move, remove, at, count, reachable); the
-- painter puts the block pieces on the room with World:changeBlock and the
-- floor pieces as objects of the cart's (DailyObjects), the species dolls
-- drawn from their icon (MonIconObjects).
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.HouseDecor"):gsub("HouseDecor$", "")

local HouseDecor = {}
local HouseBlocks = require(ROOT .. "HouseBlocks")

HouseDecor.W, HouseDecor.H = 12, 8
HouseDecor.PREFIX = "cart:housedecor:"
HouseDecor.OP = "cart_housedecor"

-- The floor cells a floor piece may take, by row (x lists).  Left out: the
-- PC and the cell in front of it, the door and the cell above it, the bed's
-- block, the table, its chairs and the row under it, the cell above the
-- table and the two beside it (the visitors' cells: (8, 4), and (9, 4) on
-- the day Cap and Laser come together, RivalsFinale.lua), and the
-- staircase's cell in front of it, (1, 1).
--
-- Playtest (gpicart, 2026-11-25): "a normal empty tile like any other".
-- The bed's block ((0..1, 4..5)) was left out for the bed, which stood on
-- its own anchor there; with no bed the spot only offered a bed again.
-- Beds and plants now go on any free floor block, as the furniture does,
-- so those four cells are floor like the rest.
--
-- Until 2026-11-18 a fixed walkway (from the door up column 3 to the PC,
-- along row 4 to the bed and the table, and down column 1 from the stairs)
-- was left out too.  gpicart (2026-11-18): the way is kept by the
-- reachability check instead (`fits` refuses a piece that would cut the
-- door off from the PC, the bed, the table or the stairs, "blocked"), so
-- those cells take pieces as long as a way stays open.  And no limit on
-- the floor pieces but the cells themselves.
HouseDecor.ALLOWED_ROWS = {
  [1] = { 0, 4, 5, 7, 8, 9, 10, 11 },
  [2] = { 0, 1, 3, 4, 5, 6, 7, 8, 9, 10, 11 },
  [3] = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 },
  [4] = { 0, 1, 2, 3, 4, 5, 6, 10, 11 },
  [5] = { 0, 1, 2, 3, 4, 5, 10, 11 },
  [6] = { 0, 1, 3, 4, 5, 10, 11 },
  [7] = { 0, 1, 4, 5, 6, 9, 10, 11 },
}

-- The room's cells a player can walk with nothing in it (row 0 is the
-- wall; the PC and radio, and the table, are solid; measured in the game).
HouseDecor.SOLID = { ["2,1"] = true, ["3,1"] = true, ["7,5"] = true, ["8,5"] = true,
  ["7,6"] = true, ["8,6"] = true }
-- Where the player comes in, and the cells the player must reach: in front
-- of the PC, above the table.  (Until 2026-11-25 beside the bed too, when
-- the bed had a fixed place.)
HouseDecor.DOOR_IN = { 2, 6 }
HouseDecor.TARGETS = { pc = { 2, 2 }, table = { 7, 4 }, stairs = { 1, 1 }, backdoor = { 6, 1 } }

-- The anchors, as blocks.  Phase 26, PR 1: the staircase took the
-- north-west poster's block (0, 0) and the plant below it (0, 1).  The
-- yard (house-yard-plan.md): the back door took the poster's block (3, 0),
-- and the cell in front of it, (6, 1), is no floor piece's (a piece
-- standing there is put away once, as the staircase's were); the reach
-- check keeps the way to it open (TARGETS.backdoor).
-- Furniture, PR 2 (docs/dev/furniture-plan.md): the north wall's free
-- blocks are one list of slots, each holding one piece of any kind: a
-- poster, the carpet's top block (on (2, 0) only) or a wall piece.
-- Playtest (2026-11-25): no anchors for the bed and the plants any more
-- (they were (0, 2), and (5, 1), (0, 3), (5, 3)): they are furniture.
HouseDecor.ANCHORS = {
  poster = { { 2, 0 }, { 4, 0 }, { 5, 0 } },
  carpet = { { 2, 0 } },
}
-- The wall pieces (HouseFurniture.lua) take the posters' slots.
HouseDecor.ANCHORS.wall = HouseDecor.ANCHORS.poster
-- Furniture, PR 3 (docs/dev/furniture-plan.md): floor pieces stand on
-- surfaces as well as on the floor.  The room's own table is one; so are
-- the cells a piece's `surface` mask names (the big table, the dresser's
-- and the bookcase's tops).  A piece on a surface changes no solid cell.
-- (The guest book has the table's (7, 5), House.BOOK.)
HouseDecor.TABLE_TOP = { { 8, 5 }, { 7, 6 }, { 8, 6 } }

-- The floor's limit is the cells' count (set below, once they are known).
HouseDecor.LIMITS = { floor = 99, poster = 2, carpet = 1, furniture = 99, rug = 99, wall = 99 }

HouseDecor.KIND_OF_ACTION = {
  -- The decorations' beds and plants are furniture (playtest 2026-11-25):
  -- on any free floor block, solid where they are drawn (HouseBlocks.ART).
  SET_UP_BED = "furniture", SET_UP_CARPET = "carpet", SET_UP_PLANT = "furniture",
  SET_UP_POSTER = "poster", SET_UP_CONSOLE = "floor", SET_UP_BIG_DOLL = "floor",
  SET_UP_DOLL = "floor", SET_UP_CART = "floor",
  -- The mod's furniture (HouseFurniture.lua, docs/dev/furniture-plan.md):
  -- a block of the room's tileset on any free floor block.  A rug is
  -- walked on (floor pieces stand on it), the rest is solid by its mask.
  SET_UP_FURNITURE = "furniture", SET_UP_RUG = "rug",
  -- PR 2: a block of the tileset on a slot of the north wall, solid by its
  -- mask on the floor row under the wall.
  SET_UP_WALL = "wall",
}
-- The order of the mod's categories in the decorating mode.
HouseDecor.CART_CATEGORIES = { "Beds", "Tables", "Plants", "Rugs", "Furniture", "Pictures", "Music" }

-- The mod's own pieces (docs/dev/record-player-plan.md).  The engine's
-- decorations table has no free row, so these are rows of the cart's, keyed
-- by a string id: a floor piece of one cell on a sheet of the cart's, owned
-- by the house's upgrade `upgrade` (HouseServices), listed in the
-- decorating mode under `category`.  The bedroom never gets them.
HouseDecor.RECORD_PLAYER = "cart_record_player"
HouseDecor.CART_PIECES = {
  [HouseDecor.RECORD_PLAYER] = { action = "SET_UP_CART", spriteName = "SPRITE_CART_RECORD_PLAYER",
    name = "Record Player", category = "Music", upgrade = "record" },
}
-- What A on a cart piece does (outside the decorating mode), by id: set by
-- the piece's own module (HouseMusic.install for the record player).
HouseDecor.USE = {}

local function key(x, y) return x .. "," .. y end

HouseDecor.allowed = {}
for y, xs in pairs(HouseDecor.ALLOWED_ROWS) do
  for _, x in ipairs(xs) do HouseDecor.allowed[key(x, y)] = true end
end

local cellCount = 0
for _ in pairs(HouseDecor.allowed) do cellCount = cellCount + 1 end
-- (The furniture's tops are floor cells under it; the room's table is not.)
HouseDecor.LIMITS.floor = cellCount + #HouseDecor.TABLE_TOP

function HouseDecor.isAllowed(x, y) return HouseDecor.allowed[key(x, y)] == true end

-- ------------------------------------------------------------ the pieces

-- A row's kind and size: "floor" (size 1 or 2), "furniture" (the beds and
-- the plants too), "rug", "wall", "poster", "carpet"; nil for a row that
-- is not a decoration.
function HouseDecor.kind(attr)
  local kind = attr and attr.action and HouseDecor.KIND_OF_ACTION[attr.action]
  if not kind then return nil end
  if attr.action == "SET_UP_BIG_DOLL" then return kind, 2 end
  return kind, 1
end

-- The block a piece paints, before a swap (HouseBlocks): its own, or the
-- poster's (POSTER_BLOCKS, below).
function HouseDecor.blockOf(attr)
  if not attr then return nil end
  local block = attr.block or attr.sprite
  if attr.action == "SET_UP_POSTER" then block = HouseDecor.POSTER_BLOCKS[block] or block end
  return block
end

-- Whether a piece is a bed to sleep in (a decoration's or the furniture's).
function HouseDecor.isBed(attr)
  return attr ~= nil and (attr.bed == true or attr.action == "SET_UP_BED")
end

-- A piece's mask `which` ("solid", "surface" or "art") as the room's
-- cells, for a piece at (x, y) painted with `swap`.  A decoration's bed or
-- plant is solid where it is drawn; "art" is where it is drawn
-- (HouseBlocks.ART), or the whole block.
local WHOLE = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }
function HouseDecor.mask(attr, which, x, y, swap)
  if not attr then return {} end
  local art = HouseBlocks.ART[HouseDecor.blockOf(attr)]
  local list
  if which == "art" then
    list = art or WHOLE
  elseif which == "solid" then
    list = attr.solid or ((attr.action == "SET_UP_BED" or attr.action == "SET_UP_PLANT") and art) or {}
  else
    list = attr[which] or {}
  end
  local out = {}
  for i, c in ipairs(HouseBlocks.swapMask(list, swap)) do out[i] = { x + c[1], y + c[2] } end
  return out
end

-- The swap that puts piece `attr` on the cursor's cell (x, y)
-- (HouseBlocks.swapFor), or nil.
function HouseDecor.swapAt(attr, x, y)
  return HouseBlocks.swapFor(HouseDecor.blockOf(attr), x % 2, y % 2)
end

local function isAnchor(kind, x, y)
  for _, a in ipairs(HouseDecor.ANCHORS[kind] or {}) do
    if a[1] * 2 == x and a[2] * 2 == y then return true end
  end
  return false
end

-- The cells a piece takes on the floor.  A block piece takes its block's
-- four cells (the bed, the plants, the furniture), or none (a poster is on
-- the wall, a carpet or a rug is walked on: floor pieces stand on it).  A
-- wall piece takes its mask's cells (`attr.solid`, in its block).
-- Playtest (2026-11-25): furniture took its block's four cells, so the
-- half a bed or a palm leaves empty was taken too; now it takes its mask's
-- cells as a wall piece does (`swap`: the piece's HouseBlocks swap), and a
-- doll may stand beside it.
function HouseDecor.cells(kind, size, x, y, attr, swap)
  if kind == "wall" or kind == "furniture" then
    return HouseDecor.mask(attr, "solid", x, y, swap)
  end
  if kind == "floor" then
    if size == 2 then return { { x, y }, { x + 1, y }, { x, y + 1 }, { x + 1, y + 1 } } end
    return { { x, y } }
  end
  return {}
end

-- The room's blocks a piece paints ({ { bx, by } }): its own for a block
-- piece, and the carpet's row under it too; none for a floor piece.  Two
-- pieces never share a block.
function HouseDecor.blocksOf(kind, x, y)
  if not kind or kind == "floor" then return {} end
  local bx, by = math.floor(x / 2), math.floor(y / 2)
  if kind == "carpet" then
    return { { bx, by }, { bx, by + 1 }, { bx + 1, by + 1 }, { bx + 2, by + 1 } }
  end
  return { { bx, by } }
end

-- A floor block's piece (furniture or a rug): on a block of the floor
-- (not the wall's row) whose four cells are floor cells.
local function isFloorBlock(x, y)
  if x % 2 ~= 0 or y % 2 ~= 0 or y < 2 then return false end
  for _, c in ipairs({ { x, y }, { x + 1, y }, { x, y + 1 }, { x + 1, y + 1 } }) do
    if not HouseDecor.allowed[c[1] .. "," .. c[2]] then return false end
  end
  return true
end
HouseDecor.isFloorBlock = isFloorBlock

-- Whether a furniture piece with a `wallBlock` (the trophy case) stands
-- on a wall slot at (x, y), painted with that block there (playtest
-- 2026-11-30: tall, it goes against the north wall too, as the fridge).
function HouseDecor.onWall(attr, x, y)
  return attr ~= nil and attr.wallBlock ~= nil and isAnchor("wall", x, y)
end

-- The block a piece at (x, y) paints before its swap: its own, or the
-- wall block of a furniture piece on a wall slot (the trophy case).
function HouseDecor.baseBlockAt(attr, x, y)
  if HouseDecor.onWall(attr, x, y) then return attr.wallBlock end
  return HouseDecor.blockOf(attr)
end

-- Playtest (gpicart, 2026-12-07): two tall wall pieces share a wall slot,
-- one on each column (HouseBlocks.PAIR).  Whether a piece `attr` at
-- (x, y) with `swap` and piece `p` (its attr `pattr`) may share the slot.
function HouseDecor.sharesSlot(attr, x, y, swap, p, pattr)
  if not (p and pattr) or p.x ~= x or p.y ~= y or y ~= 0 then return false end
  return HouseBlocks.pairFor(HouseDecor.baseBlockAt(attr, x, y), swap,
    HouseDecor.baseBlockAt(pattr, p.x, p.y), p.swap) ~= nil
end

local function pieceCells(p, attrOf)
  local attr = attrOf(p.id)
  local kind, size = HouseDecor.kind(attr)
  return HouseDecor.cells(kind, size, p.x, p.y, attr, p.swap), kind
end

-- The surfaces a floor piece may stand on: { ["x,y"] = the index of the
-- piece whose top it is, or 0 for the room's table }.  `skip`: a piece
-- left out (being moved).
function HouseDecor.surfaces(layout, attrOf, skip)
  local out = {}
  for _, c in ipairs(HouseDecor.TABLE_TOP) do out[key(c[1], c[2])] = 0 end
  for i, p in ipairs(HouseDecor.pieces(layout)) do
    local attr = i ~= skip and attrOf(p.id)
    for _, c in ipairs(attr and HouseDecor.mask(attr, "surface", p.x, p.y, p.swap) or {}) do out[key(c[1], c[2])] = i end
  end
  return out
end

-- The floor pieces standing on piece `index`'s top (indices, ascending).
function HouseDecor.riders(layout, attrOf, index)
  local out = {}
  local pieces = HouseDecor.pieces(layout)
  local base = pieces[index] and attrOf(pieces[index].id)
  if not (base and base.surface) then return out end
  local top = {}
  local b = pieces[index]
  for _, c in ipairs(HouseDecor.mask(base, "surface", b.x, b.y, b.swap)) do top[key(c[1], c[2])] = true end
  for i, p in ipairs(pieces) do
    local kind, size = HouseDecor.kind(attrOf(p.id))
    if i ~= index and kind == "floor" then
      for _, c in ipairs(HouseDecor.cells(kind, size, p.x, p.y)) do
        if top[key(c[1], c[2])] then out[#out + 1] = i break end
      end
    end
  end
  return out
end

-- The layout's pieces, made sure of.
function HouseDecor.pieces(layout)
  if type(layout) ~= "table" then return {} end
  if type(layout.pieces) ~= "table" then layout.pieces = {} end
  return layout.pieces
end

-- How many pieces of `kind` stand.
function HouseDecor.count(layout, attrOf, kind)
  local n = 0
  for _, p in ipairs(HouseDecor.pieces(layout)) do
    if HouseDecor.kind(attrOf(p.id)) == kind then n = n + 1 end
  end
  return n
end

-- The index of the piece at cell (x, y): a floor piece whose cells hold it,
-- or a block piece drawn on it (a rug, a carpet, a table on its whole
-- block; a bed, a palm, the TV or a poster only on the cells it is drawn
-- on, playtest 2026-11-25: the empty half answered the piece's name).
function HouseDecor.at(layout, attrOf, x, y)
  local pieces = HouseDecor.pieces(layout)
  for i, p in ipairs(pieces) do
    local kind, size = HouseDecor.kind(attrOf(p.id))
    if kind == "floor" then
      for _, c in ipairs(HouseDecor.cells(kind, size, p.x, p.y)) do
        if c[1] == x and c[2] == y then return i end
      end
    end
  end
  for i, p in ipairs(pieces) do
    local attr = attrOf(p.id)
    local kind = HouseDecor.kind(attr)
    if kind and kind ~= "floor" then
      for _, c in ipairs(HouseDecor.mask(attr, "art", p.x, p.y, p.swap)) do
        if c[1] == x and c[2] == y then return i end
      end
    end
  end
  return nil
end

-- The anchor block a cell is part of, for a kind, as its cell (x, y).
function HouseDecor.anchorAt(kind, x, y)
  for _, a in ipairs(HouseDecor.ANCHORS[kind] or {}) do
    local ax, ay = a[1] * 2, a[2] * 2
    if x >= ax and x <= ax + 1 and y >= ay and y <= ay + 1 then return ax, ay end
  end
  return nil
end

-- Whether `id` can stand at (x, y) on `layout`: true, or false and why
-- ("kind", "anchor", "cell", "taken", "limit", "standing", "blocked").  `skip` is the
-- index of a piece being moved (left out of the checks); `noLimit` leaves
-- the limit out (to tell "the room is full" from "not here").
function HouseDecor.fits(layout, attrOf, id, x, y, skip, noLimit, swap)
  local kind, size = HouseDecor.kind(attrOf(id))
  if not kind then return false, "kind" end
  local pieces = HouseDecor.pieces(layout)
  local attr = attrOf(id)
  for i, p in ipairs(pieces) do
    if i ~= skip and p.id == id and not attr.multi then return false, "standing" end
  end
  local count = 0
  for i, p in ipairs(pieces) do
    if i ~= skip and HouseDecor.kind(attrOf(p.id)) == kind then count = count + 1 end
  end
  if not noLimit and count >= (HouseDecor.LIMITS[kind] or 0) then return false, "limit" end
  local tops = kind == "floor" and HouseDecor.surfaces(layout, attrOf, skip) or {}
  if kind == "floor" then
    for _, c in ipairs(HouseDecor.cells(kind, size, x, y)) do
      if not HouseDecor.isAllowed(c[1], c[2]) and not tops[key(c[1], c[2])] then return false, "cell" end
    end
  elseif kind == "furniture" or kind == "rug" then
    if not isFloorBlock(x, y) and not HouseDecor.onWall(attr, x, y) then return false, "cell" end
  elseif not isAnchor(kind, x, y) then
    return false, "anchor"
  end
  -- Nothing under it: a block piece's anchor holds one piece of its kind;
  -- no floor cell is taken twice.
  local mine, myBlocks = {}, {}
  for _, c in ipairs(HouseDecor.cells(kind, size, x, y, attr, swap)) do mine[key(c[1], c[2])] = true end
  for _, b in ipairs(HouseDecor.blocksOf(kind, x, y)) do myBlocks[key(b[1], b[2])] = true end
  local partner
  for i, p in ipairs(pieces) do
    if i ~= skip then
      local cells, pk = pieceCells(p, attrOf)
      local shares = HouseDecor.sharesSlot(attr, x, y, swap, p, attrOf(p.id))
      -- (One partner a slot: a third piece finds the block full.)
      if shares and partner then return false, "taken" end
      if shares then partner = i end
      if not shares and pk == kind and kind ~= "floor" and p.x == x and p.y == y then return false, "taken" end
      for _, c in ipairs(cells) do
        -- (A floor piece on this piece's top is over it, not in it.)
        local k = key(c[1], c[2])
        if mine[k] and not (kind == "floor" and pk ~= "floor" and tops[k] == i) then return false, "taken" end
      end
      if not shares then
        for _, b in ipairs(HouseDecor.blocksOf(pk, p.x, p.y)) do
          if myBlocks[key(b[1], b[2])] then return false, "taken" end
        end
      end
    end
  end
  -- The way: with it standing, the door still reaches the PC, the bed, the
  -- table and the stairs.
  local after = { pieces = {} }
  for i, p in ipairs(pieces) do
    if i ~= skip then after.pieces[#after.pieces + 1] = p end
  end
  after.pieces[#after.pieces + 1] = { id = id, x = x, y = y, swap = swap }
  if not HouseDecor.reachable(HouseDecor.solid(after, attrOf)) then return false, "blocked" end
  return true
end

-- `swap` (optional): the block's HouseBlocks copy the piece is painted
-- with (saved as the piece's `swap`).
function HouseDecor.place(layout, attrOf, id, x, y, swap)
  local ok, why = HouseDecor.fits(layout, attrOf, id, x, y, nil, nil, swap)
  if not ok then return false, why end
  local pieces = HouseDecor.pieces(layout)
  pieces[#pieces + 1] = { id = id, x = x, y = y, swap = swap }
  return true
end

function HouseDecor.move(layout, attrOf, index, x, y, swap)
  local pieces = HouseDecor.pieces(layout)
  local p = pieces[index]
  if not p then return false, "none" end
  local ok, why = HouseDecor.fits(layout, attrOf, p.id, x, y, index, nil, swap)
  if not ok then return false, why end
  p.x, p.y, p.swap = x, y, swap
  return true
end

function HouseDecor.remove(layout, index)
  local pieces = HouseDecor.pieces(layout)
  if not pieces[index] then return nil end
  return table.remove(pieces, index)
end

-- The pieces that no longer fit where they stand (PR 1: a save
-- whose layout had a piece where the staircase and its way now are) are put
-- away: taken off the layout, still owned.  Answers the ids put away.
function HouseDecor.putAway(layout, attrOf)
  local pieces = HouseDecor.pieces(layout)
  local out = {}
  local i = 1
  while pieces[i] do
    local p = pieces[i]
    -- A row whose kind is not known (no registry yet) is left alone.
    local kind, size = HouseDecor.kind(attrOf(p.id))
    local ok = true
    if kind == "floor" then
      local tops = HouseDecor.surfaces(layout, attrOf, i)
      for _, c in ipairs(HouseDecor.cells(kind, size, p.x, p.y)) do
        if not HouseDecor.isAllowed(c[1], c[2]) and not tops[key(c[1], c[2])] then ok = false end
      end
    elseif kind == "furniture" or kind == "rug" then
      -- (The trophy case on a wall slot stays: fits lets it go there.
      -- Until 2026-12-06 every load put it away from the wall.)
      ok = isFloorBlock(p.x, p.y) or HouseDecor.onWall(attrOf(p.id), p.x, p.y)
    elseif kind then
      ok = isAnchor(kind, p.x, p.y)
    end
    if ok then
      i = i + 1
    else
      out[#out + 1] = p.id
      table.remove(pieces, i)
    end
  end
  return out
end

-- Whether `id` stands in the house.
function HouseDecor.standing(layout, id)
  for _, p in ipairs(HouseDecor.pieces(layout)) do
    if p.id == id then return true end
  end
  return false
end

-- The first bed set up (a decoration's or the furniture's), or nil.
function HouseDecor.bed(layout, attrOf)
  for _, p in ipairs(HouseDecor.pieces(layout)) do
    if HouseDecor.isBed(attrOf(p.id)) then return p.id end
  end
  return nil
end

-- Whether, with `blocked` cells ({ ["x,y"] = true }) solid, the door
-- reaches every target.  Answers ok and the targets not reached.
function HouseDecor.reachable(blocked)
  local seen, queue = {}, { HouseDecor.DOOR_IN }
  seen[key(HouseDecor.DOOR_IN[1], HouseDecor.DOOR_IN[2])] = true
  local head = 1
  while queue[head] do
    local c = queue[head]
    head = head + 1
    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
      local x, y = c[1] + d[1], c[2] + d[2]
      local k = key(x, y)
      if x >= 0 and y >= 1 and x < HouseDecor.W and y < HouseDecor.H and not seen[k]
          and not HouseDecor.SOLID[k] and not blocked[k] then
        seen[k] = true
        queue[#queue + 1] = { x, y }
      end
    end
  end
  local missing = {}
  for name, t in pairs(HouseDecor.TARGETS) do
    if not seen[key(t[1], t[2])] then missing[#missing + 1] = name end
  end
  table.sort(missing)
  return #missing == 0, missing
end

-- The cells the layout makes solid: the floor pieces, and the block
-- pieces' masks (a decoration's bed or plant where it is drawn).
function HouseDecor.solid(layout, attrOf)
  local out = {}
  for _, p in ipairs(HouseDecor.pieces(layout)) do
    local attr = attrOf(p.id)
    local kind, size = HouseDecor.kind(attr)
    if kind == "floor" then
      for _, c in ipairs(HouseDecor.cells(kind, size, p.x, p.y)) do out[key(c[1], c[2])] = true end
    elseif kind == "furniture" or kind == "wall" then
      for _, c in ipairs(HouseDecor.mask(attr, "solid", p.x, p.y, p.swap)) do out[key(c[1], c[2])] = true end
    end
  end
  return out
end

-- ------------------------------------------------------------ the cursor
-- (PR 4: the decorating mode asks these; pure like the rest)

-- Where `id` goes when chosen with the cursor on (x, y): the anchor's cell
-- for a block piece (any of its block's cells will do), the cursor's for a
-- floor piece.  nil when no anchor of its kind holds the cell.  Third: the
-- swap that draws a one-column piece on the cursor's cell (HouseBlocks).
function HouseDecor.target(attrOf, id, x, y)
  local attr = attrOf(id)
  local kind = HouseDecor.kind(attr)
  if not kind then return nil end
  if kind == "floor" then return x, y end
  if kind == "furniture" or kind == "rug" then return x - x % 2, y - y % 2, HouseDecor.swapAt(attr, x, y) end
  local ax, ay = HouseDecor.anchorAt(kind, x, y)
  if not ax then return nil end
  -- Playtest (gpicart, 2026-12-03): a piece that only hangs (a poster, a
  -- picture, the champion's photo: nothing on the floor row) is chosen
  -- with the cursor on the wall, not on the floor cell under it.
  if HouseDecor.hangs(attr) and y ~= ay then return nil end
  return ax, ay, HouseDecor.swapAt(attr, x, y)
end

-- Whether a piece only hangs on the wall's row: a poster, or a wall piece
-- with nothing standing on the floor row (no `solid` mask: the pictures,
-- the champion's photo).  The TV, the fridge and the like stand in front
-- of the wall and are chosen from either row.
function HouseDecor.hangs(attr)
  local kind = HouseDecor.kind(attr)
  if kind == "poster" then return true end
  return kind == "wall" and (attr.solid == nil or #attr.solid == 0)
end

-- fits, from the cursor, keeping `avoid` (the player's cell) out of the
-- piece's cells.  true, nil, x, y (where it goes) or false and why.
-- The fourth answer: the swap it is painted with.
function HouseDecor.fitsAt(layout, attrOf, id, x, y, skip, avoid, noLimit)
  local tx, ty, swap = HouseDecor.target(attrOf, id, x, y)
  if not tx then return false, "anchor" end
  local ok, why = HouseDecor.fits(layout, attrOf, id, tx, ty, skip, noLimit, swap)
  if not ok then return false, why end
  if avoid then
    local kind, size = HouseDecor.kind(attrOf(id))
    for _, c in ipairs(HouseDecor.cells(kind, size, tx, ty, attrOf(id), swap)) do
      if c[1] == avoid[1] and c[2] == avoid[2] then return false, "player" end
    end
  end
  return true, nil, tx, ty, swap
end

-- The cursor's tint for (x, y): "taken" (a piece is there), "free"
-- (something could go there: an allowed floor cell or an anchor's block),
-- "no".
function HouseDecor.tint(layout, attrOf, x, y)
  if HouseDecor.at(layout, attrOf, x, y) then return "taken" end
  if HouseDecor.isAllowed(x, y) or HouseDecor.surfaces(layout, attrOf)[key(x, y)] then return "free" end
  for kind in pairs(HouseDecor.ANCHORS) do
    if HouseDecor.anchorAt(kind, x, y) then return "free" end
  end
  return "no"
end

-- What can be set up with the cursor on (x, y), grouped by `categories`
-- ({ { label, members } }, the bedroom menu's order): owned (`owns(id)`),
-- not standing, fitting there.  Answers the groups with something in them,
-- and when there are none why: "limit" if something owned would go there
-- but the room holds its kind's limit already, "blocked" if it would go
-- there but cut the way, else "nothing".
function HouseDecor.candidates(layout, attrOf, categories, owns, x, y, avoid)
  local out, limited, blocked = {}, false, false
  for _, c in ipairs(categories or {}) do
    local ids = {}
    for _, id in ipairs(c.members or {}) do
      local a = attrOf(id)
      if owns(id) and ((a and a.multi) or not HouseDecor.standing(layout, id)) then
        local ok, why = HouseDecor.fitsAt(layout, attrOf, id, x, y, nil, avoid)
        if ok then
          ids[#ids + 1] = id
        elseif why == "limit" and HouseDecor.fitsAt(layout, attrOf, id, x, y, nil, avoid, true) then
          limited = true
        elseif why == "blocked" then
          blocked = true
        end
      end
    end
    if #ids > 0 then out[#out + 1] = { label = c.label, ids = ids } end
  end
  if #out > 0 then return out end
  return out, (limited and "limit") or (blocked and "blocked") or "nothing"
end

-- Everything owned that could be set up, grouped by `categories`, each
-- with whether it fits on the cursor (playtest 2026-11-27: the list showed
-- only what fit there, so the trophy case went missing on the wall's row).
-- Answers { { label, ok, rows = { { id, ok, why } } } }: a group is ok when
-- one of its rows is; `why` (HouseDecor.WHY's key) when a row is not.  A
-- piece already standing is left out (it is moved, not set up again).
function HouseDecor.offers(layout, attrOf, categories, owns, x, y, avoid)
  local out = {}
  for _, c in ipairs(categories or {}) do
    local rows, any = {}, false
    for _, id in ipairs(c.members or {}) do
      local a = attrOf(id)
      if owns(id) and ((a and a.multi) or not HouseDecor.standing(layout, id)) then
        local ok, why = HouseDecor.fitsAt(layout, attrOf, id, x, y, nil, avoid)
        if ok then
          any = true
          rows[#rows + 1] = { id = id, ok = true }
        else
          rows[#rows + 1] = { id = id, ok = false, why = HouseDecor.why(attrOf(id), why) }
        end
      end
    end
    if #rows > 0 then out[#out + 1] = { label = c.label, ok = any, rows = rows } end
  end
  return out
end

-- The reason a piece won't go on the cursor, as the mode says it: "floor"
-- or "wall" (where its kind goes), "taken", "blocked", "limit", "player".
function HouseDecor.why(attr, why)
  if why == "cell" or why == "anchor" or why == "kind" then
    local kind = HouseDecor.kind(attr)
    if kind == "wall" or kind == "poster" then return "wall" end
    return "floor"
  end
  if why == "taken" or why == "blocked" or why == "limit" or why == "player" then return why end
  return "taken"
end

-- Puts everything away: the pieces taken out, and how many there were.
function HouseDecor.clear(layout)
  local n = #HouseDecor.pieces(layout)
  layout.pieces = {}
  return n
end

-- ------------------------------------------------------------ the painter

-- The block changes for the layout: { x, y, block } in blocks.  The carpet:
-- its block, then the row under it +1, +1, +1.  The bedroom paints that row
-- +1, +2, +1 (Decorations.tiles), but +2 is the bedroom's TV stand standing
-- on the carpet, and its cells are walkable: in a room laid out freely the
-- player would walk across a table, so the plain carpet block repeats.
-- Playtest (2026-11-23): the ROM's poster blocks ($6c the Town Map, $6d-$6f
-- Pikachu, Clefairy, Marill, $9c the last) are the bedroom's: the poster
-- in the left cell, the bedroom's window in the right one.  On this room's
-- wall that window stood beside the poster (in 3D a black hole in the
-- wall), so the room paints the cart's own blocks instead: the poster on
-- the right half of the plain wall, as the wall furniture's pictures are
-- (Tilesets.EXTRA_BLOCKS, $a1-$a5).
HouseDecor.POSTER_BLOCKS = { [0x6c] = 0xa4, [0x6d] = 0xa1, [0x6e] = 0xa2, [0x6f] = 0xa3, [0x9c] = 0xa5 }
function HouseDecor.blocks(layout, attrOf)
  local out = {}
  -- Two pieces sharing a wall slot: their pair block, once.
  local paired, done = {}, {}
  local pieces = HouseDecor.pieces(layout)
  for i, p in ipairs(pieces) do
    for j = i + 1, #pieces do
      local q = pieces[j]
      if HouseDecor.sharesSlot(attrOf(p.id), p.x, p.y, p.swap, q, attrOf(q.id)) then
        paired[i] = HouseBlocks.pairFor(HouseDecor.baseBlockAt(attrOf(p.id), p.x, p.y), p.swap,
          HouseDecor.baseBlockAt(attrOf(q.id), q.x, q.y), q.swap)
        done[j] = true
      end
    end
  end
  for i, p in ipairs(pieces) do
    local attr = attrOf(p.id)
    local kind = HouseDecor.kind(attr)
    local block = HouseDecor.baseBlockAt(attr, p.x, p.y)
    if block and kind ~= "carpet" then block = HouseBlocks.blockFor(block, p.swap) end
    if paired[i] then block = paired[i] end
    if done[i] then block = nil end
    if kind and kind ~= "floor" and block and block ~= 0 then
      local bx, by = math.floor(p.x / 2), math.floor(p.y / 2)
      out[#out + 1] = { x = bx, y = by, block = block }
      if kind == "carpet" then
        out[#out + 1] = { x = bx, y = by + 1, block = block + 1 }
        out[#out + 1] = { x = bx + 1, y = by + 1, block = block + 1 }
        out[#out + 1] = { x = bx + 2, y = by + 1, block = block + 1 }
      end
    end
  end
  return out
end

-- The floor pieces as object specs: { x, y, id, index (in the floor
-- list), sprite (a Polished sprite name, or "SPRITE_MON_ICON"), species,
-- big, onTop (on a surface, not the floor) }.  `spriteName(byte)` answers the sprite's name; `speciesOf(id)` a
-- species doll's species.
HouseDecor.MON_DOLL = "SPRITE_MON_DOLL_1"
function HouseDecor.objects(layout, attrOf, spriteName, speciesOf)
  local out = {}
  local tops = HouseDecor.surfaces(layout, attrOf)
  for _, p in ipairs(HouseDecor.pieces(layout)) do
    local attr = attrOf(p.id)
    local kind, size = HouseDecor.kind(attr)
    if kind == "floor" then
      local name = attr.spriteName or spriteName(attr.sprite)
      local o = { x = p.x, y = p.y, id = p.id, index = #out + 1, sprite = name, big = size == 2,
        onTop = tops[key(p.x, p.y)] ~= nil or nil }
      if name == HouseDecor.MON_DOLL then
        o.sprite, o.species = "SPRITE_MON_ICON", speciesOf(p.id)
      end
      out[#out + 1] = o
    end
  end
  return out
end

-- The ROM's line for A on a floor piece (DescribeDecoration's three
-- arms): a console's, a big doll's, an ornament's.
function HouseDecor.lineFor(attr)
  if not attr or attr.action == "SET_UP_CART" then return nil end
  if attr.action == "SET_UP_CONSOLE" then return "DecoConsoleText" end
  if attr.action == "SET_UP_BIG_DOLL" then return "_LookGiantDecoText" end
  return "_LookAdorableDecoText"
end

-- ------------------------------------------------------------ the game

local function engine() return require("src.core.gen2.Decorations") end
local function attrOf(id)
  local cart = HouseDecor.CART_PIECES[id]
  if cart then return cart end
  if type(id) ~= "number" then return nil end
  return engine().attributes(id)
end
HouseDecor.attrOf = attrOf

-- A piece's name, the cart's or the engine's.
function HouseDecor.name(id)
  local cart = HouseDecor.CART_PIECES[id]
  if cart then return cart.name end
  return engine().name(id)
end

-- Whether the save owns `id`: a cart piece by its upgrade, a decoration by
-- the engine's flag.
function HouseDecor.owns(events, save, id)
  local cart = HouseDecor.CART_PIECES[id]
  if cart and cart.owned then return cart.owned(save) end
  if cart then return require(ROOT .. "HouseServices").has(save, cart.upgrade) end
  return engine().owns(events, id)
end

-- The decorating mode's categories: the engine's, then one per cart
-- category (in CART_PIECES' sorted order).
function HouseDecor.categories(base)
  local out = {}
  for i, c in ipairs(base or {}) do out[i] = c end
  local ids = {}
  for id in pairs(HouseDecor.CART_PIECES) do ids[#ids + 1] = id end
  -- In the table's order (`order`), then by id.
  table.sort(ids, function(a, b)
    local oa, ob = HouseDecor.CART_PIECES[a].order or 0, HouseDecor.CART_PIECES[b].order or 0
    if oa ~= ob then return oa < ob end
    return a < b
  end)
  local byLabel = {}
  for _, id in ipairs(ids) do
    local label = HouseDecor.CART_PIECES[id].category
    byLabel[label] = byLabel[label] or { label = label, members = {} }
    table.insert(byLabel[label].members, id)
  end
  local seen = {}
  for _, label in ipairs(HouseDecor.CART_CATEGORIES) do
    if byLabel[label] then out[#out + 1] = byLabel[label] seen[label] = true end
  end
  local rest = {}
  for label in pairs(byLabel) do if not seen[label] then rest[#rest + 1] = label end end
  table.sort(rest)
  for _, label in ipairs(rest) do out[#out + 1] = byLabel[label] end
  return out
end

HouseDecor.state = {}

-- The room as loaded: the block pieces painted.  Returns how many blocks.
function HouseDecor.paint(world, layout)
  local n = 0
  for _, b in ipairs(HouseDecor.blocks(layout, attrOf)) do
    if world:changeBlock(b.x, b.y, b.block) then n = n + 1 end
  end
  return n
end

-- The DailyObjects provider: the floor pieces in the house's room.
function HouseDecor.provider(House)
  return function(world, mapId)
    if mapId ~= House.ROOM then return nil end
    local game = world and world.game
    local save = game and game.save
    if not (save and House.owned(save)) then return nil end
    local data = game.data
    local sprites = data and (rawget(data, "gen2Sprites") or data.sprites)
    local order = world.constants and world.constants.spriteOrder
    local notes = require(ROOT .. "Decorations").state.notes or {}
    local DailyObjects = require(ROOT .. "DailyObjects")
    local list = {}
    local specs = HouseDecor.objects(House.decor(save), attrOf,
      function(byte) return order and order[(byte or 0) + 1] end,
      function(id) return notes[id] and notes[id].species end)
    for _, s in ipairs(specs) do
      local monIcon
      if s.species then
        local def = data and data.pokemon and data.pokemon[s.species]
        monIcon = def and def.index and { species = def.index } or nil
      end
      if s.sprite and (monIcon or s.sprite ~= "SPRITE_MON_ICON") then
        local o = DailyObjects.object({ x = s.x, y = s.y, sprite = s.sprite,
          movement = s.big and "BIGDOLL" or "STILL", scriptKey = HouseDecor.PREFIX .. s.index,
          monIcon = monIcon, tag = "housedecor" }, sprites)
        -- On a table: in 3D its card stands on the table's top
        -- (compat/VoxelSeats.lua).
        o.cartOnTop = s.onTop
        list[#list + 1] = o
      end
    end
    HouseDecor.state.objects = specs
    return list
  end
end

function HouseDecor.apply(mod, link, House, Log)
  local game = mod.game
  local data = game and game.data
  local DailyObjects = require(ROOT .. "DailyObjects")
  DailyObjects.install()
  DailyObjects.register("housedecor", HouseDecor.provider(House))
  if data and data.gen2Scripts then
    for i = 1, HouseDecor.LIMITS.floor do
      data.gen2Scripts[HouseDecor.PREFIX .. i] = { { op = "opentext" }, { op = HouseDecor.OP, piece = i },
        { op = "closetext" }, { op = "end" } }
    end
  end
  if link and link.OWN then
    link.OWN[HouseDecor.OP] = function(nextOp, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local spec = HouseDecor.state.objects and cmd and HouseDecor.state.objects[cmd.piece]
      if not (vm and spec) then return nil end
      local use = HouseDecor.USE[spec.id]
      if use then
        HouseDecor.state.last = spec.id
        return use(vm, ctx, nextOp, link)
      end
      local RomLines = require(ROOT .. "RomLines")
      local attr = attrOf(spec.id)
      local line = RomLines.line(HouseDecor.lineFor(attr))
      local text = RomLines.fill(line, engine().name(spec.id))
      HouseDecor.state.last = text
      vm:showRaw(text)
      return nil
    end
  end
  if Log then Log.say("house decor: %d floor cells, anchors for %d posters, a carpet",
    (function() local n = 0 for _ in pairs(HouseDecor.allowed) do n = n + 1 end return n end)(),
    #HouseDecor.ANCHORS.poster) end
  return true
end

return HouseDecor
