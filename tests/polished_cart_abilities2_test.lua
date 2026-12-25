-- Polished's abilities in battle, part 2 (cart/runtime/battle/Abilities2.lua,
-- phase 4, PR 5).  The expected numbers and outcomes are worked out here
-- from Polished 3.3.0's abilities.asm, endturn.asm and core.asm, not by
-- calling the module: a synthetic battle per ability, its banner and what
-- it changed.  The harness is part 1's (polished_cart_abilities_test.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Moves = require("cart.runtime.battle.Moves")
local Rules = require("cart.runtime.battle.Rules")
local Abilities = require("cart.runtime.battle.Abilities")
local Abilities2 = require("cart.runtime.battle.Abilities2")
local Identity = require("cart.runtime.battle.Identity")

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
  { "GUST", 40, "FLYING", 100, "EFFECT_NORMAL_HIT", "SPECIAL" },
  { "SANDSTORM", 0, "ROCK", 100, "EFFECT_SANDSTORM" },
  { "SOLARBEAM", 120, "GRASS", 100, "EFFECT_SOLARBEAM", "SPECIAL" },
  { "FALSE_SWIPE", 40, "NORMAL", 100, "EFFECT_FALSE_SWIPE", "PHYSICAL" },
  { "GROWTH", 0, "NORMAL", 100, "EFFECT_GROWTH" },
  { "MOONLIGHT", 0, "FAIRY", 100, "EFFECT_HEALING_LIGHT" },
  { "ENCORE", 0, "NORMAL", 100, "EFFECT_ENCORE" },
  { "DISABLE", 0, "NORMAL", 100, "EFFECT_DISABLE" },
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
    "EFFECT_LEECH_HIT", "EFFECT_MULTI_HIT", "EFFECT_FLINCH_HIT", "EFFECT_ATTACK_DOWN", "EFFECT_ACCURACY_DOWN",
    "EFFECT_FALSE_SWIPE", "EFFECT_SOLARBEAM" }) do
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
local TEXT = require("tests.polished_text_labels")(require("tests.gen2_battle_text_fixture")())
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
  IsTormentedText = "{TARGET}\nis tormented!{PROMPT}",
  BattleText_MegaSolCharged = "{USER} took\nin its own light!{PROMPT}",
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
  items = { LEFTOVERS = { id = "LEFTOVERS", name = "LEFTOVERS" }, ORAN_BERRY = { id = "ORAN_BERRY",
    name = "ORAN BERRY", pocket = "BERRIES" } },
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
require("cart.runtime.battle.MoveLocks").apply(nil)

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

-- --------------------------------------------------------------- contact
do
  local battle, p, e = newBattle("AAA", withAbility("STATIC"))
  texts(battle)
  seq = zeros()
  battle:useMove(p, e, "TACKLE")
  seq = nil
  local line = texts(battle)
  eq(p.status, "paralyze", "Static: a contact hit paralyzes the attacker (30%, rolled 0)")
  check(has(line, "Static!"), "with the banner (" .. line .. ")")
  local b2, p2, e2 = newBattle("AAA", withAbility("STATIC"))
  b2:useMove(p2, e2, "TACKLE")
  eq(p2.status, nil, "Static: nothing on a roll of 9 out of 10")
  local b3, p3, e3 = newBattle("AAA", withAbility("STATIC"))
  seq = zeros()
  b3:useMove(p3, e3, "SWIFT")
  seq = nil
  eq(p3.status, nil, "Static: a special move makes no contact")
  local b4, p4, e4 = newBattle("ELECTRO", withAbility("STATIC"))
  seq = zeros()
  b4:useMove(p4, e4, "TACKLE")
  seq = nil
  eq(p4.status, nil, "Static: an Electric type cannot be paralyzed")
  local b5, p5, e5 = newBattle(withAbility("LIMBER"), withAbility("STATIC"))
  texts(b5)
  seq = zeros()
  b5:useMove(p5, e5, "TACKLE")
  seq = nil
  local l5 = texts(b5)
  eq(p5.status, nil, "Static: Limber refuses it")
  check(not has(l5, "Static!"), "and silently (" .. l5 .. ")")
end
do
  local battle, p, e = newBattle("AAA", withAbility("FLAME_BODY"))
  seq = zeros()
  battle:useMove(p, e, "TACKLE")
  seq = nil
  eq(p.status, "burn", "Flame Body burns the attacker")
  local b2, p2, e2 = newBattle("AAA", withAbility("POISON_POINT"))
  seq = zeros()
  b2:useMove(p2, e2, "TACKLE")
  seq = nil
  eq(p2.status, "poison", "Poison Point poisons the attacker")
  local b3, p3, e3 = newBattle(withAbility("POISON_TOUCH"), "AAA")
  texts(b3)
  seq = zeros()
  b3:useMove(p3, e3, "TACKLE")
  seq = nil
  local l3 = texts(b3)
  eq(e3.status, "poison", "Poison Touch poisons the target")
  check(has(l3, "Poison Touch!"), "with the attacker's banner (" .. l3 .. ")")
