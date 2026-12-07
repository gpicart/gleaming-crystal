-- Polished's battle rules (cart/runtime/battle/Damage.lua and Rules.lua,
-- phase 4, PR 2).  The expected numbers are worked out here by hand from
-- Polished 3.2.3's damagecalc, stab, damagevariation, checkhit, critical,
-- CheckTurn and GetSpeed, not by calling the module.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Damage = require("cart.runtime.battle.Damage")
local Rules = require("cart.runtime.battle.Rules")
local Identity = require("cart.runtime.battle.Identity")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq
local function fixed(v) return function() return v end end

-- ------------------------------------------------------------ the formula
-- Level 50, power 80, Attack 120, Defense 100:
--   floor(50 * 2 / 5) + 2 = 22; 22 * 80 * 120 = 211200; / 100 = 2112;
--   / 50 = 42; + 2 = 44.  Neutral, no STAB: 44 * 16 / 16 = 44; the roll at
--   100 (random 15) keeps 44.
local function hit(o)
  local base = { level = 50, power = 80, category = "physical", attack = 120, defense = 100,
    moveType = "NORMAL", attackerTypes = { "WATER" }, defenderTypes = { "NORMAL" }, matchups = {},
    random = fixed(15) }
  for k, v in pairs(o or {}) do base[k] = v end
  return Damage.calc(base)
end
local MATCHUPS = {
  { attacker = "FIRE", defender = "GRASS", multiplier = 20 },
  { attacker = "FIRE", defender = "BUG", multiplier = 20 },
  { attacker = "FIRE", defender = "WATER", multiplier = 5 },
  { attacker = "FIRE", defender = "ROCK", multiplier = 5 },
  { attacker = "NORMAL", defender = "GHOST", multiplier = 0 },
}

eq(hit(), 44, "the base hit")
eq(hit({ attackerTypes = { "NORMAL" } }), 66, "STAB: the byte 16 + 8 = 24, 44 * 24 / 16")
eq(hit({ moveType = "FIRE", defenderTypes = { "GRASS" }, matchups = MATCHUPS }), 88, "super effective: byte 32")
eq(hit({ moveType = "FIRE", defenderTypes = { "GRASS", "BUG" }, matchups = MATCHUPS }), 176, "4x: byte 64")
eq(hit({ moveType = "FIRE", attackerTypes = { "FIRE" }, defenderTypes = { "GRASS" }, matchups = MATCHUPS }), 132,
  "STAB on 2x: byte 48")
eq(hit({ moveType = "FIRE", defenderTypes = { "WATER" }, matchups = MATCHUPS }), 22, "resisted: byte 8")
eq(hit({ moveType = "FIRE", defenderTypes = { "WATER", "ROCK" }, matchups = MATCHUPS }), 11, "quarter: byte 4")
local immune, immuneInfo = hit({ defenderTypes = { "GHOST" }, matchups = MATCHUPS })
eq(immune, 0, "an immunity deals 0")
eq(immuneInfo.effectiveness, 0, "and reads as effectiveness 0")
local _, info2x = hit({ moveType = "FIRE", defenderTypes = { "GRASS" }, matchups = MATCHUPS })
eq(info2x.effectiveness, 20, "2x reads as 20")
local _, infoHalf = hit({ moveType = "FIRE", defenderTypes = { "WATER" }, matchups = MATCHUPS })
eq(infoHalf.effectiveness, 5, "0.5x reads as 5")
-- Weather: rain x1.5 Water and x0.5 Fire on the byte.
eq(hit({ moveType = "WATER", weather = "rain", attackerTypes = { "NORMAL" } }), 66, "rain: Water on byte 24")
eq(hit({ moveType = "WATER", weather = "sun", attackerTypes = { "NORMAL" } }), 22, "sun: Water on byte 8")
eq(hit({ moveType = "FIRE", weather = "sun" }), 66, "sun: Fire on byte 24")
eq(hit({ moveType = "FIRE", weather = "rain", attackerTypes = { "FIRE" } }), 33,
  "rain after STAB: 24 / 2 = 12, 44 * 12 / 16 = 33")
