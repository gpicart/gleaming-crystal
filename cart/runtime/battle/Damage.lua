-- Polished Crystal 3.3.0's damage, critical and accuracy rules, as pure
-- functions.  Rules.lua puts them where the engine asks.
--
-- Every rule here was read from Polished's own code (Rangi42's disassembly,
-- tag v3.3.0); the routine is named next to it.  Numbers, not bytes: the
-- tests check them by hand.
local Damage = {}

local floor, min, max = math.floor, math.min, math.max

-- CriticalHitChances: out of 24 (BattleRandomRange 24), level 3 and up
-- always.
Damage.CRITICAL_CHANCES = { [0] = 1, [1] = 3, [2] = 12 }

-- CriticalHitMoves: one critical level more.
Damage.HIGH_CRITICAL = {
  KARATE_CHOP = true, NIGHT_SLASH = true, RAZOR_LEAF = true, CRABHAMMER = true,
  SLASH = true, AEROBLAST = true, CROSS_CHOP = true, SHADOW_CLAW = true,
  STONE_EDGE = true, X_SCISSOR = true,
  -- The cart's own (NewMoves.lua).
  LEAF_BLADE = true, PSYCHO_CUT = true,
}

-- UserValidBattleItem's table: an item that only works for its species.
Damage.SPECIES_ITEMS = {
  LIGHT_BALL = { PIKACHU = true }, LEEK = { FARFETCH_D = true, SIRFETCH_D = true },
  LUCKY_PUNCH = { CHANSEY = true }, QUICK_POWDER = { DITTO = true },
  THICK_CLUB = { CUBONE = true, MAROWAK = true },
}

function Damage.validItem(item, species)
  local set = Damage.SPECIES_ITEMS[item]
  return set ~= nil and set[species] == true
end

-- MultiplyAndDivide: times num, then divided by den, floored.
local function mul(value, num, den) return floor(value * num / den) end
Damage.mul = mul

-- DoStatChangeMod for a stage of -6..6: +n is (2+n)/2, -n is 2/(2+n).
function Damage.stageRatio(stage)
  stage = max(-6, min(6, stage or 0))
  if stage >= 0 then return 2 + stage, 2 end
  return 2, 2 - stage
end

function Damage.applyStageRatio(value, stage)
  local num, den = Damage.stageRatio(stage)
  return mul(value, num, den)
end

-- BattleCommand_critical's level: the species item (Leek, Lucky Punch) sets
-- 2, Focus Energy and Dire Hit +2, a CriticalHitMoves move +1,
-- HELD_CRITICAL_UP (Scope Lens, Razor Claw) +1, Super Luck +1.
function Damage.criticalLevel(o)
  local c = 0
  if o.speciesItem then c = 2 end
  if o.focusEnergy then c = c + 2 end
  if o.highCritical then c = c + 1 end
  if o.criticalUpItem then c = c + 1 end
  if o.superLuck then c = c + 1 end
  return c
end

-- The roll: 3 and up always; otherwise BattleRandomRange(24) below the
-- chance.  Battle Armor and Shell Armor never take one.  Affection, the
-- other doubler, is an initial option off by default and not offered.
function Damage.rollCritical(level, random, blocked)
  if blocked then return false end
  if level >= 3 then return true end
  return random(24) < Damage.CRITICAL_CHANCES[level]
end

-- _CheckTypeMatchup: the matchup byte, EFFECTIVE ($10) halved or doubled by
-- each row that names the move's type and one of the defender's; a 0 row
-- is an immunity and stops the walk.
function Damage.matchupByte(moveType, defenderTypes, matchups)
  local byte = 16
  local a, b = defenderTypes and defenderTypes[1], defenderTypes and (defenderTypes[2] or defenderTypes[1])
  for _, row in ipairs(matchups or {}) do
    if row.attacker == moveType and (row.defender == a or row.defender == b) then
      local m = row.multiplier
      if m == 0 then return 0 end
      if m > 10 then byte = byte * 2 elseif m < 10 then byte = floor(byte / 2) end
    end
  end
  return byte
end

-- The engine's x10 effectiveness for a matchup byte (texts and Counter).
function Damage.effectiveness(byte)
  if byte <= 0 then return 0 end
  return max(1, floor(byte * 10 / 16))
end

-- TruncateHL_BC: both halved (never below 1) until they fit a byte.
function Damage.truncate(attack, defense)
  while attack > 255 or defense > 255 do
    defense = max(1, floor(defense / 2))
    attack = max(1, floor(attack / 2))
  end
  return attack, defense
