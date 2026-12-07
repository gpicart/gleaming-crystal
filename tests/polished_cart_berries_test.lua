-- Polished's berries in battle (cart/runtime/battle/Berries.lua, phase 4,
-- PR 6c) and the berry abilities.  The expected numbers and outcomes are
-- worked out from Polished 3.2.3's core.asm, effect_commands.asm,
-- endturn.asm, abilities.asm and move_effects/bug_bite.asm: a synthetic
-- battle per berry.  The harness is PR 6b's
-- (polished_cart_held_items2_test.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Moves = require("cart.runtime.battle.Moves")
local Rules = require("cart.runtime.battle.Rules")
local Abilities = require("cart.runtime.battle.Abilities")
local Abilities2 = require("cart.runtime.battle.Abilities2")
local Identity = require("cart.runtime.battle.Identity")
local HeldItems = require("cart.runtime.battle.HeldItems")
local HeldItems2 = require("cart.runtime.battle.HeldItems2")
local Berries = require("cart.runtime.battle.Berries")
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
  { "BUG_BITE", 60, "BUG", 100, "EFFECT_BUG_BITE", "PHYSICAL" },
  { "SUNNY_DAY", 0, "FIRE", 100, "EFFECT_SUNNY_DAY" },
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
  BattleText_ItemRaisedCrit = "{USER}\nused {STRBUF} to get pumped!{PROMPT}",
  BattleText_UserAteItem = "{USER}\nate {STRBUF}!{PROMPT}",
  NothingHappenedText = "But nothing\nhappened.{PROMPT}",
  HarvestedItemText = "{USER}\nharvested {STRBUF}!{PROMPT}",
  PickedItemText = "{USER}\npicked up {STRBUF}!{PROMPT}",
  StoleText = "{USER}\nstole {STRBUF} from its foe!{PROMPT}",
}) do TEXT[label] = TEXT[label] or line end
TEXT.BattleText_UserRecoveredPPUsing = "{USER}\nrestored PP of {STRBUF} using {STRBUF}!{PROMPT}"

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
Berries.apply(mod, cache, nil)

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
  ORAN_BERRY = { "HELD_BERRY", 10 }, SITRUS_BERRY = { "HELD_BERRY", 0 }, FIGY_BERRY = { "HELD_BERRY", 0 },
  BERRY_JUICE = { "HELD_BERRY", 20 }, CHERI_BERRY = { "HELD_HEAL_STATUS", 64 },
  CHESTO_BERRY = { "HELD_HEAL_STATUS", 7 }, PECHA_BERRY = { "HELD_HEAL_STATUS", 8 },
  LUM_BERRY = { "HELD_HEAL_STATUS", 255 }, PERSIM_BERRY = { "HELD_HEAL_CONFUSE", 0 },
  LEPPA_BERRY = { "HELD_RESTORE_PP", 255 }, LIECHI_BERRY = { "HELD_RAISE_STAT", 0 },
  SALAC_BERRY = { "HELD_RAISE_STAT", 2 }, STARF_BERRY = { "HELD_RAISE_STAT", 23 },
  LANSAT_BERRY = { "HELD_RAISE_CRIT", 0 }, JABOCA_BERRY = { "HELD_OFFEND_HIT", 0 },
  ROWAP_BERRY = { "HELD_OFFEND_HIT", 1 }, KEE_BERRY = { "HELD_DEFEND_HIT", 0 },
  MARANGABERRY = { "HELD_DEFEND_HIT", 1 }, ENIGMA_BERRY = { "HELD_ENIGMA_BERRY", 0 },
  CUSTAP_BERRY = { "HELD_CUSTAP_BERRY", 0 }, POMEG_BERRY = { "HELD_NO_BUG_BITE", 0 },
}
for id, row in pairs(ITEMS) do
  DATA.items[id] = { id = id, name = id:gsub("_", " "), heldEffect = row[1], heldParameter = row[2],
    pocket = (id:find("BERR", 1, true) and "BERRIES") or "ITEMS" }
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

local function half(mon) return math.floor(hpOf(mon) / 2) end
local function quarter(mon) return math.floor(hpOf(mon) / 4) end

