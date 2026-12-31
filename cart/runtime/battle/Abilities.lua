-- Polished Crystal 3.3.0's abilities in battle (PR 4: part 1).
--
-- Every rule is read from Polished's engine/battle/abilities.asm and the
-- call sites in effect_commands.asm, core.asm and stats.asm (tag v3.3.0);
-- the routine is named next to each.  Part 1 has the core (the ability on
-- each battler, the banner, Mold Breaker, Neutralizing Gas, Cloud Nine) and
-- six families: switch-in, immunities and damage taken, damage dealt,
-- accuracy, criticals, and status immunities and reactions.  Contact, end
-- of turn, speed and priority, switching and the field abilities are part
-- 2 (PR 5).  docs/dev/phase4.md has the table, ability by ability.
--
-- Mechanisms (docs/dev/cart-seams.md lists the patches):
--
--   move_effects: EFFECT_ABILITY_BLOCKED (register)
--   battle.charge_required                                    (hook)
--   battle.started, battle.battler_switched, battle.fainted   (events)
--   Battle.useMove, Battle.moveDef, Battle.dealDamage,
--   Battle.changeStage, Battle.changeStageAgainstMist,
--   Battle.applyStatus, Battle.applyConfusion,
--   Battle.effectChanceFailed, Battle.spikesDamage,
--   Effects.hitCount, and a row in Effects.NO_CHECKHIT        (patches)
--
-- Rules.lua reads the damage, accuracy, critical and speed families from
-- here; Moves.lua reads Sticky Hold, Suction Cups, Rock Head and Skill Swap
-- through Moves.hooks.
local Util = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Util")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local BASE = MODULE:match("^(.-)[^%.]+$")
local Identity = require(BASE .. "Identity")
local Moves = require(BASE .. "Moves")
local Strings = require("src.core.Strings")

local A = {}

A.state = {
  names = {},
  -- What a move did, for the reactions after it (a stack: Metronome and
  -- Sleep Talk call useMove from inside it).
  stack = {},
  -- The move record useMove is about to read, changed (an ability
  -- blocks the move, or takes its recoil or drain away).
  override = nil,
  -- One ability at a time prints its banner once (BeginAbility and
  -- ShowPotentialAbilityActivation).
  shown = nil,
  noContrary = false,
  stats = { banners = 0, entries = 0, blocked = 0 },
}
local st = A.state

-- Part 2 (Abilities2.lua) hangs on the move here: `before` may change the
-- move record (Prankster, Magic Bounce), `enter` runs as the move starts
-- and returns what undoes it (Infiltrator), `hit` and `after` run once it
-- is done (contact, Cursed Body, Aftermath, Moxie, Parental Bond).
A.ext = {}

local function set(list)
  local out = {}
  for _, v in ipairs(list) do out[v] = true end
  return out
end

