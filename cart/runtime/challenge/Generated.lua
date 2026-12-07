-- Generated trainer teams: the wanderer's and the
-- Champion's challenger's (Wanderer.lua, Challenger.lua).
--
-- Not Polished's.  Phase 18's rules dress a party that already has its
-- species (battle/challenge/Sets.lua, Items.lua); nothing in the cart picks
-- the species of a trainer's team.  This does, from the data:
--
--   * the pool: every species met in the wild (the grass, the water, the
--     swarms, the rods, the trees and the rocks) in the regions the player
--     can reach, none of the "no eggs" group (the legendaries, Unown, the
--     babies);
--   * each raised to the highest stage legal at the team's level: a level
--     evolution at its level, any other (a stone, a trade, happiness, a
--     place, a move) from level 32 (Generated.OTHER_FROM), a branch picked
--     by the hash; plain forms only;
--   * no two alike and no three of one type; the order from the hash, so
--     the same day and trainer give the same team;
--   * the challenger's tiers (Challenger.lua): fully evolved only, then one
--     pseudo-legendary from tier 10 and one legendary from tier 20 (never
--     Ho-Oh or Lugia, the story's).
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.challenge.Generated"):gsub("challenge%.Generated$", "")

local Generated = {}

Generated.OTHER_FROM = 32
Generated.MAX_SAME_TYPE = 2
Generated.PSEUDO = { "DRAGONITE", "TYRANITAR" }
Generated.LEGENDS = { "ARTICUNO", "ZAPDOS", "MOLTRES", "RAIKOU", "ENTEI", "SUICUNE", "MEWTWO" }
Generated.SOURCES = { "grass", "water", "swarmGrass", "swarmWater", "fishGroups", "treeSets", "rockSets" }

-- A small hash that mixes its inputs (squares mod a prime: the daily
-- hash of Outbreaks.lua is affine in each input, so consecutive inputs
-- come out in order, which reads as a sorted team).  0 .. 1000002.
Generated.PRIME = 1000003
local function hash(...)
  local p = Generated.PRIME
  local h = 12345
  for _, v in ipairs({ ... }) do
    v = math.floor(tonumber(v) or 0) % p
    h = (h * 31 + v) % p
    h = (h * h + 7) % p
    h = (h * h + 11) % p
  end
  return h
end
Generated.hash = hash

local function noEggs(def)
  for _, g in ipairs(type(def) == "table" and def.eggGroups or {}) do
    if tostring(g):match("NONE") then return true end
  end
  return false
end
Generated.noEggs = noEggs

-- The plain evolutions of `species` legal at `level` (into ids).
function Generated.evolutionsAt(pokemon, species, level)
  local def = pokemon and pokemon[species]
  local out = {}
  for _, e in ipairs(type(def) == "table" and def.evolutions or {}) do
    if type(e) == "table" and type(e.into) == "string" and (e.form == nil or e.form <= 1)
        and type(pokemon[e.into]) == "table" then
      local legal
      if e.method == "EVOLVE_LEVEL" then
        legal = (tonumber(e.level) or 100) <= level
      else
        legal = level >= Generated.OTHER_FROM
      end
      if legal then
        local seen = false
        for _, id in ipairs(out) do if id == e.into then seen = true end end
        if not seen then out[#out + 1] = e.into end
      end
    end
  end
  return out
end

-- The first stage of `species`' line (a baby's evolution counts as one).
function Generated.base(pokemon, species)
  if not Generated.preOf then
    Generated.preOf = setmetatable({}, { __mode = "k" })
  end
  local pre = Generated.preOf[pokemon]
  if not pre then
    pre = {}
    for id, def in pairs(pokemon or {}) do
      for _, e in ipairs(type(def) == "table" and def.evolutions or {}) do
        if type(e) == "table" and type(e.into) == "string" and (e.form == nil or e.form <= 1) and not pre[e.into] then
          pre[e.into] = id
        end
      end
    end
    -- A species only a regional form evolves into (Perrserker, Overqwil,
    -- Sneasler, Clodsire, Cursola): its line's first stage is the form's
    -- species, so a team does not get it at any level (the Rocket pool;
    -- the team itself is plain forms only).
    for id, def in pairs(pokemon or {}) do
      for _, f in pairs(type(def) == "table" and type(def.forms) == "table" and def.forms or {}) do
        for _, e in ipairs(type(f) == "table" and f.kind == "variant" and f.evolutions or {}) do
          if type(e) == "table" and type(e.into) == "string" and e.into ~= id and not pre[e.into] then
            pre[e.into] = id
          end
        end
      end
    end
    Generated.preOf[pokemon] = pre
  end
  local id = species
  for _ = 1, 4 do
    local p = pre[id]
    if not p or noEggs(pokemon[p]) then break end
    id = p
  end
  return id
end

-- Whether `species` has any plain evolution at all.
function Generated.evolves(pokemon, species)
  return #Generated.evolutionsAt(pokemon, species, 100) > 0
end

-- The highest stage of `species` legal at `level`; `h` picks a branch.
function Generated.stageAt(pokemon, species, level, h)
  local id = species
  for step = 1, 4 do
    local options = Generated.evolutionsAt(pokemon, id, level)
    if #options == 0 then break end
    id = options[hash(h or 0, step) % #options + 1]
  end
  return id
end

local function sortedKeys(t)
  local out = {}
  for k in pairs(t) do out[#out + 1] = k end
  table.sort(out)
  return out
end

-- The base species met in the wild in `regions` ({ johto = true, ... }):
-- `encounters` is the cache's encounters.lua (its `regions` names each
-- map's region; the fish groups and the tree and rock sets by the maps
-- that use them).  Sorted.
--
-- `filter` (the heist's Rocket pool; optional): { types = { [type]
-- = true }, extra = { species } }: only the species with one of `types`,
-- plus every `extra` (each to the first stage of its line).
function Generated.pool(encounters, pokemon, regions, filter)
  encounters = encounters or {}
  local inRegion = {}
  for map, region in pairs(encounters.regions or {}) do
    if regions[tostring(region):lower()] then inRegion[map] = true end
  end
  local found = {}
  local function walk(t, seen)
    if type(t) ~= "table" or seen[t] then return end
    seen[t] = true
    if type(t.species) == "string" then found[t.species] = true end
    for _, v in pairs(t) do if type(v) == "table" then walk(v, seen) end end
  end
  for _, kind in ipairs({ "grass", "water", "swarmGrass", "swarmWater" }) do
    for map, row in pairs(encounters[kind] or {}) do
      if inRegion[map] then walk(row, {}) end
    end
  end
  local groups = {}
  for map, group in pairs(encounters.fishMaps or {}) do
    if inRegion[map] then groups[group] = true end
  end
  for group in pairs(groups) do walk((encounters.fishGroups or {})[group], {}) end
  if filter then
    local kept = {}
    for id in pairs(found) do
      local def = pokemon and pokemon[id]
      for _, t in ipairs(type(def) == "table" and def.types or {}) do
        if filter.types and filter.types[t] then kept[id] = true end
      end
    end
    for _, id in ipairs(filter.extra or {}) do
      if type(pokemon and pokemon[id]) == "table" then kept[Generated.base(pokemon, id)] = true end
    end
    found = kept
  end
  local out = {}
  for _, id in ipairs(sortedKeys(found)) do
    local def = pokemon and pokemon[id]
    if type(def) == "table" and def.baseStats and not noEggs(def) then out[#out + 1] = id end
  end
  return out
end

local function typesOf(pokemon, id)
  local def = pokemon and pokemon[id]
  local t = type(def) == "table" and def.types or {}
  local out = {}
  if t[1] then out[#out + 1] = t[1] end
  if t[2] and t[2] ~= t[1] then out[#out + 1] = t[2] end
  return out
end

-- Whether `id` fits beside `count` (type -> how many already): no type a
-- third time.
local function fits(pokemon, id, count)
  for _, t in ipairs(typesOf(pokemon, id)) do
    if (count[t] or 0) >= Generated.MAX_SAME_TYPE then return false end
  end
  return true
end

local function add(pokemon, id, count)
  for _, t in ipairs(typesOf(pokemon, id)) do count[t] = (count[t] or 0) + 1 end
end

-- A team: { { species, level } }.  `env`: size, level, pool (base ids),
-- pokemon (the cache's rows), seed (a number), tier (nil, or the
-- challenger's 0, 5, 10, 20), finalOnly, exclude ({ [species] = true }:
-- a line that would reach one of these at the level is left out; a heist
-- grunt's Tyranitar).
function Generated.team(env)
  local pokemon = env.pokemon or {}
  local level = env.level or 5
  local seed = env.seed or 0
  local size = env.size or 3
  local tier = env.tier
  local candidates, seen = {}, {}
  -- The challenger's pseudo-legendary comes only from tier 10, and only
  -- one (`special` below): the pool's Dratini and Larvitar lines are left
  -- out of a tiered team.
  local pseudo = {}
  if tier then for _, id in ipairs(Generated.PSEUDO) do pseudo[id] = true end end
  for i, base in ipairs(env.pool or {}) do
    local id = Generated.stageAt(pokemon, Generated.base(pokemon, base), level, hash(i, seed))
    if not seen[id] and not pseudo[id] and not (env.exclude and env.exclude[id])
        and (not (env.finalOnly or tier) or not Generated.evolves(pokemon, id)) then
      seen[id] = true
      candidates[#candidates + 1] = id
    end
  end
  -- The hash's order.
  local keyed = {}
  for i, id in ipairs(candidates) do keyed[i] = { id = id, k = hash(i, seed, 7) } end
  table.sort(keyed, function(a, b) if a.k ~= b.k then return a.k < b.k end return a.id < b.id end)
  local out, count, taken = {}, {}, {}
  local function take(id)
    out[#out + 1] = { species = id, level = level }
    taken[id] = true
    add(pokemon, id, count)
  end
  local function special(list, salt)
    local present = {}
    for _, id in ipairs(list) do if type(pokemon[id]) == "table" then present[#present + 1] = id end end
    if #present == 0 then return end
    local id = present[hash(salt, seed) % #present + 1]
    if not taken[id] then take(id) end
  end
  if tier and tier >= 20 then special(Generated.LEGENDS, 20) end
  if tier and tier >= 10 then special(Generated.PSEUDO, 10) end
  for _, entry in ipairs(keyed) do
    if #out >= size then break end
    if not taken[entry.id] and fits(pokemon, entry.id, count) then take(entry.id) end
  end
  -- A pool too narrow for the type rule: fill without it.
  for _, entry in ipairs(keyed) do
    if #out >= size then break end
    if not taken[entry.id] then take(entry.id) end
  end
  return out
end

-- ------------------------------------------------------------ the dress

Generated.STATS = { "hp", "attack", "defense", "speed", "specialAttack", "specialDefense" }
Generated.NO_BERRY = { "LEFTOVERS", "LIFE_ORB", "EXPERT_BELT", "SHELL_BELL", "QUICK_CLAW", "SCOPE_LENS" }

-- `n` perfect DVs (15) on the mon's DVs, the stats picked by the hash.
function Generated.perfect(dvs, n, h)
  if type(dvs) ~= "table" then return dvs end
  local open = {}
  for _, key in ipairs(Generated.STATS) do open[#open + 1] = key end
  for i = 1, math.min(n, #open) do
    local k = hash(i, h or 0) % #open + 1
    dvs[open[k]] = 15
    table.remove(open, k)
  end
  return dvs
end

-- The mons built and dressed: `env` = { data (the game's), badges, seed,
-- difficulty, tier, itemId(id) -> engine id, newMon(species, level) ->
-- mon, restat(mon), cls (the class index) }.  Hard's sets on every
-- difficulty (Ultra's on Ultra); from tier 5 three perfect DVs and no
-- berry, from tier 10 six.
function Generated.dress(team, env)
  local BASE = ROOT .. "battle.challenge."
  local Sets = require(BASE .. "Sets")
  local Items = require(BASE .. "Items")
  local data = env.data or {}
  local party = {}
  for _, row in ipairs(team) do
    local mon = env.newMon(row.species, row.level)
    if mon then
      mon.item = nil
      party[#party + 1] = mon
    end
  end
  local difficulty = env.difficulty == "ultra" and "ultra" or "hard"
  local badges = math.max(env.badges or 0, 8)
  Sets.team(party, { badges = badges, data = data, share = Sets.share(difficulty, badges),
    classIndex = env.cls, member = env.seed })
  local tier = env.tier
  for slot, mon in ipairs(party) do
    if tier and tier >= 10 then
      Generated.perfect(mon.dvs, 6, hash(slot, env.seed or 0))
    elseif tier and tier >= 5 then
      Generated.perfect(mon.dvs, 3, hash(slot, env.seed or 0))
    end
    if env.restat then env.restat(mon) end
  end
  Items.team(party, {
    badges = badges, classIndex = env.cls, member = env.seed,
    species = function(id) return data.pokemon and data.pokemon[id] end,
    moveDef = function(id) return data.moves and data.moves[id] end,
    itemId = env.itemId,
  })
  if tier and tier >= 5 then
    local used = {}
    for _, mon in ipairs(party) do if mon.item then used[mon.item] = true end end
    for slot, mon in ipairs(party) do
      if mon.item and tostring(mon.item):match("BERRY$") then
        for k = 0, #Generated.NO_BERRY - 1 do
          local id = Generated.NO_BERRY[(hash(slot, env.seed or 0, 3) + k) % #Generated.NO_BERRY + 1]
          local engine = env.itemId and env.itemId(id) or id
          if not used[engine] and data.items and data.items[engine] then
            used[engine], mon.item = true, engine
            break
          end
        end
      end
    end
  end
  for _, mon in ipairs(party) do
    mon.hp = mon.maxHp or (mon.stats and mon.stats.hp) or mon.hp
  end
  return party
end

return Generated
