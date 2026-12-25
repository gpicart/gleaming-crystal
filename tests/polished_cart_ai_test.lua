-- Polished's trainer AI (cart/runtime/battle/Ai.lua), on synthetic battles.
-- The expected scores are worked out here from Polished 3.2.3's
-- engine/battle/ai/scoring.asm, move.asm and redundant.asm.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Ai = require("cart.runtime.battle.Ai")
local EngineAi = require("src.battle.gen2.Ai")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- Moves: id = { power, type, effect, category, effectId }
local MOVES = {
  TACKLE = { 40, "NORMAL", "EFFECT_NORMAL_HIT", "PHYSICAL", 0 },
  EARTHQUAKE = { 100, "GROUND", "EFFECT_EARTHQUAKE", "PHYSICAL", 0 },
  MUD_SLAP = { 20, "GROUND", "EFFECT_ACCURACY_DOWN_HIT", "SPECIAL", 23 },
  THUNDERSHOCK = { 40, "ELECTRIC", "EFFECT_PARALYZE_HIT", "SPECIAL", 0 },
  WATER_GUN = { 40, "WATER", "EFFECT_NORMAL_HIT", "SPECIAL", 0 },
  EMBER = { 40, "FIRE", "EFFECT_BURN_HIT", "SPECIAL", 0 },
  THUNDER_WAVE = { 0, "ELECTRIC", "EFFECT_PARALYZE", "STATUS", 0 },
  TOXIC = { 0, "POISON", "EFFECT_TOXIC", "STATUS", 33 },
  HYPNOSIS = { 0, "PSYCHIC_TYPE", "EFFECT_SLEEP", "STATUS", 0 },
  GROWL = { 0, "NORMAL", "EFFECT_ATTACK_DOWN", "STATUS", 57 },
  SWORDS_DANCE = { 0, "NORMAL", "EFFECT_ATTACK_UP_2", "STATUS", 42 },
  ROLLOUT = { 30, "ROCK", "EFFECT_ROLLOUT", "PHYSICAL", 0 },
  ROOST = { 0, "FLYING", "EFFECT_ROOST", "STATUS", 0 },
  ATTRACT = { 0, "NORMAL", "EFFECT_ATTRACT", "STATUS", 0 },
  RAIN_DANCE = { 0, "WATER", "EFFECT_RAIN_DANCE", "STATUS", 0 },
  PROTECT = { 0, "NORMAL", "EFFECT_PROTECT", "STATUS", 0 },
  CURSE = { 0, "GHOST", "EFFECT_CURSE", "STATUS", 0 },
  EXPLOSION = { 250, "NORMAL", "EFFECT_EXPLOSION", "PHYSICAL", 0 },
  LEECH_SEED = { 0, "GRASS", "EFFECT_LEECH_SEED", "STATUS", 0 },
  FLY = { 90, "FLYING", "EFFECT_FLY", "PHYSICAL", 0 },
  AGILITY = { 0, "PSYCHIC_TYPE", "EFFECT_SPEED_UP_2", "STATUS", 44 },
  SPLASH = { 0, "NORMAL", "EFFECT_SPLASH", "STATUS", 0 },
  -- The same power and type on the two sides (physical-special plan, PR 2).
  THUNDERPUNCH = { 75, "ELECTRIC", "EFFECT_PARALYZE_HIT", "PHYSICAL", 0 },
  DISCHARGE = { 75, "ELECTRIC", "EFFECT_PARALYZE_HIT", "SPECIAL", 0 },
  -- The battle AI audit, PR 1 (moves that fail).
  QUICK_ATTACK = { 40, "NORMAL", "EFFECT_PRIORITY_HIT", "PHYSICAL", 0 },
  SUCKER_PUNCH = { 70, "DARK", "EFFECT_SUCKER_PUNCH", "PHYSICAL", 0 },
  HEALINGLIGHT = { 0, "GRASS", "EFFECT_HEALING_LIGHT", "STATUS", 0 },
  SOLAR_BEAM = { 120, "GRASS", "EFFECT_SOLAR_BEAM", "SPECIAL", 0 },
  SUNNY_DAY = { 0, "FIRE", "EFFECT_SUNNY_DAY", "STATUS", 0 },
  TELEPORT = { 0, "PSYCHIC_TYPE", "EFFECT_TELEPORT", "STATUS", 0 },
  DISABLE = { 0, "NORMAL", "EFFECT_DISABLE", "STATUS", 0 },
  ENCORE = { 0, "NORMAL", "EFFECT_ENCORE", "STATUS", 0 },
  BELLY_DRUM = { 0, "NORMAL", "EFFECT_BELLY_DRUM", "STATUS", 0 },
  SUBSTITUTE = { 0, "NORMAL", "EFFECT_SUBSTITUTE", "STATUS", 0 },
  COUNTER = { 1, "FIGHTING", "EFFECT_COUNTER_BY_CATEGORY", "PHYSICAL", 0 },
  MIRROR_COAT = { 1, "PSYCHIC_TYPE", "EFFECT_COUNTER_BY_CATEGORY", "SPECIAL", 0 },
  LICK = { 30, "GHOST", "EFFECT_PARALYZE_HIT", "PHYSICAL", 0 },
}
local DEFS = {}
for id, m in pairs(MOVES) do
  DEFS[id] = { id = id, power = m[1], type = m[2], effect = m[3], category = m[4], effectId = m[5] }
end

-- type rows: attacker/defender -> x10
local ROWS = {
  ["GROUND/FLYING"] = 0, ["ELECTRIC/GROUND"] = 0, ["GROUND/ELECTRIC"] = 20, ["WATER/FIRE"] = 20,
  ["FIRE/WATER"] = 5, ["FIRE/FIRE"] = 5, ["ELECTRIC/WATER"] = 20, ["NORMAL/GHOST"] = 0, ["GROUND/FIRE"] = 20, ["POISON/STEEL"] = 0,
  ["GHOST/NORMAL"] = 0,
}
local Damage = require("src.battle.gen2.Damage")
local typeMultiplier = Damage.typeMultiplier
Damage.typeMultiplier = function(moveType, types)
  local x = 10
  for _, t in ipairs(types or {}) do
    local r = ROWS[moveType .. "/" .. t]
    if r then x = math.floor(x * r / 10) end
  end
  return x
end

local function mon(o)
  o.stats = o.stats or { hp = o.maxHp or 100, attack = 50, defense = 50, speed = o.speed or 50,
    specialAttack = 50, specialDefense = 50 }
  o.maxHp = o.maxHp or 100
  o.hp = o.hp or o.maxHp
  o.level = o.level or 20
  o.moves = o.moves or {}
  return o
