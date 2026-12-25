-- Polished's move effects (cart/runtime/battle/Moves.lua, phase 4, PR 3).
-- The expected numbers and outcomes are worked out here from Polished
-- 3.3.0's effect commands (gyroball, lowkick, conditionalboost, knockoff,
-- protect, counter, suckerpunch, roost, healweather, HandleWeather,
-- HandleWrap, SpikesDamage...), not by calling the module.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Moves = require("cart.runtime.battle.Moves")
local Rules = require("cart.runtime.battle.Rules")
local Damage = require("cart.runtime.battle.Damage")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ pure rules
-- LowKickPowerByWeight (hectograms, the port's correction): the first row
-- the weight is above.
eq(Moves.lowKickPower(1), 20, "Low Kick: 0.1 kg is 20")
eq(Moves.lowKickPower(99), 20, "9.9 kg is 20")
eq(Moves.lowKickPower(100), 40, "10.0 kg is 40 (the row is reached)")
eq(Moves.lowKickPower(0), 20, "a weight of 0 (Light Metal) is 20")
eq(Moves.lowKickPower(195), 40, "Abra, 19.5 kg: 40")
eq(Moves.lowKickPower(250), 60, "25.0 kg: 60")
eq(Moves.lowKickPower(500), 80, "50.0 kg: 80")
eq(Moves.lowKickPower(1000), 100, "100.0 kg: 100")
eq(Moves.lowKickPower(2000), 120, "200.0 kg: 120")

-- gyroball: 25 x target / user, 1..150.
eq(Moves.gyroBallPower(100, 100), 25, "Gyro Ball at equal Speed: 25")
eq(Moves.gyroBallPower(50, 200), 100, "Gyro Ball, 50 against 200: 100")
eq(Moves.gyroBallPower(20, 200), 150, "capped at 150")
eq(Moves.gyroBallPower(200, 5), 1, "never below 1")
eq(Moves.gyroBallPower(0, 100), 1, "a user Speed of 0 gives 1")
-- 600 and 300 are halved twice (to 150 and 75): 25 * 75 / 150 = 12.
eq(Moves.gyroBallPower(600, 300), 12, "both halved until the user's fits a byte")

-- ProtectChance: n uses in a row need n rolls of 0 out of 3, up to six.
local function rolls(values)
  local i = 0
  return function(n) i = i + 1 local v = values[i] or 0 assert(v < n) return v end
end
check(Moves.protectChain(0, rolls({})), "the first Protect always works")
check(Moves.protectChain(2, rolls({ 0, 0 })), "the third needs two rolls of 0")
check(not Moves.protectChain(2, rolls({ 0, 1 })), "and fails on any other")
local count = 0
check(Moves.protectChain(9, function() count = count + 1 return 0 end) and count == 6, "never more than six rolls")

-- conditionalboost doubles after stab, Knock Off adds half after the roll.
local function hit(o)
  local base = { level = 50, power = 80, category = "physical", attack = 120, defense = 100,
    moveType = "NORMAL", attackerTypes = { "WATER" }, defenderTypes = { "NORMAL" }, matchups = {},
    random = function() return 15 end }
  for k, v in pairs(o or {}) do base[k] = v end
  return Damage.calc(base)
end
eq(hit(), 44, "the base hit of PR 2's tests")
eq(hit({ afterStab = { { 2, 1 } } }), 88, "conditionalboost: x2")
-- At 85%: 44 * 85 / 100 = 37, x2 first gives 88 * 85 / 100 = 74.
eq(hit({ afterStab = { { 2, 1 } }, random = function() return 0 end }), 74, "doubled before the roll")
eq(hit({ afterVariation = { { 3, 2 } }, random = function() return 0 end }), 55, "Knock Off: 37 + 18 after the roll")

-- ------------------------------------------------------------ the aliases
local known = { EFFECT_SELFDESTRUCT = true, EFFECT_COUNTER_BY_CATEGORY = true,
  EFFECT_BULK_UP = true, EFFECT_NORMAL_HIT = true }
eq(Moves.effectFor({ effect = "EFFECT_EXPLOSION" }, known), "EFFECT_SELFDESTRUCT", "Explosion runs as Selfdestruct")
eq(Moves.effectFor({ effect = "EFFECT_COUNTER", category = "SPECIAL" }, known), "EFFECT_COUNTER_BY_CATEGORY",
  "Counter and Mirror Coat run as the cart's Counter, by category")
eq(Moves.effectFor({ effect = "EFFECT_BULK_UP" }, known), "EFFECT_BULK_UP", "a registered effect keeps its name")
eq(Moves.effectFor({ effect = "EFFECT_NOPE" }, known), "EFFECT_NORMAL_HIT", "anything else is a plain hit")

-- ------------------------------------------------ through the engine's Battle
local Battle = require("src.battle.gen2.Battle")
local Mon = require("src.battle.gen2.Mon")
local Effects = require("src.battle.gen2.Effects")
local Hooks = require("src.mods.Hooks")
local Events = require("src.mods.Events")
local Runtime = require("src.mods.Runtime")

local TYPES = {}
for i, t in ipairs({ "NORMAL", "FIGHTING", "FLYING", "POISON", "GROUND", "ROCK", "BUG", "GHOST", "STEEL",
    "FIRE", "WATER", "GRASS", "ELECTRIC", "PSYCHIC_TYPE", "ICE", "DRAGON", "DARK", "CURSE_TYPE" }) do
  TYPES[t] = { id = t, index = i, category = i <= 9 and "physical" or "special" }
end
-- id, power, type, accuracy, effect, category ("STATUS" for 0 power), priority
local SPECS = {
  { "TACKLE", 40, "NORMAL", 100, "EFFECT_NORMAL_HIT", "PHYSICAL" },
  { "SWIFT", 60, "NORMAL", 100, "EFFECT_ALWAYS_HIT", "SPECIAL" },
  { "QUICK_ATTACK", 40, "NORMAL", 100, "EFFECT_PRIORITY_HIT", "PHYSICAL", 1 },
  { "AVALANCHE", 60, "ICE", 100, "EFFECT_CONDITIONAL_BOOST", "PHYSICAL", -4 },
  { "HEX", 65, "GHOST", 100, "EFFECT_CONDITIONAL_BOOST", "SPECIAL" },
  { "FACADE", 70, "NORMAL", 100, "EFFECT_CONDITIONAL_BOOST", "PHYSICAL" },
  { "ACROBATICS", 55, "FLYING", 100, "EFFECT_CONDITIONAL_BOOST", "PHYSICAL" },
  { "VENOSHOCK", 65, "POISON", 100, "EFFECT_CONDITIONAL_BOOST", "SPECIAL" },
  { "KNOCK_OFF", 65, "DARK", 100, "EFFECT_KNOCK_OFF", "PHYSICAL" },
  { "GYRO_BALL", 1, "STEEL", 100, "EFFECT_GYRO_BALL", "PHYSICAL" },
  { "LOW_KICK", 1, "FIGHTING", 100, "EFFECT_LOW_KICK", "PHYSICAL" },
  { "BULK_UP", 0, "FIGHTING", 100, "EFFECT_BULK_UP" },
  { "CALM_MIND", 0, "PSYCHIC_TYPE", 100, "EFFECT_CALM_MIND" },
  { "DRAGON_DANCE", 0, "DRAGON", 100, "EFFECT_DRAGON_DANCE" },
  { "HONE_CLAWS", 0, "DARK", 100, "EFFECT_HONE_CLAWS" },
  { "SHELL_SMASH", 0, "NORMAL", 100, "EFFECT_SHELL_SMASH" },
  { "GROWTH", 0, "NORMAL", 100, "EFFECT_GROWTH" },
  { "NASTY_PLOT", 0, "DARK", 100, "EFFECT_SP_ATK_UP_2" },
  { "MINIMIZE", 0, "NORMAL", 100, "EFFECT_MINIMIZE" },
  { "ROOST", 0, "FLYING", 100, "EFFECT_ROOST" },
  { "HEALINGLIGHT", 0, "NORMAL", 100, "EFFECT_HEALING_LIGHT" },
  { "HAIL", 0, "ICE", 100, "EFFECT_HAIL" },
  { "SANDSTORM", 0, "ROCK", 100, "EFFECT_SANDSTORM" },
  { "SUNNY_DAY", 0, "FIRE", 100, "EFFECT_SUNNY_DAY" },
  { "RAIN_DANCE", 0, "WATER", 100, "EFFECT_RAIN_DANCE" },
  { "TRICK_ROOM", 0, "PSYCHIC_TYPE", 100, "EFFECT_TRICK_ROOM", nil, -7 },
  { "TOXIC_SPIKES", 0, "POISON", 100, "EFFECT_TOXIC_SPIKES" },
  { "SPIKES", 0, "GROUND", 100, "EFFECT_SPIKES" },
  { "PROTECT", 0, "NORMAL", 100, "EFFECT_PROTECT", nil, 4 },
  { "COUNTER", 1, "FIGHTING", 100, "EFFECT_COUNTER", "PHYSICAL", -5 },
  { "MIRROR_COAT", 1, "PSYCHIC_TYPE", 100, "EFFECT_COUNTER", "SPECIAL", -5 },
  { "SUCKER_PUNCH", 70, "DARK", 100, "EFFECT_SUCKER_PUNCH", "PHYSICAL", 1 },
  { "CLOSE_COMBAT", 120, "FIGHTING", 100, "EFFECT_CLOSE_COMBAT", "PHYSICAL" },
  { "DRACO_METEOR", 130, "DRAGON", 100, "EFFECT_NORMAL_HIT", "SPECIAL" },
  { "FOUL_PLAY", 95, "DARK", 100, "EFFECT_NORMAL_HIT", "PHYSICAL" },
  { "BRICK_BREAK", 75, "FIGHTING", 100, "EFFECT_BRICK_BREAK", "PHYSICAL" },
  { "U_TURN", 70, "BUG", 100, "EFFECT_SWITCH_HIT", "PHYSICAL" },
  { "FLARE_BLITZ", 120, "FIRE", 100, "EFFECT_FLARE_BLITZ", "PHYSICAL" },
  { "TAKE_DOWN", 90, "NORMAL", 100, "EFFECT_RECOIL_HIT", "PHYSICAL" },
  { "GIGA_DRAIN", 75, "GRASS", 100, "EFFECT_LEECH_HIT", "SPECIAL" },
  { "WRAP", 15, "NORMAL", 100, "EFFECT_TRAP", "PHYSICAL" },
  { "TRICK", 0, "PSYCHIC_TYPE", 100, "EFFECT_TRICK" },
  { "ROAR", 0, "NORMAL", 100, "EFFECT_ROAR", nil, -6 },
  { "BUG_BITE", 60, "BUG", 100, "EFFECT_BUG_BITE", "PHYSICAL" },
  { "MOONBLAST", 95, "NORMAL", 100, "EFFECT_SP_ATK_DOWN_HIT", "SPECIAL" },
  { "FLAME_CHARGE", 50, "FIRE", 100, "EFFECT_SPEED_UP_HIT", "PHYSICAL" },
  { "EXPLOSION", 250, "NORMAL", 100, "EFFECT_EXPLOSION", "PHYSICAL" },
  { "SKILL_SWAP", 0, "PSYCHIC_TYPE", 100, "EFFECT_SKILL_SWAP" },
  { "THUNDERSHOCK", 40, "ELECTRIC", 100, "EFFECT_NORMAL_HIT", "SPECIAL" },
  { "CONFUSE_RAY", 0, "GHOST", 100, "EFFECT_CONFUSE" },
  { "THUNDER_WAVE", 0, "ELECTRIC", 100, "EFFECT_PARALYZE" },
  { "HYPNOSIS", 0, "PSYCHIC_TYPE", 100, "EFFECT_SLEEP" },
}
local cacheMoves = {}
for _, s in ipairs(SPECS) do
  cacheMoves[s[1]] = { effect = s[5], power = s[2], type = s[3], accuracy = s[4],
    accuracyRaw = s[4], category = s[6] or "STATUS", priority = s[7] or 0 }
end

-- The stand-in registry: the engine's records, then the cart's.
local records = {}
for id, r in pairs(Battle.MOVE_EFFECT_RECORDS) do records[id] = r end
-- The "full" markers the engine registers for the effects Crystal's moves use.
for _, id in ipairs({ "EFFECT_NORMAL_HIT", "EFFECT_ALWAYS_HIT", "EFFECT_PRIORITY_HIT", "EFFECT_COUNTER",
    "EFFECT_MIRROR_COAT", "EFFECT_SELFDESTRUCT", "EFFECT_TRAP_TARGET", "EFFECT_RAPID_SPIN",
    "EFFECT_RECOIL_HIT", "EFFECT_LEECH_HIT" }) do
  records[id] = records[id] or { kind = "full" }
end
local registry = {
  register = function(_, id, r) assert(records[id] == nil, id .. " already there") records[id] = r end,
  override = function(_, id, r) assert(records[id] ~= nil, id .. " missing") records[id] = r end,
  each = function() return pairs(records) end,
}
local hooks, events = Hooks.new(), Events.new()
Runtime.install(events, hooks)
local mod = { hooks = hooks, events = events, content = { move_effects = registry,
  statuses = { patch = function() end } } }
local st = Moves.register(mod, nil)
eq(st.registered, 31, "31 records registered")
eq(st.overridden, 6, "6 Crystal records overridden")

local MOVES = {}
for id, m in pairs(cacheMoves) do
  MOVES[id] = { id = id, name = id, power = m.power, type = m.type, accuracy = m.accuracy, pp = 10,
    effect = Moves.effectFor(m, records), effectChance = 0, effectChanceRaw = 0 }
end
eq(MOVES.EXPLOSION.effect, "EFFECT_SELFDESTRUCT", "Explosion's move record")
eq(MOVES.WRAP.effect, "EFFECT_TRAP_TARGET", "Wrap's move record")

local GROWTH = { GROWTH_MEDIUM_FAST = { numerator = 1, denominator = 1, squared = 0, linear = 0, constant = 0 } }
local function species(id, types)
  return { id = id, name = id, baseStats = { hp = 60, attack = 60, defense = 60, speed = 60,
    specialAttack = 60, specialDefense = 60 }, types = types, catchRate = 100, baseExp = 60,
    growthRate = "GROWTH_MEDIUM_FAST", genderRatio = 127, levelMoves = {}, evolutions = {} }
end
local POKEMON = { growthRates = GROWTH }
for id, types in pairs({ AAA = { "NORMAL", "NORMAL" }, BIRD = { "NORMAL", "FLYING" }, PUREBIRD = { "FLYING", "FLYING" },
    GHOSTY = { "GHOST", "GHOST" }, DARKY = { "DARK", "DARK" }, ICY = { "ICE", "ICE" }, ROCKY = { "ROCK", "ROCK" },
    POISONY = { "POISON", "POISON" }, STEELY = { "STEEL", "STEEL" }, HEAVY = { "NORMAL", "NORMAL" } }) do
  POKEMON[id] = species(id, types)
end
local DATA = {
  pokemon = POKEMON, moves = MOVES, gen2MoveEffects = records,
  text = require("tests.gen2_battle_text_fixture")(),
  type_chart = { battleRules = require("tests.gen2_battle_rules_fixture")(), types = TYPES, matchups = {
    { attacker = "FIGHTING", defender = "GHOST", multiplier = 0 },
    { attacker = "PSYCHIC_TYPE", defender = "DARK", multiplier = 0 },
    { attacker = "NORMAL", defender = "GHOST", multiplier = 0 },
  } },
  items = { LEFTOVERS = { id = "LEFTOVERS", name = "LEFTOVERS" }, ORAN_BERRY = { id = "ORAN_BERRY", name = "ORAN BERRY",
    pocket = "BERRIES" } },
}
DATA.text.AttackMissedText = "{USER}'s\nattack missed!{PROMPT}"
DATA.text.AttackMissed2Text = "{USER}'s\nattack missed!{PROMPT}"
-- A label the fixture lacks prints as its name (what the checks look for).
require("tests.polished_text_labels")(DATA.text)
MOVES.MOONBLAST.effectChanceRaw = 255
MOVES.FLAME_CHARGE.effectChanceRaw = 255
local cache = { data = function(_, name)
  if name == "moves" then return cacheMoves end
  if name == "pokedex" then return { entries = { AAA = { weight = 195 }, HEAVY = { weight = 2500 } } } end
  return {}
end }
Rules.apply(mod, cache, nil)
Moves.apply(mod, cache, nil)

local seq
local function battleRandom(n)
  local v = seq and table.remove(seq, 1)
  if v == nil then v = (n or 1) - 1 end  -- the top roll: no critical, 100%, every hit lands
  return math.min(v, (n or 1) - 1)
end
local function newMon(id, moves)
  local mon = Mon.new(DATA, id or "AAA", 50, {})
  mon.moves = {}
  for _, m in ipairs(moves or { "TACKLE" }) do mon.moves[#mon.moves + 1] = { id = m, pp = 10, maxPp = 10 } end
  return mon
end
local function newBattle(p, e, opts)
  opts = opts or {}
  local player = type(p) == "table" and p or newMon(p)
  local enemy = type(e) == "table" and e or newMon(e)
  local o = { data = DATA, party = opts.party or { player }, random = battleRandom,
    save = { player = { id = 7, name = "KRIS", badges = {} } } }
  if opts.trainer then
    o.trainer = { name = "JOEY", class = "YOUNGSTER", party = opts.enemyParty or { enemy } }
  else
    o.wild = enemy
  end
  local battle = Battle.new(o)
  battle:takeEvents()
  return battle, battle.player, battle.enemy
end
local function texts(battle)
  local out = {}
  for _, e in ipairs(battle:takeEvents()) do if e.text then out[#out + 1] = tostring(e.text) end end
  return table.concat(out, " / ")
end
local function stage(battle, mon, stat) return battle.stages[battle:sideOf(mon)][stat] or 0 end

-- Stat moves.
do
  local battle, player = newBattle()
  battle:useMove(player, battle.enemy, "BULK_UP")
  eq(stage(battle, player, "attack") .. "/" .. stage(battle, player, "defense"), "1/1",
    "Bulk Up: +1 Attack and Defense")
  battle:useMove(player, battle.enemy, "CALM_MIND")
  eq(stage(battle, player, "specialAttack") .. "/" .. stage(battle, player, "specialDefense"), "1/1", "Calm Mind")
  battle:useMove(player, battle.enemy, "DRAGON_DANCE")
  eq(stage(battle, player, "attack") .. "/" .. stage(battle, player, "speed"), "2/1", "Dragon Dance")
  battle:useMove(player, battle.enemy, "HONE_CLAWS")
  eq(stage(battle, player, "accuracy"), 1, "Hone Claws: accuracy +1")
  battle:useMove(player, battle.enemy, "NASTY_PLOT")
  eq(stage(battle, player, "specialAttack"), 3, "Nasty Plot: +2")
  battle:useMove(player, battle.enemy, "MINIMIZE")
  eq(stage(battle, player, "evasion"), 2, "Minimize: evasion +2")
  check(battle:volatile(player).minimized, "and the minimized flag Stomp and Body Slam read")
end
do
  local battle, player = newBattle()
  battle:useMove(player, battle.enemy, "SHELL_SMASH")
  eq(table.concat({ stage(battle, player, "defense"), stage(battle, player, "specialDefense"), stage(battle, player,
    "attack"),
    stage(battle, player, "specialAttack"), stage(battle, player, "speed") }, " "), "-1 -1 2 2 2", "Shell Smash")
  battle:useMove(player, battle.enemy, "GROWTH")
  eq(stage(battle, player, "attack"), 3, "Growth: +1 without sun")
  battle.weather, battle.weatherTurns = "sun", 5
  battle:useMove(player, battle.enemy, "GROWTH")
  eq(stage(battle, player, "attack") .. "/" .. stage(battle, player, "specialAttack"), "5/5", "Growth: +2 each in sun")
end
-- A status move goes through Protect when it only touches the user.
do
  local battle, player, enemy = newBattle()
  battle:volatile(enemy).protect = true
  battle:useMove(player, enemy, "BULK_UP")
  eq(stage(battle, player, "attack"), 1, "Bulk Up is not stopped by the foe's Protect")
end

-- Roost.
do
  local battle, player = newBattle("BIRD")
  player.hp = 10
  battle:useMove(player, battle.enemy, "ROOST")
  eq(player.hp, 10 + math.floor(player.maxHp / 2), "Roost heals half")
  eq(table.concat(battle:battlerTypes(player), "/"), "NORMAL/CURSE_TYPE", "Normal/Flying loses Flying this turn")
  Runtime.emit("battle.turn_ended", { battle = battle, turn = 1 })
  eq(table.concat(battle:battlerTypes(player), "/"), "NORMAL/FLYING", "and gets it back at the end of the turn")
  local b2, bird = newBattle("PUREBIRD")
  bird.hp = 1
  b2:useMove(bird, b2.enemy, "ROOST")
  eq(table.concat(b2:battlerTypes(bird), "/"), "NORMAL/NORMAL", "pure Flying becomes Normal")
  local b3, full = newBattle("BIRD")
  b3:useMove(full, b3.enemy, "ROOST")
  local said = texts(b3)
  check(said:find("[HPIsFullText]", 1, true) ~= nil or said:lower():find("hp is full", 1, true) ~= nil,
    "Roost at full HP: the HP is full line")
  eq(table.concat(b3:battlerTypes(full), "/"), "NORMAL/FLYING", "and the type stays")
end

-- Healing Light.
do
  local battle, player = newBattle()
  local hp = player.maxHp
  for _, case in ipairs({ { nil, math.floor(hp / 2) }, { "sun", math.floor(hp / 3) * 2 }, { "rain", math.floor(hp / 4) },
      { "hail", math.floor(hp / 4) } }) do
    battle.weather = case[1]
    player.hp = 1
    battle:useMove(player, battle.enemy, "HEALINGLIGHT")
    eq(player.hp, 1 + case[2], "Healing Light in " .. tostring(case[1]))
  end
end

-- Weather: hail, the same weather fails, 1/16 residuals, no "continues".
do
  local battle, player, enemy = newBattle("AAA", "ICY")
  battle:useMove(player, enemy, "HAIL")
  eq(battle.weather, "hail", "Hail starts hail")
  eq(battle.weatherTurns, 5, "for five turns")
  check(texts(battle):find("[HailStartedText]", 1, true) ~= nil, "Hail says HailStartedText's line")
  battle:useMove(player, enemy, "HAIL")
  check(texts(battle):find("But it failed", 1, true) ~= nil, "Hail again fails")
  local before, ebefore = player.hp, enemy.hp
  battle:tickWeather()
  local line = texts(battle)
  eq(before - player.hp, math.floor(player.maxHp / 16), "hail takes 1/16")
  eq(enemy.hp, ebefore, "an Ice type is not hurt")
  check(not line:find("continues", 1, true), "no 'continues' line (" .. line .. ")")
  check(line:find("[HailHitsText]", 1, true) ~= nil, "the hail line")
  battle.weatherTurns = 1
  battle:tickWeather()
  check(texts(battle):find("[BattleText_TheHailStopped]", 1, true) ~= nil, "the hail ends with its ROM line")
  battle:useMove(player, enemy, "SANDSTORM")
  eq(battle.weather, "sandstorm", "Sandstorm replaces hail")
  line = texts(battle)
  check(line:find(DATA.text.SandstormBrewedText:gsub("{PROMPT}", ""), 1, true) ~= nil,
    "Sandstorm says SandstormBrewedText's line, not its label (" .. line .. ")")
  before = player.hp
  battle:tickWeather()
  eq(before - player.hp, math.floor(player.maxHp / 16), "sandstorm takes 1/16 (Crystal's 1/8)")
  battle:useMove(player, enemy, "SANDSTORM")
  check(texts(battle):find("But it failed", 1, true) ~= nil, "Sandstorm again fails")
  battle.weatherTurns = 1
  battle:tickWeather()
  eq(battle.weather, nil, "the weather ends when the count runs out")
  line = texts(battle)
  check(line:find(DATA.text.BattleText_TheSandstormSubsided:gsub("{PROMPT}", ""), 1, true) ~= nil,
    "the sandstorm ends with its ROM line (" .. line .. ")")
  battle:useMove(player, enemy, "SUNNY_DAY")
  line = texts(battle)
  check(line:find(DATA.text.SunGotBrightText:gsub("{PROMPT}", ""), 1, true) ~= nil,
    "Sunny Day says SunGotBrightText's line (" .. line .. ")")
  battle:useMove(player, enemy, "SUNNY_DAY")
  check(texts(battle):find("But it failed", 1, true) ~= nil, "Sunny Day again fails (Crystal re-cast it)")
  battle.weather = nil
  battle:useMove(player, enemy, "RAIN_DANCE")
  line = texts(battle)
  local rainLine = DATA.text.DownpourText:gsub("{PROMPT}", "")
  check(line:find(rainLine, 1, true) ~= nil, "Rain Dance says DownpourText's line, not its label (" .. line .. ")")
end

-- Priority from the cache, and Trick Room.
do
  local battle, player, enemy = newBattle()
  player.stats.speed, enemy.stats.speed = 50, 100
  eq(battle:orderOf("QUICK_ATTACK", "TACKLE"), "player", "Quick Attack (+1) beats a faster Tackle")
  eq(battle:orderOf("TACKLE", "AVALANCHE"), "player", "Avalanche (-4) goes after a slower Tackle")
  eq(battle:orderOf("PROTECT", "QUICK_ATTACK"), "player", "Protect (+4) beats Quick Attack")
  eq(battle:orderOf("TACKLE", "TACKLE"), "enemy", "same priority: the faster side")
  battle:useMove(player, enemy, "TRICK_ROOM")
  eq(battle.trickRoom, 5, "Trick Room: five turns")
  eq(battle:orderOf("TACKLE", "TACKLE"), "player", "under Trick Room the slower side goes first")
  eq(battle:orderOf("TACKLE", "QUICK_ATTACK"), "enemy", "priority still comes first")
  eq(battle:effectiveSpeed(player), 50, "Speed itself is unchanged outside the ordering")
  for _ = 1, 4 do battle:tickWeather() end
  eq(battle.trickRoom, 1, "four turns later, one left")
  texts(battle)
  battle:tickWeather()
  eq(battle.trickRoom, 0, "and it ends")
  check(texts(battle):find("[TrickRoomEndedText]", 1, true) ~= nil, "with the line")
  battle:useMove(player, enemy, "TRICK_ROOM")
  battle:useMove(player, enemy, "TRICK_ROOM")
  eq(battle.trickRoom, 0, "Trick Room used again ends it")
end

-- Protect's chain.
do
  local battle, player, enemy = newBattle()
  battle.firstMover = "player"
  seq = {}
  battle:useMove(player, enemy, "PROTECT")
  check(battle:volatile(player).protect, "first Protect works with no roll")
  battle:volatile(player).protect = nil
  seq = { 0 }
  battle:useMove(player, enemy, "PROTECT")
  check(battle:volatile(player).protect, "the second needs a 0 out of 3")
  battle:volatile(player).protect = nil
  seq = { 0, 2 }
  battle:useMove(player, enemy, "PROTECT")
  check(not battle:volatile(player).protect, "the third fails on a 2")
  eq(battle:volatile(player).protectCount, 0, "and the chain starts over")
  battle.firstMover = "enemy"
  seq = {}
  battle:useMove(player, enemy, "PROTECT")
  check(not battle:volatile(player).protect, "Protect fails when the foe already moved")
  battle:volatile(player).substitute = 10
  battle.firstMover = "player"
  battle:useMove(player, enemy, "PROTECT")
  check(battle:volatile(player).protect, "Polished lets a Substitute user Protect")
  seq = nil
end

-- Counter and Mirror Coat by the move's category.
do
  local battle, player, enemy = newBattle()
  battle.firstMover = "enemy"
  battle:useMove(enemy, player, "SWIFT")  -- Normal, special in Polished (Crystal: physical by type)
  local took = battle:volatile(player).tookThisTurn
  eq(battle:volatile(player).tookKind, "special", "a special Normal move is recorded as special")
  local hp = enemy.hp
  battle:useMove(player, enemy, "COUNTER")
  eq(enemy.hp, hp, "Counter does nothing against it")
  battle:useMove(player, enemy, "MIRROR_COAT")
  eq(hp - enemy.hp, math.min(hp, took * 2), "Mirror Coat sends back double")
  local b4, p4, e4 = newBattle()
  b4.firstMover = "enemy"
  b4:useMove(e4, p4, "TACKLE")
  local tackled = b4:volatile(p4).tookThisTurn
  local ehp = e4.hp
  b4:useMove(p4, e4, "COUNTER")
  eq(ehp - e4.hp, math.min(ehp, tackled * 2), "Counter sends a physical hit back double")
  b4:volatile(p4).tookThisTurn, b4.moveRuleLastDamage = 0, 0
  ehp = e4.hp
  b4:useMove(p4, e4, "COUNTER")
  eq(ehp - e4.hp, 1, "Counter after a hit that took nothing (Endure on 1 HP): 1")
  b4.firstMover = "player"
  ehp = e4.hp
  b4:useMove(p4, e4, "COUNTER")
  eq(e4.hp, ehp, "Counter fails when the user moved first")
  local b2, p2, ghost = newBattle("AAA", "GHOSTY")
  b2.firstMover = "enemy"
  b2:useMove(ghost, p2, "TACKLE")
  b2:volatile(p2).tookThisTurn, b2:volatile(p2).tookKind = 20, "physical"
  local ghp = ghost.hp
  b2:useMove(p2, ghost, "COUNTER")
  eq(ghost.hp, ghp, "Counter cannot touch a Ghost even after a physical hit")
end

-- Sucker Punch.
do
  local battle, player, enemy = newBattle()
  battle.firstMover = "player"
  battle.cartChosenMoves = { player = "SUCKER_PUNCH", enemy = "BULK_UP" }
  local hp = enemy.hp
  battle:useMove(player, enemy, "SUCKER_PUNCH")
  eq(enemy.hp, hp, "Sucker Punch fails against a status move")
  battle.cartChosenMoves.enemy = "TACKLE"
  battle:useMove(player, enemy, "SUCKER_PUNCH")
  check(enemy.hp < hp, "and hits against a damaging one")
  hp = enemy.hp
  battle.firstMover = "enemy"
  battle:useMove(player, enemy, "SUCKER_PUNCH")
  eq(enemy.hp, hp, "and fails once the foe has moved")
  battle.firstMover = "player"
  battle.cartChosenMoves.enemy = nil
  battle:useMove(player, enemy, "SUCKER_PUNCH")
  eq(enemy.hp, hp, "and fails when the foe switched or used an item")
end

-- Sucker Punch through a whole turn: the engine clears its own pending moves
-- before either side acts, so the choice has to come from turn_started.
do
  local battle, _, enemy = newBattle(newMon("AAA", { "SUCKER_PUNCH" }), newMon("AAA", { "TACKLE" }))
  local hp = enemy.hp
  battle:takeTurn({ kind = "move", move = "SUCKER_PUNCH", index = 1 })
  check(enemy.hp < hp, "a real turn: Sucker Punch hits a foe that picked an attack")
  eq(battle.cartChosenMoves, nil, "the choice is dropped when the turn ends")
end
do
  local battle, _, enemy = newBattle(newMon("AAA", { "SUCKER_PUNCH" }), newMon("AAA", { "BULK_UP" }))
  local hp = enemy.hp
  battle:takeTurn({ kind = "move", move = "SUCKER_PUNCH", index = 1 })
  eq(enemy.hp, hp, "a real turn: Sucker Punch fails against a status move")
end
do
  -- The enemy's side: the AI's Sucker Punch against the player's attack.
  local battle, player = newBattle(newMon("AAA", { "TACKLE" }), newMon("AAA", { "SUCKER_PUNCH" }))
  local hp = player.hp
  battle:takeTurn({ kind = "move", move = "TACKLE", index = 1 })
  check(player.hp < hp, "a real turn: the foe's Sucker Punch hits the player's attack")
end

-- Whole turns for the moves that read the other side's move or turn.
do
  local function turn(mine, theirs)
    local battle, player, enemy = newBattle(newMon("AAA", { mine }), newMon("AAA", { theirs }))
    local php, ehp = player.hp, enemy.hp
    battle:takeTurn({ kind = "move", move = mine, index = 1 })
    return php - player.hp, ehp - enemy.hp
  end
  local took, dealt = turn("COUNTER", "TACKLE")
  check(took > 0 and dealt == took * 2, ("a real turn: Counter sends Tackle back double (%d, %d)"):format(took, dealt))
  took, dealt = turn("COUNTER", "SWIFT")
  check(took > 0 and dealt == 0, "a real turn: Counter fails against a special hit")
  took, dealt = turn("MIRROR_COAT", "SWIFT")
  check(took > 0 and dealt == took * 2,
    ("a real turn: Mirror Coat sends Swift back double (%d, %d)"):format(took, dealt))
  took, dealt = turn("MIRROR_COAT", "TACKLE")
  check(took > 0 and dealt == 0, "a real turn: Mirror Coat fails against a physical hit")
  took = turn("PROTECT", "TACKLE")
  eq(took, 0, "a real turn: Protect blocks the foe's Tackle")
  local _, plain = turn("AVALANCHE", "HONE_CLAWS")
  local _, boosted = turn("AVALANCHE", "TACKLE")
  check(boosted * 10 >= plain * 17, ("a real turn: Avalanche doubles after a hit (%d vs %d)"):format(boosted, plain))
end

-- Conditional doubling and the weight moves, through the damage hook.
local function damageOf(battle, user, target, moveId)
  seq = { 23, 15 }
  local d = battle:hitOnce(user, target, MOVES[moveId], { moveId = moveId, calculateOnly = true })
  seq = nil
  return d
end
-- Foul Play (Rules.FOE_ATTACK): the target's Attack and its stage, not
-- the user's.
do
  local battle, player, enemy = newBattle()
  local plain = damageOf(battle, player, enemy, "FOUL_PLAY")
  battle.stages.player.attack = 2
  eq(damageOf(battle, player, enemy, "FOUL_PLAY"), plain, "Foul Play: the user's Attack stage does not count")
  battle.stages.player.attack = 0
  battle.stages.enemy.attack = 2
  local raised = damageOf(battle, player, enemy, "FOUL_PLAY")
  check(raised > plain, ("Foul Play: the target's +2 Attack does (%d vs %d)"):format(raised, plain))
  battle.stages.enemy.attack = 0
  local stats = enemy.stats.attack
  enemy.stats.attack = stats * 2
  check(damageOf(battle, player, enemy, "FOUL_PLAY") > plain, "Foul Play: with the target's Attack stat")
  enemy.stats.attack = stats
end
do
  local battle, player, enemy = newBattle()
  local plain = damageOf(battle, player, enemy, "HEX")
  enemy.status = "paralyze"
  eq(damageOf(battle, player, enemy, "HEX"), math.min(65535, plain * 2), "Hex doubles against a status")
  enemy.status = nil
  plain = damageOf(battle, player, enemy, "VENOSHOCK")
  enemy.status = "toxic"
  eq(damageOf(battle, player, enemy, "VENOSHOCK"), plain * 2, "Venoshock doubles against poison (Toxic too)")
  enemy.status = nil
  plain = damageOf(battle, player, enemy, "FACADE")
  player.status = "paralyze"
  eq(damageOf(battle, player, enemy, "FACADE"), plain * 2, "Facade doubles when the user has a status")
  player.status = "burn"
  eq(damageOf(battle, player, enemy, "FACADE"), plain * 2, "and a burn does not halve it")
  player.status = nil
  player.item = "LEFTOVERS"
  plain = damageOf(battle, player, enemy, "ACROBATICS")
  player.item = nil
  eq(damageOf(battle, player, enemy, "ACROBATICS"), plain * 2, "Acrobatics doubles with no item")
  plain = damageOf(battle, player, enemy, "AVALANCHE")
  battle.firstMover = "enemy"
  battle:volatile(player).tookThisTurn = 12
  eq(damageOf(battle, player, enemy, "AVALANCHE"), plain * 2, "Avalanche doubles after being hit first")
  battle:volatile(player).tookThisTurn = nil
  enemy.item = nil
  plain = damageOf(battle, player, enemy, "KNOCK_OFF")
  enemy.item = "LEFTOVERS"
  eq(damageOf(battle, player, enemy, "KNOCK_OFF"), plain + math.floor(plain / 2), "Knock Off: x1.5 against an item")
  -- Gyro Ball: 60 Speed each -> 25 power, against Tackle's 40.
  player.stats.speed, enemy.stats.speed = 100, 100
  local gyro = damageOf(battle, player, enemy, "GYRO_BALL")
  check(gyro > 0 and gyro < damageOf(battle, player, enemy, "TACKLE"), "Gyro Ball at equal Speed is 25 power")
  enemy.stats.speed = 400
  local fast = damageOf(battle, player, enemy, "GYRO_BALL")
  check(fast >= gyro * 3 and fast <= gyro * 5,
    "and 100 against a mon four times faster (" .. gyro .. " -> " .. fast .. ")")
end
do
  local battle, player, enemy = newBattle("AAA", "HEAVY")
  local heavy = damageOf(battle, player, enemy, "LOW_KICK")
  local b2, p2, light = newBattle("AAA", "AAA")
  local lighter = damageOf(b2, p2, light, "LOW_KICK")
  check(heavy > lighter * 2, "Low Kick: 120 against 250 kg, 40 against 19.5 kg")
end

-- Reversal: Polished's formula with the HP table's power, no damage roll.
do
  local battle, player, enemy = newBattle()
  MOVES.REVERSAL = { id = "REVERSAL", name = "REVERSAL", power = 1, type = "FIGHTING", accuracy = 100, pp = 10,
    effect = "EFFECT_REVERSAL", effectChance = 0, effectChanceRaw = 0 }
  Rules.state.categories.REVERSAL = "physical"
  -- The HP table (ReversalPower; the fixture has one row).
  DATA.type_chart.battleRules.flailPower = { { 1, 200 }, { 4, 150 }, { 9, 100 }, { 16, 80 }, { 32, 40 }, { 48, 20 } }
  enemy.hp, enemy.maxHp = 999, 999
  player.hp = 1  -- 1 * 48 / max HP is 0: the first row, 200
  local want = Damage.calc({ level = 50, power = 200, category = "physical", attack = player.stats.attack,
    defense = enemy.stats.defense, moveType = "FIGHTING", attackerTypes = { "NORMAL", "NORMAL" },
    defenderTypes = { "NORMAL", "NORMAL" }, matchups = DATA.type_chart.matchups, noVariation = true })
  battle:useMove(player, enemy, "REVERSAL")
  eq(999 - enemy.hp, want, "Reversal at 1 HP: 200 power through Polished's formula, no roll")
end

-- Knock Off, Trick and Bug Bite move items; the player's come back.
do
  local battle, player, enemy = newBattle()
  enemy.item = "LEFTOVERS"
  battle:useMove(player, enemy, "KNOCK_OFF")
  eq(enemy.item, nil, "Knock Off removes the item")
  check(texts(battle):find("[KnockedOffItemText]", 1, true) ~= nil, "with the line")
  player.item = "LEFTOVERS"
  battle:useMove(enemy, player, "KNOCK_OFF")
  eq(player.item, nil, "the player's mon loses it too")
  Runtime.emit("battle.ended", { battle = battle })
  eq(player.item, "LEFTOVERS", "and gets it back after the battle")
end
do
  local battle, player, enemy = newBattle("AAA", "AAA", { trainer = true })
  player.item, enemy.item = "LEFTOVERS", nil
  battle:useMove(player, enemy, "TRICK")
  eq(tostring(player.item) .. "/" .. tostring(enemy.item), "nil/LEFTOVERS", "Trick swaps the items")
  Runtime.emit("battle.ended", { battle = battle })
  eq(player.item, "LEFTOVERS", "a trainer battle gives the player's back")
  local b2, p2, wild = newBattle()
  p2.item, wild.item = nil, "LEFTOVERS"
  b2:useMove(p2, wild, "TRICK")
  Runtime.emit("battle.ended", { battle = b2 })
  eq(p2.item, "LEFTOVERS", "a wild battle keeps the swap")
  b2:useMove(wild, p2, "TRICK")
  check(texts(b2):find("But it failed", 1, true) ~= nil, "a wild mon cannot use Trick")
  local b3, p3, e3 = newBattle()
  p3.item, e3.item = nil, nil
  b3:useMove(p3, e3, "TRICK")
  check(texts(b3):find("But it failed", 1, true) ~= nil, "Trick with no items fails")
end
do
  local battle, player, enemy = newBattle()
  enemy.item = "ORAN_BERRY"
  battle:useMove(player, enemy, "BUG_BITE")
  eq(enemy.item, nil, "Bug Bite eats the berry")
  enemy.item = "LEFTOVERS"
  battle:useMove(player, enemy, "BUG_BITE")
  eq(enemy.item, "LEFTOVERS", "and leaves anything else")
end

-- Close Combat, Brick Break, Flare Blitz, Wrap, Moonblast, Flame Charge.
do
  local battle, player, enemy = newBattle()
  enemy.hp, enemy.maxHp = 999, 999
  battle:useMove(player, enemy, "CLOSE_COMBAT")
  eq(stage(battle, player, "defense") .. "/" .. stage(battle, player, "specialDefense"), "-1/-1",
    "Close Combat lowers the user's Defense and Sp. Def")
  -- Draco Meteor (Moves.SELF_DROP_MOVES): the user's Sp. Atk falls 2, and
  -- only after a hit that dealt damage.
  battle:useMove(player, enemy, "DRACO_METEOR")
  eq(stage(battle, player, "specialAttack"), -2, "Draco Meteor lowers the user's Sp. Atk by 2")
  battle.stages.player.specialAttack = 0
  local target = battle:volatile(enemy)
  target.vanished, target.chargeMove = true, "FLY"
  local hp = enemy.hp
  battle:useMove(player, enemy, "DRACO_METEOR")
  target.vanished, target.chargeMove = nil, nil
  eq(enemy.hp, hp, "a Draco Meteor that misses deals nothing")
  eq(stage(battle, player, "specialAttack"), 0, "and lowers nothing")
  battle.screens = battle.screens or {}
  battle.screens.enemy = battle.screens.enemy or {}
  battle.screens.enemy.reflect, battle.screens.enemy.lightScreen = 5, 5
  texts(battle)
  battle:useMove(player, enemy, "BRICK_BREAK")
  eq((battle.screens.enemy.reflect or 0) + (battle.screens.enemy.lightScreen or 0), 0,
    "Brick Break breaks both screens")
  local line = texts(battle)
  check(line:find("[BrokeReflectText]", 1, true) and line:find("[BrokeLightScreenText]", 1, true), "with both lines")
  local before = enemy.hp
  local mine = player.hp
  battle:useMove(player, enemy, "FLARE_BLITZ")
  local dealt = before - enemy.hp
  eq(mine - player.hp, math.max(1, math.floor(dealt / 3)), "Flare Blitz: a third of the damage back")
  battle:useMove(player, enemy, "WRAP")
  local w = battle:volatile(enemy).wrapCount
  check(w == 4 or w == 5, "Wrap traps for a count of 4 or 5 (" .. tostring(w) .. ")")
  before = enemy.hp
  battle:tickWrap(enemy)
  eq(before - enemy.hp, math.floor(enemy.maxHp / 8), "and takes 1/8 a turn")
  battle:volatile(enemy).substitute = 40
  before = enemy.hp
  battle:tickWrap(enemy)
  eq(before - enemy.hp, math.floor(enemy.maxHp / 8), "behind a Substitute too")
  eq(battle:volatile(enemy).wrapCount, w - 2, "which does not stop the count")
  battle:volatile(enemy).substitute = nil
  seq = { 0, 23, 15, 0 }  -- accuracy, critical, damage roll, effect chance
  battle:useMove(player, enemy, "MOONBLAST")
  seq = nil
  eq(stage(battle, enemy, "specialAttack"), -1, "Moonblast's drop lands on its chance")
end
-- What a hit dealt is the HP the target lost (Rules.hpLost): a Flare
-- Blitz that knocks out a foe on 10 HP takes back a third of 10, not a
-- third of the whole roll.  Same for every recoil move and for drain.
do
  local battle, player, enemy = newBattle()
  player.maxHp, player.hp = 300, 300
  enemy.hp = 10
  battle:useMove(player, enemy, "FLARE_BLITZ")
  eq(enemy.hp, 0, "Flare Blitz knocks out the foe on 10 HP")
  eq(300 - player.hp, 3, "and takes back a third of the 10 it dealt")
end
do
  local battle, player, enemy = newBattle()
  player.maxHp, player.hp = 300, 300
  enemy.hp = 12
  battle:useMove(player, enemy, "TAKE_DOWN")
  eq(enemy.hp, 0, "Take Down knocks out the foe on 12 HP")
  eq(300 - player.hp, 3, "and takes back a quarter of the 12 it dealt")
end
do
  local battle, player, enemy = newBattle()
  player.maxHp, player.hp = 300, 100
  enemy.hp = 10
  battle:useMove(player, enemy, "GIGA_DRAIN")
  eq(enemy.hp, 0, "Giga Drain knocks out the foe on 10 HP")
  eq(player.hp - 100, 5, "and heals half of the 10 it drained")
end
do
  local battle, player, enemy = newBattle()
  player.maxHp, player.hp = 300, 300
  enemy.hp, enemy.maxHp = 999, 999
  battle:useMove(player, enemy, "FLARE_BLITZ")
  local dealt = 999 - enemy.hp
  check(dealt > 3, "a Flare Blitz that does not knock out (" .. dealt .. ")")
  eq(300 - player.hp, math.floor(dealt / 3), "still takes a third of the whole hit")
end
do
  local battle, player, enemy = newBattle()
  enemy.hp, enemy.maxHp = 999, 999
  seq = { 0, 23, 15, 0 }
  battle:useMove(player, enemy, "FLAME_CHARGE")
  seq = nil
  eq(stage(battle, player, "speed"), 1, "Flame Charge raises the user's Speed")
end

-- Spikes and Toxic Spikes.
do
  local battle, player, enemy = newBattle()
  for _ = 1, 3 do battle:useMove(player, enemy, "SPIKES") end
  eq(battle.cartHazards.enemy.spikes, 3, "three layers of Spikes")
  texts(battle)
  battle:useMove(player, enemy, "SPIKES")
  check(texts(battle):find("But it failed", 1, true) ~= nil, "a fourth fails")
  local mon = newMon("AAA")
  local hp = mon.hp
  battle.enemyParty[2] = mon
  battle:spikesDamage(mon)
  eq(hp - mon.hp, math.floor(mon.maxHp / 4), "three layers take 1/4")
  battle.cartHazards.enemy.spikes = 1
  mon.hp = hp
  battle:spikesDamage(mon)
  eq(hp - mon.hp, math.floor(mon.maxHp / 8), "one layer takes 1/8")
  local bird = newMon("BIRD")
  hp = bird.hp
  battle.enemyParty[3] = bird
  battle:spikesDamage(bird)
  eq(bird.hp, hp, "a Flying type is not hurt")
end
do
  local battle, player, enemy = newBattle()
  battle:useMove(player, enemy, "TOXIC_SPIKES")
  local mon = newMon("AAA")
  battle.enemyParty[2] = mon
  battle:spikesDamage(mon)
  eq(mon.status, "poison", "one layer of Toxic Spikes poisons")
  battle:useMove(player, enemy, "TOXIC_SPIKES")
  local mon2 = newMon("AAA")
  battle.enemyParty[3] = mon2
  battle:spikesDamage(mon2)
  eq(mon2.status, "toxic", "two badly poison")
  texts(battle)
  battle:useMove(player, enemy, "TOXIC_SPIKES")
  check(texts(battle):find("But it failed", 1, true) ~= nil, "a third fails")
  local steel = newMon("STEELY")
  battle.enemyParty[4] = steel
  battle:spikesDamage(steel)
  eq(steel.status, nil, "a Steel type is not poisoned")
  local poison = newMon("POISONY")
  battle.enemyParty[5] = poison
  battle:spikesDamage(poison)
  eq(battle.cartHazards.enemy.toxic, 0, "a grounded Poison type picks them up")
end

-- Rapid Spin blows both kinds away.
do
  local battle, player, enemy = newBattle()
  MOVES.RAPID_SPIN = { id = "RAPID_SPIN", name = "RAPID_SPIN", power = 50, type = "NORMAL", accuracy = 100, pp = 10,
    effect = "EFFECT_RAPID_SPIN", effectChance = 0, effectChanceRaw = 0 }
  battle:useMove(enemy, player, "TOXIC_SPIKES")
  texts(battle)
  battle:useMove(player, enemy, "RAPID_SPIN")
  local line = texts(battle)
  eq(battle.cartHazards.player.toxic, 0, "Rapid Spin clears Toxic Spikes")
  check(line:find("[BlewToxicSpikesText]", 1, true) and not line:find("blew away SPIKES", 1, true),
    "with Polished's line and not the Spikes one (" .. line .. ")")
  battle:useMove(enemy, player, "SPIKES")
  battle:useMove(enemy, player, "TOXIC_SPIKES")
  battle:useMove(player, enemy, "RAPID_SPIN")
  eq(battle.cartHazards.player.spikes + battle.cartHazards.player.toxic, 0, "and Spikes with them")
  check(not battle.spikes.player, "the engine's flag is down")
end

-- U-turn.
do
  local first, second = newMon("AAA", { "U_TURN" }), newMon("BIRD")
  local battle, player, enemy = newBattle(first, "AAA", { party = { first, second } })
  enemy.hp, enemy.maxHp = 999, 999
  battle:useMove(player, enemy, "U_TURN")
  check(battle.player == second, "U-turn sends in the next able mon")
  check(texts(battle):find("[BattleText_WentBackToPlayer]", 1, true) ~= nil, "with Polished's line")
  local e1, e2 = newMon("AAA", { "U_TURN" }), newMon("ROCKY")
  local b2, p2 = newBattle("AAA", e1, { trainer = true, enemyParty = { e1, e2 } })
  p2.hp, p2.maxHp = 999, 999
  b2:useMove(b2.enemy, p2, "U_TURN")
  check(b2.enemy == e2, "a trainer's U-turn sends in its next mon")
  local b3, p3, wild = newBattle()
  p3.hp, p3.maxHp = 999, 999
  b3:useMove(wild, p3, "U_TURN")
  check(b3.enemy == wild, "a wild mon has nobody to switch to")
end

-- Roar: never misses; wild, the user's level must be at least the target's.
do
  local battle, player, enemy = newBattle()
  enemy.level = 60
  battle:useMove(player, enemy, "ROAR")
  check(not battle.over, "a lower-level Roar fails against a wild mon")
  enemy.level = 50
  battle:useMove(player, enemy, "ROAR")
  check(battle.over, "at the same level it ends the battle")
  local e1, e2 = newMon("AAA"), newMon("ROCKY")
  local b2, p2 = newBattle("AAA", e1, { trainer = true, enemyParty = { e1, e2 } })
  b2.firstMover = "player"
  b2:useMove(p2, b2.enemy, "ROAR")
  check(b2.enemy == e2, "in a trainer battle the next mon is dragged out, even moving first")
end

-- Explosion, Skill Swap.
do
  local battle, player, enemy = newBattle()
  enemy.hp, enemy.maxHp = 999, 999
  battle:useMove(player, enemy, "EXPLOSION")
  eq(player.hp, 0, "Explosion: the user faints")
  local b2, p2, e2 = newBattle()
  b2:useMove(p2, e2, "SKILL_SWAP")
  check(texts(b2):find("But it failed", 1, true) ~= nil, "Skill Swap fails until the abilities (PR 4)")
end

-- Every move in a real cache runs as an effect the engine has.
local root = os.getenv("POKEPORT_POLISHED_CACHE")
if not root then
  local home = os.getenv("HOME") or ""
  local guess = home .. "/.local/share/love/pokeport-test-caches/mod_cache/gleaming_crystal/polished-v18/data/generated"
  local f = io.open(guess .. "/moves.lua", "r")
  if f then f:close() root = guess end
end
if root then
  local ok, real = pcall(dofile, root .. "/moves.lua")
  if ok and type(real) == "table" then
    -- What the real registry holds: the engine's records, the full markers
    -- for every effect Crystal's moves use (Effects' tables name them all)
    -- and the cart's.
    local known2 = {}
    for id in pairs(records) do known2[id] = true end
    for _, t in ipairs({ Effects.AFTER_ANIM, Effects.STAT_CHANGES, Effects.NO_CHECKHIT, Effects.CHARGE }) do
      for id in pairs(t) do known2[id] = true end
    end
    local walked, plain, missing = 0, 0, {}
    for id, m in pairs(real) do
      if type(m) == "table" and m.effect then
        walked = walked + 1
        local effect = Moves.effectFor(m, known2)
        if effect == "EFFECT_NORMAL_HIT" and m.effect ~= "EFFECT_NORMAL_HIT" then missing[#missing + 1] = id .. ":" .. m.effect end
        if effect == "EFFECT_NORMAL_HIT" then plain = plain + 1 end
      end
    end
    table.sort(missing)
    eq(#missing, 0, "every cached move (" .. walked .. ") has its effect (" .. table.concat(missing, " ") .. ")")
  end
else
  print("(no Polished cache: the walk over every move is skipped)")
end

-- Polished's status animations (StatusAnims.lua; gpicart's playtest,
-- 2026-11-18): the shared ANIM_* on the status lines, in Polished's order.
do
  local function shape(list)
    local out = {}
    for _, e in ipairs(list or {}) do
      if e.kind == "cart-anim" then out[#out + 1] = e.anim .. "@" .. e.side
      elseif e.kind == "move" then out[#out + 1] = "move:" .. tostring(e.move)
      elseif e.text then
        local t = tostring(e.text)
        if t:find("is confused") then out[#out + 1] = "is-confused"
        elseif t:find("became confused") or t:find("BecameConfused") then out[#out + 1] = "became-confused"
        elseif e.kind == "status" then out[#out + 1] = "status:" .. tostring(e.status)
        else out[#out + 1] = e.kind end
      end
    end
    return table.concat(out, " ")
  end
  -- The foe moves first with Confuse Ray; the player is checked that turn.
  local battle, _, enemy = newBattle(newMon("AAA", { "TACKLE" }), newMon("AAA", { "CONFUSE_RAY" }))
  enemy.stats.speed = 999
  local line = shape(battle:takeTurn({ kind = "move", move = "TACKLE", index = 1 }))
  check(line:find("move:CONFUSE_RAY ANIM_CONFUSED@player became-confused is-confused ANIM_CONFUSED@player "
    .. "move:TACKLE", 1, true),
    "Confuse Ray first: the stars, the line, then the same turn's check with the stars again (" .. line .. ")")
  -- Thunder Wave: ANIM_PAR before its line; full paralysis plays it after.
  battle, _, enemy = newBattle(newMon("AAA", { "TACKLE" }), newMon("AAA", { "THUNDER_WAVE" }))
  enemy.stats.speed = 999
  line = shape(battle:takeTurn({ kind = "move", move = "TACKLE", index = 1 }))
  check(line:find("ANIM_PAR@player status:paralyze", 1, true), "Thunder Wave: ANIM_PAR, then the line (" .. line .. ")")
  local player
  battle, player, enemy = newBattle(newMon("AAA", { "TACKLE" }), newMon("AAA", { "TACKLE" }))
  player.status = "paralyze"
  seq = { 0 }
  battle:takeEvents()
  check(not battle:canAct(player, "TACKLE"), "a roll of 0 is full paralysis")
  seq = nil
  line = shape(battle:takeEvents())
  check(line:find("message ANIM_PAR@player", 1, true), "full paralysis: the line, then ANIM_PAR (" .. line .. ")")
  -- Sleep: ANIM_SLP before FastAsleepText.
  player.status, player.statusTurns = "sleep", 3
  battle:canAct(player, "TACKLE")
  line = shape(battle:takeEvents())
  eq(line, "ANIM_SLP@player message", "still asleep: ANIM_SLP, then the line")
  player.status, player.statusTurns = nil, nil
  -- Attraction: the line, then ANIM_IN_LOVE.
  battle:volatile(player).attract = true
  battle:canAct(player, "TACKLE")
  line = shape(battle:takeEvents())
  check(line:find("^message ANIM_IN_LOVE@player"), "in love: the line, then ANIM_IN_LOVE (" .. line .. ")")
  battle:volatile(player).attract = nil
  -- Frozen and not thawing: the line, then ANIM_FRZ.
  player.status = "freeze"
  seq = { 255 }
  battle:canAct(player, "TACKLE")
  seq = nil
  eq(shape(battle:takeEvents()), "message ANIM_FRZ@player", "frozen solid: the line, then ANIM_FRZ")
  player.status = nil
  -- No animation for a status that does not land.
  player.status = "burn"
  battle:applyStatus(player, "paralyze", enemy)
  check(not shape(battle:takeEvents()):find("ANIM_", 1, true), "a status that fails plays nothing")
  player.status = nil
  battle:volatile(player).confuseCount = 3
  battle:applyConfusion(player, nil, enemy)
  check(not shape(battle:takeEvents()):find("ANIM_", 1, true), "nor does confusing a confused mon")
end

-- The screen side: the event plays its animation through animForId and
-- leaves the queue; with nothing playing it is skipped.
do
  local StatusAnims = require("cart.runtime.battle.StatusAnims")
  local FakeState = { advanced = 0 }
  function FakeState:advanceQueue() FakeState.advanced = FakeState.advanced + 1 table.remove(self.queue, 1) end
  local Patch = require("cart.runtime.Patch")
  StatusAnims.patchState(FakeState, Patch)
  local played = {}
  local state = setmetatable({ queue = {
    { kind = "cart-anim", anim = "ANIM_CONFUSED", side = "player" },
    { kind = "move", move = "TACKLE" },
  }, scene = true }, { __index = FakeState })
  function state:animForId(id, side)
    played[#played + 1] = id .. "@" .. side
    return self.scene
  end
  state:advanceQueue()
  eq(table.concat(played, ","), "ANIM_CONFUSED@player", "the queue plays the status animation")
  eq(#state.queue, 1, "and drops its event")
  eq(FakeState.advanced, 0, "the next event waits for the animation")
  state.queue = { { kind = "cart-anim", anim = "ANIM_PAR", side = "enemy" }, { kind = "move", move = "TACKLE" } }
  state.scene = false
  state:advanceQueue()
  eq(FakeState.advanced, 1, "with BATTLE SCENE off nothing plays and the queue goes on")
  eq(#state.queue, 0, "past the move")
end

print(string.format("%d/%d checks passed", checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
