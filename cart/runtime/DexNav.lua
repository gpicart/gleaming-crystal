-- The DexNav.  Polished has no DexNav: this is gpicart's
-- (his Gen1Recomp mod area_dexnav_gen2 and gpicart's earlier port's PR C), written
-- again for the cart.  START -> DEXNAV shows what lives on the map, one page
-- per way of meeting it, read from the same tables the encounters roll from,
-- and calls an uncaught one into a battle.
--
--   pages      the land by MORN, DAY, EVE and NITE; SURF; OLD ROD, GOOD ROD
--              and SUPER ROD; HEADBUTT; ROCK SMASH.  A page with no rows is
--              left out, and so is a rod not in the bag.  The land pages are
--              named for the place (DexNav plan, decision 7): "Cave" on a
--              CAVE map, "Floor" on a DUNGEON (the towers, the Ruins'
--              chambers, the Soul House), "Grass" elsewhere and in the two
--              CAVE maps that do have grass (GRASS_IN_CAVE).
--   the rows   one per species, a variant form (Alolan Rattata) a row of its
--              own and a cosmetic form (Magikarp's patterns) grouped with its
--              species; the levels (with WILD SCALING, and the surf's extra
--              0-4); the share of the page; a ball when caught (a variant
--              counts only when that form was caught).
--   shares     grass 30/30/20/10/5/4/1, water 60/30/10 (Encounter.lua); the
--              evening's grass is the day's list 153 times in 256 and the
--              night's the rest (GetTimeOfDayNotEve); a rod's row is its
--              cumulative chance minus the one before, the first plus one
--              (Polished's `<=`, Fishing.pick), the species-0 row Corsola or
--              Staryu by the hour; Headbutt the common list 90 % and the rare
--              10 % (the share of trees across a map, about one in ten rare);
--              Rock Smash its one list.
--   evolved    WILD SCALING evolves a rare slot when the raise crosses the
--              evolution level, a common one 10 levels later
--              (battle/Scaling.lua): with a reference, an entry takes the
--              species the scaling gives it and keeps `base`, so Zubat
--              (slot 3) and Golbat (slot 5) can be two rows.  Surf's 0-4
--              extra levels can cross the level: a water slot is split
--              into one entry per extra level.
--   the call   by what is in front (DexNav plan, decision 4): on foot, the
--              land page of the hour; surfing, SURF; a rod in the bag,
--              surfing or facing water; HEADBUTT facing a Headbutt tree and
--              ROCK SMASH facing a breakable rock, each with a mon that may
--              use the move (the fieldmove.eligibility chain).  A on a row
--              of a page that can be called, caught or not (decision 2): a
--              slot of that row by its weight, the surf boost on SURF, WILD
--              SCALING and its evolution, then the engine's wild battle
--              (World:startBattle, as the Sweet Scent's), no encounter roll
--              and no Repel.  Headbutt and Rock Smash run the engine's own
--              tree and rock (the shake, the smashed rock, the scaling's
--              wraps) with their rolls pinned on that row's species; a tree
--              rolls the list its place gives (common or rare), so a species
--              of the other list is "not on this tree".  SELECT: a callable
--              page with an uncaught row, each page alike, then an uncaught
--              row by its share.
--
-- Not in the contest (the row is not offered).  The engine's mechanisms:
-- the `ui.start_menu.items` hook (the row), the `screens` registry (the
-- screen, ui/DexNavMenu.lua), the `encounter.roll` chain (the call runs
-- through World:rollEncounter with kind "dexnav", so the form hook and the
-- species hooks see it), and the `pokemon.caught` event (the forms caught,
-- save.gleamingDexForms).
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.DexNav"):gsub("DexNav$", "")

local DexNav = {}

DexNav.PAGES = {
  "GRASS_MORN", "GRASS_DAY", "GRASS_EVE", "GRASS_NITE", "SURF",
  "OLD_ROD", "GOOD_ROD", "SUPER_ROD", "HEADBUTT", "ROCK_SMASH",
}
-- The titles, in Polished's mixed case; a land page's first word is the
-- place's (DexNav.landLabel).
DexNav.TITLES = {
  GRASS_MORN = "Grass Morn", GRASS_DAY = "Grass Day", GRASS_EVE = "Grass Eve",
  GRASS_NITE = "Grass Nite", SURF = "Surf", OLD_ROD = "Old Rod", GOOD_ROD = "Good Rod",
  SUPER_ROD = "Super Rod", HEADBUTT = "Headbutt", ROCK_SMASH = "Rock Smash",
}
DexNav.LAND_TOD = { GRASS_MORN = "Morn", GRASS_DAY = "Day", GRASS_EVE = "Eve", GRASS_NITE = "Nite" }
-- CAVE maps in Polished's table whose land is grass (their tilesets are the
-- forest's and the swamp's).
DexNav.GRASS_IN_CAVE = { ILEX_FOREST = true, MURKY_SWAMP = true }
-- SPRITEMOVEDATA_SMASHABLE_ROCK (constants/map_object_constants.asm), the
-- object TryRockSmashFromMenu looks for.
DexNav.SMASHABLE_ROCK = 0x18
DexNav.ROD_KEY = { OLD_ROD = "old", GOOD_ROD = "good", SUPER_ROD = "super" }
DexNav.GRASS_CHANCES = { 30, 30, 20, 10, 5, 4, 1 }
DexNav.WATER_CHANCES = { 60, 30, 10 }
-- GetTimeOfDayNotEve: `cp 60 percent` (153) picks DAY.
DexNav.EVE_DAY = 153
-- ChooseWildEncounter's surf boost: below 35, 65, 85, 95 percent of 255.
DexNav.SURF_BOOST = { 89, 165, 216, 242 }
DexNav.HEADBUTT_RARE = 0.1
DexNav.SAVE_KEY = "gleamingDexForms"

local function Forms() return require(ROOT .. "Forms") end
local function Scaling() return require(ROOT .. "battle.Scaling") end

-- The land's name on a map: "Grass", "Cave" or "Floor".  def: the map's
-- definition ({ id, environment }); mapId names it when def has no id.
function DexNav.landLabel(def, mapId)
  local env = type(def) == "table" and def.environment or nil
  local id = mapId or (type(def) == "table" and def.id) or nil
  if env == "CAVE" and not DexNav.GRASS_IN_CAVE[id] then return "Cave" end
  if env == "DUNGEON" then return "Floor" end
  return "Grass"
end

-- A page's title: a land page with the place's word.
function DexNav.title(id, land)
  local tod = DexNav.LAND_TOD[id]
  if tod then return (land or "Grass") .. " " .. tod end
  return DexNav.TITLES[id]
end
-- 0..n-1.  Tests replace it.
function DexNav.random(n)
  if love and love.math and love.math.random then return love.math.random(0, n - 1) end
  return math.random(0, n - 1)
end

-- The grass list's key for a period: DARK is the night's, EVE has none.
function DexNav.todKey(tod)
  if tod == "DARK" then return "NITE" end
  if tod == "MORN" or tod == "DAY" or tod == "NITE" or tod == "EVE" then return tod end
  return "DAY"
end

-- The surf's extra levels for one byte (0..255).
function DexNav.surfBoost(value)
  for extra, limit in ipairs(DexNav.SURF_BOOST) do
    if value < limit then return extra - 1 end
  end
  return #DexNav.SURF_BOOST
end

-- The share of each extra level, out of 256.
function DexNav.surfShares()
  local out, last = {}, 0
  for i, limit in ipairs(DexNav.SURF_BOOST) do
    out[i - 1] = limit - last
    last = limit
  end
  out[#DexNav.SURF_BOOST] = 256 - last
  return out
end

-- A variant form's row label: the species' name and the form's initial
-- ("RATTATA A" for ALOLAN_FORM).  Cosmetic forms have none.
function DexNav.formInitial(species, form)
  if not form then return nil end
  local name = tostring(form):gsub("^" .. species .. "_", "")
  return name:sub(1, 1)
end

-- ------------------------------------------------------------ the entries
--
-- An entry is one slot of a list: { species, form (a variant's name or
-- nil), level, weight, top (the list's highest level, for WILD SCALING) }.

local function variantOf(species, form)
  if form and Forms().isVariant(species, form) then return form end
  return nil
end

local function grassEntries(src, key, scale)
  local entry = src.tables and src.tables.grass and src.tables.grass[src.mapId]
  local slots = entry and entry.slots and (entry.slots[key] or entry.slots.DAY)
  if not slots then return {} end
  local top = Scaling().highest(slots)
  local out = {}
  for i, slot in ipairs(slots) do
    local chance = DexNav.GRASS_CHANCES[i]
    if chance and slot.species then
      local form = Forms().slotForm({ mapId = src.mapId, terrain = "grass", daytime = key }, i)
      out[#out + 1] = { species = slot.species, form = variantOf(slot.species, form), slotForm = form,
        level = slot.level, weight = chance / 100 * (scale or 1), top = top, terrain = "grass", tod = key, slot = i,
        rare = Scaling().isRareSlot("grass", i) }
    end
  end
  return out
end

local function waterEntries(src)
  local entry = src.tables and src.tables.water and src.tables.water[src.mapId]
  local slots = entry and entry.slots
  if not slots then return {} end
  local top = Scaling().highest(slots)
  local out = {}
  for i, slot in ipairs(slots) do
    local chance = DexNav.WATER_CHANCES[i]
    if chance and slot.species then
      local form = Forms().slotForm({ mapId = src.mapId, terrain = "water" }, i)
      out[#out + 1] = { species = slot.species, form = variantOf(slot.species, form), slotForm = form,
        level = slot.level, weight = chance / 100, top = top, terrain = "water", slot = i, surf = true,
        rare = Scaling().isRareSlot("water", i) }
    end
  end
  return out
end

-- A rod's list: Polished's `<=` on cumulative chances out of 256.
function DexNav.rodEntries(groupRow, rod, tod)
  local list = groupRow and groupRow[rod]
  if not list then return {} end
  local top = Scaling().highest(list)
  local night = require(ROOT .. "Fishing").isNight(tod)
  -- The scaling's hook reads the night as NITE or DARK only.
  local scaleNight = tod == "NITE" or tod == "DARK"
  local out, last = {}, -1
  for _, row in ipairs(list) do
    local chance = math.min(255, tonumber(row.chance) or 0)
    local weight = (chance - last) / 256
    last = math.max(last, chance)
    local slot = row
    if row.species == 0 or row.species == nil then slot = night and row.nite or row.day end
    if weight > 0 and slot and slot.species and slot.species ~= 0 then
      -- The group's form (Rugged Road's Hisuian Qwilfish).
      local form = Forms().fishForm(groupRow.id, slot.species)
      out[#out + 1] = { species = slot.species, form = variantOf(slot.species, form), slotForm = form,
        level = slot.level, weight = weight, top = top, terrain = "water",
        rare = Scaling().isLastEntry(list, slot.species, scaleNight) }
    end
  end
  return out
end

-- A tree set's list, its chance column out of 100.  way: "tree" or
-- "rock"; which: the set's list ("common" or "rare"); set: the whole set
-- (the scaling's last-entry rule reads both lists).  Each entry keeps its
-- span of the 0..99 roll (rollFrom, rollTo), so a call can pin it.
local function treeEntries(list, scale, top, way, which, set, setName)
  local out, run = {}, 0
  for _, row in ipairs(list or {}) do
    local chance = row.chance or 0
    if row.species and chance > 0 then
      local rare = Scaling().isLastEntry(set.common, row.species)
        or (way == "tree" and Scaling().isLastEntry(set.rare, row.species))
      -- The set's form (the Apricorn trees' Hisuian Voltorb).
      local form = Forms().treeForm(setName, row.species)
      out[#out + 1] = { species = row.species, form = variantOf(row.species, form), slotForm = form,
        level = row.level, weight = chance / 100 * scale, top = top,
        terrain = "grass", way = way, list = which, rollFrom = run, rollTo = run + chance, rare = rare }
    end
    run = run + chance
  end
  return out
end

-- WILD SCALING's evolutions (Scaling.wildEvolve): each rare entry takes the
-- species its scaled level gives, `base` the slot's own.  A surf entry is
-- split by its extra levels (DexNav.surfShares), each part with its
-- `boost`.  A target without the slot's variant form drops the form, as the
-- scaling's hook does.  Without a reference or the species table, the
-- entries as they are.
function DexNav.evolveEntries(entries, reference, pokemon, mapId)
  local out = {}
  local S = Scaling()
  local function evolved(e, from, boost, weight)
    local to = S.wildLevel(from, e.top, reference)
    local species = S.wildEvolve(pokemon, e.species, from, to, mapId, e.slotForm, not e.rare)
    local copy = {}
    for k, v in pairs(e) do copy[k] = v end
    copy.base, copy.boost, copy.weight = e.species, boost, weight
    -- The slot's own form, for a call of the base form.
    copy.baseSlotForm, copy.baseForm = e.slotForm, e.form
    if species and species ~= e.species then
      copy.species = species
      if copy.slotForm and not Forms().record(species, copy.slotForm) then
        copy.slotForm, copy.form, copy.dropSlot = nil, nil, true
      end
    end
    return copy
  end
  for _, e in ipairs(entries) do
    local level = tonumber(e.level)
    if not (reference and pokemon and level) then
      out[#out + 1] = e
    elseif e.surf then
      for extra, share in pairs(DexNav.surfShares()) do
        out[#out + 1] = evolved(e, level + extra, extra, e.weight * share / 256)
      end
    else
      out[#out + 1] = evolved(e, level, nil, e.weight)
    end
  end
  return out
end

-- The rows of a page: entries grouped by species and variant form, in the
-- order they first appear.
function DexNav.group(entries, opts)
  opts = opts or {}
  local rows, byKey, total = {}, {}, 0
  for _, e in ipairs(entries) do total = total + e.weight end
  local ref = opts.reference
  for _, e in ipairs(entries) do
    local key = e.species .. "|" .. tostring(e.form or "")
    local row = byKey[key]
    if not row then
      row = { species = e.species, form = e.form, weight = 0, slots = {}, way = e.way }
      byKey[key] = row
      rows[#rows + 1] = row
    end
    row.weight = row.weight + e.weight
    row.slots[#row.slots + 1] = e
    if e.base and e.base ~= e.species then row.evolvedFrom = row.evolvedFrom or e.base end
    local low, high = tonumber(e.level) or 1, tonumber(e.level) or 1
    if e.boost then
      low, high = low + e.boost, high + e.boost
    elseif e.surf then
      high = high + #DexNav.SURF_BOOST
    end
    if ref then
      low = Scaling().wildLevel(low, e.top, ref)
      high = Scaling().wildLevel(high, e.top, ref)
    end
    high = math.min(high, 100)
    row.min = math.min(row.min or low, low)
    row.max = math.max(row.max or high, high)
  end
  for _, row in ipairs(rows) do row.share = total > 0 and row.weight / total or 0 end
  return rows
end

-- Every page of the map.  src: { tables (World:wildTables()), mapId,
-- fishGroup (the group row, swarm resolved), tod, encounters (for the
-- trees and rocks), reference (WILD SCALING's, or nil), pokemon (the
-- species table, for the scaling's evolutions), land (DexNav.landLabel's
-- word) }.  Returns the pages in DexNav.PAGES' order, each { id, title,
-- rows }.
function DexNav.pages(src)
  local built = {}
  local opts = { reference = src.reference }
  for _, key in ipairs({ "MORN", "DAY", "NITE" }) do
    built["GRASS_" .. key] = grassEntries(src, key)
  end
  local eve = {}
  for _, e in ipairs(grassEntries(src, "DAY", DexNav.EVE_DAY / 256)) do eve[#eve + 1] = e end
  for _, e in ipairs(grassEntries(src, "NITE", (256 - DexNav.EVE_DAY) / 256)) do eve[#eve + 1] = e end
  built.GRASS_EVE = eve
  built.SURF = waterEntries(src)
  for page, rod in pairs(DexNav.ROD_KEY) do
    built[page] = DexNav.rodEntries(src.fishGroup, rod, src.tod)
  end
  local enc = src.encounters or src.tables or {}
  local sets = enc.treeSets or {}
  local tree = enc.trees and enc.trees[src.mapId]
  local set = tree and tree ~= "TREEMON_SET_NONE" and sets[tree]
  if set then
    local top = math.max(Scaling().highest(set.common), Scaling().highest(set.rare))
    local list = treeEntries(set.common, 1 - DexNav.HEADBUTT_RARE, top, "tree", "common", set, tree)
    for _, e in ipairs(treeEntries(set.rare, DexNav.HEADBUTT_RARE, top, "tree", "rare", set, tree)) do
      list[#list + 1] = e
    end
    built.HEADBUTT = list
  end
  local rock = enc.rocks and enc.rocks[src.mapId]
  local rset = rock and sets[rock]
  if rset then
    built.ROCK_SMASH = treeEntries(rset.common, 1, Scaling().highest(rset.common), "rock", "common", rset, rock)
  end
  local out = {}
  for _, id in ipairs(DexNav.PAGES) do
    local entries = DexNav.evolveEntries(built[id] or {}, src.reference, src.pokemon, src.mapId)
    local rows = DexNav.group(entries, opts)
    if #rows > 0 then out[#out + 1] = { id = id, title = DexNav.title(id, src.land), rows = rows } end
  end
  return out
end

-- ------------------------------------------------------------ caught

-- Whether a row's mon is caught: the dex's flag for a plain row, the form
-- record (or a mon of that form in the party or a box) for a variant.
function DexNav.isCaught(save, species, form)
  save = save or {}
  local dex = save.pokedex and save.pokedex.caught
  if not form then return dex ~= nil and dex[species] == true end
  local rec = save[DexNav.SAVE_KEY]
  if rec and rec[species] and rec[species][form] then return true end
  local function has(list)
    for _, mon in pairs(list or {}) do
      if type(mon) == "table" and mon.species == species and Forms().of(mon) == form then return true end
    end
    return false
  end
  if has(save.party) then return true end
  for _, box in pairs(save.boxes or {}) do
    if type(box) == "table" and has(box.mons or box) then return true end
  end
  return false
end

function DexNav.recordCatch(save, mon)
  if not (save and type(mon) == "table" and mon.species) then return end
  local form = Forms().of(mon)
  if not (form and Forms().isVariant(mon.species, form)) then return end
  local rec = save[DexNav.SAVE_KEY] or {}
  save[DexNav.SAVE_KEY] = rec
  rec[mon.species] = rec[mon.species] or {}
  rec[mon.species][form] = true
end

function DexNav.markCaught(pages, save)
  for _, page in ipairs(pages) do
    for _, row in ipairs(page.rows) do row.caught = DexNav.isCaught(save, row.species, row.form) end
  end
  return pages
end

-- ------------------------------------------------------------ the call

-- The pages that can be called, and why the others cannot.  where:
-- { surfing, tod, rods = { OLD_ROD = true, ... }, facingWater, facingTree,
-- facingRock, headbutt (a mon may use it), rockSmash (likewise) }.
-- Returns callable ({ [page id] = true }) and why ({ [page id] = reason }
-- for the pages that are not: "water", "tree", "headbutt", "rock",
-- "rocksmash"; a page with no reason is "page").
function DexNav.callable(where)
  local out, why = {}, {}
  if where.surfing then
    out.SURF = true
  else
    out["GRASS_" .. DexNav.todKey(where.tod)] = true
  end
  for rod in pairs(DexNav.ROD_KEY) do
    if where.rods and where.rods[rod] then
      if where.surfing or where.facingWater then out[rod] = true else why[rod] = "water" end
    end
  end
  if not where.facingTree then why.HEADBUTT = "tree"
  elseif not where.headbutt then why.HEADBUTT = "headbutt"
  else out.HEADBUTT = true end
  if not where.facingRock then why.ROCK_SMASH = "rock"
  elseif not where.rockSmash then why.ROCK_SMASH = "rocksmash"
  else out.ROCK_SMASH = true end
  return out, why
end

local function weighted(list, weightOf, random)
  local total = 0
  for _, item in ipairs(list) do total = total + weightOf(item) end
  if total <= 0 then return list[1] end
  local scale = 1000000
  local value = random(scale) / scale * total
  local run = 0
  for _, item in ipairs(list) do
    run = run + weightOf(item)
    if value < run then return item end
  end
  return list[#list]
end

-- One call of a row: { species (the slot's own, before the scaling's
-- evolution), level (scaled), from (the level before the raise), form (the
-- slot's form name or nil), terrain, slot, rare, evolved (the row's species
-- for this entry) }.  reference: WILD SCALING's, or nil.  only: a filter on
-- the row's entries (a tree's list).  base: a call of the base form, so
-- the slot's own form and slot stand even where the evolution dropped them.
function DexNav.roll(row, reference, random, only, base)
  random = random or DexNav.random
  local list = row.slots
  if only then
    list = {}
    for _, s in ipairs(row.slots) do if only(s) then list[#list + 1] = s end end
    if #list == 0 then return nil end
  end
  local e = weighted(list, function(s) return s.weight end, random)
  local level = tonumber(e.level) or 1
  if e.boost then
    level = level + e.boost
  elseif e.surf then
    level = level + DexNav.surfBoost(random(256))
  end
  local from = level
  if reference then level = Scaling().wildLevel(level, e.top, reference) end
  level = math.max(1, math.min(100, level))
  local form = e.slotForm or e.form
  if base then form = e.baseSlotForm or e.baseForm or form end
  -- The slot's own form, which picks the line WILD SCALING evolves along
  -- (Hisuian Sneasel -> Sneasler, not Weavile), even when the evolved
  -- species has no such form and the row dropped it.
  local slotForm = e.baseSlotForm or e.baseForm or e.slotForm or e.form
  return { species = e.base or e.species, evolved = e.species, level = level, from = from,
    form = form, slotForm = slotForm, terrain = e.terrain, slot = (base or not e.dropSlot) and e.slot or nil,
    rare = e.rare, entry = e }
end

-- ------------------------------------------------------------ base forms
--
-- docs/dev/base-forms-plan.md: a row WILD SCALING evolved calls its slots'
-- own species too (SELECT on the card).

-- Whether an entry is one the scaling evolved.
function DexNav.isEvolvedEntry(e)
  return e ~= nil and e.base ~= nil and e.base ~= e.species
end

-- The base form a row's card names, or nil when the scaling evolved none
-- of its entries.  With several bases (a Pidgeot row from a Pidgey slot
-- and a Pidgeotto slot), the lowest stage: a first stage before the rest,
-- then the lowest level it is reached at (Scaling.reachLevel), then the
-- lowest slot level.  pokemon: the species table (nil in the tests).
function DexNav.baseOf(row, pokemon)
  local best, bestKey
  for _, e in ipairs(row and row.slots or {}) do
    if DexNav.isEvolvedEntry(e) then
      local reach = pokemon and Scaling().reachLevel(pokemon, e.base) or nil
      local key = { reach and 1 or 0, reach or 0, tonumber(e.level) or 0 }
      local lower = not bestKey
      if bestKey then
        for i = 1, 3 do
          if key[i] ~= bestKey[i] then lower = key[i] < bestKey[i] break end
        end
      end
      if lower then best, bestKey = e.base, key end
    end
  end
  return best
end

-- The filter of a base call: the evolved entries of that base.
function DexNav.baseFilter(row, pokemon, also)
  local base = DexNav.baseOf(row, pokemon)
  if not base then return nil end
  return function(s)
    return DexNav.isEvolvedEntry(s) and s.base == base and (not also or also(s))
  end, base
end

-- SELECT: a callable page with an uncaught row (each alike), then an
-- uncaught row by its share.  Returns page, row, or nil.
function DexNav.pickRandom(pages, callable, random)
  random = random or DexNav.random
  local open = {}
  for _, page in ipairs(pages) do
    if callable[page.id] then
      local rows = {}
      for _, row in ipairs(page.rows) do if not row.caught then rows[#rows + 1] = row end end
      if #rows > 0 then open[#open + 1] = { page = page, rows = rows } end
    end
  end
  if #open == 0 then return nil end
  local pick = open[random(#open) + 1]
  local row = weighted(pick.rows, function(r) return r.share end, random)
  return pick.page, row
end

-- Whether a Headbutt row can come out of the tree in front: tree is
-- { list = "common" or "rare" } (DexNav.read).
function DexNav.onTree(row, tree)
  if not (row and tree) then return false end
  for _, s in ipairs(row.slots or {}) do
    if s.list == tree.list then return true end
  end
  return false
end

-- Why a row cannot be called, or nil.  why: DexNav.callable's second
-- answer; info: DexNav.read's (its `tree`).  A caught row can be called
-- (decision 2).
function DexNav.refusal(page, row, callable, why, info)
  if not page then return "nothing" end
  if not callable[page.id] then return (why and why[page.id]) or "page" end
  if not row then return "nothing" end
  if page.id == "HEADBUTT" and not DexNav.onTree(row, info and info.tree) then return "nottree" end
  return nil
end

-- ------------------------------------------------------------ the area

DexNav.TODS = { "MORN", "DAY", "EVE", "NITE" }
DexNav.TOD_NAMES = { MORN = "Morn", DAY = "Day", EVE = "Eve", NITE = "Nite" }
DexNav.PER_LINE = 7

-- SELECT's ring: the next time of day.
function DexNav.nextTod(tod)
  for i, t in ipairs(DexNav.TODS) do
    if t == tod then return DexNav.TODS[i % #DexNav.TODS + 1] end
  end
  return "DAY"
end

-- A species' share on the land at each time of day (the card's "Where"):
-- { { tod, share } } in DexNav.TODS' order, 0 where it does not live.
function DexNav.todShares(byTod, species, form)
  local out = {}
  for _, tod in ipairs(DexNav.TODS) do
    local share = 0
    for _, page in ipairs((byTod or {})[tod] or {}) do
      if page.id == "GRASS_" .. tod then
        for _, row in ipairs(page.rows) do
          if row.species == species and row.form == form then share = row.share or 0 end
        end
      end
    end
    out[#out + 1] = { tod = tod, share = share }
  end
  return out
end

-- The area's ways for a time of day: the land page of that hour, then the
-- others in DexNav.PAGES' order, each { page, tile (ui/DexNavIcons.lua's
-- key) }.
function DexNav.areaWays(pages, tod, land)
  local byId = {}
  for _, page in ipairs(pages or {}) do byId[page.id] = page end
  local out = {}
  local landId = "GRASS_" .. DexNav.todKey(tod)
  for _, id in ipairs(DexNav.PAGES) do
    local page = byId[id]
    local isLand = DexNav.LAND_TOD[id] ~= nil
    if page and (not isLand or id == landId) then
      local tile = require(ROOT .. "ui.DexNavIcons").forPage(id, land)
      out[#out + 1] = { page = page, tile = tile }
    end
  end
  return out
end

-- The lines on screen: a way with more than `per` species goes on to a
-- second line (Headbutt's two lists).  Each { way (its index), first (the
-- way's first line: the tile is drawn), rows (the species on the line),
-- from (the first row's index in the way) }.
function DexNav.areaLines(ways, per)
  per = per or DexNav.PER_LINE
  local out = {}
  for w, way in ipairs(ways) do
    local rows = way.page.rows
    local from = 1
    repeat
      local line = { way = w, first = from == 1, rows = {}, from = from }
      for i = from, math.min(#rows, from + per - 1) do line.rows[#line.rows + 1] = rows[i] end
      out[#out + 1] = line
      from = from + per
    until from > #rows
  end
  return out
end

-- A species' key in the count: "RATTATA|" or "RATTATA|ALOLAN_FORM".
function DexNav.speciesKey(species, form)
  return tostring(species) .. "|" .. tostring(form or "")
end

-- The map's count (decision 6; docs/dev/dexnav-complete-plan.md): distinct
-- species (a variant form on its own) over every page of every time of day
-- given, how many are caught, and the area's key (the species' keys,
-- sorted, joined by ",").
function DexNav.completion(pageLists, save)
  local seen, keys, total, caught = {}, {}, 0, 0
  for _, pages in ipairs(pageLists or {}) do
    for _, page in ipairs(pages) do
      for _, row in ipairs(page.rows) do
        local key = DexNav.speciesKey(row.species, row.form)
        if not seen[key] then
          seen[key] = true
          keys[#keys + 1] = key
          total = total + 1
          if DexNav.isCaught(save, row.species, row.form) then caught = caught + 1 end
        end
      end
    end
  end
  table.sort(keys)
  return caught, total, table.concat(keys, ",")
end

-- ------------------------------------------------------------ complete

-- Where the save keeps, per map, the area's key the box was shown for.
DexNav.COMPLETE_KEY = "gleamingDexNavComplete"
DexNav.COMPLETE_TEXT = "You caught every\nPokémon in this\varea!"
DexNav.state = DexNav.state or { pending = nil, showing = false }

-- Whether the box is due (docs/dev/dexnav-complete-plan.md, decision 5):
-- the area is complete, the species just caught (`caughtKey`) is one of it,
-- and the box was not shown for this same area.  Pure.
function DexNav.completeNews(save, mapId, caught, total, areaKey, caughtKey)
  if not (total and total > 0 and caught >= total and areaKey) then return false end
  if caughtKey and not (("," .. areaKey .. ","):find("," .. caughtKey .. ",", 1, true)) then return false end
  local rec = save and save[DexNav.COMPLETE_KEY]
  return not (rec and rec[tostring(mapId)] == areaKey)
end

-- Records that the box was shown for the area.
function DexNav.markComplete(save, mapId, areaKey)
  if not save then return end
  save[DexNav.COMPLETE_KEY] = save[DexNav.COMPLETE_KEY] or {}
  save[DexNav.COMPLETE_KEY][tostring(mapId)] = areaKey
end

-- Each frame (Snapshot.onStep): after a catch, once the field is settled
-- on the same map, the box when the catch completed the area.
function DexNav.step(game)
  local st = DexNav.state
  local p = st.pending
  if not p or st.showing then return end
  local world = game and game.world
  if not (world and world.map and world.showText) then return end
  if world.map.id ~= p.map then st.pending = nil return end
  if not require(ROOT .. "Snapshot").settled(game) then return end
  st.pending = nil
  if not DexNav.offered(game) then return end
  local ok, info = pcall(DexNav.read, game)
  if not (ok and info) then return end
  if not DexNav.completeNews(game.save, p.map, info.caught, info.total, info.areaKey, p.key) then return end
  DexNav.markComplete(game.save, p.map, info.areaKey)
  st.showing = true
  world:showText(DexNav.COMPLETE_TEXT, function() st.showing = false end)
end

-- Whether the player has seen a species (a caught one counts).
function DexNav.isSeen(save, species)
  local dex = save and save.pokedex
  return dex ~= nil and ((dex.seen and dex.seen[species]) or (dex.caught and dex.caught[species])) and true or false
end

-- The map sign's name in Polished's mixed case: a name in capitals only
-- ("UNION CAVE") goes to "Union Cave"; a word with a digit stays ("1F").
function DexNav.placeName(name)
  name = tostring(name or ""):gsub("\n", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  if name:find("%l") then return name end
  return (name:gsub("(%a)([%w'.]*)", function(a, b)
    if b:find("%d") then return a .. b end
    return a .. b:lower()
  end))
end

-- ------------------------------------------------------------ the world

-- The object's def when it is a breakable rock (TryRockSmashFromMenu's
-- SPRITEMOVEDATA_SMASHABLE_ROCK, by number or by Polished's name), or nil.
function DexNav.smashableRock(object)
  local def = object and object.def
  if not def then return nil end
  if def.movement == DexNav.SMASHABLE_ROCK then return def end
  if def.polishedMovement == "SPRITEMOVEDATA_SMASHABLE_ROCK" then return def end
  return nil
end

-- What is in front of the player: { facingWater, facingTree, facingRock,
-- headbutt, rockSmash, tree = { x, y, list }, rock = { lastTalked } }.
function DexNav.inFront(world, game)
  local out = {}
  if not (world and world.player and world.map and world.fieldContext) then return out end
  local ok, ctx = pcall(world.fieldContext, world)
  if not (ok and type(ctx) == "table") then return out end
  local Permissions = require("src.world.gen2.Permissions")
  out.facingWater = Permissions.isWater(ctx.facingColl) == true
  local World = require("src.world.gen2.World")
  local Encounter = require("src.battle.gen2.Encounter")
  local enc = world.encounters or {}
  local mapId = world.map.id
  local setName = Encounter.treeSet(enc, mapId)
  if World.isHeadbuttTree(ctx.facingColl) and setName and enc.treeSets and enc.treeSets[setName] then
    out.facingTree = true
    local save = game and game.save
    local otId = save and save.player and save.player.id or 0
    local score = Encounter.treeScore(ctx.facingX, ctx.facingY, otId)
    out.tree = { x = ctx.facingX, y = ctx.facingY, list = score == Encounter.TREEMON_SCORE_RARE and "rare" or "common" }
  end
  local def = DexNav.smashableRock(ctx.facingObject)
  if def and enc.rocks and enc.rocks[mapId] then
    out.facingRock = true
    out.rock = { lastTalked = (def.index or 0) + 1 }
  end
  if world.partyMoveUser then
    out.headbutt = world:partyMoveUser("HEADBUTT") ~= nil
    out.rockSmash = world:partyMoveUser("ROCK_SMASH") ~= nil
  end
  return out
end

-- The map's fish group row, the swarm swapped in, or nil.
local function fishGroupOf(world, save, encounters, def)
  local group = def and def.fishGroup
  if not (group and group ~= 0 and group ~= "FISHGROUP_NONE" and encounters.fishGroups) then return nil end
  local Encounter = require("src.battle.gen2.Encounter")
  local swarm
  local ok, Roamers = pcall(require, "src.world.gen2.Roamers")
  if ok and Roamers and Roamers.Swarm and Roamers.Swarm.fishing and world.engineFlagResolver then
    swarm = Roamers.Swarm.fishing(save, world:engineFlagResolver())
  end
  return encounters.fishGroups[Encounter.fishGroupFor(encounters, group, swarm)]
end

-- The pages and where the player stands, from the game.
function DexNav.read(game)
  local world = game and game.world
  local save = game and game.save
  local map = world and world.map
  if not (world and map) then return { pages = {}, callable = {}, why = {} } end
  local FieldMoves = require("src.world.gen2.FieldMoves")
  local tables = (world.wildTables and world:wildTables()) or world.encounters or {}
  local encounters = world.encounters or tables
  local def = world.maps and world.maps[map.id]
  local fishGroup = fishGroupOf(world, save, encounters, def)
  local Scal = Scaling()
  local reference = Scal.state and Scal.state.wildReference and Scal.state.wildReference() or nil
  local land = DexNav.landLabel(def or map.def, map.id)
  local src = { tables = tables, encounters = encounters, mapId = map.id, fishGroup = fishGroup,
    tod = world.tod, reference = reference, pokemon = game.data and game.data.pokemon, land = land }
  local inventory = save and save.inventory or {}
  local rods = {}
  for rod in pairs(DexNav.ROD_KEY) do rods[rod] = (inventory[rod] or 0) > 0 end
  -- Each time of day (the rods' hour-bound rows): only the rods in the
  -- bag, on screen (decision 5) and in the count
  -- (docs/dev/dexnav-complete-plan.md, decision 1).
  local byTod, all = {}, {}
  for _, tod in ipairs(DexNav.TODS) do
    src.tod = tod
    local built = DexNav.pages(src)
    local pages = {}
    for _, page in ipairs(built) do
      if not DexNav.ROD_KEY[page.id] or rods[page.id] then pages[#pages + 1] = page end
    end
    byTod[tod] = DexNav.markCaught(pages, save)
    all[#all + 1] = pages
  end
  local now = DexNav.todKey(world.tod)
  local pages = byTod[now]
  local caught, total, areaKey = DexNav.completion(all, save)
  local place = world.landmarkName and DexNav.placeName(world:landmarkName()) or tostring(map.id)
  local surfing = FieldMoves.isSurfing(world.playerState)
  local front = DexNav.inFront(world, game)
  local callable, why = DexNav.callable({ surfing = surfing, tod = world.tod, rods = rods,
    facingWater = front.facingWater, facingTree = front.facingTree, facingRock = front.facingRock,
    headbutt = front.headbutt, rockSmash = front.rockSmash })
  local start = surfing and "SURF" or ("GRASS_" .. DexNav.todKey(world.tod))
  return { pages = pages, byTod = byTod, now = now, callable = callable, why = why, start = start,
    reference = reference, mapId = map.id, tables = tables, land = land, tree = front.tree, rock = front.rock,
    caught = caught, total = total, areaKey = areaKey, place = place, surfing = surfing }
end

-- Whether the party can fight: a mon that is not an egg and not fainted.
local function canFight(save)
  for _, mon in ipairs(save and save.party or {}) do
    if type(mon) == "table" and not mon.isEgg and not mon.egg and (mon.hp or 1) > 0 then return true end
  end
  return false
end

-- A random function that answers `values` in turn, then hands back to the
-- one it replaced (World.treemonRandom, World.rockmonRandom).
local function pinned(world, field, values)
  local before = world[field]
  local i = 0
  world[field] = function(n)
    i = i + 1
    if i >= #values then world[field] = before end
    return math.max(0, math.min((values[i] or 0), n - 1))
  end
end

-- The roll value inside an entry's span of the 0..99 list walk.
local function inSpan(e, random)
  local width = math.max(1, (e.rollTo or 1) - (e.rollFrom or 0))
  return (e.rollFrom or 0) + random(width)
end

-- Headbutt: the tree in front, its gate and its pick pinned on the row.
local function callTree(game, info, row, closeMenus, base, pokemon)
  local world = game.world
  local tree = info.tree
  if not tree then return false, "tree" end
  local onTree = function(s) return s.list == tree.list end
  local filter = onTree
  if base then filter = DexNav.baseFilter(row, pokemon, onTree) end
  if not filter then return false, "nothing" end
  local roll = DexNav.roll(row, nil, nil, filter)
  if not roll then return false, "nottree" end
  local mon = world.partyMoveUser and world:partyMoveUser("HEADBUTT")
  if not mon then return false, "headbutt" end
  if closeMenus then closeMenus() end
  DexNav.keepBase(base)
  pinned(world, "treemonRandom", { 0, inSpan(roll.entry, DexNav.random) })
  world.queuedFieldMove = { ok = true, action = "headbutt", facingX = tree.x, facingY = tree.y, mon = mon }
  return true
end

-- Rock Smash: the rock in front, RockSmashFromMenuScript with the rock's
-- 40 % and its pick pinned on the row.
local function callRock(game, info, row, closeMenus, base, pokemon)
  local world = game.world
  if not info.rock then return false, "rock" end
  local mon = world.partyMoveUser and world:partyMoveUser("ROCK_SMASH")
  if not mon then return false, "rocksmash" end
  local FieldMoves = require("src.world.gen2.FieldMoves")
  local script = FieldMoves.rockSmashFromMenuScript(world.stdScripts, world.vm and world.vm.scripts,
    function(name) return world.specialIdNamed and world:specialIdNamed(name) end)
  if not script then return false, "nothing" end
  local filter
  if base then
    filter = DexNav.baseFilter(row, pokemon)
    if not filter then return false, "nothing" end
  end
  local roll = DexNav.roll(row, nil, nil, filter)
  if not roll then return false, "nothing" end
  if closeMenus then closeMenus() end
  DexNav.keepBase(base)
  pinned(world, "rockmonRandom", { 0, inSpan(roll.entry, DexNav.random) })
  game.stringBuffer = mon.nickname or mon.name or mon.species or ""
  if world.vm then world.vm.lastTalked = info.rock.lastTalked end
  world.queuedScript = script
  return true
end

-- The land's and the water's battle for one roll (DexNav.roll's).  base:
-- the base form's call, not evolved.
local function callWild(game, info, roll, closeMenus, base)
  local world, save = game.world, game.save
  local Mon = require("src.battle.gen2.Mon")
  local monOpts = { wild = true }
  local Unown = require("src.core.gen2.Unown")
  if roll.species == Unown.SPECIES then
    local flags = world.unownUnlockFlags and world:unownUnlockFlags()
    if not (flags and Unown.anyUnlocked(flags)) then return false, "unown" end
    monOpts.dvs = Unown.wildDVs(flags, Mon.randomDVs)
  end
  -- WILD SCALING's evolution of the slot, as the scaling's hook does it on
  -- a walked encounter (the "scaled from" mark, the stats).
  local function evolve(enc)
    local S = Scaling()
    if base or not (info.reference and S.state and S.state.wildEvolve) then return enc end
    S.state.wildEvolve(enc, roll.from, info.mapId or (world.map and world.map.id), roll.slotForm or roll.form,
      not roll.rare)
    if enc.species ~= roll.species and enc.form and not Forms().record(enc.species, enc.form) then
      enc.form, enc.slot = nil, nil
    end
    return enc
  end
  local enc
  local function vanilla()
    return evolve({ species = roll.species, level = roll.level, form = roll.form, slot = roll.slot })
  end
  if world.rollEncounter then
    -- The roll chain, so the form hook pends the slot's form and the
    -- species hooks see the call (kind "dexnav": the scaling's hook and the
    -- abilities skip it; both were applied above or do not apply).
    enc = world:rollEncounter("dexnav", roll.terrain or "grass", info.tables or world.encounters, vanilla)
  else
    enc = vanilla()
  end
  if not (enc and enc.species) then return false, "nothing" end
  if closeMenus then closeMenus() end
  local wild = Mon.new(game.data, enc.species, enc.level, monOpts)
  if not wild then return false, "nothing" end
  save.pokedex = save.pokedex or { seen = {}, caught = {} }
  save.pokedex.seen = save.pokedex.seen or {}
  save.pokedex.seen[enc.species] = true
  world:startBattle({ wild = wild })
  return true
end

-- The engine's tree and rock roll in their own code, through the
-- scaling's wraps: a base call asks the scaling to leave the next rare
-- roll as it is (Scaling.state.keepBase, used once), and any other call
-- clears that ask.
function DexNav.keepBase(on)
  local S = Scaling()
  if S.state then S.state.keepBase = on or nil end
end

-- The call needs the Nav Antenna (InfoUnlocks.lua): the area list and the
-- cards are there from the Pokedex, the battle only with it.
function DexNav.canCall(save)
  return require(ROOT .. "InfoUnlocks").has(save, "NAV_ANTENNA")
end

-- The battle.  Returns true when it started, or false and the reason.
-- closeMenus() pops the DexNav and the start menu first.  opts.base: call
-- the row's base form (DexNav.baseOf) instead, the slot's own species at
-- the scaled level, not evolved; opts.pokemon the species table for the
-- lowest stage (game.data.pokemon when absent).
function DexNav.call(game, info, row, closeMenus, opts)
  opts = opts or {}
  local world = game and game.world
  local save = game and game.save
  if not (world and save and row) then return false, "nothing" end
  if not DexNav.canCall(save) then return false, "antenna" end
  if not canFight(save) then return false, "party" end
  DexNav.keepBase(false)
  local base = opts.base and true or false
  local pokemon = opts.pokemon or (game.data and game.data.pokemon)
  if base and not DexNav.baseOf(row, pokemon) then return false, "nothing" end
  if row.way == "tree" then return callTree(game, info, row, closeMenus, base, pokemon) end
  if row.way == "rock" then return callRock(game, info, row, closeMenus, base, pokemon) end
  local roll = DexNav.roll(row, info.reference, nil, base and DexNav.baseFilter(row, pokemon) or nil, base)
  if not roll then return false, "nothing" end
  return callWild(game, info, roll, closeMenus, base)
end

-- ------------------------------------------------------------ the row

function DexNav.offered(game)
  local save = game and game.save or {}
  local engine = save.engineFlags or {}
  if not (engine[11] == true or save.pokedexReceived == true) then return false end
  local ok, BugContest = pcall(require, "src.core.gen2.BugContest")
  if ok and BugContest.isActive(save) then return false end
  return game and game.world ~= nil and game.world.map ~= nil
end

-- Where the DEXNAV row goes in START: under the Pokemon row (the default
-- order Pokedex, Pokemon, DexNav), else under the Pokedex, else at the end.
function DexNav.rowAt(items)
  local dex, mons
  for i, item in ipairs(items) do
    if item.value == "pokedex" then dex = i end
    if item.value == "pokemon" then mons = i end
  end
  return (mons or dex or #items) + 1
end

function DexNav.apply(mod, Log)
  mod.events:on("pokemon.caught", function(event)
    local game = (event and event.game) or mod.game
    DexNav.recordCatch(game and game.save, event and event.mon)
    local mon = event and event.mon
    local world = game and game.world
    if type(mon) == "table" and mon.species and world and world.map then
      local form = Forms().of(mon)
      if not (form and Forms().isVariant(mon.species, form)) then form = nil end
      DexNav.state.pending = { map = world.map.id, key = DexNav.speciesKey(mon.species, form) }
    end
  end)
  mod.events:on("save.loaded", function() DexNav.state.pending = nil DexNav.state.showing = false end)
  require(ROOT .. "Snapshot").onStep(DexNav.step)
  mod.hooks:wrap("ui.start_menu.items", function(nextFn, game, items)
    local out = nextFn(game, items)
    if type(out) ~= "table" or not DexNav.offered(game) then return out end
    local row = {
      label = "DexNav", desc = { "Search the", "area" }, icon = "dexnav",
      onSelect = function(g)
        local Screens = require("src.ui.Screens")
        Screens.push(g, "GleamingDexNav", { onClose = function() g.stack:pop() end })
      end,
    }
    table.insert(out, DexNav.rowAt(out), row)
    return out
  end, HookOrder.of("ui.start_menu.items", "DexNav"))
  if Log then Log.say("dexnav: DEXNAV in START, the pages from the wild tables, the call") end
end

return DexNav
