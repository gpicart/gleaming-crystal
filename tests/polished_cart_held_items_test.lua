-- Polished's held items in battle (cart/runtime/battle/HeldItems.lua, phase
-- 4, PR 6a).  The expected numbers and outcomes are worked out from Polished
-- 3.2.3's effect_commands.asm, core.asm and home/battle.asm: a synthetic
-- battle per item.  The harness is the abilities' (polished_cart_abilities2_test.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Moves = require("cart.runtime.battle.Moves")
local Rules = require("cart.runtime.battle.Rules")
local Abilities = require("cart.runtime.battle.Abilities")
local Abilities2 = require("cart.runtime.battle.Abilities2")
local Identity = require("cart.runtime.battle.Identity")
local HeldItems = require("cart.runtime.battle.HeldItems")
local Damage = require("cart.runtime.battle.Damage")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local Battle = require("src.battle.gen2.Battle")
local Mon = require("src.battle.gen2.Mon")
local Hooks = require("src.mods.Hooks")
local Events = require("src.mods.Events")
local Runtime = require("src.mods.Runtime")

local TYPES = {}
for i, t in ipairs({ "NORMAL", "FIGHTING", "FLYING", "POISON", "GROUND", "ROCK", "BUG", "GHOST", "STEEL",
    "FIRE", "WATER", "GRASS", "ELECTRIC", "PSYCHIC_TYPE", "ICE", "DRAGON", "DARK", "FAIRY", "CURSE_TYPE" }) do
  TYPES[t] = { id = t, index = i, category = i <= 9 and "physical" or "special" }
end
-- id, power, type, accuracy, effect, category ("STATUS" for 0 power), priority, chance
local SPECS = {
  { "TACKLE", 40, "NORMAL", 100, "EFFECT_NORMAL_HIT", "PHYSICAL" },
  { "STRENGTH", 80, "NORMAL", 100, "EFFECT_NORMAL_HIT", "PHYSICAL" },
  { "SWIFT", 60, "NORMAL", 100, "EFFECT_ALWAYS_HIT", "SPECIAL" },
  { "QUICK_ATTACK", 40, "NORMAL", 100, "EFFECT_PRIORITY_HIT", "PHYSICAL", 1 },
  { "EMBER", 40, "FIRE", 100, "EFFECT_NORMAL_HIT", "SPECIAL" },
  { "FLAMETHROWER", 90, "FIRE", 100, "EFFECT_NORMAL_HIT", "SPECIAL" },
  { "WATER_GUN", 40, "WATER", 100, "EFFECT_NORMAL_HIT", "SPECIAL" },
  { "THUNDERSHOCK", 40, "ELECTRIC", 100, "EFFECT_NORMAL_HIT", "SPECIAL" },
  { "VINE_WHIP", 45, "GRASS", 100, "EFFECT_NORMAL_HIT", "PHYSICAL" },
  { "MUD_SLAP", 20, "GROUND", 100, "EFFECT_NORMAL_HIT", "SPECIAL" },
  { "BITE", 60, "DARK", 100, "EFFECT_NORMAL_HIT", "PHYSICAL" },
  { "LICK", 30, "GHOST", 100, "EFFECT_NORMAL_HIT", "PHYSICAL" },
  { "DOUBLE_EDGE", 120, "NORMAL", 100, "EFFECT_RECOIL_HIT", "PHYSICAL" },
  { "ABSORB", 20, "GRASS", 100, "EFFECT_LEECH_HIT", "SPECIAL" },
  { "FIRE_PUNCH", 75, "FIRE", 100, "EFFECT_BURN_HIT", "PHYSICAL", 0, 10 },
  { "HEADBUTT", 70, "NORMAL", 100, "EFFECT_FLINCH_HIT", "PHYSICAL", 0, 30 },
  { "FIRE_FANG", 65, "FIRE", 95, "EFFECT_BURN_HIT", "PHYSICAL", 0, 10 },
  { "FURY_ATTACK", 15, "NORMAL", 100, "EFFECT_MULTI_HIT", "PHYSICAL" },
  { "EXPLOSION", 250, "NORMAL", 100, "EFFECT_EXPLOSION", "PHYSICAL" },
  { "HYPER_VOICE", 90, "NORMAL", 100, "EFFECT_NORMAL_HIT", "SPECIAL" },
  { "SHADOW_BALL", 80, "GHOST", 100, "EFFECT_NORMAL_HIT", "SPECIAL" },
  { "GROWL", 0, "NORMAL", 100, "EFFECT_ATTACK_DOWN" },
  { "THUNDER_WAVE", 0, "ELECTRIC", 100, "EFFECT_PARALYZE" },
  { "GLARE", 0, "NORMAL", 100, "EFFECT_PARALYZE" },
  { "SPORE", 0, "GRASS", 100, "EFFECT_SLEEP" },
  { "TOXIC", 0, "POISON", 100, "EFFECT_TOXIC" },
  { "WILL_O_WISP", 0, "FIRE", 100, "EFFECT_BURN" },
  { "CONFUSE_RAY", 0, "GHOST", 100, "EFFECT_CONFUSE" },
  { "REST", 0, "PSYCHIC_TYPE", 100, "EFFECT_HEAL" },
  { "SKILL_SWAP", 0, "PSYCHIC_TYPE", 100, "EFFECT_SKILL_SWAP" },
  { "KNOCK_OFF", 65, "DARK", 100, "EFFECT_KNOCK_OFF", "PHYSICAL" },
  { "ROAR", 0, "NORMAL", 100, "EFFECT_ROAR", nil, -6 },
  { "LEECH_SEED", 0, "GRASS", 100, "EFFECT_LEECH_SEED" },
  { "SPIKES", 0, "GROUND", 100, "EFFECT_SPIKES" },
  { "SMOKESCREEN", 0, "NORMAL", 100, "EFFECT_ACCURACY_DOWN" },
  { "MACH_PUNCH", 40, "FIGHTING", 100, "EFFECT_PRIORITY_HIT", "PHYSICAL", 1 },
  { "PSYSTRIKE", 100, "PSYCHIC_TYPE", 100, "EFFECT_PSYSTRIKE", "SPECIAL" },
}
local cacheMoves = {}
for _, s in ipairs(SPECS) do
  cacheMoves[s[1]] = { effect = s[5], power = s[2], type = s[3], accuracy = s[4],
    accuracyRaw = s[4], category = s[6] or "STATUS", priority = s[7] or 0 }
