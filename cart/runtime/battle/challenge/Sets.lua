-- Movesets and spreads for ordinary trainers on DIFFICULTY Hard and Ultra.
--
-- None of this is Polished's.  Polished 3.2.3 gives a row without moves
-- its last four level-up moves, the class's flat EVs and a neutral nature;
-- on Hard, from one badge, such a Pokemon fights with:
--
--   * Four chosen moves (Sets.moves, second version: trainer-sets plan,
--     PR 1).  The pool is every level-up move at or below its level
--     (def.levelMoves: the inherited rows of MOVESETS GLEAMING are the
--     player's, never read here), from three badges the TM and HM moves
--     its species learns, from five its tutor moves, both capped by power
--     (60 with 3-4 badges, 80 with 5-7, none from 8).  Egg moves never.
--     The Pokemon fights on the side of its better attack after its
--     ability (Huge Power doubles Attack).  A judged one (the two 20 or
--     more apart) takes its STABs on that side when the pool has them,
--     an off-side attack elsewhere only when it is worth Sets.COVER_SHARE
--     of its first STAB after the stat ratio (Sets.ratio), else after its
--     status moves; it never takes a set-up move for its weaker side
--     (physical-special plan, PR 2).  The ability is the one the
--     party already has: Identity dresses every trainer Pokemon (its
--     `dvs.abilitySlot`, Stats.trainerMon) before the challenge step runs
--     in afterDress, so Sets.team reads def.abilities[slot].
--   * An archetype, picked by a hash of the row among those the Pokemon is
--     eligible for (Sets.ARCHETYPES): a sweeper (three attacks and a set-up
--     move that fits them), a fast attacker (three attacks and a priority
--     attack), a wall (two attacks, a status move, healing or a screen) or
--     a disruptor (two attacks, two status moves of different kinds, not
--     Toxic, Poison or Leech Seed: Sets.RESIDUAL_KIND, a wall's only).  A
--     team has at most two sweepers.  The archetype is written on the
--     Pokemon (`cartArchetype`) for the chain step, and Items.role and
--     Sets.spread read it.
--   * From three badges, a nature by role (Adamant or Jolly for an
--     attacker, Modest or Timid for a special one, Bold or Calm for a wall
--     or a disruptor; the hash picks), and the role's two stats with a
--     badge share (Sets.share) on top of the class's flat value.  DVs stay
--     the class's.
--
-- Variety (AI and difficulty plan, PR 2):
--   * Attract and Swagger are not in the general status ranking: only a
--     class whose theme likes them takes one (CHARM Attract, THUGS
--     Swagger, Themes.lua), one per team at most (`opts.charm`).
--   * A two-turn attack (Dig, Fly: Sets.TWO_TURN) only when the pool has no
--     one-turn attack of its type with Sets.TWO_TURN_POWER or more; never
--     two in a set.
--   * An attack under Sets.SHAKY accuracy (Focus Blast, Thunder) only when
--     no attack of its type with Sets.SURE accuracy is in the pool, and
--     then only as a STAB or as coverage that adds a super-effective type.
--   * Inside a team the same non-STAB move goes on two Pokemon at most
--     (`opts.capped`, Sets.TEAM_CAP).
--   * A set has four moves whenever the pool, after the rules above, has
--     four: the other moves of the pool (stat-downs and the like) fill it
--     last.
--
-- Callers without the archetypes (the bosses' rows without moves, the
-- generated rosters, LEVEL SCALING's short raise) get the "classic" shape:
-- the three attacks and a set-up move that fits, else a status move, else
-- another attack.
--
-- A row with its own moves keeps them; a row with its own spreads (EVs,
-- DVs or personality) keeps them.  Team sizes and levels are LEVEL
-- SCALING's, not this module's.  Nothing is random: the same trainer gets
-- the same sets every time.
local MODULE = ...
local BASE = MODULE and MODULE:match("^(.-)[^%.]+$") or "cart.runtime.battle.challenge."
local Items = require(BASE .. "Items")
local RUNTIME = BASE:match("^(.-)battle%.challenge%.$") or "cart.runtime."

local Sets = {}
local st = { dropped = 0 }
Sets.state = st

-- The record a species is read through in `form` (a variant form's own
-- types, base stats, abilities and move lists: a Hisuian Typhlosion is
-- FIRE/GHOST and learns its own moves), else the species'.
function Sets.speciesDef(data, species, form)
  local base = data and data.pokemon and data.pokemon[species]
  if not (base and form) then return base end
  local ok, Forms = pcall(require, RUNTIME .. "Forms")
  local def = ok and type(Forms) == "table" and Forms.def and Forms.def(data, species, form)
  return def or base
end

-- A trainer's Pokemon's form: its own, else its DVs' (Forms.of).
function Sets.formOf(mon)
  return type(mon) == "table" and (mon.form or (type(mon.dvs) == "table" and mon.dvs.form)) or nil
end

-- The record a trainer's Pokemon is read through.
function Sets.defOf(data, mon)
  return Sets.speciesDef(data, mon.species, Sets.formOf(mon))
end

Sets.TM_FROM = 3
Sets.TUTOR_FROM = 5
Sets.NATURE_FROM = 3

function Sets.powerCap(badges)
  if (badges or 0) >= 8 then return math.huge end
  if badges >= 5 then return 80 end
  return 60
end

-- Moves that do not belong in a chosen set: they cost the user its turn
-- or its life, or they rarely work.
Sets.AVOID = {
  EFFECT_EXPLOSION = true, EFFECT_OHKO = true, EFFECT_SOLAR_BEAM = true, EFFECT_SOLARBEAM = true,
  EFFECT_SKY_ATTACK = true, EFFECT_RAZOR_WIND = true, EFFECT_HYPER_BEAM = true, EFFECT_RECHARGE = true,
  EFFECT_SKULL_BASH = true, EFFECT_FOCUS_PUNCH = true, EFFECT_DREAM_EATER = true, EFFECT_SNORE = true,
  EFFECT_FALSE_SWIPE = true, EFFECT_RAGE = true, EFFECT_BIDE = true, EFFECT_SUPER_FANG = true,
  EFFECT_STATIC_DAMAGE = true, EFFECT_LEVEL_DAMAGE = true, EFFECT_COUNTER = true, EFFECT_MIRROR_COAT = true,
  EFFECT_FUTURE_SIGHT = true, EFFECT_THIEF = true, EFFECT_PRESENT = true, EFFECT_RETURN = true,
  EFFECT_FRUSTRATION = true, EFFECT_HIDDEN_POWER = true,
}

-- The two-turn attacks the AVOID list lets in, and the one-turn power of
-- their type that keeps them out.
Sets.TWO_TURN = { EFFECT_FLY = true }
Sets.TWO_TURN_POWER = 70
-- What a two-turn attack is worth against a one-turn one of its power; like
-- a shaky attack it is coverage only when it adds a type.
Sets.TWO_TURN_VALUE = 0.6
-- Never a filler: they cost the user its life or rarely work.
Sets.NEVER_FILL = { EFFECT_EXPLOSION = true, EFFECT_OHKO = true }
-- The charm moves: a theme's only (Themes.lua), one per team.
Sets.CHARM = { EFFECT_ATTRACT = true, EFFECT_SWAGGER = true }
-- Accuracy: under SHAKY an attack needs no SURE one of its type.
Sets.SHAKY, Sets.SURE = 85, 90
-- The same non-STAB move on this many Pokemon of a team at most.
Sets.TEAM_CAP = 2

-- The set-up moves, best first: the ones that raise an attack and the
-- speed, then an attack, then Curse (a Ghost's Curse is not one), Belly
-- Drum last.
Sets.SETUP_RANK = {
  EFFECT_DRAGON_DANCE = 1, EFFECT_SHELL_SMASH = 1, EFFECT_ATTACK_UP_2 = 2, EFFECT_SP_ATK_UP_2 = 2,
  EFFECT_CALM_MIND = 2, EFFECT_BULK_UP = 2, EFFECT_HONE_CLAWS = 3, EFFECT_GROWTH = 3,
  EFFECT_SPEED_UP_2 = 3, EFFECT_CURSE = 4, EFFECT_BELLY_DRUM = 5,
}

-- What a set-up move raises: the side its attacks must use (Sets.fits).
Sets.SETUP_SIDE = {
  EFFECT_ATTACK_UP_2 = "physical", EFFECT_BULK_UP = "physical", EFFECT_HONE_CLAWS = "physical",
  EFFECT_BELLY_DRUM = "physical", EFFECT_DRAGON_DANCE = "physical", EFFECT_CURSE = "physical",
  EFFECT_SP_ATK_UP_2 = "special", EFFECT_CALM_MIND = "special",
  EFFECT_GROWTH = "either", EFFECT_SHELL_SMASH = "either", EFFECT_SPEED_UP_2 = "speed",
}

-- The status moves worth a slot, best first.
Sets.STATUS = {
  EFFECT_PARALYZE = 1, EFFECT_TOXIC = 1, EFFECT_BURN = 1, EFFECT_SLEEP = 1, EFFECT_LEECH_SEED = 2,
  EFFECT_CONFUSE = 3, EFFECT_POISON = 3, EFFECT_HEAL = 2, EFFECT_ROOST = 2, EFFECT_HEALING_LIGHT = 2,
  EFFECT_PROTECT = 4, EFFECT_REFLECT = 3, EFFECT_LIGHT_SCREEN = 3, EFFECT_SPIKES = 3, EFFECT_ATTRACT = 4,
  EFFECT_SWAGGER = 4,
}

-- The kinds of status a disruptor and a wall carry; two moves of one kind
-- count once.
Sets.STATUS_KIND = {
  EFFECT_SLEEP = "sleep", EFFECT_PARALYZE = "paralysis", EFFECT_POISON = "poison", EFFECT_TOXIC = "poison",
  EFFECT_BURN = "burn", EFFECT_CONFUSE = "confusion", EFFECT_LEECH_SEED = "seed",
  EFFECT_SWAGGER = "swagger", EFFECT_ATTRACT = "attract",
}

Sets.MAJOR_KIND = { sleep = true, paralysis = true, poison = true, burn = true }

-- The kinds that hurt a little each turn (Toxic, Poison Powder, Leech
-- Seed): they pay only on a Pokemon that lasts, so a wall takes them and
-- a disruptor or the classic shape does not (Toxic plan, PR 2: the
-- disruptor has no way to stall while the poison works).
Sets.RESIDUAL_KIND = { poison = true, seed = true }

-- A wall's fourth slot: healing (Rest last: it sleeps) or a screen.
Sets.SUPPORT = {
  EFFECT_HEAL = 1, EFFECT_ROOST = 1, EFFECT_HEALING_LIGHT = 1, EFFECT_REFLECT = 2, EFFECT_LIGHT_SCREEN = 2,
}
Sets.REST_RANK = 3

Sets.MULTI_HIT = { EFFECT_MULTI_HIT = 3, EFFECT_DOUBLE_HIT = 2 }
-- Triple Kick's kicks hit for 1, 2 and 3 times the power: the sum of the
-- kicks that land, on average (Ai.tripleKicks): 10/3 for Triple Kick's
-- roll of 1 to 3, 1 + 2a + 3a^2 for Triple Axel's kicks that each roll
-- their accuracy (the first roll is the move's, counted below), 6 with
-- Skill Link.
Sets.TRIPLE_HIT_ACCURACY = { TRIPLE_AXEL = true }
-- Foul Play hits with the target's Attack: it is worth its face value to a
-- physical and a special Pokemon alike (Rules.FOE_ATTACK).
Sets.FOE_ATTACK = { FOUL_PLAY = true }
Sets.RECOIL = { EFFECT_RECOIL_HIT = true, EFFECT_FLARE_BLITZ = true, EFFECT_JUMP_KICK = true }
Sets.DRAIN = { EFFECT_LEECH_HIT = true }
-- By effect, or by move for the cart's own (Draco Meteor, battle/Moves.lua).
Sets.SELF_DROP = { EFFECT_CLOSE_COMBAT = true, DRACO_METEOR = true }
Sets.DOUBLE_ATTACK = { HUGE_POWER = true, PURE_POWER = true }

-- The archetypes, in the order a tie is read, with their weights.
Sets.ARCHETYPES = { "sweeper", "fast", "wall", "disruptor" }
Sets.WEIGHTS = { sweeper = 3, fast = 3, wall = 2, disruptor = 2 }
Sets.MAX_SWEEPERS = 2
Sets.FAST_SPEED = 85
Sets.WALL_BULK = 230
Sets.CURSE_SPEED = 60
Sets.AGILITY_SPEED = { 50, 90 }
-- Candidates within a tenth of the best are a tie the hash breaks.
Sets.NEAR = 0.9
-- Coverage below this share of the first STAB's value is taken only when
-- nothing stronger adds coverage.
Sets.COVER_SHARE = 0.6

local function lower(s) return tostring(s or ""):upper() end
local isStab

-- The candidate moves of a species at a level.
function Sets.pool(def, level, badges, moves)
  local out, seen = {}, {}
  local function add(id, capped)
    local m = moves[id]
    if not m or seen[id] then return end
    if capped and (m.power or 0) > Sets.powerCap(badges) then return end
    seen[id] = true
    out[#out + 1] = id
  end
  for _, entry in ipairs((def and def.levelMoves) or {}) do
    if (entry.level or 0) <= level then add(entry.move) end
  end
  if (badges or 0) >= Sets.TM_FROM then
    for _, id in ipairs((def and def.tmhm) or {}) do add(id, true) end
  end
  if (badges or 0) >= Sets.TUTOR_FROM then
    for _, id in ipairs((def and def.tutorMoves) or {}) do add(id, true) end
  end
  return out
end

local function sameType(a, b)
  if a == b then return true end
  local pa, pb = a == "PSYCHIC" or a == "PSYCHIC_TYPE", b == "PSYCHIC" or b == "PSYCHIC_TYPE"
  return pa and pb
end
function isStab(types, t)
  for _, x in ipairs(types or {}) do if sameType(x, t) then return true end end
  return false
end

-- The side the Pokemon fights on: true for physical.  Huge Power and Pure
-- Power double its Attack.
function Sets.physical(base, ability)
  base = base or {}
  local attack = (base.attack or 0) * (Sets.DOUBLE_ATTACK[ability or ""] and 2 or 1)
  return attack >= (base.specialAttack or 0)
end

-- Physical or special (physical-special plan, PR 2).  A Pokemon is judged
-- when its base Attack (after Huge Power and Pure Power) and Sp. Atk are
-- Sets.JUDGED_GAP or more apart; the others are mixed attackers and any
-- attack suits them.  An off-side attack of a judged Pokemon is worth the
-- weaker stat over the stronger, kept between Sets.RATIO_MIN and
-- Sets.RATIO_MAX (a Haunter's physical move 0.43, a Nidoking's special
-- one 0.9); a mixed attacker's both sides are worth their face value.
Sets.JUDGED_GAP = 20
Sets.RATIO_MIN, Sets.RATIO_MAX = 0.3, 0.9

function Sets.judged(base, ability)
  base = base or {}
  local attack = (base.attack or 0) * (Sets.DOUBLE_ATTACK[ability or ""] and 2 or 1)
  return math.abs(attack - (base.specialAttack or 0)) >= Sets.JUDGED_GAP
end

function Sets.ratio(base, ability)
  if not Sets.judged(base, ability) then return 1 end
  base = base or {}
  local attack = (base.attack or 0) * (Sets.DOUBLE_ATTACK[ability or ""] and 2 or 1)
  local special = base.specialAttack or 0
  local strong, weak = math.max(attack, special), math.min(attack, special)
  if strong <= 0 then return Sets.RATIO_MIN end
  return math.max(Sets.RATIO_MIN, math.min(Sets.RATIO_MAX, weak / strong))
end

local function isPriority(m) return (m.power or 0) > 0 and (m.priority or 0) > 0 end
local function sideOf(m) return lower(m.category) == "PHYSICAL" and "physical" or "special" end

-- How much a move is worth to this Pokemon, not counting the matchup.
-- `offSide`: what an attack on the other side is worth (Sets.ratio; 0.6
-- when not given).
function Sets.value(m, types, physical, ability, weather, offSide)
  local power = m.power or 0
  if power <= 0 then return 0 end
  if ability == "TECHNICIAN" and power <= 60 then power = power * 1.5 end
  local hits = Sets.MULTI_HIT[m.effect] or 1
  if m.effect == "EFFECT_MULTI_HIT" and ability == "SKILL_LINK" then hits = 5 end
  local acc = m.accuracy or 100
  if acc <= 0 then acc = 100 end
  if m.effect == "EFFECT_TRIPLE_KICK" then
    local a = math.min(acc, 100) / 100
    if ability == "SKILL_LINK" then hits = 6
    elseif Sets.TRIPLE_HIT_ACCURACY[m.id] then hits = 1 + 2 * a + 3 * a * a
    else hits = 10 / 3 end
  end
  -- A rain team's Thunder and Hurricane never miss (Rules.lua).
  if weather == "rain" and (m.effect == "EFFECT_THUNDER" or m.id == "HURRICANE") then acc = 100 end
  local v = power * hits * acc / 100
  if isStab(types, m.type) then v = v * 1.5 end
  local side = lower(m.category)
  if side ~= "" and side ~= "STATUS" and ((side == "PHYSICAL") ~= physical) and not Sets.FOE_ATTACK[m.id] then
    v = v * (offSide or 0.6)
  end
  if Sets.RECOIL[m.effect] then v = v * 0.9 end
  if Sets.SELF_DROP[m.effect] or Sets.SELF_DROP[m.id] then v = v * 0.9 end
  if Sets.DRAIN[m.effect] then v = v * 1.1 end
  return v
end

-- Does a set-up move fit the attacks (move records) chosen with it?  `base`
-- is the species' base stats, `types` its types.
function Sets.fits(effect, attacks, base, types)
  local side = Sets.SETUP_SIDE[effect]
  if not side then return false end
  base = base or {}
  if effect == "EFFECT_CURSE" then
    if isStab(types, "GHOST") or (base.speed or 0) >= Sets.CURSE_SPEED then return false end
  end
  if side == "speed" then
    local speed = base.speed or 0
    return speed >= Sets.AGILITY_SPEED[1] and speed <= Sets.AGILITY_SPEED[2] and #attacks >= 2
  end
  local n = 0
  for _, m in ipairs(attacks) do
    if side == "either" or sideOf(m) == side then n = n + 1 end
  end
  return n >= 2
end

-- What a move type hits super-effectively, from the chart's rows.
local function superSet(chart, moveType)
  local out = {}
  for _, row in ipairs((chart and chart.matchups) or {}) do
    if sameType(row.attacker, moveType) and (row.multiplier or 10) > 10 then out[row.defender] = true end
  end
  return out
end

-- The types immune to a move type, from the chart's rows (multiplier 0).
local function immuneSet(chart, moveType)
  local out = {}
  for _, row in ipairs((chart and chart.matchups) or {}) do
    if sameType(row.attacker, moveType) and row.multiplier == 0 then out[row.defender] = true end
  end
  return out
end
Sets.immuneSet = immuneSet

-- The type immune to every attack in `chosen` (a list of { m = move }), or
-- nil: Ground for an Electric set, Ghost for Normal and Fighting
-- (immunity plan B, docs/dev/immunity-plan-b-plan.md).  The first in the
-- chart's order when two are (never, with Polished's chart).
function Sets.blankType(chart, chosen)
  if #chosen == 0 then return nil end
  local common
  for _, a in ipairs(chosen) do
    local set = immuneSet(chart, a.m.type)
    if not common then
      common = set
    else
      for d in pairs(common) do if not set[d] then common[d] = nil end end
    end
    if next(common) == nil then return nil end
  end
  for _, row in ipairs((chart and chart.matchups) or {}) do
    if common[row.defender] then return row.defender end
  end
  return next(common)
end

-- A hash's bits, salted: a function of the row, never of the RNG.
function Sets.mix(hash, salt)
  local x = ((tonumber(hash) or 0) * 1103515245 + 12345 + (tonumber(salt) or 0) * 40503) % 2147483648
  x = (x * 1103515245 + 12345) % 2147483648
  return math.floor(x / 65536)
end

local function byRank(a, b)
  if a.rank ~= b.rank then return a.rank < b.rank end
  return a.id < b.id
end

-- The best of `list` that passes `ok`; candidates within Sets.NEAR of it
-- are a tie the hash picks among, the ones `liked` (a class theme's,
-- Themes.lua) first.
local function best(list, ok, hash, salt, liked)
  local top
  for _, a in ipairs(list) do
    if ok(a) then top = a break end
  end
  if not top then return nil end
  local near = {}
  for _, a in ipairs(list) do
    if ok(a) and a.v >= top.v * Sets.NEAR then near[#near + 1] = a end
  end
  if #near == 1 then return top end
  if liked then
    local fav = {}
    for _, a in ipairs(near) do if liked(a.m, a.id) then fav[#fav + 1] = a end end
    if #fav > 0 then near = fav end
  end
  return near[Sets.mix(hash, salt) % #near + 1]
end

-- Per type, in a pool: whether an attack of Sets.SURE accuracy or more is
-- there (`sure`), and the strongest one-turn attack's power (`oneTurn`).
function Sets.typeFacts(pool, moves, weather)
  local sure, oneTurn = {}, {}
  for _, id in ipairs(pool) do
    local m = moves[id]
    if m and (m.power or 0) > 0 and not Sets.AVOID[m.effect] and not Sets.TWO_TURN[m.effect] then
      local t = (m.type == "PSYCHIC_TYPE") and "PSYCHIC" or m.type
      if not Sets.shaky(m, weather) then sure[t] = true end
      oneTurn[t] = math.max(oneTurn[t] or 0, m.power or 0)
    end
  end
  return sure, oneTurn
end

-- An attack under Sets.SHAKY accuracy (a rain team's Thunder and
-- Hurricane are sure).
function Sets.shaky(m, weather)
  local acc = m.accuracy or 100
  if acc <= 0 then return false end
  if weather == "rain" and (m.effect == "EFFECT_THUNDER" or m.id == "HURRICANE") then return false end
  return acc < Sets.SHAKY and (m.power or 0) > 0
end

-- Does a pool move stay a candidate?  `f`: types, liked, charm, capped,
-- sure, oneTurn, weather.  The ones it drops do not fill a short set
-- either: "four moves when the pool has four" counts the pool after these
-- rules.
function Sets.keeps(m, id, f)
  if Sets.CHARM[m.effect] then
    return f.charm == true and f.liked ~= nil and f.liked(m, id) == true
  end
  local attack = (m.power or 0) > 0
  if f.capped[id] and not (attack and isStab(f.types, m.type)) then return false end
  if not attack then return true end
  local t = (m.type == "PSYCHIC_TYPE") and "PSYCHIC" or m.type
  if Sets.TWO_TURN[m.effect] and (f.oneTurn[t] or 0) >= Sets.TWO_TURN_POWER then return false end
  if Sets.shaky(m, f.weather) and f.sure[t] then return false end
  return true
end

-- The four moves (ids, in slot order) for a Pokemon, and its archetype.
-- `data`: pokemon, moves, type_chart.  `opts` (all optional): hash (the
-- row's, Items.hash), ability, archetypes (true: pick one; else the
-- classic shape), exclude (archetypes not allowed, as a set), variant (a
-- salt for a second Pokemon of a species), archetype (forced when
-- eligible), weights (the archetypes' weights, Sets.WEIGHTS by default),
-- likes(move, id) (a class theme's: liked moves win near-ties), weather
-- (the team's: "sun" lets Solar Beam in, "rain" makes Thunder sure).
function Sets.moves(species, level, badges, data, opts)
  opts = opts or {}
  local def = Sets.speciesDef(data, species, opts.form)
  if not def then return nil end
  local moves = data.moves or {}
  local base = def.baseStats or {}
  local types = def.types or {}
  local ability = opts.ability
  local physical = Sets.physical(base, ability)
  local judged = Sets.judged(base, ability)
  local offSide = Sets.ratio(base, ability)
  local hash = (tonumber(opts.hash) or 0) + (tonumber(opts.variant) or 0) * 977
  local liked = opts.likes
  local weights = opts.weights or Sets.WEIGHTS
  local attacks, priorities, setups, statuses, others = {}, {}, {}, {}, {}
  local pool = Sets.pool(def, level, badges, moves)
  local sure, oneTurn = Sets.typeFacts(pool, moves, opts.weather)
  local capped = opts.capped or {}
  for _, id in ipairs(pool) do
    local m = moves[id]
    local keep = Sets.keeps(m, id, { types = types, liked = liked, charm = opts.charm, capped = capped,
      sure = sure, oneTurn = oneTurn, weather = opts.weather })
    -- A sun team's Solar Beam is no longer a two-turn move.
    if not keep then
      -- Left out for variety: not even as a filler.
      st.dropped = (st.dropped or 0) + 1
    elseif not Sets.AVOID[m.effect] or (opts.weather == "sun" and m.effect == "EFFECT_SOLAR_BEAM") then
      if (m.power or 0) > 0 then
        local a = { id = id, m = m, v = Sets.value(m, types, physical, ability, opts.weather, offSide),
          shaky = Sets.shaky(m, opts.weather) or Sets.TWO_TURN[m.effect] == true }
        -- The free turn a two-turn attack gives the player.
        if Sets.TWO_TURN[m.effect] then a.v = a.v * Sets.TWO_TURN_VALUE end
        if isPriority(m) then priorities[#priorities + 1] = a else attacks[#attacks + 1] = a end
      elseif Items.SETUP_EFFECTS[m.effect] and not (m.effect == "EFFECT_CURSE" and isStab(types, "GHOST")) then
        setups[#setups + 1] = { id = id, m = m, rank = Sets.SETUP_RANK[m.effect] or 5 }
      elseif Sets.STATUS[m.effect] then
        statuses[#statuses + 1] = { id = id, m = m, rank = Sets.STATUS[m.effect] }
      else
        others[#others + 1] = id
      end
    else
      others[#others + 1] = id
    end
  end
  local function sortV(list)
    table.sort(list, function(a, b)
      if a.v ~= b.v then return a.v > b.v end
      return a.id < b.id
    end)
  end
  sortV(attacks) sortV(priorities)
  table.sort(setups, byRank) table.sort(statuses, byRank)
  if #attacks == 0 then
    -- Only priority attacks: they are the attacks.
    attacks, priorities = priorities, {}
  end
  if #attacks == 0 then return nil end

  -- The attack picks every shape starts from.
  local taken = {}
  local function free(a) return not taken[a.id] end
  local function stabOk(a) return isStab(types, a.m.type) end
  -- A judged Pokemon's attack on its better side (any attack of a mixed one).
  local function onSide(a) return not judged or (sideOf(a.m) == "physical") == physical end
  local function stabOn(a) return stabOk(a) and onSide(a) end
  -- The STABs are on the better side when the pool has one there, whatever
  -- its power; a priority STAB is the STAB when it is the only one.
  local stab1 = best(attacks, stabOn, hash, 1, liked) or best(priorities, stabOn, hash, 1, liked)
  if not stab1 then
    -- No STAB on its better side: an off-side STAB leads only when it is
    -- worth more than its best attack on that side.
    stab1 = best(attacks, stabOk, hash, 1, liked) or best(priorities, stabOk, hash, 1, liked)
    local bestOn = judged and best(attacks, onSide, hash, 1, liked)
    if not stab1 or (bestOn and bestOn.v > stab1.v) then stab1 = bestOn or stab1 end
    stab1 = stab1 or attacks[1]
  end
  -- Any other slot takes an off-side attack only when it is worth
  -- Sets.COVER_SHARE of the first STAB after the ratio.
  local function allowed(a) return onSide(a) or a.v >= stab1.v * Sets.COVER_SHARE end
  local stab2
  for _, t in ipairs(types) do
    if not sameType(t, stab1.m.type) then
      local function ofType(a) return sameType(a.m.type, t) end
      stab2 = stab2 or best(attacks, function(a) return ofType(a) and onSide(a) end, hash, 2, liked)
        or best(attacks, function(a) return ofType(a) and allowed(a) end, hash, 2, liked)
    end
  end
  local chart = data.type_chart
  local function coverage(chosen, salt)
    local covered = {}
    for _, a in ipairs(chosen) do for d in pairs(superSet(chart, a.m.type)) do covered[d] = true end end
    -- Coverage worth its slot: at least Sets.COVER_SHARE of the first
    -- STAB's value when such a move adds anything (a special Jolteon
    -- takes Shadow Ball over a weak physical Dig).
    local function scan(floor)
      local top, topGain, gains = nil, 0, {}
      for _, a in ipairs(attacks) do
        local stabbed = false
        for _, c in ipairs(chosen) do if sameType(c.m.type, a.m.type) then stabbed = true end end
        if not stabbed and not taken[a.id] and a.v >= floor and allowed(a) then
          local gain = 0
          for d in pairs(superSet(chart, a.m.type)) do if not covered[d] then gain = gain + 1 end end
          -- A shaky attack is coverage only when it adds a type.
          if not (a.shaky and gain == 0) then
            gains[a] = gain
            if gain > topGain or (gain == topGain and gain > 0 and top and a.v > top.v) then top, topGain = a, gain end
          end
        end
      end
      return top, topGain, gains
    end
    -- Plan B (immunity plan B): when one type is immune to every attack
    -- chosen so far, the slot goes to the best attack that touches it,
    -- below the share or off its better side too if nothing else does
    -- (something beats nothing).  A Raichu takes Surf over Quick Attack
    -- against a Ground type; Normal and Fighting STABs a Ghost answer.
    local blank = Sets.blankType(chart, chosen)
    if blank then
      local function touches(a)
        return not taken[a.id] and not immuneSet(chart, a.m.type)[blank]
      end
      local answer = best(attacks, function(a) return touches(a) and allowed(a) and not a.shaky end, hash, salt, liked)
        or best(attacks, function(a) return touches(a) and allowed(a) end, hash, salt, liked)
        or best(attacks, touches, hash, salt, liked)
        or best(priorities, touches, hash, salt, liked)
      if answer then
        st.planB = (st.planB or 0) + 1
        return answer
      end
    end
    local top, topGain, gains = scan(stab1.v * Sets.COVER_SHARE)
    if not top or topGain == 0 then top, topGain, gains = scan(0) end
    if not top then return nil end
    return best(attacks, function(a) return gains[a] == topGain end, hash, salt, liked) or top
  end

  local chosen, out = {}, {}
  local twoTurn = false
  local function take(a)
    if not a or taken[a.id] or #out >= 4 then return false end
    -- Never two two-turn attacks in a set.
    if Sets.TWO_TURN[a.m.effect] then
      if twoTurn then return false end
      twoTurn = true
    end
    taken[a.id] = true
    out[#out + 1] = a.id
    if (a.m.power or 0) > 0 then chosen[#chosen + 1] = a end
    return true
  end
  -- The next attack, a type the set does not carry yet first.
  local function newType(a)
    for _, c in ipairs(chosen) do if sameType(c.m.type, a.m.type) then return false end end
    return true
  end
  -- An off-side attack below the share only as the last resort.
  local function nextAttack(lastResort)
    local function steady(a) return lastResort or not a.shaky end
    for _, a in ipairs(attacks) do if free(a) and newType(a) and allowed(a) and steady(a) then return a end end
    for _, a in ipairs(attacks) do if free(a) and allowed(a) and steady(a) then return a end end
    if lastResort then
      for _, a in ipairs(attacks) do if free(a) then return a end end
    end
    return nil
  end
  -- Three attacks: the best STAB, the other STAB, coverage (else the next).
  local function threeAttacks()
    take(stab1)
    if not take(stab2) then take(coverage(chosen, 3)) end
    if #out < 3 then
      if not take(coverage(chosen, 4)) then take(nextAttack()) end
    end
  end
  -- Two attacks: the best STAB and coverage (else the other STAB, else the next).
  local function twoAttacks()
    take(stab1)
    if not take(coverage(chosen, 3)) then
      if not take(stab2) then take(nextAttack()) end
    end
  end
  -- A judged Pokemon never boosts its weaker side.
  local better = physical and "physical" or "special"
  local function fittingSetup(attackList)
    local first
    for _, s in ipairs(setups) do
      local raises = Sets.SETUP_SIDE[s.m.effect]
      local wrongSide = judged and (raises == "physical" or raises == "special") and raises ~= better
      if not wrongSide and Sets.fits(s.m.effect, attackList, base, types) then
        if liked and liked(s.m, s.id) then return s end
        first = first or s
      end
    end
    return first
  end
  local function residualOut(k, residualOk) return not residualOk and Sets.RESIDUAL_KIND[k] end
  local function kinds(residualOk)
    local seen, n = {}, 0
    for _, s in ipairs(statuses) do
      local k = Sets.STATUS_KIND[s.m.effect]
      if k and not seen[k] and not residualOut(k, residualOk) then seen[k], n = true, n + 1 end
    end
    return n
  end
  -- A status move of a kind: the best rank (the hash breaks a tie); a
  -- theme's liked move wins within one rank of it.
  -- `notKind` the kind already carried: after a major status (sleep,
  -- paralysis, poison, burn: one at a time on the target) the second
  -- move is confusion, Leech Seed, Swagger or Attract when the pool has one
  -- (Swagger only without a confusion move or Attract).
  -- Without `residualOk`, no Toxic, Poison or Leech Seed (Sets.RESIDUAL_KIND).
  -- Swagger as the second move only when the pool has no confusion move
  -- or Attract (battle AI audit PR 2: it was Hard's most used status move).
  local function swaggerAside(notKind)
    if not notKind then return false end
    for _, s in ipairs(statuses) do
      local k = Sets.STATUS_KIND[s.m.effect]
      if (k == "confusion" or k == "attract") and k ~= notKind and not taken[s.id] then return true end
    end
    return false
  end
  local function statusMove(notKind, salt, residualOk)
    local near, fav, top = {}, {}, nil
    local volatileOnly = false
    if notKind and Sets.MAJOR_KIND[notKind] then
      for _, s in ipairs(statuses) do
        local k = Sets.STATUS_KIND[s.m.effect]
        if k and not Sets.MAJOR_KIND[k] and not taken[s.id] and not residualOut(k, residualOk) then
          volatileOnly = true
        end
      end
    end
    local noSwagger = swaggerAside(notKind)
    for _, s in ipairs(statuses) do
      local k = Sets.STATUS_KIND[s.m.effect]
      if k and k ~= notKind and not taken[s.id] and not (volatileOnly and Sets.MAJOR_KIND[k])
          and not residualOut(k, residualOk) and not (noSwagger and k == "swagger") then
        top = top or s.rank
        if s.rank == top then near[#near + 1] = s end
        if liked and s.rank <= top + 1 and liked(s.m, s.id) then fav[#fav + 1] = s end
      end
    end
    if #fav > 0 then near = fav end
    if #near == 0 then return nil end
    return near[Sets.mix(hash, salt) % #near + 1]
  end
  -- The first status move that is not a residual one (the classic shape's
  -- fallback).
  local function plainStatus()
    for _, s in ipairs(statuses) do
      if not residualOut(Sets.STATUS_KIND[s.m.effect]) then return s end
    end
    return nil
  end
  local function supportMove()
    local top, topRank
    for _, s in ipairs(statuses) do
      local r = Sets.SUPPORT[s.m.effect] or (liked and s.m.effect == "EFFECT_PROTECT" and 2) or nil
      if r and s.id == "REST" then r = Sets.REST_RANK end
      if r and liked and liked(s.m, s.id) then r = r - 0.5 end
      if r and not taken[s.id] and (not topRank or r < topRank) then top, topRank = s, r end
    end
    return top
  end

  -- Still short: the rest of the pool (stat-downs, the moves kept out
  -- above), so a Pokemon whose pool has four carries four.
  local function fillRest()
    for _, id in ipairs(others) do
      if #out >= 4 then break end
      local m = moves[id]
      if not Sets.NEVER_FILL[m.effect] and not (m.effect == "EFFECT_CURSE" and isStab(types, "GHOST")) then
        take({ id = id, m = m })
      end
    end
  end

  -- One shape, from nothing taken.
  local function build(archetype)
    taken, chosen, out, twoTurn = {}, {}, {}, false
    if archetype == "sweeper" or archetype == "fast" or archetype == "classic" then
      threeAttacks()
    else
      twoAttacks()
    end
    local ms = {}
    for _, a in ipairs(chosen) do ms[#ms + 1] = a.m end
    if archetype == "sweeper" then
      take(fittingSetup(ms))
    elseif archetype == "fast" then
      take(priorities[1])
    elseif archetype == "classic" then
      if not take(fittingSetup(ms)) and #out >= 2 then take(statusMove(nil, 11) or plainStatus()) end
    elseif archetype == "wall" then
      local first = statusMove(nil, 11, true)
      take(first)
      if not take(supportMove()) then
        take(statusMove(first and Sets.STATUS_KIND[first.m.effect], 12, true))
      end
    elseif archetype == "disruptor" then
      local first = statusMove(nil, 11)
      take(first)
      take(statusMove(first and Sets.STATUS_KIND[first.m.effect], 12))
    end
    -- Short: the next attacks, the priority attacks, the status moves,
    -- then the off-side attacks below the share.
    while #out < 4 and take(nextAttack()) do end
    for _, a in ipairs(priorities) do take(a) end
    for _, x in ipairs(statuses) do take(x) end
    while #out < 4 and take(nextAttack(true)) do end
    fillRest()
    return out
  end

  -- Which archetypes the Pokemon can take.  A sweeper needs its set-up
  -- move to fit the three attacks it would carry.
  local function sweeps()
    if #attacks < 2 or #setups == 0 then return false end
    build("sweeper")
    for _, x in ipairs(setups) do if taken[x.id] then return true end end
    return false
  end
  local eligible = {
    sweeper = sweeps(),
    fast = (base.speed or 0) >= Sets.FAST_SPEED,
    wall = (base.hp or 0) + (base.defense or 0) + (base.specialDefense or 0) >= Sets.WALL_BULK and kinds(true) >= 1,
    disruptor = kinds() >= 2,
  }
  local archetype
  if opts.archetypes then
    local exclude = opts.exclude or {}
    if opts.archetype and eligible[opts.archetype] and not exclude[opts.archetype] then
      archetype = opts.archetype
    else
      local total, list = 0, {}
      for _, name in ipairs(Sets.ARCHETYPES) do
        if eligible[name] and not exclude[name] then
          total = total + (weights[name] or 0)
          list[#list + 1] = name
        end
      end
      if total == 0 then
        archetype = "fast"
      else
        local roll = Sets.mix(hash, 7) % total
        for _, name in ipairs(list) do
          roll = roll - (weights[name] or 0)
          if roll < 0 then archetype = name break end
        end
      end
    end
  else
    archetype = "classic"
  end
  build(archetype)
  -- The side the spread follows: a judged Pokemon's better side; a mixed
  -- one's, most of the set's attacks (a tie keeps the higher stat).
  if not judged then
    local phys, spec = 0, 0
    for _, a in ipairs(chosen) do
      if sideOf(a.m) == "physical" then phys = phys + 1 else spec = spec + 1 end
    end
    if phys ~= spec then physical = phys > spec end
  end
  return out, archetype, physical
end

-- The EV share (thirds of 252) for an ordinary trainer's two stats.  Ultra
-- gives the whole spread, as it does bosses.  Hard grows with the badges:
-- a third with one to three, two thirds with four to six, all from seven
-- (the plan's "a third at Goldenrod"; Scaling.difficultyShare, the bosses',
-- is full from two badges, which reads too strong for every Hiker).
function Sets.share(difficulty, badges)
  if difficulty == "ultra" then return 3 end
  if difficulty ~= "hard" or (badges or 0) < 1 then return 0 end
  if badges >= 7 then return 3 end
  if badges >= 4 then return 2 end
  return 1
end

-- The spread for a role: the nature pair and the two EV stats.
function Sets.spread(role, facts, base)
  base = base or {}
  if role == "nfe" then role = (facts and facts.role) or "wall" end
  if role == "setup" then
    local physical = facts and facts.physical
    if physical == nil then physical = (base.attack or 0) >= (base.specialAttack or 0) end
    role = physical and "sweeper_physical" or "sweeper_special"
  end
  if role == "sweeper_physical" then return { "ADAMANT", "JOLLY" }, { "attack", "speed" } end
  if role == "sweeper_special" then return { "MODEST", "TIMID" }, { "specialAttack", "speed" } end
  local bulk = ((base.defense or 0) >= (base.specialDefense or 0)) and "defense" or "specialDefense"
  return { "BOLD", "CALM" }, { "hp", bulk }
end

-- The moves as the engine's battle records.
local function records(ids, moves)
  local out = {}
  for _, id in ipairs(ids) do
    local m = moves[id]
    out[#out + 1] = { id = id, pp = m and m.pp or 0, maxPp = m and m.pp or 0 }
  end
  return out
end

local function ownSpread(row)
  if not row then return false end
  if row.personality or row.dvs then return true end
  return type(row.evs) == "table" and next(row.evs) ~= nil
end

-- The Pokemon's ability, from its slot (Stats.trainerMon) and species.
function Sets.ability(mon, def)
  local list = def and def.abilities
  if type(list) ~= "table" then return nil end
  local slot = (type(mon.dvs) == "table" and mon.dvs.abilitySlot) or 1
  return list[slot] or list[1]
end

-- The team: the moves (rows without their own), then the spreads (rows
-- without their own).  `env`: badges, share (Scaling.difficultyShare),
-- data, rows, classIndex, member, archetypes (true: the archetypes; the
-- challenge step's ordinary trainers), theme ({ weights, likes }, from
-- Themes.lua), weather (the team's tactic).  Answers how many sets and
-- spreads.
-- One Pokemon's set inside a team: the archetype under the team's
-- sweeper cap, another pick for a second Pokemon of a species.  `seen`
-- the sets already given to its species.  Answers ids, archetype, side.
local function teamSet(mon, slot, env, sweepers, seen, team)
  local data = env.data or {}
  local def = Sets.defOf(data, mon)
  local opts = { form = Sets.formOf(mon), hash = Items.hash(env.classIndex, env.member, slot), ability = Sets.ability(mon, def),
    archetypes = env.archetypes, exclude = { sweeper = sweepers >= Sets.MAX_SWEEPERS or nil },
    weights = env.theme and env.theme.weights, likes = env.theme and env.theme.likes, weather = env.weather,
    charm = not team.charm, capped = team.capped }
  local ids, archetype, physical = Sets.moves(mon.species, mon.level or 1, env.badges or 0, data, opts)
  local variant = 0
  while ids and seen and seen[table.concat(ids, ",")] and variant < 3 do
    variant = variant + 1
    opts.variant = variant
    ids, archetype, physical = Sets.moves(mon.species, mon.level or 1, env.badges or 0, data, opts)
  end
  return ids, archetype, physical
end

-- The spread for a Pokemon whose row has none.
local function teamSpread(mon, slot, env)
  local data = env.data or {}
  local def = Sets.defOf(data, mon)
  local role, facts = Items.role(mon, def, function(id) return data.moves and data.moves[id] end)
  local natures, stats = Sets.spread(role, facts, def and def.baseStats)
  local ev = math.floor(252 * (env.share or 0) / 3)
  for _, key in ipairs(stats) do mon.statExp[key] = math.max(mon.statExp[key] or 0, ev) end
  if (env.badges or 0) >= Sets.NATURE_FROM and type(mon.dvs) == "table" then
    mon.dvs.nature = natures[Items.hash(env.classIndex, env.member, slot) % 2 + 1]
  end
end

-- What a team's sets already carry: a charm move (`charm`), and the
-- non-STAB moves on Sets.TEAM_CAP Pokemon (`capped`).  A row with its own
-- moves counts too.
local function note(team, mon, ids, data)
  local def = Sets.defOf(data, mon)
  local types = (def and def.types) or {}
  for _, id in ipairs(ids) do
    local m = data.moves and data.moves[id]
    if m then
      if Sets.CHARM[m.effect] then team.charm = true end
      if not ((m.power or 0) > 0 and isStab(types, m.type)) then
        team.counts[id] = (team.counts[id] or 0) + 1
        if team.counts[id] >= Sets.TEAM_CAP then team.capped[id] = true end
      end
    end
  end
end

-- The rows with their own moves, first.
local function noteOwn(team, party, rows, data)
  for slot, mon in ipairs(party) do
    local row = rows and rows[slot]
    if not mon.isEgg and row and type(row.moves) == "table" and #row.moves > 0 then
      local ids = {}
      for _, m in ipairs(mon.moves or {}) do ids[#ids + 1] = type(m) == "table" and m.id or m end
      note(team, mon, ids, data)
    end
  end
end

function Sets.team(party, env)
  local data = env.data or {}
  local sets, spreads = 0, 0
  local sweepers, bySpecies = 0, {}
  local team = { charm = false, counts = {}, capped = {} }
  noteOwn(team, party, env.rows, data)
  for slot, mon in ipairs(party) do
    local row = env.rows and env.rows[slot]
    if not mon.isEgg then
      if not (row and type(row.moves) == "table" and #row.moves > 0) then
        local ids, archetype, physical = teamSet(mon, slot, env, sweepers, bySpecies[mon.species], team)
        if ids and #ids > 0 then
          note(team, mon, ids, data)
          mon.moves = records(ids, data.moves or {})
          bySpecies[mon.species] = bySpecies[mon.species] or {}
          bySpecies[mon.species][table.concat(ids, ",")] = true
          if env.archetypes then
            mon.cartArchetype, mon.cartPhysical = archetype, physical
            if archetype == "sweeper" then sweepers = sweepers + 1 end
          end
          sets = sets + 1
        end
      end
      if not ownSpread(row) and type(mon.statExp) == "table" then
        teamSpread(mon, slot, env)
        spreads = spreads + 1
      end
    end
  end
  return sets, spreads
end

-- Clears the marks Sets.team left for the chain step.
function Sets.clear(party)
  for _, mon in ipairs(party or {}) do mon.cartArchetype, mon.cartPhysical, mon.cartTactic = nil, nil, nil end
end

return Sets