-- Critical: x1.5 on the running product.  211200 * 3 / 2 = 316800 -> 63 + 2.
eq(hit({ critical = true }), 65, "a critical is x1.5 inside the formula")
eq(hit({ critical = true, sniper = true }), 97, "Sniper: x2.25, 475200 -> 95 + 2")
-- Stages multiply the damage: +2 is 4/2, -1 is 2/3.
eq(hit({ attackStage = 2 }), 86, "Attack +2: 422400 -> 84 + 2")
eq(hit({ attackStage = -1 }), 30, "Attack -1: 140800 -> 28 + 2")
eq(hit({ attackStage = -1, critical = true }), 65, "a critical ignores the attacker's drop")
eq(hit({ attackStage = 2, critical = true }), 128, "but keeps its rise: 633600 -> 126 + 2")
eq(hit({ defenseStage = 1 }), 30, "Defense +1 is 2/3")
eq(hit({ defenseStage = -2 }), 86, "Defense -2 is 4/2")
eq(hit({ defenseStage = 1, critical = true }), 65, "a critical ignores the defender's rise")
eq(hit({ attackStage = -6 }), 12, "Attack -6 is 2/8: 52800 -> 10 + 2")
eq(hit({ attackStage = 6 }), 170, "Attack +6 is 8/2: 844800 -> 168 + 2")
-- Burn halves physical damage only.
eq(hit({ burned = true }), 23, "burned: 105600 -> 21 + 2")
eq(hit({ burned = true, category = "special" }), 44, "a burn leaves special moves alone")
-- Screens double the defence; a critical goes through (the hook drops it).
eq(hit({ screen = true }), 23, "Reflect: Defense 200, 1056 -> 21 + 2")
-- x1.5 defence boosts (Hail on Ice, Sandstorm on Rock, Metal Powder).
eq(hit({ defenseBoosts = 1 }), 30, "Defense x1.5 = 150: 1408 -> 28 + 2")
-- Thick Club / Light Ball double the stat.
eq(hit({ attackDoubled = true }), 86, "Attack x2 = 240: 422400 -> 84 + 2")
-- Type-boost item x1.2 after the critical: 253440 -> 50 + 2.
eq(hit({ itemMods = { { 6, 5 } } }), 52, "a type-boost item is x1.2")
-- The roll: 85 + random(16).  44 * 85 / 100 = 37.
eq(hit({ random = fixed(0) }), 37, "the lowest roll is 85%")
local _, rolled = hit({ random = fixed(7) })
eq(rolled.variation, 92, "the roll is 85 + 0..15")
-- Below 2 there is no roll; a hit never falls below 1.
eq(hit({ level = 1, power = 10, attack = 5, defense = 200, moveType = "FIRE", defenderTypes = { "WATER", "ROCK" },
  matchups = MATCHUPS, random = fixed(0) }), 1, "a quarter of 2 is 1, not 0")
-- Struggle: no STAB and no matchup.
eq(hit({ skipStab = true, attackerTypes = { "NORMAL" }, defenderTypes = { "GHOST" }, matchups = MATCHUPS }), 44,
  "Struggle skips the type chart")
-- The doubling commands after the roll.
eq(hit({ finalMultiplier = 2 }), 88, "doubleminimizedamage doubles the rolled damage")
-- Truncation: both halved until they fit a byte.
local a, d = Damage.truncate(300, 260)
eq(a, 150, "TruncateHL_BC halves Attack")
eq(d, 130, "and Defense, together")
a, d = Damage.truncate(1000, 1)
eq(a, 250, "Attack 1000 needs two halvings")
eq(d, 1, "and Defense never falls below 1")
eq(hit({ power = 0 }), 0, "no power, no damage")

