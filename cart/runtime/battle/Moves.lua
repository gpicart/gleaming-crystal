-- Polished Crystal 3.3.0's move effects in the engine.
--
-- Every Polished effect byte gets something the engine runs: an alias to
-- the Crystal effect that does the same thing, a `move_effects` record of
-- its own, or a rule in Rules.damage (power, conditional doubling).  Each
-- rule was read from Polished's own code (tag v3.3.0) and the routine is
-- named next to it.  Mechanisms, most official first (docs/dev/
-- cart-seams.md lists the patches):
--
--   move_effects: 31 records (register), 6 Crystal records (override)
--   battle.turn_ended                     (event: Roost gives Flying back)
--   battle.ended                          (event: Knock Off and Trick give
--                                          the player's items back)
--   Battle.useMove, Battle.dealDamage, Battle.movePriority, Battle.orderOf,
--   Battle.effectiveSpeed, Battle.tickWeather, Battle.tickWrap,
--   Battle.spikesDamage, and rows in Effects' tables         (patches)
local Util = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Util")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local BASE = MODULE:match("^(.-)[^%.]+$")
local Damage = require(BASE .. "Damage")
local Strings = require("src.core.Strings")

local Moves = {}

Moves.state = {
  priority = {}, categories = {}, weights = {},
  -- What a move did, for the effects that act after it: a stack, since
  -- Metronome and Sleep Talk call useMove again from inside it.
  stack = {},
  -- Items Knock Off and Trick took from the player's party, given back when
  -- the battle ends (RestoreBattleItems): { [mon] = item }.
  lost = {},
  stats = { aliased = 0, registered = 0, overridden = 0 },
}

-- ------------------------------------------------------------- the aliases
-- Polished renamed or merged these; the Crystal effect does the same thing
-- in the engine.  Counter and Mirror Coat share EFFECT_COUNTER, and the
-- move's category picks what it answers; Crystal's Counter reads the foe's
-- move TYPE (the engine's MoveRules), so it gets a record of its own.
Moves.ALIASES = {
  EFFECT_COUNTER = "EFFECT_COUNTER_BY_CATEGORY",
  EFFECT_EXPLOSION = "EFFECT_SELFDESTRUCT",   -- selfdestruct; no Defense halving (Rules.damage)
  EFFECT_HAZE = "EFFECT_RESET_STATS",         -- resetstats, both sides
  EFFECT_TRAP = "EFFECT_TRAP_TARGET",         -- traptarget; 4-5 turns, 1/8 (patched below)
  EFFECT_SOLAR_BEAM = "EFFECT_SOLARBEAM",     -- charge, skipped in sun; no rain penalty in Polished
}

-- The effect a cache move runs as.  `known` is the set the registry has.
function Moves.effectFor(move, known)
  local effect = move and move.effect
  effect = Moves.ALIASES[effect] or effect
  if effect and known[effect] then return effect end
  return "EFFECT_NORMAL_HIT"
end

-- What the abilities (Abilities.lua, PR 4) answer for these effects; with
-- no abilities nothing changes.
Moves.hooks = {
  noRecoil = function() return false end,          -- Rock Head, Magic Guard
  keepsItem = function() return false end,         -- Sticky Hold
  anchored = function() return false end,          -- Suction Cups
  skillSwap = nil,                                 -- BattleCommand_skillswap
  statusMatchup = nil,                             -- checkpowder
  -- PR 5:
  airborne = nil,                                  -- Flying, Levitate, the Air Balloon (below)
  indirectImmune = function() return false end,    -- Magic Guard (Spikes, the trap)
  weatherHurts = function() return true end,       -- Overcoat, Sand Veil, Ice Body...
  weather = function(battle) return battle.weather end, -- Cloud Nine
  -- The weather the user's own move acts in (Mega Sol, whose banner shows
  -- when `announce` is set).
  moveWeather = function(battle) return battle.weather end,
  priority = function(_, _, _, p) return p end,    -- Prankster
  -- PR 5b:
  weight = function(_, _, _, w) return w end,      -- Light Metal (Low Kick)
  -- PR 6a:
  contactBlocked = function() return false end,    -- Protective Pads, Punching Glove
  -- PR 6b:
  hazardsBlocked = function() return false end,    -- Heavy-Duty Boots
  grounded = function() return false end,          -- the Iron Ball (CheckAirborne)
  duration = function() return nil end,            -- the weather rocks, Grip Claw
  trapDivisor = function() return 8 end,           -- Binding Band (1/6)
  -- GetHPAbsorption: half the damage, at least 1 (Big Root first).
  absorb = function(_, _, amount) return math.max(1, math.floor(amount / 2)) end,
  switchOut = function(b, user, target) return Moves.switchOut(b, user, target) end, -- U-turn's deferred switch
}
-- CheckAirborne for the hazards: Flying types (and, with the abilities and
-- the items, Levitate, the Air Balloon and the Iron Ball).
Moves.hooks.airborne = function(b, mon)
  for _, t in ipairs(b:battlerTypes(mon) or {}) do
    if t == "FLYING" then return true end
  end
  return false
end

-- ----------------------------------------------------------------- helpers
local maxHp = Util.maxHp
local function roll(battle, n) return battle:roller()(n) end
-- A line of the ROM's own (the cache's rom_text.lua, by its label), its
-- {USER} and {TARGET} the battlers' names and {STRBUF} `value`.
local function say(battle, label, user, target, value)
  battle:emit({ kind = "message", text = battle:romText(label, user, target, value) })