end

local records = {}
for id, r in pairs(Battle.MOVE_EFFECT_RECORDS) do records[id] = r end
for _, id in ipairs({ "EFFECT_NORMAL_HIT", "EFFECT_ALWAYS_HIT", "EFFECT_PRIORITY_HIT", "EFFECT_COUNTER",
    "EFFECT_MIRROR_COAT", "EFFECT_SELFDESTRUCT", "EFFECT_TRAP_TARGET", "EFFECT_RAPID_SPIN", "EFFECT_RECOIL_HIT",
    "EFFECT_LEECH_HIT", "EFFECT_MULTI_HIT", "EFFECT_FLINCH_HIT", "EFFECT_ATTACK_DOWN", "EFFECT_ACCURACY_DOWN" }) do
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
Moves.register(mod, nil)
Abilities.register(mod, nil)
Abilities2.register(mod, nil)
check(records.EFFECT_ABILITY_CHECKED and records.EFFECT_ABILITY_CHECKED.run ~= nil, "the checked-move record")

local MOVES = {}
for id, m in pairs(cacheMoves) do
  MOVES[id] = { id = id, name = id, power = m.power, type = m.type, accuracy = m.accuracy, pp = 10,
    effect = Moves.effectFor(m, records), effectChance = 0, effectChanceRaw = 0 }
end
for _, s in ipairs(SPECS) do
  if s[8] then MOVES[s[1]].effectChanceRaw = math.floor(s[8] * 255 / 100) end
end

local GROWTH = { GROWTH_MEDIUM_FAST = { numerator = 1, denominator = 1, squared = 0, linear = 0, constant = 0 } }
local function species(id, types)
  return { id = id, name = id, baseStats = { hp = 60, attack = 60, defense = 60, speed = 60,
    specialAttack = 60, specialDefense = 60 }, types = types, catchRate = 100, baseExp = 60,
    growthRate = "GROWTH_MEDIUM_FAST", genderRatio = 127, levelMoves = {}, evolutions = {} }
end
local POKEMON = { growthRates = GROWTH }
local SPECIES_TYPES = { AAA = { "NORMAL", "NORMAL" }, BBB = { "NORMAL", "NORMAL" }, BIRD = { "NORMAL", "FLYING" },
  GHOSTY = { "GHOST", "GHOST" }, GRASSY = { "GRASS", "GRASS" }, GROUNDY = { "GROUND", "GROUND" },
  STEELY = { "STEEL", "STEEL" }, FIREY = { "FIRE", "FIRE" }, ROCKY = { "ROCK", "ROCK" },
  ELECTRO = { "ELECTRIC", "ELECTRIC" }, DARKY = { "DARK", "DARK" } }
for id, types in pairs(SPECIES_TYPES) do POKEMON[id] = species(id, types) end

