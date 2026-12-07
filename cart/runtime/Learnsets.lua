-- MOVESETS GLEAMING's own level-up lists, written whole: one table for
-- every list the cart writes (docs/dev/learnset-audit-plan.md, decision 1).
--
-- The lists live in data files under learnsets/, one per batch of the plan
-- (Starters.lua first, from docs/dev/starter-movesets-plan.md; then the
-- batches A to E).  Under GLEAMING, EarlyMoves.pick puts a list from here on
-- the species' or the form's `levelMoves` in place of the ROM's; the few
-- species with no list here (Ditto, Unown, Wobbuffet, Wynaut) keep the
-- ROM's rows.  Under POLISHED every list is the ROM's.
--
-- A data file returns { LINES = {...}, FORMS = {...} }:
--   * LINES: each line's species, first stage first, and its rows as
--     { move, level at stage 1, level at stage 2, ... } (nil: that stage
--     does not learn it).  Rows at the same level keep the order written; a
--     level-1 evolution move comes first, as in the ROM.  A line can name
--     only some of its stages (Pichu, Pikachu, Raichu can be written as a
--     line of two or three).
--   * FORMS: lists written whole for a form with a learnset of its own,
--     keyed "SPECIES/FORM", as { { level, move }, ... }.
-- A learnset may be written in only one place: the build stops on a key met
-- twice.
--
-- The roles of the fully evolved Pokemon, which the lists follow
-- (decision 3), are in learnsets/Roles.lua; the checks of the plan are in
-- tools/learnset_report.lua and the tests.
local PREFIX = ((...) or "cart.runtime.Learnsets"):match("^(.-)[^%.]+$")

local Learnsets = {}

-- No row in any list is above this level (decision 4; 65 for every list,
-- the starters' included: gpicart, 2026-12-02).
Learnsets.MAX_LEVEL = 65

-- The data files, in the order their lists are listed.
Learnsets.SOURCES = { "Starters", "BatchA", "BatchB1", "BatchB2", "BatchCD", "BatchE" }

local function key(species, form)
  return form and (species .. "/" .. form) or species
end
Learnsets.key = key

-- The rows of each stage of `line`, as { [species] = { { level, move } } }.
function Learnsets.lineRows(line)
  local out = {}
  for stage, species in ipairs(line.species) do
    local keyed = {}
    for i, row in ipairs(line.rows) do
      local level = row[stage + 1]
      if level then keyed[#keyed + 1] = { level = level, move = row[1], i = i } end
    end
    table.sort(keyed, function(a, b)
      if a.level ~= b.level then return a.level < b.level end
      return a.i < b.i
    end)
    local rows = {}
    for k, r in ipairs(keyed) do rows[k] = { level = r.level, move = r.move } end
    out[species] = rows
  end
  return out
end

-- Every list from `sources` ({ name = data }, and the order in `order`):
-- key -> rows, and the keys in order as { species, form, source }.
function Learnsets.build(sources, order)
  local lists, keys = {}, {}
  local function put(k, rows, source)
    if lists[k] then error(("learnsets: %s is written twice (%s)"):format(k, source), 0) end
    lists[k] = rows
    local species, form = k:match("^(.-)/(.+)$")
    keys[#keys + 1] = { species = species or k, form = form, source = source }
  end
  for _, name in ipairs(order) do
    local data = sources[name] or {}
    for _, line in ipairs(data.LINES or {}) do
      local rows = Learnsets.lineRows(line)
      for _, species in ipairs(line.species) do put(species, rows[species], name) end
    end
    local forms = {}
    for k in pairs(data.FORMS or {}) do forms[#forms + 1] = k end
    table.sort(forms)
    for _, k in ipairs(forms) do
      local rows = {}
      for i, r in ipairs(data.FORMS[k]) do rows[i] = { level = r[1], move = r[2] } end
      put(k, rows, name)
    end
  end
  return lists, keys
end

-- The cart's own lists, built once.
local built, builtKeys
local function lists()
  if built then return built end
  local sources = {}
  for _, name in ipairs(Learnsets.SOURCES) do
    sources[name] = require(PREFIX .. "learnsets." .. name)
  end
  built, builtKeys = Learnsets.build(sources, Learnsets.SOURCES)
  return built
end

-- Whether `species` in `form` (nil: the plain form) has a list here.
function Learnsets.replaces(species, form)
  return species ~= nil and lists()[key(species, form)] ~= nil
end

-- A new copy of the list of `species` in `form`, or nil.  With `moves` (the
-- game's move table) a move the table lacks is left out, and `onMissing`
-- (when given) hears its name.
function Learnsets.listFor(species, form, moves, onMissing)
  local list = species and lists()[key(species, form)]
  if not list then return nil end
  local out = {}
  for _, row in ipairs(list) do
    if not moves or moves[row.move] then
      out[#out + 1] = { level = row.level, move = row.move }
    elseif onMissing then
      onMissing(row.move)
    end
  end
  return out
end

-- Every list here as { species, form, source }, in the order written.
function Learnsets.keys()
  lists()
  local out = {}
  for i, k in ipairs(builtKeys) do out[i] = { species = k.species, form = k.form, source = k.source } end
  return out
end

-- The data file `species` in `form` is written in, or nil.
function Learnsets.sourceOf(species, form)
  lists()
  local k = key(species, form)
  for _, entry in ipairs(builtKeys) do
    if key(entry.species, entry.form) == k then return entry.source end
  end
  return nil
end

return Learnsets
