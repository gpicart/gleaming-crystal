-- Polished's stats and identity.
--
-- Polished keeps six DVs (three nibble bytes: HP/Atk, Def/Spe, SAt/SDf,
-- none derived), modern EVs (0-252 a stat, 510 in all), and a personality
-- byte (bits 0-4 the nature, 5-6 the ability slot, 7 shiny) next to a
-- gender bit.  Its stat formula (CalcPkmnStatC, engine/pokemon/
-- mon_stats.asm) reads all of them.
--
-- Where it lives on a mon.  The engine's every path that rebuilds a mon
-- (evolution, the day care, hatching, a fixed battle) hands `mon.dvs` to
-- Mon.new, Mon.stats only receives `dvs` and `statExp`, and the shiny.roll
-- and gender.roll hooks only see `dvs`.  So the cart keeps Polished's five
-- bytes (wDVAndPersonalityBuffer) in the mon's `dvs` table:
--
--   dvs = { hp, attack, defense, speed, specialAttack, specialDefense,
--           special = specialAttack,   -- what the engine's readers ask for
--           nature = "ADAMANT",        -- a name from NATURES
--           abilitySlot = 1 | 2 | 3,   -- 3 is the hidden ability
--           shiny = bool, female = bool }
--
-- and its EVs in `mon.statExp`, keyed by the six stats (a Crystal stat exp
-- table has `special`; an EV table has `specialAttack` and no `special`).
-- A `dvs` table with a `nature` is Polished's; anything else is Crystal's
-- and is read through `Stats.view`.
--
-- Everything here is a pure function except `Stats.apply`, which patches
-- the engine (docs/dev/cart-seams.md).
local Stats = {}

-- STAT_HP .. STAT_SDEF (constants/battle_constants.asm), in that order.
Stats.ORDER = { "hp", "attack", "defense", "speed", "specialAttack", "specialDefense" }
-- The cache's trainer spreads spell them as in tr_dvs/tr_evs.
Stats.SHORT = { hp = "hp", attack = "atk", defense = "def", speed = "spe",
  specialAttack = "sat", specialDefense = "sdf" }

-- constants/nature_constants.asm, in order (index 0 = HARDY).
Stats.NATURES = {
  "HARDY", "LONELY", "BRAVE", "ADAMANT", "NAUGHTY",
  "BOLD", "DOCILE", "RELAXED", "IMPISH", "LAX",
  "TIMID", "HASTY", "SERIOUS", "JOLLY", "NAIVE",
  "MODEST", "MILD", "QUIET", "BASHFUL", "RASH",
  "CALM", "GENTLE", "SASSY", "CAREFUL", "QUIRKY",
}
Stats.NEUTRAL_NATURE = "HARDY"

-- constants/pokemon_data_constants.asm and constants/battle_constants.asm.
Stats.MAX_DV = 15
Stats.MAX_EV = 252
Stats.EV_LIMIT = 510
Stats.MAX_STAT = 999
Stats.STAT_MIN_NORMAL = 5
Stats.STAT_MIN_HP = 10
Stats.SHINY_NUMERATOR = 16          -- of 65536, after a 1/256 first roll
Stats.CHARMED_SHINY_NUMERATOR = 48
Stats.HIDDEN_ABILITY_BELOW = 13     -- `cp 1 + 5 percent`
Stats.BASE_HAPPINESS = 70
Stats.TRAINER_HAPPINESS = 160       -- MAX_RETURN_HAPPINESS
Stats.VITAMIN_EVS = 10
Stats.POWER_ITEM_EVS = 8

-- data/pokemon/legendary_mons.asm, LegendaryMons (not UberMons): three
-- perfect DVs (ApplyLegendaryDVs).
Stats.LEGENDARIES = { ARTICUNO = true, ZAPDOS = true, MOLTRES = true,
  RAIKOU = true, ENTEI = true, SUICUNE = true }