-- ------------------------------------------------- HP berries on a hit
do
  local battle, p, e = newBattle(holding(newMon("AAA"), "SITRUS_BERRY"), newMon("BBB"))
  p.hp = half(p) + 1
  texts(battle)
  battle:useMove(e, p, "TACKLE")
  local line = texts(battle)
  local hit = half(p) + 1 - (p.hp - quarter(p))
  check(p.item == nil and has(line, "recovered using") and has(line, "SITRUS BERRY"), "Sitrus Berry: eaten right after the hit that halves HP")
  check(hit > 0 and p.hp <= hpOf(p), "and a quarter back (" .. p.hp .. "/" .. hpOf(p) .. ")")
  eq(lostAfterBattle(p), nil, "Sitrus Berry: gone after the battle")

  battle, p, e = newBattle(holding(newMon("AAA"), "ORAN_BERRY"), newMon("BBB"))
  p.hp = half(p) + 1
  local before = p.hp
  local d = damage(battle, e, p, "TACKLE")
  battle:useMove(e, p, "TACKLE")
  eq(p.hp, before - d + 10, "Oran Berry: 10 HP after the hit")

  battle, p, e = newBattle(holding(newMon("AAA"), "SITRUS_BERRY"), newMon("BBB"))
  p.hp = hpOf(p)
  battle:useMove(e, p, "TACKLE")
  eq(p.item, "SITRUS_BERRY", "Sitrus Berry: kept above half")

  -- Figy waits for a quarter (half with Gluttony).
  battle, p, e = newBattle(holding(newMon("AAA"), "FIGY_BERRY"), newMon("BBB"))
  p.hp = half(p) + 1
  battle:useMove(e, p, "TACKLE")
  eq(p.item, "FIGY_BERRY", "Figy Berry: not at half")
  p.hp = quarter(p) + 1
  before = p.hp - damage(battle, e, p, "TACKLE")
  battle:useMove(e, p, "TACKLE")
  eq(p.hp, before + math.floor(hpOf(p) / 3), "Figy Berry: a third in a pinch")
  battle, p, e = newBattle(holding(newMon(withAbility("GLUTTONY")), "FIGY_BERRY"), newMon("BBB"))
  p.hp = half(p) + 1
  battle:useMove(e, p, "TACKLE")
  eq(p.item, nil, "Gluttony: Figy at half")

  -- Unnerve: no edible berry, Berry Juice still.
  battle, p, e = newBattle(holding(newMon("AAA"), "SITRUS_BERRY"), newMon(withAbility("UNNERVE")))
  p.hp = half(p) + 1
  battle:useMove(e, p, "TACKLE")
  eq(p.item, "SITRUS_BERRY", "Unnerve: the Sitrus Berry stays uneaten")
  battle, p, e = newBattle(holding(newMon("AAA"), "BERRY_JUICE"), newMon(withAbility("UNNERVE")))
  p.hp = half(p) + 1
  battle:useMove(e, p, "TACKLE")
  eq(p.item, nil, "Unnerve: Berry Juice is no berry to it")

  -- Knock Off takes it before it can be eaten.
  battle, p, e = newBattle(holding(newMon("AAA"), "SITRUS_BERRY"), newMon("BBB", { "KNOCK_OFF" }))
  p.hp = half(p) + 1
  before = p.hp - damage(battle, e, p, "KNOCK_OFF")
  battle:useMove(e, p, "KNOCK_OFF")
  check(p.item == nil and p.hp == before, "Knock Off: the berry is knocked off, not eaten")

  -- A residual: poison takes it under half.
  battle, p, e = newBattle(holding(newMon("AAA"), "SITRUS_BERRY"), newMon("BBB"))
  p.hp, p.status = half(p) + 1, "poison"
  battle:tickStatus(p)
  eq(p.item, nil, "Sitrus Berry: eaten after the poison's damage")

  -- The end of the turn.
  battle, p, e = newBattle(holding(newMon("AAA"), "SITRUS_BERRY"), newMon("BBB"))
  p.hp = half(p)
  battle:tickHeldItem(battle.player, "healing")
  eq(p.hp, half(p) + quarter(p), "Sitrus Berry: at the end of the turn too")
end