end

-- SetDefenseBoost: x1.5, floored.
local function boost(value) return value + floor(value / 2) end

-- The whole hit: BattleCommand_damagestats, damagecalc, stab and
-- damagevariation, plus the doubling commands after it.
--
-- o.level, o.power, o.category ("physical" | "special"), o.attack and
-- o.defense (the stats the move reads, raw), o.attackStage and
-- o.defenseStage (-6..6), o.critical, o.burned (and no Guts), o.sniper,
-- o.defenseBoosts (how many x1.5: Hail, Sandstorm, Metal Powder, Eviolite),
-- o.screen, o.attackDoubled (Thick Club, Light Ball), o.ignoreAttackStage
-- and o.ignoreDefenseStage (Unaware, PR 4), o.mods ({ num, den } after the
-- stages, before the burn: the abilities, PR 4), o.afterBurn (after the
-- burn: Flash Fire), o.itemMods (after the critical: the items),
-- o.moveType, o.attackerTypes, o.defenderTypes, o.matchups, o.skipStab
-- (Struggle), o.adaptability, o.weather, o.afterMatchup ({ num, den } on
-- the matchup product, before the /16: Tinted Lens, Filter, Solid Rock),
-- o.expertBelt (x1.2 after those on a super-effective matchup),
-- o.random(n) 0..n-1, o.noVariation, o.afterStab ({ num, den } after the
-- stab command: conditionalboost), o.afterVariation (after the roll: Knock
-- Off), o.finalMultiplier.
--
-- Returns damage, info { effectiveness (x10), critical, physical, stab,
-- variation, matchup }.
function Damage.calc(o)
  local physical = o.category == "physical"
  local info = { critical = o.critical or false, physical = physical, effectiveness = 10 }
  local power = o.power or 0
  if power <= 0 then return 0, info end
  local attack, defense = Damage.stats(o)
  local v = Damage.base(o, power, attack, defense, physical)
  if not o.skipStab then
    v = Damage.stab(o, v, info)
    if v == 0 then return 0, info end
  end
  v = Damage.applyMods(v, o.afterStab, true)
  v = Damage.variation(o, v, info)
  v = Damage.applyMods(v, o.afterVariation, true)
  -- doubleflyingdamage, doubleundergrounddamage, doubleminimizedamage
  if o.finalMultiplier and o.finalMultiplier ~= 1 then v = min(65535, floor(v * o.finalMultiplier)) end
  return v, info
end

-- Each { num, den } of a list in turn; capped at 65535 after each when
-- asked (the passes after the stab command).
function Damage.applyMods(v, list, capped)
  for _, m in ipairs(list or {}) do
    v = mul(v, m[1], m[2])
    if capped then v = min(65535, v) end
  end
  return v
end

-- damagestats: the x1.5 boosts and the screen on the defence, the doubled
-- attack, both truncated to a byte.
function Damage.stats(o)
  local attack, defense = max(1, o.attack or 1), max(1, o.defense or 1)
  for _ = 1, o.defenseBoosts or 0 do defense = boost(defense) end
  if o.screen then defense = defense * 2 end
  if o.attackDoubled then attack = attack * 2 end
  return Damage.truncate(attack, defense)
end

-- ApplyStatBoostDamage: a critical ignores the attacker's drops and the
-- defender's rises (ApplyDefStatBoostDamage, 14 - stage).
local function applyStages(o, v)
  local s = o.attackStage or 0
  if not o.ignoreAttackStage and not (s < 0 and o.critical) then v = Damage.applyStageRatio(v, s) end
  s = o.defenseStage or 0
  if not o.ignoreDefenseStage and not (s > 0 and o.critical) then v = Damage.applyStageRatio(v, -s) end
  return v
end

-- damagecalc: DamagePass1 to 4.
function Damage.base(o, power, attack, defense, physical)
  local v = floor((o.level or 1) * 2 / 5) + 2
  v = applyStages(o, v * power * attack)
  v = Damage.applyMods(v, o.mods)
  if o.burned and physical then v = mul(v, 1, 2) end
  v = Damage.applyMods(v, o.afterBurn)
  if o.critical then
    if o.sniper then v = mul(v, 9, 4) else v = mul(v, 3, 2) end
  end
  v = Damage.applyMods(v, o.itemMods)
  v = floor(v / defense)
  v = floor(v / 50)
  return min(65535, v + 2)