end

local function battle(o)
  local b = {
    enemy = o.enemy, player = o.player, weather = o.weather, trickRoom = o.trickRoom,
    enemyParty = o.enemyParty or { o.enemy }, party = o.party or { o.player },
    enemyIndex = 1, playerIndex = 1, pendingPlayerMove = o.pending,
    stages = { enemy = o.es or {}, player = o.ps or {} },
    screens = { enemy = o.enemyScreens or {}, player = o.playerScreens or {} },
    cartHazards = o.hazards, data = { type_chart = {} }, save = o.save,
    trainer = o.trainer, wild = o.wild, vol = { [o.enemy] = o.ev or {}, [o.player] = o.pv or {} },
  }
  function b:volatile(m) self.vol[m] = self.vol[m] or {} return self.vol[m] end
  function b:sideOf(m) return m == self.player and "player" or "enemy" end
  function b:battlerTypes(m) return m.types or { "NORMAL" } end
  function b:matchupsAgainst() return nil end
  function b:effectiveSpeed(m) return (m.stats or {}).speed or 1 end
  function b:moveDef(id) return DEFS[id] end
  function b:speciesDef(m) return { types = m.types } end
  function b:heldEffect(m) return m.heldEffect, 0 end
  -- the abilities come from the volatile area (Abilities.raw)
  b:volatile(o.enemy).ability = o.enemyAbility or false
  b:volatile(o.player).ability = o.playerAbility or false
  return b
end

-- A deterministic Random: each call answers the next byte of the list,
-- then `fallback`.
local function bytes(list, fallback)
  local i = 0
  return function(n)
    i = i + 1
    local v = list[i]
    if v == nil then v = fallback or 255 end
    return v % n
  end
end

local function rolls(list)
  local f = bytes(list)
  return function() return f(256) end
end

-- Cart damage stand-in: power / 2 (Rules.damage is tested on its own).
Ai.Rules = { damage = function(c) return math.floor((c.opts.power or c.move.power) / 2) end }