-- --------------------------------------------------------------- criticals
eq(Damage.criticalLevel({}), 0, "level 0")
eq(Damage.criticalLevel({ highCritical = true }), 1, "a CriticalHitMoves move: 1")
eq(Damage.criticalLevel({ focusEnergy = true }), 2, "Focus Energy or Dire Hit: +2")
eq(Damage.criticalLevel({ speciesItem = true }), 2, "Leek or Lucky Punch: 2")
eq(Damage.criticalLevel({ speciesItem = true, focusEnergy = true, highCritical = true }), 5, "they stack")
eq(Damage.criticalLevel({ criticalUpItem = true, superLuck = true }), 2, "Scope Lens and Super Luck +1 each")
eq(Damage.rollCritical(0, fixed(0)), true, "level 0: 0 of 24 is below 1")
eq(Damage.rollCritical(0, fixed(1)), false, "level 0: 1 is not")
eq(Damage.rollCritical(1, fixed(2)), true, "level 1: below 3")
eq(Damage.rollCritical(1, fixed(3)), false, "level 1: 3 is not")
eq(Damage.rollCritical(2, fixed(11)), true, "level 2: below 12")
eq(Damage.rollCritical(2, fixed(12)), false, "level 2: 12 is not")
eq(Damage.rollCritical(3, fixed(23)), true, "level 3 always")
eq(Damage.rollCritical(5, fixed(0), true), false, "Battle Armor and Shell Armor block it")
-- Over a fixed walk of the 24 values, level 1 gives 3 of 24.
local n = 0
for v = 0, 23 do if Damage.rollCritical(1, fixed(v)) then n = n + 1 end end
eq(n, 3, "level 1 is 3/24")
eq(Damage.validItem("LEEK", "FARFETCH_D"), true, "the Leek works for Farfetch'd")
eq(Damage.validItem("LEEK", "PIDGEY"), false, "and nobody else")

-- ---------------------------------------------------------------- accuracy
local function acc(o)
  local base = { accuracy = 100, random = fixed(0) }
  for k, v in pairs(o or {}) do base[k] = v end
  return Damage.accuracyValue(base)
end
eq(acc(), 100, "100% stays 100")
eq(acc({ accuracyStage = -1 }), 75, "accuracy -1 is 3/4")
eq(acc({ evasionStage = 1 }), 75, "evasion +1 is 3/4")
eq(acc({ accuracyStage = 1, evasionStage = 1 }), 100, "the two add: +1 and +1 cancel")
eq(acc({ accuracyStage = -3, evasionStage = 3 }), 33, "-3 and +3 cap at -6: 3/9")
eq(acc({ accuracyStage = 6 }), 300, "+6 is 9/3")
eq(acc({ accuracy = 70, accuracyStage = 2 }), 116, "70 at +2: 5/3")
eq(acc({ evasionStage = 2, ignoreEvasionRise = true }), 100, "Foresight ignores a rise in evasion")
eq(acc({ evasionStage = -2, ignoreEvasionRise = true }), 166, "but not a drop: 5/3")
eq(acc({ mods = { { 9, 10 } } }), 90, "Bright Powder ($9A) is 9/10")
eq(acc({ accuracy = 70, mods = { { 11, 10 } } }), 77, "Wide Lens ($BA) is 11/10")
eq(Damage.rollAccuracy({ accuracy = 70, random = fixed(69) }), true, "70%: a roll of 69 hits")
eq(Damage.rollAccuracy({ accuracy = 70, random = fixed(70) }), false, "70%: 70 misses")
eq(Damage.rollAccuracy({ accuracy = 100, random = fixed(99) }), true, "100% never misses (no 1/256)")
local x, y = Damage.nibbles(154)
eq(x * 100 + y, 910, "a parameter is two nibbles")

-- -------------------------------------------------- confusion, speed, misc
-- Level 20, Attack 50, Defense 40: (8 + 2) * 40 * 50 = 20000 / 40 = 500 / 50 = 10 + 2.
eq(Damage.confusion(20, 50, 40, 0, 0), 12, "confusion's self-hit")
eq(Damage.confusion(20, 50, 40, 2, 0), 22, "with its own Attack +2: 40000 -> 20 + 2")
eq(Damage.confusion(20, 50, 40, 0, 2), 7, "and its own Defense +2: 10000 -> 5 + 2")
eq(Damage.speed(100, -1, false), 66, "Speed -1 is 2/3")
eq(Damage.speed(100, 0, true), 50, "paralysis halves Speed")
eq(Damage.speed(100, 2, true), 100, "after the stage")
eq(Damage.speed(100, 0, true, true), 100, "not with Quick Feet")

-- Recoil, off the last hit the damage hook saw.
Rules.state.lastHit = { moveId = "DOUBLE_EDGE" }
eq(Rules.recoil(100), 33, "Double-Edge: a third")
Rules.state.lastHit = { moveId = "FLARE_BLITZ" }
eq(Rules.recoil(100), 33, "Flare Blitz: a third")
Rules.state.lastHit = { moveId = "BRAVE_BIRD" }
eq(Rules.recoil(100), 33, "Brave Bird: a third, as in the newer games")
Rules.state.lastHit = { moveId = "TAKE_DOWN" }
eq(Rules.recoil(100), 25, "the rest: a quarter")
eq(Rules.recoil(2), 1, "at least 1")
Rules.state.lastHit = { moveId = "STRUGGLE", user = { maxHp = 61 } }
eq(Rules.recoil(5), 15, "Struggle: a quarter of max HP")

