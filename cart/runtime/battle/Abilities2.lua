-- Polished Crystal 3.3.0's abilities in battle, part 2.
--
-- Part 1 (Abilities.lua) has the core and the switch-in, immunity, damage,
-- accuracy, critical and status families.  This part has the rest of what
-- acts in battle:
--
--   contact and hit      Static, Poison Point, Flame Body, Effect Spore,
--                        Cute Charm, Perish Body, Iron Barbs, Tangling
--                        Hair, Poison Touch, Cursed Body, Aftermath,
--                        Moxie, Parental Bond
--   end of turn          Dry Skin, Solar Power, Ice Body, Rain Dish, Shed
--                        Skin, Hydration, Speed Boost, Moody, Bad Dreams,
--                        Poison Heal, Magic Guard
--   speed and priority   Swift Swim, Chlorophyll, Sand Rush, Slush Rush,
--                        Quick Feet's x1.5, Prankster
--   switching            Run Away, Shadow Tag, Arena Trap, Magnet Pull,
--                        Natural Cure, Regenerator
--   the move             Magic Bounce, Infiltrator, Levitate on the
--                        hazards, the weather's damage
--
-- Every rule is read from Polished's engine/battle/abilities.asm,
-- endturn.asm, core.asm and effect_commands.asm (tag v3.3.0); the routine
-- is named next to each.  The berry and item abilities (Harvest, Cud
-- Chew, Gluttony, Unburden, Pickpocket, Unnerve's berries) are PR 6, and
-- the field ones (Pickup and Honey Gather after a battle, Flame Body on
-- eggs, the encounter leads) are PR 5b.
--
-- Mechanisms (docs/dev/cart-seams.md lists the patches):
--
--   move_effects: EFFECT_ABILITY_CHECKED (register)
--   Abilities.ext (before, enter, hit, after, mods), Moves.hooks
--   Battle.tickWeather, Battle.tickScreens, Battle.tickStatus,
--   Battle.tickSeedAndCurse, Battle.heal, Battle.switch,
--   Battle.switchEnemy, Battle.switchLocked, Battle.tryRun,
--   Battle.tryEnemyFlee, Battle.enemyTrySwitchOrItem,
--   Battle.screenActive, Battle.safeguarded                     (patches)
local Util = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Util")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local BASE = MODULE:match("^(.-)[^%.]+$")
local A = require(BASE .. "Abilities")
local Moves = require(BASE .. "Moves")
local Identity = require(BASE .. "Identity")

local P = {}

P.state = {
  -- A bounced move is not bounced again (SUBSTATUS_IN_ABILITY).
  bouncing = false,
  -- Parental Bond's second hit (x1/4 in ApplyDamageAbilities).
  secondHit = false,
  -- Leech Seed into Liquid Ooze: the seeder's heal hurts it instead.
  oozeSeed = nil,
  stats = { contact = 0, endturn = 0, bounced = 0, escapes = 0 },
}
local st = P.state

local function set(list)
  local out = {}
  for _, v in ipairs(list) do out[v] = true end
  return out
end

-- The status effects whose script has checkpriority (data/moves/effects.asm):
-- a Prankster-boosted one fails against a Dark type.
P.PRANKSTER_CHECKED = set({
  "EFFECT_ACCURACY_DOWN", "EFFECT_ACCURACY_DOWN_2", "EFFECT_ATTACK_DOWN", "EFFECT_ATTACK_DOWN_2",
  "EFFECT_ATTRACT", "EFFECT_DEFENSE_DOWN", "EFFECT_DEFENSE_DOWN_2", "EFFECT_DESTINY_BOND",
  "EFFECT_DISABLE", "EFFECT_BURN", "EFFECT_CONFUSE", "EFFECT_FREEZE", "EFFECT_PARALYZE",
  "EFFECT_POISON", "EFFECT_SLEEP", "EFFECT_ENCORE", "EFFECT_EVASION_DOWN", "EFFECT_EVASION_DOWN_2",
  "EFFECT_FORESIGHT", "EFFECT_LEECH_SEED", "EFFECT_MEAN_LOOK", "EFFECT_PAIN_SPLIT", "EFFECT_ROAR",
  "EFFECT_SKILL_SWAP", "EFFECT_SP_ATK_DOWN", "EFFECT_SP_ATK_DOWN_2", "EFFECT_SP_DEF_DOWN",
  "EFFECT_SP_DEF_DOWN_2", "EFFECT_SPEED_DOWN", "EFFECT_SPEED_DOWN_2", "EFFECT_SWAGGER",
  "EFFECT_TOXIC", "EFFECT_TRICK",
})
-- The effects whose script has bounceback (Magic Bounce).
P.BOUNCED = set({
  "EFFECT_ACCURACY_DOWN", "EFFECT_ACCURACY_DOWN_2", "EFFECT_ATTACK_DOWN", "EFFECT_ATTACK_DOWN_2",
  "EFFECT_ATTRACT", "EFFECT_DEFENSE_DOWN", "EFFECT_DEFENSE_DOWN_2", "EFFECT_DISABLE", "EFFECT_BURN",
  "EFFECT_CONFUSE", "EFFECT_FREEZE", "EFFECT_PARALYZE", "EFFECT_POISON", "EFFECT_SLEEP",
  "EFFECT_ENCORE", "EFFECT_EVASION_DOWN", "EFFECT_EVASION_DOWN_2", "EFFECT_FORESIGHT",
  "EFFECT_LEECH_SEED", "EFFECT_MEAN_LOOK", "EFFECT_ROAR", "EFFECT_SP_ATK_DOWN", "EFFECT_SP_ATK_DOWN_2",
  "EFFECT_SP_DEF_DOWN", "EFFECT_SP_DEF_DOWN_2", "EFFECT_SPEED_DOWN", "EFFECT_SPEED_DOWN_2",
  "EFFECT_SPIKES", "EFFECT_SWAGGER", "EFFECT_TOXIC", "EFFECT_TOXIC_SPIKES",
})
-- data/moves/substitute_bypass_moves.asm (what Magic Bounce returns
-- through a Substitute).
P.SUBSTITUTE_BYPASS = set({ "ATTRACT", "DISABLE", "ENCORE", "FORESIGHT", "SPIKES", "TOXIC_SPIKES" })
-- .HandleSandstorm and .HandleHail: who the weather does not hurt.
P.WEATHER_IMMUNE = {
  sandstorm = set({ "MAGIC_GUARD", "OVERCOAT", "SAND_FORCE", "SAND_RUSH", "SAND_VEIL" }),
  hail = set({ "MAGIC_GUARD", "OVERCOAT", "SNOW_CLOAK", "ICE_BODY", "SLUSH_RUSH" }),
}
-- SpeedAbilities (WeatherSpeedAbility): x2 in their weather.
P.WEATHER_SPEED = { SWIFT_SWIM = "rain", CHLOROPHYLL = "sun", SAND_RUSH = "sandstorm", SLUSH_RUSH = "hail" }
-- Moody's stats, in Polished's order (atk, def, spe, sat, sdf).
P.MOODY_STATS = { "attack", "defense", "speed", "specialAttack", "specialDefense" }
-- What Parental Bond's second hit is not for: the multi-hit moves (their
-- own loop), the fixed-damage ones (no damagecalc to quarter), and the
-- moves that leave the user unable to hit again.
P.NO_SECOND_HIT = set({
  "EFFECT_MULTI_HIT", "EFFECT_DOUBLE_HIT", "EFFECT_POISON_MULTI_HIT", "EFFECT_TRIPLE_KICK",
  "EFFECT_STATIC_DAMAGE", "EFFECT_LEVEL_DAMAGE", "EFFECT_SUPER_FANG", "EFFECT_PSYWAVE",
  "EFFECT_COUNTER_BY_CATEGORY", "EFFECT_COUNTER", "EFFECT_MIRROR_COAT", "EFFECT_BIDE",
  "EFFECT_SELFDESTRUCT", "EFFECT_SWITCH_HIT", "EFFECT_FUTURE_SIGHT", "EFFECT_ONE_HIT_KO",
})

