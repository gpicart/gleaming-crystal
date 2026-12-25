-- Colours by place on the map (`usepaletteswap`, new in Polished 3.3.0).
--
-- The console has eight background palettes, so a map with a red roof and a
-- purple one swaps a palette while the player walks between them: each row
-- of the map's callback names a rectangle of the player's cells, a palette,
-- and its colours with the player outside and inside.  On the console's
-- small screen the change is never seen.
--
-- Here the whole neighbourhood is on screen at once, so the rectangle is the
-- tiles': those inside wear the inside colours, always, and the rest of the
-- map the outside ones.  Nothing changes while the player walks, and the
-- `usepaletteswap` command itself has nothing left to do.
--
--   MapPalettes.bgSet   calls `base` on the map's eight palettes and then
--                       `extend`, which adds one more for each row (9 on)
--   World.bakeMapChunk  the tiles inside are painted again with theirs
--   World.animCellsRange, World.bgTileAttrAt
--                       the same for animated tiles and for the tiles drawn
--                       over people
--
-- Patches of engine modules: docs/dev/cart-seams.md.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local PaletteSwaps = {}

PaletteSwaps.OP = "usepaletteswap"
PaletteSwaps.BASE = 8        -- the console's palettes; a row's own come after
PaletteSwaps.OPEN = 255      -- a side of the rectangle without an end
local PERIODS = { MORN = 1, DAY = 2, NITE = 3, EVE = 4 }
local CELL = 16

-- The rows of a map's callbacks, or nil.
function PaletteSwaps.find(def, scripts)
  for _, callback in ipairs(def.callbacks or {}) do
    local list = scripts[callback.scriptKey]
    for _, row in ipairs(type(list) == "table" and list or {}) do
      if type(row) == "table" and row.op == PaletteSwaps.OP then return row.swaps end
    end
  end
  return nil
end

local function open(range) return range[1] == 0 and range[2] == PaletteSwaps.OPEN end

-- A map whose rectangle has no ends wears the inside colours everywhere.
function PaletteSwaps.everywhere(swap) return open(swap.x) and open(swap.y) end

-- Notes on every map def its rows (`cartSwaps`); returns how many maps.
function PaletteSwaps.install(maps, scripts)
  local n = 0
  for _, def in pairs(maps or {}) do
    local swaps = type(def) == "table" and PaletteSwaps.find(def, scripts or {})
    if swaps and #swaps > 0 then
      def.cartSwaps = swaps
      n = n + 1
    end
  end
  return n
end

local function within(range, cell)
  return cell >= range[1] and (range[2] == PaletteSwaps.OPEN or cell < range[2])
end

-- The palette of a tile at map pixels (px, py) whose own is `slot`.
function PaletteSwaps.slotAt(swaps, slot, px, py)
  local cx, cy = math.floor(px / CELL), math.floor(py / CELL)
  for i, swap in ipairs(swaps) do
    if swap.palette + 1 == slot and swap.inside and not PaletteSwaps.everywhere(swap)
      and within(swap.x, cx) and within(swap.y, cy) then
      return PaletteSwaps.BASE + i
    end
  end
  return slot
end

--------------------------------------------------------------------------
-- The colours
--------------------------------------------------------------------------

local function copyColor(c) return { c[1], c[2], c[3] } end

local function copy4(colors)
  local out = {}
  for i = 1, 4 do out[i] = copyColor(colors[i]) end
  return out
end

