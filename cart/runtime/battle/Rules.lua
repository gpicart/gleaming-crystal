-- Polished's battle rules in the engine.
--
-- Damage.lua has the numbers; this module puts them where the engine asks.
-- Mechanisms, most official first (docs/dev/cart-seams.md lists the
-- patches):
--
--   battle.damage, battle.crit, battle.accuracy           (hooks)
--   statuses: sleep, paralyze, burn, toxic                 (registry patch)
--   battle.damage_dealt                                    (event: a Fire hit thaws)
--   Battle.canAct, Battle.effectiveSpeed,
--   Battle.statusRefusedByType, Battle.confusionSelfHit,
--   Battle.tickDefrost, Battle.useBattleItem,
--   Effects.recoilDamage, Mon.wildItem, Prize.payDay       (patches)
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local BASE = MODULE:match("^(.-)[^%.]+$")
local Damage = require(BASE .. "Damage")
local Identity = require(BASE .. "Identity")
local Moves = require(BASE .. "Moves")
local Abilities = require(BASE .. "Abilities")
local Abilities2 = require(BASE .. "Abilities2")
local HeldItems = require(BASE .. "HeldItems")
local StatusAnims = require(BASE .. "StatusAnims")

local Rules = {}

Rules.state = { categories = {}, neverMiss = {}, wild = {}, lastHit = nil, stats = { damage = 0, vanilla = 0 } }

local function abilityOf(mon) return Identity.abilityOf(mon) end
local function opponent(battle, mon) return mon == battle.player and battle.enemy or battle.player end
local function stages(battle, mon) return battle.stages[battle:sideOf(mon)] or {} end
local function text(battle, label, mon, value) return battle:romText(label, mon, mon, value) end
local function byte(battle) return battle:roller()(256) end

-- Effects the formula leaves to the engine: Present (not in Polished; a
-- Crystal move left in the engine).  Reversal is Polished's formula with the
-- table's power and no damage roll (constantdamage's .reversal arm runs
-- damagestats and damagecalc; the engine hands the power and noVariation).
Rules.VANILLA_EFFECTS = { EFFECT_PRESENT = true }

-- The moves that thaw their user on the way in (CheckTurn).
Rules.THAW_MOVES = { SACRED_FIRE = true, SCALD = true, FLARE_BLITZ = true }

-- BattleCommand_recoil: these take a third, the rest a quarter.  Wave
-- Crash is the cart's (NewMoves.lua), a third as in the newer games;
-- Brave Bird a third too, as in the newer games (Polished: a quarter).
-- Moves that hit with the target's Attack and Attack stage in place of the
-- user's (Foul Play, NewMoves.lua).  The user's burn, abilities and items
-- still count.
Rules.FOE_ATTACK = { FOUL_PLAY = true }
Rules.THIRD_RECOIL = { DOUBLE_EDGE = true, FLARE_BLITZ = true, WAVE_CRASH = true, BRAVE_BIRD = true }

-- CanStatusTarget's type immunities (CanBurnTarget .. CanFreezeTarget).
Rules.STATUS_IMMUNE = {
  burn = { FIRE = true }, paralyze = { ELECTRIC = true },
  poison = { POISON = true, STEEL = true }, toxic = { POISON = true, STEEL = true },
  freeze = { ICE = true },
}

-- XItemEffect's parameter: the stat and +2 (x_stats.asm in the cache).
Rules.X_ITEMS = {
  X_ATTACK = "attack", X_DEFEND = "defense", X_SPEED = "speed",
  X_SPECIAL = "specialAttack", X_SP_DEF = "specialDefense", X_ACCURACY = "accuracy",
}

-- The type a HELD_TYPE_BOOST parameter names, as the engine spells it.
function Rules.boostType(param)
  local Stats = require(BASE .. "Stats")
  local name = Stats.TYPES[param or -1]
  return name and Identity.state.typeId(name)
end

-- damagestats: the defence the move reads and its x1.5 boosts (Hail on
-- Ice, Sandstorm on Rock, Metal Powder on a true Ditto), the attack.
local function damageStats(battle, user, target, physical, weather, types)
  local us, them = user.stats or {}, target.stats or {}
  local function hasType(t) for _, x in ipairs(types) do if x == t then return true end end return false end
  local boosts = 0
  local defense
  if physical then
    defense = them.defense
    if weather == "hail" and hasType("ICE") then boosts = boosts + 1 end
    local trueSpecies = (battle:volatile(target).preTransform or target).species
    if trueSpecies == "DITTO" and battle:heldEffect(target, "damage") == "HELD_METAL_POWDER" then
      boosts = boosts + 1
    end
  else
    defense = them.specialDefense
    if weather == "sandstorm" and hasType("ROCK") then boosts = boosts + 1 end
  end
  return us, defense, boosts