-- ----------------------------------------------------------------- helpers
local function T(name) return Identity.state.typeId(name) end
local function opponent(b, mon) return mon == b.player and b.enemy or b.player end
local maxHp = Util.maxHp
local alive = Util.alive
local function active(b, mon) return mon ~= nil and (mon == b.player or mon == b.enemy) end
local function stages(b, mon) return b.stages[b:sideOf(mon)] or {} end
local function say(b, label, user, target, value)
  b:emit({ kind = "message", text = b:romText(label, user, target, value) })
end
local function hasType(b, mon, t)
  for _, x in ipairs(b:battlerTypes(mon)) do if x == t then return true end end
  return false
end
local function roll(b, n) return b:roller()(n) end
local function isStatus(def) return (def.power or 0) == 0 and A.category(def) == "status" end
local function hurt(b, mon, amount)
  amount = math.min(mon.hp or 0, math.max(1, math.floor(amount)))
  mon.hp = (mon.hp or 0) - amount
  b:emit({ kind = "damage", side = b:sideOf(mon), amount = amount, hp = mon.hp, anim = false })
  return amount
end
local function sub(b, mon) return (b:volatile(mon).substitute or 0) > 0 end

-- The faster side first (SetFastestTurn), a coin flip on a tie.
local function fastestFirst(b)
  local p, e = b:effectiveSpeed(b.player), b:effectiveSpeed(b.enemy)
  if e > p or (e == p and roll(b, 2) == 1) then return { b.enemy, b.player } end
  return { b.player, b.enemy }
