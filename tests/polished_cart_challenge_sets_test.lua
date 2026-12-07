-- DIFFICULTY Hard and Ultra's movesets and spreads for ordinary trainers
-- (cart/runtime/battle/challenge/Sets.lua, phase 18, PR 4), on synthetic
-- learnsets.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Sets = require("cart.runtime.battle.challenge.Sets")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- Moves: id = { power, type, category, effect, accuracy }
local M = {
  TACKLE = { 40, "NORMAL", "physical" }, BITE = { 60, "DARK", "physical" },
  ROCK_THROW = { 50, "ROCK", "physical" }, ROCK_SLIDE = { 75, "ROCK", "physical", nil, 90 },
  STONE_EDGE = { 100, "ROCK", "physical", nil, 80 }, MUD_SHOT = { 55, "GROUND", "special" },
  BULLDOZE = { 60, "GROUND", "physical" }, EARTHQUAKE = { 100, "GROUND", "physical" },
  FIRE_PUNCH = { 75, "FIRE", "physical" }, THUNDERPUNCH = { 75, "ELECTRIC", "physical" },
  WATER_GUN = { 40, "WATER", "special" }, SURF = { 90, "WATER", "special" },
  ICE_BEAM = { 90, "ICE", "special" }, EXPLOSION = { 250, "NORMAL", "physical", "EFFECT_EXPLOSION" },
  SWORDS_DANCE = { 0, "NORMAL", "status", "EFFECT_ATTACK_UP_2" },
  CURSE = { 0, "GHOST", "status", "EFFECT_CURSE" },
  TOXIC = { 0, "POISON", "status", "EFFECT_TOXIC" }, DEFENSE_CURL = { 0, "NORMAL", "status", "EFFECT_DEFENSE_UP" },
  LICK = { 30, "GHOST", "physical" }, HYPNOSIS = { 0, "PSYCHIC", "status", "EFFECT_SLEEP", 60 },
  CALM_MIND = { 0, "PSYCHIC", "status", "EFFECT_CALM_MIND" },
  AGILITY = { 0, "PSYCHIC", "status", "EFFECT_SPEED_UP_2" },
  QUICK_ATTACK = { 40, "NORMAL", "physical" }, EXTREMESPEED = { 80, "NORMAL", "physical" },
  FLAMETHROWER = { 90, "FIRE", "special", "EFFECT_BURN_HIT" }, FIRE_FANG = { 65, "FIRE", "physical" },
  THUNDER_WAVE = { 0, "ELECTRIC", "status", "EFFECT_PARALYZE", 90 },
  RECOVER = { 0, "NORMAL", "status", "EFFECT_HEAL" },
  CONFUSE_RAY = { 0, "GHOST", "status", "EFFECT_CONFUSE" },
  PIN_MISSILE = { 25, "BUG", "physical", "EFFECT_MULTI_HIT", 95 },
  TRIPLE_AXEL = { 20, "ICE", "physical", "EFFECT_TRIPLE_KICK", 90 },
  TRIPLE_KICK = { 10, "FIGHTING", "physical", "EFFECT_TRIPLE_KICK", 90 },
  FOUL_PLAY = { 95, "DARK", "physical" },
  DOUBLE_EDGE = { 120, "NORMAL", "physical", "EFFECT_RECOIL_HIT" },
  GIGA_DRAIN = { 75, "GRASS", "special", "EFFECT_LEECH_HIT" },
  AQUA_TAIL = { 90, "WATER", "physical" }, PLAY_ROUGH = { 90, "FAIRY", "physical", nil, 90 },
  THUNDERSHOCK = { 40, "ELECTRIC", "special" }, THUNDERBOLT = { 90, "ELECTRIC", "special" },
  DIG = { 80, "GROUND", "physical" }, STRENGTH = { 80, "NORMAL", "physical" },
  SHADOW_BALL = { 80, "GHOST", "special" }, SHADOW_CLAW = { 70, "GHOST", "physical" },
  SUCKER_PUNCH = { 70, "DARK", "physical" },
}
local moves = {}
for id, m in pairs(M) do
  moves[id] = { id = id, power = m[1], type = m[2], category = m[3], effect = m[4] or "EFFECT_NORMAL_HIT",
    accuracy = m[5] or 100, pp = 10,
    priority = (id == "QUICK_ATTACK" or id == "EXTREMESPEED" or id == "SUCKER_PUNCH") and 1 or 0 }