-- Wild held items.
local function script(values)
  local i = 0
  return function(nn)
    i = i + 1
    local v = values[i] or 0
    assert(v < nn, "scripted value out of range")
    return v
  end
end
local wild = { items = { [1] = "BERRY", [2] = "GOLD_BERRY" } }
eq(Rules.wildItem(wild, false, script({ 126 })), "BERRY", "below 127 of 256: the common one")
eq(Rules.wildItem(wild, false, script({ 127, 24 })), "GOLD_BERRY", "then below 25: the rare one")
eq(Rules.wildItem(wild, false, script({ 127, 25 })), nil, "otherwise nothing")
Identity.state.species = { MEOWTH = { abilities = { "PICKUP", "TECHNICIAN", "UNNERVE" } },
  YANMA = { abilities = { "SPEED_BOOST", "COMPOUND_EYES", "FRISK" } } }
local eyes = { species = "YANMA", dvs = { abilitySlot = 2 } }
eq(Rules.wildItem(wild, false, script({ 152 }), eyes), "BERRY", "Compound Eyes leading: below 153")
eq(Rules.wildItem(wild, false, script({ 153, 126 }), eyes), "GOLD_BERRY", "then below 127")
eq(Rules.wildItem(wild, false, script({ 153, 127 }), eyes), nil, "otherwise nothing")
eq(Rules.wildItem(wild, false, script({ 152 }), { species = "MEOWTH", dvs = { abilitySlot = 1 }, item = "AMULET_COIN" }),
  "BERRY", "the lead's Amulet Coin does the same")
eq(Rules.wildItem({ items = { [2] = "LEFTOVERS" }, alwaysItem2 = true }, false, script({ 255, 255 })), "LEFTOVERS",
  "ALWAYS_ITEM_2: always the second")
eq(Rules.wildItem(wild, true, script({ 255 })), "BERRY", "a legendary battle: the first")

-- -------------------------------------------- through the engine's Battle
local Battle = require("src.battle.gen2.Battle")
local Mon = require("src.battle.gen2.Mon")
local Effects = require("src.battle.gen2.Effects")
local Prize = require("src.battle.gen2.Prize")
local Hooks = require("src.mods.Hooks")
local Events = require("src.mods.Events")
local Runtime = require("src.mods.Runtime")

local TYPES = {
  NORMAL = { id = "NORMAL", index = 0, category = "physical" },
  FIRE = { id = "FIRE", index = 20, category = "special" },
  WATER = { id = "WATER", index = 21, category = "special" },
  ELECTRIC = { id = "ELECTRIC", index = 23, category = "special" },
  ICE = { id = "ICE", index = 25, category = "special" },
  POISON = { id = "POISON", index = 3, category = "physical" },
  STEEL = { id = "STEEL", index = 9, category = "physical" },
  GROUND = { id = "GROUND", index = 4, category = "physical" },
}
local function move(id, power, type_, accuracy, effect)
  return { id = id, name = id, power = power, type = type_, accuracy = accuracy or 100,
    accuracyRaw = 255, pp = 10, effect = effect or "EFFECT_NORMAL_HIT" }
end
local MOVES = {
  TACKLE = move("TACKLE", 40, "NORMAL"), EMBER = move("EMBER", 40, "FIRE"),
  WATER_GUN = move("WATER_GUN", 40, "WATER"), SCALD = move("SCALD", 80, "WATER"),
  SLEEP_TALK = move("SLEEP_TALK", 0, "NORMAL", 100, "EFFECT_SLEEP_TALK"),
  SWIFT = move("SWIFT", 60, "NORMAL", 100, "EFFECT_ALWAYS_HIT"),
  THUNDER = move("THUNDER", 110, "ELECTRIC", 70), BLIZZARD = move("BLIZZARD", 110, "ICE", 70),
  TOXIC = move("TOXIC", 0, "POISON", 90, "EFFECT_TOXIC"),
  STOMP = move("STOMP", 65, "NORMAL", 100, "EFFECT_STOMP"),
}
local GROWTH = { GROWTH_MEDIUM_FAST = { numerator = 1, denominator = 1, squared = 0, linear = 0, constant = 0 } }
local function species(id, types)
  return { id = id, name = id, baseStats = { hp = 60, attack = 60, defense = 60, speed = 60,
    specialAttack = 60, specialDefense = 60 }, types = types, catchRate = 100, baseExp = 60,
    growthRate = "GROWTH_MEDIUM_FAST", genderRatio = 127, levelMoves = {}, evolutions = {} }