end
local function fail(battle)
  battle:markMissed()
  say(battle, "ButItFailedText")
end
local function hasType(battle, mon, t)
  for _, x in ipairs(battle:battlerTypes(mon)) do if x == t then return true end end
  return false
end
local function itemName(battle, item)
  local def = battle:itemDef(item)
  return (def and def.name) or item
end
local function isBerry(battle, item)
  local def = battle:itemDef(item)
  return (def and def.pocket == "BERRIES") or (type(item) == "string" and item:find("BERRY", 1, true) ~= nil)
end
-- UserCanLoseItem: no item, or Mail, cannot be lost.  (Its form-item table
-- names items the cart has no species for.)
local function canLoseItem(mon)
  local item = mon and mon.item
  return item ~= nil and item ~= "" and not tostring(item):find("MAIL", 1, true)
end
Moves.canLoseItem = canLoseItem

-- The player's mon loses an item for this battle only.
local function takeItem(battle, mon)
  local item = mon.item
  if battle:sideOf(mon) == "player" and Moves.state.lost[mon] == nil then Moves.state.lost[mon] = item end
  mon.item = nil
  return item
end

-- ------------------------------------------------------------- the records
local function raise(list)
  return function(self, attacker)
    local any = false
    for _, change in ipairs(list) do
      if self:changeStage(attacker, change[1], change[2]) then any = true end
    end
    if not any then self:markMissed() end
  end
end

local function heal(self, attacker, amount)
  if (attacker.hp or 0) >= maxHp(attacker) then
    self:markMissed()
    say(self, "HPIsFullText", attacker)
    return false
  end
  self:heal(attacker, math.max(1, amount))
  say(self, "RegainedHealthText", attacker)
  return true
end

Moves.WEATHER_TURNS = 5

-- The weather's line.  Effects.WEATHER_START_TEXT and WEATHER_END_TEXT hold
-- ROM labels (DownpourText, BattleText_TheRainStopped), not English, so they
-- go through romText: Strings() on a label printed the label itself
-- ("DownpourText") at the player.
local WEATHER_PHASES = { start = "WEATHER_START_TEXT", ["end"] = "WEATHER_END_TEXT" }
function Moves.weatherText(battle, phase, weather)
  local Effects = require("src.battle.gen2.Effects")
  local label = (Effects[WEATHER_PHASES[phase]] or {})[weather]
  if not label then return nil end
  return battle:romText(label)
end

-- StartWeather: the same weather again fails; five turns, or the user's
-- rock's eight (GetItemBoostedDuration, PR 6b).
local function startWeather(weather)
  return function(self, attacker)
    if self.weather == weather then return fail(self) end
    self.weather = weather
    self.weatherTurns = Moves.hooks.duration(self, attacker, weather) or Moves.WEATHER_TURNS
    self:emit({ kind = "weather", weather = weather, text = Moves.weatherText(self, "start", weather) })
  end
end

local function hazards(self, side)
  self.cartHazards = self.cartHazards or { player = { spikes = 0, toxic = 0 }, enemy = { spikes = 0, toxic = 0 } }
  return self.cartHazards[side]
end
Moves.hazards = hazards
local function syncHazards(self, side)
  local h = hazards(self, side)
  self.spikes[side] = (h.spikes > 0 or h.toxic > 0)
end

-- ProtectChance: fails if the foe already moved this turn; each use in a
-- row needs one more 1/3 roll, up to six.  No Substitute rule in Polished.
function Moves.protectChain(count, random)
  for _ = 1, math.min(count or 0, 6) do
    if random(3) ~= 0 then return false end
  end
  return true
end
local function protectLike(field, label)
  return function(self, attacker)
    local state = self:volatile(attacker)
    local count = state.protectCount or 0
    if (self.firstMover and self.firstMover ~= self:sideOf(attacker))
        or not Moves.protectChain(count, self:roller()) then
      state.protectCount = 0
      return fail(self)
    end
    state.protectCount = math.min(count + 1, 6)
    state[field] = true
    say(self, label, attacker)
  end
end

-- The move a battler picked this turn, as BATTLE_VARS_MOVE reads it once
-- the turn is under way: a charge, Rollout or rampage lock wins over the
-- menu, the same as the engine's own lockedInMove (side-effect free, unlike
-- forcedMove).  nil when that side switched, used an item or ran.
function Moves.chosenMove(battle, mon)
  local chosen = battle.cartChosenMoves
  local side = battle:sideOf(mon)
  local picked = chosen and chosen[side]
  if not picked then return nil end
  return battle:lockedInMove(mon) or picked
end

-- The plain damage path for a record that has to decide before the hit
-- (Sucker Punch): checkhit, then the engine's own hit.
function Moves.plainHit(self, attacker, defender, def, moveId, sureHit)
  if not sureHit and not self:accuracyRoll(def, attacker, defender) then
    self:markMissed()
    say(self, "AttackMissedText", attacker)
    return 0
  end
  local dealt = self:hitOnce(attacker, defender, def, { moveId = moveId })
  self:heldFlinch(attacker, defender, def, dealt)
  return dealt
end

