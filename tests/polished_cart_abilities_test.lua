-- Polished's abilities in battle, part 1 (cart/runtime/battle/Abilities.lua,
-- phase 4, PR 4).  The expected numbers and outcomes are worked out here
-- from Polished 3.2.3's abilities.asm and its call sites, not by calling the
-- module: a synthetic battle per ability, its banner and what it changed.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Moves = require("cart.runtime.battle.Moves")
local Rules = require("cart.runtime.battle.Rules")
local Abilities = require("cart.runtime.battle.Abilities")
local Damage = require("cart.runtime.battle.Damage")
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
    "EFFECT_LEECH_HIT", "EFFECT_MULTI_HIT", "EFFECT_FLINCH_HIT", "EFFECT_ATTACK_DOWN" }) do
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
check(records.EFFECT_ABILITY_BLOCKED and records.EFFECT_ABILITY_BLOCKED.run ~= nil, "the blocked-move record")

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
  STEELY = { "STEEL", "STEEL" }, FIREY = { "FIRE", "FIRE" }, ROCKY = { "ROCK", "ROCK" } }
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
  HailStartedText = "It started to\nhail!{PROMPT}",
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
eq(Abilities.name("STURDY"), "Sturdy", "the ability's name from the cache")
eq(Abilities.name("SAND_VEIL"), "Sand Veil", "a name the cache does not have reads from the id")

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

-- ------------------------------------------------------------------ core
do
  local battle, p, e = newBattle(withAbility("LEVITATE"), withAbility("MOLD_BREAKER"))
  eq(Abilities.get(battle, p), "LEVITATE", "the ability from the species and the slot")
  eq(Abilities.against(battle, e, p), nil, "Mold Breaker ignores Levitate")
  eq(Abilities.against(battle, p, e), "MOLD_BREAKER", "but not what Mold Breaker lists none of")
  check(has(texts(battle), "breaks"), "Mold Breaker's entry line")
  local b2, p2, e2 = newBattle(withAbility("STURDY"), withAbility("NEUTRALIZING_GAS"))
  eq(Abilities.get(b2, p2), nil, "Neutralizing Gas suppresses the foe's ability")
  eq(Abilities.get(b2, e2), "NEUTRALIZING_GAS", "and not its own")
  check(has(texts(b2), "Gas filled"), "Neutralizing Gas's entry line")
  e2.hp = 0
  eq(Abilities.get(b2, p2), "STURDY", "a fainted gas user suppresses nothing")
  local b3 = newBattle(withAbility("CLOUD_NINE"), "AAA")
  b3.weather = "rain"
  eq(Abilities.weather(b3), nil, "Cloud Nine: no weather")
  check(has(texts(b3), "suppressed"), "Cloud Nine's entry line")
end

-- --------------------------------------------------------- switch-in
do
  local battle, p, e = newBattle(withAbility("INTIMIDATE"), "AAA")
  local line = texts(battle)
  eq(stage(battle, e, "attack"), -1, "Intimidate: -1 Attack on the foe at the start")
  check(has(line, "Intimidate!"), "with the banner (" .. line .. ")")
end
do
  local battle, _, e = newBattle(withAbility("INTIMIDATE"), withAbility("INNER_FOCUS"))
  local line = texts(battle)
  eq(stage(battle, e, "attack"), 0, "Inner Focus resists Intimidate")
  check(has(line, "resists Intimidate"), "with its line (" .. line .. ")")
end
do
  local battle, _, e = newBattle(withAbility("INTIMIDATE"), withAbility("CLEAR_BODY"))
  local line = texts(battle)
  eq(stage(battle, e, "attack"), 0, "Clear Body: no drop")
  check(has(line, "Clear Body!") and has(line, "doesn't affect"), "both banners and the line (" .. line .. ")")
end
do
  local battle, _, e = newBattle(withAbility("INTIMIDATE"), withAbility("DEFIANT"))
  eq(stage(battle, e, "attack"), 1, "Defiant: -1, then +2")
  local b2, _, e2 = newBattle(withAbility("INTIMIDATE"), withAbility("RATTLED"))
  eq(stage(b2, e2, "attack") .. "/" .. stage(b2, e2, "speed"), "-1/1", "Rattled: +1 Speed after Intimidate")
  local b3, _, e3 = newBattle(withAbility("INTIMIDATE"), withAbility("CONTRARY"))
  eq(stage(b3, e3, "attack"), 1, "Contrary turns Intimidate into +1")
