-- MOVESETS GLEAMING, the line's moves (docs/dev/inherited-moves-plan.md):
-- an evolved Pokemon of the player's can still learn the level-up moves of
-- its pre-evolutions.
--
-- Under GLEAMING a species' full list is its own rows plus every row of its
-- ancestors whose move it has no row of its own for, at the level of the
-- nearest ancestor that learns it.  The ancestors are read from the
-- evolution rows, forms included (Alolan Sandslash's parent is Alolan
-- Sandshrew; Alolan Raichu's is Pikachu, as Pikachu's ODD_SOUVENIR row
-- says), ancestors only: Vileplume gets nothing from Bellossom.  The
-- ancestors' lists are the ones in use (EarlyMoves.lua has already put the
-- GLEAMING lists on them), so an evolved mon is offered a move at the level
-- its pre-evolution gets it under GLEAMING.
--
-- The full list is never put on `levelMoves`: that list is what a new wild,
-- trainer or gift mon is built from (Mon.movesAtLevel, its last four rows),
-- and the inherited rows would push the evolved mon's own level-1 moves out.
-- Only the player's readers ask for it: the level-up offer (Forms' wrap of
-- Mon.gainExperience), the Rare Candy and the Day Care's levels (wrapped
-- here), RELEARN and the Move Maniac (Relearn.movesFor), the Candy Jar and
-- the Pokedex's Moves page.  Under POLISHED every one of them reads
-- `levelMoves` as before.
--
-- Nothing is stored on the mon or in the save: the line is the species'.
local MODULE = ...
local PREFIX = (MODULE or "cart.runtime.InheritedMoves"):match("^(.-)[^%.]+$")
local EarlyMoves = require(PREFIX .. "EarlyMoves")
local Patch = require(PREFIX .. "Patch")

local InheritedMoves = {}

-- The mode that adds the line's rows (Options' `movesets` value).
InheritedMoves.MODE = "gleaming"

-- ------------------------------------------------------------ the rule