end
local DATA = {
  pokemon = { growthRates = GROWTH, AAA = species("AAA", { "NORMAL", "NORMAL" }),
    FIREMON = species("FIREMON", { "FIRE", "FIRE" }), ELEC = species("ELEC", { "ELECTRIC", "ELECTRIC" }),
    STEELY = species("STEELY", { "STEEL", "STEEL" }), ICY = species("ICY", { "ICE", "ICE" }),
    POISONY = species("POISONY", { "POISON", "POISON" }) },
  moves = MOVES,
  text = require("tests.gen2_battle_text_fixture")(),
  type_chart = { battleRules = require("tests.gen2_battle_rules_fixture")(), types = TYPES, matchups = {
    { attacker = "ELECTRIC", defender = "GROUND", multiplier = 0 },
  } },
  items = {},
}

-- The cart's wiring, on a stand-in mod.
local hooks, events = Hooks.new(), Events.new()
Runtime.install(events, hooks)
local patched = {}
local mod = { hooks = hooks, events = events, content = { statuses = {
  patch = function(_, id, fields) patched[id] = fields end } } }
local cacheMoves = {}
for id, m in pairs(MOVES) do
  cacheMoves[id] = { category = (m.power > 0) and (TYPES[m.type].category):upper() or "STATUS",
    accuracyRaw = (id == "SWIFT") and 255 or m.accuracy }
end
local cache = { data = function(_, name)
  if name == "moves" then return cacheMoves end
  if name == "pokemon" then return { AAA = { items = { [1] = "BERRY" } } } end
  return {}
end }
Rules.apply(mod, cache, nil)

local seq
local function battleRandom(n2)
  local v = seq and table.remove(seq, 1) or 0
  return math.min(v, (n2 or 1) - 1)
end
local function newBattle(playerSpecies, enemySpecies)
  local player = Mon.new(DATA, playerSpecies or "AAA", 50, {})
  player.moves = { { id = "TACKLE", pp = 10, maxPp = 10 } }
  local enemy = Mon.new(DATA, enemySpecies or "AAA", 50, {})
  enemy.moves = { { id = "TACKLE", pp = 10, maxPp = 10 } }
  local battle = Battle.new({ data = DATA, party = { player }, wild = enemy,
    save = { player = { id = 7, badges = { ZEPHYR = true } } }, random = battleRandom })
  return battle, player, enemy
end
local function lastMessages(battle)
  local out = {}
  for _, e in ipairs(battle:takeEvents()) do if e.text then out[#out + 1] = tostring(e.text) end end
  return table.concat(out, " / ")
end

-- The damage hook replaces the engine's formula (no badge boost, no 999
-- step): through hitOnce with calculateOnly.
do
  local battle, player, enemy = newBattle()
  player.stats.attack, enemy.stats.defense = 120, 100
  seq = { 5, 15 }  -- crit roll (5 of 24: none at level 0), damage roll 100%
  local damage, info = battle:hitOnce(player, enemy, MOVES.TACKLE, { calculateOnly = true })
  -- Tackle 40, level 50, STAB: 22 * 40 * 120 = 105600 / 100 / 50 = 21 + 2 = 23; * 24 / 16 = 34.
  eq(damage, 34, "a hit through the engine is Polished's (no Zephyr Badge boost)")
  eq(info.critical, false, "no critical on a roll of 5")
  seq = { 0, 15 }
  damage, info = battle:hitOnce(player, enemy, MOVES.TACKLE, { calculateOnly = true })
  eq(info.critical, true, "a roll of 0 is a level-0 critical")
  -- 105600 * 3 / 2 = 158400 / 100 / 50 = 31 + 2 = 33; * 24 / 16 = 49.
  eq(damage, 49, "and does x1.5")
  battle.screens[battle:sideOf(enemy)].reflect = 5
  seq = { 5, 15 }
  damage = battle:hitOnce(player, enemy, MOVES.TACKLE, { calculateOnly = true })
  -- Defense 200: 1056 / 50 = 21 -> 23; 105600 / 200 = 528 / 50 = 10 + 2 = 12 * 24 / 16 = 18.
  eq(damage, 18, "Reflect doubles the defence")
  seq = { 0, 15 }
  damage = battle:hitOnce(player, enemy, MOVES.TACKLE, { calculateOnly = true })
  eq(damage, 49, "a critical goes through Reflect")
