-- Polished's held items in battle, part 2 (cart/runtime/battle/HeldItems2.lua,
-- phase 4, PR 6b): the items that react.  The expected numbers and outcomes
-- are worked out from Polished 3.2.3's effect_commands.asm, core.asm,
-- endturn.asm, stats.asm and move_effects/: a synthetic battle per item.
-- The harness is PR 6a's (polished_cart_held_items_test.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Moves = require("cart.runtime.battle.Moves")
local Rules = require("cart.runtime.battle.Rules")
local Abilities = require("cart.runtime.battle.Abilities")
local Abilities2 = require("cart.runtime.battle.Abilities2")
local Identity = require("cart.runtime.battle.Identity")
local HeldItems = require("cart.runtime.battle.HeldItems")
local HeldItems2 = require("cart.runtime.battle.HeldItems2")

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
  { "MACH_PUNCH", 40, "FIGHTING", 100, "EFFECT_PRIORITY_HIT", "PHYSICAL", 1 },
  { "PSYSTRIKE", 100, "PSYCHIC_TYPE", 100, "EFFECT_PSYSTRIKE", "SPECIAL" },
  { "SING", 0, "NORMAL", 55, "EFFECT_SLEEP" },
  { "SWORDS_DANCE", 0, "NORMAL", 100, "EFFECT_ATTACK_UP_2" },
  { "ATTRACT", 0, "NORMAL", 100, "EFFECT_ATTRACT" },
  { "ENCORE", 0, "NORMAL", 100, "EFFECT_ENCORE" },
  { "DISABLE", 0, "NORMAL", 100, "EFFECT_DISABLE" },
  { "REFLECT", 0, "PSYCHIC_TYPE", 100, "EFFECT_REFLECT" },
  { "RAIN_DANCE", 0, "WATER", 100, "EFFECT_RAIN_DANCE" },
  { "TRICK_ROOM", 0, "PSYCHIC_TYPE", 100, "EFFECT_TRICK_ROOM", nil, -7 },
  { "WRAP", 15, "NORMAL", 100, "EFFECT_TRAP", "PHYSICAL" },
  { "RAZOR_WIND", 80, "NORMAL", 100, "EFFECT_RAZOR_WIND", "SPECIAL" },
  { "U_TURN", 70, "BUG", 100, "EFFECT_SWITCH_HIT", "PHYSICAL" },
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
    "EFFECT_RAZOR_WIND", "EFFECT_ATTACK_UP_2" }) do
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
  ELECTRO = { "ELECTRIC", "ELECTRIC" }, DARKY = { "DARK", "DARK" }, POISONY = { "POISON", "POISON" } }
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
  ProtectedByItemText = "{TARGET} is\nprotected by {STRBUF}.{PROMPT}",
  BattleText_UserItemLetItMoveFirst = "{USER}'s\n{STRBUF} let it move first.{PROMPT}",
  HungOnText = "{TARGET}\nhung on with {STRBUF}!{PROMPT}",
  AirBalloonPoppedText = "{TARGET}'s\nAir Balloon popped!{PROMPT}",
  NotifyAirBalloonText = "{USER}\nfloats with {STRBUF}!{PROMPT}",
  BattleText_UserHurtByItem = "{USER}\nwas hurt by {STRBUF}.{PROMPT}",
  BattleText_UserLostSomeOfItsHP = "{USER}\nlost some of its HP!{PROMPT}",
  BattleText_UserRecoveredWithItem = "{USER}\nrecovered with {STRBUF}.{PROMPT}",
  BattleText_UsersStringBuffer1Activated = "{USER}'s\n{STRBUF} activated!{PROMPT}",
  DraggedOutText = "{USER}\nwas dragged out!{PROMPT}",
  RegainedStatsWithItem = "{USER}\nregained stats with {STRBUF}!{PROMPT}",
  BattleText_UserChargedWithItem = "{USER}\nbecame charged using {STRBUF}!{PROMPT}",
  CuredInfatuationWithItem = "{USER}\ncured infatuation with {STRBUF}!{PROMPT}",
  CuredEncoreWithItem = "{USER}\ncured Encore with {STRBUF}!{PROMPT}",
  CuredDisableWithItem = "{USER}\ncured Disable with {STRBUF}!{PROMPT}",
  DestinyKnotInfatuatedUser = "{TARGET}'s\n{STRBUF} infatuated {USER}!{PROMPT}",
  ObliviousPreventedDestinyKnot = "{USER}'s\n{STRBUF} prevents {STRBUF} infatuating it!{PROMPT}",
  BattleText_UserFledUsingAStringBuffer1 = "{USER}\nfled using a {STRBUF}!{PROMPT}",
  BecameConfusedText = "{TARGET}\nbecame confused!{PROMPT}",
  BattleText_ItemRaised = "The {STRBUF}\nraised {USER}'s {STRBUF}!{PROMPT}",
  BattleText_ItemSharplyRaised = "The {STRBUF}\nsharply raised {USER}'s {STRBUF}!{PROMPT}",
  BattleText_ItemLowered = "The {STRBUF}\nlowered {USER}'s {STRBUF}!{PROMPT}",
}) do TEXT[label] = TEXT[label] or line end