-- SwapColorPalette.  `look`: pal, set (the map's), slot, daytime, overcast
-- and roofPair(group).
function PaletteSwaps.colors(target, look)
  if target.palettes then
    local list = target.palettes[(PERIODS[look.daytime] or PERIODS.DAY) + (look.overcast and 4 or 0)]
    return list and copy4(list)
  elseif target.bg then
    return copy4(look.set[target.bg + 1])
  end
  local pair = look.roofPair(target.roof)
  local out = copy4(look.set[look.slot])
  if pair then out[2], out[3] = copyColor(pair[1]), copyColor(pair[2]) end
  return out
end

local function each(swaps, look, visit)
  for i, swap in ipairs(swaps or {}) do
    look.slot = swap.palette + 1
    visit(i, swap)
  end
end

-- The outside colours, over the map's own eight.
function PaletteSwaps.base(swaps, look)
  each(swaps, look, function(_, swap)
    local target = PaletteSwaps.everywhere(swap) and swap.inside or swap.outside
    local own = target and target.bg == swap.palette
    if target and not own then look.set[look.slot] = PaletteSwaps.colors(target, look) or look.set[look.slot] end
  end)
end

-- The inside colours, each in a slot of its own.
function PaletteSwaps.extend(swaps, look)
  each(swaps, look, function(i, swap)
    look.set[PaletteSwaps.BASE + i] = swap.inside and PaletteSwaps.colors(swap.inside, look)
      or copy4(look.set[look.slot])
  end)
end

--------------------------------------------------------------------------
-- The engine's drawing
--------------------------------------------------------------------------

-- Every tile that changes palette: visit(slot, tile, x, y).  `slotOf(tile)`
-- is its own; `blockOf(block, border)` the block to draw (BorderFill's rule).
function PaletteSwaps.tiles(map, tileset, slotOf, blockOf, visit)
  local swaps = map.def.cartSwaps
  for index = 0, map.width * map.height - 1 do
    local block = tileset.blocks[(blockOf(map.blocks[index + 1], map.borderBlock) or 0) + 1]
    local bx, by = index % map.width * 32, math.floor(index / map.width) * 32
    for i = 0, block and 15 or -1 do
      local tile = block[i + 1] or 0
      local x, y = bx + i % 4 * 8, by + math.floor(i / 4) * 8
      local own = slotOf(tile)
      local slot = PaletteSwaps.slotAt(swaps, own, x, y)
      if slot ~= own then visit(slot, tile, x, y) end
    end
  end
end

local function repaint(job, TileAttrs, GbcPalette)
  local perRow = job.tileset.tilesPerRow or 16
  local bySlot = {}
  local function slotOf(tile) return TileAttrs.paletteSlot(job.tileset, tile) end
  PaletteSwaps.tiles(job.map, job.tileset, slotOf, require("src.world.gen2.BorderFill").blockFor,
    function(slot, tile, x, y)
      bySlot[slot] = bySlot[slot] or {}
      table.insert(bySlot[slot], { tile, x, y })
    end)
  job.canvas:renderTo(function()
    love.graphics.push()
    love.graphics.origin()
    love.graphics.setColor(1, 1, 1, 1)
    for slot, list in pairs(bySlot) do
      GbcPalette.with(job.bgSet[slot], function()
        for _, t in ipairs(list) do
          local attr = TileAttrs.forTile(job.tileset, t[1])
          TileAttrs.drawFlippedTile(job.atlas, TileAttrs.quadFor(job.atlas, t[1], attr, perRow, job.quads), t[2], t[3],
            attr)
        end
      end)
    end
    love.graphics.pop()
  end)
end

-- Moves the animated cells inside a rectangle to a list with its palette.
function PaletteSwaps.splitCells(lists, swaps)
  local moved = {}
  for _, list in pairs(lists) do
    local kept = {}
    for i = 1, #list.cells, 2 do
      local x, y = list.cells[i], list.cells[i + 1]
      local slot = PaletteSwaps.slotAt(swaps, list.slot, x, y)
      local into = kept
      if slot ~= list.slot then
        local key = list.tile .. "@" .. slot
        local other = lists[key] or moved[key]
        if not other then
          other = { layer = list.layer, tile = list.tile, slot = slot, cells = {} }
          moved[key] = other
        end
        into = other.cells
      end
      into[#into + 1], into[#into + 2] = x, y
    end
    list.cells = kept
  end
  for key, list in pairs(moved) do lists[key] = list end
  return lists
end

-- A tile's record with another palette; one for each record and palette.
local recoloured = setmetatable({}, { __mode = "k" })
function PaletteSwaps.withSlot(info, slot)
  local bySlot = recoloured[info]
  if not bySlot then
    bySlot = {}
    recoloured[info] = bySlot
  end
  if not bySlot[slot] then
    local attr = {}
    for k, v in pairs(info.attr) do attr[k] = v end
    attr.palette = slot
    bySlot[slot] = { tileId = info.tileId, rawTileId = info.rawTileId, attr = attr }
  end
  return bySlot[slot]
end

local function swapsOf(map) return map and map.def and map.def.cartSwaps end

-- The command, once its rows are on the map: nothing is left to do.
function PaletteSwaps.installCommand(OWN)
  OWN[PaletteSwaps.OP] = function() return nil end
end

function PaletteSwaps.patchWorld(World)
  local TileAttrs = require("src.world.gen2.TileAttrs")
  local GbcPalette = require("src.render.GbcPalette")
  local bake = Patch.original(World, "bakeMapChunk")
  Patch.wrap(World, "bakeMapChunk", function(self, job, ...)
    local done, tiles = bake(self, job, ...)
    local swaps = swapsOf(job.map)
    if done and swaps and job.colored and job.crystal then repaint(job, TileAttrs, GbcPalette) end
    return done, tiles
  end)
  local cells = Patch.original(World, "animCellsRange")
  Patch.wrap(World, "animCellsRange", function(self, map, ...)
    local out = cells(self, map, ...)
    local swaps = swapsOf(map)
    return out and swaps and PaletteSwaps.splitCells(out, swaps) or out
  end)
  local attrAt = Patch.original(World, "bgTileAttrAt")
  Patch.wrap(World, "bgTileAttrAt", function(self, map, tileset, mx, my)
    local info = attrAt(self, map, tileset, mx, my)
    local swaps = info and swapsOf(map)
    local slot = swaps and PaletteSwaps.slotAt(swaps, info.attr.palette, mx, my)
    if slot and slot ~= info.attr.palette then return PaletteSwaps.withSlot(info, slot) end
    return info
  end)
end

return PaletteSwaps