end

-- Accuracy.
do
  local battle, player, enemy = newBattle()
  seq = { 99 }
  eq(battle:accuracyRoll(MOVES.TACKLE, player, enemy), true, "a 100% move never misses")
  battle.stages[battle:sideOf(player)].accuracy = -1
  seq = { 74 }
  eq(battle:accuracyRoll(MOVES.TACKLE, player, enemy), true, "at -1, 74 of 100 hits")
  seq = { 75 }
  eq(battle:accuracyRoll(MOVES.TACKLE, player, enemy), false, "and 75 misses")
  seq = { 99 }
  eq(battle:accuracyRoll(MOVES.SWIFT, player, enemy), true, "Swift never misses")
  battle.stages[battle:sideOf(player)].accuracy = 0
  battle.weather = "rain"
  seq = { 99 }
  eq(battle:accuracyRoll(MOVES.THUNDER, player, enemy), true, "Thunder in the rain")
  battle.weather = "sun"
  seq = { 69 }
  eq(battle:accuracyRoll(MOVES.THUNDER, player, enemy), true, "Thunder in the sun keeps its 70%")
  battle.weather = "hail"
  seq = { 99 }
  eq(battle:accuracyRoll(MOVES.BLIZZARD, player, enemy), true, "Blizzard in hail")
  battle.weather = nil
  battle:volatile(enemy).minimized = true
  seq = { 99 }
  battle.stages[battle:sideOf(enemy)].evasion = 6
  eq(battle:accuracyRoll(MOVES.STOMP, player, enemy), true, "Stomp on a minimized target")
  local battle2, poisonMon, target = newBattle("POISONY")
  seq = { 99 }
  eq(battle2:accuracyRoll(MOVES.TOXIC, poisonMon, target), true, "a Poison type's Toxic")
end