end

-- CheckAirborne: Flying types, Levitate (the Air Balloon is PR 6).  A mon
-- dragged out by a Mold Breaker's move does not float over the hazards.
function P.airborne(b, mon)
  return hasType(b, mon, T("FLYING")) or A.against(b, A.breaking(b, mon), mon) == "LEVITATE"
end

-- ----------------------------------------------------- speed and priority
-- ApplySpeedAbilities, after the stages and the paralysis: the weather
-- ones x2, Quick Feet x1.5 with a status, Unburden x2 once its item was
-- used up (the flag is the berries', PR 6c).
function P.speed(b, mon, v)
  local a = A.get(b, mon)
  if not a then return v end
  if a == "UNBURDEN" then return (P.unburden and P.unburden(b, mon)) and v * 2 or v end
  local weather = P.WEATHER_SPEED[a]
  if weather and A.weather(b) == weather then return v * 2 end
  if a == "QUICK_FEET" and mon.status then return math.floor(v * 3 / 2) end
  return v
end

-- GetMovePriority: Prankster is +1 for a status move.
function P.priority(b, mon, moveId, p)
  if mon and A.get(b, mon) == "PRANKSTER" then
    local def = b:moveDef(moveId)
    if def and isStatus(def) then return p + 1 end
  end
  return p
end

-- ---------------------------------------------------- the move (before)
-- checkpriority's Prankster arm and bounceback run after checkhit, so the
-- move runs as EFFECT_ABILITY_CHECKED, which rolls the accuracy first.
function P.before(b, ctx)
  if st.bouncing then return nil end
  local attacker, defender, def = ctx.attacker, ctx.defender, ctx.def
  if not alive(defender) or defender == attacker or not isStatus(def) then return nil end
  if A.get(b, attacker) == "PRANKSTER" and P.PRANKSTER_CHECKED[def.effect] and hasType(b, defender, T("DARK")) then
    ctx.prankster = true
    return { effect = "EFFECT_ABILITY_CHECKED" }
  end
  if P.BOUNCED[def.effect] and A.against(b, attacker, defender) == "MAGIC_BOUNCE"
      and not (sub(b, defender) and not P.SUBSTITUTE_BYPASS[ctx.moveId]) then
    ctx.bounce = true
    return { effect = "EFFECT_ABILITY_CHECKED" }
  end
  return nil
end

-- BattleCommand_bounceback: the holder uses the move on the user, from
-- the start of its script, with no PP.
function P.bounce(b, attacker, defender, moveId)
  st.stats.bounced = st.stats.bounced + 1
  A.run(b, function()
    A.banner(b, defender)
    local def = b:moveDef(moveId)
    say(b, "BouncedBackText", defender, attacker, (def and def.name) or moveId)
  end)
  st.bouncing = true
  b.copyDepth = (b.copyDepth or 0) + 1
  local ok, err = pcall(b.useMove, b, defender, attacker, moveId)
  b.copyDepth = b.copyDepth - 1
  st.bouncing = false
  if not ok then error(err, 0) end
end

-- CheckSubstituteOpp: Infiltrator's moves and every sound move go through
-- the Substitute, their damage too (3.3.0's fix: 3.2.3 left the damage to the
-- Substitute).
function P.enter(b, ctx)
  local attacker, defender = ctx.attacker, ctx.defender
  if not defender or defender == attacker or not sub(b, defender) then return nil end
  if A.get(b, attacker) ~= "INFILTRATOR" and not A.SOUND_MOVES[ctx.moveId] then return nil end
  local v = b:volatile(defender)
  local hp = v.substitute
  v.substitute = nil
  return function()
    if v.substitute == nil then v.substitute = hp end
  end
end

-- ---------------------------------------------------- contact and hit
-- _AfflictStatusAbility: 30%, then CanStatusTarget with Mold Breaker and
-- the Substitute ignored; silent when it cannot.  The b = 1 every caller
-- loads skips the Shield Dust check the routine has (a Polished bug: Poison
-- Touch goes through Shield Dust).
function P.afflict(b, mon, status, holder)
  if roll(b, 10) >= 3 then return false end
  if not alive(mon) or mon.status or b:safeguarded(mon) then return false end
  if b:statusRefusedByType(mon, nil, status) or A.statusImmune(b, mon, status, nil) then return false end
  st.stats.contact = st.stats.contact + 1
  return A.run(b, function()
    A.banner(b, holder)
    return b:applyStatus(mon, status, holder, {})
  end)
end

-- CuteCharmAbility: 30%, then BattleCommand_attract from the holder.
local function cuteCharm(b, attacker, holder)
  if not alive(attacker) or roll(b, 10) >= 3 then return end
  local mine, theirs = holder.gender or "unknown", attacker.gender or "unknown"
  if mine == "unknown" or theirs == "unknown" or mine == theirs then return end
  local v = b:volatile(attacker)
  if v.attract or A.get(b, attacker) == "OBLIVIOUS" then return end
  st.stats.contact = st.stats.contact + 1
  A.run(b, function()
    A.banner(b, holder)
    v.attract = true
    say(b, "FellInLoveText", holder, attacker)
  end)
end

-- PerishBodyAbility: both count down from 3 unless the attacker already is.
local function perishBody(b, attacker, holder)
  local Effects = require("src.battle.gen2.Effects")
  local theirs, mine = b:volatile(attacker), b:volatile(holder)
  if theirs.perish then return end
  theirs.perish = Effects.PERISH_TURNS
  if not mine.perish and alive(holder) then mine.perish = Effects.PERISH_TURNS end
  A.run(b, function()
    A.banner(b, holder)
    say(b, "StartPerishBodyText", holder, attacker)
  end)
end

-- IronBarbsAbility: an eighth from the attacker, not through Magic Guard;
-- the holder up or not.
local function ironBarbs(b, attacker, holder)
  if not alive(attacker) or A.get(b, attacker) == "MAGIC_GUARD" then return end
  st.stats.contact = st.stats.contact + 1
  A.run(b, function()
    A.banner(b, holder)
    hurt(b, attacker, maxHp(attacker) / 8)
    say(b, "IsHurtText", attacker, holder)
  end)
end

-- TanglingHairAbility: -1 Speed on the attacker through the stat rules;
-- STAT_SILENT: nothing is said when it cannot drop.
local function tanglingHair(b, attacker, holder)
  if not alive(attacker) or not A.canDrop(b, attacker, "speed") then return end
  st.stats.contact = st.stats.contact + 1
  A.run(b, function()
    A.banner(b, holder)
    b:changeStageAgainstMist(holder, attacker, "speed", -1)
  end)
end

-- EffectSporeAbility: poison, paralysis or sleep, a third each, then the
-- 30%.  Grass types, Overcoat and Safety Goggles (PR 6a) are immune.
P.SPORES = { [0] = "poison", "paralyze", "sleep" }
local function effectSpore(b, attacker, holder)
  if hasType(b, attacker, T("GRASS")) or A.get(b, attacker) == "OVERCOAT"
      or b:heldEffect(attacker, "check") == "HELD_SAFETY_GOGGLES" then
    return
  end
  P.afflict(b, attacker, P.SPORES[roll(b, 3)], holder)
end

local function afflicts(status)
  return function(b, attacker, holder) P.afflict(b, attacker, status, holder) end
end

-- TargetContactAbilities.
P.TARGET_CONTACT = {
  IRON_BARBS = ironBarbs, EFFECT_SPORE = effectSpore, FLAME_BODY = afflicts("burn"),
  POISON_POINT = afflicts("poison"), STATIC = afflicts("paralyze"), CUTE_CHARM = cuteCharm,
  TANGLING_HAIR = tanglingHair, PERISH_BODY = perishBody,
}

-- RunContactAbilities: the user's Poison Touch, then the target's.
function P.contact(b, attacker, defender)
  if A.get(b, attacker) == "POISON_TOUCH" then P.afflict(b, defender, "poison", attacker) end
  local react = P.TARGET_CONTACT[A.against(b, attacker, defender)]
  if react then react(b, attacker, defender) end
end

-- CursedBodyAbility: 30%, BattleCommand_disable from the holder; silent
-- when there is nothing to disable.
local function cursedBody(b, attacker, holder)
  if roll(b, 10) >= 3 or not alive(attacker) then return end
  local v = b:volatile(attacker)
  local last = v.lastMove
  if v.disabled or not last or last == "STRUGGLE" then return end
  local found = false
  for _, move in ipairs(attacker.moves or {}) do
    if move.id == last and (move.pp or 0) > 0 then found = true end
  end
  if not found then return end
  local Battle = require("src.battle.gen2.Battle")
  A.run(b, function()
    A.banner(b, holder)
    Battle.MOVE_EFFECTS.EFFECT_DISABLE(b, holder, attacker)
  end)
end

-- RunHitAbilities (BattleCommand_posthiteffects): after a hit that
-- landed and did not stop at a Substitute; the holder may have fainted.
function P.hit(b, ctx)
  local attacker, defender, def = ctx.attacker, ctx.defender, ctx.def
  if not defender or attacker == defender or (ctx.dealt or 0) <= 0 then return end
  if not active(b, attacker) or not active(b, defender) then return end
  if A.stoppedBySubstitute(b, ctx) then return end
  if A.contact(def, ctx.moveId, b, attacker) then P.contact(b, attacker, defender) end
  if A.against(b, attacker, defender) == "CURSED_BODY" then cursedBody(b, attacker, defender) end
end

-- Whether the side of `mon` has another mon that can fight
-- (CheckAnyOtherAliveOpponentMons; a wild mon has none).
local function othersAlive(b, mon)
  local party = mon == b.player and b.party or (not b.wild and b.enemyParty) or nil
  for _, m in ipairs(party or {}) do
    if m ~= mon and alive(m) and not m.isEgg then return true end
  end
  return false
end

-- RunFaintAbilities: the attacker's Moxie, the target's Aftermath.
local function faintAbilities(b, ctx)
  local attacker, defender = ctx.attacker, ctx.defender
  if alive(defender) or (ctx.hpBefore or 0) <= 0 then return end
  if alive(attacker) and A.get(b, attacker) == "MOXIE" and othersAlive(b, defender) then
    A.statUp(b, attacker, "attack", 1)
  end
  -- AftermathAbility: a contact move only, and Damp stops it.
  if A.against(b, attacker, defender) == "AFTERMATH" and alive(attacker) and A.contact(ctx.def, ctx.moveId, b, attacker)
      and A.get(b, attacker) ~= "DAMP" then
    A.run(b, function()
      A.banner(b, defender)
      hurt(b, attacker, maxHp(attacker) / 4)
      say(b, "IsHurtText", attacker, defender)
    end)
  end
end

-- Parental Bond: a single-hit damaging move hits again from checkhit, the
-- second time at a quarter.  The second hit runs the damage path only (not
-- the move's secondary effect again).
local function parentalBond(b, ctx)
  local attacker, defender, def = ctx.attacker, ctx.defender, ctx.def
  if st.bouncing or A.get(b, attacker) ~= "PARENTAL_BOND" or (ctx.dealt or 0) <= 0 then return end
  if not active(b, attacker) or not active(b, defender) or not alive(attacker) or not alive(defender) then return end
  local Effects = require("src.battle.gen2.Effects")
  if (def.power or 0) <= 1 or A.category(def) == "status" or P.NO_SECOND_HIT[def.effect] or Effects.CHARGE[def.effect] then
    return
  end
  if (b.copyDepth or 0) > 0 then return end
  if not b:accuracyRoll(def, attacker, defender) then return end
  st.secondHit = true
  local ok, err = pcall(b.hitOnce, b, attacker, defender, def, { moveId = ctx.moveId })
  st.secondHit = false
  if not ok then error(err, 0) end
end

function P.after(b, ctx)
  if not ctx.defender or ctx.attacker == ctx.defender then return end
  faintAbilities(b, ctx)
  parentalBond(b, ctx)
end

function P.mods(_b, _user, _target, _def, out)
  if st.secondHit then out.mods[#out.mods + 1] = { 1, 4 } end
end

-- ------------------------------------------------------------ end of turn
local function cure(b, mon)
  if not mon.status then return end
  A.run(b, function()
    A.banner(b, mon)
    mon.status, mon.statusTurns, mon.toxicCounter = nil, nil, nil
    b:emit({ kind = "status", side = b:sideOf(mon), status = nil, text = b:romText("BecameHealthyText", mon, mon) })
  end)
end

local function restore(b, mon, amount)
  if (mon.hp or 0) >= maxHp(mon) then return end
  A.run(b, function()
    A.banner(b, mon)
    b:heal(mon, math.max(1, math.floor(amount)))
    say(b, "RegainedHealthText", mon, mon)
  end)
end

-- RunWeatherAbilities, inside HandleWeather's .ongoing.
function P.weatherAbilities(b, mon)
  local a, w = A.get(b, mon), A.weather(b)
  if not a or not w or not alive(mon) then return end
  if a == "DRY_SKIN" and w == "rain" then
    restore(b, mon, maxHp(mon) / 8)
  elseif (a == "DRY_SKIN" or a == "SOLAR_POWER") and w == "sun" then
    A.run(b, function()
      A.banner(b, mon)
      hurt(b, mon, maxHp(mon) / 8)
      say(b, "IsHurtText", mon, mon)
    end)
  elseif (a == "ICE_BODY" and w == "hail") or (a == "RAIN_DISH" and w == "rain") then
    restore(b, mon, maxHp(mon) / 16)
  end
end

-- EndturnAbilityTableA: Shed Skin (3 in 10), Hydration (rain); then the
-- status-healing abilities.
function P.blockA(b, mon)
  if not alive(mon) then return end
  local a = A.get(b, mon)
  if a == "SHED_SKIN" and mon.status and roll(b, 10) < 3 then
    cure(b, mon)
  elseif a == "HYDRATION" and mon.status and A.weather(b) == "rain" then
    cure(b, mon)
  end
  A.healStatus(b, mon)
end

-- MoodyAbility: +2 to a stat below +6, -1 to another one above -6.
function P.moody(b, mon)
  local Effects = require("src.battle.gen2.Effects")
  local s = stages(b, mon)
  local up, down = {}, {}
  for i, stat in ipairs(P.MOODY_STATS) do
    local n = s[stat] or 0
    if n < Effects.MAX_STAGE then up[i] = true end
    if n > -Effects.MAX_STAGE then down[i] = true end
  end
  A.run(b, function()
    A.banner(b, mon)
    if next(up) then
      local i
      repeat i = roll(b, 5) + 1 until up[i]
      down[i] = nil
      b:changeStage(mon, P.MOODY_STATS[i], 2)
    end
    if next(down) then
      local i
      repeat i = roll(b, 5) + 1 until down[i]
      b:changeStage(mon, P.MOODY_STATS[i], -1)
    end
  end)
end

-- BadDreamsAbility: an eighth from a sleeping foe, not through Magic Guard.
function P.badDreams(b, mon)
  local foe = opponent(b, mon)
  if not alive(foe) or foe.status ~= "sleep" or A.get(b, foe) == "MAGIC_GUARD" then return end
  A.run(b, function()
    A.banner(b, mon)
    hurt(b, foe, maxHp(foe) / 8)
    say(b, "IsTormentedText", mon, foe)
  end)
end

-- EndturnAbilityTableB: Moody, Speed Boost (not on the turn it came in),
-- Bad Dreams;
-- then the status-healing abilities.  Cud Chew, Harvest and Pickup come
-- with the berries (PR 6c), ahead of this.
function P.blockB(b, mon)
  if not alive(mon) then return end
  local a = A.get(b, mon)
  if a == "MOODY" then
    P.moody(b, mon)
  elseif a == "SPEED_BOOST" and (b:volatile(mon).turnsTaken or 0) > 0 then
    A.statUp(b, mon, "speed", 1)
  elseif a == "BAD_DREAMS" then
    P.badDreams(b, mon)
  end
  A.healStatus(b, mon)
end

-- ------------------------------------------------------- escape and switch
-- CheckIfTrappedByAbility's .CheckTrap: the foe's ability that holds `mon`.
local function heldBy(b, mon)
  local foe = opponent(b, mon)
  if not alive(foe) or hasType(b, mon, T("GHOST")) then return nil end
  local a = A.get(b, foe)
  if a == "SHADOW_TAG" then return a end
  if a == "MAGNET_PULL" and hasType(b, mon, T("STEEL")) then return a end
  if a == "ARENA_TRAP" and not Moves.hooks.airborne(b, mon) then return a end
  return nil
end
-- Two trappers cancel out.
function P.trappedBy(b, mon)
  local a = heldBy(b, mon)
  if a and not heldBy(b, opponent(b, mon)) then return a end
  return nil
end
-- UserCanSwitch / EnemyCanFlee: Run Away and Ghost types get out of
-- everything, the trap moves and Mean Look included.
function P.free(b, mon)
  return A.get(b, mon) == "RUN_AWAY" or hasType(b, mon, T("GHOST"))
end

-- The ability of a mon on its way out (the foe's gas still counts).
local function leaving(b, mon, foe)
  local a = A.raw(b, mon)
  if a == "NO_ABILITY" then return nil end
  if a ~= "NEUTRALIZING_GAS" and alive(foe) and A.raw(b, foe) == "NEUTRALIZING_GAS" then return nil end
  return a
end

-- RunSwitchAbilities: Natural Cure and Regenerator, before the withdraw.
function P.switchOut(b, mon, foe)
  if not alive(mon) then return end
  local a = leaving(b, mon, foe)
  if a == "NATURAL_CURE" and mon.status then
    A.run(b, function()
      A.banner(b, mon)
      mon.status, mon.statusTurns, mon.toxicCounter = nil, nil, nil
      b:emit({ kind = "status", side = b:sideOf(mon), status = nil, text = b:romText("BecameHealthyText", mon, mon) })
    end)
  elseif a == "REGENERATOR" and (mon.hp or 0) < maxHp(mon) then
    A.run(b, function()
      A.banner(b, mon)
      b:heal(mon, math.max(1, math.floor(maxHp(mon) / 3)))
    end)
  end
end

-- --------------------------------------------------------------- patches
function P.patch(Battle, _Effects)
  -- HandleWeather: the weather abilities, then block A (fastest first).
  local tickWeather = Patch.original(Battle, "tickWeather")
  Patch.wrap(Battle, "tickWeather", function(self)
    local before = self.weather
    local r = tickWeather(self)
    if self.over then return r end
    local order = fastestFirst(self)
    if before and self.weather == before then
      for _, mon in ipairs(order) do P.weatherAbilities(self, mon) end
    end
    st.stats.endturn = st.stats.endturn + 1
    for _, mon in ipairs(order) do P.blockA(self, mon) end
    return r
  end)
  -- HandleEndturnBlockB comes after the screens; a mon Bad Dreams took is
  -- down before the items.
  local tickScreens = Patch.original(Battle, "tickScreens")
  Patch.wrap(Battle, "tickScreens", function(self)
    local r = tickScreens(self)
    if not self.over then
      for _, mon in ipairs(fastestFirst(self)) do P.blockB(self, mon) end
      if not self.over and not (alive(self.player) and alive(self.enemy)) then
        self:resolveFaints(not self.mirrored)
      end
    end
    return r
  end)

  -- HandlePoison and HandleBurn: Magic Guard takes nothing (the Toxic
  -- count stops too), Poison Heal heals 1/8 instead (the count goes on).
  local tickStatus = Patch.original(Battle, "tickStatus")
  Patch.wrap(Battle, "tickStatus", function(self, mon)
    local status = alive(mon) and mon.status
    if status == "poison" or status == "toxic" or status == "burn" then
      local a = A.get(self, mon)
      if a == "MAGIC_GUARD" then return end
      if a == "POISON_HEAL" and status ~= "burn" then
        if status == "toxic" then mon.toxicCounter = math.min(15, mon.toxicCounter or 1) + 1 end
        restore(self, mon, maxHp(mon) / 8)
        return
      end
    end
    return tickStatus(self, mon)
  end)
  -- HandleLeechSeed and HandleCurse: Magic Guard takes neither; Leech Seed
  -- into Liquid Ooze hurts the seeder by what it would have healed.
  local tickSeedAndCurse = Patch.original(Battle, "tickSeedAndCurse")
  Patch.wrap(Battle, "tickSeedAndCurse", function(self, mon)
    local v = self:volatile(mon)
    if alive(mon) and A.get(self, mon) == "MAGIC_GUARD" then
      local seed, curse, nightmare = v.leechSeed, v.cursed, v.nightmare
      v.leechSeed, v.cursed, v.nightmare = nil, nil, nil
      local ok, err = pcall(tickSeedAndCurse, self, mon)
      v.leechSeed, v.cursed, v.nightmare = seed, curse, nightmare
      if not ok then error(err, 0) end
      return
    end
    if v.leechSeed and alive(mon) and A.get(self, mon) == "LIQUID_OOZE" then
      st.oozeSeed = { seeder = opponent(self, mon), holder = mon }
    end
    local ok, err = pcall(tickSeedAndCurse, self, mon)
    st.oozeSeed = nil
    if not ok then error(err, 0) end
  end)
  local heal = Patch.original(Battle, "heal")
  Patch.wrap(Battle, "heal", function(self, mon, amount, opts)
    local o = st.oozeSeed
    if o and mon == o.seeder then
      st.oozeSeed = nil
      A.run(self, function()
        A.banner(self, o.holder)
        hurt(self, mon, amount)
        say(self, "SuckedUpOozeText", mon, o.holder)
      end)
      return 0
    end
    return heal(self, mon, amount, opts)
  end)

  -- RunSwitchAbilities before the withdraw.
  local switch = Patch.original(Battle, "switch")
  Patch.wrap(Battle, "switch", function(self, index)
    local mon = self.party and self.party[index]
    if mon and alive(mon) and mon ~= self.player and alive(self.player) then
      P.switchOut(self, self.player, self.enemy)
    end
    return switch(self, index)
  end)
  local switchEnemy = Patch.original(Battle, "switchEnemy")
  Patch.wrap(Battle, "switchEnemy", function(self, index)
    local mon = self.enemyParty and self.enemyParty[index]
    if mon and alive(mon) and mon ~= self.enemy and alive(self.enemy) then
      P.switchOut(self, self.enemy, self.player)
    end
    return switchEnemy(self, index)
  end)

  -- UserCanSwitch for the player.
  local switchLocked = Patch.original(Battle, "switchLocked")
  Patch.wrap(Battle, "switchLocked", function(self)
    if P.free(self, self.player) then return false end
    if P.trappedBy(self, self.player) then return true end
    return switchLocked(self)
  end)
  -- The AI's switch: an ability trap holds it like Mean Look.
  local enemyTrySwitchOrItem = Patch.original(Battle, "enemyTrySwitchOrItem")
  Patch.wrap(Battle, "enemyTrySwitchOrItem", function(self)
    if self.wild or P.free(self, self.enemy) or not P.trappedBy(self, self.enemy)
        or (Moves.hooks.switchFree and Moves.hooks.switchFree(self, self.enemy)) then
      return enemyTrySwitchOrItem(self)
    end
    local v = self:volatile(self.player)
    local was = v.trapsTarget
    v.trapsTarget = true
    local ok, r = pcall(enemyTrySwitchOrItem, self)
    v.trapsTarget = was
    if not ok then error(r, 0) end
    return r
  end)

  -- TryToRunAwayFromBattle: Run Away (with its banner) and Ghost types
  -- always get away; a trapping ability does not let the player run, and
  -- the turn is not spent.
  local tryRun = Patch.original(Battle, "tryRun")
  Patch.wrap(Battle, "tryRun", function(self, pSpd)
    if self:noEscapeBattleType() or self.trainer or not alive(self.player) then return tryRun(self, pSpd) end
    self.runRefused = nil
    local runAway = A.get(self, self.player) == "RUN_AWAY"
    if runAway or hasType(self, self.player, T("GHOST")) then
      st.stats.escapes = st.stats.escapes + 1
      if runAway then A.run(self, function() A.banner(self, self.player) end) end
      self:emit({ kind = "run", text = self:romText("BattleText_GotAwaySafely") })
      self:endBattle("run")
      return true
    end
    if P.trappedBy(self, self.player) then
      self:emit({ kind = "message", text = self:romText("BattleText_CantEscape") })
      self.runRefused = true
      return false
    end
    return tryRun(self, pSpd)
  end)
  -- EnemyCanFlee.
  local tryEnemyFlee = Patch.original(Battle, "tryEnemyFlee")
  Patch.wrap(Battle, "tryEnemyFlee", function(self)
    if not self.wild or not alive(self.enemy) then return tryEnemyFlee(self) end
    if P.free(self, self.enemy) then
      local mine, theirs = self:volatile(self.player), self:volatile(self.enemy)
      local traps, wrap = mine.trapsTarget, theirs.wrapCount
      mine.trapsTarget, theirs.wrapCount = nil, nil
      local ok, r = pcall(tryEnemyFlee, self)
      if not self.over then mine.trapsTarget, theirs.wrapCount = traps, wrap end
      if not ok then error(r, 0) end
      return r
    end
    if P.trappedBy(self, self.enemy) then return false end
    return tryEnemyFlee(self)
  end)

  -- Infiltrator through the screens and Safeguard.
  local function infiltrating(self, mon)
    local ctx = A.state.stack[#A.state.stack]
    return ctx and ctx.battle == self and ctx.attacker ~= mon and A.get(self, ctx.attacker) == "INFILTRATOR"
  end
  local screenActive = Patch.original(Battle, "screenActive")
  Patch.wrap(Battle, "screenActive", function(self, defender, physical)
    if infiltrating(self, defender) then return false end
    return screenActive(self, defender, physical)
  end)
  local safeguarded = Patch.original(Battle, "safeguarded")
  Patch.wrap(Battle, "safeguarded", function(self, mon)
    if infiltrating(self, mon) then return false end
    return safeguarded(self, mon)
  end)
end

local function hooks()
  local h = Moves.hooks
  h.airborne = P.airborne
  h.indirectImmune = function(b, mon) return A.get(b, mon) == "MAGIC_GUARD" end
  h.weatherHurts = function(b, mon, weather)
    local immune = P.WEATHER_IMMUNE[weather]
    local a = A.get(b, mon)
    return not (immune and a and immune[a])
  end
  h.weather = function(b) return A.weather(b) end
  h.priority = P.priority
  -- BattleCommand_lowkick: `srl d / rr e` on the target's weight.
  h.weight = function(b, user, target, w)
    if w and A.against(b, user, target) == "LIGHT_METAL" then return math.floor(w / 2) end
    return w
  end
  A.ext.before = P.before
  A.ext.enter = P.enter
  A.ext.hit = P.hit
  A.ext.after = P.after
  A.ext.mods = P.mods
end

-- --------------------------------------------------------------- the boot
function P.register(mod, Log)
  local registry = mod.content.move_effects
  local ok, err = pcall(registry.register, registry, "EFFECT_ABILITY_CHECKED", {
    kind = "primary",
    run = function(b, attacker, defender, def, moveId, sureHit)
      local ctx = A.state.stack[#A.state.stack]
      if not sureHit and not b:accuracyRoll(def, attacker, defender) then
        return b:failText(attacker, defender, "AttackMissedText", "AttackMissed2Text")
      end
      if ctx and ctx.prankster then return b:failText(attacker, defender, "DoesntAffectText") end
      if ctx and ctx.bounce then return P.bounce(b, attacker, defender, moveId) end
      b:markMissed()
    end,
  })
  if not ok and Log then Log.say("abilities: EFFECT_ABILITY_CHECKED refused: %s", tostring(err)) end
end

function P.apply(_mod, _cache, Log)
  hooks()
  P.patch(require("src.battle.gen2.Battle"), require("src.battle.gen2.Effects"))
  if Log then Log.say("abilities: part 2 (contact, end of turn, speed, priority, switching) on") end
end

return P