-- BaseData's gender nibble (GENDER_F0 .. GENDER_F100, GENDER_UNKNOWN): a
-- random 0-7 below the ratio is female.
Stats.GENDER_RATIO = {
  GENDER_F0 = 0, GENDER_F12_5 = 1, GENDER_F25 = 2, GENDER_F37_5 = 3,
  GENDER_F50 = 4, GENDER_F62_5 = 5, GENDER_F75 = 6, GENDER_F87_5 = 7,
  GENDER_F100 = 8,
}

-- The held effects GiveBattleEVs reads (data/items/attributes.asm).
Stats.POWER_ITEMS = {
  HELD_EV_HP_UP = "hp", HELD_EV_ATK_UP = "attack", HELD_EV_DEF_UP = "defense",
  HELD_EV_SPE_UP = "speed", HELD_EV_SAT_UP = "specialAttack", HELD_EV_SDF_UP = "specialDefense",
}

-- Polished's type order (constants/type_constants.asm), for Hidden Power.
Stats.TYPES = {
  [0] = "NORMAL", "FIGHTING", "FLYING", "POISON", "GROUND", "ROCK", "BUG", "GHOST", "STEEL",
  "FIRE", "WATER", "GRASS", "ELECTRIC", "PSYCHIC", "ICE", "DRAGON", "DARK", "FAIRY",
}

local floor = math.floor

local NATURE_INDEX = {}
for i, name in ipairs(Stats.NATURES) do NATURE_INDEX[name] = i - 1 end

function Stats.natureIndex(name)
  return NATURE_INDEX[name]
end

function Stats.natureName(index)
  return Stats.NATURES[(index or 0) + 1]
end

-- GetNatureStatMultiplier: 9, 10 or 11 (tenths) for stat index 1-6.  The
-- raised stat is index / 5 + 2, the lowered one index % 5 + 2; the five
-- natures that name the same stat twice are neutral.  HP never changes.
function Stats.natureMultiplier(nature, stat)
  local n = type(nature) == "number" and nature or NATURE_INDEX[nature]
  if stat == 1 or n == nil or n >= #Stats.NATURES then return 10 end
  local up, down = floor(n / 5) + 2, n % 5 + 2
  if down == stat then
    if up == stat then return 10 end
    return 9
  end
  if up == stat then return 11 end
  return 10
end

-- The raised and lowered stat keys of a nature (nil, nil if neutral).
function Stats.natureStats(nature)
  local n = NATURE_INDEX[nature]
  if n == nil then return nil, nil end
  local up, down = floor(n / 5) + 2, n % 5 + 2
  if up == down then return nil, nil end
  return Stats.ORDER[up], Stats.ORDER[down]
end

function Stats.isPolished(dvs)
  return type(dvs) == "table" and dvs.nature ~= nil
end

-- An EV table has the six keys; Crystal's stat exp table has `special`.
function Stats.isEVs(t)
  return type(t) == "table" and t.special == nil
end

function Stats.newEVs()
  return { hp = 0, attack = 0, defense = 0, speed = 0, specialAttack = 0, specialDefense = 0 }
end

local function hpDvOf(dvs)
  local function bit(v) return (v or 0) % 2 end
  local special = dvs.special or dvs.specialAttack or dvs.specialDefense
  return bit(dvs.attack) * 8 + bit(dvs.defense) * 4 + bit(dvs.speed) * 2 + bit(special)
end

-- Crystal's stat exp -> EVs: the square root the stat formula takes
-- (ceil, like GetSquareRoot), capped at 252, then FixPlayerEVs.
function Stats.evsFromStatExp(statExp)
  local evs = Stats.newEVs()
  if type(statExp) ~= "table" then return evs end
  local function root(v)
    v = math.max(0, tonumber(v) or 0)
    return math.min(Stats.MAX_EV, math.ceil(math.sqrt(v)))
  end
  for _, key in ipairs({ "hp", "attack", "defense", "speed" }) do evs[key] = root(statExp[key]) end
  local special = statExp.special or statExp.specialAttack
  evs.specialAttack = root(special)
  evs.specialDefense = root(statExp.special or statExp.specialDefense)
  Stats.fixEVs(evs)
  return evs
end

