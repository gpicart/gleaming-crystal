-- The randomizer: a start row RANDOMIZER Off / Wild / All
-- and, when it is not Off, a SEED row, both asked at NEW GAME only.
--
-- The mapping is one species-to-species permutation built from the seed:
-- the species sorted by base stat total, cut into bands where each species
-- is within 20 % of the band's first (about ±10 % around its middle), a
-- band of one joined to the band before it, and each band shuffled with a
-- generator of the cart's own seeded from the seed (not the game's RNG, so
-- one seed is one mapping on every machine).  The legendaries are out of
-- both sides; Unown is fixed; the forms with their own rows are not species
-- of the mapping (the wild slots' regional forms are dropped while the
-- randomizer is on).
--
--   * Wild: the grass, water, swarm, fishing, headbutt and rock tables
--     (data.gen2Encounters, rewritten in place with the originals kept, so
--     the Pokedex's area page and the DexNav follow).  The Bug-Catching
--     Contest and the roamers keep theirs.
--   * All: Wild, the three starters of Elm's lab (their pokepic, cry,
--     givepoke and the name of Lyra's pick), and every trainer's Pokemon
--     (the `trainer.party` chain, before LEVEL SCALING and the phase 18
--     rules): the species is mapped, the level and the held item stay, the
--     row's moves go (they fit the old species) for the last four level-up
--     moves.  The facilities' maps and prebuilt teams are left alone.
--   * Statics, gifts, eggs, trades and the roamers are never mapped.
--
-- The seed is save.gleamingRandomizer.seed (five digits), shown on the
-- trainer card's licence (ui/TrainerCardScreen.lua).  The tables are rewritten whenever the save in
-- play has another mode or seed than the last one applied (a map entered, a
-- save loaded), and restored when it has none.
local MODULE = ...
local ROOT = (MODULE or ""):gsub("Randomizer$", "")

local Randomizer = {}

Randomizer.LEGENDARY = {
  ARTICUNO = true, ZAPDOS = true, MOLTRES = true, MEWTWO = true, MEW = true,
  RAIKOU = true, ENTEI = true, SUICUNE = true, LUGIA = true, HO_OH = true, CELEBI = true,
}
Randomizer.FIXED = { UNOWN = true }
Randomizer.BAND = 1.2
Randomizer.SEED_MAX = 99999
-- The wild tables left alone.
Randomizer.KEEP_TABLES = { bugContest = true, roamMons = true }
Randomizer.STARTERS = { "CHIKORITA", "CYNDAQUIL", "TOTODILE" }
Randomizer.STARTER_OPS = { pokepic = true, cry = true, givepoke = true, getmonname = true }

Randomizer.state = { options = nil, applied = nil }

-- ------------------------------------------------------------ the generator

-- A 31-bit linear congruential generator (glibc's constants), exact in
-- doubles; `next(n)` answers 1..n.
function Randomizer.generator(seed)
  local state = (tonumber(seed) or 0) % 2147483648
  local g = {}
  function g.next(n)
    state = (state * 1103515245 + 12345) % 2147483648
    return math.floor(state / 65536) % n + 1
  end
  return g
end

-- ------------------------------------------------------------ the mapping

function Randomizer.bst(def)
  local s = type(def) == "table" and def.baseStats or {}
  return (s.hp or 0) + (s.attack or 0) + (s.defense or 0) + (s.speed or 0)
    + (s.specialAttack or 0) + (s.specialDefense or 0)
end

-- The species of the mapping from the species table: { id, bst }, sorted by
-- total then id.
function Randomizer.pool(pokemon)
  local list = {}
  for id, def in pairs(pokemon or {}) do
    if type(id) == "string" and type(def) == "table" and def.baseStats and id ~= "EGG"
        and not Randomizer.LEGENDARY[id] and not Randomizer.FIXED[id] then
      list[#list + 1] = { id = id, bst = Randomizer.bst(def) }
    end
  end
  table.sort(list, function(a, b)
    if a.bst ~= b.bst then return a.bst < b.bst end
    return a.id < b.id
  end)
  return list
end

-- The bands of a sorted pool.
function Randomizer.bands(pool)
  local bands = {}
  local current
  for _, s in ipairs(pool) do
    if current and s.bst <= current.first * Randomizer.BAND then
      current.members[#current.members + 1] = s.id
    else
      current = { first = s.bst, members = { s.id } }
      bands[#bands + 1] = current
    end
  end
  -- A band of one joins the band before it (or after it, for the first).
  local i = 1
  while i <= #bands do
    if #bands[i].members < 2 and #bands > 1 then
      local into = bands[i - 1] or bands[i + 1]
      for _, id in ipairs(bands[i].members) do into.members[#into.members + 1] = id end
      table.remove(bands, i)
    else
      i = i + 1
    end
  end
  return bands
end

-- The permutation: { from -> to }.
function Randomizer.mapping(seed, pokemon)
  local g = Randomizer.generator(seed)
  local map = {}
  for _, band in ipairs(Randomizer.bands(Randomizer.pool(pokemon))) do
    local shuffled = {}
    for i, id in ipairs(band.members) do shuffled[i] = id end
    for i = #shuffled, 2, -1 do
      local j = g.next(i)
      shuffled[i], shuffled[j] = shuffled[j], shuffled[i]
    end
    for i, id in ipairs(band.members) do map[id] = shuffled[i] end
  end
  return map
end

function Randomizer.mapped(map, species)
  return (map and map[species]) or species
end

-- ------------------------------------------------------------ the save

function Randomizer.mode(save)
  local Options = Randomizer.state.options
  return Options and Options.get(save, "randomizer") or "off"
end

function Randomizer.seed(save)
  local r = type(save) == "table" and save.gleamingRandomizer
  return r and tonumber(r.seed) or nil
end

function Randomizer.setSeed(save, seed)
  save.gleamingRandomizer = save.gleamingRandomizer or {}
  save.gleamingRandomizer.seed = math.floor(tonumber(seed) or 0) % (Randomizer.SEED_MAX + 1)
end

function Randomizer.roll(random)
  random = random or function(n) return math.random(n) end
  return random(Randomizer.SEED_MAX + 1) - 1
end

function Randomizer.seedText(seed)
  return ("%05d"):format(tonumber(seed) or 0)
end

-- The mapping in play for a save, or nil.
function Randomizer.forSave(save, pokemon)
  local mode = Randomizer.mode(save)
  local seed = Randomizer.seed(save)
  if mode == "off" or not seed then return nil, mode end
  return Randomizer.mapping(seed, pokemon), mode
end

-- ------------------------------------------------------------ the wild

-- Every slot of the live tables (a table with a species the engine has),
-- with its species as the cache gave it.
function Randomizer.collectSlots(encounters, pokemon)
  local slots, seen = {}, {}
  local function walk(t)
    if type(t) ~= "table" or seen[t] then return end
    seen[t] = true
    if type(t.species) == "string" and pokemon[t.species] then
      slots[#slots + 1] = { slot = t, species = t.species }
    end
    for k, v in pairs(t) do
      if type(v) == "table" and not Randomizer.KEEP_TABLES[k] then walk(v) end
    end
  end
  for k, v in pairs(encounters or {}) do
    if not Randomizer.KEEP_TABLES[k] then walk(v) end
  end
  return slots
end

-- The slots as the mapping says (nil: as the cache gave them).
function Randomizer.applyWild(slots, map)
  for _, s in ipairs(slots) do s.slot.species = Randomizer.mapped(map, s.species) end
end

-- ------------------------------------------------------------ the starters

-- The rows of Elm's lab that name a starter: { row, field values }.
-- `toEngine(n)` turns a Polished species number into its name.
function Randomizer.collectStarters(scripts, toEngine)
  local starters = {}
  for _, id in ipairs(Randomizer.STARTERS) do starters[id] = true end
  local rows = {}
  local keys = {}
  for key, list in pairs(scripts or {}) do
    if type(list) == "table" then
      for _, row in ipairs(list) do
        if type(row) == "table" and row.op == "givepoke" and type(row.species) == "number"
            and starters[toEngine(row.species)] then
          keys[key] = true
        end
      end
    end
  end
  for key in pairs(keys) do
    for _, row in ipairs(scripts[key]) do
      if type(row) == "table" and Randomizer.STARTER_OPS[row.op] and type(row.species) == "number"
          and starters[toEngine(row.species)] then
        rows[#rows + 1] = { row = row, species = row.species, id = row.id,
          arg = type(row.args) == "table" and row.args[1] or nil }
      end
    end
  end
  return rows
end

-- `toPolished(id)` turns a name back into Polished's number.
function Randomizer.applyStarters(rows, map, toEngine, toPolished)
  for _, r in ipairs(rows) do
    local n = r.species
    if map then
      local to = Randomizer.mapped(map, toEngine(r.species))
      n = toPolished(to) or r.species
    end
    r.row.species = n
    if r.id ~= nil then r.row.id = n end
    if r.arg ~= nil and type(r.row.args) == "table" then r.row.args[1] = n end
  end
end

-- ------------------------------------------------------------ the trainers

-- A built team (before LEVEL SCALING): each species mapped, the level and
-- item kept, the moves the new species' last four.  `env`: map, rebuild(mon,
-- species, level).  Returns how many changed.
function Randomizer.trainerParty(entry, party, env)
  if not env.map or type(party) ~= "table" then return 0 end
  local rows = entry and entry.trainer and entry.trainer.party or {}
  for _, row in ipairs(rows) do if row.stats then return 0 end end
  local n = 0
  for _, mon in ipairs(party) do
    local to = Randomizer.mapped(env.map, mon.species)
    if to ~= mon.species then
      env.rebuild(mon, to, mon.level)
      mon.cartRandomized = true
      n = n + 1
    end
  end
  return n
end

-- ------------------------------------------------------------ the wiring

Randomizer.state.slots = nil
Randomizer.state.starters = nil

-- The tables for the save in play.
function Randomizer.refresh(game)
  local data = game and game.data
  local save = game and game.save
  if not (data and data.pokemon) then return end
  local mode = Randomizer.mode(save)
  local seed = Randomizer.seed(save)
  local key = (mode ~= "off" and seed) and (mode .. ":" .. seed) or "off"
  -- ANY STARTER's species (never under All).
  local Starter = require(ROOT .. "Starter")
  local any = mode ~= "all" and Starter.species(save, Randomizer.state.options) or nil
  if any then key = key .. "/starter:" .. any end
  if key == Randomizer.state.applied then return end
  Randomizer.state.applied = key
  local map = key ~= "off" and Randomizer.mapping(seed, data.pokemon) or nil
  Randomizer.state.map = map
  Randomizer.state.mode = mode
  if not Randomizer.state.slots and data.gen2Encounters then
    Randomizer.state.slots = Randomizer.collectSlots(data.gen2Encounters, data.pokemon)
  end
  Randomizer.applyWild(Randomizer.state.slots or {}, map)
  local Forms = require(ROOT .. "Forms")
  if map then
    if Randomizer.state.slotForms == nil then Randomizer.state.slotForms = Forms.state.slotForms or false end
    Forms.state.slotForms = nil
  elseif Randomizer.state.slotForms ~= nil then
    Forms.state.slotForms = Randomizer.state.slotForms or nil
    Randomizer.state.slotForms = nil
  end
  local names = Randomizer.state.names
  if names and data.gen2Scripts then
    if not Randomizer.state.starters then
      Randomizer.state.starters = Randomizer.collectStarters(data.gen2Scripts, names.toName)
    end
    local starterMap = mode == "all" and map or nil
    if any then starterMap = { CHIKORITA = any, CYNDAQUIL = any, TOTODILE = any } end
    Randomizer.applyStarters(Randomizer.state.starters, starterMap, names.toName, names.toNumber)
    if not Randomizer.state.lab then Randomizer.state.lab = Starter.collectLab(data.gen2Scripts, names.toName) end
    Starter.applyLab(Randomizer.state.lab, any, data.pokemon, data.gen2Text)
  end
end

-- The trainers' map for the save in play (All only).
function Randomizer.trainerMap(game)
  Randomizer.refresh(game)
  if Randomizer.state.mode ~= "all" then return nil end
  local mapId = game and game.world and game.world.map and game.world.map.id
  if require(ROOT .. "Snapshot").excludedMap(mapId) then return nil end
  return Randomizer.state.map
end

-- The play style screen's SEED row (ui/PlayStyle.lua draws and edits it).
Randomizer.SEED_ROW = { key = "seed", label = "Seed", custom = true }

function Randomizer.startRows(rows, save)
  local out = {}
  for _, row in ipairs(rows) do
    out[#out + 1] = row
    if row.key == "randomizer" and Randomizer.mode(save) ~= "off" then
      if not Randomizer.seed(save) then Randomizer.setSeed(save, Randomizer.roll()) end
      out[#out + 1] = Randomizer.SEED_ROW
    end
  end
  return out
end

-- Polished's species numbers (the scripts' operands) and names, from the
-- cache's species table.
function Randomizer.names(polished)
  local byNumber = {}
  for id, mon in pairs(polished or {}) do
    if type(mon) == "table" and mon.index then byNumber[mon.index] = id end
  end
  return {
    toName = function(n) return byNumber[n] end,
    toNumber = function(id) local mon = polished[id] return type(mon) == "table" and mon.index or nil end,
  }
end

function Randomizer.apply(mod, Options, cache, Log)
  Randomizer.state.options = Options
  local ok, polished = pcall(cache.data, cache, "pokemon")
  if ok and type(polished) == "table" then Randomizer.state.names = Randomizer.names(polished.pokemon or polished) end
  local function refresh() Randomizer.refresh(mod.game) end
  mod.events:on("map.entered", refresh)
  mod.events:on("save.loaded", refresh)
  mod.events:on("game.ready", refresh)
  if Log then Log.say("randomizer: the start rows RANDOMIZER and SEED (bands of base stat total)") end
end

return Randomizer