-- The rows taken from the ancestors: `own` is the species' list, `ancestors`
-- the ancestors' lists, nearest first.  Each row whose move is in neither
-- `own` nor a nearer ancestor's list (nor earlier in the same list) is taken
-- once, as { level, move, depth, index }.
function InheritedMoves.taken(own, ancestors)
  local have = {}
  for _, row in ipairs(own or {}) do
    if row.move then have[row.move] = true end
  end
  local out = {}
  for depth, rows in ipairs(ancestors or {}) do
    local mine = {}
    for i, row in ipairs(rows or {}) do
      if row.move and not have[row.move] and not mine[row.move] then
        mine[row.move] = true
        out[#out + 1] = { level = row.level or 1, move = row.move, depth = depth, index = i }
      end
    end
    for move in pairs(mine) do have[move] = true end
  end
  return out
end

-- The full list: a new list of new rows { level, move }, sorted by level;
-- on a tie the species' own rows first, then the nearer ancestor's, each in
-- its list's order.  `own` and the ancestors' lists are not changed.
function InheritedMoves.rule(own, ancestors)
  local keyed = {}
  for i, row in ipairs(own or {}) do
    keyed[#keyed + 1] = { level = row.level or 1, depth = 0, index = i, move = row.move }
  end
  for _, row in ipairs(InheritedMoves.taken(own, ancestors)) do keyed[#keyed + 1] = row end
  table.sort(keyed, function(a, b)
    if a.level ~= b.level then return a.level < b.level end
    if a.depth ~= b.depth then return a.depth < b.depth end
    return a.index < b.index
  end)
  local out = {}
  for k, row in ipairs(keyed) do out[k] = { level = row.level, move = row.move } end
  return out
end

-- ------------------------------------------------------------ the line

-- A learnset's key: "SPECIES", or "SPECIES/FORM" for a variant form with a
-- learnset of its own (any other form reads its species' list).
local function keyOf(pokemon, species, form)
  local mon = pokemon and pokemon[species]
  local rec = form and type(mon) == "table" and type(mon.forms) == "table" and mon.forms[form]
  if type(rec) == "table" and rec.kind == "variant" and rec.levelMoves then
    return species .. "/" .. form, species, form
  end
  return species, species, nil
end
InheritedMoves.keyOf = keyOf

-- The parents of each learnset, from `pokemon` (the cache's pokemon table,
-- or the engine's species records: an evolution row's `into` and, on the
-- cache's, its `formName`).  key -> { { key, species, form, index } }.
function InheritedMoves.index(pokemon)
  local parents = {}
  local function add(species, form, index, evolutions)
    local from = keyOf(pokemon, species, form)
    for _, evo in ipairs(evolutions or {}) do
      if evo.into and pokemon[evo.into] then
        local child = keyOf(pokemon, evo.into, evo.formName)
        if child ~= from then
          local list = parents[child] or {}
          parents[child] = list
          local dup = false
          for _, p in ipairs(list) do if p.key == from then dup = true end end
          if not dup then
            list[#list + 1] = { key = from, species = species, form = form, index = index or 0 }
          end
        end
      end
    end
  end
  for species, mon in pairs(pokemon or {}) do
    if type(mon) == "table" then
      local index = tonumber(mon.index) or tonumber(mon.dex) or 0
      add(species, nil, index, mon.evolutions)
      for name, rec in pairs(type(mon.forms) == "table" and mon.forms or {}) do
        if type(rec) == "table" and rec.kind == "variant" then add(species, name, index, rec.evolutions) end
      end
    end
  end
  for _, list in pairs(parents) do
    table.sort(list, function(a, b)
      if a.index ~= b.index then return a.index < b.index end
      return a.key < b.key
    end)
  end
  return parents
end

-- The ancestors of `key`, nearest first: { key, species, form, depth }.  A
-- learnset already met stops the walk (a loop in the rows ends).
function InheritedMoves.ancestors(parents, key)
  local out, seen = {}, { [key] = true }
  local frontier, depth = { key }, 0
  while #frontier > 0 do
    depth = depth + 1
    local nextFrontier = {}
    for _, k in ipairs(frontier) do
      for _, p in ipairs((parents and parents[k]) or {}) do
        if not seen[p.key] then
          seen[p.key] = true
          out[#out + 1] = { key = p.key, species = p.species, form = p.form, depth = depth }
          nextFrontier[#nextFrontier + 1] = p.key
        end
      end
    end
    frontier = nextFrontier
  end
  return out
end

-- ------------------------------------------------------------ the runtime

InheritedMoves.state = {
  pokemon = nil,   -- the table the index was built from (forms' kinds)
  parents = nil,   -- InheritedMoves.index's
  full = setmetatable({}, { __mode = "k" }),  -- def -> { gen, rows }
  defs = setmetatable({}, { __mode = "k" }),  -- def -> { gen, def } (the full-list record)
}

function InheritedMoves.setIndex(pokemon)
  local st = InheritedMoves.state
  st.pokemon = pokemon
  st.parents = pokemon and InheritedMoves.index(pokemon) or nil
end

function InheritedMoves.active()
  return EarlyMoves.state.mode == InheritedMoves.MODE
end

local function Forms() return require(PREFIX .. "Forms") end

-- The record a learnset is read from: a variant form's with its own rows,
-- else the species'.
local function recordOf(data, species, form)
  local base = data and data.pokemon and data.pokemon[species]
  if form then
    local def = Forms().def(data, species, form)
    if def and rawget(def, "levelMoves") then return def end
  end
  return base
end

-- The full list of `species` in `form` under the mode in use: under
-- GLEAMING its own list in use plus its line's rows; otherwise its
-- `levelMoves` itself.
function InheritedMoves.rowsForSpecies(data, species, form)
  local def = recordOf(data, species, form)
  local own = def and def.levelMoves
  if not (def and InheritedMoves.active()) then return own end
  local st = InheritedMoves.state
  local gen = EarlyMoves.state.generation or 0
  local hit = st.full[def]
  if hit and hit.gen == gen and hit.own == own then return hit.rows end
  local key = keyOf(st.pokemon or data.pokemon, species, form)
  local lists = {}
  for _, a in ipairs(InheritedMoves.ancestors(st.parents, key)) do
    local rec = recordOf(data, a.species, a.form)
    if rec and rec.levelMoves then lists[#lists + 1] = rec.levelMoves end
  end
  local rows = #lists > 0 and InheritedMoves.rule(own, lists) or own
  st.full[def] = { gen = gen, own = own, rows = rows }
  return rows
end

-- The full list of a party mon (its form's, else its species').
function InheritedMoves.rowsFor(data, mon)
  if type(mon) ~= "table" then return nil end
  return InheritedMoves.rowsForSpecies(data, mon.species, Forms().of(mon))
end

-- The record a player's mon is read through, with the full list as its
-- `levelMoves` (the mon's form record, or its species', otherwise).
function InheritedMoves.defFor(data, mon)
  local base = Forms().defFor(data, mon)
  if not (base and InheritedMoves.active()) then return base end
  local rows = InheritedMoves.rowsFor(data, mon)
  if rows == nil or rows == base.levelMoves then return base end
  local st = InheritedMoves.state
  local hit = st.defs[base]
  if hit and hit.rows == rows then return hit.def end
  local def = setmetatable({ levelMoves = rows }, { __index = base })
  st.defs[base] = { rows = rows, def = def }
  return def
end

-- `data` with the mon's species answered by its full-list record, for an
-- engine reader that takes the game data (nil: hand `data` on as it is).
function InheritedMoves.dataFor(data, mon)
  if not (data and type(mon) == "table" and InheritedMoves.active()) then return nil end
  local def = InheritedMoves.defFor(data, mon)
  local plain = data.pokemon and data.pokemon[mon.species]
  if not def or def == plain then return nil end
  return Forms().proxy(data, mon.species, def)
end

-- The two engine readers of the player's levels the cart does not wrap
-- elsewhere: the Rare Candy (ItemEffects' rareCandy through useOnMon) and
-- the Day Care's levels (Breeding.learnMovesFromDayCare).  The battle's
-- offer goes through Forms' wrap of Mon.gainExperience.
function InheritedMoves.patch(ItemEffects, Breeding)
  if ItemEffects and ItemEffects.useOnMon and not ItemEffects.cartInheritedMoves then
    ItemEffects.cartInheritedMoves = true
    local useOnMon = Patch.original(ItemEffects, "useOnMon")
    Patch.wrap(ItemEffects, "useOnMon", function(itemId, mon, data, ...)
      if itemId == "RARE_CANDY" then data = InheritedMoves.dataFor(data, mon) or data end
      return useOnMon(itemId, mon, data, ...)
    end)
  end
  if Breeding and Breeding.learnMovesFromDayCare and not Breeding.cartInheritedMoves then
    Breeding.cartInheritedMoves = true
    local learn = Patch.original(Breeding, "learnMovesFromDayCare")
    Patch.wrap(Breeding, "learnMovesFromDayCare", function(data, mon, ...)
      return learn(InheritedMoves.dataFor(data, mon) or data, mon, ...)
    end)
  end
end

-- The wiring: the line from the cache's species (forms on the evolution
-- rows), and the two wraps.
function InheritedMoves.apply(cache, Log)
  local ok, pokemon = pcall(cache.data, cache, "pokemon")
  InheritedMoves.setIndex(ok and pokemon or nil)
  local okI, ItemEffects = Patch.require("src.core.gen2.ItemEffects")
  local okB, Breeding = Patch.require("src.core.gen2.Breeding")
  InheritedMoves.patch(okI and ItemEffects or nil, okB and Breeding or nil)
  if Log then
    local n = 0
    for _ in pairs(InheritedMoves.state.parents or {}) do n = n + 1 end
    Log.say("inherited moves: %d learnsets with a pre-evolution", n)
  end
end

-- Every learnset's rows taken from its line on a ROM cache (`pokemon`, the
-- cache's pokemon table) under POLISHED's lists, as { species, form, move,
-- level, from, fromForm }, in Polished's species order.  For
-- the tests; the game does not use it.  `listOf(rows)` maps a learnset to
-- the list in use; nil keeps the ROM's.
function InheritedMoves.report(pokemon, listOf)
  listOf = listOf or function(rows) return rows end
  local parents = InheritedMoves.index(pokemon)
  local function rowsOf(species, form)
    local mon = pokemon[species]
    local rec = form and mon.forms and mon.forms[form]
    return listOf((rec and rec.levelMoves) or mon.levelMoves or {})
  end
  local ids = {}
  for id, mon in pairs(pokemon or {}) do
    if type(mon) == "table" and mon.levelMoves and mon.index then ids[#ids + 1] = id end
  end
  table.sort(ids, function(a, b) return pokemon[a].index < pokemon[b].index end)
  local out = {}
  local function add(species, form)
    local key = keyOf(pokemon, species, form)
    local anc = InheritedMoves.ancestors(parents, key)
    if #anc == 0 then return end
    local lists = {}
    for i, a in ipairs(anc) do lists[i] = rowsOf(a.species, a.form) end
    for _, t in ipairs(InheritedMoves.taken(rowsOf(species, form), lists)) do
      local a = anc[t.depth]
      out[#out + 1] = { species = species, form = form, move = t.move, level = t.level,
        from = a.species, fromForm = a.form }
    end
  end
  for _, id in ipairs(ids) do
    local mon = pokemon[id]
    add(id, nil)
    local forms = {}
    for name, rec in pairs(mon.forms or {}) do
      if type(rec) == "table" and rec.kind == "variant" and rec.levelMoves then forms[#forms + 1] = name end
    end
    table.sort(forms)
    for _, name in ipairs(forms) do add(id, name) end
  end
  return out
end

return InheritedMoves
