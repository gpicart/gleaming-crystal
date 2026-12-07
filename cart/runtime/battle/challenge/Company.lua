-- A third Pokemon for short teams on Hard (ai-wild plan, PR 5; gpicart,
-- 2026-11-15 09:51: a third of the short teams, not all).
--
-- Who: an ordinary trainer of DIFFICULTY Hard or Ultra (Challenge.kind
-- "trainer": one badge or more, not a boss, not a prebuilt team) whose
-- team has one or two Pokemon.  On Hard, the ones whose class and trainer
-- hash to 0 modulo 3, so it is always the same third of them, on every
-- save and every rematch.  On Ultra every one, up to three Pokemon
-- (docs/dev/ai-trainers-difficulty-plan.md, PR 5: Ultra's identity).
--
-- The species: from the grass, cave or water table of the map the trainer
-- stands on, any time of day, at its highest stage legal at the level
-- (Generated.stageAt), never one the team already has, never a legendary
-- or another "no eggs" species.  On a map with no table (a gym, a
-- building, a city), or when the table has none left, a species of the
-- reachable regions' pool (Generated.pool) that has one of the team's
-- main types (the ones most of its Pokemon share), which keeps a gym's
-- trainers on the gym's type.
-- Which one: a hash of the class, the trainer and the slot.
--
-- A Rocket (Company.ROCKET): from the heist's Rocket pool (Heist.pool, the
-- lines of the Rocket rows; docs/dev/rocket-teams-plan.md, PR 2) instead
-- of the map's table, so a grunt in a cave does not bring a Geodude; never
-- a Tyranitar.  The map's way only when that pool has none left.
--
-- Never for a scripted team whose size is the point (Company.EXEMPT):
-- the Kimono Girls each bring one Eevee evolution (playtest,
-- 2026-11-18); for the same reason Giovanni's Mewtwo at the Cinnabar Lab
-- and Victor's surfing Pikachu at the Route 19 beach house stay alone.
--
-- The level: the team's lowest (after LEVEL SCALING).  The new Pokemon
-- goes first, so the trainer's own stay last: the prize money (the last
-- Pokemon's level) and the ace do not change.  RANDOMIZER All maps it like
-- the rest of the team.  Then it takes phase 18's sets and items with the
-- others (Challenge.trainerParty calls this first).
local MODULE = ...
local BASE = MODULE and MODULE:match("^(.-)[^%.]+$") or "cart.runtime.battle.challenge."
local RUNTIME = BASE:match("^(.-)battle%.challenge%.$") or "cart.runtime."

local Company = {}

Company.MOD = 3
Company.state = { stats = { teams = 0, mons = 0 } }
local st = Company.state

local function generated() return require(RUNTIME .. "challenge.Generated") end

-- Is this trainer one of the chosen third?
function Company.chosen(classIndex, member)
  return generated().hash(tonumber(classIndex) or 0, tonumber(member) or 0) % Company.MOD == 0
end