-- The six DVs a stat formula reads, from either shape (a Crystal table's HP
-- DV is its four low bits and its one Special DV feeds both specials).
function Stats.view(dvs)
  dvs = dvs or {}
  if Stats.isPolished(dvs) then return dvs end
  local special = dvs.special
  if special == nil then special = dvs.specialAttack or dvs.specialDefense end
  return {
    hp = hpDvOf(dvs), attack = dvs.attack or 0, defense = dvs.defense or 0, speed = dvs.speed or 0,
    specialAttack = dvs.specialAttack or special or 0,
    specialDefense = dvs.specialDefense or special or 0,
    special = special or 0,
  }
end

function Stats.evView(statExp)
  if statExp == nil then return Stats.newEVs() end
  if Stats.isEVs(statExp) then return statExp end
  return Stats.evsFromStatExp(statExp)
end

-- The play style options the formula reads: NATURES_OPT
-- (GetNature answers NO_NATURE when off), the EV gain (EVS_OPT_DISABLED
-- leaves the EVs out of GetStat; Classic and Modern count them; only
-- Modern caps the total at 510) and PERFECT_IVS_OPT (every DV reads 15).
-- Options.lua replaces this with the save's; the default is Polished's.
Stats.DEFAULT_SETTINGS = { natures = true, evs = "modern", perfectStats = false }
function Stats.settings() return Stats.DEFAULT_SETTINGS end

-- The 510 total, or nil when the EV gain is not Modern.
function Stats.evLimit()
  local s = Stats.settings() or Stats.DEFAULT_SETTINGS
  if s.evs == "modern" then return Stats.EV_LIMIT end
  return nil
end

-- A stat a Hyper Training (Bottle Cap) maxed reads 15 too (GetStat's
-- .hyper_training_loop); the stored DV stays.
local function dvFor(d, key, settings)
  if settings.perfectStats then return 15 end
  if type(d.hyperTrained) == "table" and d.hyperTrained[key] then return 15 end
  return d[key] or 0
end

-- CalcPkmnStatC for all six stats.  `dvs` and `evs` in either shape.
function Stats.calc(baseStats, dvs, level, evs)
  baseStats = baseStats or {}
  local d = Stats.view(dvs)
  local e = Stats.evView(evs)
  local settings = Stats.settings() or Stats.DEFAULT_SETTINGS
  local useEVs = settings.evs ~= "off"
  local nature = settings.natures ~= false and d.nature or nil
  level = level or 1
  local out = {}
  for i, key in ipairs(Stats.ORDER) do
    local ev = useEVs and (e[key] or 0) or 0
    local x = ((baseStats[key] or 1) + dvFor(d, key, settings)) * 2 + 1 + floor(ev / 4)
    local value = floor(x * level / 100)
    if i == 1 then
      value = value + level + Stats.STAT_MIN_HP
    else
      value = value + Stats.STAT_MIN_NORMAL
    end
    if value >= 1000 then value = Stats.MAX_STAT end
    if nature then value = floor(value * Stats.natureMultiplier(nature, i) / 10) end
    out[key] = value
  end
  return out
end

-- GetEVTotal.
function Stats.evTotal(evs)
  local total = 0
  for _, key in ipairs(Stats.ORDER) do total = total + (evs[key] or 0) end
  return total
end

-- FixPlayerEVs: over 510, every EV drops to a multiple of 4, then 4 comes
-- off each nonzero stat in turn (HP first) until the total fits.
function Stats.fixEVs(evs)
  if not Stats.evLimit() then return evs end
  if Stats.evTotal(evs) <= Stats.EV_LIMIT then return evs end
  for _, key in ipairs(Stats.ORDER) do evs[key] = (evs[key] or 0) - (evs[key] or 0) % 4 end
  while Stats.evTotal(evs) > Stats.EV_LIMIT do
    for _, key in ipairs(Stats.ORDER) do
      if evs[key] > 0 then evs[key] = evs[key] - 4 end
      if Stats.evTotal(evs) <= Stats.EV_LIMIT then return evs end
    end
  end
  return evs
end