-- ---------------------------------------------- status and confusion
do
  local battle, p, e = newBattle(holding(newMon("AAA"), "CHERI_BERRY"), newMon("BBB", { "THUNDER_WAVE" }))
  texts(battle)
  battle:useMove(e, p, "THUNDER_WAVE")
  local line = texts(battle)
  check(p.status == nil and p.item == nil and has(line, "CHERI BERRY"), "Cheri Berry: paralysis cured at once")
  battle, p, e = newBattle(holding(newMon("AAA"), "CHESTO_BERRY"), newMon("BBB", { "THUNDER_WAVE" }))
  battle:useMove(e, p, "THUNDER_WAVE")
  check(p.status == "paralyze" and p.item == "CHESTO_BERRY", "Chesto Berry: not for paralysis")
  battle, p, e = newBattle(holding(newMon("AAA"), "PECHA_BERRY"), newMon("BBB", { "TOXIC" }))
  battle:useMove(e, p, "TOXIC")
  check(p.status == nil and p.item == nil, "Pecha Berry: bad poison too")
  battle, p, e = newBattle(holding(newMon("AAA"), "LUM_BERRY"), newMon("BBB", { "CONFUSE_RAY" }))
  battle:useMove(e, p, "CONFUSE_RAY")
  check(not battle:volatile(p).confuseCount and p.item == nil, "Lum Berry: confusion too")
  battle, p, e = newBattle(holding(newMon("AAA"), "PERSIM_BERRY"), newMon("BBB", { "CONFUSE_RAY" }))
  battle:useMove(e, p, "CONFUSE_RAY")
  check(not battle:volatile(p).confuseCount and p.item == nil, "Persim Berry: confusion")
  battle, p, e = newBattle(holding(newMon("AAA"), "PERSIM_BERRY"), newMon(withAbility("UNNERVE"), { "CONFUSE_RAY" }))
  battle:useMove(e, p, "CONFUSE_RAY")
  check(battle:volatile(p).confuseCount and p.item == "PERSIM_BERRY", "Unnerve: Persim stays")
end

-- ------------------------------------------------------ pinch berries
do
  local battle, p, e = newBattle(holding(newMon("AAA"), "LIECHI_BERRY"), newMon("BBB"))
  p.hp = quarter(p) + 2
  texts(battle)
  battle:useMove(e, p, "TACKLE")
  local line = texts(battle)
  check(stage(battle, p, "attack") == 1 and p.item == nil, "Liechi Berry: +1 Attack in a pinch")
  check(has(line, "LIECHI BERRY") and has(line, "raised"), "with the item's stat line")
  battle, p, e = newBattle(holding(newMon("AAA"), "SALAC_BERRY"), newMon("BBB"))
  p.hp = half(p)
  battle:useMove(e, p, "TACKLE")
  eq(p.item, "SALAC_BERRY", "Salac Berry: not above a quarter")
  battle, p, e = newBattle(holding(newMon(withAbility("GLUTTONY")), "SALAC_BERRY"), newMon("BBB"))
  p.hp = half(p) + 1
  battle:useMove(e, p, "TACKLE")
  eq(stage(battle, p, "speed"), 1, "Gluttony: Salac at half")
  battle, p, e = newBattle(holding(newMon("AAA"), "STARF_BERRY"), newMon("BBB"))
  p.hp = quarter(p) + 2
  seq = { 39, 255, 255, 2 }
  battle:useMove(e, p, "TACKLE")
  seq = nil
  local up = 0
  for _, s in ipairs({ "attack", "defense", "speed", "specialAttack", "specialDefense" }) do
    if stage(battle, p, s) == 2 then up = up + 1 end
  end
  check(up == 1 and p.item == nil, "Starf Berry: +2 to one stat")
  battle, p, e = newBattle(holding(newMon("AAA"), "LANSAT_BERRY"), newMon("BBB"))
  p.hp = quarter(p) + 2
  texts(battle)
  battle:useMove(e, p, "TACKLE")
  check(battle:volatile(p).focusEnergy and p.item == nil and has(texts(battle), "get pumped"), "Lansat Berry: pumped")
end