-- Paraphrased lines (the real ones come from the ROM): the tests look for
-- the words that tell them apart.
local TEXT = require("tests.gen2_battle_text_fixture")()
for label, line in pairs({
  AttackMissedText = "{USER}'s\nattack missed!{PROMPT}",
  DoesntAffectText = "It doesn't affect\n{TARGET}!{PROMPT}",
  TraceActivationText = "{USER} traced\n{STRBUF}!{PROMPT}",
  BattleText_IntimidateResisted = "{TARGET}'s {STRBUF}\nresists Intimidate!{PROMPT}",
  ButItFailedText = "But it failed!{PROMPT}",
  ShudderedText = "{TARGET}\nshuddered!{PROMPT}",
  ForewarnText = "{TARGET} has\n{STRBUF}!{PROMPT}",
  FriskedItemText = "{USER} found\n{STRBUF}!{PROMPT}",
  NotifyPressure = "{USER} is under\npressure!{PROMPT}",
  NotifyMoldBreaker = "{USER} breaks\nthe mold!{PROMPT}",
  NotifyNeutralizingGas = "Gas filled\nthe area!{PROMPT}",
  NotifyCloudNine = "The weather is\nsuppressed!{PROMPT}",
  NotifyUnnerve = "{TARGET} won't\neat Berries!{PROMPT}",
  HPIsFullText = "{USER}'s\nHP is full!{PROMPT}",
  RegainedHealthText = "{USER}\nregained health!{PROMPT}",
  FirePoweredUpText = "{USER}'s Fire\nis powered up!{PROMPT}",
  CannotUseText = "{TARGET} cannot\nuse {STRBUF}!{PROMPT}",
  EnduredText = "{TARGET}\nendured the hit!{PROMPT}",
  BecameHealthyText = "{USER}\nbecame healthy!{PROMPT}",
  ConfusedNoMoreText = "{USER} is\nconfused no more!{PROMPT}",
  NoLongerInfatuatedText = "{USER} is no\nlonger in love!{PROMPT}",
  SuckedUpOozeText = "{USER} sucked\nup the ooze!{PROMPT}",
  AngerPointMaximizedAttackText = "{USER} maxed\nits Attack!{PROMPT}",
  ItemCantBeStolenText = "{TARGET}'s item\nstays put!{PROMPT}",
  UnaffectedText = "{TARGET} is\nunaffected!{PROMPT}",
  SwappedAbilitiesText = "They swapped\nabilities!{PROMPT}",
  BattleText_ReflectFaded = "{STRBUF} Reflect\nfaded!{PROMPT}",
  BattleText_LightScreenFell = "{STRBUF} Light\nScreen fell!{PROMPT}",
  BouncedBackText = "{USER} bounced\n{STRBUF} back!{PROMPT}",
  StartPerishBodyText = "Both will faint\nin 3 turns!{PROMPT}",
  FellInLoveText = "{TARGET}\nfell in love!{PROMPT}",
  IsHurtText = "{USER}\nis hurt!{PROMPT}",
  ProtectedByItemText = "{TARGET} is\nprotected by {STRBUF}.{PROMPT}",
  BattleText_UserItemLetItMoveFirst = "{USER}'s\n{STRBUF} let it move first.{PROMPT}",
}) do TEXT[label] = TEXT[label] or line end

local DATA = {
  pokemon = POKEMON, moves = MOVES, gen2MoveEffects = records, text = TEXT,
  type_chart = { battleRules = require("tests.gen2_battle_rules_fixture")(), types = TYPES, matchups = {
    { attacker = "NORMAL", defender = "GHOST", multiplier = 0 },
    { attacker = "GHOST", defender = "NORMAL", multiplier = 0 },
    { attacker = "ELECTRIC", defender = "GROUND", multiplier = 0 },
    { attacker = "GROUND", defender = "FLYING", multiplier = 0 },
    { attacker = "FIRE", defender = "GRASS", multiplier = 20 },
    { attacker = "FIRE", defender = "STEEL", multiplier = 20 },
    { attacker = "FIRE", defender = "FIRE", multiplier = 5 },
    { attacker = "FIRE", defender = "ROCK", multiplier = 5 },
    { attacker = "WATER", defender = "FIRE", multiplier = 20 },
  }, foresightMatchups = { { attacker = "NORMAL", defender = "GHOST" } } },
  items = {},
}
local cache = { data = function(_, name)
  if name == "moves" then return cacheMoves end
  if name == "constants" then return { abilityOrder = { "NO_ABILITY", "STURDY", "LEVITATE" } } end
  if name == "names" then return { abilities = { [1] = "Sturdy", [2] = "Levitate" } } end
  return {}
end }
Rules.apply(mod, cache, nil)
Moves.apply(mod, cache, nil)
Abilities.apply(mod, cache, nil)
Abilities2.apply(mod, cache, nil)
HeldItems.apply(mod, cache, nil)