-- Records with a `run`: the engine hands them the move after the
-- announcement, the PP and the Protect check (NO_CHECKHIT ones skip it).
Moves.RUN = {
  -- forceraisestat twice (and Shell Smash's two forcelowerstat first).
  EFFECT_BULK_UP = raise({ { "attack", 1 }, { "defense", 1 } }),
  EFFECT_CALM_MIND = raise({ { "specialAttack", 1 }, { "specialDefense", 1 } }),
  EFFECT_DRAGON_DANCE = raise({ { "attack", 1 }, { "speed", 1 } }),
  EFFECT_HONE_CLAWS = raise({ { "attack", 1 }, { "accuracy", 1 } }),
  EFFECT_SHELL_SMASH = raise({ { "defense", -1 }, { "specialDefense", -1 }, { "attack", 2 },
    { "specialAttack", 2 }, { "speed", 2 } }),
  -- BattleCommand_growth: Attack and Sp. Atk, two each in sun (Mega Sol's
  -- too, with no banner).
  EFFECT_GROWTH = function(self, attacker, ...)
    local n = Moves.hooks.moveWeather(self, attacker) == "sun" and 2 or 1
    return raise({ { "attack", n }, { "specialAttack", n } })(self, attacker, ...)
  end,

  -- BattleCommand_roost, then heal: half the max HP, and the Flying type
  -- is gone until the end of the turn (HandleRoost): Flying/x becomes ???/x,
  -- pure Flying becomes Normal.
  EFFECT_ROOST = function(self, attacker)
    if (attacker.hp or 0) >= maxHp(attacker) then return heal(self, attacker, 0) end
    local state = self:volatile(attacker)
    local types = self:battlerTypes(attacker)
    local a, b = types[1], types[2] or types[1]
    if a == "FLYING" or b == "FLYING" then
      local new
      if a == "FLYING" and b == "FLYING" then new = { "NORMAL", "NORMAL" }
      elseif a == "FLYING" then new = { "CURSE_TYPE", b }
      else new = { a, "CURSE_TYPE" } end
      state.roost = { types = state.types }
      state.types = new
    end
    heal(self, attacker, math.floor(maxHp(attacker) / 2))
  end,

  -- BattleCommand_healweather: 1/2, 2/3 in sun, 1/4 in any other weather.
  EFFECT_HEALING_LIGHT = function(self, attacker)
    local hp = maxHp(attacker)
    if (attacker.hp or 0) >= hp then return heal(self, attacker, 0) end
    local weather = Moves.hooks.moveWeather(self, attacker, true)
    local amount
    if weather == "sun" then amount = math.floor(hp / 3) * 2
    elseif weather then amount = math.floor(hp / 4)
    else amount = math.floor(hp / 2) end
    heal(self, attacker, amount)
  end,

  EFFECT_HAIL = startWeather("hail"),

  -- BattleCommand_trickroom: five turns; used again, it ends.
  EFFECT_TRICK_ROOM = function(self, attacker)
    if (self.trickRoom or 0) > 0 then
      self.trickRoom = 0
      say(self, "TrickRoomEndedText")
      return
    end
    self.trickRoom = 5
    say(self, "TrickRoomText", attacker)
  end,

  -- BattleCommand_toxicspikes: two layers on the target's side.
  EFFECT_TOXIC_SPIKES = function(self, attacker, defender)
    local side = self:sideOf(defender)
    local h = hazards(self, side)
    if h.toxic >= 2 then return fail(self) end
    h.toxic = h.toxic + 1
    syncHazards(self, side)
    say(self, "ToxicSpikesText", attacker, defender)
  end,

  -- BattleCommand_roar: never misses (accuracy -1).  Wild: the user's level
  -- must be at least the target's, no roll.  Trainer: a random other mon
  -- is dragged out, whichever side moved first (priority -6 makes it last
  -- anyway).  The engine's EFFECT_FORCE_SWITCH does the switch itself.
  EFFECT_ROAR = function(self, attacker, defender, def, moveId)
    if self.wild and (attacker.level or 1) < (defender.level or 1) then return fail(self) end
    if Moves.hooks.anchored(self, attacker, defender) then return end
    local Battle = require("src.battle.gen2.Battle")
    local first = self.firstMover
    self.firstMover = self:sideOf(defender)
    local ok, err = pcall(Moves.state.forceSwitch or Battle.MOVE_EFFECTS.EFFECT_FORCE_SWITCH,
      self, attacker, defender, def, moveId, true)
    self.firstMover = first
    if not ok then error(err, 0) end
  end,

  -- BattleCommand_trick: checkhit, no Substitute, a wild mon cannot use it,
  -- and at least one of the two holds an item that can change hands.  In a
  -- trainer battle the player gets theirs back afterwards.
  EFFECT_TRICK = function(self, attacker, defender, def, _, sureHit)
    if not sureHit and not self:accuracyRoll(def, attacker, defender) then return fail(self) end
    if (self:volatile(defender).substitute or 0) > 0 then return fail(self) end
    if self.wild and attacker == self.enemy then return fail(self) end
    if Moves.hooks.keepsItem(self, attacker, defender, "trick") then return end
    local function tradable(mon) return mon.item == nil or canLoseItem(mon) end
    if not tradable(attacker) or not tradable(defender) or (attacker.item == nil and defender.item == nil) then
      return fail(self)
    end
    local mine, theirs = attacker.item, defender.item
    if not self.wild then
      for _, mon in ipairs({ attacker, defender }) do
        if self:sideOf(mon) == "player" and Moves.state.lost[mon] == nil then Moves.state.lost[mon] = mon.item or false end
      end
    end
    attacker.item, defender.item = theirs, mine
    say(self, "SwappedItemsText")
  end,

  -- BattleCommand_suckerpunch: fails unless the target has yet to move and
  -- picked a damaging move (the category of wCurEnemyMove / wCurPlayerMove).
  -- The engine clears its pendingPlayerMove / pendingEnemyMove before either
  -- side acts, so the choice comes from Moves.chosenMove (battle.turn_started).
  EFFECT_SUCKER_PUNCH = function(self, attacker, defender, def, moveId, sureHit)
    local side = self:sideOf(attacker)
    local picked = Moves.chosenMove(self, defender)
    if self.firstMover ~= side or not picked or not Moves.state.categories[picked] then return fail(self) end
    return Moves.plainHit(self, attacker, defender, def, moveId, sureHit)
  end,

  -- BattleCommand_counter: an immune target fails first; then the user must
  -- have been hit this turn, by a foe that moved first, with a move of this
  -- one's category, and it sends back double the last hit (wCurDamage), at
  -- least 1: a hit that took nothing (Endure on 1 HP) is answered too.
  EFFECT_COUNTER_BY_CATEGORY = function(self, attacker, defender, def, moveId)
    if Damage.matchupByte(def.type, self:battlerTypes(defender), self:matchupsAgainst(defender)) == 0 then
      return self:failText(attacker, defender, "DoesntAffectText")
    end
    local state = self:volatile(attacker)
    local kind = Moves.state.categories[moveId]
    local last = self.moveRuleLastDamage
    if last == nil or last <= 0 then last = state.tookThisTurn or 0 end
    if state.tookThisTurn == nil or state.tookKind ~= kind or self.firstMover == self:sideOf(attacker) then
      return fail(self)
    end
    local damage = math.max(1, math.min(65535, last * 2))
    local dealt = self:dealDamage(attacker, defender, damage, { move = def, moveId = moveId })
    self:heldFlinch(attacker, defender, def, dealt)
  end,

  -- BattleCommand_skillswap, with the abilities (Abilities.lua).
  EFFECT_SKILL_SWAP = function(self, attacker, defender, def, moveId, sureHit)
    if not Moves.hooks.skillSwap then return fail(self) end
    return Moves.hooks.skillSwap(self, attacker, defender, def, moveId, sureHit)
  end,
}

-- Damaging effects that run the engine's damage path, with what they do
-- after it below (Moves.after) and their power or doubling in Rules.damage.
Moves.FULL = {
  "EFFECT_SPEED_UP_HIT", "EFFECT_SP_ATK_DOWN_HIT", "EFFECT_PSYSTRIKE", "EFFECT_CONDITIONAL_BOOST",
  "EFFECT_GYRO_BALL", "EFFECT_LOW_KICK", "EFFECT_KNOCK_OFF", "EFFECT_BUG_BITE", "EFFECT_CLOSE_COMBAT",
  "EFFECT_BRICK_BREAK", "EFFECT_SWITCH_HIT",
  -- And two status moves the engine's stat table runs.
  "EFFECT_MINIMIZE", "EFFECT_SP_ATK_UP_2",
}
-- A secondary status, rolled against the effect chance after the hit.
Moves.SECONDARY = { EFFECT_BODY_SLAM = "paralyze", EFFECT_FLARE_BLITZ = "burn" }

-- The cart's own moves (NewMoves.lua) that do one more thing than their
-- effect.  A flinch chance on top of the effect's (the elemental fangs),
-- rolled with the held-item flinch (HeldItems.flinch) and in its place.
Moves.MOVE_FLINCH = { FIRE_FANG = 10, ICE_FANG = 10, THUNDER_FANG = 10 }
-- The user's own stats lowered after a hit that dealt damage, as Close
-- Combat's (Draco Meteor).
Moves.SELF_DROP_MOVES = { DRACO_METEOR = { { "specialAttack", -2 } } }
-- Triple Kick's effect with a hit count rolled kick by kick: the first is
-- the move's own accuracy roll, and each later kick lands only if its own
-- roll does (Triple Axel); a miss ends the move.  Skill Link lands all three.
Moves.TRIPLE_HIT_ACCURACY = { TRIPLE_AXEL = true }

-- Crystal records Polished changes.
Moves.OVERRIDE = {
  EFFECT_PROTECT = protectLike("protect", "ProtectedItselfText"),
  EFFECT_ENDURE = protectLike("endure", "BracedItselfText"),
  EFFECT_RAIN_DANCE = startWeather("rain"),
  EFFECT_SUNNY_DAY = startWeather("sun"),
  EFFECT_SANDSTORM = startWeather("sandstorm"),
  -- BattleCommand_spikes: three layers.
  EFFECT_SPIKES = function(self, attacker, defender)
    local side = self:sideOf(defender)
    local h = hazards(self, side)
    if h.spikes >= 3 then return fail(self) end
    h.spikes = h.spikes + 1
    syncHazards(self, side)
    say(self, "SpikesText", attacker, defender)
  end,
}

-- The registry part: before Species, so the moves keep these names.
function Moves.register(mod, Log)
  local registry = mod.content.move_effects
  local st = Moves.state.stats
  local function try(fn, id, record)
    local ok, err = pcall(fn, registry, id, record)
    if not ok and Log then Log.say("moves: %s refused: %s", id, tostring(err)) end
    return ok
  end
  for id, run in pairs(Moves.RUN) do
    if try(registry.register, id, { kind = "primary", run = run }) then st.registered = st.registered + 1 end
  end
  for _, id in ipairs(Moves.FULL) do
    if try(registry.register, id, { kind = "full" }) then st.registered = st.registered + 1 end
  end
  for id, status in pairs(Moves.SECONDARY) do
    if try(registry.register, id, { kind = "secondary", status = status }) then st.registered = st.registered + 1 end
  end
  for id, run in pairs(Moves.OVERRIDE) do
    if try(registry.override, id, { kind = "primary", run = run }) then st.overridden = st.overridden + 1 end
  end
  return st
end

-- ------------------------------------------------------ power and doubling
-- LowKickPowerByWeight, in hectograms, with the port's correction (the ROM
-- has 50, 25 and 10 where 500, 250 and 100 are meant: a kg value in a table
-- in hectograms).  The first row the weight reaches (3.3.0's fix: 3.2.3 asked
-- for more than the row, so an exact 10.0 kg fell to the row below).
Moves.LOW_KICK = { { 120, 2000 }, { 100, 1000 }, { 80, 500 }, { 60, 250 }, { 40, 100 }, { 20, 0 } }