end

-- DoWeatherModifiers on the matchup byte.
local WEATHER = { sun = { up = "FIRE", down = "WATER" }, rain = { up = "WATER", down = "FIRE" } }
local function weatherByte(weather, moveType, byte)
  local w = WEATHER[weather]
  if not w then return byte end
  if moveType == w.down then return floor(byte / 2) end
  if moveType == w.up then return boost(byte) end
  return byte
end

local function hasType(list, t)
  for _, x in ipairs(list or {}) do if x == t then return true end end
  return false
end

-- stab: the matchup, the STAB (Adaptability doubles), the weather, the
-- second ability pass, Expert Belt.  0 for an immunity.
function Damage.stab(o, v, info)
  local byte = Damage.matchupByte(o.moveType, o.defenderTypes, o.matchups)
  info.matchup = byte
  info.effectiveness = Damage.effectiveness(byte)
  if byte == 0 then return 0 end
  if hasType(o.attackerTypes, o.moveType) then
    info.stab = true
    if o.adaptability then byte = byte * 2 else byte = boost(byte) end
  end
  byte = weatherByte(o.weather, o.moveType, byte)
  v = Damage.applyMods(v * byte, o.afterMatchup)
  -- Expert Belt, after the second ability pass: a super-effective
  -- matchup (wTypeModifier $11 and up, before the stab).
  if o.expertBelt and info.matchup > 16 then v = mul(v, 6, 5) end
  v = min(65535, floor(v / 16))
  if v == 0 then v = 1 end
  return v
end

-- damagevariation: 85-100 out of 100, from 2 up.
function Damage.variation(o, v, info)
  if o.noVariation or v < 2 then return v end
  local roll = 85 + o.random(16)
  info.variation = roll
  return floor(v * roll / 100)
end

-- HitSelfInConfusion and ConfusedDamageCalc: 40 power, the user's own
-- Attack against its own Defense, both stages applied (no critical can
-- happen), no burn, no screen, no item, no roll.
function Damage.confusion(level, attack, defense, attackStage, defenseStage)
  attack, defense = Damage.truncate(max(1, attack), max(1, defense))
  local v = (floor(level * 2 / 5) + 2) * 40 * attack
  v = Damage.applyStageRatio(v, attackStage or 0)
  v = Damage.applyStageRatio(v, -(defenseStage or 0))
  v = floor(floor(v / defense) / 50)
  return min(65535, v + 2)
end

-- BattleCommand_checkhit's roll, after the always-hit arms.  The
-- accuracy and evasion stages add (capped at -6..6), the ratio is
-- (3+n)/3 or 3/(3+n) (DoStatChangeMod + $11), then each { num, den } of
-- o.mods (abilities, items); 256 or more always hits, otherwise
-- BattleRandomRange(100) below it.
--
-- o.accuracy (percent), o.accuracyStage, o.evasionStage, o.ignoreEvasion
-- (Unaware), o.ignoreEvasionRise (Foresight, Keen Eye), o.ignoreAccuracy
-- (the target's Unaware), o.mods, o.random.
function Damage.accuracyValue(o)
  local acc = o.ignoreAccuracy and 0 or (o.accuracyStage or 0)
  local eva = o.evasionStage or 0
  if o.ignoreEvasion or (o.ignoreEvasionRise and eva > 0) then eva = 0 end
  local n = max(-6, min(6, acc - eva))
  local value = o.accuracy or 100
  if n >= 0 then value = mul(value, 3 + n, 3) else value = mul(value, 3, 3 - n) end
  for _, m in ipairs(o.mods or {}) do value = mul(value, m[1], m[2]) end
  return value
end

function Damage.rollAccuracy(o)
  local value = Damage.accuracyValue(o)
  if value >= 256 then return true, value end
  return o.random(100) < value, value
end

-- An item parameter as MultiplyAndDivide reads it: $xy is x/y.
function Damage.nibbles(param)
  param = param or 0
  return floor(param / 16), param % 16
end

-- The Gen 3+ paralysis and the stage ratio on Speed (GetSpeed), before
-- abilities and items.
function Damage.speed(speed, stage, paralyzed, quickFeet)
  local v = Damage.applyStageRatio(speed, stage or 0)
  if paralyzed and not quickFeet then v = mul(v, 1, 2) end
  return v
end

return Damage