end

-- Thick Club and Light Ball double the attack, on their own species.
local function attackDoubled(user, physical)
  local item = user.item
  if not Damage.validItem(item, user.species) then return false end
  if physical then return item == "THICK_CLUB" or item == "LIGHT_BALL" end
  return item == "LIGHT_BALL"
end

-- The doubling commands after the roll, and Body Slam on a minimized
-- target.
local function finalMultiplier(battle, target, def, moveId, opts)
  local final = (opts.finalMultiplier or 1) * (opts.damageMultiplier or 1) * (opts.rageMultiplier or 1)
  if moveId == "BODY_SLAM" and def.effect ~= "EFFECT_STOMP" and battle:volatile(target).minimized then
    final = final * 2
  end
  return final
end

-- .check_burn: a burn halves a physical hit, but not with Guts, nor
-- Facade's (Polished 3.3.0's fix, the official rule since Gen 6).
function Rules.burnHalves(user, moveId, guts)
  return user.status == "burn" and not guts and moveId ~= "FACADE"
end

-- battle.damage's body.
function Rules.damage(c)
  local battle, user, target, def = c.battle, c.user, c.target, c.move or {}
  local opts = c.opts or {}
  local moveId = c.moveId or def.id
  local category = Rules.state.categories[moveId]
  if not category or Rules.VANILLA_EFFECTS[def.effect] or not battle then return nil end
  local physical = category == "physical"
  -- Psystrike reads the Defense (and its stage, screen and boosts).
  local hitsDefense = physical or def.effect == "EFFECT_PSYSTRIKE"
  local mine, theirs = stages(battle, user), stages(battle, target)
  local types = battle:battlerTypes(target)
  local weather = Abilities.weather(battle)
  local us, defense, boosts = damageStats(battle, user, target, hitsDefense, weather, types)
  -- GetOpponentActiveScreens: a critical goes through (Infiltrator and
  -- Brick Break are PR 3 and 4).
  local screen = not opts.critical and battle:screenActive(target, hitsDefense)
  local final = finalMultiplier(battle, target, def, moveId, opts)
  -- PR 3: Gyro Ball and Low Kick's power, conditionalboost, Knock Off.
  local extra = Moves.damageMods(battle, user, target, def, moveId)
  local power = extra.power or opts.power or def.power
  -- PR 4: the abilities (ApplyDamageAbilities and its second pass).
  local ab = Abilities.damage(battle, user, target, def, moveId, power, function(moveType, matchups)
    return Damage.matchupByte(moveType, types, matchups or opts.matchups)
  end)
  local moveType = ab.moveType or def.type
  -- PR 6a: the items (after the AteAbilities have set the move's type).
  local items = HeldItems.damage(battle, user, target, def, moveId, moveType, Rules.boostType)
  local foul = Rules.FOE_ATTACK[moveId]
  local attack = physical and us.attack or us.specialAttack
  local attackStage = physical and mine.attack or mine.specialAttack
  if foul then attack, attackStage = (target.stats or {}).attack or attack, theirs.attack end
  local damage, info = Damage.calc({
    level = user.level or 1, power = power, category = category,
    attack = attack, defense = defense,
    attackStage = attackStage,
    defenseStage = hitsDefense and theirs.defense or theirs.specialDefense,
    ignoreAttackStage = ab.ignoreAttackStage, ignoreDefenseStage = ab.ignoreDefenseStage,
    critical = opts.critical, burned = Rules.burnHalves(user, moveId, ab.guts),
    sniper = ab.sniper, defenseBoosts = boosts + items.boosts, screen = screen,
    attackDoubled = not foul and attackDoubled(user, physical),
    mods = ab.mods, afterBurn = ab.afterBurn, afterMatchup = ab.afterMatchup, adaptability = ab.adaptability,
    itemMods = items.itemMods, expertBelt = items.expertBelt,
    moveType = moveType, attackerTypes = battle:battlerTypes(user),
    defenderTypes = types, matchups = ab.matchups or opts.matchups, skipStab = opts.skipStab,
    weather = weather, random = battle:roller(), noVariation = opts.noVariation,
    afterStab = extra.afterStab, afterVariation = extra.afterVariation, finalMultiplier = final,
  })
  Rules.state.stats.damage = Rules.state.stats.damage + 1
  return damage, info
end

-- battle.crit's body.
function Rules.critical(c)
  local battle, attacker = c.battle, c.attacker
  if not battle or not attacker then return nil end
  local defender = opponent(battle, attacker)
  local effect = battle:heldEffect(attacker, "damage")
  local level = Damage.criticalLevel({
    speciesItem = (attacker.item == "LEEK" or attacker.item == "LUCKY_PUNCH")
      and Damage.validItem(attacker.item, attacker.species),
    focusEnergy = battle:volatile(attacker).focusEnergy,
    highCritical = Damage.HIGH_CRITICAL[c.moveId],
    criticalUpItem = effect == "HELD_CRITICAL_UP",
    superLuck = Abilities.get(battle, attacker) == "SUPER_LUCK",
  })
  local armor = Abilities.against(battle, attacker, defender)
  return Damage.rollCritical(level, battle:roller(), armor == "BATTLE_ARMOR" or armor == "SHELL_ARMOR")
end

-- battle.accuracy's body.  nil hands the roll back to the engine.
function Rules.accuracy(c)
  local battle, def, user, target = c.battle, c.move or {}, c.user, c.target
  if not battle or not user or not target or def.effect == "EFFECT_OHKO" then return nil end
  local id = def.id or c.moveId
  local function isType(mon, t)
    for _, x in ipairs(battle:battlerTypes(mon)) do if x == t then return true end end
    return false
  end
  -- .PoisonTypeUsingToxic, .NoGuardCheck
  if id == "TOXIC" and isType(user, "POISON") then return true end
  if Abilities.noGuard(battle, user, target) then return true end
  -- .WeatherAccCheck: Thunder and Hurricane in the rain, Blizzard in hail.
  -- Sun does nothing to Thunder: thunderaccuracy runs after checkhit.
  local weather = Abilities.weather(battle)
  if weather == "rain" and (id == "THUNDER" or id == "HURRICANE") then return true end
  if weather == "hail" and id == "BLIZZARD" then return true end
  -- .AntiMinimize
  if (id == "BODY_SLAM" or id == "STOMP") and battle:volatile(target).minimized then return true end
  -- Perfect accuracy
  if Rules.state.neverMiss[id] or def.effect == "EFFECT_ALWAYS_HIT" or def.effect == "EFFECT_ROAR"
      or def.effect == "EFFECT_FORCE_SWITCH" or def.effect == "EFFECT_COUNTER" or def.effect == "EFFECT_COUNTER_BY_CATEGORY" or id == "STRUGGLE" then
    return true
  end
  -- PR 4: the abilities (Unaware, Keen Eye, Wonder Skin, then
  -- ApplyAccuracyAbilities), before the items.
  local ab = Abilities.accuracy(battle, user, target, def)
  local mods = ab.mods
  local effect, param = battle:heldEffect(user, "accuracy")
  if effect == "HELD_ACCURACY_BOOST"
      or (effect == "HELD_ZOOM_LENS" and battle.firstMover and battle.firstMover ~= battle:sideOf(user)) then
    local n, d = Damage.nibbles(param)
    if d > 0 then mods[#mods + 1] = { n, d } end
  end
  effect, param = battle:heldEffect(target, "accuracy")
  if effect == "HELD_BRIGHTPOWDER" then
    local n, d = Damage.nibbles(param)
    if d > 0 then mods[#mods + 1] = { n, d } end
  end
  local hit = Damage.rollAccuracy({
    accuracy = ab.accuracy or def.accuracy or 100,
    accuracyStage = stages(battle, user).accuracy, evasionStage = stages(battle, target).evasion,
    ignoreEvasionRise = battle:volatile(target).identified or ab.ignoreEvasionRise,
    ignoreEvasion = ab.ignoreEvasion, ignoreAccuracy = ab.ignoreAccuracy,
    mods = mods, random = battle:roller(),
  })
  return hit
end

-- CheckTurn, in Polished's order: recharge, flinch, sleep (acting on the
-- turn it wakes; only Sleep Talk goes through), freeze (52/256 to thaw, and
-- the three moves that thaw their user), confusion (85/256 to hit itself),
-- attraction, a disabled move, full paralysis (64/256).  A mod's own status
-- still runs its beforeMove.
function Rules.canAct(battle, mon, moveId)
  local CrystalRules = require("src.battle.gen2.CrystalRules")
  local Battle = require("src.battle.gen2.Battle")
  local state = battle:volatile(mon)
  state.destinyBond = nil
  battle.moveRuleTurnMon = mon
  local function spent()
    CrystalRules.cancelMove(state)
    return false
  end
  if state.recharge then
    state.recharge = nil
    battle:emit({ kind = "message", text = text(battle, "MustRechargeText", mon) })
    return spent()
  end
  local ability = Abilities.get(battle, mon)
  -- Inner Focus never flinches; Steadfast gains Speed when it does.
  if state.flinched and ability == "INNER_FOCUS" then state.flinched = nil end
  if state.flinched then
    state.flinched = nil
    battle:emit({ kind = "message", text = text(battle, "FlinchedText", mon) })
    if ability == "STEADFAST" then Abilities.statUp(battle, mon, "speed", 1) end
    return spent()
  end
  if mon.status == "sleep" then
    -- Early Bird counts the sleep down twice as fast.
    if ability == "EARLY_BIRD" and (mon.statusTurns or 1) > 1 then mon.statusTurns = mon.statusTurns - 1 end
    mon.statusTurns = (mon.statusTurns or 1) - 1
    if mon.statusTurns <= 0 then
      mon.status, mon.statusTurns = nil, nil
      state.nightmare = nil
      if ability == "EARLY_BIRD" then Abilities.banner(battle, mon) end
      battle:emit({ kind = "status", side = battle:sideOf(mon), status = nil,
        text = battle:romText("WokeUpText", mon, mon) })
    else
      StatusAnims.emit(battle, mon, "ANIM_SLP")
      battle:emit({ kind = "message", text = battle:romText("FastAsleepText", mon, mon) })
      if moveId ~= "SLEEP_TALK" then return spent() end
    end
  end
  if mon.status == "freeze" then
    if Rules.THAW_MOVES[moveId] or byte(battle) < 52 then
      mon.status = nil
      battle:emit({ kind = "status", side = battle:sideOf(mon), status = nil,
        text = text(battle, "WasDefrostedText", mon) })
    else
      battle:emit({ kind = "message", text = text(battle, "FrozenSolidText", mon) })
      StatusAnims.emit(battle, mon, "ANIM_FRZ")
      return spent()
    end
  end
  if state.disabledTurns then
    state.disabledTurns = state.disabledTurns - 1
    if state.disabledTurns <= 0 then
      state.disabled, state.disabledTurns = nil, nil
      battle:emit({ kind = "message", text = text(battle, "DisabledNoMoreText", mon) })
    end
  end
  if state.confuseCount then
    state.confuseCount = state.confuseCount - 1
    if state.confuseCount <= 0 then
      state.confuseCount = nil
      battle:emit({ kind = "message", text = text(battle, "ConfusedNoMoreText", mon) })
    else
      battle:emit({ kind = "message", text = text(battle, "IsConfusedText", mon) })
      StatusAnims.emit(battle, mon, "ANIM_CONFUSED")
      if byte(battle) < 85 then
        battle:confusionSelfHit(mon, moveId)
        return spent()
      end
    end
  end
  if state.attract then
    local partner = opponent(battle, mon)
    battle:emit({ kind = "message", text = battle:romText("InLoveWithText", mon, partner) })
    StatusAnims.emit(battle, mon, "ANIM_IN_LOVE")
    if byte(battle) >= 128 then
      battle:emit({ kind = "message", text = text(battle, "InfatuationText", mon) })
      return spent()
    end
  end
  if state.disabled and state.disabled == moveId then
    battle:emit({ kind = "message", text = text(battle, "DisabledMoveText", mon, battle:moveDef(moveId).name) })
    return spent()
  end
  if mon.status == "paralyze" then
    if byte(battle) < 64 then
      battle:emit({ kind = "message", text = text(battle, "FullyParalyzedText", mon) })
      StatusAnims.emit(battle, mon, "ANIM_PAR")
      return spent()
    end
  elseif mon.status and not Rules.BUILTIN[mon.status] then
    local record = Battle.statusRecordFor(battle.data, mon.status)
    if record and record.beforeMove and not record.beforeMove(battle, mon, battle:battlerName(mon)) then
      return spent()
    end
  end
  return true
end
Rules.BUILTIN = { sleep = true, freeze = true, paralyze = true, burn = true, poison = true, toxic = true }

-- HitConfusion.
function Rules.confusionSelfHit(battle, mon)
  local st = stages(battle, mon)
  local stats = mon.stats or {}
  local damage = Damage.confusion(mon.level or 1, stats.attack or 1, stats.defense or 1, st.attack, st.defense)
  battle.moveRuleLastDamage = 0
  battle:emit({ kind = "message", text = text(battle, "HurtItselfText", mon) })
  mon.hp = math.max(0, (mon.hp or 0) - damage)
  battle:emit({ kind = "damage", side = battle:sideOf(mon), amount = damage, hp = mon.hp,
    anim = "ANIM_HIT_CONFUSION", animSide = battle:sideOf(mon) })
  return damage
end

-- GetSpeed: the stage ratio, then paralysis halves (not with Quick Feet),
-- the abilities, the items.
function Rules.speed(battle, mon)
  local speed = (mon.stats or {}).speed or 1
  local v = Damage.speed(speed, stages(battle, mon).speed, mon.status == "paralyze",
    Abilities.get(battle, mon) == "QUICK_FEET")
  -- ApplySpeedAbilities (PR 5): the weather ones, Quick Feet's x1.5.
  v = Abilities2.speed(battle, mon, v)
  -- Its items (PR 6a): Quick Powder, Iron Ball, Choice Scarf.
  v = HeldItems.speed(battle, mon, v)
  return math.max(1, math.min(65535, v))
end

-- CanStatusTarget's types; the engine's zero-matchup refusal stays for
-- paralysis and poison (Thunder Wave on a Ground type).
--
-- With a status move (PR 4, checkpowder): only Thunder Wave, Toxic and the
-- powders ask the matchup (Glare reaches a Ghost); Corrosion poisons the
-- Poison and Steel types with Poison and Toxic's own effects; Grass types
-- ignore the powders.
function Rules.statusRefused(battle, mon, moveType, status, original)
  if status == "freeze" and Abilities.weather(battle) == "sun" then return true end
  local ctx = Moves.state.stack[#Moves.state.stack]
  local def = ctx and ctx.defender == mon and ctx.def
  local primary = def and (def.power or 0) == 0
  local how = primary and Moves.hooks.statusMatchup and Moves.hooks.statusMatchup(battle, mon, def.id, ctx.attacker)
  if how == "immune" then return true end
  local immune = Rules.STATUS_IMMUNE[status]
  if immune and not ((status == "poison" or status == "toxic") and Abilities.corrodes(battle, ctx and ctx.attacker, mon)) then
    for _, t in ipairs(battle:battlerTypes(mon)) do if immune[t] then return true end end
  end
  if (status == "paralyze" or status == "poison" or status == "toxic") and moveType then
    if how == "none" then return false end
    return original(battle, mon, moveType, status)
  end
  return false
end

-- XItemEffect: +2 in its stat (X Accuracy too); at +6 it is not used.
function Rules.useBattleItem(battle, itemId, original)
  local stat = Rules.X_ITEMS[itemId]
  if not stat then return original(battle, itemId) end
  if (stages(battle, battle.player)[stat] or 0) >= 6 then return false, "no-effect" end
  local def = battle:itemDef(itemId)
  battle:emit({ kind = "message", text = battle:romLine("ItemUsedText",
    { PLAYER = battle:playerName(), STRBUF = (def and def.name) or itemId }) })
  battle:changeStage(battle.player, stat, 2)
  require("src.core.gen2.Happiness").change(battle.player, "USEDXITEM")
  return true
end

-- What a hit dealt is the HP the target lost, not the damage rolled: the
-- engine hands back the whole roll, so a Flare Blitz of 150 into a foe on
-- 10 HP took 50 back for 10 dealt.  Recoil, drain, Shell Bell and every
-- "if it dealt damage" after it now read what the target really lost, as
-- in the newer games.  A Substitute's hit is already what the doll took.
function Rules.hpLost(dealt, before, substitute)
  if type(dealt) ~= "number" or substitute then return dealt end
  return math.min(dealt, math.max(0, before or 0))
end

-- BattleCommand_recoil, off the hit the damage hook saw last.
function Rules.recoil(dealt)
  local hit = Rules.state.lastHit
  local id = hit and hit.moveId
  if id == "STRUGGLE" and hit.user then
    local maxHp = hit.user.maxHp or (hit.user.stats and hit.user.stats.hp) or 4
    return math.max(1, math.floor(maxHp / 4))
  end
  if Rules.THIRD_RECOIL[id] then return math.max(1, math.floor(dealt / 3)) end
  return math.max(1, math.floor(dealt / 4))
end

-- LoadEnemyWildmon's item: ALWAYS_ITEM_2 always the second, a legendary
-- battle the first; 50% the first, then 10% of the rest the second; 60% and
-- 50% with Super Luck or Compound Eyes leading, or the lead's Amulet Coin.
--
-- `wild` is the cache's { items = { [1] = common, [2] = rare }, alwaysItem2 }
-- for the species, kept beside the registry (whose list has no holes).
function Rules.wildItem(wild, forceItem, random, lead)
  local items = (wild and wild.items) or {}
  if wild and wild.alwaysItem2 then return items[2] end
  if forceItem then return items[1] end
  random = random or function(n) return math.random(0, n - 1) end
  local ability = lead and not lead.isEgg and abilityOf(lead)
  local lucky = ability == "SUPER_LUCK" or ability == "COMPOUND_EYES" or (lead and lead.item == "AMULET_COIN")
  if lucky then
    if random(256) < 153 then return items[1] end
    if random(256) < 127 then return items[2] end
    return nil
  end
  if random(256) < 127 then return items[1] end
  if random(256) < 25 then return items[2] end
  return nil
end

function Rules.patch(Battle, Effects, Mon, Prize)
  Patch.replace(Battle, "canAct", function(self, mon, moveId) return Rules.canAct(self, mon, moveId) end)
  Patch.replace(Battle, "confusionSelfHit", function(self, mon) return Rules.confusionSelfHit(self, mon) end)
  StatusAnims.patchBattle(Battle, Patch)
  Patch.replace(Battle, "effectiveSpeed", function(self, mon) return Rules.speed(self, mon) end)
  local refused = Battle.statusRefusedByType
  -- CrystalRules' version adds Crystal's burn and freeze rules on top of the
  -- module's; Polished's are in Rules.statusRefused, so the base answer is
  -- the zero-matchup one, rebuilt here.
  local function zeroMatchup(self, mon, moveType)
    local Gen2Damage = require("src.battle.gen2.Damage")
    return Gen2Damage.typeMultiplier(moveType, self:battlerTypes(mon), self:matchupsAgainst(mon)) == 0
  end
  Patch.replace(Battle, "statusRefusedByType", function(self, mon, moveType, status)
    return Rules.statusRefused(self, mon, moveType, status, zeroMatchup)
  end)
  Rules.state.originalRefused = refused
  -- No end-of-turn thaw in Polished: a frozen mon thaws when it tries to move.
  Patch.replace(Battle, "tickDefrost", function(self, mon) self:volatile(mon).justFrozen = nil end)
  -- Crystal's 25% for the AI's status and stat-lowering moves
  -- (`.ComputerMiss`, `CheckIfStatCanBeLowered`'s and the status commands'
  -- `BattleRandom`) is not in Polished's effect_commands.asm or stats.asm.
  Patch.replace(Battle, "aiRandomFail", function() return false end)
  local useItem = Patch.original(Battle, "useBattleItem")
  Patch.wrap(Battle, "useBattleItem", function(self, itemId) return Rules.useBattleItem(self, itemId, useItem) end)
  for id, stat in pairs(Rules.X_ITEMS) do Battle.X_ITEM_STATS[id] = stat end
  Battle.SUBSTATUS_ITEMS.X_ACCURACY = nil
  Patch.replace(Effects, "recoilDamage", function(dealt) return Rules.recoil(dealt) end)
  local dealDamage = Patch.original(Battle, "dealDamage")
  Patch.wrap(Battle, "dealDamage", function(self, attacker, defender, damage, opts, ...)
    local before = defender and defender.hp or 0
    local sub = defender and (self:volatile(defender).substitute or 0) > 0
    local dealt, a, b = dealDamage(self, attacker, defender, damage, opts, ...)
    return Rules.hpLost(dealt, before, sub), a, b
  end)
  Patch.replace(Mon, "wildItem", function(def, forceItem, random)
    local game = Identity.state.mod and Identity.state.mod.game
    local party = game and game.save and game.save.party
    return Rules.wildItem(def and Rules.state.wild[def.id], forceItem, random, party and party[1])
  end)
  -- BattleCommand_payday adds 5 x level, the engine 2 x level per use: the
  -- total is scaled at the payout.
  local payDay = Patch.original(Prize, "payDay")
  Patch.wrap(Prize, "payDay", function(save, amount, amuletCoin)
    return payDay(save, amount and math.floor(amount * 5 / 2), amuletCoin)
  end)
end

function Rules.apply(mod, cache, Log)
  local st = Rules.state
  for id, move in pairs(cache:data("moves") or {}) do
    if type(move) == "table" then
      local category = move.category and move.category:lower()
      if category == "physical" or category == "special" then st.categories[id] = category end
      if move.accuracyRaw == 255 then st.neverMiss[id] = true end
    end
  end
  local Items = require(BASE:match("^(.-)battle%.$") .. "Items")
  for id, mon in pairs(cache:data("pokemon") or {}) do
    if type(mon) == "table" and type(mon.items) == "table" and next(mon.items) then
      local items = {}
      for slot, item in pairs(mon.items) do items[slot] = Items.engineId(item) end
      st.wild[id] = { items = items, alwaysItem2 = mon.alwaysItem2 == true }
    end
  end
  Rules.patch(require("src.battle.gen2.Battle"), require("src.battle.gen2.Effects"),
    require("src.battle.gen2.Mon"), require("src.battle.gen2.Prize"))

  mod.hooks:wrap("battle.damage", function(nextFn, c)
    st.lastHit = { user = c.user, moveId = c.moveId or (c.move and c.move.id) }
    local damage, info = Rules.damage(c)
    if damage == nil then
      st.stats.vanilla = st.stats.vanilla + 1
      return nextFn(c)
    end
    return damage, info
  end, HookOrder.of("battle.damage", "Rules"))
  mod.hooks:wrap("battle.crit", function(nextFn, c)
    local critical = Rules.critical(c)
    if critical == nil then return nextFn(c) end
    return critical
  end, HookOrder.of("battle.crit", "Rules"))
  mod.hooks:wrap("battle.accuracy", function(nextFn, c)
    local hit = Rules.accuracy(c)
    if hit == nil then return nextFn(c) end
    return hit
  end, HookOrder.of("battle.accuracy", "Rules"))

  -- Statuses: sleep 1-3 turns (a counter of 2-4), burn 1/16, Toxic capped
  -- at 15/16, paralysis halves Speed.
  local statuses = mod.content.statuses
  local function patch(id, fields)
    local ok, err = pcall(statuses.patch, statuses, id, fields)
    if not ok and Log then Log.say("rules: status %s refused: %s", id, tostring(err)) end
    return ok
  end
  local patched = 0
  if patch("sleep", { onInflict = function(battle, mon)
    mon.statusTurns = battle:roller()(3) + 2
  end }) then patched = patched + 1 end
  if patch("burn", { residual = function(_, _, maxHp)
    -- No text: the engine prints the record's HurtByBurnText (v0.4.7).
    return math.max(1, math.floor(maxHp / 16))
  end }) then patched = patched + 1 end
  if patch("toxic", { residual = function(_, mon, maxHp)
    local counter = math.min(15, mon.toxicCounter or 1)
    mon.toxicCounter = counter + 1
    return math.max(1, math.floor(maxHp / 16)) * counter
  end }) then patched = patched + 1 end
  if patch("paralyze", { statPenalty = { stat = "speed", div = 2 } }) then patched = patched + 1 end

  -- PostHitEffects: a Fire-type hit thaws a frozen target.
  mod.events:on("battle.damage_dealt", function(p)
    local battle, target, move = p.battle, p.target, p.move
    if not (battle and target and move) or target.status ~= "freeze" or (target.hp or 0) <= 0 then return end
    if move.type ~= "FIRE" or (battle:volatile(target).substitute or 0) > 0 then return end
    battle:thaw(target)
  end)

  if Log then
    Log.say("rules: Polished's damage, criticals, accuracy, statuses and turn order on; %d statuses patched", patched)
  end
  return { statuses = patched }
end

return Rules