-- A trainer's spread a player could have (gpicart, 2026-12-03: Hard's
-- bosses had 252 in all six stats, 1512 in all).  Over the 510 total, the
-- stats in `first` (the role's two, Sets.spread) keep theirs, then HP, then
-- the rest in Stats.ORDER, each at most 252, until the 510 are spent; the
-- others drop to 0.  Within the total, or with no total (EV GAIN Classic
-- or Off), nothing changes.  In place; answers whether it changed.
function Stats.legalEVs(evs, first)
  local limit = Stats.evLimit()
  if type(evs) ~= "table" or not limit or Stats.evTotal(evs) <= limit then return false end
  local order, seen = {}, {}
  local function push(key)
    if key and not seen[key] then seen[key] = true; order[#order + 1] = key end
  end
  for _, key in ipairs(first or {}) do push(key) end
  push("hp")
  for _, key in ipairs(Stats.ORDER) do push(key) end
  local left = limit
  for _, key in ipairs(order) do
    local v = math.min(evs[key] or 0, Stats.MAX_EV, left)
    evs[key] = v
    left = left - v
  end
  return true
end

-- GiveBattleEVs for one mon.  `yield` is BaseData's two bits per stat (the
-- cache's `evYield`); `opts.powerStat` the stat a power item boosts,
-- `opts.pokerus` and `opts.macho` double.  Each stat stops at 252 and,
-- past 510 in all, gives back the overflow (.FixEVOverflow).  Returns the
-- gains.
function Stats.gainEVs(evs, yield, opts)
  opts = opts or {}
  yield = yield or {}
  local gains = {}
  for _, key in ipairs(Stats.ORDER) do
    local a = yield[key] or 0
    if opts.powerStat == key then a = a + Stats.POWER_ITEM_EVS end
    if opts.pokerus then a = a * 2 end
    if opts.macho then a = a * 2 end
    local before = evs[key] or 0
    local value = before + a
    if value > Stats.MAX_EV then value = Stats.MAX_EV end
    evs[key] = value
    local limit = Stats.evLimit()
    local total = Stats.evTotal(evs)
    if limit and total > limit then evs[key] = evs[key] - (total - limit) end
    gains[key] = evs[key] - before
  end
  return gains
end

-- VitaminEffect + CheckEVCap: 10 more EVs in one stat, as far as 252 and the
-- 510 total allow.  Returns the EVs added (0 = no effect).
function Stats.vitamin(evs, key)
  Stats.fixEVs(evs)
  local others = Stats.evTotal(evs) - (evs[key] or 0)
  local max = Stats.MAX_EV
  if Stats.evLimit() and others >= Stats.EV_LIMIT - Stats.MAX_EV then max = Stats.EV_LIMIT - others end
  local room = max - (evs[key] or 0)
  local add = math.min(Stats.VITAMIN_EVS, room)
  if add <= 0 then return 0 end
  evs[key] = (evs[key] or 0) + add
  return add
end

-- The DV bytes <-> the six values.
function Stats.fromBytes(b0, b1, b2)
  return {
    hp = floor(b0 / 16), attack = b0 % 16,
    defense = floor(b1 / 16), speed = b1 % 16,
    specialAttack = floor(b2 / 16), specialDefense = b2 % 16,
  }
end

function Stats.toBytes(d)
  return d.hp * 16 + d.attack, d.defense * 16 + d.speed, d.specialAttack * 16 + d.specialDefense
end

-- ApplyLegendaryDVs on the three bytes: a random byte whose top six bits
-- hold exactly three ones picks the stats (bit 7 HP .. bit 2 SDf) that go
-- to 15.
function Stats.legendaryDVs(bytes, random)
  local r, count
  repeat
    r = random(256)
    count = 0
    for bit = 2, 7 do if floor(r / 2 ^ bit) % 2 == 1 then count = count + 1 end end
  until count == 3
  local function set(bit) return floor(r / 2 ^ bit) % 2 == 1 end
  -- bytes[3] = SAt/SDf, bytes[2] = Def/Spe, bytes[1] = HP/Atk
  local pairs_ = { { 3, 2, 3 }, { 2, 4, 5 }, { 1, 6, 7 } } -- byte, low-nibble bit, high-nibble bit
  for _, p in ipairs(pairs_) do
    local b = bytes[p[1]]
    if set(p[2]) then b = b - b % 16 + 15 end
    if set(p[3]) then b = 0xf0 + b % 16 end
    bytes[p[1]] = b
  end
  return bytes
end

local function withPersonality(d, nature, slot, shiny, female)
  d.special = d.specialAttack
  d.nature = nature
  d.abilitySlot = slot
  d.shiny = shiny and true or false
  d.female = female and true or false
  return d
end

-- The gender bit from a 0-7 value and the species' ratio name.
function Stats.femaleFor(value, ratio)
  local index = Stats.GENDER_RATIO[ratio]
  if index == nil then return false end
  return value < index
end

-- TryAddMonToParty's .random_dvs for a wild or gift mon.
--   random(n)   0..n-1
--   opts.species, opts.ratio (the species' gender name),
--   opts.wild, opts.battleType ("grotto" | "never_shiny" | nil),
--   opts.leadNature (the lead's, when its ability is Synchronize),
--   opts.leadCuteCharm (the lead's ability is Cute Charm and it is no egg),
--   opts.leadFemale, opts.shinyCharm.
function Stats.roll(random, opts)
  opts = opts or {}
  local bytes = { random(256), random(256), random(256) }
  if Stats.LEGENDARIES[opts.species] or opts.battleType == "never_shiny" then
    Stats.legendaryDVs(bytes, random)
  end
  local d = Stats.fromBytes(bytes[1], bytes[2], bytes[3])
  local nature = opts.leadNature or Stats.natureName(random(#Stats.NATURES))
  local slot
  if opts.wild and opts.battleType == "grotto" then
    slot = 3
  else
    local r = random(256)
    if r < Stats.HIDDEN_ABILITY_BELOW then slot = 3
    elseif r % 2 == 0 then slot = 2
    else slot = 1 end
  end
  local shiny = false
  if not (opts.wild and (opts.battleType == "never_shiny" or opts.battleType == "grotto")) then
    if random(256) == 0 then
      local numerator = opts.shinyCharm and Stats.CHARMED_SHINY_NUMERATOR or Stats.SHINY_NUMERATOR
      shiny = random(256) < numerator
    end
    -- SHINY ODDS (the cart's option): one more roll when the
    -- ROM's said no.
    if not shiny and opts.extraShiny then shiny = opts.extraShiny(random) and true or false end
  end
  local value
  if opts.leadCuteCharm and random(3) ~= 0 then
    -- `cp FEMALE` on the whole gender/form byte: a lead with a form (every
    -- party mon has one) never equals $80, so the forced value is always 0.
    value = (opts.leadFemale and opts.leadFormless) and 7 or 0
  else
    value = random(256) % 8
  end
  return withPersonality(d, nature, slot, shiny, Stats.femaleFor(value, opts.ratio))
end

-- An engine-built Crystal DV table turned Polished's, in place: the four
-- DVs it carries are kept (an Unown's letter, a fixed battle's DVs), the
-- HP and Special Defense DVs and the personality are rolled.  A Crystal
-- shiny pattern stays shiny (the engine's forced-shiny battles).
function Stats.upgrade(dvs, random, opts)
  local rolled = Stats.roll(random, opts)
  local vanillaShiny = dvs.speed == 10 and dvs.defense == 10 and dvs.special == 10
    and ((dvs.attack or 0) % 4 == 2 or (dvs.attack or 0) % 4 == 3)
  local special = dvs.special or dvs.specialAttack
  dvs.hp = rolled.hp
  dvs.attack = dvs.attack or rolled.attack
  dvs.defense = dvs.defense or rolled.defense
  dvs.speed = dvs.speed or rolled.speed
  dvs.specialAttack = special or rolled.specialAttack
  dvs.specialDefense = rolled.specialDefense
  return withPersonality(dvs, rolled.nature, rolled.abilitySlot, rolled.shiny or vanillaShiny, rolled.female)
end

local function spread(t, default)
  local out = {}
  for _, key in ipairs(Stats.ORDER) do
    local v = t and t[Stats.SHORT[key]]
    if v == nil then v = default end
    out[key] = v
  end
  return out
end

-- A trainer's mon: GetTrainerEVsDVsAndPersonality (the class layer), then
-- ReadTrainerParty's row (DVs, personality, EVs, moves).
--   class     the cache's class (evs, dvs, gender)
--   row       the cache's party row (dvs, evs, personality, gender, moves,
--             nickname), present fields only when the trainer's flags say
--   position  1-based, in Polished's party (hMoveMon)
--   member    the trainer's number in its class (wOtherTrainerID)
--   speciesIndex  Polished's species number (its low byte is used)
-- Returns { dvs, evs, happiness, nickname }.
function Stats.trainerMon(class, row, position, member, speciesIndex)
  class = class or {}
  row = row or {}
  -- DivideModernEVs: the class's one value, divided by 3 with modern EVs.
  local modern = Stats.evLimit() ~= nil
  local classEv = modern and floor((class.evs or 0) / 3) or (class.evs or 0)
  local evs = row.evs and spread(row.evs, 0) or spread(nil, classEv)
  if row.evs and not modern then
    -- WriteTrainerEVs: without modern EVs, every stat gets the spread's
    -- total over 2, at most 252.
    local each = math.min(Stats.MAX_EV, floor(Stats.evTotal(evs) / 2))
    for _, key in ipairs(Stats.ORDER) do evs[key] = each end
  end
  local d = row.dvs and spread(row.dvs, 15) or spread(class.dvs, 0)
  local nature, slot, shiny, gender
  if row.personality then
    nature = row.personality.nature or Stats.NEUTRAL_NATURE
    slot = row.personality.abilitySlot or 1
    shiny = (row.personality.raw or 0) >= 128
    gender = row.gender
  else
    nature = Stats.NEUTRAL_NATURE
    -- `xor` of species, position and trainer number; only bit 0 is kept,
    -- and bit 0 of a xor is the sum of the bits 0.
    slot = ((speciesIndex or 0) + (position or 0) + (member or 0)) % 2 + 1
    shiny = false
    gender = class.gender
  end
  for _, move in ipairs(row.moves or {}) do
    if move == "GYRO_BALL" then
      -- `and $f1` on Def/Spe: the Speed DV keeps only its low bit.
      evs.speed = 0
      d.speed = d.speed % 2
    end
  end
  withPersonality(d, nature, slot, shiny, gender == "FEMALE")
  return { dvs = d, evs = evs, happiness = Stats.TRAINER_HAPPINESS, nickname = row.nickname }
end

-- A mon from a save made before phase 4: six DVs from its four, a neutral
-- nature, an ability slot from its DVs and OT id (always the same), its
-- shininess and gender kept, EVs from its stat exp.  Deterministic.
function Stats.fromCrystal(mon)
  local old = mon.dvs or {}
  local d = Stats.view(old)
  local sum = (old.attack or 0) + (old.defense or 0) + (old.speed or 0) + (old.special or 0)
    + (tonumber(mon.otId) or 0)
  local dvs = {
    hp = d.hp, attack = d.attack, defense = d.defense, speed = d.speed,
    specialAttack = d.specialAttack, specialDefense = d.specialDefense,
  }
  withPersonality(dvs, Stats.NEUTRAL_NATURE, sum % 2 + 1, mon.shiny, mon.gender == "female")
  return dvs, Stats.evsFromStatExp(mon.statExp)
end

-- GetHiddenPowerType: one bit per DV (its low bit, HP first), the six-bit
-- value /4 + 1 (Fighting .. Dark), 63 is Fairy.  Returns Polished's type name.
function Stats.hiddenPowerType(dvs)
  local d = Stats.view(dvs)
  local b = 0
  for i, key in ipairs(Stats.ORDER) do
    if (d[key] or 0) % 2 == 1 then b = b + 2 ^ (i - 1) end
  end
  local index = (b == 63) and 17 or (floor(b / 4) + 1)
  return Stats.TYPES[index]
end

return Stats