-- Classes whose short teams stay as the ROM has them, by class id
-- (Giovanni's other team already has six).
Company.EXEMPT = { KIMONO_GIRL = true, GIOVANNI = true, VICTOR = true }

-- The Rocket classes (Heist.ROCKET_CLASSES and the scientists), and what
-- they never get.
Company.ROCKET = { GRUNTM = true, GRUNTF = true, ROCKET_SCIENTIST = true, PROTON = true, PETREL = true,
  ARIANA = true, ARCHER = true }
Company.ROCKET_NEVER = { TYRANITAR = true }

function Company.rocket(class)
  return type(class) == "table" and Company.ROCKET[class.id] == true
end

function Company.exempt(class)
  return type(class) == "table" and Company.EXEMPT[class.id] == true
end

-- How many Pokemon to add to a team of `size` on `difficulty`: Hard one,
-- Ultra up to three.
function Company.count(size, difficulty)
  if size == 1 then return difficulty == "ultra" and 2 or 1 end
  if size == 2 then return 1 end
  return 0
end

-- Does this trainer get company on `difficulty`?  Hard: the chosen third;
-- Ultra: all.
function Company.picked(classIndex, member, difficulty)
  if difficulty == "ultra" then return true end
  return Company.chosen(classIndex, member)
end

local LEGENDARY = {
  ARTICUNO = true, ZAPDOS = true, MOLTRES = true, MEWTWO = true, MEW = true,
  RAIKOU = true, ENTEI = true, SUICUNE = true, LUGIA = true, HO_OH = true, CELEBI = true,
}

-- The base species of a map's grass (every time of day) and water tables,
-- in table order, no repeats.
function Company.mapSpecies(encounters, mapId)
  local out, seen = {}, {}
  local function add(species)
    if type(species) == "string" and not seen[species] then seen[species] = true out[#out + 1] = species end
  end
  local grass = encounters and encounters.grass and encounters.grass[mapId]
  if grass and type(grass.slots) == "table" then
    for _, key in ipairs({ "MORN", "DAY", "NITE" }) do
      for _, slot in ipairs(grass.slots[key] or {}) do add(slot.species) end
    end
  end
  local water = encounters and encounters.water and encounters.water[mapId]
  for _, slot in ipairs(water and water.slots or {}) do add(slot.species) end
  return out
end

local function typesOf(pokemon, id)
  local def = pokemon and pokemon[id]
  return type(def) == "table" and def.types or {}
end

-- The team's main types: the ones most of its Pokemon have.  A Bug
-- Catcher with Paras (Bug/Grass) and Venonat (Bug/Poison) answers Bug
-- only, so a Ghost/Poison Gastly does not join Bugsy's gym (playtest,
-- 2026-11-16).  A tie goes to the first (primary) types: a lone Exeggutor
-- (Grass/Psychic) answers Grass, so Picnicker Tanya in Erika's gym does
-- not get a Slowking (playtest, 2026-12-02).
function Company.mainTypes(pokemon, team)
  local count, first, best = {}, {}, 0
  for _, mon in ipairs(team) do
    local seen = {}
    for i, t in ipairs(typesOf(pokemon, mon.species)) do
      if not seen[t] then
        seen[t] = true
        count[t] = (count[t] or 0) + 1
        if i == 1 then first[t] = (first[t] or 0) + 1 end
        if count[t] > best then best = count[t] end
      end
    end
  end
  local top = 0
  for t, n in pairs(count) do
    if n == best then top = math.max(top, first[t] or 0) end
  end
  local main = {}
  for t, n in pairs(count) do
    if n == best and (first[t] or 0) == top then main[t] = true end
  end
  return main
end

local function sharesType(pokemon, id, main)
  for _, t in ipairs(typesOf(pokemon, id)) do
    if main[t] then return true end
  end
  return false
end

-- The species for slot `k` (1-based among the added), or nil.  `env`:
-- pokemon, encounters, mapId, pool() (the fallback's base species),
-- classIndex, member, level, team (the party so far).
function Company.pick(env, k)
  local G = generated()
  local pokemon = env.pokemon or {}
  local have = {}
  for _, mon in ipairs(env.team or {}) do
    have[mon.species] = true
    have[G.base(pokemon, mon.species)] = true
  end
  local h = G.hash(tonumber(env.classIndex) or 0, tonumber(env.member) or 0, k)
  local function usable(species)
    -- A map's table can list an evolved species (Union Cave's Quagsire):
    -- from its first stage, so the level decides the stage (a Quagsire at
    -- 12 was a Wooper; playtest, 2026-11-16).
    local base = G.base(pokemon, species) or species
    local def = pokemon[base]
    if type(def) ~= "table" or not def.baseStats or LEGENDARY[base] or G.noEggs(def) then return nil end
    local id = G.stageAt(pokemon, base, env.level or 1, h)
    if have[id] or have[base] or LEGENDARY[id] then return nil end
    if env.rocketPool and Company.ROCKET_NEVER[id] then return nil end
    return id
  end
  local function choose(list)
    local ok = {}
    for _, base in ipairs(list) do
      local id = usable(base)
      if id then ok[#ok + 1] = id end
    end
    if #ok == 0 then return nil end
    return ok[h % #ok + 1]
  end
  local id
  if env.rocketPool then
    id = choose(env.rocketPool() or {})
    if id then return id, "rocket" end
  end
  id = choose(Company.mapSpecies(env.encounters, env.mapId))
  if id then return id, "map" end
  local typed = {}
  local main = Company.mainTypes(pokemon, env.team or {})
  for _, species in ipairs(env.pool and env.pool() or {}) do
    local base = G.base(pokemon, species) or species
    local stage = G.stageAt(pokemon, base, env.level or 1, h)
    if sharesType(pokemon, stage, main) then typed[#typed + 1] = base end
  end
  id = choose(typed)
  if id then return id, "type" end
  return nil
end

-- The step: adds the company to `party` in place, first.  `entry` the
-- trainer, `env`: difficulty, pokemon, encounters, mapId, pool(),
-- rocketPool() (the heist's Rocket pool, for the Rocket classes),
-- newMon(species, level), randomize(species) (RANDOMIZER All, optional).
-- Answers how many were added.
function Company.team(entry, party, env)
  if type(party) ~= "table" then return 0 end
  local size = 0
  for _, mon in ipairs(party) do if not mon.isEgg then size = size + 1 end end
  local n = Company.count(size, env.difficulty)
  if n == 0 then return 0 end
  if Company.exempt(entry and entry.class) then return 0 end
  local classIndex = entry and entry.class and entry.class.index
  local member = entry and entry.member
  if not Company.picked(classIndex, member, env.difficulty) then return 0 end
  local low = math.huge
  for _, mon in ipairs(party) do if not mon.isEgg then low = math.min(low, tonumber(mon.level) or 1) end end
  if low == math.huge then return 0 end
  local team = {}
  for _, mon in ipairs(party) do team[#team + 1] = mon end
  local added = {}
  for k = 1, n do
    local species = Company.pick({ pokemon = env.pokemon, encounters = env.encounters, mapId = env.mapId,
      pool = env.pool, classIndex = classIndex, member = member, level = low, team = team,
      rocketPool = Company.rocket(entry and entry.class) and env.rocketPool or nil }, k)
    if not species then break end
    local final = env.randomize and env.randomize(species) or species
    local mon = env.newMon(final, low)
    if not mon then break end
    mon.cartCompany = species
    added[#added + 1] = mon
    team[#team + 1] = { species = species }
  end
  for i = #added, 1, -1 do table.insert(party, 1, added[i]) end
  if #added > 0 then
    st.stats.teams = st.stats.teams + 1
    st.stats.mons = st.stats.mons + #added
  end
  return #added
end

return Company