-- Statuses.
do
  local battle, player = newBattle()
  player.status, player.statusTurns = "sleep", 2
  eq(battle:canAct(player, "TACKLE"), false, "asleep: a counter of 2 ticks to 1")
  check(lastMessages(battle):find("fast asleep") ~= nil, "and says so")
  eq(battle:canAct(player, "TACKLE"), true, "it acts the turn it wakes")
  eq(player.status, nil, "awake")
  player.status, player.statusTurns = "sleep", 3
  eq(battle:canAct(player, "SLEEP_TALK"), true, "Sleep Talk goes through sleep")
  player.status = "freeze"
  seq = { 52 }
  eq(battle:canAct(player, "TACKLE"), false, "frozen: 52 of 256 stays frozen")
  seq = { 51 }
  eq(battle:canAct(player, "TACKLE"), true, "51 thaws and acts")
  eq(player.status, nil, "thawed")
  player.status = "freeze"
  seq = { 255 }
  eq(battle:canAct(player, "SCALD"), true, "Scald thaws its user")
  player.status = "freeze"
  battle:tickDefrost(player)
  eq(player.status, "freeze", "no thaw at the end of the turn")
  player.status = "paralyze"
  seq = { 63 }
  eq(battle:canAct(player, "TACKLE"), false, "paralyzed: below 64 of 256 is full paralysis")
  seq = { 64 }
  eq(battle:canAct(player, "TACKLE"), true, "64 acts")
  player.status = nil
  battle:volatile(player).confuseCount = 3
  local hpBefore = player.hp
  seq = { 84 }
  eq(battle:canAct(player, "TACKLE"), false, "confused: below 85 hits itself")
  check(player.hp < hpBefore, "and loses HP")
  seq = { 85 }
  eq(battle:canAct(player, "TACKLE"), true, "85 acts")
  battle:volatile(player).confuseCount = nil
  battle:volatile(player).flinched = true
  player.status, player.statusTurns = "sleep", 3
  eq(battle:canAct(player, "TACKLE"), false, "a flinch comes before sleep")
  eq(player.statusTurns, 3, "so the sleep counter does not tick")
  player.status, player.statusTurns = nil, nil

  -- The sleep counter and the residuals.
  seq = { 2 }
  local fake = {}
  patched.sleep.onInflict(battle, fake)
  eq(fake.statusTurns, 4, "sleep: BattleRandomRange(3) + 2, at most 4")
  local dmg = patched.burn.residual(battle, {}, 160)
  eq(dmg, 10, "burn: a sixteenth")
  local tox = { toxicCounter = 20 }
  eq(patched.toxic.residual(battle, tox, 160), 150, "Toxic caps at 15/16")
  eq(patched.paralyze.statPenalty.div, 2, "paralysis halves Speed")

  -- Immunities by type, not by the move's type.
  local b2, _, fire = newBattle("AAA", "FIREMON")
  eq(b2:statusRefusedByType(fire, "FIRE", "burn"), true, "Fire is never burned")
  eq(b2:statusRefusedByType(fire, "NORMAL", "freeze"), false, "but can be frozen")
  local _, _, icy = newBattle("AAA", "ICY")
  eq(b2:statusRefusedByType(icy, "ICE", "freeze"), true, "Ice is never frozen")
  local _, _, normal = newBattle()
  eq(b2:statusRefusedByType(normal, "FIRE", "burn"), false, "no same-type-as-the-move rule")
  local _, _, steel = newBattle("AAA", "STEELY")
  eq(b2:statusRefusedByType(steel, "NORMAL", "poison"), true, "Steel is never poisoned")
  local _, _, elec = newBattle("AAA", "ELEC")
  eq(b2:statusRefusedByType(elec, "NORMAL", "paralyze"), true, "Electric is never paralyzed")
  b2.weather = "sun"
  eq(b2:statusRefusedByType(normal, "ICE", "freeze"), true, "nothing freezes in the sun")
end

-- Speed, X items, Pay Day, a Fire hit thaws.
do
  local battle, player = newBattle()
  player.stats.speed = 100
  player.status = "paralyze"
  eq(battle:effectiveSpeed(player), 50, "paralysis halves Speed in the turn order")
  player.status = nil
  eq(battle:useBattleItem("X_ATTACK"), true, "an X Attack is used")
  eq(battle.stages[battle:sideOf(player)].attack, 2, "for +2")
  -- Polished's "sharply rose", or the fixture's Crystal "went way up" (phase 35).
  local raised = lastMessages(battle)
  check(raised:find("sharply") ~= nil or raised:find("way up") ~= nil, "rose sharply")
  eq(battle:useBattleItem("X_ACCURACY"), true, "X Accuracy is a stat item")
  eq(battle.stages[battle:sideOf(player)].accuracy, 2, "+2 accuracy, not a sure hit")
  eq(battle:volatile(player).xAccuracy, nil, "no sure-hit bit")
  battle.stages[battle:sideOf(player)].defense = 6
  local ok = battle:useBattleItem("X_DEFEND")
  eq(ok, false, "at +6 it is not used")
  local save = { player = { money = 0 } }
  Prize.payDay(save, 2 * 20, false)
  eq(save.player.money, 100, "Pay Day at level 20 pays 5 x 20")
  local b2, attacker, frozen = newBattle()
  frozen.status = "freeze"
  Runtime.emit("battle.damage_dealt", { battle = b2, user = attacker, target = frozen, move = MOVES.EMBER, damage = 5 })
  eq(frozen.status, nil, "a Fire-type hit thaws the target")
  frozen.status = "freeze"
  Runtime.emit("battle.damage_dealt", { battle = b2, user = attacker, target = frozen, move = MOVES.WATER_GUN, damage = 5 })
  eq(frozen.status, "freeze", "a Water one does not")
end

-- Polished has no `.ComputerMiss`: the AI's status and stat-lowering moves
-- do not fail 25% of the time.
eq(Battle.aiRandomFail(nil, nil, nil), false, "no 25% failure for the AI's status and stat-lowering moves")

Runtime.reset()
print(("%d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
