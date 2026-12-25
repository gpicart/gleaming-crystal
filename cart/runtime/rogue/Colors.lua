-- The colours of Trial Isle's two buildings.
--
-- The island is Lucky Island's map with Indigo Plateau's building pasted on
-- it (Rogue.lua, Annex.lua).  Since 3.3.0 that building has colours of its
-- own (a special palette of Indigo Plateau's map), which on another map
-- would turn the sea gray.  So each paste gets palettes of its own, as a map
-- with two roofs has (PaletteSwaps.lua): the tiles inside its rectangle wear
-- Indigo Plateau's, the rest of the island keeps the island's.  The grass
-- is the island's everywhere.
local ROOT = ((...) or "cart.runtime.rogue.Colors"):gsub("rogue%.Colors$", "")
local MapPalettes = require(ROOT .. "MapPalettes")

local Colors = {}

-- PaletteSwaps' order of a target's palettes, the overcast four after them.
Colors.PERIODS = { "MORN", "DAY", "NITE", "EVE" }

-- The eight sets of a special rule's source for one of its slots.
local function byPeriod(source, slot)
  local out = {}
  for _, sets in ipairs({ source, source.overcast or source }) do
    for _, period in ipairs(Colors.PERIODS) do out[#out + 1] = (sets[period] or sets.DAY)[slot] end
  end
  return out
end

-- What the source map wears: { palette (0-based), inside } for each of its
-- special palettes but the grass, and its group's roof.
local function targets(pal, source)
  local rule = MapPalettes.specialRule(pal, source, "DAY")
  local sets = rule and rule.source and (pal.specialSources or {})[rule.source]
  if not (sets and sets.DAY) then return {} end
  local out = { { palette = pal.roofSlot - 1, inside = { roof = source.group } } }
  for i = 1, #sets.DAY do
    local slot = rule.first + i - 1
    if slot ~= MapPalettes.GREEN_SLOT then
      out[#out + 1] = { palette = slot - 1, inside = { palettes = byPeriod(sets, i) } }
    end
  end
  return out
end

-- Dresses `def` where `paste` put blocks of `source`.  `pal` is Polished's
-- palette table.  Returns how many palettes went in.
function Colors.dress(def, source, paste, pal)
  if not (def and source and pal) then return 0 end
  local list = targets(pal, source)
  def.cartSwaps = def.cartSwaps or {}
  for _, t in ipairs(list) do
    def.cartSwaps[#def.cartSwaps + 1] = { palette = t.palette, inside = t.inside,
      x = { paste.toX * 2, (paste.toX + paste.w) * 2 }, y = { paste.toY * 2, (paste.toY + paste.h) * 2 } }
  end
  return #list
end

return Colors
