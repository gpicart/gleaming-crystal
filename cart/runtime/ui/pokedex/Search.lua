-- The Pokedex's search page (engine/pokedex/pokedex.asm: Pokedex_Search,
-- Pokedex_GetSearchResults; docs/dev/pokedex-plan.md, PR 5).  Plain
-- Lua, tested without LOVE.
--
--   the fields   wPokedex_Search: the order (by Number, by Name), two types,
--                two egg groups, a body colour and a body shape, each 0 for
--                "----".  LEFT and RIGHT cycle the field under the cursor
--                with wrap over every value (the ROM's .SearchOptionRanges
--                left the last egg group, colour and shape out of reach;
--                the restyle's decision 7 reaches them; the types already
--                reached Fairy, ??? stays out); UP and DOWN move over the
--                seven fields and the Search button with wrap; A on a
--                field is RIGHT; SELECT clears the fields; A on the button
--                or START searches
--   the page     pokedex/SearchView.lua (docs/dev/pokedex-restyle-plan.md,
--                PR 3); the Slowpoke reads for 81 frames while a search runs
--   the results  every species in the search's order (by Number: the dex
--                mode's; by Name: A to Z), packed with no gaps: a caught
--                form that matches (its own types and egg groups, its body
--                colour and shape) ends the species' walk; a caught form
--                that does not match is skipped and the walk goes on; a
--                seen form is listed only by a search with every field
--                "----".  A later form of the same species takes the slot
--                of an earlier one.
local Search = {}

Search.FIELDS = { "order", "type1", "type2", "group1", "group2", "color", "shape" }
Search.START = #Search.FIELDS -- the cursor's place on the Search button
Search.ROWS = #Search.FIELDS + 1
Search.WAIT = 81

function Search.fresh()
  local fields = {}
  for i = 1, #Search.FIELDS do fields[i] = 0 end
  return fields
end

-- The fields' ranges, from the constants the cache carries: every value
-- of each (decision 7; the types end before UNKNOWN_T, ???).
function Search.ranges(consts)
  consts = consts or {}
  local types = 0
  for _, index in pairs(consts.types or {}) do types = math.max(types, index + 1) end
  if (consts.types or {}).UNKNOWN_T == types - 1 then types = types - 1 end
  local groups = #(consts.eggGroupOrder or {})
  return { 2, types + 1, types + 1, math.max(groups, 1), math.max(groups, 1),
    #(consts.bodyColorOrder or {}) + 1, #(consts.shapeOrder or {}) + 1 }
end

function Search.isNull(fields)
  for i = 2, #Search.FIELDS do
    if (fields[i] or 0) ~= 0 then return false end
  end
  return true
end

-- LEFT (-1) or RIGHT (+1) on field `row` (0-based).  False on the button.
function Search.cycle(fields, row, delta, ranges)
  if row >= Search.START then return false end
  local i = row + 1
  local range = ranges[i] or 1
  fields[i] = ((fields[i] or 0) + delta) % range
  return true
end

function Search.moveCursor(row, delta)
  return (row + delta) % Search.ROWS
end

-- The values a field selects, as the base data and the body data name them.
function Search.typeName(consts, value)
  if value == 0 then return nil end
  for name, index in pairs((consts or {}).types or {}) do
    if index == value - 1 then return name end
  end
  return nil
end

function Search.groupName(consts, value)
  if value == 0 then return nil end
  return ((consts or {}).eggGroupOrder or {})[value + 1]
end

function Search.colorName(consts, value)
  if value == 0 then return nil end
  return ((consts or {}).bodyColorOrder or {})[value]
end

function Search.shapeName(consts, value)
  if value == 0 then return nil end
  return ((consts or {}).shapeOrder or {})[value]
end

-- The matcher of .SpeciesCallback for one search.  `record(species, form)`
-- gives { types = { t1, t2 }, groups = { g1, g2 }, color, shape }.
function Search.matcher(consts, fields, record)
  local wantTypes = { Search.typeName(consts, fields[2]), Search.typeName(consts, fields[3]) }
  local wantGroups = { Search.groupName(consts, fields[4]), Search.groupName(consts, fields[5]) }
  local color, shape = Search.colorName(consts, fields[6]), Search.shapeName(consts, fields[7])
  return function(species, form)
    local r = record(species, form) or {}
    local types, groups = r.types or {}, r.groups or {}
    for i = 1, 2 do
      local t = wantTypes[i]
      if fields[i + 1] ~= 0 and not (t and (types[1] == t or types[2] == t)) then return false end
      local g = wantGroups[i]
      if fields[i + 3] ~= 0 and not (g and (groups[1] == g or groups[2] == g)) then return false end
    end
    if fields[6] ~= 0 and r.color ~= color then return false end
    if fields[7] ~= 0 and r.shape ~= shape then return false end
    return true
  end
end

-- Pokedex_GetSearchResults into a DexList list: info as DexList.build's,
-- `order` the walk's mode, `numbering` the mode the numbers print in.
function Search.results(info, order, numbering, null, match)
  local list = { mode = numbering, mons = {}, seen = 0, owned = 0, final = 0, search = true }
  local final = 1
  local function append(species, form, caught)
    local at = list.mons[final]
    if at and at.species ~= species then
      final = final + 1
    end
    list.mons[final] = { species = species, form = form, caught = caught }
    list.final = final
  end
  for _, species in ipairs(info.order(order) or {}) do
    local forms = { 1 }
    for _, f in ipairs(info.forms(species) or {}) do forms[#forms + 1] = f end
    for _, form in ipairs(forms) do
      local status = info.status(species, form)
      if status == "caught" then
        if match(species, form) then
          append(species, form, true)
          break
        end
      elseif status and null then
        append(species, form, false)
      end
    end
  end
  local last = math.max(list.final - 1, 0)
  list.rows = math.floor(last / 5) + 1
  list.lastCol = last % 5 + 1
  return list
end

-- The Results count Pokedex_Main prints: (rows - 1) * 5 + last column.
function Search.count(list)
  if not list or list.final == 0 then return 0 end
  return (list.rows - 1) * 5 + list.lastCol
end

return Search