-- Runs Ai.choose through the engine with the cart's layers in.
local registry = {}
for _, id in ipairs(Ai.ORDER) do registry[id] = Ai.record(id) end
Ai.patch()
local function choose(b, moveIds, flags, random)
  local moves = {}
  for _, id in ipairs(moveIds) do moves[#moves + 1] = { id = id, pp = 10 } end
  Ai.state.battle = b
  local chosen, scores = EngineAi.choose({
    moves = moves, moveDef = function(id) return DEFS[id] end,
    attacker = b.enemy, defender = b.player, typeChart = dofile("tests/type_categories.lua"),
    data = { gen2AiClasses = registry }, flags = flags, random = random or bytes({}, 255),
  })
  Ai.state.battle = nil
  return chosen, scores
end
local F = EngineAi.FLAGS

-- ------------------------------------------------------------ the flags
eq(Ai.withBadges(0, 0), F.BASIC, "no badges: Basic only")
eq(Ai.withBadges(0, 2), F.BASIC + F.TYPES, "2 badges: Basic and Types")
eq(Ai.withBadges(0, 8), F.BASIC + F.STATUS + F.SETUP + F.AGGRESSIVE + F.RISKY,
  "8 badges: Aggressive drops Types")
eq(Ai.withBadges(F.TYPES + F.SMART, 3), F.TYPES + F.SMART + F.BASIC, "a class's own layers stay")
eq(Ai.badges({ player = { badges = { ZEPHYR = true, HIVE = true, PLAIN = false } } }), 2, "badge count")
check(EngineAi.LAYER_ORDER[2] == "SETUP" and EngineAi.LAYER_ORDER[5] == "SMART", "AIScoringPointers' order")
do
  local attributes = { 0, 0, 25, F.SMART, 0, 0, 0 }
  local b = battle({ enemy = mon({}), player = mon({}), trainer = { attributes = attributes },
    save = { player = { badges = { a = true, b = true } } } })
  Ai.state.battle = b
  eq(EngineAi.flagsOf(attributes), F.SMART + F.BASIC + F.TYPES, "a trainer battle adds the badge layers")
  b.wild = true
  eq(EngineAi.flagsOf(attributes), F.SMART, "a wild battle does not")
  Ai.state.battle = nil
end

-- Hard and Ultra's table (trainer-sets plan, PR 2).
local H = Ai.HARD_BADGE_LAYERS
eq(Ai.withBadges(0, 0, H), F.BASIC, "Hard, no badges: Basic only")
eq(Ai.withBadges(0, 1, H), F.BASIC + F.STATUS + F.SETUP + F.AGGRESSIVE,
  "Hard, 1 badge: Status, Setup, Aggressive (which drops Types)")
eq(Ai.withBadges(0, 3, H), F.BASIC + F.STATUS + F.SETUP + F.AGGRESSIVE + F.SMART, "Hard, 3 badges: Smart")
eq(Ai.withBadges(0, 8, H), F.BASIC + F.STATUS + F.SETUP + F.SMART + F.AGGRESSIVE + F.RISKY,
  "Hard, 8 badges: Aggressive drops Types, as Polished")
eq(Ai.withBadges(0, 3), F.BASIC + F.TYPES, "Normal, 3 badges: still Polished's table")
do
  local attributes = { 0, 0, 25, 0, 0, 0, 0 }
  local b = battle({ enemy = mon({}), player = mon({}), trainer = { attributes = attributes },
    save = { player = { badges = { a = true } } } })
  local hardSave = false
  Ai.sharp = { active = function(x) return x == b and hardSave end }
  Ai.state.battle = b
  eq(EngineAi.flagsOf(attributes), F.BASIC, "Normal, 1 badge: Basic")
  hardSave = true
  eq(EngineAi.flagsOf(attributes), F.BASIC + F.STATUS + F.SETUP + F.AGGRESSIVE, "Hard, 1 badge: the Hard table")
  Ai.state.battle = nil
  Ai.sharp = nil
end

-- ------------------------------------------------------------ AI_Basic
do
  local b = battle({ enemy = mon({}), player = mon({ status = "poison" }) })
  local _, s = choose(b, { "TACKLE", "THUNDER_WAVE", "TOXIC" }, F.BASIC)
  eq(s[1], 20, "Basic leaves a hit")
  eq(s[2], 30, "Basic dismisses Thunder Wave into a statused foe")
  eq(s[3], 30, "and Toxic")
  local b2 = battle({ enemy = mon({ hp = 100 }), player = mon({}), weather = "rain" })
  _, s = choose(b2, { "ROOST", "RAIN_DANCE" }, F.BASIC)
  eq(s[1], 30, "Roost at full HP is redundant")
  eq(s[2], 30, "Rain Dance in the rain is redundant")
  local b3 = battle({ enemy = mon({ gender = "male" }), player = mon({ gender = "male" }) })
  _, s = choose(b3, { "ATTRACT" }, F.BASIC)
  eq(s[1], 30, "Attract on the same gender is redundant")
end

-- ------------------------------------------------------------ AI_Types
do
  local b = battle({ enemy = mon({}), player = mon({ types = { "FIRE" } }) })
  local _, s = choose(b, { "WATER_GUN", "EMBER", "TACKLE" }, F.TYPES)
  eq(s[1], 19, "Types encourages a super effective hit")
  eq(s[2], 21, "and discourages a resisted one when another type hits")
  eq(s[3], 20, "neutral stays")
  local lev = battle({ enemy = mon({}), player = mon({ types = { "ELECTRIC" } }), playerAbility = "LEVITATE" })
  _, s = choose(lev, { "EARTHQUAKE", "TACKLE" }, F.TYPES)
  eq(s[1], 30, "a Ground move into Levitate is dismissed (CheckTypeMatchup's air check)")
  local gnd = battle({ enemy = mon({}), player = mon({ types = { "GROUND" } }) })
  _, s = choose(gnd, { "THUNDER_WAVE", "TACKLE" }, F.TYPES)
  eq(s[1], 30, "Thunder Wave into a Ground type is dismissed too")
  local only = battle({ enemy = mon({}), player = mon({ types = { "WATER" } }) })
  _, s = choose(only, { "EMBER" }, F.TYPES)
  eq(s[1], 20, "a resisted move with nothing else to use stays")
end

-- ---------------------------------------------------- Offensive, Setup
do
  local b = battle({ enemy = mon({}), player = mon({}) })
  local _, s = choose(b, { "TACKLE", "GROWL" }, F.OFFENSIVE)
  eq(s[2], 22, "Offensive: a status move +2")
  -- A stat-up move: wEnemyTurnsTaken is already 1 at the choice (BattleTurn
  -- increments it first), so even the first turn takes the +2 branch.
  _, s = choose(b, { "SWORDS_DANCE" }, F.SETUP, bytes({ 200 }))
  eq(s[1], 22, "Setup, a stat-up move on the enemy's first turn: +2 (Polished's order)")
  _, s = choose(b, { "SWORDS_DANCE" }, F.SETUP, bytes({ 5 }))
  eq(s[1], 20, "unless the 12% roll comes up")
  -- A stat-down move keys off the player's turns: 0 before its first move.
  _, s = choose(b, { "GROWL" }, F.SETUP, bytes({ 200 }))
  eq(s[1], 18, "a stat-down move on the player's first turn, the roll passed: -2")
  _, s = choose(b, { "GROWL" }, F.SETUP, bytes({ 10 }))
  eq(s[1], 20, "and the roll failed: 0")
  b:volatile(b.player).turnsTaken = 1
  _, s = choose(b, { "GROWL" }, F.SETUP, bytes({ 200 }))
  eq(s[1], 22, "later: +2")
  local ghost = battle({ enemy = mon({ types = { "GHOST" } }), player = mon({}) })
  _, s = choose(ghost, { "CURSE" }, F.SETUP, bytes({ 200 }))
  eq(s[1], 20, "Ghost Curse is not a stat move")
end

-- ---------------------------------------------- Aggressive, Risky, Status
do
  local b = battle({ enemy = mon({}), player = mon({ hp = 30, types = { "FIRE" } }) })
  local _, s = choose(b, { "WATER_GUN", "TACKLE", "EARTHQUAKE" }, F.AGGRESSIVE)
  -- damages 20, 20, 50: Earthquake the strongest
  eq(s[3], 20, "Aggressive leaves the strongest")
  eq(s[1], 21, "and discourages the rest")
  _, s = choose(b, { "WATER_GUN", "EARTHQUAKE" }, F.RISKY)
  eq(s[2], 15, "Risky: a KO (50 > 30) is -5")
  eq(s[1], 20, "not a KO")
  -- Hard at one badge (physical-special plan, PR 2): a special attacker
  -- with a physical and a special attack of the same power and type uses
  -- the special one, a physical attacker the physical one.
  local hard1 = Ai.withBadges(0, 1, Ai.HARD_BADGE_LAYERS)
  -- A stand-in for the cart's damage that reads the side, as Rules does.
  local savedRules = Ai.Rules
  Ai.Rules = { damage = function(c)
    local stats = c.user.stats
    local attack = c.move.category == "PHYSICAL" and stats.attack or stats.specialAttack
    return math.floor(c.move.power * attack / 100)
  end }
  local function sided(attack, specialAttack)
    return battle({ enemy = mon({ stats = { hp = 100, attack = attack, defense = 50, speed = 50,
      specialAttack = specialAttack, specialDefense = 50 } }), player = mon({}) })
  end
  _, s = choose(sided(40, 120), { "THUNDERPUNCH", "DISCHARGE" }, hard1)
  check(s[2] < s[1], ("Hard, 1 badge, a special attacker: Discharge over ThunderPunch (%d, %d)"):format(s[1], s[2]))
  _, s = choose(sided(120, 40), { "THUNDERPUNCH", "DISCHARGE" }, hard1)
  check(s[1] < s[2], ("Hard, 1 badge, a physical attacker: ThunderPunch over Discharge (%d, %d)"):format(s[1], s[2]))
  Ai.Rules = savedRules
  local exact = battle({ enemy = mon({}), player = mon({ hp = 50 }) })
  _, s = choose(exact, { "EARTHQUAKE" }, F.RISKY)
  eq(s[1], 20, "damage equal to the HP is no KO (`jr nc`)")
  local full = battle({ enemy = mon({ hp = 100 }), player = mon({ hp = 10 }) })
  _, s = choose(full, { "EXPLOSION" }, F.RISKY)
  eq(s[1], 20, "Explosion at full HP is never Risky's")
  local limber = battle({ enemy = mon({}), player = mon({}), playerAbility = "LIMBER" })
  _, s = choose(limber, { "THUNDER_WAVE", "HYPNOSIS" }, F.STATUS)
  eq(s[1], 30, "Status: Thunder Wave into Limber")
  eq(s[2], 20, "Hypnosis is fine")
  local steel = battle({ enemy = mon({}), player = mon({ types = { "STEEL" } }) })
  _, s = choose(steel, { "TOXIC" }, F.STATUS)
  eq(s[1], 30, "Toxic into a Steel type (immune by matchup)")
  local sub = battle({ enemy = mon({}), player = mon({}), pv = { substitute = 20 } })
  _, s = choose(sub, { "HYPNOSIS" }, F.STATUS)
  eq(s[1], 30, "a status move into a Substitute")
end

-- ------------------------------------------- Opportunist and Cautious
do
  local b = battle({ enemy = mon({ hp = 20 }), player = mon({}) })
  local _, s = choose(b, { "GROWL", "AGILITY", "TACKLE" }, F.OPPORTUNIST)
  eq(s[1], 21, "Opportunist below a quarter: Growl +1")
  eq(s[2], 21, "Agility +1")
  eq(s[3], 20, "a hit stays")
  local c = battle({ enemy = mon({}), player = mon({}) })
  _, s = choose(c, { "LEECH_SEED", "TACKLE" }, F.CAUTIOUS, bytes({ 100 }))
  eq(s[1], 21, "Cautious: Leech Seed, even on the first turn (the count is already 1)")
  _, s = choose(c, { "LEECH_SEED", "TACKLE" }, F.CAUTIOUS, bytes({ 240 }))
  eq(s[1], 20, "unless the 90% roll misses")
end

-- ------------------------------------------ 3.3.0's Armor Tail, Mega Sol
do
  local function smart(o, moves)
    o.enemy, o.player = o.enemy or mon({}), mon({})
    local _, s = choose(battle(o), moves, F.SMART)
    return s
  end
  local priority = { "QUICK_ATTACK", "SUCKER_PUNCH" }
  local s = smart({ playerAbility = "ARMOR_TAIL" }, priority)
  eq(s[1], 30, "a priority move into Armor Tail is dismissed")
  eq(s[2], 30, "and Sucker Punch, which has an effect of its own")
  s = smart({ playerAbility = "ARMOR_TAIL", enemyAbility = "MOLD_BREAKER" }, priority)
  eq(s[1], 20, "Mold Breaker gets the priority move through")
  eq(s[2], 20, "and Sucker Punch")
  local function heal(weather, ability)
    return smart({ enemy = mon({ hp = 50, maxHp = 90 }), weather = weather, enemyAbility = ability },
      { "HEALINGLIGHT" })[1]
  end
  eq(heal(), 20, "Healing Light with no weather: Roost's score")
  eq(heal("sun"), 19, "in the sun: -1")
  eq(heal("rain"), 21, "in the rain: +1")
  eq(heal(nil, "MEGA_SOL"), 19, "Mega Sol makes its own sun")
  eq(heal("rain", "MEGA_SOL"), 19, "also in the rain")
  local beam = { "SOLAR_BEAM", "SUNNY_DAY" }
  eq(smart({}, beam)[1], 22, "Solar Beam waits for the Sunny Day beside it")
  eq(smart({ enemyAbility = "MEGA_SOL" }, beam)[1], 20, "with Mega Sol it does not need it")
end

-- ----------------------------------------------------------- AI_Smart
do
  -- Rollout: 79% to greatly encourage when nothing is against it
  local b = battle({ enemy = mon({}), player = mon({}) })
  local _, s = choose(b, { "ROLLOUT" }, F.SMART, bytes({ 10 }))
  eq(s[1], 18, "Rollout, nothing against it: -2")
  local par = battle({ enemy = mon({ status = "paralyze" }), player = mon({}) })
  _, s = choose(par, { "ROLLOUT" }, F.SMART, bytes({ 200 }))
  eq(s[1], 21, "Rollout while paralyzed: +1 (80%)")
  -- Attract on the player's first turn
  local a = battle({ enemy = mon({}), player = mon({}) })
  _, s = choose(a, { "ATTRACT" }, F.SMART, bytes({ 10 }))
  eq(s[1], 19, "Attract on the first turn: -1")
  a:volatile(a.player).turnsTaken = 3
  _, s = choose(a, { "ATTRACT" }, F.SMART, bytes({ 200 }))
  eq(s[1], 21, "later: +1")
  -- Roost by HP
  local function roost(hp)
    local r = battle({ enemy = mon({ hp = hp, maxHp = 90 }), player = mon({}) })
    local _, sc = choose(r, { "ROOST" }, F.SMART)
    return sc[1]
  end
  eq(roost(20), 18, "Roost under a third: -2")
  eq(roost(40), 19, "a third to half: -1")
  eq(roost(50), 20, "half to two thirds: 0")
  eq(roost(70), 22, "above two thirds: +2")
  -- the weather move
  local w = battle({ enemy = mon({}), player = mon({}), weather = "sun" })
  _, s = choose(w, { "RAIN_DANCE" }, F.SMART)
  eq(s[1], 18, "Rain Dance in the sun at high HP: -2")
  local w2 = battle({ enemy = mon({ hp = 40 }), player = mon({}) })
  _, s = choose(w2, { "RAIN_DANCE" }, F.SMART)
  eq(s[1], 21, "no weather, under half: -1 +2")
  -- Toxic and Leech Seed
  local t = battle({ enemy = mon({}), player = mon({ hp = 40 }) })
  _, s = choose(t, { "TOXIC", "LEECH_SEED" }, F.SMART)
  eq(s[1], 21, "Toxic into a foe under half: +1")
  -- Agility when already faster
  local f = battle({ enemy = mon({ speed = 90 }), player = mon({ speed = 40 }) })
  _, s = choose(f, { "AGILITY" }, F.SMART)
  eq(s[1], 30, "Agility when already faster is dismissed")
  f.trickRoom = 3
  _, s = choose(f, { "AGILITY" }, F.SMART)
  eq(s[1], 20, "not under Trick Room")
  -- Protect, used last turn
  local p = battle({ enemy = mon({}), player = mon({}), ev = { protectCount = 1 } })
  _, s = choose(p, { "PROTECT" }, F.SMART, bytes({ 200 }))
  eq(s[1], 23, "Protect twice: +1 +2")
  -- Fly into Protect shown
  local fl = battle({ enemy = mon({}), player = mon({}), pv = { usedMoves = { "PROTECT" } } })
  _, s = choose(fl, { "FLY" }, F.SMART)
  eq(s[1], 30, "a two-turn move into a shown Protect is dismissed")
  -- Earthquake on a predicted Dig: enemy slower, the coin passes
  local eqb = battle({ enemy = mon({ speed = 10 }), player = mon({ speed = 90 }), pv = { lastMove = "DIG" } })
  _, s = choose(eqb, { "EARTHQUAKE" }, F.SMART, bytes({ 200 }))
  eq(s[1], 19, "Earthquake on the player's Dig: -1")
  -- Explosion when it is the last mon and the player is not
  local ex = battle({ enemy = mon({ hp = 10 }), player = mon({}), party = { mon({}), mon({}) } })
  ex.player = ex.party[1]
  ex.vol[ex.player] = {}
  _, s = choose(ex, { "EXPLOSION" }, F.SMART)
  eq(s[1], 23, "Explosion as the last mon against a bench: +3")
end

-- --------------------------------------------- the switch score (6b's)
do
  local b = battle({ enemy = mon({ types = { "FIRE" }, moves = { { id = "EMBER" } } }),
    player = mon({ types = { "WATER" } }), pv = { usedMoves = { "WATER_GUN" } } })
  -- the player's Water Gun is 2x on Fire (-1), the enemy's Ember 0.5x (+1)
  eq(Ai.matchupScore(b, b.enemy, { "FIRE" }, b.enemy.moves), 8, "Fire against Water: 10 - 1 - 1")
  local ground = mon({ types = { "GROUND" }, moves = { { id = "EARTHQUAKE" } } })
  b.enemyParty = { b.enemy, ground }
  local active, best, index = Ai.switchScores(b)
  eq(active, 8, "the active mon's score")
  -- Water Gun 1x on Ground (0), plus the player's Water type 1x; EQ on Water 1x (0)
  eq(best, 10, "Ground on the bench: 10")
  eq(index, 2, "its slot")
end

-- ------------------------------------------------ switching (PR 6b)
do
  local fire = mon({ types = { "FIRE" }, moves = { { id = "EMBER" } } })
  local ground = mon({ types = { "GROUND" }, moves = { { id = "EARTHQUAKE" } } })
  local b = battle({ enemy = fire, player = mon({ types = { "WATER" } }), enemyParty = { fire, ground },
    pv = { usedMoves = { "WATER_GUN" } },
    trainer = { attributes = { 0, 0, 25, 0, 0, Ai.SWITCH_SOMETIMES, 0 }, items = {} } })
  -- active 8, Ground 10: 10 - 8 + 7 = 9, a little improvement ($10)
  local w, i = Ai.wantsSwitch(b)
  eq(w, 0x10, "a little better on the bench: $10")
  eq(i, 2, "to the Ground type")
  eq(Ai.maybeSwitch(b, rolls({ 40 })), 2, "Sometimes at $10: switches under 20% - 1")
  eq(Ai.maybeSwitch(b, rolls({ 60 })), nil, "and stays above it")
  b:volatile(b.enemy).perish = 1
  w = Ai.wantsSwitch(b)
  eq(w, 0x30, "Perish 1 with a bench score of 8 or more: $30")
  eq(Ai.maybeSwitch(b, rolls({ 40 })), nil, "Sometimes at $30 stays under 20% - 1")
  eq(Ai.maybeSwitch(b, rolls({ 60 })), 2, "and switches above it")
  b:volatile(b.enemy).perish = nil
  b:volatile(b.enemy).wrapCount = 3
  eq(Ai.maybeSwitch(b, rolls({ 0 })), nil, "a wrap holds it")
  b:volatile(b.enemy).wrapCount = nil
  b.trainer.attributes[6] = 0
  eq(Ai.maybeSwitch(b, rolls({ 0 })), nil, "no switch style, no switch")
end

-- ------------------------- the switch decided before the player's (playtest)
do
  local fire = mon({ types = { "FIRE" }, moves = { { id = "EMBER" } } })
  local ground = mon({ types = { "GROUND" }, moves = { { id = "EARTHQUAKE" } } })
  local b = battle({ enemy = fire, player = mon({ types = { "GRASS" } }), enemyParty = { fire, ground },
    trainer = { attributes = { 0, 0, 25, 0, 0, Ai.SWITCH_SOMETIMES, 0 }, items = {} } })
  -- Fire against the Grass that is out: no reason to switch.
  Ai.decideSwitch(b, rolls({ 0, 0, 0 }))
  check(b.cartSwitchDecided and b.cartSwitchDecided.first == false, "decided on the Pokemon that was out: stay")
  -- The player switches to a Water type; the trainer keeps its decision.
  b.player = mon({ types = { "WATER" } })
  b.vol[b.player] = { }
  b.pv = { usedMoves = { "WATER_GUN" } }
  eq(Ai.switchOrItem(b, rolls({ 0, 0, 0 })), false, "the player's switch does not make it switch")
  eq(b.cartSwitchDecided, nil, "the decision is used once")
  local asked = Ai.switchOrItem(b, rolls({ 0, 0, 0 }))
  eq(type(asked) == "table" and asked.kind, "switch", "asked after the switch, it would have switched")
end

-- ------------------------- the move decided before the player's item (playtest)
do
  local fire = mon({ types = { "FIRE" }, moves = { { id = "HYPNOSIS" }, { id = "EMBER" } } })
  local b = battle({ enemy = fire, player = mon({ types = { "GRASS" } }), enemyParty = { fire },
    trainer = { attributes = { 0, 0, 25, 0, 0, 0, 0 }, items = {} } })
  -- The player is asleep: the trainer would not put it to sleep again.
  local asleep = true
  local asked = 0
  local FakeBattle = { enemyMove = function(self) asked = asked + 1; return asleep and "EMBER" or "HYPNOSIS" end }
  local FakeState = { useItemBody = function(self) asleep = false; return "used" end }
  Ai.patchItemTurn(FakeBattle, FakeState)
  b.enemyMove = FakeBattle.enemyMove
  eq(FakeState.useItemBody({ battle = b }), "used", "the item is used")
  eq(asked, 1, "the trainer chose before the item applied")
  eq(b:enemyMove(), "EMBER", "and keeps that choice once the sleep is cured")
  eq(b:enemyMove(), "HYPNOSIS", "used once: the next turn chooses again")
  b.wild = true
  check(not Ai.decideBeforeItem(b), "a wild battle chooses at its own time")
end

-- ------------------ every move fails for sure: switch out (playtest)
do
  -- A Normal-type with Thunder Wave, Attract and Tackle against a paralyzed
  -- Ghost of its own gender: nothing works.
  local stuck = mon({ types = { "NORMAL" }, gender = "male",
    moves = { { id = "THUNDER_WAVE", pp = 5 }, { id = "ATTRACT", pp = 5 }, { id = "TACKLE", pp = 5 } } })
  local same = mon({ types = { "NORMAL" }, gender = "male", moves = { { id = "TACKLE", pp = 5 } } })
  local fire = mon({ types = { "FIRE" }, moves = { { id = "EMBER", pp = 5 } } })
  local ghost = mon({ types = { "GHOST" }, gender = "male", status = "paralysis" })
  local b = battle({ enemy = stuck, player = ghost, enemyParty = { stuck, same, fire },
    trainer = { attributes = { 0, 0, 25, 0, 0, 0, 0 }, items = {} } })
  check(Ai.surelyFails(b, stuck, DEFS.TACKLE, "TACKLE"), "Tackle into a Ghost fails")
  check(Ai.surelyFails(b, stuck, DEFS.THUNDER_WAVE, "THUNDER_WAVE"), "Thunder Wave on a paralyzed target fails")
  check(Ai.surelyFails(b, stuck, DEFS.ATTRACT, "ATTRACT"), "Attract on the same gender fails")
  check(Ai.nothingWorks(b, stuck), "nothing works")
  check(Ai.nothingWorks(b, same), "nor for the bench Normal-type")
  eq(Ai.stuckSwitch(b), 3, "the Fire-type comes in")
  eq(Ai.maybeSwitch(b, rolls({ 255, 255 })), 3, "whatever the class's switch style (none here)")
  -- One move that may work: it stays.
  ghost.status = nil
  check(not Ai.nothingWorks(b, stuck), "Thunder Wave works on a healthy target")
  eq(Ai.stuckSwitch(b), nil, "no switch")
  ghost.status = "paralysis"
  stuck.moves[4] = { id = "SWORDS_DANCE", pp = 5 }
  eq(Ai.stuckSwitch(b), nil, "a boost still does something: no switch")
  stuck.moves[4] = nil
  -- No bench that works, a dead bench, a wild battle, a lock: nothing.
  fire.hp = 0
  eq(Ai.stuckSwitch(b), nil, "only useless Pokemon left: it stays")
  fire.hp = fire.maxHp
  b:volatile(stuck).rampageMove, b:volatile(stuck).rampageTurns = "TACKLE", 2
  eq(Ai.stuckSwitch(b), nil, "locked into a rampage: the engine's")
  b:volatile(stuck).rampageMove, b:volatile(stuck).rampageTurns = nil, nil
  b.wild = true
  eq(Ai.stuckSwitch(b), nil, "never in a wild battle")
end

-- ------------------- a trainer's Full Heal clears the HUD tag (playtest)
do
  local events, vol = {}, {}
  local enemy = { status = "sleep", statusTurns = 4 }
  local FakeBattle = {
    enemyUseItem = function(self, item)
      if not item then return false end
      if item == "FULL_HEAL" then self.enemy.status = nil end
      self:emit({ kind = "message", text = "used " .. item })
      return true
    end,
  }
  Ai.patchEnemyItemCure(FakeBattle)
  local b = { enemy = enemy,
    emit = function(_, e) events[#events + 1] = e end,
    volatile = function(_, m) vol[m] = vol[m] or {} return vol[m] end,
    sideOf = function() return "enemy" end }
  vol[enemy] = { nightmare = true }
  check(FakeBattle.enemyUseItem(b, "FULL_HEAL"), "the Full Heal is used")
  eq(#events, 2, "its line, then the status event")
  eq(events[2] and events[2].kind, "status", "a status event")
  eq(events[2] and events[2].side, "enemy", "on the enemy's side")
  eq(events[2] and events[2].status, nil, "clearing the tag")
  eq(enemy.statusTurns, nil, "the sleep counter cleared")
  eq(vol[enemy].nightmare, nil, "Nightmare cleared")
  events = {}
  enemy.status = "sleep"
  check(FakeBattle.enemyUseItem(b, "X_ATTACK"), "an X item")
  eq(#events, 1, "no status event when nothing was cured")
  eq(FakeBattle.enemyUseItem(b, nil), false, "no item, nothing")
end

-- ------------------------------- AIChooseMove's lock pretence (phase 7)
do
  local fire = mon({ types = { "FIRE" }, moves = { { id = "EMBER", pp = 5 }, { id = "GROWL", pp = 5 } } })
  local ground = mon({ types = { "GROUND" }, moves = { { id = "EARTHQUAKE" } } })
  local b = battle({ enemy = fire, player = mon({ types = { "WATER" } }), enemyParty = { fire, ground },
    pv = { usedMoves = { "WATER_GUN" } },
    trainer = { attributes = { 0, 0, 25, 0, 0, Ai.SWITCH_SOMETIMES, 0 }, items = {} } })
  local want = "EMBER"
  function b:enemyMove() return want end
  function b:moveDisabled(_, id) return id ~= "GROWL" end
  eq(Ai.lockedSwitch(b, rolls({ 60 })), nil, "no lock, no pretence")
  b:volatile(fire).encore = "GROWL"
  eq(Ai.lockedSwitch(b, rolls({ 60 })), 2, "Encore on Growl, Ember wanted: Perish 1's $30 switches")
  eq(b:volatile(fire).perish, nil, "the pretence leaves no Perish count")
  eq(b:volatile(fire).encore, "GROWL", "and the Encore back")
  eq(Ai.lockedSwitch(b, rolls({ 40 })), nil, "under 20% - 1 it stays")
  want = "GROWL"
  eq(Ai.lockedSwitch(b, rolls({ 60 })), nil, "the Encored move wanted: nothing")
  b:volatile(fire).encore = nil
  fire.heldEffect, fire.item = "HELD_CHOICE", "CHOICE_BAND"
  b:volatile(fire).cartChoiceSlot = 2
  want = "EMBER"
  eq(Ai.lockedSwitch(b, rolls({ 60 })), 2, "a Choice lock on Growl, Ember wanted: the switch")
  eq(b:volatile(fire).cartChoiceSlot, 2, "the lock back")
  b:volatile(fire).chargeMove = "SOLAR_BEAM"
  eq(Ai.lockedSwitch(b, rolls({ 60 })), nil, "nothing mid-charge")
end

-- --------------------- CheckEnemyLockedIn: no item or switch mid-Dig (playtest)
do
  local digger = mon({ hp = 20, level = 30, types = { "GROUND" }, moves = { { id = "EARTHQUAKE" } } })
  local fire = mon({ level = 20, types = { "FIRE" }, moves = { { id = "EMBER" } } })
  local b = battle({ enemy = digger, player = mon({ types = { "WATER" } }), enemyParty = { digger, fire },
    pv = { usedMoves = { "WATER_GUN" } },
    trainer = { attributes = { 0, 0, 25, 0, 0, Ai.CONTEXT_USE, 0 }, items = { "SUPER_POTION" } } })
  local used
  b.enemyUseItem = function(_, id) used = id return true end
  b:volatile(digger).chargeMove, b:volatile(digger).vanished = "DIG", true
  check(Ai.enemyLockedIn(b), "underground with Dig: locked in")
  eq(Ai.switchOrItem(b, rolls({ 0, 0, 0 })), false, "no potion while underground: Dig comes out this turn")
  eq(used, nil, "the potion stays in the bag")
  Ai.decideSwitch(b, rolls({ 0, 0, 0 }))
  eq(b.cartSwitchDecided, nil, "nor a switch decided before the player's")
  for _, lock in ipairs({ { recharge = true }, { bideTurns = 2, bideMove = "BIDE" }, { rolloutLock = "ROLLOUT" },
      { rampageMove = "THRASH", rampageTurns = 1 } }) do
    b.vol[digger] = lock
    check(Ai.enemyLockedIn(b), "locked in: " .. next(lock))
    eq(Ai.switchOrItem(b, rolls({ 0, 0, 0 })), false, "and no item or switch: " .. next(lock))
  end
  b.vol[digger] = { rampageMove = "THRASH", rampageTurns = 0 }
  check(not Ai.enemyLockedIn(b), "a spent Thrash does not lock")
  b.vol[digger] = {}
  eq(Ai.switchOrItem(b, rolls({ 0, 0, 0 })), true, "free again, the low mon takes its potion")
  eq(used, "SUPER_POTION", "the potion")
end

-- ------------------------------------------------------ items (PR 6b)
do
  local function itemBattle(hp, byte, items, extra)
    local e = mon({ hp = hp, level = 30 })
    local o = { enemy = e, player = mon({}), enemyParty = { e, mon({ level = 20 }) },
      trainer = { attributes = { 0, 0, 25, 0, 0, byte, 0 }, items = items } }
    for k, v in pairs(extra or {}) do o[k] = v end
    return battle(o)
  end
  local ctx = Ai.CONTEXT_USE
  eq(Ai.tryItem(itemBattle(60, ctx, { "SUPER_POTION" }), rolls({})), nil, "context: no potion above half")
  eq(Ai.tryItem(itemBattle(20, ctx, { "SUPER_POTION" }), rolls({})), "SUPER_POTION", "context: a potion at a quarter")
  eq(Ai.tryItem(itemBattle(40, ctx, { "SUPER_POTION" }), rolls({ 10 })), "SUPER_POTION",
    "context: between, under 20% - 1")
  eq(Ai.tryItem(itemBattle(40, ctx, { "SUPER_POTION" }), rolls({ 100 })), nil, "and not above it")
  local low = itemBattle(20, ctx, { "SUPER_POTION" })
  low.enemyParty[2].level = 40
  eq(Ai.tryItem(low, rolls({})), nil, "only the highest-level mon gets an item")
  eq(Ai.tryItem(itemBattle(100, 0, { "X_ATTACK" }), rolls({ 0 })), nil,
    "an X item without ALWAYS_USE is never used (the turn count is already 1)")
  eq(Ai.tryItem(itemBattle(100, Ai.ALWAYS_USE, { "X_ATTACK" }), rolls({ 10 })), "X_ATTACK",
    "ALWAYS_USE: an X item under 20% - 1")
  local sleepy = itemBattle(100, ctx, { "FULL_HEAL" })
  sleepy.enemy.status = "sleep"
  eq(Ai.tryItem(sleepy, rolls({})), "FULL_HEAL", "context: Full Heal on sleep")
  local burnt = itemBattle(100, ctx, { "FULL_HEAL" })
  burnt.enemy.status = "burn"
  eq(Ai.tryItem(burnt, rolls({})), nil, "context: not on a burn")
  -- the X item's +2 through the battle
  local xb = itemBattle(100, Ai.ALWAYS_USE, { "X_ATTACK" })
  local used, raised = nil, nil
  function xb:enemyUseItem(id) used = id return true end
  function xb:changeStage(_m, stat, n) raised = stat .. n end
  check(Ai.useItem(xb, "X_ATTACK") and used == "X_ATTACK" and raised == "attack2", "X Attack: +2 Attack")
end

-- ------------------------------------- the battle AI audit, PR 1: fails
do
  local trainer = { class = 4, attributes = { 0, 0, 25, 0, 0, 0, 0 }, items = {} }
  local function tb(o) o.trainer = o.trainer or trainer return battle(o) end
  -- Teleport fails in every trainer battle, bench or not.
  local bench = tb({ enemy = mon({}), player = mon({}), enemyParty = { mon({}), mon({}) } })
  bench.enemy = bench.enemyParty[1]
  bench.vol[bench.enemy] = {}
  local _, s = choose(bench, { "TELEPORT" }, F.BASIC)
  eq(s[1], 30, "Teleport in a trainer battle is dismissed even with a bench")
  -- Disable and Encore need a move the player has used.
  local fresh = tb({ enemy = mon({}), player = mon({}) })
  _, s = choose(fresh, { "DISABLE", "ENCORE" }, F.BASIC)
  eq(s[1], 30, "Disable on a Pokemon that has not moved is dismissed")
  eq(s[2], 30, "and Encore")
  local moved = tb({ enemy = mon({}), player = mon({}), pv = { lastMove = "TACKLE" } })
  _, s = choose(moved, { "DISABLE", "ENCORE" }, F.BASIC)
  eq(s[1], 20, "Disable after a move is left")
  eq(s[2], 20, "and Encore")
  -- Belly Drum at half HP or less, or at +6.
  local half = tb({ enemy = mon({ hp = 50 }), player = mon({}) })
  _, s = choose(half, { "BELLY_DRUM" }, F.BASIC)
  eq(s[1], 30, "Belly Drum at half HP is dismissed")
  local six = tb({ enemy = mon({}), player = mon({}), es = { attack = 6 } })
  _, s = choose(six, { "BELLY_DRUM" }, F.BASIC)
  eq(s[1], 30, "Belly Drum at +6 is dismissed")
  local drum = tb({ enemy = mon({ hp = 51 }), player = mon({}) })
  _, s = choose(drum, { "BELLY_DRUM" }, F.BASIC)
  eq(s[1], 20, "Belly Drum above half HP is left")
  -- Substitute at a quarter HP or less.
  local quarter = tb({ enemy = mon({ hp = 25 }), player = mon({}) })
  _, s = choose(quarter, { "SUBSTITUTE" }, F.BASIC)
  eq(s[1], 30, "Substitute at a quarter HP is dismissed")
  -- An immune only attack is no "strongest" and Aggressive dismisses it.
  local ghost = tb({ enemy = mon({}), player = mon({ types = { "GHOST" } }) })
  _, s = choose(ghost, { "TACKLE", "GROWL" }, F.AGGRESSIVE)
  eq(s[1], 30, "an immune only attack is dismissed by Aggressive")
  local normal = tb({ enemy = mon({}), player = mon({ types = { "NORMAL" } }) })
  _, s = choose(normal, { "LICK", "TACKLE", "WATER_GUN" }, F.AGGRESSIVE)
  eq(s[1], 30, "an immune attack beside others: dismissed")
  _, s = choose(normal, { "LICK", "TACKLE" }, F.BASIC)
  eq(s[1], 30, "Basic: an immune attack in a trainer battle is dismissed from no badges")
  eq(s[2], 20, "a touching one is left")
  local wildLick = battle({ enemy = mon({}), player = mon({ types = { "NORMAL" } }), wild = true })
  _, s = choose(wildLick, { "LICK" }, F.BASIC)
  eq(s[1], 20, "not in a wild battle")
  -- Mirror Coat is not the strongest attack; Counter neither.
  local wob = tb({ enemy = mon({}), player = mon({}) })
  _, s = choose(wob, { "MIRROR_COAT", "COUNTER", "TACKLE" }, F.AGGRESSIVE)
  eq(s[1], 20, "Aggressive leaves Mirror Coat alone")
  eq(s[2], 20, "and Counter")
  eq(s[3], 20, "Tackle is the strongest")
  -- REFLECT (no flag): Counter and Mirror Coat by their own category.
  local reflect = Ai.reflectRecord()
  registry.REFLECT = reflect
  local none = tb({ enemy = mon({}), player = mon({}) })
  _, s = choose(none, { "MIRROR_COAT" }, F.BASIC)
  eq(s[1], 21, "Mirror Coat with no special attack shown: +1")
  local sp = tb({ enemy = mon({}), player = mon({}),
    pv = { lastMove = "WATER_GUN", usedMoves = { "WATER_GUN" } } })
  _, s = choose(sp, { "MIRROR_COAT" }, F.BASIC, bytes({}, 200))
  eq(s[1], 19, "Mirror Coat after a special attack: -1 past the roll")
  _, s = choose(sp, { "COUNTER" }, F.BASIC, bytes({}, 200))
  eq(s[1], 21, "Counter against a special attacker: +1")
  _, s = choose(sp, { "COUNTER", "MIRROR_COAT" }, F.BASIC, bytes({}, 200))
  eq(s[1], 22, "both in the set: Counter +1 more after a special hit")
  eq(s[2], 19, "Mirror Coat -1")
  local ph = tb({ enemy = mon({}), player = mon({}),
    pv = { lastMove = "TACKLE", usedMoves = { "WATER_GUN", "TACKLE" } } })
  _, s = choose(ph, { "MIRROR_COAT" }, F.BASIC, bytes({}, 200))
  eq(s[1], 20, "Mirror Coat after a physical hit, one special shown: no change")
  local wild = battle({ enemy = mon({}), player = mon({}), wild = true })
  _, s = choose(wild, { "MIRROR_COAT" }, F.BASIC)
  eq(s[1], 20, "REFLECT: trainer battles only")
  registry.REFLECT = nil
  -- Encore and Disable read the last move, not this turn's choice.
  local enc = tb({ enemy = mon({ speed = 90 }), player = mon({ speed = 10 }), pending = "SWORDS_DANCE",
    pv = { lastMove = "TACKLE" } })
  _, s = choose(enc, { "ENCORE" }, F.SMART, bytes({}, 200))
  eq(s[1], 23, "Encore reads the last move (Tackle), not this turn's Swords Dance")
  local enc2 = tb({ enemy = mon({ speed = 90 }), player = mon({ speed = 10 }), pv = { lastMove = "SWORDS_DANCE" } })
  _, s = choose(enc2, { "ENCORE" }, F.SMART, bytes({}, 200))
  eq(s[1], 18, "Encore after a shown Swords Dance: -2")
end

-- Triple Kick's kicks in the damage the AI reads (boss-sets touch-up,
-- PR 2): the stand-in halves the power it is handed.
do
  local b = battle({ enemy = mon({}), player = mon({}) })
  local axel = { id = "TRIPLE_AXEL", power = 20, accuracy = 90, type = "ICE", effect = "EFFECT_TRIPLE_KICK" }
  local kick = { id = "TRIPLE_KICK", power = 30, accuracy = 90, type = "FIGHTING", effect = "EFFECT_TRIPLE_KICK" }
  eq(Ai.damage(b, b.enemy, b.player, axel, "TRIPLE_AXEL"), math.floor(20 * 5.23 / 2),
    "Triple Axel: 1 + 2a + 3a^2 kicks of 20")
  eq(Ai.damage(b, b.enemy, b.player, kick, "TRIPLE_KICK"), math.floor(30 * 10 / 3 / 2), "Triple Kick: 10/3 kicks")
  local sl = battle({ enemy = mon({}), player = mon({}), enemyAbility = "SKILL_LINK" })
  eq(Ai.damage(sl, sl.enemy, sl.player, axel, "TRIPLE_AXEL"), 60, "Skill Link: all three, 6 times 20")
  -- A two-turn attack without a Power Herb: half its hit.
  local force = { id = "PHANTOM_FORCE", power = 90, type = "GHOST", effect = "EFFECT_FLY" }
  eq(Ai.damage(b, b.enemy, b.player, force, "PHANTOM_FORCE"), 22, "Phantom Force, no herb: half of 45")
  eq(Ai.damage(b, b.player, b.enemy, force, "PHANTOM_FORCE"), 45, "the player's own: its full hit")
  local herb = battle({ enemy = mon({ heldEffect = "HELD_POWER_HERB", item = "POWER_HERB" }), player = mon({}) })
  eq(Ai.damage(herb, herb.enemy, herb.player, force, "PHANTOM_FORCE"), 45, "with its Power Herb: one turn")
end

Damage.typeMultiplier = typeMultiplier
print(("polished_cart_ai_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