local DATA = {
  pokemon = POKEMON, moves = MOVES, gen2MoveEffects = records, text = TEXT,
  type_chart = { battleRules = require("tests.gen2_battle_rules_fixture")(), types = TYPES, matchups = {
    { attacker = "NORMAL", defender = "GHOST", multiplier = 0 },
    { attacker = "GHOST", defender = "NORMAL", multiplier = 0 },
    { attacker = "ELECTRIC", defender = "GROUND", multiplier = 0 },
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
  if name == "constants" then return { abilityOrder = { "NO_ABILITY", "STURDY", "LEVITATE", "OBLIVIOUS" } } end
  if name == "names" then return { abilities = { [1] = "Sturdy", [2] = "Levitate", [3] = "Oblivious" } } end
  return {}
end }
Rules.apply(mod, cache, nil)
Moves.apply(mod, cache, nil)
Abilities.apply(mod, cache, nil)
Abilities2.apply(mod, cache, nil)
HeldItems.apply(mod, cache, nil)
HeldItems2.apply(mod, cache, nil)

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
  FOCUS_SASH = { "HELD_FOCUS_SASH", 0 }, FOCUS_BAND = { "HELD_FOCUS_BAND", 30 },
  AIR_BALLOON = { "HELD_AIR_BALLOON", 0 }, ROCKY_HELMET = { "HELD_ROCKY_HELMET", 0 },
  SHELL_BELL = { "HELD_SHELL_BELL", 0 }, RED_CARD = { "HELD_SWITCH_TARGET", 73 },
  EJECT_BUTTON = { "HELD_SWITCH_TARGET", 69 }, EJECT_PACK = { "HELD_EJECT_PACK", 0 },
  WHITE_HERB = { "HELD_WHITE_HERB", 0 }, MIRROR_HERB = { "HELD_MIRROR_HERB", 0 },
  MENTAL_HERB = { "HELD_MENTAL_HERB", 0 }, POWER_HERB = { "HELD_POWER_HERB", 0 },
  WEAK_POLICY = { "HELD_WEAKNESS_POLICY", 0 }, BLUNDRPOLICY = { "HELD_BLUNDER_POLICY", 0 },
  THROAT_SPRAY = { "HELD_THROAT_SPRAY", 3 }, ROOM_SERVICE = { "HELD_ROOM_SERVICE", 0 },
  DESTINY_KNOT = { "HELD_DESTINY_KNOT", 0 }, BIG_ROOT = { "HELD_BIG_ROOT", 0 },
  BINDING_BAND = { "HELD_BINDING_BAND", 0 }, GRIP_CLAW = { "HELD_PROLONG_WRAP", 7 },
  LIGHT_CLAY = { "HELD_PROLONG_SCREENS", 8 }, DAMP_ROCK = { "HELD_PROLONG_RAIN", 8 },
  SHED_SHELL = { "HELD_SHED_SHELL", 0 }, SMOKE_BALL = { "HELD_ESCAPE", 0 },
  HEAVY_BOOTS = { "HELD_HEAVY_BOOTS", 0 }, LEFTOVERS = { "HELD_LEFTOVERS", 10 },
  BLACK_SLUDGE = { "HELD_BLACK_SLUDGE", 0 }, TOXIC_ORB = { "HELD_SELF_PSN", 0 },
  FLAME_ORB = { "HELD_SELF_BRN", 0 }, BERSERK_GENE = { "HELD_BERSERK_GENE", 0 },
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

local function lostAfterBattle(mon)
  events:emit("battle.ended", {})
  return mon.item
end
local function female(mon) mon.gender = "female" return mon end

-- ---------------------------------------------- applydamage: Focus Sash
do
  local battle, p, e = newBattle(holding(newMon("AAA", { "TACKLE" }, 5), "FOCUS_SASH"), newMon("BBB", { "STRENGTH" }, 90))
  texts(battle)
  battle:useMove(e, p, "STRENGTH")
  local line = texts(battle)
  eq(p.hp, 1, "Focus Sash: from full HP the holder keeps 1")
  check(has(line, "hung on with FOCUS SASH"), "with HungOnText")
  eq(p.item, nil, "and the sash is used up")
  eq(lostAfterBattle(p), "FOCUS_SASH", "and comes back after the battle (BackupBattleItems)")
  battle, p, e = newBattle(holding(newMon("AAA", { "TACKLE" }, 5), "FOCUS_SASH"), newMon("BBB", { "STRENGTH" }, 90))
  p.hp = p.hp - 1
  battle:useMove(e, p, "STRENGTH")
  eq(p.hp, 0, "not from below full HP")
  battle, p, e = newBattle(holding(newMon(withAbility("STURDY"), { "TACKLE" }, 5), "FOCUS_SASH"),
    newMon("BBB", { "STRENGTH" }, 90))
  texts(battle)
  battle:useMove(e, p, "STRENGTH")
  line = texts(battle)
  check(p.hp == 1 and p.item == nil and not has(line, "endured"), "the sash before Sturdy (Sturdy stays unused)")
  -- The Focus Band is the engine's: one byte under 30, kept.
  battle, p, e = newBattle(holding(newMon("AAA", { "TACKLE" }, 5), "FOCUS_BAND"), newMon("BBB", { "STRENGTH" }, 90))
  p.hp = 5
  battle.random = function(n) if n == 256 then return 29 end return (n or 1) - 1 end
  battle:useMove(e, p, "STRENGTH")
  check(p.hp == 1 and p.item == "FOCUS_BAND", "Focus Band: 30/256 holds on, and stays")
end

-- ------------------------------------------------------- CheckAirborne
do
  local battle, p, e = newBattle(newMon("AAA", { "MUD_SLAP" }), "BIRD")
  eq(damage(battle, p, e, "MUD_SLAP"), 0, "a Ground move does not touch a Flying type (no chart row in Polished)")
  holding(e, "IRON_BALL")
  check(damage(battle, p, e, "MUD_SLAP") > 0, "Iron Ball: the Flying type is grounded")
  battle, p, e = newBattle(newMon("AAA", { "MUD_SLAP" }), holding(newMon("BBB"), "AIR_BALLOON"))
  eq(damage(battle, p, e, "MUD_SLAP"), 0, "Air Balloon: no Ground damage")
  battle, p, e = newBattle(newMon("AAA", { "MUD_SLAP" }), holding(newMon(withAbility("LEVITATE")), "IRON_BALL"))
  texts(battle)
  battle:useMove(p, e, "MUD_SLAP")
  check(e.hp < hpOf(e), "Iron Ball grounds Levitate too")
  -- Spikes.
  local function spiked(mon)
    local b2 = newBattle(newMon("AAA"), "BBB")
    b2.cartHazards = { player = { spikes = 1, toxic = 0 }, enemy = { spikes = 1, toxic = 0 } }
    b2.spikes.player = true
    mon.hp = hpOf(mon)
    b2:spikesDamage(mon)
    return hpOf(mon) - mon.hp
  end
  check(spiked(holding(newMon("BBB"), "AIR_BALLOON")) == 0, "Air Balloon: no Spikes")
  check(spiked(holding(newMon("BIRD"), "IRON_BALL")) > 0, "Iron Ball: a Flying type takes Spikes")
  check(spiked(holding(newMon("BBB"), "HEAVY_BOOTS")) == 0, "Heavy-Duty Boots: no Spikes")
  check(spiked(newMon("BBB")) > 0, "and a grounded mon without them does")
end

-- ------------------------------------------------------ posthiteffects
do
  local battle, p, e = newBattle(newMon("AAA", { "TACKLE", "EMBER" }), holding(newMon("BBB"), "AIR_BALLOON"))
  e.hp, e.maxHp = 500, 500
  texts(battle)
  battle:useMove(p, e, "TACKLE")
  local line = texts(battle)
  check(e.item == nil and has(line, "Air Balloon popped"), "Air Balloon: a hit pops it")
  battle, p, e = newBattle(newMon("AAA", { "TACKLE", "EMBER" }), holding(newMon("BBB"), "ROCKY_HELMET"))
  e.hp, e.maxHp = 500, 500
  texts(battle)
  battle:useMove(p, e, "TACKLE")
  line = texts(battle)
  eq(hpOf(p) - p.hp, math.floor(hpOf(p) / 6), "Rocky Helmet: a sixth from a contact attacker")
  check(has(line, "was hurt by ROCKY HELMET") and e.item == "ROCKY_HELMET", "with its line, and kept")
  p.hp = hpOf(p)
  battle:useMove(p, e, "EMBER")
  eq(p.hp, hpOf(p), "not on a special move")
  battle, p, e = newBattle(newMon(withAbility("MAGIC_GUARD"), { "TACKLE" }), holding(newMon("BBB"), "ROCKY_HELMET"))
  e.hp, e.maxHp = 500, 500
  battle:useMove(p, e, "TACKLE")
  eq(p.hp, hpOf(p), "not through Magic Guard")
  battle, p, e = newBattle(holding(newMon("AAA", { "TACKLE" }), "PROTECT_PADS"), holding(newMon("BBB"), "ROCKY_HELMET"))
  e.hp, e.maxHp = 500, 500
  battle:useMove(p, e, "TACKLE")
  eq(p.hp, hpOf(p), "not through Protective Pads")
end

-- ------------------------------------------------- EndMoveDamageChecks
do
  local battle, p, e = newBattle(holding(newMon("AAA", { "TACKLE", "GROWL" }), "LIFE_ORB"), "BBB")
  e.hp, e.maxHp = 500, 500
  texts(battle)
  battle:useMove(p, e, "TACKLE")
  local line = texts(battle)
  eq(hpOf(p) - p.hp, math.floor(hpOf(p) / 10), "Life Orb: a tenth after a hit")
  check(has(line, "lost some of its HP"), "with its line")
  p.hp = hpOf(p)
  battle:useMove(p, e, "GROWL")
  eq(p.hp, hpOf(p), "nothing after a status move")
  battle, p, e = newBattle(holding(newMon(withAbility("MAGIC_GUARD"), { "TACKLE" }), "LIFE_ORB"), "BBB")
  e.hp, e.maxHp = 500, 500
  battle:useMove(p, e, "TACKLE")
  eq(p.hp, hpOf(p), "nothing under Magic Guard")
  battle, p, e = newBattle(holding(newMon(withAbility("SHEER_FORCE"), { "FIRE_PUNCH" }), "LIFE_ORB"), "BBB")
  e.hp, e.maxHp = 500, 500
  battle:useMove(p, e, "FIRE_PUNCH")
  eq(p.hp, hpOf(p), "nothing when Sheer Force drops the secondary effect")
  -- Shell Bell.
  battle, p, e = newBattle(holding(newMon("AAA", { "TACKLE" }), "SHELL_BELL"), "BBB")
  e.hp, e.maxHp = 500, 500
  p.hp = 10
  battle:useMove(p, e, "TACKLE")
  local dealt = 500 - e.hp
  eq(p.hp, 10 + math.floor(dealt / 8), "Shell Bell: an eighth of what the move dealt")
end

-- --------------------------------------------- the switches (deferred)
do
  local p1, p2 = newMon("AAA", { "TACKLE" }), newMon("BBB", { "TACKLE" })
  local e1, e2 = holding(newMon("BBB", { "TACKLE" }), "RED_CARD"), newMon("AAA", { "TACKLE" })
  local battle = newBattle(p1, e1, { trainer = true, party = { p1, p2 }, enemyParty = { e1, e2 } })
  battle.enemy.hp, battle.enemy.maxHp = 500, 500
  texts(battle)
  battle:useMove(battle.player, battle.enemy, "TACKLE")
  local line = texts(battle)
  check(battle.player == p2, "Red Card: the attacker is dragged out")
  check(e1.item == nil and has(line, "RED CARD activated") and has(line, "dragged out"),
    "with the lines, the card used up")
  eq(battle.moveRulePursuitSpent and battle.moveRulePursuitSpent.player, battle.turn, "and that side does not move")
  -- Suction Cups.
  p1, p2 = newMon(withAbility("SUCTION_CUPS"), { "TACKLE" }), newMon("BBB", { "TACKLE" })
  e1, e2 = holding(newMon("BBB", { "TACKLE" }), "RED_CARD"), newMon("AAA", { "TACKLE" })
  battle = newBattle(p1, e1, { trainer = true, party = { p1, p2 }, enemyParty = { e1, e2 } })
  battle.enemy.hp, battle.enemy.maxHp = 500, 500
  texts(battle)
  battle:useMove(battle.player, battle.enemy, "TACKLE")
  line = texts(battle)
  check(battle.player == p1 and e1.item == nil and has(line, "unaffected"), "Suction Cups: the card goes, nobody moves")
  -- Eject Button on the player's side.
  p1, p2 = holding(newMon("AAA", { "TACKLE" }), "EJECT_BUTTON"), newMon("BBB", { "TACKLE" })
  e1 = newMon("BBB", { "TACKLE" })
  battle = newBattle(p1, e1, { party = { p1, p2 } })
  p1.hp, p1.maxHp = 500, 500
  battle:useMove(battle.enemy, battle.player, "TACKLE")
  check(battle.player == p2 and p1.item == nil, "Eject Button: the holder goes back")
  eq(lostAfterBattle(p1), "EJECT_BUTTON", "and the button comes back after the battle")
  -- Nobody to come in: nothing, and the button stays.
  p1 = holding(newMon("AAA", { "TACKLE" }), "EJECT_BUTTON")
  battle = newBattle(p1, newMon("BBB", { "TACKLE" }))
  p1.hp, p1.maxHp = 500, 500
  battle:useMove(battle.enemy, battle.player, "TACKLE")
  check(battle.player == p1 and p1.item == "EJECT_BUTTON", "no bench: the button stays")
  -- Eject Pack: a lowered stat.
  p1, p2 = holding(newMon("AAA", { "TACKLE" }), "EJECT_PACK"), newMon("BBB", { "TACKLE" })
  battle = newBattle(p1, newMon("BBB", { "GROWL" }), { party = { p1, p2 } })
  battle:useMove(battle.enemy, battle.player, "GROWL")
  check(battle.player == p2 and p1.item == nil, "Eject Pack: a lowered stat sends the holder back")
  -- U-turn waits for the items: the Life Orb first, then the switch.
  p1, p2 = holding(newMon("AAA", { "U_TURN" }), "LIFE_ORB"), newMon("BBB", { "TACKLE" })
  battle = newBattle(p1, newMon("BBB", { "TACKLE" }), { party = { p1, p2 } })
  battle.enemy.hp, battle.enemy.maxHp = 500, 500
  battle:useMove(battle.player, battle.enemy, "U_TURN")
  check(battle.player == p2 and p1.hp == hpOf(p1) - math.floor(hpOf(p1) / 10), "U-turn: Life Orb, then the switch")
end

-- ------------------------------------------ CheckStatHerbsAfterAbility
do
  -- Moody's drop, at the end of the turn.
  local moody = withAbility("MOODY")
  local battle, p = newBattle(holding(newMon(moody), "WHITE_HERB"), "BBB")
  seq = { 0, 0, 1 }  -- the speed tie's coin, the raised stat, the lowered one
  battle:tickScreens()
  eq(p.item, nil, "White Herb answers Moody's drop")
  for _, stat in ipairs(HeldItems2.STAT_ORDER) do
    check(stage(battle, p, stat) >= 0, "and leaves no " .. stat .. " drop")
  end
  local p1, p2 = holding(newMon(moody), "EJECT_PACK"), newMon("BBB")
  battle = newBattle(p1, "BBB", { party = { p1, p2 } })
  seq = { 0, 0, 1 }
  battle:tickScreens()
  seq = nil
  check(battle.player == p2 and p1.item == nil, "Eject Pack answers it too, at once")
end

-- ------------------------------------------------------ CheckStatHerbs
do
  local battle, p, e = newBattle(holding(newMon("AAA"), "WHITE_HERB"), newMon("BBB", { "GROWL" }))
  texts(battle)
  battle:useMove(e, p, "GROWL")
  local line = texts(battle)
  check(stage(battle, p, "attack") == 0 and p.item == nil and has(line, "regained stats"),
    "White Herb: the drop undone")
  battle, p, e = newBattle(holding(newMon("AAA"), "MIRROR_HERB"), newMon("BBB", { "SWORDS_DANCE" }))
  texts(battle)
  battle:useMove(e, p, "SWORDS_DANCE")
  line = texts(battle)
  eq(stage(battle, p, "attack"), 2, "Mirror Herb: the foe's +2 copied")
  check(p.item == nil and has(line, "MIRROR HERB"), "with the item's line, the herb used up")
  eq(stage(battle, e, "attack"), 2, "and the foe keeps its own")
end

-- --------------------------------------------- the policies and sprays
do
  local battle, p, e = newBattle(newMon("AAA", { "EMBER" }), holding(newMon("GRASSY"), "WEAK_POLICY"))
  e.hp, e.maxHp = 500, 500
  texts(battle)
  battle:useMove(p, e, "EMBER")
  local line = texts(battle)
  check(stage(battle, e, "attack") == 2 and stage(battle, e, "specialAttack") == 2, "Weakness Policy: +2 and +2")
  check(e.item == nil and has(line, "sharply raised"), "with UseStatItemText, used up")
  battle, p, e = newBattle(newMon("AAA", { "TACKLE" }), holding(newMon("BBB"), "WEAK_POLICY"))
  e.hp, e.maxHp = 500, 500
  battle:useMove(p, e, "TACKLE")
  check(e.item == "WEAK_POLICY", "not on a neutral hit")
  -- Blunder Policy: the top roll misses a 55% move.
  battle, p, e = newBattle(holding(newMon("AAA", { "SING" }), "BLUNDRPOLICY"), "BBB")
  battle:useMove(p, e, "SING")
  check(e.status == nil and stage(battle, p, "speed") == 2 and p.item == nil, "Blunder Policy: a miss, +2 Speed")
  -- Throat Spray.
  battle, p, e = newBattle(holding(newMon("AAA", { "HYPER_VOICE", "TACKLE" }), "THROAT_SPRAY"), "BBB")
  e.hp, e.maxHp = 500, 500
  battle:useMove(p, e, "TACKLE")
  check(p.item == "THROAT_SPRAY", "Throat Spray: not on Tackle")
  battle:useMove(p, e, "HYPER_VOICE")
  check(stage(battle, p, "specialAttack") == 1 and p.item == nil, "+1 Sp. Atk after a sound move")
end

-- ---------------------------------------------------------- Power Herb
do
  local battle, p, e = newBattle(holding(newMon("AAA", { "RAZOR_WIND" }), "POWER_HERB"), "BBB")
  e.hp, e.maxHp = 500, 500
  texts(battle)
  battle:useMove(p, e, "RAZOR_WIND")
  local line = texts(battle)
  check(e.hp < 500 and battle:volatile(p).chargeMove == nil, "Power Herb: the charge move hits at once")
  check(p.item == nil and has(line, "became charged using POWER HERB"), "with its line, used up")
  battle, p, e = newBattle(newMon("AAA", { "RAZOR_WIND" }), "BBB")
  e.hp, e.maxHp = 500, 500
  battle:useMove(p, e, "RAZOR_WIND")
  check(e.hp == 500 and battle:volatile(p).chargeMove == "RAZOR_WIND", "without it, the charge turn")
end

-- ----------------------------------------------- Attract and the herbs
do
  local battle, p, e = newBattle(newMon("AAA", { "ATTRACT" }), holding(newMon("BBB"), "DESTINY_KNOT"))
  female(e)
  texts(battle)
  battle:useMove(p, e, "ATTRACT")
  local line = texts(battle)
  check(battle:volatile(e).attract and battle:volatile(p).attract, "Destiny Knot: both in love")
  check(has(line, "infatuated"), "with its line")
  battle, p, e = newBattle(newMon(withAbility("OBLIVIOUS"), { "ATTRACT" }), holding(newMon("BBB"), "DESTINY_KNOT"))
  female(e)
  texts(battle)
  battle:useMove(p, e, "ATTRACT")
  line = texts(battle)
  check(battle:volatile(e).attract and not battle:volatile(p).attract and has(line, "prevents"), "not into Oblivious")
  battle, p, e = newBattle(newMon("AAA", { "ATTRACT", "ENCORE", "DISABLE" }), holding(newMon("BBB"), "MENTAL_HERB"))
  female(e)
  texts(battle)
  battle:useMove(p, e, "ATTRACT")
  line = texts(battle)
  check(not battle:volatile(e).attract and e.item == nil and has(line, "cured infatuation"), "Mental Herb: love cured")
  holding(e, "MENTAL_HERB")
  battle:volatile(e).lastMove = "TACKLE"
  battle:useMove(p, e, "ENCORE")
  check(not battle:volatile(e).encore and e.item == nil, "Mental Herb: Encore cured")
  holding(e, "MENTAL_HERB")
  battle:useMove(p, e, "DISABLE")
  check(not battle:volatile(e).disabled and e.item == nil, "Mental Herb: Disable cured")
end

-- --------------------------------------------------- the durations
do
  local battle, p, e = newBattle(holding(newMon("AAA", { "REFLECT", "RAIN_DANCE", "WRAP" }), "LIGHT_CLAY"), "BBB")
  battle:useMove(p, e, "REFLECT")
  eq(battle.screens.player.reflect, 8, "Light Clay: 8 turns of Reflect")
  holding(p, "DAMP_ROCK")
  battle:useMove(p, e, "RAIN_DANCE")
  eq(battle.weatherTurns, 8, "Damp Rock: 8 turns of rain")
  holding(p, "GRIP_CLAW")
  e.hp, e.maxHp = 500, 500
  battle:useMove(p, e, "WRAP")
  eq(battle:volatile(e).wrapCount, 7, "Grip Claw: 7 turns of Wrap")
  battle, p, e = newBattle(newMon("AAA", { "REFLECT", "RAIN_DANCE" }), "BBB")
  battle:useMove(p, e, "REFLECT")
  battle:useMove(p, e, "RAIN_DANCE")
  check(battle.screens.player.reflect == 5 and battle.weatherTurns == 5, "five without them")
  -- Binding Band: a sixth, decided as the trap was set.
  battle, p, e = newBattle(holding(newMon("AAA", { "WRAP" }), "BINDING_BAND"), "BBB")
  local v = battle:volatile(e)
  battle:useMove(p, e, "WRAP")
  e.hp = hpOf(e)
  p.item = nil
  battle:tickWrap(e)
  eq(hpOf(e) - e.hp, math.floor(hpOf(e) / 6), "Binding Band: the trap takes a sixth")
end

-- -------------------------------------------- GetHPAbsorption, Big Root
do
  local battle, p, e = newBattle(holding(newMon("AAA", { "ABSORB" }), "BIG_ROOT"), "BBB")
  e.hp, e.maxHp = 500, 500
  p.hp = 1
  battle:useMove(p, e, "ABSORB")
  local dealt = 500 - e.hp
  eq(p.hp, 1 + math.max(1, math.floor(math.floor(dealt * 13 / 10) / 2)), "Big Root: +30% before the half")
  battle, p, e = newBattle(newMon("AAA"), "BBB")
  battle:volatile(e).leechSeed = true
  p.hp = 1
  battle:tickSeedAndCurse(e)
  local sap = hpOf(e) - e.hp
  eq(p.hp, 1 + math.max(1, math.floor(sap / 2)),
    "Leech Seed: the seeder gets half the sap (Polished's HandleLeechSeed)")
end

-- ------------------------------------------------- the end of the turn
do
  local battle, p, e = newBattle(holding(newMon("AAA"), "LEFTOVERS"), holding(newMon("BBB"), "BLACK_SLUDGE"))
  p.hp = 10
  texts(battle)
  battle:tickWeather()
  local line = texts(battle)
  eq(p.hp, 10 + math.floor(hpOf(p) / 16), "Leftovers: a sixteenth in block A")
  eq(hpOf(e) - e.hp, math.floor(hpOf(e) / 8), "Black Sludge: an eighth from a non-Poison type")
  check(has(line, "recovered with LEFTOVERS") and has(line, "was hurt by BLACK SLUDGE"), "with their lines")
  local before = p.hp
  battle:tickHeldItem(p, "leftovers")
  eq(p.hp, before, "the engine's Leftovers arm stays quiet")
  battle, p, e = newBattle(holding(newMon("POISONY"), "BLACK_SLUDGE"), "BBB")
  p.hp = 10
  battle:tickWeather()
  eq(p.hp, 10 + math.floor(hpOf(p) / 16), "Black Sludge heals a Poison type")
  -- The orbs, in block B.
  battle, p, e = newBattle(holding(newMon("AAA"), "TOXIC_ORB"), holding(newMon("BBB"), "FLAME_ORB"))
  battle:tickScreens()
  check(p.status == "toxic" and e.status == "burn", "Toxic Orb and Flame Orb at the end of the turn")
  battle, p, e = newBattle(holding(newMon("FIREY"), "FLAME_ORB"), holding(newMon("STEELY"), "TOXIC_ORB"))
  battle:tickScreens()
  check(p.status == nil and e.status == nil, "not on a Fire type, not on a Steel type")
  -- Berserk Gene.
  battle, p, e = newBattle(holding(newMon("AAA"), "BERSERK_GENE"), "BBB")
  texts(battle)
  battle:checkBerserkGene(p)
  battle:checkBerserkGene(e)
  local c = battle:volatile(p).confuseCount
  check(stage(battle, p, "attack") == 2 and p.item == nil and c and c >= 2 and c <= 3,
    "Berserk Gene: +2, confused 2-3 turns")
  battle, p, e = newBattle(holding(newMon(withAbility("OWN_TEMPO")), "BERSERK_GENE"), "BBB")
  battle:checkBerserkGene(p)
  check(stage(battle, p, "attack") == 2 and not battle:volatile(p).confuseCount, "and no confusion with Own Tempo")
end

-- ----------------------------------------------- switching and running
do
  local battle, p, e = newBattle(holding(newMon("AAA"), "SHED_SHELL"), "BBB")
  battle:volatile(p).wrapCount = 3
  check(not battle:switchLocked(), "Shed Shell: a wrapped holder can switch")
  p.item = nil
  check(battle:switchLocked(), "and not without it")
  battle, p, e = newBattle(holding(newMon("AAA"), "SMOKE_BALL"), "BBB")
  texts(battle)
  check(battle:tryRun(1) and battle.over, "Smoke Ball: always gets away")
  check(has(texts(battle), "fled using a SMOKE BALL"), "with its line")
  -- Entry: the Air Balloon says so; Room Service lowers Speed.
  battle, p, e = newBattle(holding(newMon("AAA"), "AIR_BALLOON"), holding(newMon("BBB"), "ROOM_SERVICE"))
  texts(battle)
  Abilities.entryBoth(battle)
  local line = texts(battle)
  check(has(line, "floats with AIR BALLOON"), "Air Balloon: announced on entry")
  check(stage(battle, e, "speed") == 0 and e.item == "ROOM_SERVICE", "Room Service: kept on entry without Trick Room")
  battle.trickRoom = 3
  Abilities.entryBoth(battle)
  check(stage(battle, e, "speed") == -1 and e.item == nil, "Room Service: -1 Speed on entry under Trick Room")
  battle, p, e = newBattle(newMon("AAA", { "TRICK_ROOM" }), holding(newMon("BBB"), "ROOM_SERVICE"))
  battle:useMove(p, e, "TRICK_ROOM")
  check(stage(battle, e, "speed") == -1 and e.item == nil, "Room Service: -1 Speed when Trick Room starts")
end

print(string.format("%d/%d checks passed", checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
