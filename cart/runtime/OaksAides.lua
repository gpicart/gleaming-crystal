-- Prof. Oak's aides: the gift that changed.
--
-- Polished's four aides give an item for a number of species caught: the
-- Exp. Share for 15 (the Ilex Forest gate), the Linking Cord for 30 (the
-- Route 38 gate by Ecruteak), the Macho Brace for 45 (the Cliff Edge gate)
-- and the Lucky Egg for 60 (Blackthorn's Pokemon Center).  The cart has no
-- use for the Linking Cord (Evolutions.lua: its rows evolve at level 37 and
-- the Cord does nothing from the bag), so the Route 38 aide gives a Soothe
-- Bell (gpicart, 2026-11-18): Ecruteak is the friendship town, and the
-- aide's "may help them evolve" stays true.
--
-- The aide's script is the ROM's (ProfOaksAide2Script).  This pass changes
-- the item of its `verbosegiveitem` row, found by the item it gives, and
-- the line that explains it (the text after its .Explain), only
-- while that line still names the Linking Cord.  Running it twice changes
-- nothing.
local PLACE = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "RomPlaces").keys
local OaksAides = {}

OaksAides.SWAPS = {
  {
    from = "LINKING_CORD", to = "SOOTHE_BELL",
    -- The ROM's line names the item it replaces.
    text = PLACE["ProfOaksAide2Script.Explain#1"], names = "Linking Cord",
    line = "That Soothe Bell\ncalms the Pokémon\fthat holds it, so\nit grows fond of\f"
      .. "you faster. Some\nevolve that way!\fUse it to com-\nplete the Pokédex!{DONE}",
  },
}

local GIVES = { verbosegiveitem = true, giveitem = true }

-- `scripts`: the cache's scripts (key -> rows); `texts`: its text table;
-- `items`: Polished's items by id, each with its `index` (the number a
-- script carries).  Returns how many rows and lines changed.
function OaksAides.apply(scripts, texts, items)
  local rows, lines = 0, 0
  if type(scripts) ~= "table" or type(items) ~= "table" then return rows, lines end
  for _, swap in ipairs(OaksAides.SWAPS) do
    local from = type(items[swap.from]) == "table" and items[swap.from].index
    local to = type(items[swap.to]) == "table" and items[swap.to].index
    if from and to then
      for _, list in pairs(scripts) do
        if type(list) == "table" then
          for _, row in ipairs(list) do
            if type(row) == "table" and GIVES[row.op] and row.item == from then
              row.item = to
              if type(row.args) == "table" and row.args[1] == from then row.args[1] = to end
              rows = rows + 1
            end
          end
        end
      end
    end
    local old = type(texts) == "table" and texts[swap.text]
    if type(old) == "string" and old:find(swap.names, 1, true) then
      texts[swap.text] = swap.line
      lines = lines + 1
    end
  end
  return rows, lines
end

return OaksAides