function Moves.lowKickPower(weight)
  for _, row in ipairs(Moves.LOW_KICK) do
    if row[2] <= (weight or 0) then return row[1] end
  end
  return 20
end

-- BattleCommand_gyroball: 25 x target / user Speed, both halved until the
-- user's fits a byte; 1 to 150; a user Speed of 0 gives 1.
function Moves.gyroBallPower(userSpeed, targetSpeed)
  if (userSpeed or 0) == 0 then return 1 end
  while userSpeed > 255 do
    userSpeed, targetSpeed = math.floor(userSpeed / 2), math.floor(targetSpeed / 2)
  end
  if userSpeed == 0 then return 1 end
  local power = math.floor(25 * targetSpeed / userSpeed)
  if power > 150 then return 150 end
  if power == 0 then return 1 end
  return power
end

-- BoostJumptable: conditionalboost doubles the damage after stab.
function Moves.conditionalBoost(battle, user, target, moveId)
  if moveId == "HEX" then return target.status ~= nil end
  if moveId == "VENOSHOCK" then return target.status == "poison" or target.status == "toxic" end
  if moveId == "FACADE" then
    local s = user.status
    return s == "burn" or s == "poison" or s == "toxic" or s == "paralyze"
  end
  if moveId == "ACROBATICS" then return user.item == nil or user.item == "" end
  if moveId == "AVALANCHE" then
    -- HasOpponentDamagedUs: hit this turn by a foe that moved first.
    return (battle:volatile(user).tookThisTurn or 0) > 0 and battle.firstMover ~= battle:sideOf(user)
  end
  return false