end
do
  -- EffectSporeAbility: one byte under 85 poisons, under 169 paralyzes,
  -- else sleep; then the 30% roll.
  local function spore(r, attackerTypes)
    local battle, p, e = newBattle(attackerTypes or "AAA", withAbility("EFFECT_SPORE"))
    seq = { r, 0 }
    Abilities2.contact(battle, p, e)
    seq = nil
    return p.status
  end
  eq(spore(0), "poison", "Effect Spore: a third poisons")
  eq(spore(1), "paralyze", "Effect Spore: a third paralyzes")
  eq(spore(2), "sleep", "Effect Spore: a third puts to sleep")
  eq(spore(0, "GRASSY"), nil, "Effect Spore: a Grass type is immune")
  local battle, p, e = newBattle(withAbility("OVERCOAT"), withAbility("EFFECT_SPORE"))
  seq = { 0, 0 }
  Abilities2.contact(battle, p, e)
  seq = nil
  eq(p.status, nil, "Effect Spore: Overcoat is immune")
end
do
  local battle, p, e = newBattle("AAA", withAbility("CUTE_CHARM"))
  seq = zeros()
  battle:useMove(p, e, "TACKLE")
  seq = nil
  check(not battle:volatile(p).attract, "Cute Charm: two males, no love")
  local b2, p2, e2 = newBattle("AAA", withAbility("CUTE_CHARM"))
  e2.gender = "female"
  texts(b2)
  seq = zeros()
  b2:useMove(p2, e2, "TACKLE")
  seq = nil
  local line = texts(b2)
  check(b2:volatile(p2).attract == true, "Cute Charm: the attacker falls in love")
  check(has(line, "Cute Charm!") and has(line, "fell in love"), "with the banner and the line (" .. line .. ")")
end
do
  local battle, p, e = newBattle("AAA", withAbility("PERISH_BODY"))
  battle:useMove(p, e, "TACKLE")
  eq(battle:volatile(p).perish, 4, "Perish Body: the attacker counts down")
  eq(battle:volatile(e).perish, 4, "and so does the holder")
  check(has(texts(battle), "Perish Body!"), "with the banner")
end
do
  local battle, p, e = newBattle(newMon("AAA", { "SWIFT" }), withAbility("CURSED_BODY"))
  seq = zeros()
  battle:useMove(p, e, "SWIFT")
  seq = nil
  eq(battle:volatile(p).disabled, "SWIFT", "Cursed Body disables the move that hit it (contact or not)")
  check(has(texts(battle), "Cursed Body!"), "with the banner")
end
do
  local battle, p, e = newBattle("AAA", withAbility("AFTERMATH"))
  e.hp = 1
  texts(battle)
  battle:useMove(p, e, "TACKLE")
  local line = texts(battle)
  eq(hpOf(p) - p.hp, math.floor(hpOf(p) / 4), "Aftermath: a contact KO costs the attacker a quarter")
  check(has(line, "Aftermath!"), "with the banner (" .. line .. ")")
  local b2, p2, e2 = newBattle(withAbility("DAMP"), withAbility("AFTERMATH"))
  e2.hp = 1
  b2:useMove(p2, e2, "TACKLE")
  eq(p2.hp, hpOf(p2), "Aftermath: Damp stops it")
  local b3, p3, e3 = newBattle("AAA", withAbility("AFTERMATH"))
  e3.hp = 1
  b3:useMove(p3, e3, "SWIFT")
  eq(p3.hp, hpOf(p3), "Aftermath: not on a special move")
end
do
  local first, second = newMon("AAA"), newMon("BBB")
  local battle, p, e = newBattle(withAbility("MOXIE"), first, { trainer = true, enemyParty = { first, second } })
  e.hp = 1
  battle:useMove(p, e, "TACKLE")
  eq(stage(battle, p, "attack"), 1, "Moxie: +1 Attack for a KO while the foe has more")
  local b2, p2, e2 = newBattle(withAbility("MOXIE"), "AAA")
  e2.hp = 1
  b2:useMove(p2, e2, "TACKLE")
  eq(stage(b2, p2, "attack"), 0, "Moxie: nothing for the last mon (a wild one)")