end
-- The chart: the rows the coverage reads.
local chart = { matchups = {
  { attacker = "ROCK", defender = "FIRE", multiplier = 20 }, { attacker = "ROCK", defender = "FLYING", multiplier = 20 },
  { attacker = "ROCK", defender = "ICE", multiplier = 20 }, { attacker = "ROCK", defender = "BUG", multiplier = 20 },
  { attacker = "GROUND", defender = "FIRE", multiplier = 20 }, { attacker = "GROUND", defender = "ELECTRIC", multiplier = 20 },
  { attacker = "GROUND", defender = "POISON", multiplier = 20 }, { attacker = "GROUND", defender = "ROCK", multiplier = 20 },
  { attacker = "GROUND", defender = "STEEL", multiplier = 20 },
  { attacker = "FIRE", defender = "GRASS", multiplier = 20 }, { attacker = "FIRE", defender = "STEEL", multiplier = 20 },
  { attacker = "FIRE", defender = "BUG", multiplier = 20 }, { attacker = "FIRE", defender = "ICE", multiplier = 20 },
  { attacker = "ELECTRIC", defender = "WATER", multiplier = 20 }, { attacker = "ELECTRIC", defender = "FLYING", multiplier = 20 },
  { attacker = "ICE", defender = "GRASS", multiplier = 20 }, { attacker = "ICE", defender = "GROUND", multiplier = 20 },
  { attacker = "ICE", defender = "FLYING", multiplier = 20 }, { attacker = "ICE", defender = "DRAGON", multiplier = 20 },
  { attacker = "DARK", defender = "PSYCHIC", multiplier = 20 }, { attacker = "DARK", defender = "GHOST", multiplier = 20 },
} }
local function lm(list)
  local out = {}
  for _, e in ipairs(list) do out[#out + 1] = { level = e[1], move = e[2] } end
  return out
end
local pokemon = {
  GEODUDE = { types = { "ROCK", "GROUND" }, baseStats = { attack = 80, specialAttack = 30, defense = 100, specialDefense = 30 },
    levelMoves = lm({ { 1, "TACKLE" }, { 1, "DEFENSE_CURL" }, { 6, "ROCK_THROW" }, { 11, "BULLDOZE" },
      { 16, "SWORDS_DANCE" }, { 22, "ROCK_SLIDE" }, { 31, "EXPLOSION" }, { 40, "STONE_EDGE" }, { 45, "EARTHQUAKE" } }),
    tmhm = { "FIRE_PUNCH", "THUNDERPUNCH", "EARTHQUAKE", "TOXIC", "CURSE" } },
  POLIWAG = { types = { "WATER" }, baseStats = { attack = 50, specialAttack = 40, defense = 40, specialDefense = 40 },
    levelMoves = lm({ { 1, "WATER_GUN" }, { 5, "HYPNOSIS" } }), tmhm = {} },
  GASTLY = { types = { "GHOST", "POISON" }, baseStats = { attack = 35, specialAttack = 100 },
    levelMoves = lm({ { 1, "LICK" }, { 1, "CURSE" }, { 5, "HYPNOSIS" } }), tmhm = {} },
  KAKUNA = { types = { "BUG" }, levelMoves = lm({ { 1, "DEFENSE_CURL" } }), tmhm = {} },
  -- fast (Speed 95), a sweeper (Swords Dance with its physical attacks),
  -- a priority attack; bulky enough for a wall, two status kinds that are
  -- not residual (paralysis, confusion) beside Toxic
  ARCANINE = { types = { "FIRE" }, baseStats = { hp = 90, attack = 110, specialAttack = 100, defense = 80,
    specialDefense = 80, speed = 95 },
    levelMoves = lm({ { 1, "BITE" }, { 1, "FIRE_FANG" }, { 1, "QUICK_ATTACK" }, { 1, "EXTREMESPEED" },
      { 1, "FLAMETHROWER" }, { 1, "SWORDS_DANCE" }, { 1, "CALM_MIND" }, { 1, "THUNDER_WAVE" }, { 1, "TOXIC" },
      { 1, "AGILITY" }, { 1, "CONFUSE_RAY" } }), tmhm = {} },
  -- a wall (bulk 230+), a disruptor (paralysis, poison, confusion), slow
  CHANSEY = { types = { "NORMAL" }, baseStats = { hp = 250, attack = 5, specialAttack = 35, defense = 5,
    specialDefense = 105, speed = 50 },
    levelMoves = lm({ { 1, "TACKLE" }, { 1, "WATER_GUN" }, { 1, "ICE_BEAM" }, { 1, "THUNDER_WAVE" }, { 1, "TOXIC" },
      { 1, "CONFUSE_RAY" }, { 1, "RECOVER" } }), tmhm = {} },
  AZUMARILL = { types = { "WATER" }, abilities = { "THICK_FAT", "HUGE_POWER" },
    baseStats = { attack = 50, specialAttack = 60, speed = 50 },
    levelMoves = lm({ { 1, "AQUA_TAIL" }, { 1, "SURF" }, { 1, "PLAY_ROUGH" } }), tmhm = {} },
  -- physical-special plan, PR 2: two judged special attackers
  JOLTEON = { types = { "ELECTRIC" }, baseStats = { hp = 65, attack = 65, specialAttack = 110, defense = 60,
    specialDefense = 95, speed = 130 },
    levelMoves = lm({ { 1, "THUNDERSHOCK" }, { 1, "QUICK_ATTACK" }, { 20, "DIG" }, { 20, "STRENGTH" },
      { 30, "THUNDERBOLT" }, { 30, "SHADOW_BALL" } }), tmhm = {} },
  HAUNTER = { types = { "GHOST", "POISON" }, baseStats = { hp = 45, attack = 50, specialAttack = 115, defense = 45,
    specialDefense = 55, speed = 95 },
    levelMoves = lm({ { 1, "LICK" }, { 1, "HYPNOSIS" }, { 1, "SHADOW_CLAW" }, { 19, "CONFUSE_RAY" },
      { 22, "SUCKER_PUNCH" }, { 33, "SHADOW_BALL" } }), tmhm = {} },
}
local data = { pokemon = pokemon, moves = moves, type_chart = chart }
local function has(list, id) for _, x in ipairs(list or {}) do if x == id then return true end end return false end

-- ---------------------------------------------------------------- pool
eq(Sets.powerCap(3), 60, "3-4 badges: TM moves up to 60")
eq(Sets.powerCap(5), 80, "5-7 badges: up to 80")
eq(Sets.powerCap(8), math.huge, "8 badges: no cap")
do
  local p2 = Sets.pool(pokemon.GEODUDE, 30, 2, moves)
  check(not has(p2, "FIRE_PUNCH"), "2 badges: no TM moves")
  check(has(p2, "ROCK_SLIDE") and not has(p2, "STONE_EDGE"), "level moves up to the level")
  local p5 = Sets.pool(pokemon.GEODUDE, 30, 5, moves)
  check(has(p5, "FIRE_PUNCH") and not has(p5, "EARTHQUAKE"), "5 badges: TM Fire Punch (75), not Earthquake (100)")
  local p8 = Sets.pool(pokemon.GEODUDE, 30, 8, moves)
  check(has(p8, "EARTHQUAKE"), "8 badges: TM Earthquake")
  local p3 = Sets.pool(pokemon.GEODUDE, 30, 3, moves)
  check(not has(p3, "FIRE_PUNCH") and has(p3, "TOXIC"), "3 badges: status TMs, no 75-power TM")
end

-- ---------------------------------------------------------------- pick
do
  local set = Sets.moves("GEODUDE", 30, 5, data)
  eq(#set, 4, "four moves")
  eq(set[1], "ROCK_SLIDE", "the best STAB first (Rock Slide over Rock Throw)")
  eq(set[2], "BULLDOZE", "a STAB of the second type")
  eq(set[3], "FIRE_PUNCH", "coverage: what Rock and Ground do not hit (Grass; a tie with Water, by name)")
  eq(set[4], "SWORDS_DANCE", "the last slot: a set-up move")
  check(not has(set, "EXPLOSION"), "no Explosion")
  local late = Sets.moves("GEODUDE", 45, 8, data)
  eq(late[1], "EARTHQUAKE", "8 badges: Earthquake (100) over Stone Edge (100 x 80%)")
  eq(late[2], "ROCK_SLIDE", "and Rock Slide for Rock: Stone Edge (80%) only without a sure Rock attack")
  local low = Sets.moves("GEODUDE", 12, 1, data)
  check(has(low, "ROCK_THROW") and has(low, "BULLDOZE") and not has(low, "SWORDS_DANCE"),
    "1 badge, level 12: its level moves only")
  local poli = Sets.moves("POLIWAG", 10, 3, data)
  check(#poli == 2 and poli[1] == "WATER_GUN" and has(poli, "HYPNOSIS"), "few moves: it keeps what it has")
  local gastly = Sets.moves("GASTLY", 10, 3, data)
  check(not has(gastly, "CURSE"), "a Ghost's Curse is not a set-up move")
  eq(Sets.moves("KAKUNA", 10, 3, data), nil, "no attack at all: the ROM's moves stay")
end

-- -------------------------------------------- picker v2 (trainer sets PR 1)
local function pickerV2()
  -- The value of an attack.
  eq(Sets.value(moves.PIN_MISSILE, { "NORMAL" }, true), 25 * 3 * 0.95, "a multi-hit move counts three hits")
  eq(Sets.value(moves.PIN_MISSILE, { "NORMAL" }, true, "SKILL_LINK"), 25 * 5 * 0.95, "five with Skill Link")
  eq(Sets.value(moves.TACKLE, { "FIRE" }, true, "TECHNICIAN"), 60, "Technician: 40 power counts 60")
  eq(Sets.value(moves.DOUBLE_EDGE, { "FIRE" }, true), 108, "recoil loses a tenth")
  check(math.abs(Sets.value(moves.GIGA_DRAIN, { "FIRE" }, false) - 82.5) < 1e-9, "draining gains a tenth")
  -- Triple Kick's kicks (1, 2 and 3 times the power) and Foul Play's
  -- borrowed Attack (boss-sets touch-up, PR 2).
  local function near(a, b) return math.abs(a - b) < 1e-9 end
  check(near(Sets.value(moves.TRIPLE_AXEL, { "NORMAL" }, true), 20 * (1 + 1.8 + 2.43) * 0.9),
    "Triple Axel: each later kick rolls its accuracy")
  check(near(Sets.value(moves.TRIPLE_AXEL, { "NORMAL" }, true, "SKILL_LINK"), 20 * 6 * 0.9),
    "Triple Axel with Skill Link: all three kicks")
  check(near(Sets.value(moves.TRIPLE_KICK, { "NORMAL" }, true), 10 * 10 / 3 * 0.9),
    "Triple Kick: one to three kicks")
  eq(Sets.value(moves.FOUL_PLAY, { "NORMAL" }, false, nil, nil, 0.4), 95, "Foul Play: no off-side loss")
  -- The ability's side.
  check(not Sets.physical(pokemon.AZUMARILL.baseStats), "Azumarill: special on base stats")
  check(Sets.physical(pokemon.AZUMARILL.baseStats, "HUGE_POWER"), "physical with Huge Power")
  local huge = Sets.moves("AZUMARILL", 30, 1, data, { ability = "HUGE_POWER" })
  eq(huge[1], "AQUA_TAIL", "Huge Power: the physical STAB first")
  local thick = Sets.moves("AZUMARILL", 30, 1, data, { ability = "THICK_FAT" })
  -- Without Huge Power it is a mixed attacker (50 and 60): both STABs at
  -- full value, and the set's own attacks pick the spread.
  check(thick[1] == "SURF" or thick[1] == "AQUA_TAIL", "Thick Fat: a Water STAB first")
  eq(Sets.ratio(pokemon.AZUMARILL.baseStats, "THICK_FAT"), 1, "Thick Fat: no side")
  eq(Sets.ratio(pokemon.AZUMARILL.baseStats, "HUGE_POWER"), 0.6, "Huge Power: special moves at 60/100")
  -- The fit rule.
  local phys = { moves.BITE, moves.FIRE_FANG, moves.FLAMETHROWER }
  local spec = { moves.FLAMETHROWER, moves.SURF, moves.BITE }
  check(Sets.fits("EFFECT_ATTACK_UP_2", phys, {}, {}), "Swords Dance fits two physical attacks")
  check(not Sets.fits("EFFECT_CALM_MIND", phys, {}, {}), "Calm Mind does not fit them")
  check(Sets.fits("EFFECT_CALM_MIND", spec, {}, {}), "Calm Mind fits two special attacks")
  check(Sets.fits("EFFECT_CURSE", phys, { speed = 40 }, { "ROCK" }), "Curse on a slow physical attacker")
  check(not Sets.fits("EFFECT_CURSE", phys, { speed = 80 }, { "ROCK" }), "not on a fast one")
  check(not Sets.fits("EFFECT_CURSE", phys, { speed = 30 }, { "GHOST" }), "not on a Ghost")
  check(Sets.fits("EFFECT_SPEED_UP_2", phys, { speed = 70 }, {}), "Agility at base Speed 70")
  check(not Sets.fits("EFFECT_SPEED_UP_2", phys, { speed = 110 }, {}), "not at 110")
  check(Sets.fits("EFFECT_GROWTH", spec, {}, {}), "Growth fits either side")
  -- The archetypes, forced.
  local o = { archetypes = true, hash = 5 }
  local function forced(species, name)
    o.archetype = name
    local ids, arch = Sets.moves(species, 40, 2, data, o)
    return ids, arch
  end
  local ids, arch = forced("ARCANINE", "sweeper")
  eq(arch, "sweeper", "Arcanine can sweep")
  check(has(ids, "SWORDS_DANCE") and not has(ids, "CALM_MIND"),
    "with Swords Dance, not Calm Mind (its attacks are physical)")
  ids, arch = forced("ARCANINE", "fast")
  eq(arch, "fast", "Arcanine is fast")
  check(has(ids, "EXTREMESPEED"), "a fast attacker carries its priority attack")
  check(not has(ids, "SWORDS_DANCE"), "and no set-up move")
  ids, arch = forced("CHANSEY", "wall")
  eq(arch, "wall", "Chansey is a wall")
  check(has(ids, "RECOVER"), "a wall carries healing")
  local nStatus = 0
  for _, id in ipairs(ids) do if (moves[id].power or 0) == 0 then nStatus = nStatus + 1 end end
  eq(nStatus, 2, "a wall: two attacks, a status move and healing")
  ids, arch = forced("CHANSEY", "disruptor")
  eq(arch, "disruptor", "Chansey can disrupt")
  local kinds = {}
  for _, id in ipairs(ids) do
    local k = Sets.STATUS_KIND[moves[id].effect]
    if k then kinds[k] = true end
  end
  local nk = 0
  for _ in pairs(kinds) do nk = nk + 1 end
  eq(nk, 2, "a disruptor: two status moves of different kinds")
  check(has(ids, "CONFUSE_RAY"), "after a major status, the second is a volatile one (Confuse Ray)")
  check(not has(ids, "TOXIC"), "a disruptor takes no Toxic (Toxic plan, PR 2)")
  check(has(ids, "THUNDER_WAVE"), "but Thunder Wave")
  -- A wall keeps Toxic: it can stall while the poison works.
  local wallToxic = false
  for h = 1, 40 do
    local w, a = Sets.moves("CHANSEY", 40, 2, data, { archetypes = true, archetype = "wall", hash = h })
    if a == "wall" and has(w, "TOXIC") then wallToxic = true end
  end
  check(wallToxic, "a wall may carry Toxic")
  -- Thunder Wave and Toxic only: two kinds, but one residual -> no disruptor.
  pokemon.TOXWAVE = { types = { "NORMAL" }, baseStats = { hp = 60, attack = 60, specialAttack = 60, defense = 60,
    specialDefense = 60, speed = 60 },
    levelMoves = lm({ { 1, "TACKLE" }, { 1, "WATER_GUN" }, { 1, "THUNDER_WAVE" }, { 1, "TOXIC" } }), tmhm = {} }
  arch = select(2, forced("TOXWAVE", "disruptor"))
  check(arch ~= "disruptor", "Thunder Wave and Toxic alone: not a disruptor")
  local classic = Sets.moves("TOXWAVE", 40, 2, data, {})
  check(has(classic, "THUNDER_WAVE") and has(classic, "TOXIC"),
    "the classic shape: Thunder Wave first, Toxic only as a filler: " .. table.concat(classic, ","))
  pokemon.TOXWAVE = nil
  arch = select(2, forced("CHANSEY", "sweeper"))
  check(arch ~= "sweeper", "Chansey has no set-up move: not a sweeper")
  -- Coverage worth its slot and filler of a new type.
  local filler = Sets.moves("GEODUDE", 30, 5, data)
  local seenTypes, dup = {}, false
  for _, id in ipairs(filler) do
    local m = moves[id]
    if (m.power or 0) > 0 then
      if seenTypes[m.type] then dup = true end
      seenTypes[m.type] = true
    end
  end
  check(not dup, "no two attacks of one type while the pool has others")
  -- Stable: the same row, the same set.
  local a1 = table.concat(Sets.moves("ARCANINE", 40, 2, data, { archetypes = true, hash = 99 }), ",")
  local a2 = table.concat(Sets.moves("ARCANINE", 40, 2, data, { archetypes = true, hash = 99 }), ",")
  eq(a1, a2, "the hash's pick is stable")
  local seen = {}
  for h = 1, 40 do
    local _, a = Sets.moves("ARCANINE", 40, 2, data, { archetypes = true, hash = h })
    seen[a] = true
  end
  check(seen.sweeper and seen.fast and seen.wall and seen.disruptor, "the hash spreads Arcanine over its archetypes")
  -- The two-sweeper cap and a second Pokemon of a species.
  local function mon(species)
    return { species = species, level = 40, moves = {}, dvs = { nature = "HARDY" } }
  end
  for member = 1, 30 do
    local party = { mon("GEODUDE"), mon("GEODUDE"), mon("GEODUDE"), mon("GEODUDE") }
    Sets.team(party, { badges = 5, data = data, rows = {}, classIndex = 7, member = member, archetypes = true })
    local n = 0
    for _, m in ipairs(party) do if m.cartArchetype == "sweeper" then n = n + 1 end end
    if n > 2 then check(false, "at most two sweepers in a team (member " .. member .. ")") end
    if member == 1 then
      check(party[1].cartArchetype == "sweeper" and party[3].cartArchetype ~= "sweeper",
        "Geodude can only sweep: the third takes another archetype")
      local s1 = {}
      for _, mm in ipairs(party[1].moves) do s1[#s1 + 1] = mm.id end
      local s2 = {}
      for _, mm in ipairs(party[2].moves) do s2[#s2 + 1] = mm.id end
      check(table.concat(s1, ",") ~= table.concat(s2, ","), "two Geodude, two sets")
      Sets.clear(party)
      eq(party[1].cartArchetype, nil, "Sets.clear drops the marks")
    end
  end
end
pickerV2()

-- ------------------------------------- physical or special (plan PR 2)
do
  -- The ratio.
  local near = function(a, b) return math.abs(a - b) < 1e-9 end
  check(not Sets.judged({ attack = 102, specialAttack = 85 }), "Nidoking (102/85) is a mixed attacker")
  eq(Sets.ratio({ attack = 102, specialAttack = 85 }), 1, "and keeps both sides at full value")
  check(near(Sets.ratio(pokemon.HAUNTER.baseStats), 50 / 115), "Haunter: a physical move at 50/115")
  eq(Sets.ratio({ attack = 5, specialAttack = 135 }), 0.3, "the ratio is kept at 0.3 or more")
  eq(Sets.ratio({ attack = 230, specialAttack = 255 }), 0.9, "and at 0.9 or less")
  check(near(Sets.value(moves.DIG, { "ELECTRIC" }, false, nil, nil, 65 / 110), 80 * 65 / 110),
    "an off-side attack's value: its power times the ratio")
  eq(Sets.value(moves.EARTHQUAKE, { "POISON" }, false, nil, nil, 1), 100, "a mixed attacker's: its power")

  -- The slots.  Jolteon with Thunderbolt: Shadow Ball for coverage, never
  -- Dig or Strength (80 x 0.59 = 47, below 0.6 of Thunderbolt's 135).
  local ids, _, physical = Sets.moves("JOLTEON", 30, 1, data)
  check(has(ids, "THUNDERBOLT") and has(ids, "SHADOW_BALL"), "Jolteon: Thunderbolt and Shadow Ball")
  check(not has(ids, "DIG") and not has(ids, "STRENGTH"),
    "Jolteon: no Dig, no Strength (" .. table.concat(ids, ",") .. ")")
  eq(physical, false, "Jolteon's spread is special")
  -- With ThunderShock alone on its side (60 after STAB), Dig (47) passes the share.
  ids = Sets.moves("JOLTEON", 25, 1, data)
  check(has(ids, "THUNDERSHOCK") and has(ids, "DIG"), "Jolteon 25: ThunderShock, and Dig as coverage")
  -- Haunter: Shadow Ball, not Lick or Shadow Claw; Sucker Punch (priority)
  -- and its status moves fill the set.
  ids, _, physical = Sets.moves("HAUNTER", 35, 1, data)
  check(has(ids, "SHADOW_BALL") and not has(ids, "LICK") and not has(ids, "SHADOW_CLAW"),
    "Haunter: Shadow Ball, no Lick, no Shadow Claw (" .. table.concat(ids, ",") .. ")")
  check(has(ids, "SUCKER_PUNCH"), "Haunter keeps Sucker Punch, a priority attack")
  eq(physical, false, "Haunter's spread is special")
  -- Below Shadow Ball's level its only attacks are physical: the last resort.
  ids = Sets.moves("HAUNTER", 25, 1, data)
  check(has(ids, "SHADOW_CLAW"), "Haunter 25: Shadow Claw when nothing special is in the pool")
  -- Azumarill: Huge Power is physical, its spread too, even with a special move.
  ids, _, physical = Sets.moves("AZUMARILL", 30, 1, data, { ability = "HUGE_POWER" })
  eq(physical, true, "Huge Power Azumarill's spread is physical")
  check(ids[1] == "AQUA_TAIL" and has(ids, "PLAY_ROUGH"), "Aqua Tail and Play Rough lead its set")
end

-- --------------------------------------------------------------- spread
do
  local natures, stats = Sets.spread("sweeper_physical", {}, {})
  check(natures[1] == "ADAMANT" and natures[2] == "JOLLY" and stats[1] == "attack" and stats[2] == "speed",
    "a physical attacker: Adamant/Jolly, Attack and Speed")
  natures, stats = Sets.spread("sweeper_special", {}, {})
  check(natures[1] == "MODEST" and stats[1] == "specialAttack", "a special attacker: Modest/Timid")
  natures, stats = Sets.spread("wall", {}, { defense = 100, specialDefense = 50 })
  check(natures[1] == "BOLD" and stats[1] == "hp" and stats[2] == "defense", "a wall: HP and its better bulk")
  natures, stats = Sets.spread("setup", {}, { attack = 50, specialAttack = 90 })
  eq(stats[1], "specialAttack", "set-up: the better attack")
  _, stats = Sets.spread("nfe", { role = "sweeper_physical" }, {})
  eq(stats[1], "attack", "nfe: what it does")
  eq(Sets.share("normal", 8), 0, "Normal: no share")
  eq(Sets.share("hard", 0), 0, "Hard, no badge: none")
  eq(Sets.share("hard", 2), 1, "Hard at Goldenrod: a third")
  eq(Sets.share("hard", 5), 2, "Hard, five badges: two thirds")
  eq(Sets.share("hard", 7), 3, "Hard, seven: all")
  eq(Sets.share("ultra", 1), 3, "Ultra: all from the first badge")
end

-- ---------------------------------------------------------------- team
do
  local function mon(species, level, moves2)
    local m = { species = species, level = level, moves = {}, statExp = { hp = 6, attack = 6, defense = 6,
      speed = 6, specialAttack = 6, specialDefense = 6 }, dvs = { nature = "HARDY" } }
    for _, id in ipairs(moves2 or { "TACKLE" }) do m.moves[#m.moves + 1] = { id = id, pp = 10 } end
    return m
  end
  local party = { mon("GEODUDE", 30), mon("GEODUDE", 30), mon("POLIWAG", 10) }
  local rows = { {}, { moves = { "TACKLE", "DEFENSE_CURL" } }, { personality = { nature = "SASSY" } } }
  local sets, spreads = Sets.team(party, { badges = 5, share = 2, data = data, rows = rows, classIndex = 40, member = 3 })
  eq(sets, 2, "two sets chosen (the second row has its own moves)")
  eq(party[1].moves[1].id, "ROCK_SLIDE", "the chosen set on the mon, as battle records")
  eq(party[1].moves[1].pp, 10, "with its PP")
  eq(party[2].moves[1].id, "TACKLE", "a row with moves keeps them")
  eq(spreads, 2, "two spreads (the third row has its own personality)")
  eq(party[1].statExp.attack, 168, "two thirds of 252 in Attack")
  eq(party[1].statExp.hp, 6, "the class's flat value elsewhere")
  check(party[1].dvs.nature == "ADAMANT" or party[1].dvs.nature == "JOLLY", "a nature of the role's pair")
  eq(party[3].dvs.nature, "HARDY", "a row with its own spread keeps it")
  local early = { mon("GEODUDE", 12) }
  Sets.team(early, { badges = 2, share = 1, data = data, rows = { {} }, classIndex = 40, member = 3 })
  eq(early[1].dvs.nature, "HARDY", "under three badges: the neutral nature stays")
  eq(early[1].statExp.attack, 84, "but a third of 252 in its two stats")
end

-- ------------------------------------------------ variety (PR 2)
-- AI and difficulty plan, PR 2: the charm moves, two-turn attacks, shaky
-- accuracy, the team cap, four moves when the pool has four.
do
  local V = {
    TACKLE = { 40, "NORMAL", "physical" }, BODY_SLAM = { 85, "NORMAL", "physical" },
    ATTRACT = { 0, "NORMAL", "status", "EFFECT_ATTRACT" }, SWAGGER = { 0, "NORMAL", "status", "EFFECT_SWAGGER" },
    THUNDER_WAVE = { 0, "ELECTRIC", "status", "EFFECT_PARALYZE", 90 },
    DIG = { 80, "GROUND", "physical", "EFFECT_FLY" }, FLY = { 90, "FLYING", "physical", "EFFECT_FLY" },
    EARTHQUAKE = { 100, "GROUND", "physical" }, BULLDOZE = { 60, "GROUND", "physical" },
    FOCUS_BLAST = { 120, "FIGHTING", "special", nil, 70 }, BRICK_BREAK = { 75, "FIGHTING", "physical" },
    ICE_BEAM = { 90, "ICE", "special" }, FLAMETHROWER = { 90, "FIRE", "special" },
    THUNDERBOLT = { 90, "ELECTRIC", "special" }, SURF = { 90, "WATER", "special" },
    LEER = { 0, "NORMAL", "status", "EFFECT_DEFENSE_DOWN" }, HARDEN = { 0, "NORMAL", "status", "EFFECT_DEFENSE_UP" },
    STRING_SHOT = { 0, "BUG", "status", "EFFECT_SPEED_DOWN" }, BUG_BITE = { 60, "BUG", "physical" },
  }
  local vm = {}
  for id, m in pairs(V) do
    vm[id] = { id = id, power = m[1], type = m[2], category = m[3], effect = m[4] or "EFFECT_NORMAL_HIT",
      accuracy = m[5] or 100, pp = 10, priority = 0 }
  end
  local vchart = { matchups = {
    { attacker = "GROUND", defender = "ELECTRIC", multiplier = 20 },
    { attacker = "FIGHTING", defender = "NORMAL", multiplier = 20 },
    { attacker = "ICE", defender = "GRASS", multiplier = 20 } } }
  local vp = {
    CLEFAIRY = { types = { "NORMAL" }, baseStats = { hp = 70, attack = 45, specialAttack = 60, defense = 50,
      specialDefense = 65, speed = 35 }, levelMoves = lm({ { 1, "TACKLE" }, { 1, "BODY_SLAM" }, { 1, "ATTRACT" },
      { 1, "SWAGGER" }, { 1, "THUNDER_WAVE" } }), tmhm = {} },
    SANDSHREW = { types = { "GROUND" }, baseStats = { attack = 75, specialAttack = 20, speed = 40 },
      levelMoves = lm({ { 1, "TACKLE" }, { 1, "DIG" }, { 1, "BULLDOZE" }, { 30, "EARTHQUAKE" } }), tmhm = {} },
    PERSIAN = { types = { "NORMAL" }, baseStats = { attack = 70, specialAttack = 65, speed = 115 },
      levelMoves = lm({ { 1, "BODY_SLAM" }, { 1, "DIG" }, { 1, "BULLDOZE" }, { 1, "EARTHQUAKE" } }), tmhm = {} },
    GENGAR = { types = { "GHOST" }, baseStats = { attack = 65, specialAttack = 130, speed = 110 },
      levelMoves = lm({ { 1, "FOCUS_BLAST" }, { 1, "BRICK_BREAK" }, { 1, "ICE_BEAM" }, { 1, "THUNDERBOLT" },
        { 1, "THUNDER_WAVE" } }),
      tmhm = {} },
    ALAKAZAM = { types = { "PSYCHIC" }, baseStats = { attack = 50, specialAttack = 135, speed = 120 },
      levelMoves = lm({ { 1, "FOCUS_BLAST" }, { 1, "ICE_BEAM" }, { 1, "THUNDERBOLT" } }), tmhm = {} },
    STARMIE = { types = { "WATER" }, baseStats = { attack = 75, specialAttack = 100, speed = 115 },
      levelMoves = lm({ { 1, "SURF" }, { 1, "ICE_BEAM" }, { 1, "THUNDERBOLT" }, { 1, "FLAMETHROWER" } }), tmhm = {} },
    CATERPIE = { types = { "BUG" }, baseStats = { attack = 30, specialAttack = 20 },
      levelMoves = lm({ { 1, "TACKLE" }, { 1, "STRING_SHOT" }, { 7, "BUG_BITE" }, { 9, "HARDEN" } }), tmhm = {} },
  }
  local vdata = { pokemon = vp, moves = vm, type_chart = vchart }
  local function charmLike(_, id) return id == "ATTRACT" end
  -- The charm moves: a theme's only, one per team.
  for hash = 0, 30 do
    local plain = Sets.moves("CLEFAIRY", 30, 3, vdata, { hash = hash, archetypes = true })
    check(not has(plain, "ATTRACT") and not has(plain, "SWAGGER"), "no theme: no Attract or Swagger (" .. hash .. ")")
  end
  local liked = Sets.moves("CLEFAIRY", 30, 3, vdata, { archetypes = true, archetype = "disruptor", likes = charmLike,
    charm = true })
  check(has(liked, "ATTRACT") and not has(liked, "SWAGGER"), "a CHARM class: Attract, not Swagger")
  local spent = Sets.moves("CLEFAIRY", 30, 3, vdata, { archetypes = true, archetype = "disruptor", likes = charmLike,
    charm = false })
  check(not has(spent, "ATTRACT"), "the team already has one: no second Attract")
  local party = {}
  for i = 1, 3 do
    party[i] = { species = "CLEFAIRY", level = 30, moves = {}, dvs = {}, statExp = {} }
  end
  Sets.team(party, { badges = 3, data = vdata, rows = {}, classIndex = 9, member = 2, archetypes = true,
    theme = { likes = charmLike, weights = { sweeper = 0, fast = 0, wall = 0, disruptor = 1 } } })
  local attract = 0
  for _, mon in ipairs(party) do
    for _, m in ipairs(mon.moves) do if m.id == "ATTRACT" then attract = attract + 1 end end
  end
  eq(attract, 1, "one Attract in a CHARM team of three")
  -- Two-turn attacks: Dig only without a one-turn Ground attack of 70.
  local early = Sets.moves("SANDSHREW", 20, 2, vdata, {})
  check(has(early, "DIG"), "Sandshrew at 20: Dig (Bulldoze is 60)")
  local late = Sets.moves("SANDSHREW", 30, 2, vdata, {})
  check(has(late, "EARTHQUAKE") and not has(late, "DIG"), "Sandshrew at 30: Earthquake, no Dig")
  check(not has(Sets.moves("PERSIAN", 30, 8, vdata, {}), "DIG"), "Persian with Earthquake: no Dig")
  -- Shaky accuracy: Focus Blast only without a sure Fighting attack.
  for hash = 0, 10 do
    check(not has(Sets.moves("GENGAR", 50, 8, vdata, { hash = hash }), "FOCUS_BLAST"),
      "Gengar with Brick Break in its pool: no Focus Blast (" .. hash .. ")")
  end
  check(has(Sets.moves("ALAKAZAM", 50, 8, vdata, {}), "FOCUS_BLAST"),
    "Alakazam: Focus Blast is its only Fighting coverage")
  -- The team cap: a capped non-STAB move is not taken.
  local capped = Sets.moves("STARMIE", 50, 8, vdata, { capped = { ICE_BEAM = true } })
  check(not has(capped, "ICE_BEAM") and has(capped, "SURF"), "Ice Beam capped: not taken; Surf (STAB) stays")
  -- Four moves when the pool has four.
  local cat = Sets.moves("CATERPIE", 10, 1, vdata, { archetypes = true })
  eq(#cat, 4, "Caterpie at 10: four moves (" .. table.concat(cat, ",") .. ")")
end

-- ---------------------------------------------------------------- plan B
-- docs/dev/immunity-plan-b-plan.md: a set that one type blanks takes an
-- attack that touches it.
do
  local bm = {
    STRENGTH = { 80, "NORMAL", "physical" }, CROSS_CHOP = { 100, "FIGHTING", "physical", nil, 80 },
    KARATE_CHOP = { 50, "FIGHTING", "physical" }, BITE = { 60, "DARK", "physical" },
    THUNDERBOLT = { 90, "ELECTRIC", "special" }, SURF = { 90, "WATER", "special" },
    THUNDER_WAVE = { 0, "ELECTRIC", "status", "EFFECT_PARALYZE", 90 },
    CONFUSE_RAY = { 0, "GHOST", "status", "EFFECT_CONFUSE" },
  }
  local bmoves = {}
  for id, m in pairs(bm) do
    bmoves[id] = { id = id, power = m[1], type = m[2], category = m[3], effect = m[4] or "EFFECT_NORMAL_HIT",
      accuracy = m[5] or 100, pp = 10, priority = 0 }
  end
  local bchart = { matchups = {
    { attacker = "NORMAL", defender = "GHOST", multiplier = 0 },
    { attacker = "FIGHTING", defender = "GHOST", multiplier = 0 },
    { attacker = "ELECTRIC", defender = "GROUND", multiplier = 0 },
    { attacker = "FIGHTING", defender = "NORMAL", multiplier = 20 }, { attacker = "FIGHTING", defender = "ROCK", multiplier = 20 },
    { attacker = "FIGHTING", defender = "ICE", multiplier = 20 }, { attacker = "FIGHTING", defender = "STEEL", multiplier = 20 },
    { attacker = "DARK", defender = "PSYCHIC", multiplier = 20 },
  } }
  local status = { { 1, "THUNDER_WAVE" }, { 1, "CONFUSE_RAY" } }
  local function mon(types, list)
    local rows = {}
    for _, r in ipairs(status) do rows[#rows + 1] = r end
    for _, id in ipairs(list) do rows[#rows + 1] = { 1, id } end
    return { types = types, baseStats = { hp = 60, attack = 100, specialAttack = 100, defense = 60, specialDefense = 60, speed = 60 },
      levelMoves = lm(rows), tmhm = {} }
  end
  local bp = {
    TAUROS = mon({ "NORMAL" }, { "STRENGTH", "CROSS_CHOP", "BITE" }),
    RATTATA = mon({ "NORMAL" }, { "STRENGTH", "KARATE_CHOP" }),
    RAICHU = mon({ "ELECTRIC" }, { "THUNDERBOLT", "SURF" }),
  }
  local bdata = { pokemon = bp, moves = bmoves, type_chart = bchart }
  eq(Sets.blankType(bchart, { { m = bmoves.STRENGTH }, { m = bmoves.CROSS_CHOP } }), "GHOST",
    "Normal and Fighting: Ghost blanks them both")
  eq(Sets.blankType(bchart, { { m = bmoves.STRENGTH }, { m = bmoves.BITE } }), nil, "Bite touches a Ghost: no blank")
  eq(Sets.blankType(bchart, { { m = bmoves.THUNDERBOLT } }), "GROUND", "Electric: Ground")
  local opts = { archetypes = true, archetype = "disruptor", hash = 1 }
  local tauros = Sets.moves("TAUROS", 30, 8, bdata, opts)
  check(has(tauros, "STRENGTH") and has(tauros, "BITE"),
    "two attacks, Normal STAB: the second touches a Ghost (Bite over Cross Chop): " .. table.concat(tauros, ","))
  local rattata = Sets.moves("RATTATA", 30, 8, bdata, opts)
  check(has(rattata, "STRENGTH") and has(rattata, "KARATE_CHOP"),
    "nothing in the pool touches a Ghost: the set as before: " .. table.concat(rattata, ","))
  local raichu = Sets.moves("RAICHU", 30, 8, bdata, opts)
  check(has(raichu, "THUNDERBOLT") and has(raichu, "SURF"), "Raichu: Surf beside Thunderbolt: " .. table.concat(raichu,
    ","))
end

print(("polished_cart_challenge_sets_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