end

-- What Rules.damage adds for the move: { power, afterStab, afterVariation }.
function Moves.damageMods(battle, user, target, def, moveId)
  local out = {}
  local effect = def and def.effect
  if effect == "EFFECT_GYRO_BALL" then
    out.power = Moves.gyroBallPower(battle:effectiveSpeed(user), battle:effectiveSpeed(target))
  elseif effect == "EFFECT_LOW_KICK" then
    local species = (battle:volatile(target).preTransform or target).species
    local weight = Moves.state.weights[species] or Moves.state.weights[target.species]
    out.power = Moves.lowKickPower(Moves.hooks.weight(battle, user, target, weight))
  elseif effect == "EFFECT_CONDITIONAL_BOOST" and Moves.conditionalBoost(battle, user, target, moveId) then
    out.afterStab = { { 2, 1 } }
  elseif effect == "EFFECT_KNOCK_OFF" and canLoseItem(target)
      and (battle:volatile(target).substitute or 0) <= 0 then
    -- DoKnockOff: damage + damage / 2, after damagevariation.
    out.afterVariation = { { 3, 2 } }
  end
  return out
end

-- -------------------------------------------------- after the engine's move
-- Run once the engine's useMove returns, with what the move dealt.
function Moves.after(self, ctx)
  local attacker, defender, def = ctx.attacker, ctx.defender, ctx.def
  local effect, dealt = def.effect, ctx.dealt

  -- traptarget: 4 or 5, or the Grip Claw's 7 (GetItemBoostedDuration);
  -- the engine rolled 3-6.
  if effect == "EFFECT_TRAP_TARGET" and not ctx.wasWrapped then
    local target = self:volatile(defender)
    if target.wrapCount then
      target.wrapCount = Moves.hooks.duration(self, attacker, "wrap") or 4 + roll(self, 2)
      target.cartWrapDivisor = Moves.hooks.trapDivisor(self, defender)
    end
  end
  -- Rapid Spin: the engine blew the Spikes away (its flag); Toxic Spikes
  -- go too.
  if effect == "EFFECT_RAPID_SPIN" then
    local side = self:sideOf(attacker)
    local h = hazards(self, side)
    if not self.spikes[side] then h.spikes = 0 end
    if dealt > 0 and h.toxic > 0 then
      h.toxic = 0
      say(self, "BlewToxicSpikesText", attacker)
    end
    syncHazards(self, side)
  end
  if dealt <= 0 then return end

  local drops = Moves.SELF_DROP_MOVES[ctx.moveId]
  if drops and (attacker.hp or 0) > 0 then
    for _, drop in ipairs(drops) do self:changeStage(attacker, drop[1], drop[2]) end
  end

  if effect == "EFFECT_FLARE_BLITZ" and (attacker.hp or 0) > 0 and not Moves.hooks.noRecoil(self, attacker) then
    local Effects = require("src.battle.gen2.Effects")
    local recoil = Effects.recoilDamage(dealt)
    attacker.hp = math.max(0, (attacker.hp or 0) - recoil)
    self:emit({ kind = "damage", side = self:sideOf(attacker), amount = recoil, hp = attacker.hp, anim = false })
    say(self, "RecoilText", attacker)
  elseif effect == "EFFECT_CLOSE_COMBAT" and (attacker.hp or 0) > 0 then
    -- lowerstat DEFENSE, lowerstat SP_DEFENSE: the user's own.
    self:changeStage(attacker, "defense", -1)
    self:changeStage(attacker, "specialDefense", -1)
  elseif effect == "EFFECT_BRICK_BREAK" then
    -- BattleCommand_brickbreak: the target's side loses both screens.
    local screens = self.screens and self.screens[self:sideOf(defender)]
    if screens then
      if (screens.reflect or 0) > 0 then
        screens.reflect = 0
        say(self, "BrokeReflectText", attacker)
      end
      if (screens.lightScreen or 0) > 0 then
        screens.lightScreen = 0
        say(self, "BrokeLightScreenText", attacker)
      end
    end
  elseif effect == "EFFECT_KNOCK_OFF" and not ctx.targetHadSubstitute and canLoseItem(defender)
      and not Moves.hooks.keepsItem(self, attacker, defender) then
    local item = takeItem(self, defender)
    say(self, "KnockedOffItemText", attacker, defender, itemName(self, item))
  elseif effect == "EFFECT_BUG_BITE" and not ctx.targetHadSubstitute and defender.item
      and isBerry(self, defender.item) and not Moves.hooks.keepsItem(self, attacker, defender) then
    -- BattleCommand_bugbite: the user eats the target's berry; with the
    -- berries (PR 6c) it does to the user what it would to its holder.
    if Moves.hooks.eatBerry then
      Moves.hooks.eatBerry(self, attacker, defender)
    else
      local item = takeItem(self, defender)
      say(self, "BattleText_UserAteItem", attacker, defender, itemName(self, item))
    end
  elseif effect == "EFFECT_SWITCH_HIT" then
    -- SetDeferredSwitch: the held items (PR 6b) run before the switch.
    Moves.hooks.switchOut(self, attacker, defender)
  end