-- data/abilities/flags.asm, IGNORABLE.
A.MOLD_BREAKER_SUPPRESSED = set({
  "ARMOR_TAIL", "BATTLE_ARMOR", "BIG_PECKS", "BULLETPROOF", "CLEAR_BODY", "CONTRARY", "DAMP", "DRY_SKIN",
  "FILTER", "FLASH_FIRE", "FLUFFY", "FUR_COAT", "HYPER_CUTTER", "ILLUMINATE", "IMMUNITY", "INNER_FOCUS",
  "INSOMNIA", "IRON_BARBS", "KEEN_EYE", "LEAF_GUARD", "LEVITATE", "LIGHT_METAL", "LIGHTNING_ROD", "LIMBER",
  "MAGIC_BOUNCE", "MAGMA_ARMOR", "MARVEL_SCALE", "MINDS_EYE", "MOTOR_DRIVE", "MULTISCALE", "OBLIVIOUS", "OVERCOAT",
  "OWN_TEMPO", "PASTEL_VEIL", "SAND_VEIL", "SAP_SIPPER", "SHELL_ARMOR", "SHIELD_DUST", "SNOW_CLOAK",
  "SOLID_ROCK", "SOUNDPROOF", "STICKY_HOLD", "STURDY", "SUCTION_CUPS", "TANGLED_FEET", "THICK_FAT",
  "UNAWARE", "VITAL_SPIRIT", "VOLT_ABSORB", "WATER_ABSORB", "WATER_VEIL", "WHITE_SMOKE", "WIND_RIDER",
  "WONDER_SKIN",
})
-- data/abilities/flags.asm, NO_INTIMIDATE.
A.NO_INTIMIDATE = set({ "INNER_FOCUS", "OWN_TEMPO", "OBLIVIOUS", "SCRAPPY" })
-- move_effects/skill_swap.asm: TraceExcepts, SkillSwapExcepts,
-- NoSkillSwapEntryAbilities.
A.TRACE_EXCEPT = set({ "IMPOSTER", "TRACE", "NO_ABILITY", "NEUTRALIZING_GAS" })
A.SWAP_EXCEPT = set({ "NO_ABILITY", "NEUTRALIZING_GAS" })
A.NO_SWAP_ENTRY = set({ "IMPOSTER", "CLOUD_NINE" })
-- data/abilities/type_nullification_abilities.asm
A.TYPE_NULLIFY = {
  VOLT_ABSORB = "ELECTRIC", LIGHTNING_ROD = "ELECTRIC", MOTOR_DRIVE = "ELECTRIC",
  DRY_SKIN = "WATER", WATER_ABSORB = "WATER", FLASH_FIRE = "FIRE", SAP_SIPPER = "GRASS",
}
-- data/moves/*.asm: the move lists abilities read.
A.SOUND_MOVES = set({ "BUG_BUZZ", "DISARM_VOICE", "GROWL", "HYPER_VOICE", "PERISH_SONG", "ROAR", "SCREECH",
  "SING", "SUPERSONIC", "HEAL_BELL", "SNARL" })
A.BULLET_MOVES = set({ "AURA_SPHERE", "ENERGY_BALL", "FOCUS_BLAST", "GYRO_BALL", "OCTAZOOKA", "ROCK_BLAST",
  "SEED_BOMB", "SHADOW_BALL", "SLUDGE_BOMB", "ZAP_CANNON" })
A.PUNCHING_MOVES = set({ "BULLET_PUNCH", "DIZZY_PUNCH", "DRAIN_PUNCH", "DYNAMICPUNCH", "FIRE_PUNCH",
  "ICE_PUNCH", "MACH_PUNCH", "THUNDERPUNCH" })
A.SLICING_MOVES = set({ "AERIAL_ACE", "AIR_SLASH", "CUT", "DRAGON_CLAW", "METAL_CLAW", "NIGHT_SLASH",
  "RAZOR_LEAF", "SHADOW_CLAW", "SLASH", "X_SCISSOR", "LEAF_BLADE", "PSYCHO_CUT" })
A.LAUNCHER_MOVES = set({ "AURA_SPHERE", "DARK_PULSE", "DRAGON_PULSE", "WATER_PULSE" })
-- WindMoves, without its fifth row, Sandstorm: that move aims at nobody, so
-- its script never asks the target's ability.
A.WIND_MOVES = set({ "BLIZZARD", "GUST", "HURRICANE", "ICY_WIND" })
A.POWDER_MOVES = set({ "POISONPOWDER", "SLEEP_POWDER", "SPORE", "STUN_SPORE" })
-- AbnormalContactMoves: physical moves that make no contact, special moves
-- that do (_CheckContactMove).
A.ABNORMAL_CONTACT = set({ "DRAINING_KISS", "PETAL_DANCE", "BONEMERANG", "BULLDOZE", "EARTHQUAKE",
  "EXPLOSION", "GUNK_SHOT", "ICE_SHARD", "ICICLE_CRASH", "ICICLE_SPEAR", "MAGNITUDE", "PAY_DAY",
  "PIN_MISSILE", "POISON_STING", "RAZOR_LEAF", "ROCK_BLAST", "ROCK_SLIDE", "ROCK_THROW", "SACRED_FIRE",
  "SEED_BOMB", "STONE_EDGE", "PSYCHO_CUT" })
-- CanStatusTarget's ability immunities (Vital Spirit as Insomnia, Pastel
-- Veil as Immunity).
A.STATUS_IMMUNE = {
  IMMUNITY = { poison = true, toxic = true }, PASTEL_VEIL = { poison = true, toxic = true },
  WATER_VEIL = { burn = true }, LIMBER = { paralyze = true },
  INSOMNIA = { sleep = true }, VITAL_SPIRIT = { sleep = true }, MAGMA_ARMOR = { freeze = true },
}
-- StatusHealAbilities: the status each one cures the moment it has it.
A.STATUS_HEAL = {
  LIMBER = { paralyze = true }, IMMUNITY = { poison = true, toxic = true },
  PASTEL_VEIL = { poison = true, toxic = true }, MAGMA_ARMOR = { freeze = true },
  WATER_VEIL = { burn = true }, INSOMNIA = { sleep = true }, VITAL_SPIRIT = { sleep = true },
}
-- FarChangeStat's .check_ability: the drops each one refuses.
A.STAT_GUARD = {
  CLEAR_BODY = true, WHITE_SMOKE = true,
  HYPER_CUTTER = "attack", BIG_PECKS = "defense",
  KEEN_EYE = "accuracy", ILLUMINATE = "accuracy", MINDS_EYE = "accuracy",
}

-- ----------------------------------------------------------------- helpers
local function T(name) return Identity.state.typeId(name) end
local function opponent(b, mon) return mon == b.player and b.enemy or b.player end
local maxHp = Util.maxHp
local alive = Util.alive
local function stages(b, mon) return b.stages[b:sideOf(mon)] or {} end
local function say(b, label, user, target, value)
  b:emit({ kind = "message", text = b:romText(label, user, target, value) })
end
local function hasType(b, mon, t)
  for _, x in ipairs(b:battlerTypes(mon)) do if x == t then return true end end
  return false
end
local function moveName(b, id)
  local def = b:moveDef(id)
  return (def and def.name) or id
end
local function isStatus(def) return (def.power or 0) == 0 and Moves.state.categories[def.id] == nil end
local function category(def) return Moves.state.categories[def.id] or "status" end
A.category = category

-- The ability on a battler: what Trace, Imposter or Skill Swap wrote (the
-- volatile area, which a switch clears), else the species' for its slot.
function A.raw(b, mon)
  if not mon then return nil end
  local v = b and b:volatile(mon)
  local a = v and v.ability
  if a == nil then return Identity.abilityOf(mon) end
  -- NO_TRANSFORM (data/abilities/flags.asm): a copied Neutralizing Gas does
  -- nothing.
  if a == "NEUTRALIZING_GAS" and v.transformed then return "NO_ABILITY" end
  return a or nil
end
function A.setAbility(b, mon, ability) b:volatile(mon).ability = ability or false end

-- GetTrueUserAbility / GetOpponentAbility: nothing while the other side's
-- Neutralizing Gas is up (a fainted mon's gas is gone:
-- SuppressUserAbilities), except Neutralizing Gas itself.
function A.get(b, mon)
  local a = A.raw(b, mon)
  if a == nil or a == "NO_ABILITY" then return nil end
  if a ~= "NEUTRALIZING_GAS" then
    local o = opponent(b, mon)
    if alive(o) and A.raw(b, o) == "NEUTRALIZING_GAS" then return nil end
  end
  return a
end

-- GetOpponentAbilityAfterMoldBreaker: the target's, unless the attacker's
-- Mold Breaker ignores it.
function A.against(b, attacker, target)
  local a = A.get(b, target)
  if a and attacker and A.get(b, attacker) == "MOLD_BREAKER" and A.MOLD_BREAKER_SUPPRESSED[a] then
    return nil
  end
  return a
end

-- GetWeatherAfterCloudNine: no weather while a Cloud Nine is out, unless
-- a Neutralizing Gas is too.  (Utility Umbrella is PR 6.)
function A.weather(b)
  local w = b and b.weather
  if not w then return nil end
  local p, e = A.raw(b, b.player), A.raw(b, b.enemy)
  if p == "NEUTRALIZING_GAS" or e == "NEUTRALIZING_GAS" then return w end
  if p == "CLOUD_NINE" or e == "CLOUD_NINE" then return nil end
  return w
end

-- GetSolarizedWeather: the weather a mon's own move acts in.  Mega Sol's
-- moves act in the sun whatever the sky says, also under a Cloud Nine.
-- The second answer: it is Mega Sol's sun, not the sky's.
function A.moveWeather(b, user)
  local sky = A.weather(b)
  if user and sky ~= "sun" and A.get(b, user) == "MEGA_SOL" then return "sun", true end
  return sky, false
end

-- The attacker whose Mold Breaker is at work: 3.3.0 keeps it up for the
-- whole move, so a mon that comes in during it is not spared either.
function A.breaking(b, mon)
  local ctx = st.stack[#st.stack]
  if not ctx or ctx.battle ~= b or ctx.attacker == mon then return nil end
  return ctx.attacker
end

-- CheckSubHit: the move's last hit stopped at a Substitute, also at one it
-- broke.
function A.stoppedBySubstitute(b, ctx)
  if ctx.subHit ~= nil then return ctx.subHit end
  return alive(ctx.defender) and (b:volatile(ctx.defender).substitute or 0) > 0
end

function A.name(id)
  if not id then return "" end
  local name = st.names[id]
  if name then return name end
  return (id:lower():gsub("_", " "):gsub("(%a)(%w*)", function(a, r) return a:upper() .. r end))
end

-- The abilities that have shown in battle, by Pokemon (battle/InfoPanel.lua).
local shownAbility = setmetatable({}, { __mode = "k" })
function A.show(mon, id) shownAbility[mon] = id end
function A.seen(mon, id) return id ~= nil and shownAbility[mon] == id end

-- The banner: Polished slides the ability out from the battler's side;
-- here it is a line in the text box (the only visual of the phase).
function A.banner(b, mon)
  A.show(mon, A.raw(b, mon))
  if st.shown and st.shown[mon] then return end
  if st.shown then st.shown[mon] = true end
  st.stats.banners = st.stats.banners + 1
  b:emit({ kind = "message", ability = A.raw(b, mon),
    text = Strings("%s's\n%s!", b:battlerName(mon), A.name(A.raw(b, mon))) })
end

-- BeginAbility ... EndAbility.
function A.run(_b, fn, ...)
  local outer = st.shown
  if not outer then st.shown = {} end
  local ok, err = pcall(fn, ...)
  if not outer then st.shown = nil end
  if not ok then error(err, 0) end
  return err
end

local function doesntAffect(b, mon)
  local foe = opponent(b, mon)
  say(b, "DoesntAffectText", foe, mon)
end

-- What a stat change would do, with Contrary.
local function wouldChange(b, mon, stat, n)
  local Effects = require("src.battle.gen2.Effects")
  if A.get(b, mon) == "CONTRARY" then n = -n end
  local now = stages(b, mon)[stat] or 0
  if n > 0 then return now < Effects.MAX_STAGE end
  return now > -Effects.MAX_STAGE
end

-- FarChangeStat with STAT_SILENT: whether a drop the foe causes would do
-- anything (a Contrary mon rises instead, past every guard but a
-- Substitute).
function A.canDrop(b, mon, stat)
  if not wouldChange(b, mon, stat, -1) then return false end
  local state, a = b:volatile(mon), A.get(b, mon)
  if (state.substitute or 0) > 0 then return false end
  if a == "CONTRARY" then return true end
  local guard = A.STAT_GUARD[a]
  if state.mist or guard == true or guard == stat then return false end
  return not b:statDropBlocked(mon) and b:heldEffect(mon, "check") ~= "HELD_CLEAR_AMULET"
end

-- StatUpAbility: silent when the stat cannot move.
function A.statUp(b, mon, stat, n)
  if not alive(mon) or not wouldChange(b, mon, stat, n) then return false end
  return A.run(b, function()
    A.banner(b, mon)
    return b:changeStage(mon, stat, n)
  end)
end

-- ------------------------------------------------------- switch-in family
local function heal(b, mon, amount)
  return b:heal(mon, math.max(1, math.floor(amount)))
end

-- HealStatusAbility, OwnTempoAbility, ObliviousAbility.
function A.healStatus(b, mon)
  if not alive(mon) then return end
  local a = A.get(b, mon)
  local cures = A.STATUS_HEAL[a]
  if cures and mon.status and cures[mon.status] then
    A.run(b, function()
      A.banner(b, mon)
      mon.status, mon.statusTurns, mon.toxicCounter = nil, nil, nil
      b:emit({ kind = "status", side = b:sideOf(mon), status = nil, text = b:romText("BecameHealthyText", mon, mon) })
    end)
  elseif a == "OWN_TEMPO" and b:volatile(mon).confuseCount then
    A.run(b, function()
      A.banner(b, mon)
      b:volatile(mon).confuseCount = nil
      say(b, "ConfusedNoMoreText", mon, mon)
    end)
  elseif a == "OBLIVIOUS" and b:volatile(mon).attract then
    A.run(b, function()
      A.banner(b, mon)
      b:volatile(mon).attract = nil
      say(b, "NoLongerInfatuatedText", mon, mon)
    end)
  end
end

local function notify(label)
  return function(b, mon, foe)
    A.banner(b, mon)
    say(b, label, mon, foe)
  end
end

-- WeatherAbility plays the weather move's animation between the banner and
-- the line (PlayBattleAnimDE with RAIN_DANCE, SUNNY_DAY, SANDSTORM or HAIL).
-- A text-less event carrying moveAnim plays it as Magnitude's does.
A.WEATHER_ANIMS = { rain = "RAIN_DANCE", sun = "SUNNY_DAY", sandstorm = "SANDSTORM", hail = "HAIL" }
local function weatherAbility(weather)
  return function(b, mon)
    if b.weather == weather then return end
    A.banner(b, mon)
    b:emit({ kind = "message", moveAnim = A.WEATHER_ANIMS[weather], side = b:sideOf(mon) })
    b.weather = weather
    b.weatherTurns = Moves.hooks.duration(b, mon, weather) or Moves.WEATHER_TURNS
    b:emit({ kind = "weather", weather = weather, text = Moves.weatherText(b, "start", weather) })
  end
end

-- The entry table (BattleEntryAbilitiesNonfainted, BattleEntryAbilities,
-- StatusHealAbilities).  `foe` is true for the ones that need the foe up.
A.ENTRY = {}
A.ENTRY_NEEDS_FOE = set({ "TRACE", "IMPOSTER", "INTIMIDATE", "DOWNLOAD", "ANTICIPATION", "FOREWARN",
  "FRISK", "UNNERVE" })

-- TraceAbility: a foe's ability Trace can copy, then that ability's entry.
A.ENTRY.TRACE = function(b, mon, foe)
  local theirs = A.get(b, foe)
  if not theirs or A.TRACE_EXCEPT[theirs] then return end
  A.banner(b, mon)
  A.banner(b, foe)
  say(b, "TraceActivationText", mon, foe, A.name(theirs))
  A.setAbility(b, mon, theirs)
  st.shown = {}
  A.entry(b, mon)
end

-- ImposterAbility: Transform, then the copied ability's entry.
A.ENTRY.IMPOSTER = function(b, mon, foe)
  local Battle = require("src.battle.gen2.Battle")
  A.banner(b, mon)
  Battle.MOVE_EFFECTS.EFFECT_TRANSFORM(b, mon, foe)
  if b:volatile(mon).transformed then
    local theirs = A.raw(b, foe)
    A.setAbility(b, mon, theirs)
    if theirs ~= "IMPOSTER" then
      st.shown = {}
      A.entry(b, mon)
    end
  end
end

-- IntimidateAbility: -1 Attack on the foe through the stat rules (Mist,
-- Clear Body, Contrary, Defiant), Rattled's +1 Speed after a drop; four
-- abilities resist it.
A.ENTRY.INTIMIDATE = function(b, mon, foe)
  local theirs = A.get(b, foe)
  if theirs and A.NO_INTIMIDATE[theirs] then
    A.banner(b, mon)
    A.banner(b, foe)
    say(b, "BattleText_IntimidateResisted", mon, foe, A.name(theirs))
    return
  end
  A.banner(b, mon)
  if (b:volatile(foe).substitute or 0) > 0 then
    say(b, "ButItFailedText", mon, foe)
    return
  end
  local dropped = b:changeStageAgainstMist(mon, foe, "attack", -1)
  if dropped and A.get(b, foe) == "RATTLED" then
    st.shown = {}
    A.statUp(b, foe, "speed", 1)
  end
end

-- DownloadAbility: Attack if the foe's Defense is below its Sp. Def,
-- Sp. Atk otherwise.
A.ENTRY.DOWNLOAD = function(b, mon, foe)
  local s = foe.stats or {}
  local stat = (s.defense or 0) < (s.specialDefense or 0) and "attack" or "specialAttack"
  A.banner(b, mon)
  b:changeStage(mon, stat, 1)
end

-- AnticipationAbility: a damaging move of the foe's that is super
-- effective (Counter and Mirror Coat count, by type).
A.ENTRY.ANTICIPATION = function(b, mon, foe)
  local Damage = require("src.battle.gen2.Damage")
  for _, m in ipairs(foe.moves or {}) do
    local def = b:moveDef(m.id)
    if def and not isStatus(def) then
      local x = Damage.typeMultiplier(def.type, b:battlerTypes(mon), b:matchupsAgainst(mon))
      if x and x >= 20 then
        A.banner(b, mon)
        say(b, "ShudderedText", foe, mon)
        return
      end
    end
  end
end

-- ForewarnAbility: the foe's strongest move (Counter's 120), ties at
-- random (the n-th of n equal ones replaces 1/n of the time).
A.ENTRY.FOREWARN = function(b, mon, foe)
  local best, power, ties = nil, 0, 0
  for _, m in ipairs(foe.moves or {}) do
    local def = b:moveDef(m.id)
    if def then
      local p = def.power or 0
      if def.effect == "EFFECT_COUNTER_BY_CATEGORY" then p = 120 end
      if p > 0 then
        if p > power then
          best, power, ties = m.id, p, 0
        elseif p == power then
          ties = ties + 1
          if b:roller()(ties + 1) == 0 then best = m.id end
        end
      end
    end
  end
  if not best then return end
  A.banner(b, mon)
  say(b, "ForewarnText", mon, foe, moveName(b, best))
end

-- FriskAbility.
A.ENTRY.FRISK = function(b, mon, foe)
  if not foe.item then return end
  local def = b:itemDef(foe.item)
  A.banner(b, mon)
  say(b, "FriskedItemText", mon, foe, (def and def.name) or foe.item)
end

A.ENTRY.UNNERVE = notify("NotifyUnnerve")
A.ENTRY.CLOUD_NINE = notify("NotifyCloudNine")
A.ENTRY.PRESSURE = notify("NotifyPressure")
A.ENTRY.MOLD_BREAKER = notify("NotifyMoldBreaker")
A.ENTRY.NEUTRALIZING_GAS = notify("NotifyNeutralizingGas")
A.ENTRY.DRIZZLE = weatherAbility("rain")
A.ENTRY.DROUGHT = weatherAbility("sun")
A.ENTRY.SAND_STREAM = weatherAbility("sandstorm")
A.ENTRY.SNOW_WARNING = weatherAbility("hail")

-- ScreenCleanerAbility: both sides' screens go.
A.ENTRY.SCREEN_CLEANER = function(b, mon)
  local any = false
  for _, side in ipairs({ "player", "enemy" }) do
    local s = b.screens and b.screens[side] or {}
    if (s.reflect or 0) > 0 or (s.lightScreen or 0) > 0 then any = true end
  end
  if not any then return end
  A.banner(b, mon)
  local order = b:sideOf(mon) == "player" and { "player", "enemy" } or { "enemy", "player" }
  for _, side in ipairs(order) do
    local s = b.screens[side]
    local prefix = side == "player" and "Your" or "The foe's"
    if (s.reflect or 0) > 0 then
      s.reflect = 0
      say(b, "BattleText_ReflectFaded", nil, nil, prefix)
    end
    if (s.lightScreen or 0) > 0 then
      s.lightScreen = 0
      say(b, "BattleText_LightScreenFell", nil, nil, prefix)
    end
  end
end

-- RunEntryAbilitiesInner for one battler.
function A.entry(b, mon, opts)
  if not b or not alive(mon) then return end
  local foe = opponent(b, mon)
  local a = A.get(b, mon)
  if not a then return end
  if opts and opts.skillSwap and A.NO_SWAP_ENTRY[a] then return end
  local fn = A.ENTRY[a]
  if fn and A.ENTRY_NEEDS_FOE[a] and not alive(foe) then fn = nil end
  st.stats.entries = st.stats.entries + 1
  A.run(b, function()
    if fn then fn(b, mon, foe) end
    A.healStatus(b, mon)
  end)
end

-- RunBothEntryAbilities: the faster first (a Neutralizing Gas on both
-- sides prints once).
function A.entryBoth(b)
  local first, second = b.player, b.enemy
  if alive(first) and alive(second) and b:effectiveSpeed(second) > b:effectiveSpeed(first) then
    first, second = second, first
  end
  if A.raw(b, first) == "NEUTRALIZING_GAS" and A.raw(b, second) == "NEUTRALIZING_GAS" then
    A.entry(b, second)
    return
  end
  A.entry(b, first)
  A.entry(b, second)
end

-- RunEntryAbilities: the one that came in, then a foe's Trace that found
-- nothing to copy before.
function A.entrySwitched(b, mon)
  A.entry(b, mon)
  local foe = opponent(b, mon)
  if alive(mon) and alive(foe) and A.get(b, mon) ~= "TRACE" and A.get(b, foe) == "TRACE" then
    A.entry(b, foe)
  end
end

-- SuppressUserAbilities: a Neutralizing Gas that faints or leaves wakes
-- the foe's entry ability (unless it has gas or Unnerve too).
function A.gasLeft(b, gone, foe)
  if A.raw(b, gone) ~= "NEUTRALIZING_GAS" or not alive(foe) then return end
  local theirs = A.raw(b, foe)
  if theirs == "NEUTRALIZING_GAS" or theirs == "UNNERVE" then return end
  A.entry(b, foe, { skillSwap = true })
end

-- ---------------------------------------- immunities: the move never lands
-- CheckNullificationAbilities, the Levitate arm of CheckTypeMatchup,
-- checkpriority (Armor Tail, Soundproof), Overcoat on the powders, Damp,
-- and Rest against Insomnia, Vital Spirit and Leaf Guard.  Returns what
-- the blocked move does instead: { ability, mon, how }.
function A.blocks(b, attacker, defender, def, moveId)
  if not alive(defender) or attacker == defender then return nil end
  local Effects = require("src.battle.gen2.Effects")
  local effect = def.effect
  if effect == "EFFECT_METRONOME" or effect == "EFFECT_MIRROR_MOVE" or effect == "EFFECT_SLEEP_TALK" then
    return nil
  end
  -- The charge turn of a two-turn move does not reach the target yet.
  local charge = Effects.CHARGE[effect]
  if effect == "EFFECT_SOLARBEAM" and A.moveWeather(b, attacker) == "sun" then charge = nil end
  if charge and b:volatile(attacker).chargeMove ~= moveId then return nil end

  if moveId == "REST" then
    local mine = A.get(b, attacker)
    if mine == "INSOMNIA" or mine == "VITAL_SPIRIT" or (mine == "LEAF_GUARD" and A.weather(b) == "sun") then
      return { ability = mine, mon = attacker, how = "silent" }
    end
    return nil
  end

  local theirs = A.against(b, attacker, defender)
  if not theirs then return nil end
  local status = isStatus(def)
  -- BattleCommand_checkpriority
  if theirs == "ARMOR_TAIL" and Moves.hooks.priority(b, attacker, moveId, Moves.state.priority[moveId] or 0) > 0 then
    return { ability = theirs, mon = defender, how = "cannot" }
  end
  if theirs == "SOUNDPROOF" and A.SOUND_MOVES[moveId] then return { ability = theirs, mon = defender } end
  if theirs == "WIND_RIDER" and A.WIND_MOVES[moveId] then return { ability = theirs, mon = defender } end
  if theirs == "BULLETPROOF" and A.BULLET_MOVES[moveId] then return { ability = theirs, mon = defender } end
  if theirs == "DAMP" and effect == "EFFECT_SELFDESTRUCT" then
    return { ability = theirs, mon = defender, how = "cannot" }
  end
  if theirs == "OVERCOAT" and A.POWDER_MOVES[moveId] then return { ability = theirs, mon = defender } end
  -- Type immunity comes first (a Ground type's Lightning Rod never fires).
  if not status then
    local Damage = require("src.battle.gen2.Damage")
    local x = Damage.typeMultiplier(def.type, b:battlerTypes(defender), b:matchupsAgainst(defender))
    if x == 0 then return nil end
    -- (An Iron Ball grounds it: Moves.hooks.grounded, PR 6b.)
    if theirs == "LEVITATE" and def.type == T("GROUND") and not Moves.hooks.grounded(b, defender) then
      return { ability = theirs, mon = defender }
    end
  end
  local wanted = A.TYPE_NULLIFY[theirs]
  if wanted and def.type == T(wanted) then
    -- Status moves pass, except into Lightning Rod and Flash Fire (and
    -- Will-O-Wisp, a burn, into Flash Fire).
    if not status or theirs == "LIGHTNING_ROD" or (theirs == "FLASH_FIRE" and effect == "EFFECT_BURN") then
      return { ability = theirs, mon = defender }
    end
  end
  if theirs == "FLASH_FIRE" and effect == "EFFECT_BURN" then return { ability = theirs, mon = defender } end
  return nil
end

-- RunEnemyNullificationAbilities: what the ability does with the move.
A.ABSORB = {
  VOLT_ABSORB = "heal", WATER_ABSORB = "heal", DRY_SKIN = "heal",
  LIGHTNING_ROD = { "specialAttack", 1 }, MOTOR_DRIVE = { "speed", 1 }, SAP_SIPPER = { "attack", 1 },
  WIND_RIDER = { "attack", 1 },
}
function A.nullify(b, attacker, _defender, block)
  st.stats.blocked = st.stats.blocked + 1
  b:markMissed()
  local mon, a = block.mon, block.ability
  A.run(b, function()
    if block.how == "silent" then
      A.banner(b, mon)
      return
    end
    if block.how == "cannot" then
      A.banner(b, mon)
      say(b, "CannotUseText", mon, attacker, moveName(b, block.moveId))
      return
    end
    local absorb = A.ABSORB[a]
    if absorb == "heal" then
      A.banner(b, mon)
      if (mon.hp or 0) >= maxHp(mon) then
        say(b, "HPIsFullText", mon, mon)
      else
        heal(b, mon, maxHp(mon) / 4)
        say(b, "RegainedHealthText", mon, mon)
      end
    elseif absorb then
      -- StatUpAbility; at +6 these four say "doesn't affect" instead.
      if wouldChange(b, mon, absorb[1], absorb[2]) then
        A.banner(b, mon)
        b:changeStage(mon, absorb[1], absorb[2])
      else
        A.banner(b, mon)
        doesntAffect(b, mon)
      end
    elseif a == "FLASH_FIRE" then
      A.banner(b, mon)
      local v = b:volatile(mon)
      if v.flashFire then
        doesntAffect(b, mon)
      else
        v.flashFire = true
        say(b, "FirePoweredUpText", mon, mon)
      end
    else
      A.banner(b, mon)
      doesntAffect(b, mon)
    end
  end)
end

-- ------------------------------------------------------- damage families
-- The attacker's ApplyDamageAbilities rows, one per ability.  Each reads
-- the move through `k` (b, user, target, def, moveId, power, moveType,
-- weather, out) and multiplies with k.mul / k.phys / k.spec.
local PINCH = { OVERGROW = "GRASS", BLAZE = "FIRE", TORRENT = "WATER", SWARM = "BUG" }
local ATTACKER = {
  TECHNICIAN = function(k) if (k.power or 0) <= 60 then k.mul(3, 2) end end,
  HUGE_POWER = function(k) k.phys(2, 1) end,
  HUSTLE = function(k) k.phys(3, 2) end,
  GORILLA_TACTICS = function(k) k.phys(3, 2) end,
  RIVALRY = function(k)
    local g1, g2 = k.user.gender, k.target.gender
    if g1 and g2 and g1 ~= "unknown" and g2 ~= "unknown" then
      if g1 == g2 then k.mul(5, 4) else k.mul(3, 4) end
    end
  end,
  SHEER_FORCE = function(k) if A.sheerForce(k.b, k.user, k.def) then k.mul(13, 10) end end,
  ANALYTIC = function(k)
    local b = k.b
    if b.firstMover and b.firstMover ~= b:sideOf(k.user) then k.mul(13, 10) end
  end,
  SOLAR_POWER = function(k) if k.weather == "sun" then k.spec(3, 2) end end,
  IRON_FIST = function(k) if A.PUNCHING_MOVES[k.moveId] then k.mul(6, 5) end end,
  TOUGH_CLAWS = function(k) if A.contact(k.def, k.moveId, k.b, k.user) then k.mul(13, 10) end end,
  MEGA_LAUNCHER = function(k) if A.LAUNCHER_MOVES[k.moveId] then k.mul(3, 2) end end,
  SAND_FORCE = function(k)
    local t = k.moveType
    if k.weather == "sandstorm" and (t == T("GROUND") or t == T("ROCK") or t == T("STEEL")) then
      k.mul(13, 10)
    end
  end,
  RECKLESS = function(k)
    local effect = k.def.cartEffect or k.def.effect
    if k.moveId ~= "STRUGGLE" and (effect == "EFFECT_RECOIL_HIT" or effect == "EFFECT_JUMP_KICK") then k.mul(6, 5) end
  end,
  GUTS = function(k) if k.user.status then k.phys(3, 2) end end,
  PIXILATE = function(k) if k.out.moveType then k.mul(6, 5) end end,
  GALVANIZE = function(k) if k.out.moveType then k.mul(6, 5) end end,
  STEELY_SPIRIT = function(k) if k.moveType == T("STEEL") then k.mul(3, 2) end end,
  SHARPNESS = function(k) if A.SLICING_MOVES[k.moveId] then k.mul(3, 2) end end,
}
for name, kind in pairs(PINCH) do
  ATTACKER[name] = function(k)
    local user = k.user
    local pinch = (user.hp or 0) <= math.max(1, math.floor(maxHp(user) / 3))
    if pinch and k.moveType == T(kind) then k.mul(3, 2) end
  end
end

-- The target's rows.
local DEFENDER = {
  MULTISCALE = function(k) if (k.target.hp or 0) >= maxHp(k.target) then k.mul(1, 2) end end,
  MARVEL_SCALE = function(k) if k.target.status then k.phys(2, 3) end end,
  THICK_FAT = function(k) if k.moveType == T("FIRE") or k.moveType == T("ICE") then k.mul(1, 2) end end,
  DRY_SKIN = function(k) if k.moveType == T("FIRE") then k.mul(5, 4) end end,
  FUR_COAT = function(k) k.phys(1, 2) end,
  -- Weak to Fire, resistant to contact; a Fire contact move gets both.
  FLUFFY = function(k)
    if k.moveType == T("FIRE") then k.mul(2, 1) end
    if A.contact(k.def, k.moveId, k.b, k.user) then k.mul(1, 2) end
  end,
}

-- Scrappy and Mind's Eye read past the Foresight rows.
local function scrappyMatchups(b, target)
  local v = b:volatile(target)
  local was = v.identified
  v.identified = true
  b.identifiedMatchups = nil
  local matchups = b:matchupsAgainst(target)
  v.identified = was
  return matchups
end

-- After the type matchup: Tinted Lens, Filter and Solid Rock.
local function afterMatchup(out, mine, theirs, byte)
  if not byte then return end
  if mine == "TINTED_LENS" and byte > 0 and byte < 16 then
    out.afterMatchup[#out.afterMatchup + 1] = { 2, 1 }
  end
  if (theirs == "FILTER" or theirs == "SOLID_ROCK") and byte > 16 then
    out.afterMatchup[#out.afterMatchup + 1] = { 3, 4 }
  end
end

-- The ApplyDamageAbilities tables, ApplyDamageAbilities_AfterTypeMatchup,
-- Flash Fire, Unaware, Scrappy, Adaptability, Pixilate and Galvanize, for
-- Rules.damage.  `byte` is the matchup byte without STAB ($10 neutral).
-- Returns { mods, afterBurn, afterMatchup, moveType, matchups,
-- adaptability, ignoreAttackStage, ignoreDefenseStage, guts, sniper }.
function A.damage(b, user, target, def, moveId, power, matchupOf)
  local out = { mods = {}, afterBurn = {}, afterMatchup = {} }
  local mine, theirs = A.get(b, user), A.against(b, user, target)
  local cat = category(def)
  local moveType = def.type
  -- AteAbilities change the type before anything reads it.
  if (mine == "PIXILATE" or mine == "GALVANIZE") and moveType == T("NORMAL") then
    moveType = T(mine == "PIXILATE" and "FAIRY" or "ELECTRIC")
    out.moveType = moveType
  end
  local ctx = st.stack[#st.stack]
  if ctx and ctx.attacker == user then ctx.type = moveType end
  local k = { b = b, user = user, target = target, def = def, moveId = moveId,
    power = power, moveType = moveType, weather = A.weather(b), out = out }
  function k.mul(n, d) out.mods[#out.mods + 1] = { n, d } end
  function k.phys(n, d) if cat == "physical" then k.mul(n, d) end end
  function k.spec(n, d) if cat == "special" then k.mul(n, d) end end
  if ATTACKER[mine] then ATTACKER[mine](k) end
  if DEFENDER[theirs] then DEFENDER[theirs](k) end
  -- Flash Fire, after the burn (not under the foe's Neutralizing Gas).
  if b:volatile(user).flashFire and moveType == T("FIRE") and A.raw(b, target) ~= "NEUTRALIZING_GAS" then
    out.afterBurn[#out.afterBurn + 1] = { 3, 2 }
  end
  out.guts = mine == "GUTS"
  out.sniper = mine == "SNIPER"
  out.adaptability = mine == "ADAPTABILITY"
  -- ApplyStatBoostDamageAfterUnaware and its Defense twin.
  out.ignoreAttackStage = theirs == "UNAWARE"
  out.ignoreDefenseStage = mine == "UNAWARE"
  if mine == "SCRAPPY" or mine == "MINDS_EYE" then out.matchups = scrappyMatchups(b, target) end
  if matchupOf then afterMatchup(out, mine, theirs, matchupOf(moveType, out.matchups)) end
  if A.ext.mods then A.ext.mods(b, user, target, def, out) end
  return out
end

-- CheckSheerForceNegation: the move has an effect chance Sheer Force
-- takes away.
function A.sheerForce(b, user, def)
  return A.get(b, user) == "SHEER_FORCE" and (def.effectChanceRaw or 0) > 0 and (def.power or 0) > 0
end

-- _CheckContactMove: the user's Protective Pads or Punching Glove (PR 6a,
-- through Moves.hooks.contactBlocked), then physical and not abnormal, or
-- special and abnormal.
function A.contact(def, moveId, b, user)
  if b and user and Moves.hooks.contactBlocked(b, user, moveId) then return false end
  local cat = category(def)
  if cat == "status" or moveId == "STRUGGLE" then return false end
  local abnormal = A.ABNORMAL_CONTACT[moveId] == true
  if cat == "physical" then return not abnormal end
  return abnormal
end

-- ------------------------------------------------------- accuracy family
-- BattleCommand_checkhit's ability arms and ApplyAccuracyAbilities.
-- Returns { accuracy, mods, ignoreEvasion, ignoreEvasionRise,
-- ignoreAccuracy }.
function A.accuracy(b, user, target, def)
  local out = { mods = {} }
  local mine, theirs = A.get(b, user), A.against(b, user, target)
  if mine == "UNAWARE" then out.ignoreEvasion = true end
  if mine == "KEEN_EYE" or mine == "ILLUMINATE" or mine == "MINDS_EYE" then out.ignoreEvasionRise = true end
  if theirs == "UNAWARE" then out.ignoreAccuracy = true end
  if theirs == "WONDER_SKIN" and isStatus(def) then out.accuracy = 50 end
  if mine == "COMPOUND_EYES" then out.mods[#out.mods + 1] = { 13, 10 } end
  if mine == "HUSTLE" and category(def) == "physical" then out.mods[#out.mods + 1] = { 4, 5 } end
  local weather = A.moveWeather(b, user)
  if theirs == "TANGLED_FEET" and b:volatile(target).confuseCount then out.mods[#out.mods + 1] = { 1, 2 } end
  if theirs == "SAND_VEIL" and weather == "sandstorm" then out.mods[#out.mods + 1] = { 4, 5 } end
  if theirs == "SNOW_CLOAK" and weather == "hail" then out.mods[#out.mods + 1] = { 4, 5 } end
  return out
end

-- .NoGuardCheck: the user's or the target's (Mold Breaker does not reach
-- it).
function A.noGuard(b, user, target)
  return A.get(b, user) == "NO_GUARD" or A.get(b, target) == "NO_GUARD"
end

-- -------------------------------------------- status immunities, reactions
-- CanStatusTarget's ability arm, Leaf Guard (in sun) and Corrosion (which
-- goes through all of them for Poison and Toxic's own effects).
function A.statusImmune(b, mon, status, source)
  if not alive(mon) then return nil end
  local hostile = source and source ~= mon
  local a
  if hostile then a = A.against(b, source, mon) else a = A.get(b, mon) end
  if not a then return nil end
  if (status == "poison" or status == "toxic") and A.corrodes(b, source, mon) then return nil end
  local immune = A.STATUS_IMMUNE[a]
  if immune and immune[status] then return a end
  if a == "LEAF_GUARD" and A.weather(b) == "sun" then return a end
  return nil
end

function A.corrodes(b, source, mon)
  if not source or source == mon or A.get(b, source) ~= "CORROSION" then return false end
  local ctx = Moves.state.stack[#Moves.state.stack]
  local effect = ctx and ctx.attacker == source and ctx.def and ctx.def.effect
  return effect == "EFFECT_POISON" or effect == "EFFECT_TOXIC"
end

-- SynchronizeAbility: a burn, paralysis or poison the foe gave goes back
-- to it, through the same refusals.
function A.synchronize(b, mon, status, source)
  if not source or source == mon or not alive(source) or not alive(mon) then return end
  if A.get(b, mon) ~= "SYNCHRONIZE" then return end
  if not (status == "burn" or status == "paralyze" or status == "poison" or status == "toxic") then return end
  if source.status then return end
  A.run(b, function()
    A.banner(b, mon)
    if b:statusRefusedByType(source, nil, status) or A.statusImmune(b, source, status, mon) then
      doesntAffect(b, source)
      return
    end
    b:applyStatus(source, status, mon, {})
  end)
end

-- What an after-hit ability does (RunHitAbilities' target side, Anger
-- Point, Berserk).  `ctx` is the move's.
function A.afterHit(b, ctx)
  local attacker, defender = ctx.attacker, ctx.defender
  if not defender or attacker == defender or (ctx.dealt or 0) <= 0 then return end
  local theirs = A.against(b, attacker, defender)
  if not theirs or not alive(defender) or A.stoppedBySubstitute(b, ctx) then return end
  local Effects = require("src.battle.gen2.Effects")
  if theirs == "ANGER_POINT" and ctx.crit then
    if (stages(b, defender).attack or 0) < Effects.MAX_STAGE then
      A.run(b, function()
        A.banner(b, defender)
        stages(b, defender).attack = Effects.MAX_STAGE
        b:emit({ kind = "stage", side = b:sideOf(defender), stat = "attack", stages = 12,
          text = b:romText("AngerPointMaximizedAttackText", defender, attacker) })
      end)
    end
  end
  local t = ctx.type or (ctx.def and ctx.def.type)
  if theirs == "JUSTIFIED" and t == T("DARK") then
    A.statUp(b, defender, "attack", 1)
  elseif theirs == "RATTLED" and (t == T("BUG") or t == T("DARK") or t == T("GHOST")) then
    A.statUp(b, defender, "speed", 1)
  elseif theirs == "WEAK_ARMOR" and category(ctx.def) == "physical" then
    A.run(b, function()
      A.banner(b, defender)
      if wouldChange(b, defender, "defense", -1) then b:changeStage(defender, "defense", -1) end
      if wouldChange(b, defender, "speed", 2) then b:changeStage(defender, "speed", 2) end
    end)
  elseif theirs == "BERSERK" and ctx.hpBefore then
    local half = math.floor(maxHp(defender) / 2)
    if ctx.hpBefore > half and (defender.hp or 0) <= half and not A.sheerForce(b, attacker, ctx.def) then
      A.statUp(b, defender, "specialAttack", 1)
    end
  end
end

-- SapHealth with Liquid Ooze: the user loses what it would have drained.
function A.ooze(b, ctx)
  local attacker, defender = ctx.attacker, ctx.defender
  if (ctx.dealt or 0) <= 0 or not alive(attacker) then return end
  local amount = ctx.dealt
  if ctx.moveId == "DRAINING_KISS" then amount = amount + math.floor(amount / 2) end
  amount = Moves.hooks.absorb(b, attacker, amount)
  A.run(b, function()
    A.banner(b, defender)
    attacker.hp = math.max(0, (attacker.hp or 0) - amount)
    b:emit({ kind = "damage", side = b:sideOf(attacker), amount = amount, hp = attacker.hp, anim = false })
    say(b, "SuckedUpOozeText", attacker, defender)
  end)
end

-- --------------------------------------------------------------- patches
local function ppOf(mon, id)
  for _, m in ipairs(mon.moves or {}) do if m.id == id then return m, m.pp end end
  return nil, nil
end

-- What changes in the record a move that is not blocked runs with, or nil.
local function moveFields(b, ctx, Effects)
  local attacker, defender, effect = ctx.attacker, ctx.defender, ctx.def.effect
  local mine = A.get(b, attacker)
  -- BattleCommand_recoil: Rock Head and Magic Guard (not Struggle's).
  if effect == "EFFECT_RECOIL_HIT" and ctx.moveId ~= "STRUGGLE" and (mine == "ROCK_HEAD" or mine == "MAGIC_GUARD") then
    return { effect = "EFFECT_NORMAL_HIT" }
  end
  if Effects.DRAIN[effect] and effect ~= "EFFECT_DREAM_EATER" and A.against(b, attacker, defender) == "LIQUID_OOZE" then
    ctx.ooze = true
    return { effect = "EFFECT_NORMAL_HIT" }
  end
  -- BattleCommand_falseswipe: a Substitute gets the whole hit.
  if effect == "EFFECT_FALSE_SWIPE" and defender and mine ~= "INFILTRATOR"
      and (b:volatile(defender).substitute or 0) > 0 then
    return { effect = "EFFECT_NORMAL_HIT" }
  end
  return A.ext.before and A.ext.before(b, ctx)
end

-- The move rows: a blocked move, the use of a move, and Sturdy.
function A.patchMoves(Battle, Effects)
  -- The record a blocked move runs as: no accuracy, no Protect.
  Effects.NO_CHECKHIT.EFFECT_ABILITY_BLOCKED = true

  local moveDef = Patch.original(Battle, "moveDef")
  Patch.wrap(Battle, "moveDef", function(self, id)
    local def = moveDef(self, id)
    local o = st.override
    if o and def and id == o.moveId and o.battle == self then
      if not o.def then
        local copy = {}
        for k, v in pairs(def) do copy[k] = v end
        for k, v in pairs(o.fields) do copy[k] = v end
        copy.cartEffect = def.effect
        o.def = copy
      end
      return o.def
    end
    return def
  end)

  local useMove = Patch.original(Battle, "useMove")
  Patch.wrap(Battle, "useMove", function(self, attacker, defender, moveId)
    local def = moveDef(self, moveId)
    if not def or not alive(attacker) then return useMove(self, attacker, defender, moveId) end
    local ctx = { battle = self, attacker = attacker, defender = defender, def = def, moveId = moveId, dealt = 0 }
    local fields
    local block = A.blocks(self, attacker, defender, def, moveId)
    if block then
      block.moveId = moveId
      ctx.block = block
      fields = { effect = "EFFECT_ABILITY_BLOCKED" }
    else
      fields = moveFields(self, ctx, Effects)
    end
    local outer = st.override
    st.override = fields and { moveId = moveId, fields = fields, battle = self } or nil
    ctx.def = fields and self:moveDef(moveId) or def
    local entry = ppOf(attacker, moveId)
    local pp = entry and entry.pp
    local pressure = alive(defender) and defender ~= attacker and A.get(self, defender) == "PRESSURE"
    st.stack[#st.stack + 1] = ctx
    local undo = A.ext.enter and A.ext.enter(self, ctx)
    local ok, err = pcall(useMove, self, attacker, defender, moveId)
    if undo then undo() end
    st.stack[#st.stack] = nil
    st.override = outer
    if not ok then error(err, 0) end
    -- BattleConsumePP twice under Pressure.
    if pressure and entry and pp and (entry.pp or 0) < pp and entry.pp > 0 then entry.pp = entry.pp - 1 end
    if ctx.ooze then A.ooze(self, ctx) end
    if A.ext.hit then A.ext.hit(self, ctx) end
    A.afterHit(self, ctx)
    if A.ext.after then A.ext.after(self, ctx) end
    A.healStatus(self, self.player)
    A.healStatus(self, self.enemy)
  end)

  Battle.MOVE_EFFECTS = Battle.MOVE_EFFECTS or {}

  -- Sturdy (BattleCommand_applydamage): from full HP the hit leaves 1;
  -- Endure and the Focus Band are asked first.
  local dealDamage = Patch.original(Battle, "dealDamage")
  Patch.wrap(Battle, "dealDamage", function(self, attacker, defender, damage, opts)
    opts = opts or {}
    local ctx = st.stack[#st.stack]
    local state = self:volatile(defender)
    local sturdy = false
    if opts.move and attacker ~= defender and alive(defender) and (damage or 0) >= defender.hp
        and defender.hp >= maxHp(defender) and not state.endure and (state.substitute or 0) <= 0
        and self:heldEffect(defender, "endure") ~= "HELD_FOCUS_BAND"
        and A.against(self, attacker, defender) == "STURDY" then
      damage = defender.hp - 1
      sturdy = true
    end
    local before, subHit = defender.hp, (state.substitute or 0) > 0
    local dealt = dealDamage(self, attacker, defender, damage, opts)
    if sturdy then
      A.run(self, function()
        A.banner(self, defender)
        say(self, "EnduredText", attacker, defender)
      end)
    end
    if ctx and opts.move and ctx.attacker == attacker and ctx.defender == defender then
      ctx.dealt = ctx.dealt + (tonumber(dealt) or 0)
      ctx.subHit = subHit
      if opts.critical then ctx.crit = true end
      if ctx.hpBefore == nil then ctx.hpBefore = before end
    end
    return dealt
  end)
end

-- The stat and status rows.
function A.patchStats(Battle)
  -- FarChangeStat: Contrary turns it round; a drop the foe causes meets
  -- Clear Body and the guards, and Defiant and Competitive answer it.
  local changeStage = Patch.original(Battle, "changeStage")
  Patch.wrap(Battle, "changeStage", function(self, target, stat, n)
    if st.noContrary then
      st.noContrary = false
    elseif A.get(self, target) == "CONTRARY" then
      n = -n
    end
    return changeStage(self, target, stat, n)
  end)
  local againstMist = Patch.original(Battle, "changeStageAgainstMist")
  Patch.wrap(Battle, "changeStageAgainstMist", function(self, attacker, target, stat, n)
    if not attacker or attacker == target then return againstMist(self, attacker, target, stat, n) end
    local theirs = A.against(self, attacker, target)
    if theirs == "CONTRARY" then n = -n end
    local state = self:volatile(target)
    if n < 0 and not state.mist and not self:statDropBlocked(target) then
      local guard = A.STAT_GUARD[theirs]
      if guard == true or guard == stat then
        A.run(self, function()
          A.banner(self, target)
          doesntAffect(self, target)
        end)
        return false
      end
    end
    st.noContrary = true
    local ok, changed = pcall(againstMist, self, attacker, target, stat, n)
    st.noContrary = false
    if not ok then error(changed, 0) end
    if changed and n < 0 and alive(target) then
      local mine = A.get(self, target)
      if mine == "DEFIANT" then A.statUp(self, target, "attack", 2)
      elseif mine == "COMPETITIVE" then A.statUp(self, target, "specialAttack", 2) end
    end
    return changed
  end)

  -- CanStatusTarget's abilities, then PostStatusWithSynchronize.
  local applyStatus = Patch.original(Battle, "applyStatus")
  Patch.wrap(Battle, "applyStatus", function(self, mon, status, source, opts)
    opts = opts or {}
    if status ~= "confuse" and alive(mon) and not mon.status then
      local hostile = source and source ~= mon
      local guarded = hostile and (self:safeguarded(mon) or (self:volatile(mon).substitute or 0) > 0)
      local typed = opts.moveType and self:statusRefusedByType(mon, opts.moveType, status)
      local a = not guarded and not typed and A.statusImmune(self, mon, status, source)
      if a then
        if opts.primary then
          self:markMissed()
          A.run(self, function()
            A.banner(self, mon)
            doesntAffect(self, mon)
          end)
        end
        return false
      end
    end
    local landed = applyStatus(self, mon, status, source, opts)
    if landed and status ~= "confuse" then
      A.synchronize(self, mon, status, source)
      A.healStatus(self, mon)
    end
    return landed
  end)
end

-- Confusion, effect chances, Thief, Skill Link and the entry abilities.
function A.patchEffects(Battle, Effects)
  -- BattleCommand_confuse / confusetarget: Own Tempo.
  local applyConfusion = Patch.original(Battle, "applyConfusion")
  Patch.wrap(Battle, "applyConfusion", function(self, mon, turns, source)
    if source and source ~= mon and alive(mon) and A.against(self, source, mon) == "OWN_TEMPO" then
      local ctx = Moves.state.stack[#Moves.state.stack]
      if ctx and ctx.attacker == source and isStatus(ctx.def) then
        self:markMissed()
        A.run(self, function()
          A.banner(self, mon)
          doesntAffect(self, mon)
        end)
      end
      return false
    end
    return applyConfusion(self, mon, turns, source)
  end)

  -- BattleCommand_effectchance: Shield Dust (not on the user's own
  -- boosts), Sheer Force (no secondary at all), Serene Grace (twice the
  -- chance).
  local effectChanceFailed = Patch.original(Battle, "effectChanceFailed")
  Patch.wrap(Battle, "effectChanceFailed", function(self, def, defender)
    local ctx = st.stack[#st.stack]
    local attacker = ctx and ctx.attacker
    if attacker then
      local onHit = Effects.STAT_CHANGES_ON_HIT[def.effect]
      local selfEffect = onHit and onHit[3] == "self"
      if A.sheerForce(self, attacker, def) then return true end
      if not selfEffect and attacker ~= defender and A.against(self, attacker, defender) == "SHIELD_DUST" then
        return true
      end
      if A.get(self, attacker) == "SERENE_GRACE" then
        if (self:volatile(defender).substitute or 0) > 0 and not selfEffect then return true end
        local chance = math.min(256, (def.effectChanceRaw or 0) * 2)
        return self:roller()(256) >= chance
      end
    end
    return effectChanceFailed(self, def, defender)
  end)

  -- Thief: Sticky Hold (CheckStickyHold).
  local thief = Patch.original(Battle, "thief")
  Patch.wrap(Battle, "thief", function(self, attacker, defender, def)
    if Moves.hooks.keepsItem(self, attacker, defender) then return end
    return thief(self, attacker, defender, def)
  end)

  -- Skill Link: five hits.
  local hitCount = Patch.original(Effects, "hitCount")
  Patch.wrap(Effects, "hitCount", function(effect, random)
    local ctx = st.stack[#st.stack]
    if effect == "EFFECT_MULTI_HIT" and ctx and ctx.battle and A.get(ctx.battle, ctx.attacker) == "SKILL_LINK" then
      return 5
    end
    return hitCount(effect, random)
  end)

  -- Triple Axel (Moves.TRIPLE_HIT_ACCURACY): each kick after the first rolls
  -- its own accuracy.  The engine draws Triple Kick's count with the next
  -- rand(self.random, 3) after this call, so that one draw is answered with
  -- the kicks that landed.
  local tripleCount = Patch.original(Effects, "hitCount")
  Patch.wrap(Effects, "hitCount", function(effect, random)
    local ctx = st.stack[#st.stack]
    local b = ctx and ctx.battle
    if effect == "EFFECT_TRIPLE_KICK" and b and Moves.TRIPLE_HIT_ACCURACY[ctx.moveId] then
      local def = ctx.def or b:moveDef(ctx.moveId)
      local sure = A.get(b, ctx.attacker) == "SKILL_LINK"
      local hits = 1
      while hits < 3 and (sure or b:accuracyRoll(def, ctx.attacker, ctx.defender)) do hits = hits + 1 end
      local old = b.random
      b.random = function() b.random = old return hits - 1 end
    end
    return tripleCount(effect, random)
  end)

  -- The entry abilities after a switch, once the hazards have hit
  -- (SendInUserPkmn, SpikesDamage, RunEntryAbilities).
  local spikesDamage = Patch.original(Battle, "spikesDamage")
  Patch.wrap(Battle, "spikesDamage", function(self, mon)
    local r = spikesDamage(self, mon)
    if (mon == self.player or mon == self.enemy) and self.cartStarted then A.entrySwitched(self, mon) end
    return r
  end)
end

function A.patch(Battle, Effects)
  A.patchMoves(Battle, Effects)
  A.patchStats(Battle)
  A.patchEffects(Battle, Effects)
end

-- Moves.lua's questions.
local function movesHooks()
  local hooks = Moves.hooks
  hooks.moveWeather = function(b, user, announce)
    local weather, solar = A.moveWeather(b, user)
    if solar and announce then A.run(b, function() A.banner(b, user) end) end
    return weather
  end
  -- BattleCommand_recoil for Flare Blitz.
  hooks.noRecoil = function(b, mon)
    local a = A.get(b, mon)
    return a == "ROCK_HEAD" or a == "MAGIC_GUARD"
  end
  -- Sticky Hold (Knock Off, Trick, Thief, Bug Bite) and Suction Cups (Roar,
  -- Whirlwind), each with its banner.
  hooks.keepsItem = function(b, attacker, defender, how)
    if not alive(defender) or A.against(b, attacker, defender) ~= "STICKY_HOLD" then return false end
    if how == "trick" then b:markMissed() end
    A.run(b, function()
      A.banner(b, defender)
      if how == "trick" then doesntAffect(b, defender) else say(b, "ItemCantBeStolenText", attacker, defender) end
    end)
    return true
  end
  hooks.anchored = function(b, attacker, defender)
    if A.against(b, attacker, defender) ~= "SUCTION_CUPS" then return false end
    b:markMissed()
    A.run(b, function()
      A.banner(b, defender)
      say(b, "UnaffectedText", attacker, defender)
    end)
    return true
  end
  -- BattleCommand_skillswap.
  hooks.skillSwap = function(b, attacker, defender)
    local v = b:volatile(defender)
    local mine, theirs = A.raw(b, attacker) or "NO_ABILITY", A.raw(b, defender) or "NO_ABILITY"
    if v.vanished or A.SWAP_EXCEPT[mine] or A.SWAP_EXCEPT[theirs] then
      b:markMissed()
      say(b, "ButItFailedText", attacker, defender)
      return
    end
    -- DisplayAbilitySwap: both abilities first, then the line.
    A.run(b, function()
      A.banner(b, attacker)
      A.banner(b, defender)
      say(b, "SwappedAbilitiesText", attacker, defender)
    end)
    A.setAbility(b, attacker, theirs)
    A.setAbility(b, defender, mine)
    A.show(attacker, theirs)
    A.show(defender, mine)
    for _, mon in ipairs({ attacker, defender }) do
      local own = b:volatile(mon)
      own.flashFire, own.cartUnburden, own.cartCudChew = nil, nil, nil
    end
    A.entry(b, attacker, { skillSwap = true })
    A.entry(b, defender, { skillSwap = true })
  end
  -- Polished's checkpowder: the matchup decides only Thunder Wave, Toxic
  -- (not with Corrosion) and the powders (and Grass types and Overcoat
  -- ignore the powders).
  hooks.statusMatchup = function(b, mon, moveId, source)
    if moveId == "THUNDER_WAVE" then return "matchup" end
    if moveId == "TOXIC" or moveId == "POISONPOWDER" then
      if source and A.get(b, source) == "CORROSION" then return "none" end
    end
    if moveId == "TOXIC" then return "matchup" end
    if A.POWDER_MOVES[moveId] then
      if hasType(b, mon, T("GRASS")) then return "immune" end
      return "matchup"
    end
    return "none"
  end
end

-- CheckPowerHerb's solarization: a Solar Beam charges and hits in one turn
-- under Mega Sol, with its banner and line.
function A.chargeRequired(nextFn, c)
  local b, def = c.battle, c.move
  if b and def and def.effect == "EFFECT_SOLARBEAM" then
    local _, solar = A.moveWeather(b, c.user)
    if solar then
      A.run(b, function()
        A.banner(b, c.user)
        say(b, "BattleText_MegaSolCharged", c.user, c.target)
      end)
      return false
    end
  end
  return nextFn(c)
end

-- --------------------------------------------------------------- the boot
function A.register(mod, Log)
  local registry = mod.content.move_effects
  local ok, err = pcall(registry.register, registry, "EFFECT_ABILITY_BLOCKED", {
    kind = "primary", accuracyChecked = true,
    run = function(b, attacker, defender)
      local ctx = st.stack[#st.stack]
      local block = ctx and ctx.block
      if block then A.nullify(b, attacker, defender, block) else b:markMissed() end
    end,
  })
  if not ok and Log then Log.say("abilities: EFFECT_ABILITY_BLOCKED refused: %s", tostring(err)) end
end

local function isEngineBattle(b) return type(b) == "table" and b.stages ~= nil and b.takeEvents ~= nil end

function A.apply(mod, cache, Log)
  local constants = cache:data("constants") or {}
  local names = cache:data("names") or {}
  local order, display = constants.abilityOrder or {}, names.abilities or {}
  for i, id in ipairs(order) do
    local name = display[i - 1]
    if type(name) == "string" then st.names[id] = name end
  end
  movesHooks()
  A.patch(require("src.battle.gen2.Battle"), require("src.battle.gen2.Effects"))

  mod.hooks:wrap("battle.charge_required", A.chargeRequired, HookOrder.of("battle.charge_required", "Abilities"))
  -- The opening entry abilities, faster first.  The engine's battle.started
  -- comes from Battle.new, before the screen has queued the send-outs; the
  -- screen's own one (its BattleState as `battle`) comes after them, and
  -- the lines Battle.new left queued are moved behind the send-outs there
  -- (without it they would wait for the first turn).
  mod.events:on("battle.started", function(p)
    local b = p.battle
    if isEngineBattle(b) then

      b.cartStarted = true
      -- AutomaticBattleWeather comes first (the rain of an overcast map,
      -- Overcast.lua), then the entry abilities.
      if A.automaticWeather then A.automaticWeather(b) end
      A.entryBoth(b)
    elseif type(b) == "table" and isEngineBattle(b.battle) and b.pushAll then
      local queued = b.battle:takeEvents()
      if #queued > 0 then b:pushAll(queued) end
    end
  end)
  mod.events:on("battle.battler_switched", function(p)
    local b = p.battle
    if not isEngineBattle(b) then return end

    if p.previous and p.previous ~= p.battler and alive(p.previous) then
      A.gasLeft(b, p.previous, opponent(b, p.battler))
    end
  end)
  mod.events:on("battle.fainted", function(p)
    local b = p.battle
    if not isEngineBattle(b) or not p.battler then return end
    A.gasLeft(b, p.battler, opponent(b, p.battler))
  end)
  if Log then Log.say("abilities: %d names; part 1 (switch-in, immunities, damage, accuracy, criticals, statuses) on",
    #order) end
end

return A