-- --------------------------------------------------------- the hit
do
  -- Enigma: a super-effective hit, even above half.
  local battle, p, e = newBattle(holding(newMon("GRASSY"), "ENIGMA_BERRY"), newMon("FIREY", { "EMBER" }))
  local before = p.hp - damage(battle, e, p, "EMBER")
  battle:useMove(e, p, "EMBER")
  check(p.item == nil and p.hp == math.min(hpOf(p), before + quarter(p)), "Enigma Berry: a quarter after a super-effective hit")
  battle, p, e = newBattle(holding(newMon("AAA"), "ENIGMA_BERRY"), newMon("BBB"))
  battle:useMove(e, p, "TACKLE")
  eq(p.item, "ENIGMA_BERRY", "Enigma Berry: not on a neutral hit")

  -- Jaboca and Rowap.
  battle, p, e = newBattle(holding(newMon("AAA"), "JABOCA_BERRY"), newMon("BBB"))
  p.hp = 500
  texts(battle)
  battle:useMove(e, p, "TACKLE")
  check(hpOf(e) - e.hp == math.floor(hpOf(e) / 8) and p.item == nil, "Jaboca Berry: an eighth from a physical attacker")
  check(has(texts(battle), "hurt by JABOCA BERRY"), "with its line")
  battle, p, e = newBattle(holding(newMon("AAA"), "JABOCA_BERRY"), newMon("BBB", { "SWIFT" }))
  p.hp = 500
  battle:useMove(e, p, "SWIFT")
  check(e.hp == hpOf(e) and p.item == "JABOCA_BERRY", "Jaboca Berry: not on a special move")
  battle, p, e = newBattle(holding(newMon("AAA"), "ROWAP_BERRY"), newMon("BBB", { "SWIFT" }))
  p.hp = 500
  battle:useMove(e, p, "SWIFT")
  check(hpOf(e) - e.hp == math.floor(hpOf(e) / 8), "Rowap Berry: an eighth from a special attacker")
  battle, p, e = newBattle(holding(newMon("AAA"), "JABOCA_BERRY"), newMon(withAbility("MAGIC_GUARD")))
  p.hp = 500
  battle:useMove(e, p, "TACKLE")
  check(e.hp == hpOf(e), "Jaboca Berry: not through Magic Guard")

  -- Kee and Maranga.
  battle, p, e = newBattle(holding(newMon("AAA"), "KEE_BERRY"), newMon("BBB"))
  p.hp = 500
  battle:useMove(e, p, "TACKLE")
  check(stage(battle, p, "defense") == 1 and p.item == nil, "Kee Berry: +1 Defense after a physical hit")
  battle, p, e = newBattle(holding(newMon("AAA"), "MARANGABERRY"), newMon("BBB"))
  p.hp = 500
  battle:useMove(e, p, "TACKLE")
  check(stage(battle, p, "specialDefense") == 0 and p.item == "MARANGABERRY", "Maranga Berry: not after a physical hit")
  battle:useMove(e, p, "SWIFT")
  check(stage(battle, p, "specialDefense") == 1 and p.item == nil, "Maranga Berry: +1 Sp. Def after a special one")
end

-- --------------------------------------------------- order and the turn
do
  local battle, p, e = newBattle(holding(newMon(withAbility("NO_ABILITY", "AAA", 10)), "CUSTAP_BERRY"),
    newMon(withAbility("NO_ABILITY", "AAA", 200)))
  check(HeldItems.moveOrder(battle) == 0 and p.item == "CUSTAP_BERRY", "Custap Berry: nothing at full HP")
  p.hp = quarter(p)
  texts(battle)
  check(HeldItems.moveOrder(battle) > 0 and p.item == nil, "Custap Berry: first in a pinch, then gone")
  check(has(texts(battle), "CUSTAP BERRY let it move first"), "with Quick Claw's line")

  battle, p, e = newBattle(holding(newMon("AAA", { "TACKLE", "GROWL" }), "LEPPA_BERRY"), newMon("BBB"))
  p.moves[2].pp = 0
  p.moves[1].pp = 3
  texts(battle)
  battle:tickHeldItem(battle.player, "healing")
  check(p.moves[2].pp == 10 and p.moves[1].pp == 3 and p.item == nil, "Leppa Berry: the move with no PP, 10 back")
  check(has(texts(battle), "restored PP of GROWL using LEPPA BERRY"), "with its line")
  battle, p, e = newBattle(holding(newMon("AAA", { "TACKLE", "GROWL" }), "LEPPA_BERRY"), newMon("BBB"))
  p.moves[1].pp = 3
  battle:tickHeldItem(battle.player, "healing")
  eq(p.item, "LEPPA_BERRY", "Leppa Berry: waits for a move with no PP")
end

