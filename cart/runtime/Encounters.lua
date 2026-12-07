-- Polished's wild Pokemon.
--
-- The `encounters` registry takes Gen 2's tables by kind (`grass`, `water`,
-- `swarmGrass`...), each a map from map name to that map's row, in the same
-- shape the phase 1 extractor writes for Polished: a rate and a seven-slot
-- table per time of day for grass, one rate and three slots for water.
-- The cart overrides the three kinds whole, so a map Polished dropped stops
-- having Crystal's Pokemon.
--
-- Polished's one difference in the rows is the level byte.  Above
-- MAX_LEVEL it is relative to the player's badges (engine/overworld/
-- wildmons.asm AdjustLevelForBadges): the level is BadgeBaseLevels[badges]
-- + (byte - LEVEL_FROM_BADGES), at least 2 and at most 99.  The engine has
-- no such rule, so those slots are written with the level for the current
-- badge count, and written again whenever a map is entered (`map.entered`),
-- which is after every badge.  That is a write into the engine's
-- data.gen2Encounters (docs/dev/cart-seams.md).
--
-- Headbutt and Rock Smash (TreeMonMaps, RockMonMaps, TreeMons) are three
-- more kinds, `trees`, `rocks` and `treeSets`, overridden whole the same
-- way: until the Pokedex's Area page showed it, the engine kept rolling
-- Crystal's trees, so Polished's own maps (Yellow Forest, Murky Swamp, the
-- coasts) had none.  Their levels go through the same badge rule
-- (SelectTreeMon's AdjustLevelForBadges).
local MODULE = ...
local Encounters = {}

Encounters.KINDS = { "grass", "swarmGrass", "water" }
Encounters.MAX_LEVEL = 100
Encounters.LEVEL_FROM_BADGES = 178 -- constants/pokemon_data_constants.asm

-- The level for a slot's byte at `badges` badges.
function Encounters.level(byte, badges, baseLevels)
  if byte <= Encounters.MAX_LEVEL then return byte end
  local base = baseLevels[math.min(badges, 16)] or baseLevels[0] or 0
  local level = base + byte - Encounters.LEVEL_FROM_BADGES
  if level < 2 then return 2 end
  if level >= Encounters.MAX_LEVEL then return Encounters.MAX_LEVEL - 1 end
  return level
end

-- Builds the registry values from the cache's encounters.lua.  `known(id)`
-- says whether a species is in the engine.  Returns { kind -> { map ->
-- row } }, the badge-relative slots ({ slot, byte }), and the counts.
function Encounters.build(polished, known)
  local out, relative = {}, {}
  local counts = { maps = 0, slots = 0, relative = 0, dropped = 0 }
  -- The slots' forms (`dp RATTATA, ALOLAN_FORM`), beside the rows: the
  -- registry's schema has no form field.  { kind -> map -> tod -> index ->
  -- form }, tod "ANY" for water; Forms.lua reads it back on the roll.
  local forms = {}
  local function slotList(slots, kind, map, tod)
    local list = {}
    for _, slot in ipairs(slots) do
      if known(slot.species) then
        if slot.form then
          forms[kind] = forms[kind] or {}
          forms[kind][map] = forms[kind][map] or {}
          forms[kind][map][tod] = forms[kind][map][tod] or {}
          forms[kind][map][tod][#list + 1] = slot.form
        end
        local copy = { species = slot.species, level = slot.level }
        if slot.level > Encounters.MAX_LEVEL then
          relative[#relative + 1] = { slot = copy, byte = slot.level }
          copy.level = Encounters.level(slot.level, 0, polished.badgeBaseLevels or {})
          counts.relative = counts.relative + 1
        end
        list[#list + 1] = copy
        counts.slots = counts.slots + 1
      else
        counts.dropped = counts.dropped + 1
      end
    end
    return list
  end
  for _, kind in ipairs(Encounters.KINDS) do
    local rows = {}
    for map, row in pairs(polished[kind] or {}) do
      if row.rates then
        local slots = {}
        for tod, list in pairs(row.slots) do
          if tod == "MORN" or tod == "DAY" or tod == "NITE" then slots[tod] = slotList(list, kind, map, tod) end
        end
        local rates = {}
        for tod, rate in pairs(row.rates) do
          if slots[tod] then rates[tod] = rate end
        end
        rows[map] = { map = row.map, rates = rates, slots = slots }
      else
        rows[map] = { map = row.map, rate = row.rate, slots = slotList(row.slots, kind, map, "ANY") }
      end
      counts.maps = counts.maps + 1
    end
    out[kind] = rows
  end
  return out, relative, counts, forms
end

Encounters.TREE_KINDS = { "trees", "rocks", "treeSets" }

-- The tree and rock tables: the map lists as they are, each set's rows
-- with the engine's species only (a row's chance column is its own share,
-- as Polished's SelectTreeMon reads it) and the badge-relative levels at
-- no badges.
function Encounters.treeTables(polished, known)
  local out = { trees = {}, rocks = {}, treeSets = {} }
  for map, set in pairs(polished.trees or {}) do out.trees[map] = set end
  for map, set in pairs(polished.rocks or {}) do out.rocks[map] = set end
  local base = polished.badgeBaseLevels or {}
  for name, set in pairs(polished.treeSets or {}) do
    local copy = {}
    for _, key in ipairs({ "common", "rare" }) do
      if set[key] then
        local list = {}
        for _, row in ipairs(set[key]) do
          if row.species and known(row.species) then
            list[#list + 1] = { species = row.species, chance = row.chance,
              level = Encounters.level(row.level, 0, base) }
          end
        end
        copy[key] = list
      end
    end
    out.treeSets[name] = copy
  end
  return out
end

-- The engine's tree rows whose level byte is badge-relative, paired with
-- Polished's by position (the same species filter).
function Encounters.treeLive(polished, engineSets, known, live)
  for name, set in pairs(polished.treeSets or {}) do
    local mine = engineSets and engineSets[name]
    for _, key in ipairs({ "common", "rare" }) do
      local to, k = mine and mine[key], 0
      for _, row in ipairs(to and set[key] or {}) do
        if row.species and known(row.species) then
          k = k + 1
          if row.level > Encounters.MAX_LEVEL and to[k] then live[#live + 1] = { slot = to[k], byte = row.level } end
        end
      end
    end
  end
  return live
end

-- Rewrites the badge-relative slots for `badges` badges.
function Encounters.relevel(relative, badges, baseLevels)
  for _, r in ipairs(relative) do
    r.slot.level = Encounters.level(r.byte, badges, baseLevels)
  end
end

local function countFlags(flags)
  local n = 0
  for _, has in pairs(flags or {}) do
    if has then n = n + 1 end
  end
  return n
end

-- The forms Polished names on the rods' and the trees' rows (the registry
-- keeps the species only): { group -> species -> form } and { set ->
-- species -> form }.
function Encounters.listForms(polished)
  local fish, trees = {}, {}
  for id, group in pairs((polished and polished.fishGroups) or {}) do
    for _, rod in ipairs({ "old", "good", "super" }) do
      for _, slot in ipairs(group[rod] or {}) do
        if slot.species and slot.form then
          fish[id] = fish[id] or {}
          fish[id][slot.species] = slot.form
        end
      end
    end
  end
  for name, set in pairs((polished and polished.treeSets) or {}) do
    for _, key in ipairs({ "common", "rare" }) do
      for _, row in ipairs(set[key] or {}) do
        if row.species and row.form then
          trees[name] = trees[name] or {}
          trees[name][row.species] = row.form
        end
      end
    end
  end
  return fish, trees
end

function Encounters.apply(mod, cache)
  local polished = cache:data("encounters")
  local pokemon = mod.content.pokemon
  local function known(id)
    local ok, def = pcall(pokemon.get, pokemon, id)
    return ok and def ~= nil
  end
  local tables, relative, counts, forms = Encounters.build(polished, known)
  local Forms = require((MODULE or "cart.runtime.Encounters"):match("^(.-)[^%.]+$") .. "Forms")
  Forms.state.slotForms = forms
  Forms.state.fishForms, Forms.state.treeForms = Encounters.listForms(polished)
  local registry = mod.content.encounters
  for _, kind in ipairs(Encounters.KINDS) do registry:override(kind, tables[kind]) end
  local trees = Encounters.treeTables(polished, known)
  for _, kind in ipairs(Encounters.TREE_KINDS) do registry:override(kind, trees[kind]) end

  -- The registry hands the engine its own copy of each row, so the slots to
  -- relevel are found again in data.gen2Encounters once the game is up.
  local baseLevels = polished.badgeBaseLevels or {}
  local live
  local lastBadges
  mod.events:on("map.entered", function()
    local game = mod.game
    local data = game and game.data
    local save = game and game.save
    if not (data and data.gen2Encounters) then return end
    if not live then
      live = {}
      for _, kind in ipairs(Encounters.KINDS) do
        local source, engine = polished[kind] or {}, data.gen2Encounters[kind] or {}
        for map, row in pairs(source) do
          local mine = engine[map]
          if mine then
            local function pair(from, to)
              local k = 0
              for _, slot in ipairs(from) do
                if known(slot.species) then
                  k = k + 1
                  if slot.level > Encounters.MAX_LEVEL and to[k] then
                    live[#live + 1] = { slot = to[k], byte = slot.level }
                  end
                end
              end
            end
            if row.rates then
              for tod, list in pairs(row.slots) do
                if mine.slots and mine.slots[tod] then pair(list, mine.slots[tod]) end
              end
            else
              pair(row.slots, mine.slots or {})
            end
          end
        end
      end
      Encounters.treeLive(polished, data.gen2Encounters.treeSets, known, live)
    end
    local player = save and save.player
    local badges = countFlags(player and player.badges) + countFlags(player and player.kantoBadges)
    if badges ~= lastBadges then
      Encounters.relevel(live, badges, baseLevels)
      lastBadges = badges
    end
  end)
  return counts
end

return Encounters