end
do
  local b1, p1, e1 = newBattle("AAA", "BBB")
  b1:useMove(p1, e1, "STRENGTH")
  local one = hpOf(e1) - e1.hp
  local b2, p2, e2 = newBattle(withAbility("PARENTAL_BOND"), "BBB")
  Abilities2.state.secondHit = true
  local quarter = damage(b2, p2, e2, "STRENGTH")
  Abilities2.state.secondHit = false
  b2:useMove(p2, e2, "STRENGTH")
  local two = hpOf(e2) - e2.hp
  check(quarter > 0 and quarter < one, "Parental Bond's second hit is smaller (" .. quarter .. " of " .. one .. ")")
  eq(two, one + quarter, "Parental Bond: a second hit at a quarter")
  local b3, p3, e3 = newBattle(withAbility("PARENTAL_BOND"), "BBB")
  b3:useMove(p3, e3, "FURY_ATTACK")
  local b4, p4, e4 = newBattle("AAA", "BBB")
  b4:useMove(p4, e4, "FURY_ATTACK")
  eq(hpOf(e3) - e3.hp, hpOf(e4) - e4.hp, "Parental Bond: not on a multi-hit move")
end

-- ---------------------------------------------------- speed and priority
do
  local battle, p = newBattle(withAbility("SWIFT_SWIM"), "AAA")
  local dry = battle:effectiveSpeed(p)
  battle.weather = "rain"
  eq(battle:effectiveSpeed(p), dry * 2, "Swift Swim: x2 Speed in the rain")
  battle.weather = "sun"
  eq(battle:effectiveSpeed(p), dry, "and not in the sun")
  local bS, pS = newBattle(withAbility("SLUSH_RUSH"), "AAA")
  local still = bS:effectiveSpeed(pS)
  bS.weather = "hail"
  eq(bS:effectiveSpeed(pS), still * 2, "Slush Rush: x2 Speed in hail")
  local b2, p2 = newBattle(withAbility("CHLOROPHYLL"), withAbility("CLOUD_NINE"))
  b2.weather = "sun"
  local plain = newBattle("AAA", "BBB")
  eq(b2:effectiveSpeed(p2), plain:effectiveSpeed(plain.player), "Chlorophyll: nothing under Cloud Nine")
  local b3, p3 = newBattle(withAbility("QUICK_FEET"), "AAA")
  local base = b3:effectiveSpeed(p3)
  p3.status = "paralyze"
  eq(b3:effectiveSpeed(p3), math.floor(base * 3 / 2), "Quick Feet: x1.5 with a status, paralysis not halving")
end
do
  local slow = newMon(withAbility("PRANKSTER", nil, 10), { "GROWL", "TACKLE" })
  local fast = newMon(withAbility("KEEN_EYE", nil, 150))
  local battle = newBattle(slow, fast)
  eq(battle:orderOf("GROWL", "TACKLE"), "player", "Prankster: a status move goes first")
  eq(battle:orderOf("TACKLE", "TACKLE"), "enemy", "Prankster: not a damaging one")
  local b2, p2, e2 = newBattle(withAbility("PRANKSTER"), "DARKY")
  texts(b2)
  b2:useMove(p2, e2, "GROWL")
  local line = texts(b2)
  eq(stage(b2, e2, "attack"), 0, "Prankster: a Dark type is immune to the boosted move")
  check(has(line, "doesn't affect"), "with the line (" .. line .. ")")
end

-- ---------------------------------------------------------- the move
do
  local battle, p, e = newBattle(newMon("AAA", { "GROWL" }), withAbility("MAGIC_BOUNCE"))
  texts(battle)
  battle:useMove(p, e, "GROWL")
  local line = texts(battle)
  eq(stage(battle, e, "attack") .. "/" .. stage(battle, p, "attack"), "0/-1", "Magic Bounce: Growl comes back")
  check(has(line, "Magic Bounce!") and has(line, "bounced"), "with the banner and the line (" .. line .. ")")
  eq(p.moves[1].pp, 9, "the user spends one PP, the bouncer none")
  local b2, p2, e2 = newBattle(withAbility("MOLD_BREAKER"), withAbility("MAGIC_BOUNCE"))
  b2:useMove(p2, e2, "GROWL")
  eq(stage(b2, e2, "attack"), -1, "Magic Bounce: Mold Breaker gets through")
  local b3, p3, e3 = newBattle(withAbility("MAGIC_BOUNCE"), withAbility("MAGIC_BOUNCE"))
  b3:useMove(p3, e3, "GROWL")
  eq(stage(b3, p3, "attack"), -1, "Magic Bounce: a bounced move does not bounce again")
  local b4, p4, e4 = newBattle("AAA", withAbility("MAGIC_BOUNCE"))
  b4:useMove(p4, e4, "TACKLE")
  check(e4.hp < hpOf(e4), "Magic Bounce: a damaging move is not bounced")