-- ------------------------------------------------------------ Bug Bite
do
  local battle, p, e = newBattle(newMon("AAA", { "BUG_BITE" }), holding(newMon("BBB"), "SITRUS_BERRY"))
  e.hp = 500
  p.hp = half(p)
  texts(battle)
  battle:useMove(p, e, "BUG_BITE")
  local line = texts(battle)
  check(e.item == nil and p.hp == half(p) + quarter(p), "Bug Bite: the user gets the Sitrus Berry's quarter")
  check(has(line, "recovered using") and has(line, "SITRUS BERRY") and not has(line, " ate "), "with the recovery line")
  battle, p, e = newBattle(newMon("AAA", { "BUG_BITE" }), holding(newMon("BBB"), "CHERI_BERRY"))
  e.hp = 500
  texts(battle)
  battle:useMove(p, e, "BUG_BITE")
  line = texts(battle)
  check(e.item == nil and has(line, "[BattleText_UserAteItem]") and has(line, "CHERI BERRY") and has(line, "But nothing"), "Bug Bite: a berry with nothing to do")
  battle, p, e = newBattle(newMon("AAA", { "BUG_BITE" }), holding(newMon("BBB"), "POMEG_BERRY"))
  e.hp = 500
  battle:useMove(p, e, "BUG_BITE")
  eq(e.item, "POMEG_BERRY", "Bug Bite: not an EV berry")
  battle, p, e = newBattle(newMon("AAA", { "BUG_BITE" }), holding(newMon(withAbility("UNNERVE")), "SITRUS_BERRY"))
  e.hp = 500
  battle:useMove(p, e, "BUG_BITE")
  eq(e.item, "SITRUS_BERRY", "Bug Bite: not through Unnerve")
  -- The target's berry is not eaten by its holder first.
  battle, p, e = newBattle(newMon("AAA", { "BUG_BITE" }), holding(newMon("BBB"), "SITRUS_BERRY"))
  e.hp = half(e) + 1
  p.hp = half(p)
  local before = e.hp - damage(battle, p, e, "BUG_BITE")
  battle:useMove(p, e, "BUG_BITE")
  check(e.hp == before and p.hp > half(p), "Bug Bite: the holder does not eat it first")
end