end
do
  -- RunBothEntryAbilities: the faster first, so the slower's weather stays.
  local slow, fast = newMon(withAbility("DRIZZLE", nil, 10)), newMon(withAbility("DROUGHT", nil, 120))
  local battle = newBattle(slow, fast)
  eq(battle.weather, "rain", "Drought (faster) then Drizzle: rain")
  eq(battle.weatherTurns, 5, "for five turns")
  -- Each weather ability says the ROM's line, never its label (the playtest
  -- saw "DownpourText" printed when Drizzle started the rain).
  local said = texts(battle)
  local all = said
  check(has(said, TEXT.SunGotBrightText:gsub("{PROMPT}", "")), "Drought: SunGotBrightText's line (" .. said .. ")")
  check(has(said, TEXT.DownpourText:gsub("{PROMPT}", "")), "Drizzle: DownpourText's line (" .. said .. ")")
  local b2 = newBattle(newMon(withAbility("SAND_STREAM")), "AAA")
  eq(b2.weather, "sandstorm", "Sand Stream")
  said = texts(b2)
  all = all .. " / " .. said
  check(has(said, TEXT.SandstormBrewedText:gsub("{PROMPT}", "")),
    "Sand Stream: SandstormBrewedText's line (" .. said .. ")")
  local b3 = newBattle(newMon(withAbility("SNOW_WARNING")), "AAA")
  eq(b3.weather, "hail", "Snow Warning")
  said = texts(b3)
  all = all .. " / " .. said
  check(has(said, "It started to\nhail!"), "Snow Warning: HailStartedText's line (" .. said .. ")")
  check(not all:find("Text", 1, true), "no label printed as text (" .. all .. ")")
  -- WeatherAbility: banner, the weather move's animation, then the line.
  for ability, anim in pairs({ DRIZZLE = "RAIN_DANCE", DROUGHT = "SUNNY_DAY", SAND_STREAM = "SANDSTORM",
      SNOW_WARNING = "HAIL" }) do
    local wb = newBattle(newMon(withAbility(ability)), "AAA")
    wb:takeEvents()
    wb.weather = nil
    Abilities.ENTRY[ability](wb, wb.player)
    local seen, at, lineAt = {}, nil, nil
    for i, ev in ipairs(wb:takeEvents()) do
      seen[#seen + 1] = tostring(ev.moveAnim or ev.text)
      if ev.moveAnim then at = at or i; eq(ev.side, "player", ability .. ": on the user's side") end
      if ev.kind == "weather" then lineAt = i end
    end
    local order = table.concat(seen, " / ")
    check(at and lineAt and at < lineAt and seen[at] == anim,
      ability .. ": " .. anim .. " before the line (" .. order .. ")")
  end
  b3.weatherTurns = 2
  Abilities.entry(b3, b3.player)
  eq(b3.weatherTurns, 2, "the same weather is not started again")
end
do
  local battle, p = newBattle(withAbility("TRACE"), withAbility("STURDY"))
  local line = texts(battle)
  eq(Abilities.get(battle, p), "STURDY", "Trace copies the foe's ability")
  check(has(line, "traced"), "with its line (" .. line .. ")")
  local b2, p2 = newBattle(withAbility("TRACE"), withAbility("TRACE"))
  eq(Abilities.get(b2, p2), "TRACE", "Trace cannot copy Trace")
  local b3, p3, e3 = newBattle(withAbility("TRACE"), withAbility("INTIMIDATE"))
  eq(Abilities.get(b3, p3), "INTIMIDATE", "a traced Intimidate ...")
  eq(stage(b3, e3, "attack"), -1, "... fires at once")
end
do
  local battle, p, e = newBattle(withAbility("DOWNLOAD"), "AAA")
  eq(stage(battle, p, "specialAttack"), 1, "Download: Sp. Atk when the foe's Defense equals its Sp. Def")
  battle.stages.player = Battle.newStages()
  e.stats.defense, e.stats.specialDefense = 50, 80
  Abilities.entry(battle, p)
  eq(stage(battle, p, "attack") .. "/" .. stage(battle, p, "specialAttack"), "1/0", "Attack when its Defense is lower")
end
do
  local foe = newMon("AAA", { "TACKLE", "FLAMETHROWER", "EMBER" })
  foe.item = "LEFTOVERS"
  local line = texts(newBattle(withAbility("FOREWARN"), foe))
  check(has(line, "has\nFLAMETHROWER"), "Forewarn names the strongest move (" .. line .. ")")
  line = texts(newBattle(withAbility("FRISK"), foe))
  check(has(line, "LEFTOVERS"), "Frisk names the item (" .. line .. ")")
  line = texts(newBattle(newMon(withAbility("ANTICIPATION", "GRASSY")), foe))
  check(has(line, "shuddered"), "Anticipation: a Fire move against a Grass type (" .. line .. ")")
  line = texts(newBattle(withAbility("ANTICIPATION"), foe))
  check(not has(line, "shuddered"), "and nothing against a Normal type")
end
do
  local battle, p, e = newBattle("AAA", withAbility("PRESSURE"))
  check(has(texts(battle), "pressure"), "Pressure's entry line")
  battle:useMove(p, e, "TACKLE")
  eq(p.moves[1].pp, 8, "Pressure: two PP for one move")
end
do
  local battle, p = newBattle(withAbility("SCREEN_CLEANER"), "AAA")
  texts(battle)
  battle.screens.player.reflect, battle.screens.enemy.lightScreen = 3, 4
  Abilities.entry(battle, p)
  local line = texts(battle)
  eq((battle.screens.player.reflect or 0) + (battle.screens.enemy.lightScreen or 0), 0, "Screen Cleaner")
  check(has(line, "Reflect") and has(line, "Light"), "with both lines (" .. line .. ")")
end
do
  -- The entry abilities run again after a switch, behind the hazards.
  local a, b = newMon("AAA"), newMon(withAbility("INTIMIDATE"))
  local battle, _, e = newBattle(a, "BBB", { party = { a, b } })
  texts(battle)
  battle:switch(2)
  eq(stage(battle, e, "attack"), -1, "Intimidate on a switch-in")
end

-- ---------------------------------------------- immunities and absorbing
do
  local battle, p, e = newBattle("AAA", withAbility("LEVITATE"))
  texts(battle)
  local hp = e.hp
  battle:useMove(p, e, "MUD_SLAP")
  local line = texts(battle)
  eq(e.hp, hp, "Levitate: no Ground damage")
  check(has(line, "Levitate!") and has(line, "doesn't affect"), "banner and line (" .. line .. ")")
  battle:useMove(p, e, "TACKLE")
  check(e.hp < hp, "other moves still hit")
end
do
  local battle, p, e = newBattle("AAA", withAbility("VOLT_ABSORB"))
  texts(battle)
  e.hp = 10
  battle:useMove(p, e, "THUNDERSHOCK")
  eq(e.hp, 10 + math.floor(e.maxHp / 4), "Volt Absorb heals a quarter")
  check(has(texts(battle), "regained"), "with its line")
  e.hp = e.maxHp
  battle:useMove(p, e, "THUNDERSHOCK")
  check(has(texts(battle), "HP is full"), "at full HP: the HP-is-full line")
  battle:useMove(p, e, "THUNDER_WAVE")
  eq(e.status, "paralyze", "a status move goes through Volt Absorb")
end
do
  local battle, p, e = newBattle("AAA", withAbility("LIGHTNING_ROD"))
  texts(battle)
  battle:useMove(p, e, "THUNDER_WAVE")
  eq(e.status, nil, "Lightning Rod takes Thunder Wave too")
  eq(stage(battle, e, "specialAttack"), 1, "and gives +1 Sp. Atk")
  local b2, p2, e2 = newBattle("AAA", withAbility("MOTOR_DRIVE"))
  b2:useMove(p2, e2, "THUNDERSHOCK")
  eq(stage(b2, e2, "speed"), 1, "Motor Drive: +1 Speed")
  local b3, p3, e3 = newBattle("AAA", withAbility("SAP_SIPPER"))
  b3:useMove(p3, e3, "VINE_WHIP")
  eq(stage(b3, e3, "attack"), 1, "Sap Sipper: +1 Attack")
  local b4, p4, e4 = newBattle("AAA", withAbility("WATER_ABSORB"))
  e4.hp = 1
  b4:useMove(p4, e4, "WATER_GUN")
  eq(e4.hp, 1 + math.floor(e4.maxHp / 4), "Water Absorb heals a quarter")
end
do
  local battle, p, e = newBattle("AAA", newMon(withAbility("FLASH_FIRE")))
  texts(battle)
  local hp = e.hp
  battle:useMove(p, e, "EMBER")
  eq(e.hp, hp, "Flash Fire: no Fire damage")
  check(battle:volatile(e).flashFire, "and the boost is on")
  check(has(texts(battle), "powered up"), "with its line")
  battle:useMove(p, e, "WILL_O_WISP")
  eq(e.status, nil, "Flash Fire takes Will-O-Wisp")
  local plain = damage(battle, p, e, "EMBER")
  local boosted = damage(battle, e, p, "EMBER")
  check(boosted > plain, "the user's own Fire moves are x1.5 (" .. boosted .. " > " .. plain .. ")")
end
do
  local battle, p, e = newBattle("AAA", withAbility("SOUNDPROOF"))
  battle:useMove(p, e, "GROWL")
  eq(stage(battle, e, "attack"), 0, "Soundproof: Growl does nothing")
  local hp = e.hp
  battle:useMove(p, e, "HYPER_VOICE")
  eq(e.hp, hp, "nor Hyper Voice")
  local b2, p2, e2 = newBattle("AAA", withAbility("BULLETPROOF"))
  hp = e2.hp
  b2:useMove(p2, e2, "TACKLE")
  check(e2.hp < hp, "Bulletproof lets Tackle through")
  local b3, p3, e3 = newBattle("AAA", withAbility("DAMP"))
  texts(b3)
  b3:useMove(p3, e3, "EXPLOSION")
  local line = texts(b3)
  check(p3.hp > 0 and e3.hp == e3.maxHp, "Damp: no Explosion, the user does not faint")
  check(has(line, "cannot\nuse EXPLOSION"), "with the cannot-use line (" .. line .. ")")
  local b4, p4, e4 = newBattle(withAbility("MOLD_BREAKER"), withAbility("LEVITATE"))
  hp = e4.hp
  b4:useMove(p4, e4, "MUD_SLAP")
  check(e4.hp < hp, "Mold Breaker's Ground move hits a Levitate")
end
do
  local battle, p, e = newBattle("AAA", withAbility("STURDY"))
  texts(battle)
  p.stats.attack = 999
  battle:useMove(p, e, "STRENGTH")
  eq(e.hp, 1, "Sturdy: from full HP the hit leaves 1")
  check(has(texts(battle):lower(), "endured"), "with its line")
  battle:useMove(p, e, "STRENGTH")
  eq(e.hp, 0, "not from 1 HP")
end
do
  local battle, p, e = newBattle(withAbility("INSOMNIA"), "AAA")
  p.hp = 1
  battle:useMove(p, e, "REST")
  eq(p.hp, 1, "Insomnia: Rest fails")
  eq(p.status, nil, "and no sleep")
end

-- ------------------------------------------------------ damage families
local function pair(mine, theirs, moveId, setup)
  local b, p, e = newBattle(mine and withAbility(mine) or "AAA", theirs and withAbility(theirs) or "BBB")
  if setup then setup(b, p, e) end
  return damage(b, p, e, moveId), b, p, e
end
do
  local base = pair(nil, nil, "STRENGTH")
  eq(pair("HUGE_POWER", nil, "STRENGTH") > base * 1.9, true, "Huge Power doubles a physical hit")
  eq(pair("HUGE_POWER", nil, "SWIFT"), pair(nil, nil, "SWIFT"), "and leaves a special one")
  local fire = pair(nil, nil, "EMBER")
  check(pair(nil, "THICK_FAT", "EMBER") < fire * 0.6, "Thick Fat halves Fire")
  eq(pair("MOLD_BREAKER", "THICK_FAT", "EMBER"), pair("MOLD_BREAKER", nil, "EMBER"), "Mold Breaker ignores Thick Fat")
  local tackle = pair(nil, nil, "TACKLE")
  check(pair("TECHNICIAN", nil, "TACKLE") > tackle * 1.4, "Technician: x1.5 at 60 power or less")
  eq(pair("TECHNICIAN", nil, "STRENGTH"), base, "and nothing at 80")
  check(pair(nil, "FUR_COAT", "STRENGTH") < base * 0.6, "Fur Coat halves physical damage")
  check(pair(nil, "MULTISCALE", "STRENGTH") < base * 0.6, "Multiscale at full HP")
  eq(pair(nil, "MULTISCALE", "STRENGTH", function(_, _, e) e.hp = e.hp - 1 end), base, "and not below it")
  local guts = pair("GUTS", nil, "STRENGTH", function(_, p) p.status = "burn" end)
  local burned = pair(nil, nil, "STRENGTH", function(_, p) p.status = "burn" end)
  check(guts > base and burned < base, "Guts: x1.5 and no burn halving (" .. guts .. ", " .. burned .. ")")
  local pinch = pair("BLAZE", nil, "EMBER", function(_, p) p.hp = math.floor(p.maxHp / 3) end)
  check(pinch > fire * 1.4, "Blaze in a pinch")
  eq(pair("BLAZE", nil, "EMBER"), fire, "Blaze above a third")
  local unaware = pair(nil, "UNAWARE", "STRENGTH", function(b, _p) b.stages.player.attack = 2 end)
  eq(unaware, base, "Unaware ignores the attacker's stages")
  local boosted = pair("SCRAPPY", nil, "TACKLE", function(_b, _p_, _e) end)
  eq(boosted, tackle, "Scrappy changes nothing against a Normal type")
  local b5, p5 = newBattle(withAbility("SCRAPPY"), "GHOSTY")
  check(damage(b5, p5, b5.enemy, "TACKLE") > 0, "Scrappy's Normal move hits a Ghost")
  local bF, pF, eF = newBattle("AAA", newMon(withAbility("FILTER", "GRASSY")))
  local bN, pN, eN = newBattle("AAA", "GRASSY")
  local filtered, plain = damage(bF, pF, eF, "EMBER"), damage(bN, pN, eN, "EMBER")
  check(filtered < plain and filtered >= math.floor(plain * 0.7), "Filter: x0.75 on a super-effective hit")
  local bT, pT, eT = newBattle(withAbility("TINTED_LENS"), "FIREY")
  local bU, pU, eU = newBattle("AAA", "FIREY")
  check(damage(bT, pT, eT, "EMBER") > damage(bU, pU, eU, "EMBER") * 1.8, "Tinted Lens doubles a resisted hit")
  local bA, pA, eA = newBattle(newMon(withAbility("ADAPTABILITY", "FIREY")), "BBB")
  local bB, pB, eB = newBattle("FIREY", "BBB")
  check(damage(bA, pA, eA, "EMBER") > damage(bB, pB, eB, "EMBER") * 1.25, "Adaptability: STAB x2")
end

-- ------------------------------------------------------- accuracy family
do
  local battle, p, e = newBattle(withAbility("COMPOUND_EYES"), "BBB")
  local ab = Abilities.accuracy(battle, p, e, MOVES.TACKLE)
  eq(ab.mods[1] and ab.mods[1][1] .. "/" .. ab.mods[1][2], "13/10", "Compound Eyes: x1.3")
  local b2, p2, e2 = newBattle(withAbility("HUSTLE"), "BBB")
  eq(#Abilities.accuracy(b2, p2, e2, MOVES.TACKLE).mods, 1, "Hustle: x0.8 on a physical move")
  eq(#Abilities.accuracy(b2, p2, e2, MOVES.SWIFT).mods, 0, "and not on a special one")
  local b3, p3, e3 = newBattle("AAA", withAbility("SAND_VEIL"))
  eq(#Abilities.accuracy(b3, p3, e3, MOVES.TACKLE).mods, 0, "Sand Veil without a sandstorm")
  b3.weather = "sandstorm"
  eq(#Abilities.accuracy(b3, p3, e3, MOVES.TACKLE).mods, 1, "Sand Veil in one")
  local b4, p4, e4 = newBattle("AAA", withAbility("WONDER_SKIN"))
  eq(Abilities.accuracy(b4, p4, e4, MOVES.GROWL).accuracy, 50, "Wonder Skin: a status move at 50%")
  eq(Abilities.accuracy(b4, p4, e4, MOVES.TACKLE).accuracy, nil, "and nothing else")
  local b5, p5, e5 = newBattle(withAbility("KEEN_EYE"), "BBB")
  check(Abilities.accuracy(b5, p5, e5, MOVES.TACKLE).ignoreEvasionRise, "Keen Eye ignores evasion rises")
  local b6, p6, e6 = newBattle(withAbility("NO_GUARD"), "BBB")
  b6.stages.enemy.evasion = 6
  seq = { 99 }
  check(Rules.accuracy({ battle = b6, move = MOVES.TACKLE, user = p6, target = e6 }), "No Guard always hits")
  seq = nil
end

-- ------------------------------------------------------ critical family
do
  local battle, p, e = newBattle("AAA", withAbility("SHELL_ARMOR"))
  seq = { 0, 0, 0 }
  eq(Rules.critical({ battle = battle, attacker = p, moveId = "TACKLE" }), false, "Shell Armor: no critical")
  local b2, p2 = newBattle(withAbility("MOLD_BREAKER"), withAbility("BATTLE_ARMOR"))
  seq = { 0, 0, 0 }
  eq(Rules.critical({ battle = b2, attacker = p2, moveId = "TACKLE" }), true, "Mold Breaker crits through Battle Armor")
  seq = nil
  local b3, p3, e3 = newBattle("AAA", withAbility("ANGER_POINT"))
  texts(b3)
  seq = { 0, 0, 0 }
  b3:useMove(p3, e3, "TACKLE")
  seq = nil
  local line = texts(b3)
  if has(line, "critical") then
    eq(stage(b3, e3, "attack"), 6, "Anger Point: a critical maxes Attack")
    check(has(line, "maxed"), "with its line")
  else
    check(false, "the forced critical did not happen (" .. line .. ")")
  end
end

-- ---------------------------------------- status immunities and reactions
do
  local battle, p, e = newBattle("AAA", withAbility("LIMBER"))
  texts(battle)
  battle:useMove(p, e, "THUNDER_WAVE")
  local line = texts(battle)
  eq(e.status, nil, "Limber: no paralysis")
  check(has(line, "Limber!") and has(line, "doesn't affect"), "banner and line (" .. line .. ")")
  local b2, p2, e2 = newBattle(withAbility("MOLD_BREAKER"), withAbility("LIMBER"))
  texts(b2)
  b2:useMove(p2, e2, "THUNDER_WAVE")
  eq(e2.status, nil, "Mold Breaker paralyzes it, and Limber cures it at once")
  check(has(texts(b2), "became healthy"), "with the cure line")
  local b3, p3, e3 = newBattle("AAA", withAbility("INSOMNIA"))
  b3:useMove(p3, e3, "SPORE")
  eq(e3.status, nil, "Insomnia: no sleep")
  local b4, p4, e4 = newBattle("AAA", withAbility("WATER_VEIL"))
  b4:useMove(p4, e4, "WILL_O_WISP")
  eq(e4.status, nil, "Water Veil: no burn")
  local b5, p5, e5 = newBattle("AAA", withAbility("LEAF_GUARD"))
  b5:useMove(p5, e5, "TOXIC")
  eq(e5.status, "toxic", "Leaf Guard without sun")
  e5.status = nil
  b5.weather = "sun"
  b5:useMove(p5, e5, "TOXIC")
  eq(e5.status, nil, "Leaf Guard in sun")
end
do
  -- checkpowder: Glare reaches a Ghost, Thunder Wave no Ground type,
  -- Spore no Grass type, Toxic no Steel type unless the user has Corrosion.
  local battle, p, e = newBattle("AAA", "GHOSTY")
  battle:useMove(p, e, "GLARE")
  eq(e.status, "paralyze", "Glare paralyzes a Ghost")
  local b2, p2, e2 = newBattle("AAA", "GROUNDY")
  b2:useMove(p2, e2, "THUNDER_WAVE")
  eq(e2.status, nil, "Thunder Wave misses a Ground type")
  local b3, p3, e3 = newBattle("AAA", "GRASSY")
  b3:useMove(p3, e3, "SPORE")
  eq(e3.status, nil, "Spore misses a Grass type")
  local b4, p4, e4 = newBattle("AAA", "STEELY")
  b4:useMove(p4, e4, "TOXIC")
  eq(e4.status, nil, "Toxic misses a Steel type")
  local b5, p5, e5 = newBattle(withAbility("CORROSION"), "STEELY")
  b5:useMove(p5, e5, "TOXIC")
  eq(e5.status, "toxic", "Corrosion poisons it")
  local b6, p6, e6 = newBattle("AAA", withAbility("OVERCOAT"))
  b6:useMove(p6, e6, "SPORE")
  eq(e6.status, nil, "Overcoat: no powder")
end
do
  local battle, p, e = newBattle("AAA", withAbility("SYNCHRONIZE"))
  battle:useMove(p, e, "WILL_O_WISP")
  eq(e.status .. "/" .. tostring(p.status), "burn/burn", "Synchronize gives the burn back")
  local b2, p2, e2 = newBattle("AAA", withAbility("OWN_TEMPO"))
  texts(b2)
  b2:useMove(p2, e2, "CONFUSE_RAY")
  check(not b2:volatile(e2).confuseCount, "Own Tempo: no confusion")
  check(has(texts(b2), "doesn't affect"), "with the line")
end
do
  local battle, p, e = newBattle("AAA", withAbility("CLEAR_BODY"))
  battle:useMove(p, e, "GROWL")
  eq(stage(battle, e, "attack"), 0, "Clear Body: Growl does nothing")
  local b2, p2, e2 = newBattle("AAA", withAbility("HYPER_CUTTER"))
  b2:useMove(p2, e2, "GROWL")
  eq(stage(b2, e2, "attack"), 0, "Hyper Cutter keeps its Attack")
  local b3, p3, e3 = newBattle("AAA", withAbility("CONTRARY"))
  b3:useMove(p3, e3, "GROWL")
  eq(stage(b3, e3, "attack"), 1, "Contrary: Growl raises")
  local b4, p4, e4 = newBattle("AAA", withAbility("COMPETITIVE"))
  b4:useMove(p4, e4, "GROWL")
  eq(stage(b4, e4, "attack") .. "/" .. stage(b4, e4, "specialAttack"), "-1/2", "Competitive: +2 Sp. Atk on a drop")
end
do
  local battle, p, e = newBattle("AAA", withAbility("SHIELD_DUST"))
  seq = {}
  for _ = 1, 30 do seq[#seq + 1] = 0 end
  battle:useMove(p, e, "FIRE_PUNCH")
  seq = nil
  eq(e.status, nil, "Shield Dust: no burn from Fire Punch's chance")
  local b2, p2, e2 = newBattle("AAA", "BBB")
  seq = {}
  for _ = 1, 30 do seq[#seq + 1] = 0 end
  b2:useMove(p2, e2, "FIRE_PUNCH")
  seq = nil
  eq(e2.status, "burn", "without it, the same rolls burn")
  local b3, p3, e3 = newBattle(withAbility("SHEER_FORCE"), "BBB")
  seq = {}
  for _ = 1, 30 do seq[#seq + 1] = 0 end
  b3:useMove(p3, e3, "FIRE_PUNCH")
  seq = nil
  eq(e3.status, nil, "Sheer Force: no secondary effect")
  check(pair("SHEER_FORCE", nil, "FIRE_PUNCH") > pair(nil, nil, "FIRE_PUNCH") * 1.25, "and x1.3")
end
do
  local battle, p, e = newBattle(withAbility("ROCK_HEAD"), "BBB")
  battle:useMove(p, e, "DOUBLE_EDGE")
  eq(p.hp, p.maxHp, "Rock Head: no recoil")
  local b2, p2, e2 = newBattle("AAA", "BBB")
  b2:useMove(p2, e2, "DOUBLE_EDGE")
  check(p2.hp < p2.maxHp, "without it, recoil")
  local b3, p3, e3 = newBattle("AAA", withAbility("LIQUID_OOZE"))
  p3.hp = 50
  b3:useMove(p3, e3, "ABSORB")
  check(p3.hp < 50, "Liquid Ooze: Absorb hurts the user (" .. p3.hp .. ")")
  local b4, p4, e4 = newBattle(withAbility("SKILL_LINK"), "BBB")
  texts(b4)
  b4:useMove(p4, e4, "FURY_ATTACK")
  check(has(texts(b4), "5 times"), "Skill Link: five hits")
end
do
  local battle, p, e = newBattle("AAA", withAbility("STICKY_HOLD"))
  e.item = "LEFTOVERS"
  battle:useMove(p, e, "KNOCK_OFF")
  eq(e.item, "LEFTOVERS", "Sticky Hold keeps the item")
  local b2, p2, e2 = newBattle("AAA", withAbility("SUCTION_CUPS"), { trainer = true,
    enemyParty = { newMon(withAbility("SUCTION_CUPS")), newMon("BBB") } })
  local before = b2.enemy
  b2:useMove(b2.player, b2.enemy, "ROAR")
  eq(b2.enemy, before, "Suction Cups: Roar does not move it")
  local _ = p2 and e2
end
do
  local battle, p, e = newBattle(withAbility("INNER_FOCUS"), "BBB")
  battle:volatile(p).flinched = true
  check(battle:canAct(p, "TACKLE"), "Inner Focus does not flinch")
  local b2, p2 = newBattle(withAbility("STEADFAST"), "BBB")
  b2:volatile(p2).flinched = true
  check(not b2:canAct(p2, "TACKLE"), "Steadfast flinches ...")
  eq(stage(b2, p2, "speed"), 1, "... and gains Speed")
  local b3, p3 = newBattle(withAbility("EARLY_BIRD"), "BBB")
  p3.status, p3.statusTurns = "sleep", 3
  b3:canAct(p3, "TACKLE")
  eq(p3.statusTurns, 1, "Early Bird counts the sleep down twice")
  local _ = e
end
do
  local battle, p, e = newBattle(withAbility("LEVITATE"), withAbility("STURDY"))
  texts(battle)
  battle:useMove(p, e, "SKILL_SWAP")
  eq(Abilities.get(battle, p) .. "/" .. Abilities.get(battle, e), "STURDY/LEVITATE", "Skill Swap swaps them")
  check(has(texts(battle), "swapped"), "with its line")
end
do
  local battle, p, e = newBattle("AAA", withAbility("JUSTIFIED"))
  battle:useMove(p, e, "BITE")
  eq(stage(battle, e, "attack"), 1, "Justified: +1 Attack after a Dark hit")
  local b2, p2, e2 = newBattle("AAA", withAbility("WEAK_ARMOR"))
  b2:useMove(p2, e2, "TACKLE")
  eq(stage(b2, e2, "defense") .. "/" .. stage(b2, e2, "speed"), "-1/2", "Weak Armor after a physical hit")
end

-- ------------------------------------- the rows phase4.md's table found untested (PR 5b)
do
  -- ApplyDamageAbilities' factor for one move, read off Abilities.damage.
  local function def(id, t, power, cat, effect)
    Moves.state.categories[id] = cat
    return { id = id, name = id, type = t, power = power, effect = effect or "EFFECT_NORMAL_HIT" }
  end
  local function mods(battle, user, target, d)
    local out = Abilities.damage(battle, user, target, d, d.id, d.power)
    local list = {}
    for _, m in ipairs(out.mods) do list[#list + 1] = m[1] .. "/" .. m[2] end
    return table.concat(list, " "), out
  end
  local function one(ability, d, setup, foeAbility)
    local b, p, e = newBattle(withAbility(ability), foeAbility and withAbility(foeAbility) or "BBB")
    if setup then setup(b, p, e) end
    return (mods(b, p, e, d))
  end
  local punch = def("FIRE_PUNCH", "FIRE", 75, "physical")
  local slash = def("SLASH", "NORMAL", 70, "physical")
  local pulse = def("DARK_PULSE", "DARK", 80, "special")
  local steel = def("IRON_HEAD", "STEEL", 80, "physical")
  local bug = def("X_SCISSOR", "BUG", 80, "physical")
  local water = def("WATER_GUN", "WATER", 40, "special")
  local tackle = def("TACKLE", "NORMAL", 40, "physical")
  local edge = def("DOUBLE_EDGE", "NORMAL", 120, "physical", "EFFECT_RECOIL_HIT")
  local swift = def("SWIFT", "NORMAL", 60, "special", "EFFECT_ALWAYS_HIT")
  eq(one("IRON_FIST", punch), "6/5", "Iron Fist: x1.2 on a punch")
  eq(one("IRON_FIST", slash), "", "and nothing on Slash")
  eq(one("SHARPNESS", slash), "3/2", "Sharpness: x1.5 on a slicing move")
  eq(one("MEGA_LAUNCHER", pulse), "3/2", "Mega Launcher: x1.5 on a pulse")
  eq(one("STEELY_SPIRIT", steel), "3/2", "Steely Spirit: x1.5 on a Steel move")
  eq(one("TOUGH_CLAWS", tackle), "13/10", "Tough Claws: x1.3 on contact")
  eq(one("TOUGH_CLAWS", swift), "", "and not on Swift")
  eq(one("RECKLESS", edge), "6/5", "Reckless: x1.2 on a recoil move")
  eq(one("GORILLA_TACTICS", tackle), "3/2", "Gorilla Tactics: x1.5 physical")
  eq(one("GORILLA_TACTICS", swift), "", "and not special")
  local low = function(_, p) p.hp = math.floor(p.maxHp / 3) end
  eq(one("TORRENT", water, low), "3/2", "Torrent in a pinch")
  eq(one("TORRENT", water), "", "Torrent above a third")
  eq(one("SWARM", bug, low), "3/2", "Swarm in a pinch")
  eq(one("OVERGROW", def("VINE_WHIP", "GRASS", 45, "physical"), low), "3/2", "Overgrow in a pinch")
  local same = function(_, p, e) p.gender, e.gender = "male", "male" end
  local other = function(_, p, e) p.gender, e.gender = "male", "female" end
  eq(one("RIVALRY", tackle, same), "5/4", "Rivalry: x1.25 same gender")
  eq(one("RIVALRY", tackle, other), "3/4", "Rivalry: x0.75 opposite")
  eq(one("ANALYTIC", tackle, function(b) b.firstMover = "enemy" end), "13/10", "Analytic: x1.3 moving last")
  eq(one("ANALYTIC", tackle, function(b) b.firstMover = "player" end), "", "and nothing moving first")
  do
    local b, p, e = newBattle(withAbility("PIXILATE"), "BBB")
    local list, out = mods(b, p, e, tackle)
    eq(list .. " " .. tostring(out.moveType), "6/5 FAIRY", "Pixilate: Normal becomes Fairy, x1.2")
    local b2, p2, e2 = newBattle(withAbility("GALVANIZE"), "BBB")
    list, out = mods(b2, p2, e2, tackle)
    eq(list .. " " .. tostring(out.moveType), "6/5 ELECTRIC", "Galvanize: Normal becomes Electric, x1.2")
  end
  do
    local b, p, e = newBattle("AAA", withAbility("MARVEL_SCALE"))
    e.status = "burn"
    eq((mods(b, p, e, tackle)), "2/3", "Marvel Scale: x2/3 physical with a status")
    e.status = nil
    eq((mods(b, p, e, tackle)), "", "and nothing without one")
  end
  do
    local b, p, e = newBattle(withAbility("SNIPER"), "BBB")
    local _, out = mods(b, p, e, tackle)
    check(out.sniper, "Sniper: the critical's x2.25 is asked for")
    -- SUPER_LUCK reaches Damage.criticalLevel as superLuck (Rules.critical).
    local level = Damage.criticalLevel({ superLuck = true })
    eq(level, 1, "Super Luck: one critical level")
  end
  do
    local bS, pS, eS = newBattle("AAA", newMon(withAbility("SOLID_ROCK", "GRASSY")))
    local bN, pN, eN = newBattle("AAA", "GRASSY")
    local fire = MOVES.EMBER
    local rock, plain = damage(bS, pS, eS, "EMBER"), damage(bN, pN, eN, "EMBER")
    check(fire and rock < plain and rock >= math.floor(plain * 0.7), "Solid Rock: x0.75 on a super-effective hit")
  end
  do
    local b, p = newBattle(withAbility("MINDS_EYE"), "GHOSTY")
    check(damage(b, p, b.enemy, "TACKLE") > 0, "Mind's Eye: a Normal move hits a Ghost")
    check(Abilities.accuracy(b, p, b.enemy, MOVES.TACKLE).ignoreEvasionRise, "and ignores evasion rises")
  end
  do
    local b, p, e = newBattle("AAA", withAbility("TANGLED_FEET"))
    eq(#Abilities.accuracy(b, p, e, MOVES.TACKLE).mods, 0, "Tangled Feet unconfused")
    b:volatile(e).confuseCount = 2
    local m = Abilities.accuracy(b, p, e, MOVES.TACKLE).mods[1]
    eq(m and m[1] .. "/" .. m[2], "1/2", "Tangled Feet: x0.5 while confused")
    local b2, p2, e2 = newBattle("AAA", withAbility("SNOW_CLOAK"))
    b2.weather = "hail"
    m = Abilities.accuracy(b2, p2, e2, MOVES.TACKLE).mods[1]
    eq(m and m[1] .. "/" .. m[2], "4/5", "Snow Cloak: x0.8 in hail")
  end
  do
    local b, p, e = newBattle("AAA", withAbility("BIG_PECKS"))
    b:changeStageAgainstMist(p, e, "defense", -1)
    eq(stage(b, e, "defense"), 0, "Big Pecks keeps its Defense")
    b:changeStageAgainstMist(p, e, "attack", -1)
    eq(stage(b, e, "attack"), -1, "but not its Attack")
  end
  do
    local b, p, e = newBattle(withAbility("OBLIVIOUS"), "BBB")
    b:volatile(p).attract = true
    Abilities.healStatus(b, p)
    eq(b:volatile(p).attract, nil, "Oblivious: no infatuation")
  end
  do
    local b, p, e = newBattle("AAA", withAbility("BERSERK"))
    e.hp = math.floor(e.maxHp / 2) + 3
    b:useMove(p, e, "TACKLE")
    check(e.hp > 0 and e.hp <= math.floor(e.maxHp / 2), "harness: the hit takes Berserk below half (" .. e.hp .. ")")
    eq(stage(b, e, "specialAttack"), 1, "Berserk: +1 Sp. Atk")
  end
  do
    local b, p, e = newBattle(withAbility("SERENE_GRACE"), "BBB")
    -- 10% Fire Punch is 25/256; doubled, 50: a roll of 49 lands, 50 does not.
    local stack = Abilities.state.stack
    stack[#stack + 1] = { battle = b, attacker = p, defender = e }
    seq = { 49 }
    check(not b:effectChanceFailed(MOVES.FIRE_PUNCH, e), "Serene Grace: a roll of 49 lands a doubled 10%")
    seq = { 50 }
    check(b:effectChanceFailed(MOVES.FIRE_PUNCH, e), "and 50 does not")
    stack[#stack] = nil
  end
  do
    local b, p, e = newBattle("AAA", withAbility("ARMOR_TAIL"))
    texts(b)
    local hp = e.hp
    b:useMove(p, e, "QUICK_ATTACK")
    check(e.hp == hp and has(texts(b), "cannot"), "Armor Tail: Quick Attack cannot be used")
  end
  do
    local b = newBattle(withAbility("UNNERVE"), "BBB")
    texts(b)
    Abilities.entry(b, b.player)
    check(has(texts(b), "eat Berries"), "Unnerve announces itself on entry")
  end
  do
    local imp = newMon(withAbility("IMPOSTER"))
    local foe = newMon(withAbility("LEVITATE", "GHOSTY"))
    local b = newBattle(imp, foe)
    Abilities.entry(b, b.player)
    check(b:volatile(b.player).transformed, "Imposter transforms on entry")
    eq(Abilities.get(b, b.player), "LEVITATE", "and takes the foe's ability")
  end
end

print(("%d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