-- Each test species gets the ability it is built with.
local nextSpecies = 0
local function withAbility(ability, types, speed)
  nextSpecies = nextSpecies + 1
  local id = "MON" .. nextSpecies
  POKEMON[id] = species(id, SPECIES_TYPES[types or "AAA"] or { types, types })
  if speed then POKEMON[id].baseStats.speed = speed end
  Identity.state.species[id] = { abilities = { ability, ability, ability } }
  return id
end

local seq
local function battleRandom(n)
  local v = seq and table.remove(seq, 1)
  if v == nil then v = (n or 1) - 1 end  -- the top roll: no critical, 100%, every hit lands
  return math.min(v, (n or 1) - 1)
end
local function newMon(id, moves, level)
  local mon = Mon.new(DATA, id or "AAA", level or 50, { dvs = { attack = 8, defense = 8, speed = 8, special = 8 } })
  mon.moves = {}
  for _, m in ipairs(moves or { "TACKLE" }) do mon.moves[#mon.moves + 1] = { id = m, pp = 10, maxPp = 10 } end
  mon.gender = "male"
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
  return battle, battle.player, battle.enemy
end
local function texts(battle)
  local out = {}
  for _, e in ipairs(battle:takeEvents()) do if e.text then out[#out + 1] = tostring(e.text) end end
  return table.concat(out, " / ")
end
-- The box's line breaks (\n, and \v \f from the ROM's text) read as spaces.
local function has(line, word)
  return (line:gsub("[\n\v\f]", " ")):find((word:gsub("[\n\v\f]", " ")), 1, true) ~= nil
end
local function stage(battle, mon, stat) return battle.stages[battle:sideOf(mon)][stat] or 0 end
local function damage(battle, user, target, moveId)
  local d = battle:hitOnce(user, target, battle:moveDef(moveId), { calculateOnly = true, moveId = moveId })
  return d
end

local function zeros(n)
  local out = {}
  for i = 1, n or 30 do out[i] = 0 end
  return out
end
local function hpOf(mon) return mon.maxHp or mon.stats.hp end
-- The items, as the cache carries them: the held effect and its parameter.
local ITEMS = {
  CHOICE_BAND = { "HELD_CHOICE", 0 }, CHOICE_SCARF = { "HELD_CHOICE", 2 }, CHOICE_SPECS = { "HELD_CHOICE", 3 },
  MUSCLE_BAND = { "HELD_CATEGORY_BOOST", 0 }, WISE_GLASSES = { "HELD_CATEGORY_BOOST", 1 },
  SILK_SCARF = { "HELD_TYPE_BOOST", 0 }, METRONOME_I = { "HELD_METRONOME", 0 },
  PUNCHINGLOVE = { "HELD_PUNCHING_GLOVE", 0 }, LIFE_ORB = { "HELD_LIFE_ORB", 0 },
  ASSAULT_VEST = { "HELD_ASSAULT_VEST", 0 }, EXPERT_BELT = { "HELD_EXPERT_BELT", 0 },
  EVIOLITE = { "HELD_EVIOLITE", 50 }, QUICK_POWDER = { "HELD_QUICK_POWDER", 0 },
  IRON_BALL = { "HELD_IRON_BALL", 0 }, QUICK_CLAW = { "HELD_QUICK_CLAW", 20 },
  LAGGING_TAIL = { "HELD_LAGGING_TAIL", 0 }, LOADED_DICE = { "HELD_LOADED_DICE", 0 },
  SAFE_GOGGLES = { "HELD_SAFETY_GOGGLES", 0 }, COVERT_CLOAK = { "HELD_COVERT_CLOAK", 0 },
  PROTECT_PADS = { "HELD_PROTECTIVE_PADS", 0 }, CLEAR_AMULET = { "HELD_CLEAR_AMULET", 0 },
  KINGS_ROCK = { "HELD_FLINCH_UP", 10 }, RAZOR_FANG = { "HELD_FLINCH_UP", 10 },
}
for id, row in pairs(ITEMS) do
  DATA.items[id] = { id = id, name = id:gsub("_", " "), heldEffect = row[1], heldParameter = row[2] }
end
POKEMON.DITTO = species("DITTO", { "NORMAL", "NORMAL" })
Identity.state.species.DITTO = { abilities = { "LIMBER", "LIMBER", "IMPOSTER" } }
local NORMAL = function(param) return param == 0 and "NORMAL" or nil end

local function holding(mon, item) mon.item = item return mon end
local function mods(battle, user, target, moveId, moveType)
  local def = battle:moveDef(moveId)
  return HeldItems.damage(battle, user, target, def, moveId, moveType or def.type, NORMAL)
end
local function list(out)
  local parts = {}
  for _, m in ipairs(out.itemMods) do parts[#parts + 1] = m[1] .. "/" .. m[2] end
  return table.concat(parts, " ")
end

-- ------------------------------------------------- damagecalc's item arm
do
  local battle, p, e = newBattle("AAA", "BBB")
  eq(list(mods(battle, holding(p, "CHOICE_BAND"), e, "TACKLE")), "3/2", "Choice Band: x1.5 on a physical move")
  eq(list(mods(battle, p, e, "SWIFT")), "", "and nothing on a special one")
  eq(list(mods(battle, holding(p, "CHOICE_SPECS"), e, "SWIFT")), "3/2", "Choice Specs: x1.5 on a special move")
  eq(list(mods(battle, p, e, "TACKLE")), "", "and nothing on a physical one")
  eq(list(mods(battle, holding(p, "CHOICE_SCARF"), e, "TACKLE")), "", "Choice Scarf: no damage boost")
  eq(list(mods(battle, holding(p, "MUSCLE_BAND"), e, "TACKLE")), "11/10", "Muscle Band: x1.1 physical")
  eq(list(mods(battle, p, e, "SWIFT")), "", "Muscle Band: not special")
  eq(list(mods(battle, holding(p, "WISE_GLASSES"), e, "SWIFT")), "11/10", "Wise Glasses: x1.1 special")
  eq(list(mods(battle, holding(p, "SILK_SCARF"), e, "TACKLE")), "6/5", "Silk Scarf: x1.2 on its type")
  eq(list(mods(battle, p, e, "EMBER")), "", "and not on another")
  eq(list(mods(battle, p, e, "EMBER", "NORMAL")), "6/5", "the type after Pixilate and friends")
  eq(list(mods(battle, holding(p, "PUNCHINGLOVE"), e, "MACH_PUNCH")), "11/10", "Punching Glove: x1.1 on a punch")
  eq(list(mods(battle, p, e, "TACKLE")), "", "and not on Tackle")
  eq(list(mods(battle, holding(p, "LIFE_ORB"), e, "SWIFT")), "13/10", "Life Orb: x1.3")
  check(mods(battle, holding(p, "EXPERT_BELT"), e, "TACKLE").expertBelt, "Expert Belt: asked after the matchup")
  p.item = nil
  eq(list(mods(battle, p, holding(e, "ASSAULT_VEST"), "SWIFT")), "2/3", "Assault Vest: 2/3 on a special move")
  eq(list(mods(battle, p, e, "TACKLE")), "", "and nothing on a physical one")
  local psy = { id = "PSYSTRIKE", effect = "EFFECT_PSYSTRIKE", type = "PSYCHIC_TYPE", power = 100 }
  Moves.state.categories.PSYSTRIKE = "special"
  eq(list(HeldItems.damage(battle, p, e, psy, "PSYSTRIKE", "PSYCHIC_TYPE", NORMAL)), "",
    "Assault Vest: not on Psystrike, which hits Defense")
  e.item = "EVIOLITE"
  eq(mods(battle, p, e, "TACKLE").boosts, 0, "Eviolite: nothing for a species that does not evolve")
  HeldItems.state.canEvolve.BBB = true
  eq(mods(battle, p, e, "TACKLE").boosts, 1, "Eviolite: one more x1.5 when it evolves")
  eq(mods(battle, p, e, "SWIFT").boosts, 1, "on the special side too")
  HeldItems.state.canEvolve.BBB = nil
end

-- Metronome: the same move counts up from the second use, to x2.
do
  local battle, p, e = newBattle(holding(newMon("AAA", { "TACKLE", "STRENGTH" }), "METRONOME_I"), "BBB")
  e.hp, e.maxHp = 999, 999
  e.stats.hp = 999
  local seen = {}
  for _ = 1, 7 do
    seen[#seen + 1] = list(mods(battle, p, e, "TACKLE"))
    battle:useMove(p, e, "TACKLE")
    e.hp = 999
  end
  -- Read before each use, the boost the previous use had (DoMove counts
  -- before the damage): x1 on the first, x1.2 on the second, x2 from the sixth.
  eq(table.concat(seen, ","), ",,6/5,7/5,8/5,9/5,10/5", "Metronome: x1.2 per consecutive use, up to x2")
  battle:useMove(p, e, "STRENGTH")
  eq(list(mods(battle, p, e, "STRENGTH")), "", "another move starts it over")
  battle:useMove(p, e, "STRENGTH")
  battle:useMove(p, e, "STRUGGLE")
  battle:useMove(p, e, "STRENGTH")
  eq(list(mods(battle, p, e, "STRENGTH")), "6/5", "Struggle resets the count but is not the last move")
end

-- Through the whole formula: the Choice Band and Expert Belt hits.
do
  local battle, p, e = newBattle("AAA", "BBB")
  local plain = damage(battle, p, e, "STRENGTH")
  p.item = "CHOICE_BAND"
  local band = damage(battle, p, e, "STRENGTH")
  check(band > plain and math.abs(band - plain * 1.5) <= 2,
    "Choice Band in the hit (" .. plain .. " -> " .. band .. ")")
  local b2, p2, e2 = newBattle("AAA", "GRASSY")
  local fire = damage(b2, p2, e2, "EMBER")
  p2.item = "EXPERT_BELT"
  local belted = damage(b2, p2, e2, "EMBER")
  check(belted > fire and math.abs(belted - fire * 1.2) <= 2,
    "Expert Belt on a super-effective hit (" .. fire .. " -> " .. belted .. ")")
  eq(damage(b2, p2, e2, "TACKLE"),
    (function() p2.item = nil local d = damage(b2, p2, e2, "TACKLE") p2.item = "EXPERT_BELT" return d end)(),
    "and nothing on a neutral one")
end
do
  -- Damage.calc's Expert Belt: on the matchup byte, after the abilities.
  local base = { level = 50, power = 80, category = "special", attack = 100, defense = 100, moveType = "FIRE",
    attackerTypes = { "NORMAL" }, defenderTypes = { "GRASS" }, noVariation = true,
    matchups = { { attacker = "FIRE", defender = "GRASS", multiplier = 20 } } }
  local plain = Damage.calc(base)
  base.expertBelt = true
  local belt = Damage.calc(base)
  -- (2*50/5+2) * 80 * 100 / 100 / 50 + 2 = 37; x32 = 1184, x1.2 = 1420; /16 = 74 and 88.
  eq(plain .. "/" .. belt, "74/88", "Expert Belt: x1.2 on the matchup product, before the /16")
  base.defenderTypes = { "NORMAL" }
  eq(Damage.calc(base), 37, "and not on a neutral matchup")
end

-- --------------------------------------------------------------- GetSpeed
do
  local battle, p, e = newBattle("AAA", "BBB")
  local base = battle:effectiveSpeed(p)
  p.item = "IRON_BALL"
  eq(battle:effectiveSpeed(p), math.floor(base / 2), "Iron Ball halves Speed")
  p.item = "CHOICE_SCARF"
  eq(battle:effectiveSpeed(p), math.floor(base * 3 / 2), "Choice Scarf: x1.5")
  p.item = "QUICK_POWDER"
  eq(battle:effectiveSpeed(p), base, "Quick Powder: nothing for a mon that is not Ditto")
  local b2, ditto = newBattle(holding(newMon("DITTO"), "QUICK_POWDER"), "BBB")
  local d = ditto.stats.speed
  eq(b2:effectiveSpeed(ditto), d * 2, "Quick Powder: x2 for Ditto")
end

-- --------------------------------------------------------- CheckMoveSpeed
do
  local slow = newMon(withAbility("RUN_AWAY", "AAA", 20))
  local fast = newMon(withAbility("RUN_AWAY", "BBB", 120))
  local battle, p, e = newBattle(holding(slow, "QUICK_CLAW"), fast)
  texts(battle)
  seq = { 19 }
  eq(battle:orderOf("TACKLE", "TACKLE"), "player", "Quick Claw: a roll under 20 out of 100 moves the slower first")
  seq = nil
  check(has(texts(battle), "let it move first"), "with its line")
  seq = { 20 }
  eq(battle:orderOf("TACKLE", "TACKLE"), "enemy", "and 20 does not")
  seq = nil
  eq(battle:orderOf("TACKLE", "QUICK_ATTACK"), "enemy", "priority still comes first")
  e.item = "QUICK_CLAW"
  seq = { 0, 0 }
  eq(battle:orderOf("TACKLE", "TACKLE"), "enemy", "both claws: they cancel, the faster goes first")
  seq = nil
  e.item, p.item = nil, "LAGGING_TAIL"
  local b2, p2, e2 = newBattle(holding(newMon(withAbility("RUN_AWAY", "AAA", 120)), "LAGGING_TAIL"),
    newMon(withAbility("RUN_AWAY", "BBB", 20)))
  eq(b2:orderOf("TACKLE", "TACKLE"), "enemy", "Lagging Tail: the faster holder goes last")
  e2.item = "LAGGING_TAIL"
  eq(b2:orderOf("TACKLE", "TACKLE"), "player", "two tails cancel")
  check(HeldItems.state.stats.quickClaw > 0 and HeldItems.state.stats.laggingTail > 0, "counted")
end

-- --------------------------------------------------------- CheckUsableMove
do
  local mon = holding(newMon("AAA", { "TACKLE", "STRENGTH", "GROWL" }), "CHOICE_BAND")
  local battle, p, e = newBattle(mon, "BBB")
  check(not battle:moveDisabled(p, "STRENGTH"), "Choice Band: nothing locked before a move is chosen")
  battle:canAct(p, "TACKLE")
  check(battle:moveDisabled(p, "STRENGTH") and battle:moveDisabled(p, "GROWL"), "Choice Band: the others are locked")
  check(not battle:moveDisabled(p, "TACKLE"), "and the chosen move is not")
  eq(#battle:usableMoves(p), 1, "the pool has one move")
  p.moves[1].pp = 0
  check(not battle:hasUsableMoves(p), "the locked move out of PP: Struggle")
  p.moves[1].pp = 10
  p.item = nil
  check(not battle:moveDisabled(p, "STRENGTH"), "the item gone: no lock")
  p.item = "CHOICE_SPECS"
  check(battle:moveDisabled(p, "STRENGTH"), "another Choice item picks up the slot already chosen")
  battle:clearVolatile(p)
  check(not battle:moveDisabled(p, "STRENGTH"), "a switch clears it")
  p.item = "ASSAULT_VEST"
  check(battle:moveDisabled(p, "GROWL") and not battle:moveDisabled(p, "STRENGTH"), "Assault Vest: no status move")
  local gorilla = newMon(withAbility("GORILLA_TACTICS"), { "TACKLE", "STRENGTH" })
  local b2, g = newBattle(gorilla, "BBB")
  b2:canAct(g, "STRENGTH")
  check(b2:moveDisabled(g, "TACKLE") and not b2:moveDisabled(g, "STRENGTH"), "Gorilla Tactics locks like a Choice item")
  -- The AI's pool.
  local foe = holding(newMon("BBB", { "TACKLE", "GROWL" }), "CHOICE_SCARF")
  local b3, _, e3 = newBattle("AAA", foe)
  b3:canAct(e3, "GROWL")
  local pool = b3:usableMoves(e3)
  eq(#pool == 1 and pool[1].id, "GROWL", "the AI picks from the locked move only")
  -- Sleep Talk's pick (inside a move) sees only Disable.
  local stack = Abilities.state.stack
  stack[#stack + 1] = { battle = battle, attacker = p, defender = e }
  p.item = "ASSAULT_VEST"
  check(not battle:moveDisabled(p, "GROWL"), "inside a move only Disable counts")
  stack[#stack] = nil
end

-- ------------------------------------------------------------- Loaded Dice
do
  local Effects = require("src.battle.gen2.Effects")
  local battle, p, e = newBattle(holding(newMon("AAA"), "LOADED_DICE"), "BBB")
  local stack = Abilities.state.stack
  stack[#stack + 1] = { battle = battle, attacker = p, defender = e }
  eq(Effects.hitCount("EFFECT_MULTI_HIT", function() return 0 end), 4, "Loaded Dice: 4 hits on a low roll")
  eq(Effects.hitCount("EFFECT_MULTI_HIT", function() return 1 end), 5, "and 5 on a high one")
  p.item = nil
  eq(Effects.hitCount("EFFECT_MULTI_HIT", function() return 0 end), 2, "without it, 2 on the lowest roll")
  stack[#stack] = nil
end

-- ------------------------------------------------------------------ guards
do
  local battle, p, e = newBattle("AAA", holding(newMon("BBB"), "SAFE_GOGGLES"))
  eq(Moves.hooks.statusMatchup(battle, e, "SPORE", p), "immune", "Safety Goggles: the powders miss")
  eq(Moves.hooks.statusMatchup(battle, e, "TOXIC", p), "matchup", "and other moves are as before")
  battle:useMove(p, e, "SPORE")
  eq(e.status, nil, "Spore does not put the holder to sleep")
  check(not Moves.hooks.weatherHurts(battle, e, "sandstorm"), "no sandstorm damage")
  check(Moves.hooks.weatherHurts(battle, p, "sandstorm"), "the other side still takes it")
  local b2, p2, e2 = newBattle(holding(newMon("AAA"), "SAFE_GOGGLES"), withAbility("EFFECT_SPORE"))
  seq = { 0, 0 }
  Abilities2.contact(b2, p2, e2)
  seq = nil
  eq(p2.status, nil, "Effect Spore cannot touch a holder of Safety Goggles")
end
do
  local battle, p, e = newBattle("AAA", holding(newMon("BBB"), "COVERT_CLOAK"))
  local stack = Abilities.state.stack
  stack[#stack + 1] = { battle = battle, attacker = p, defender = e }
  seq = { 0 }
  check(battle:effectChanceFailed(MOVES.FIRE_PUNCH, e), "Covert Cloak: no secondary effect")
  seq = { 0 }
  e.item = nil
  check(not battle:effectChanceFailed(MOVES.FIRE_PUNCH, e), "without it the roll of 0 lands")
  seq = nil
  stack[#stack] = nil
end
do
  local battle, p, e = newBattle(holding(newMon("AAA"), "PROTECT_PADS"), withAbility("STATIC"))
  seq = zeros()
  battle:useMove(p, e, "TACKLE")
  seq = nil
  eq(p.status, nil, "Protective Pads: Static is not touched")
  check(not Abilities.contact(MOVES.TACKLE, "TACKLE", battle, p), "no contact")
  p.item = "PUNCHINGLOVE"
  check(not Abilities.contact(MOVES.MACH_PUNCH, "MACH_PUNCH", battle, p), "Punching Glove: a punch makes no contact")
  check(Abilities.contact(MOVES.TACKLE, "TACKLE", battle, p), "Tackle still does")
end
do
  local battle, p, e = newBattle("AAA", holding(newMon("BBB"), "CLEAR_AMULET"))
  texts(battle)
  battle:useMove(p, e, "GROWL")
  local line = texts(battle)
  eq(stage(battle, e, "attack"), 0, "Clear Amulet: the foe's Growl drops nothing")
  check(has(line, "protected by CLEAR AMULET"), "with its line (" .. line .. ")")
  battle:changeStageAgainstMist(e, e, "attack", -1)
  eq(stage(battle, e, "attack"), -1, "its own drops go through")
  local b2, p2, e2 = newBattle(withAbility("INTIMIDATE"), holding(newMon("BBB"), "CLEAR_AMULET"))
  eq(stage(b2, e2, "attack"), 0, "Intimidate is refused too")
end

-- ------------------------------------------------------------------ flinch
do
  local function try(attacker, defender, moveId, r)
    local battle, p, e = newBattle(attacker, defender)
    seq = { r }
    HeldItems.flinch(battle, { attacker = p, defender = e, def = battle:moveDef(moveId), moveId = moveId, dealt = 10 })
    seq = nil
    return battle:volatile(e).flinched == true
  end
  check(try(holding(newMon("AAA"), "KINGS_ROCK"), "BBB", "TACKLE", 9), "King's Rock: a roll of 9 out of 100 flinches")
  check(not try(holding(newMon("AAA"), "KINGS_ROCK"), "BBB", "TACKLE", 10), "and 10 does not")
  check(try(holding(newMon("AAA"), "RAZOR_FANG"), "BBB", "TACKLE", 9), "Razor Fang the same")
  check(not try(holding(newMon("AAA"), "KINGS_ROCK"), "BBB", "HEADBUTT", 0), "not on a move that flinches already")
  check(not try(holding(newMon("AAA"), "KINGS_ROCK"), withAbility("SHIELD_DUST"), "TACKLE", 0),
    "not through Shield Dust")
  check(try(newMon(withAbility("STENCH")), "BBB", "TACKLE", 9), "Stench: 10% in battle")
  check(not try(newMon(withAbility("STENCH")), "BBB", "TACKLE", 10), "and only 10%")
  check(try(holding(newMon(withAbility("SERENE_GRACE")), "KINGS_ROCK"), "BBB", "TACKLE", 19),
    "Serene Grace doubles King's Rock")
  -- A fang's own 10% (Moves.MOVE_FLINCH), the one roll whatever is held.
  check(try(newMon("AAA"), "BBB", "FIRE_FANG", 9), "Fire Fang: a roll of 9 flinches")
  check(not try(newMon("AAA"), "BBB", "FIRE_FANG", 10), "and 10 does not")
  check(not try(holding(newMon("AAA"), "KINGS_ROCK"), "BBB", "FIRE_FANG", 10),
    "the King's Rock does not add to a fang's roll")
  check(not try(newMon("AAA"), withAbility("SHIELD_DUST"), "FIRE_FANG", 0), "a fang: not through Shield Dust")
  check(try(newMon(withAbility("SERENE_GRACE")), "BBB", "FIRE_FANG", 19), "Serene Grace doubles a fang's")
  check(not try(newMon(withAbility("SHEER_FORCE")), "BBB", "FIRE_FANG", 0), "Sheer Force takes a fang's away")
  -- (Inner Focus drops any flinch, a fang's too, when the turn starts: Rules.lua.)
  -- In a real move.
  local battle, p, e = newBattle(holding(newMon("AAA"), "KINGS_ROCK"), "BBB")
  seq = zeros(40)
  battle:useMove(p, e, "TACKLE")
  seq = nil
  check(battle:volatile(e).flinched == true, "King's Rock after a real Tackle")
end

print(string.format("%d/%d checks passed", checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