-- -------------------------------------------------- the berry abilities
do
  -- Cud Chew: again at the end of the next turn.
  local battle, p, e = newBattle(holding(newMon(withAbility("CUD_CHEW")), "ORAN_BERRY"), newMon("BBB"))
  p.hp = half(p) + 1
  battle:useMove(e, p, "TACKLE")
  local after = p.hp
  Abilities2.blockB(battle, p)
  eq(p.hp, after, "Cud Chew: not at the end of the same turn")
  texts(battle)
  Abilities2.blockB(battle, p)
  eq(p.hp, after + 10, "Cud Chew: the Oran Berry again at the next one")
  check(has(texts(battle), "Cud Chew"), "with the ability's banner")
  Abilities2.blockB(battle, p)
  eq(p.hp, after + 10, "Cud Chew: only once")

  -- Harvest: in the sun, always.
  battle, p, e = newBattle(holding(newMon(withAbility("HARVEST")), "SITRUS_BERRY"), newMon("BBB"))
  p.hp = half(p) + 1
  battle:useMove(e, p, "TACKLE")
  check(p.item == nil, "Harvest: the berry eaten")
  battle.weather = "sun"
  Abilities2.blockB(battle, p)
  eq(p.item, "SITRUS_BERRY", "Harvest: back in the sun")
  eq(lostAfterBattle(p), "SITRUS_BERRY", "Harvest: the player's mon keeps it")
  battle, p, e = newBattle(holding(newMon(withAbility("HARVEST")), "SITRUS_BERRY"), newMon("BBB"))
  p.hp = half(p) + 1
  battle:useMove(e, p, "TACKLE")
  seq = { 200 }
  Abilities2.blockB(battle, p)
  seq = nil
  eq(p.item, nil, "Harvest: half the time out of the sun")
  seq = { 3 }
  Abilities2.blockB(battle, p)
  seq = nil
  eq(p.item, "SITRUS_BERRY", "Harvest: and the other half")

  -- Pickup: the foe's used item.
  battle, p, e = newBattle(newMon(withAbility("PICKUP")), holding(newMon("BBB"), "SITRUS_BERRY"))
  e.hp = half(e) + 1
  battle:useMove(p, e, "TACKLE")
  check(e.item == nil, "Pickup: the foe ate its berry")
  texts(battle)
  Abilities2.blockB(battle, p)
  check(p.item == "SITRUS_BERRY" and has(texts(battle), "picked up SITRUS BERRY"), "Pickup: picked up")
  eq(lostAfterBattle(p), "SITRUS_BERRY", "Pickup: kept after a wild battle")
  local foe = holding(newMon("BBB"), "SITRUS_BERRY")
  battle, p, e = newBattle(newMon(withAbility("PICKUP")), foe, { trainer = true })
  e.hp = half(e) + 1
  battle:useMove(p, e, "TACKLE")
  Abilities2.blockB(battle, p)
  eq(p.item, "SITRUS_BERRY", "Pickup: in a trainer battle too")
  eq(lostAfterBattle(p), nil, "but not kept after it")

  -- Unburden.
  battle, p, e = newBattle(holding(newMon(withAbility("UNBURDEN")), "SITRUS_BERRY"), newMon("BBB"))
  local speed = battle:effectiveSpeed(p)
  p.hp = half(p) + 1
  battle:useMove(e, p, "TACKLE")
  eq(battle:effectiveSpeed(p), speed * 2, "Unburden: Speed doubled once the berry is eaten")

  -- Pickpocket.
  battle, p, e = newBattle(newMon(withAbility("PICKPOCKET")), holding(newMon("BBB"), "LEFTOVERS"))
  p.hp = 500
  texts(battle)
  battle:useMove(e, p, "TACKLE")
  check(p.item == "LEFTOVERS" and e.item == nil and has(texts(battle), "stole LEFTOVERS"), "Pickpocket: takes a contact attacker's item")
  battle, p, e = newBattle(newMon(withAbility("PICKPOCKET")), holding(newMon("BBB", { "SWIFT" }), "LEFTOVERS"))
  p.hp = 500
  battle:useMove(e, p, "SWIFT")
  eq(p.item, nil, "Pickpocket: not without contact")

  -- Unnerve faints: the foe's berry at once.
  battle, p, e = newBattle(holding(newMon("AAA"), "SITRUS_BERRY"), newMon(withAbility("UNNERVE")))
  p.hp = half(p) + 1
  battle:useMove(e, p, "TACKLE")
  eq(p.item, "SITRUS_BERRY", "Unnerve: held back")
  e.hp = 1
  battle:useMove(p, e, "TACKLE")
  eq(p.item, nil, "Unnerve gone with its mon: the berry is eaten")
end

-- ------------------------------------------------------ after the battle
do
  local battle, p, e = newBattle(holding(newMon("AAA"), "WHITE_HERB"), newMon("BBB", { "GROWL" }))
  battle:useMove(e, p, "GROWL")
  check(p.item == nil, "White Herb used")
  eq(lostAfterBattle(p), "WHITE_HERB", "an item that is not a berry comes back")
  check(Berries.state.stats.hp > 0 and Berries.state.stats.bugBite > 0, "the counters")
end

-- LowerEVBerry from the bag: 10 EVs off the stat (the happiness is
-- Happiness.lua's USEDEVBERRY row, the driver's to see); no effect only
-- at 255 happiness with no EVs to take.
do
  local rec = Identity.evBerryRecord("defense")
  local evs = { hp = 0, attack = 0, defense = 15, speed = 0, specialAttack = 0, specialDefense = 0 }
  local berryMon = { species = "X", nickname = "Abra", statExp = evs, happiness = 70 }
  local r = rec.use({ mon = berryMon, data = {} })
  check(r.used and evs.defense == 5, "an EV berry takes 10 Defense EVs")
  check(r.text:find("Abra's base\nDefense fell!", 1, true), "Polished's line: " .. r.text)
  rec.use({ mon = berryMon, data = {} })
  eq(evs.defense, 0, "never under 0")
  berryMon.happiness = 255
  check(not rec.use({ mon = berryMon, data = {} }).used, "255 and no EVs: no effect")
  check(not rec.use({ mon = { isEgg = true, statExp = evs }, data = {} }).used, "an Egg: no effect")
  eq(rec.battle, false, "not in battle")
end

print(string.format("%d/%d checks passed", checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