end

-- BattleCommand_switchout: the user goes back if anyone on its bench can
-- fight.  The player's next mon is the first able one in party order, the
-- way the engine's own Baton Pass picks it; a menu mid-turn needs the
-- engine's battle screen.  A target that fainted leaves the switch to the
-- faint replacement.
function Moves.switchOut(self, attacker, defender)
  if self.over or (attacker.hp or 0) <= 0 or (defender.hp or 0) <= 0 then return end
  local side = self:sideOf(attacker)
  if side == "enemy" and self.wild then return end
  local party = side == "player" and self.party or self.enemyParty
  local active = side == "player" and self.playerIndex or self.enemyIndex
  for index, mon in ipairs(party or {}) do
    if index ~= active and (mon.hp or 0) > 0 and not mon.isEgg then
      if side == "player" then
        say(self, "BattleText_WentBackToPlayer", attacker)
        self:switch(index)
      else
        self:switchEnemy(index)
      end
      return
    end
  end
end

-- -------------------------------------------------------------- the patches
function Moves.patch(Battle, Effects)
  local st = Moves.state
  st.forceSwitch = st.forceSwitch or Battle.MOVE_EFFECTS.EFFECT_FORCE_SWITCH

  -- Polished's priorities, by move (data/moves/priorities.asm, in the
  -- cache as `priority`).
  local movePriority = Patch.original(Battle, "movePriority")
  Patch.wrap(Battle, "movePriority", function(self, moveId)
    local p = st.priority[moveId]
    if p == nil then p = movePriority(self, moveId) end
    -- orderOf asks for the player's move, then the enemy's.
    local queue = self.cartPriorityQueue
    local mon = queue and table.remove(queue, 1)
    if mon then p = Moves.hooks.priority(self, mon, moveId, p) end
    return p
  end)

  -- CheckSpeed under Trick Room: the slower side goes first.
  local orderOf = Patch.original(Battle, "orderOf")
  Patch.wrap(Battle, "orderOf", function(self, playerMove, enemyMove)
    self.cartOrdering = true
    self.cartPriorityQueue = { self.player, self.enemy }
    local ok, result = pcall(orderOf, self, playerMove, enemyMove)
    self.cartOrdering, self.cartPriorityQueue = nil, nil
    if not ok then error(result, 0) end
    return result
  end)
  local effectiveSpeed = Patch.original(Battle, "effectiveSpeed")
  Patch.wrap(Battle, "effectiveSpeed", function(self, mon)
    local v = effectiveSpeed(self, mon)
    if self.cartOrdering and (self.trickRoom or 0) > 0 then return 0x10000 - v end
    return v
  end)

  -- What kind of hit it was is the move's category (Counter, Mirror Coat),
  -- and what the move dealt feeds Moves.after.
  local dealDamage = Patch.original(Battle, "dealDamage")
  Patch.wrap(Battle, "dealDamage", function(self, attacker, defender, damage, opts)
    opts = opts or {}
    local category = st.categories[opts.moveId or (opts.move and opts.move.id) or ""]
    if category then opts.kind = category end
    local dealt = dealDamage(self, attacker, defender, damage, opts)
    local ctx = st.stack[#st.stack]
    if ctx and ctx.attacker == attacker and ctx.defender == defender then
      ctx.dealt = ctx.dealt + (tonumber(dealt) or 0)
    end
    return dealt
  end)

  local useMove = Patch.original(Battle, "useMove")
  Patch.wrap(Battle, "useMove", function(self, attacker, defender, moveId)
    local def = self:moveDef(moveId)
    if not def then return useMove(self, attacker, defender, moveId) end
    local ctx = { attacker = attacker, defender = defender, def = def, moveId = moveId, dealt = 0,
      targetHadSubstitute = (self:volatile(defender).substitute or 0) > 0,
      wasWrapped = self:volatile(defender).wrapCount ~= nil }
    if def.effect == "EFFECT_RAPID_SPIN" then
      -- The engine's flag stands for Spikes alone while it spins.
      local side = self:sideOf(attacker)
      self.spikes[side] = hazards(self, side).spikes > 0
    end
    st.stack[#st.stack + 1] = ctx
    local ok, err = pcall(useMove, self, attacker, defender, moveId)
    st.stack[#st.stack] = nil
    if not ok then error(err, 0) end
    local ok2, err2 = pcall(Moves.after, self, ctx)
    if not ok2 then error(err2, 0) end
  end)

  -- HandleWeather: no "continues" line; sandstorm and hail take 1/16 from
  -- whoever is not immune (Rock, Ground and Steel; Ice), the faster first,
  -- nobody underground.  Then HandleTrickRoom.
  Battle.tickWeather = function(self)
    if self.weather then
      self.weatherTurns = (self.weatherTurns or 1) - 1
      if self.weatherTurns <= 0 then
        self:emit({ kind = "weather", weather = nil, text = Moves.weatherText(self, "end", self.weather) })
        self.weather = nil
      elseif (self.weather == "sandstorm" or self.weather == "hail") and Moves.hooks.weather(self) then
        local mons = { self.player, self.enemy }
        if self:effectiveSpeed(self.enemy) > self:effectiveSpeed(self.player) then mons = { self.enemy, self.player } end
        for _, mon in ipairs(mons) do
          local state = self:volatile(mon)
          local immune
          if self.weather == "sandstorm" then
            immune = hasType(self, mon, "ROCK") or hasType(self, mon, "GROUND") or hasType(self, mon, "STEEL")
          else
            immune = hasType(self, mon, "ICE")
          end
          immune = immune or not Moves.hooks.weatherHurts(self, mon, self.weather)
          if (mon.hp or 0) > 0 and not immune and not (state.vanished and state.chargeMove == "DIG") then
            local damage = math.max(1, math.floor(maxHp(mon) / 16))
            mon.hp = math.max(0, mon.hp - damage)
            if self.weather == "sandstorm" then
              self:emit({ kind = "damage", side = self:sideOf(mon), amount = damage, hp = mon.hp,
                anim = "ANIM_IN_SANDSTORM" })
              say(self, "SandstormHitsText", mon)
            else
              self:emit({ kind = "damage", side = self:sideOf(mon), amount = damage, hp = mon.hp, anim = false })
              say(self, "HailHitsText", mon)
            end
          end
        end
      end
    end
    if (self.trickRoom or 0) > 0 then
      self.trickRoom = self.trickRoom - 1
      if self.trickRoom == 0 then say(self, "TrickRoomEndedText") end
    end
  end

  -- HandleWrap: an eighth of max HP, a sixth when the trapper held a
  -- Binding Band as it set the trap (Moves.hooks.trapDivisor, PR 6b).  A
  -- Substitute, or being up in the air or underground, only hides the
  -- animation.
  Battle.tickWrap = function(self, mon)
    local state = self:volatile(mon)
    if not state.wrapCount or (mon.hp or 0) <= 0 then return end
    -- HandleWrap starts with PreventEndturnDamage: under Magic Guard the
    -- count never moves either (Polished keeps it so).
    if Moves.hooks.indirectImmune(self, mon) then return end
    state.wrapCount = state.wrapCount - 1
    local moveName = state.wrapMove or "the trap"
    if state.wrapCount <= 0 then
      state.wrapCount, state.wrapMove, state.wrapMoveId = nil, nil, nil
      say(self, "BattleText_UserWasReleasedFromStringBuffer1", mon, mon, moveName)
      return
    end
    local damage = math.max(1, math.floor(maxHp(mon) / (state.cartWrapDivisor or 8)))
    local hidden = state.vanished or (state.substitute or 0) > 0
    mon.hp = math.max(0, mon.hp - damage)
    say(self, "BattleText_UsersHurtByStringBuffer1", mon, mon, moveName)
    self:emit({ kind = "damage", side = self:sideOf(mon), amount = damage, hp = mon.hp, anim = false,
      animMove = not hidden and state.wrapMoveId or nil })
  end

  -- SpikesDamage: grounded mons only (Moves.hooks.airborne: Flying,
  -- Levitate, the Air Balloon, not under an Iron Ball), none with
  -- Heavy-Duty Boots (Moves.hooks.hazardsBlocked), and Magic Guard takes
  -- no Spikes.  Spikes take 1/8, 1/6 or 1/4 for one, two or
  -- three layers; Toxic Spikes poison (two layers: badly), and a grounded
  -- Poison type picks them up.
  Battle.spikesDamage = function(self, mon)
    local side = self:sideOf(mon)
    if (mon.hp or 0) <= 0 then return end
    local h = hazards(self, side)
    if h.spikes == 0 and h.toxic == 0 then return end
    if Moves.hooks.airborne(self, mon) or Moves.hooks.hazardsBlocked(self, mon) then return end
    if h.spikes > 0 and not Moves.hooks.indirectImmune(self, mon) then
      local damage = math.max(1, math.floor(maxHp(mon) / ({ 8, 6, 4 })[math.min(3, h.spikes)]))
      mon.hp = math.max(0, mon.hp - damage)
      say(self, "BattleText_UserHurtBySpikes", mon)
      self:emit({ kind = "damage", side = side, amount = damage, hp = mon.hp, anim = false })
    end
    if h.toxic > 0 and (mon.hp or 0) > 0 then
      if hasType(self, mon, "POISON") then
        h.toxic = 0
        syncHazards(self, side)
        return
      end
      local status = h.toxic >= 2 and "toxic" or "poison"
      if mon.status or self:safeguarded(mon) or self:statusRefusedByType(mon, nil, status) then return end
      self:applyStatus(mon, status)
    end
  end

  -- The engine's tables, for the effects that run its damage path.
  Effects.STAT_CHANGES.EFFECT_MINIMIZE = { "evasion", 2, "self" }
  Effects.STAT_CHANGES.EFFECT_SP_ATK_UP_2 = { "specialAttack", 2, "self" }
  Effects.STAT_CHANGES_ON_HIT.EFFECT_SPEED_UP_HIT = { "speed", 1, "self" }
  Effects.STAT_CHANGES_ON_HIT.EFFECT_SP_ATK_DOWN_HIT = { "specialAttack", -1, "foe" }
  for _, id in ipairs({ "EFFECT_BULK_UP", "EFFECT_CALM_MIND", "EFFECT_DRAGON_DANCE", "EFFECT_HONE_CLAWS",
      "EFFECT_GROWTH", "EFFECT_SHELL_SMASH", "EFFECT_MINIMIZE", "EFFECT_ROOST", "EFFECT_HAIL",
      "EFFECT_HEALING_LIGHT", "EFFECT_TRICK_ROOM", "EFFECT_TOXIC_SPIKES", "EFFECT_SP_ATK_UP_2" }) do
    Effects.NO_CHECKHIT[id] = true
  end
  for _, id in ipairs({ "EFFECT_SPEED_UP_HIT", "EFFECT_SP_ATK_DOWN_HIT", "EFFECT_PSYSTRIKE",
      "EFFECT_CONDITIONAL_BOOST", "EFFECT_GYRO_BALL", "EFFECT_LOW_KICK", "EFFECT_KNOCK_OFF", "EFFECT_BUG_BITE",
      "EFFECT_CLOSE_COMBAT", "EFFECT_BRICK_BREAK", "EFFECT_SWITCH_HIT", "EFFECT_SUCKER_PUNCH",
      "EFFECT_BODY_SLAM", "EFFECT_FLARE_BLITZ", "EFFECT_COUNTER_BY_CATEGORY" }) do
    Effects.AFTER_ANIM[id] = "damage"
  end
  Effects.WEATHER.EFFECT_HAIL = "hail"
  -- ROM labels, as the engine's rain, sun and sandstorm rows are (Polished's
  -- HailStartedText and BattleText_TheHailStopped).  Polished prints no
  -- "continues" line, so the turn row keeps the engine's literal.
  Effects.WEATHER_START_TEXT.hail = "HailStartedText"
  Effects.WEATHER_TURN_TEXT.hail = Strings.source("Hail continues to fall.")
  Effects.WEATHER_END_TEXT.hail = "BattleText_TheHailStopped"
  -- The rain penalty on Solar Beam is Crystal's; Polished has none.
  Effects.WEATHER_MOVE_MODIFIERS.rain = {}
end

function Moves.apply(mod, cache, Log)
  local st = Moves.state
  for id, move in pairs(cache:data("moves") or {}) do
    if type(move) == "table" then
      if move.priority ~= nil then st.priority[id] = move.priority end
      local category = move.category and move.category:lower()
      if category == "physical" or category == "special" then st.categories[id] = category end
    end
  end
  local dex = cache:data("pokedex") or {}
  for id, entry in pairs(dex.entries or {}) do
    if type(entry) == "table" and entry.weight then st.weights[id] = entry.weight end
  end
  Moves.patch(require("src.battle.gen2.Battle"), require("src.battle.gen2.Effects"))

  -- Both sides' choices, for Sucker Punch: raised once both have chosen and
  -- before either acts, while the engine's pending moves are about to be
  -- cleared.  A switch, item or run leaves that side's entry nil.
  mod.events:on("battle.turn_started", function(p)
    local battle = p.battle
    if not battle then return end
    local pa, ea = p.playerAction, p.enemyAction
    battle.cartChosenMoves = {
      player = pa and pa.kind == "move" and (pa.move or pa.id) or nil,
      enemy = ea and ea.kind == "move" and (ea.move or ea.id) or nil,
    }
  end)
  -- HandleRoost: Flying comes back at the end of the turn.
  mod.events:on("battle.turn_ended", function(p)
    local battle = p.battle
    if not battle then return end
    battle.cartChosenMoves = nil
    for _, mon in ipairs({ battle.player, battle.enemy }) do
      local state = mon and battle:volatile(mon)
      if state and state.roost then
        state.types = state.roost.types
        state.roost = nil
      end
    end
  end)
  -- RestoreBattleItems, for what Knock Off and Trick took.
  mod.events:on("battle.ended", function()
    for mon, item in pairs(st.lost) do mon.item = item or nil end
    st.lost = {}
  end)

  if Log then
    local n = 0
    for _ in pairs(st.priority) do n = n + 1 end
    Log.say("moves: %d effects registered, %d overridden, %d priorities, %d weights", st.stats.registered,
      st.stats.overridden, n, (function() local w = 0 for _ in pairs(st.weights) do w = w + 1 end return w end)())
  end
  return st
end

return Moves