end
do
  local b1, p1, e1 = newBattle("AAA", "BBB")
  b1:volatile(e1).substitute = 40
  b1:useMove(p1, e1, "TACKLE")
  eq(e1.hp, hpOf(e1), "a Substitute takes the hit")
  local b2, p2, e2 = newBattle(withAbility("INFILTRATOR"), "BBB")
  b2:volatile(e2).substitute = 40
  b2:useMove(p2, e2, "TACKLE")
  check(e2.hp < hpOf(e2), "Infiltrator: the hit goes through the Substitute")
  eq(b2:volatile(e2).substitute, 40, "and the Substitute stays")
  local bs, ps, es = newBattle("AAA", "BBB")
  bs:volatile(es).substitute = 40
  Abilities.SOUND_MOVES.TACKLE = true
  bs:useMove(ps, es, "TACKLE")
  Abilities.SOUND_MOVES.TACKLE = nil
  check(es.hp < hpOf(es) and bs:volatile(es).substitute == 40, "a sound move goes through the Substitute too")
  local b3, p3, e3 = newBattle(withAbility("INFILTRATOR"), "BBB")
  local open = damage(b3, p3, e3, "TACKLE")
  b3.screens.enemy.reflect = 5
  local stack = Abilities.state.stack
  stack[#stack + 1] = { battle = b3, attacker = p3, defender = e3 }
  local through = damage(b3, p3, e3, "TACKLE")
  stack[#stack] = nil
  eq(through, open, "Infiltrator: Reflect does not halve it")
  check(damage(b3, p3, e3, "TACKLE") < open, "(the same hit without Infiltrator's move: halved)")
end

-- ----------------------------------------------------------- end of turn
local function weatherTick(battle, weather)
  battle.weather, battle.weatherTurns = weather, 5
  texts(battle)
  battle:tickWeather()
  return texts(battle)
end
do
  local battle, p = newBattle(withAbility("RAIN_DISH"), "AAA")
  p.hp = 10
  local line = weatherTick(battle, "rain")
  eq(p.hp, 10 + math.floor(hpOf(p) / 16), "Rain Dish: 1/16 in the rain")
  check(has(line, "Rain Dish!") and has(line, "regained"), "with the banner (" .. line .. ")")
  local b2, p2 = newBattle(withAbility("DRY_SKIN"), "AAA")
  p2.hp = 10
  weatherTick(b2, "rain")
  eq(p2.hp, 10 + math.floor(hpOf(p2) / 8), "Dry Skin: 1/8 in the rain")
  local b3, p3 = newBattle(withAbility("DRY_SKIN"), "AAA")
  weatherTick(b3, "sun")
  eq(hpOf(p3) - p3.hp, math.floor(hpOf(p3) / 8), "Dry Skin: -1/8 in the sun")
  local b4, p4 = newBattle(withAbility("SOLAR_POWER"), "AAA")
  weatherTick(b4, "sun")
  eq(hpOf(p4) - p4.hp, math.floor(hpOf(p4) / 8), "Solar Power: -1/8 in the sun")
  local b5, p5, e5 = newBattle(withAbility("ICE_BODY"), "AAA")
  p5.hp = 10
  weatherTick(b5, "hail")
  eq(p5.hp, 10 + math.floor(hpOf(p5) / 16), "Ice Body: no hail damage, 1/16 back")
  eq(hpOf(e5) - e5.hp, math.floor(hpOf(e5) / 16), "(the foe takes the hail)")
  local b6, p6 = newBattle(withAbility("RAIN_DISH"), withAbility("CLOUD_NINE"))
  p6.hp = 10
  weatherTick(b6, "rain")
  eq(p6.hp, 10, "Rain Dish: nothing under Cloud Nine")
end
do
  for _, a in ipairs({ "SAND_VEIL", "SAND_RUSH", "SAND_FORCE", "OVERCOAT", "MAGIC_GUARD" }) do
    local battle, p = newBattle(withAbility(a), "AAA")
    weatherTick(battle, "sandstorm")
    eq(p.hp, hpOf(p), a .. ": no sandstorm damage")
  end
  local battle, p, e = newBattle("AAA", withAbility("CLOUD_NINE"))
  weatherTick(battle, "sandstorm")
  eq(p.hp .. "/" .. e.hp, hpOf(p) .. "/" .. hpOf(e), "Cloud Nine: no sandstorm damage at all")
  eq(battle.weatherTurns, 4, "but the count goes on")
end
do
  local battle, p = newBattle(withAbility("SHED_SKIN"), "AAA")
  p.status = "burn"
  seq = { 0, 2 }  -- the speed tie's coin, then Shed Skin's 3 in 10
  battle:tickWeather()
  seq = nil
  eq(p.status, nil, "Shed Skin: 3 of 10 cure")
  local b2, p2 = newBattle(withAbility("SHED_SKIN"), "AAA")
  p2.status = "burn"
  seq = { 0, 3 }
  b2:tickWeather()
  seq = nil
  eq(p2.status, "burn", "Shed Skin: the fourth does not")
  local b3, p3 = newBattle(withAbility("HYDRATION"), "AAA")
  p3.status = "poison"
  weatherTick(b3, "rain")
  eq(p3.status, nil, "Hydration: cured in the rain")
end
do
  local battle, p = newBattle(withAbility("SPEED_BOOST"), "AAA")
  battle:tickScreens()
  eq(stage(battle, p, "speed"), 0, "Speed Boost: not on the turn it came in")
  battle:volatile(p).turnsTaken = 1
  battle:tickScreens()
  eq(stage(battle, p, "speed"), 1, "Speed Boost: +1 at the end of a turn")
  local b2, p2 = newBattle(withAbility("MOODY"), "AAA")
  seq = { 0, 0, 1 }  -- the speed tie's coin, the raised stat, the lowered one
  b2:tickScreens()
  seq = nil
  eq(stage(b2, p2, "attack") .. "/" .. stage(b2, p2, "defense"), "2/-1",
    "Moody: +2 to one stat, -1 to another (not the same)")
end
do
  local battle, p = newBattle(withAbility("POISON_HEAL"), "AAA")
  p.status, p.hp = "poison", 10
  battle:tickStatus(p)
  eq(p.hp, 10 + math.floor(hpOf(p) / 8), "Poison Heal: 1/8 back instead of the poison")
  p.status, p.toxicCounter, p.hp = "toxic", 3, hpOf(p)
  battle:tickStatus(p)
  eq(p.hp .. "/" .. p.toxicCounter, hpOf(p) .. "/4", "Poison Heal at full HP: nothing, but Toxic counts on")
  local b2, p2 = newBattle(withAbility("MAGIC_GUARD"), "AAA")
  p2.status = "burn"
  b2:tickStatus(p2)
  eq(p2.hp, hpOf(p2), "Magic Guard: no burn damage")
  b2:volatile(p2).leechSeed = true
  b2:tickSeedAndCurse(p2)
  eq(p2.hp, hpOf(p2), "Magic Guard: no Leech Seed")
  check(b2:volatile(p2).leechSeed == true, "(the seed stays)")
  b2:volatile(p2).wrapCount, b2:volatile(p2).wrapMove = 3, "WRAP"
  b2:tickWrap(p2)
  eq(p2.hp .. "/" .. b2:volatile(p2).wrapCount, hpOf(p2) .. "/3",
    "Magic Guard: no trap damage, and the count stays (Polished's HandleWrap)")
end
do
  local battle, p, e = newBattle("AAA", withAbility("LIQUID_OOZE"))
  battle:volatile(e).leechSeed = true
  p.hp = 50
  texts(battle)
  battle:tickSeedAndCurse(e)
  local line = texts(battle)
  local sapped = math.floor(hpOf(e) / 8)
  eq(hpOf(e) - e.hp, sapped, "Leech Seed saps the Liquid Ooze holder")
  eq(p.hp, 50 - sapped, "and the seeder loses what it would have healed")
  check(has(line, "Liquid Ooze!") and has(line, "ooze"), "with the banner (" .. line .. ")")
end

-- ------------------------------------------------------- the hazards
do
  local battle, p = newBattle("AAA", "BBB", { party = { newMon("AAA"), newMon(withAbility("LEVITATE")) } })
  battle.cartHazards = { player = { spikes = 1, toxic = 1 } }
  battle.spikes = { player = true }
  battle:switch(2)
  local mon = battle.player
  eq(mon.hp .. "/" .. tostring(mon.status), hpOf(mon) .. "/nil", "Levitate: no Spikes, no Toxic Spikes")
  local b2 = newBattle("AAA", "BBB", { party = { newMon("AAA"), newMon(withAbility("MAGIC_GUARD")) } })
  b2.cartHazards = { player = { spikes = 1, toxic = 0 } }
  b2.spikes = { player = true }
  b2:switch(2)
  eq(b2.player.hp, hpOf(b2.player), "Magic Guard: no Spikes")
  local b3 = newBattle("AAA", "BBB", { party = { newMon("AAA"), newMon("BBB") } })
  b3.cartHazards = { player = { spikes = 1, toxic = 0 } }
  b3.spikes = { player = true }
  b3:switch(2)
  eq(hpOf(b3.player) - b3.player.hp, math.floor(hpOf(b3.player) / 8), "(and the same switch without: 1/8)")
  check(p ~= nil, "the battle started")
end

-- ------------------------------------------------- escape and switching
do
  local battle = newBattle(withAbility("RUN_AWAY", nil, 10), newMon(withAbility("SHADOW_TAG", nil, 200)))
  check(battle:tryRun() == true, "Run Away: always gets away, Shadow Tag or not")
  local b2 = newBattle(newMon("AAA"), newMon(withAbility("SHADOW_TAG")))
  check(b2:tryRun() == false and b2.runRefused == true, "Shadow Tag: no running, and the turn is not spent")
  check(b2:switchLocked() == true, "Shadow Tag: no switching")
  local b3 = newBattle(newMon("GHOSTY"), newMon(withAbility("SHADOW_TAG")))
  check(b3:switchLocked() == false and b3:tryRun() == true, "a Ghost type is never held")
  local b4 = newBattle(newMon(withAbility("SHADOW_TAG")), newMon(withAbility("SHADOW_TAG")))
  check(b4:switchLocked() == false, "two Shadow Tags cancel out")
  local b5 = newBattle(newMon("AAA"), newMon(withAbility("MAGNET_PULL")))
  local b6 = newBattle(newMon("STEELY"), newMon(withAbility("MAGNET_PULL")))
  check(b5:switchLocked() == false and b6:switchLocked() == true, "Magnet Pull holds only Steel types")
  local b7 = newBattle(newMon("BIRD"), newMon(withAbility("ARENA_TRAP")))
  local b8 = newBattle(newMon(withAbility("LEVITATE")), newMon(withAbility("ARENA_TRAP")))
  local b9 = newBattle(newMon("AAA"), newMon(withAbility("ARENA_TRAP")))
  check(not b7:switchLocked() and not b8:switchLocked() and b9:switchLocked(),
    "Arena Trap holds only grounded mons")
  local b10 = newBattle(newMon(withAbility("RUN_AWAY")), "AAA")
  b10:volatile(b10.enemy).trapsTarget = true
  check(b10:switchLocked() == false, "Run Away switches out of Mean Look")
  eq(Abilities2.trappedBy(b2, b2.enemy), nil, "the Shadow Tag holder itself is free")
end
do
  local out = newMon(withAbility("NATURAL_CURE"))
  local battle = newBattle(out, "AAA", { party = { out, newMon("BBB") } })
  out.status = "poison"
  battle:switch(2)
  eq(out.status, nil, "Natural Cure: cured on the way out")
  local regen = newMon(withAbility("REGENERATOR"))
  local b2 = newBattle(regen, "AAA", { party = { regen, newMon("BBB") } })
  regen.hp = 10
  b2:switch(2)
  eq(regen.hp, 10 + math.floor(hpOf(regen) / 3), "Regenerator: a third back on the way out")
end

do
  -- Light Metal halves the weight Low Kick reads (PR 5b).
  local light = newMon(withAbility("LIGHT_METAL"))
  local battle = newBattle(newMon("BBB"), "AAA")
  battle.enemy = light
  eq(Moves.hooks.weight(battle, battle.player, light, 1001), 500, "Light Metal: the weight halved (1001 -> 500)")
  eq(Moves.lowKickPower(Moves.hooks.weight(battle, battle.player, light, 1001)), 80,
    "... so Low Kick goes from 100 to 80 power (50.0 kg reaches its row)")
  eq(Moves.hooks.weight(battle, battle.player, battle.player, 1001), 1001, "no Light Metal: the weight")
  local breaker = newMon(withAbility("MOLD_BREAKER"))
  local b2 = newBattle(breaker, "AAA")
  b2.enemy = light
  eq(Moves.hooks.weight(b2, breaker, light, 1001), 1001, "Mold Breaker ignores Light Metal")
end

-- -------------------------------------------- Polished 3.3.0's additions
do
  -- Iron Barbs: an eighth back on contact, also when the hit took the holder.
  local battle, p, e = newBattle("AAA", withAbility("IRON_BARBS"))
  texts(battle)
  battle:useMove(p, e, "TACKLE")
  local line = texts(battle)
  eq(hpOf(p) - p.hp, math.floor(hpOf(p) / 8), "Iron Barbs: an eighth from the attacker")
  check(has(line, "Iron Barbs!") and has(line, "is hurt"), "with its banner and line (" .. line .. ")")
  local b2, p2, e2 = newBattle("AAA", withAbility("IRON_BARBS"))
  e2.hp = 1
  b2:useMove(p2, e2, "TACKLE")
  check(e2.hp == 0 and p2.hp < hpOf(p2), "Iron Barbs: the holder's last hit hurts too")
  local b3, p3, e3 = newBattle("AAA", withAbility("IRON_BARBS"))
  b3:useMove(p3, e3, "SWIFT")
  eq(p3.hp, hpOf(p3), "Iron Barbs: nothing without contact")
  for _, a in ipairs({ "MAGIC_GUARD", "MOLD_BREAKER" }) do
    local b4, p4, e4 = newBattle(withAbility(a), withAbility("IRON_BARBS"))
    b4:useMove(p4, e4, "TACKLE")
    eq(p4.hp, hpOf(p4), "Iron Barbs: nothing against " .. a)
  end
  -- CheckSubHit: a Substitute, also one the hit breaks, stops it.
  local b5, p5, e5 = newBattle("AAA", withAbility("IRON_BARBS"))
  b5:volatile(e5).substitute = 1
  b5:useMove(p5, e5, "TACKLE")
  eq(p5.hp, hpOf(p5), "Iron Barbs: nothing through a Substitute, broken or not")
  local b6, p6, e6 = newBattle(withAbility("INFILTRATOR"), withAbility("IRON_BARBS"))
  b6:volatile(e6).substitute = 40
  b6:useMove(p6, e6, "TACKLE")
  check(p6.hp < hpOf(p6), "Iron Barbs: Infiltrator reaches it")
end
do
  -- Tangling Hair.
  local battle, p, e = newBattle("AAA", withAbility("TANGLING_HAIR"))
  texts(battle)
  battle:useMove(p, e, "TACKLE")
  local line = texts(battle)
  eq(stage(battle, p, "speed"), -1, "Tangling Hair: the attacker's Speed falls")
  check(has(line, "Tangling Hair!"), "with its banner (" .. line .. ")")
  local b2, p2, e2 = newBattle(withAbility("CLEAR_BODY"), withAbility("TANGLING_HAIR"))
  texts(b2)
  b2:useMove(p2, e2, "TACKLE")
  line = texts(b2)
  check(stage(b2, p2, "speed") == 0 and not has(line, "Tangling"), "Clear Body: nothing, in silence (" .. line .. ")")
end
do
  -- Bad Dreams.
  local battle, p, e = newBattle(withAbility("BAD_DREAMS"), "AAA")
  e.status = "sleep"
  texts(battle)
  battle:tickScreens()
  local line = texts(battle)
  eq(hpOf(e) - e.hp, math.floor(hpOf(e) / 8), "Bad Dreams: an eighth from a sleeping foe")
  check(has(line, "Bad Dreams!") and has(line, "tormented"), "with its banner and line (" .. line .. ")")
  eq(p.hp, hpOf(p), "and nothing from its holder")
  local b2, _, e2 = newBattle(withAbility("BAD_DREAMS"), "AAA")
  b2:tickScreens()
  eq(e2.hp, hpOf(e2), "Bad Dreams: an awake foe is spared")
  local b3, _, e3 = newBattle(withAbility("BAD_DREAMS"), withAbility("MAGIC_GUARD"))
  e3.status = "sleep"
  b3:tickScreens()
  eq(e3.hp, hpOf(e3), "Bad Dreams: Magic Guard is spared")
  local b4, _, e4 = newBattle(withAbility("BAD_DREAMS"), "AAA")
  e4.status, e4.hp = "sleep", 1
  b4:tickScreens()
  check(e4.hp == 0 and b4.over, "Bad Dreams: a foe it takes ends the wild battle")
end
do
  -- Fluffy: half from contact, double from Fire, the two together cancel.
  local function dealt(ability, moveId, user)
    local battle, p, e = newBattle(user or "BIRD", withAbility(ability))
    return damage(battle, p, e, moveId)
  end
  local function near(a, b) return math.abs(a - b) <= 2 end
  check(near(dealt("FLUFFY", "STRENGTH") * 2, dealt("STATIC", "STRENGTH")), "Fluffy halves contact")
  eq(dealt("FLUFFY", "SWIFT"), dealt("STATIC", "SWIFT"), "Fluffy: Swift is not contact")
  check(near(dealt("FLUFFY", "EMBER"), dealt("STATIC", "EMBER") * 2), "Fluffy doubles Fire")
  check(near(dealt("FLUFFY", "FIRE_PUNCH"), dealt("STATIC", "FIRE_PUNCH")), "Fluffy: Fire Punch gets both")
  local breaker = withAbility("MOLD_BREAKER")
  eq(dealt("FLUFFY", "STRENGTH", breaker), dealt("STATIC", "STRENGTH", breaker), "Mold Breaker ignores Fluffy")
end
do
  -- Wind Rider.
  local battle, p, e = newBattle("AAA", withAbility("WIND_RIDER"))
  texts(battle)
  battle:useMove(p, e, "GUST")
  local line = texts(battle)
  check(e.hp == hpOf(e) and stage(battle, e, "attack") == 1, "Wind Rider: Gust does nothing but +1 Attack")
  check(has(line, "Wind Rider!"), "with its banner (" .. line .. ")")
  battle:useMove(p, e, "SWIFT")
  check(e.hp < hpOf(e), "Wind Rider: any other move hits")
  local b2, p2, e2 = newBattle(withAbility("MOLD_BREAKER"), withAbility("WIND_RIDER"))
  b2:useMove(p2, e2, "GUST")
  check(e2.hp < hpOf(e2), "Mold Breaker blows through Wind Rider")
end
do
  -- Mega Sol.
  local sol = withAbility("MEGA_SOL")
  local battle, p, e = newBattle(sol, "AAA")
  local b0, p0, e0 = newBattle(withAbility("STATIC"), "AAA")
  local ember, plain = damage(battle, p, e, "EMBER"), damage(b0, p0, e0, "EMBER")
  check(ember > plain * 1.3, ("Mega Sol: its Fire moves act in the sun (%d, %d)"):format(ember, plain))
  check(damage(battle, p, e, "WATER_GUN") < damage(b0, p0, e0, "WATER_GUN"), "and its Water moves too")
  eq(damage(battle, e, p, "EMBER"), damage(b0, e0, p0, "EMBER"), "Mega Sol: the foe's moves do not")
  battle:useMove(p, e, "GROWTH")
  eq(stage(battle, p, "attack"), 2, "Mega Sol: Growth gives two")
  p.hp = 1
  texts(battle)
  battle:useMove(p, e, "MOONLIGHT")
  eq(p.hp, 1 + math.floor(hpOf(p) / 3) * 2, "Mega Sol: Moonlight heals two thirds")
  check(has(texts(battle), "Mega Sol!"), "with the banner")
  local hp = e.hp
  battle:useMove(p, e, "SOLARBEAM")
  local line = texts(battle)
  check(e.hp < hp and not battle:volatile(p).chargeMove, "Mega Sol: Solar Beam hits at once")
  check(has(line, "Mega Sol!") and has(line, "own light"), "with its banner and line (" .. line .. ")")
  b0:useMove(p0, e0, "SOLARBEAM")
  check(e0.hp == hpOf(e0) and b0:volatile(p0).chargeMove, "without it, it charges first")
end
do
  -- False Swipe breaks a Substitute; the mon behind it keeps 1 HP.
  local battle, p, e = newBattle("AAA", "AAA")
  battle:volatile(e).substitute = 3
  battle:useMove(p, e, "FALSE_SWIPE")
  eq(battle:volatile(e).substitute or 0, 0, "False Swipe breaks a Substitute")
  e.hp = 2
  battle:useMove(p, e, "FALSE_SWIPE")
  eq(e.hp, 1, "and leaves 1 HP without one")
end
do
  -- Encore: three uses, whoever was faster; Disable: four.
  local function locks(moveId, first)
    local battle, p, e = newBattle(newMon("AAA", { moveId }), newMon("AAA", { "TACKLE", "BITE" }))
    local v = battle:volatile(e)
    battle:useMove(e, p, "TACKLE")
    if first then
      battle:useMove(p, e, moveId)
      battle:useMove(e, p, "TACKLE")
    else
      battle:useMove(p, e, moveId)
    end
    battle:tickCounters(e)
    local uses = first and 1 or 0
    while v.encoreTurns or v.disabledTurns do
      uses = uses + 1
      battle:useMove(e, p, "BITE")
      battle:tickCounters(e)
    end
    return uses, battle
  end
  eq(locks("ENCORE", true), 3, "Encore on a foe still to move: three uses")
  eq(locks("ENCORE", false), 3, "Encore on a foe that has moved: three uses")
  eq(locks("DISABLE", true), 4, "Disable on a foe still to move: four")
  local uses, battle = locks("DISABLE", false)
  eq(uses, 4, "Disable on a foe that has moved: four")
  eq(battle:volatile(battle.enemy).disabled, nil, "and the move is free again")
  local b2, p2, e2 = newBattle(newMon("AAA", { "ENCORE" }), "AAA")
  b2:useMove(e2, p2, "TACKLE")
  b2:useMove(p2, e2, "ENCORE")
  e2.moves[1].pp = 0
  b2:tickCounters(e2)
  eq(b2:volatile(e2).encore, nil, "Encore ends with the move's last PP")
end

print(string.format("%d/%d checks passed", checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
