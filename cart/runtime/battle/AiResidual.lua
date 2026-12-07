-- Residual damage moves in the trainer AI: Toxic, Poison (Poison Powder,
-- Poison Gas) and Leech Seed.  None of this is Polished's.
--
-- Polished's only rule for these moves (AI_Smart_Toxic, shared by Leech
-- Seed) discourages them under half the player's HP.  AI_Aggressive leaves
-- moves with no power alone, so Toxic ties the strongest attack and the
-- choice is a coin: a trainer that knocks the player out in two hits spent
-- a turn on Toxic half the time, and a frail Pokemon poisoned and fainted
-- before the poison did anything.  Toxic does 1/16, 2/16, 3/16... of the
-- HP: 9% after two turns, 19% after three, 31% after four.
--
-- One `ai_classes` layer, RESIDUAL (no flag: every trainer class, every
-- DIFFICULTY; not a wild battle, the Battle Tower or a prebuilt roster):
--
--   * dismissed against an ability that turns the status round: Guts,
--     Marvel Scale, Quick Feet, Toxic Boost, Poison Heal, Magic Guard, and
--     Synchronize when the user can be poisoned; Leech Seed against Magic
--     Guard and a Grass type;
--   * the user's best attack (the board's damage, no roll) against the
--     player's HP: it knocks out in two hits -> +3, in three -> +2 (+1 when
--     the user can stall);
--   * otherwise the hits the user takes (AiSharp.threat: the player's shown
--     moves and the assumed STAB, maximum roll): two or fewer with no way
--     to stall -> +2; it can stall and takes three or more -> -2; it can
--     stall, or takes four or more -> -1.
--
-- Stalling: Protect or Detect, a healing move (Recover, Roost, Rest...),
-- Leech Seed or Toxic beside the other, Substitute, Mean Look, an
-- evasion move, Leftovers, or Black Sludge on a Poison type.
--
-- DIFFICULTY Hard and Ultra add the follow-up (RESIDUAL_FOLLOW, same
-- layer): with the player badly poisoned, poisoned or seeded,
--   * a healing move under two thirds of the user's HP -> -1;
--   * Protect when it did not protect last turn -> -3 (past AI_Smart's +2:
--     one turn of the poison for free);
--   * Substitute above half HP with none up -> -1.
local MODULE = ...
local BASE = MODULE and MODULE:match("^(.-)[^%.]+$") or "cart.runtime.battle."

local AiResidual = {}

local function set(list)
  local out = {}
  for _, v in ipairs(list) do out[v] = true end
  return out
end

AiResidual.EFFECTS = set({ "EFFECT_TOXIC", "EFFECT_POISON", "EFFECT_LEECH_SEED" })
AiResidual.POISONS = set({ "EFFECT_TOXIC", "EFFECT_POISON" })
-- Abilities that gain from a status, ignore its damage or send it back.
AiResidual.POISON_BACKFIRES = set({ "GUTS", "MARVEL_SCALE", "QUICK_FEET", "TOXIC_BOOST", "POISON_HEAL",
  "MAGIC_GUARD" })
AiResidual.STALL_EFFECTS = set({ "EFFECT_PROTECT", "EFFECT_HEAL", "EFFECT_ROOST", "EFFECT_HEALING_LIGHT",
  "EFFECT_SUBSTITUTE", "EFFECT_MEAN_LOOK", "EFFECT_EVASION_UP", "EFFECT_EVASION_UP_2", "EFFECT_MINIMIZE" })
AiResidual.HEAL_EFFECTS = set({ "EFFECT_HEAL", "EFFECT_ROOST", "EFFECT_HEALING_LIGHT" })

AiResidual.KO_2, AiResidual.KO_3, AiResidual.KO_3_STALL = 3, 2, 1
AiResidual.FRAIL = 2
AiResidual.WALL, AiResidual.BULKY = -2, -1
AiResidual.BULKY_HITS = 4
-- The hits the user takes when the player has shown nothing it can read.
AiResidual.UNKNOWN_HITS = 3
AiResidual.FOLLOW_HEAL, AiResidual.FOLLOW_PROTECT, AiResidual.FOLLOW_SUB = -1, -3, -1

AiResidual.state = { stats = { scored = 0, followed = 0 } }
local st = AiResidual.state

local function hp(mon) return (mon and mon.hp) or 0 end
local function maxHp(mon) return (mon and (mon.maxHp or (mon.stats and mon.stats.hp))) or 1 end
local function hits(total, per)
  if (per or 0) <= 0 then return math.huge end
  return math.max(1, math.ceil(total / per))
end

local function hasType(b, mon, t)
  local Identity = require(BASE .. "Identity")
  local id = Identity.state.typeId and Identity.state.typeId(t)
  for _, x in ipairs(b:battlerTypes(mon) or {}) do if x == id or x == t then return true end end
  return false
end

local function abilityAgainst(b, attacker, target)
  local Abilities = require(BASE .. "Abilities")
  local ok, a = pcall(Abilities.against, b, attacker, target)
  return ok and a or nil
end
local function heldOf(b, mon)
  local HeldItems = require(BASE .. "HeldItems")
  local ok, effect = pcall(HeldItems.held, b, mon)
  return ok and effect or nil
end

-- A trainer battle the layer reads: not wild, not the Battle Tower, not a
-- prebuilt roster.
function AiResidual.active(b)
  if type(b) ~= "table" or b.wild or not b.trainer then return false end
  if b.inBattleTowerBattle or b.trainer.memberId == "BATTLE_TOWER" or b.trainer.prebuilt then return false end
  return true
end

-- Does the player's ability (as the user meets it) turn this move round?
function AiResidual.backfires(b, def)
  local theirs = abilityAgainst(b, b.enemy, b.player)
  if def.effect == "EFFECT_LEECH_SEED" then
    return theirs == "MAGIC_GUARD" or hasType(b, b.player, "GRASS")
  end
  if AiResidual.POISON_BACKFIRES[theirs or ""] then return true end
  if theirs == "SYNCHRONIZE" and not b.enemy.status
      and not (hasType(b, b.enemy, "POISON") or hasType(b, b.enemy, "STEEL")) then
    return true
  end
  return false
end

-- Can the user stall while the damage runs?  `entry` is the move scored:
-- Toxic beside Leech Seed counts the other one.
function AiResidual.canStall(cart, entry)
  local b = cart.b
  for _, m in ipairs(cart.moves) do
    local e = m.def and m.def.effect
    if m ~= entry and e then
      if AiResidual.STALL_EFFECTS[e] then return true end
      if AiResidual.EFFECTS[e] and not (AiResidual.POISONS[e] and AiResidual.POISONS[entry.def.effect]) then
        return true
      end
    end
  end
  local item = heldOf(b, b.enemy)
  if item == "HELD_LEFTOVERS" then return true end
  if item == "HELD_BLACK_SLUDGE" and hasType(b, b.enemy, "POISON") then return true end
  return false
end

-- The hits the user takes from the player's threat (shown and assumed).
function AiResidual.hitsTaken(Ai, b)
  local AiSharp = require(BASE .. "AiSharp")
  local ok, threat = pcall(AiSharp.threat, Ai, b, b.enemy, true)
  if not ok or (threat or 0) <= 0 then return AiResidual.UNKNOWN_HITS end
  return hits(hp(b.enemy), threat)
end

-- The change to a residual move's score (positive discourages).
function AiResidual.delta(Ai, cart, entry)
  local b, def = cart.b, entry.def
  if AiResidual.backfires(b, def) then return Ai.DISMISS end
  local stall = AiResidual.canStall(cart, entry)
  local ko = hits(hp(b.player), cart.best)
  if ko <= 2 then return AiResidual.KO_2 end
  if ko == 3 then return stall and AiResidual.KO_3_STALL or AiResidual.KO_3 end
  local taken = AiResidual.hitsTaken(Ai, b)
  if taken <= 2 and not stall then return AiResidual.FRAIL end
  if stall and taken >= 3 then return AiResidual.WALL end
  if stall or taken >= AiResidual.BULKY_HITS then return AiResidual.BULKY end
  return 0
end

-- Is the player's Pokemon losing HP to a residual the user set?
function AiResidual.playerDraining(b)
  local status = b.player and b.player.status
  if status == "toxic" or status == "poison" then return true end
  return b:volatile(b.player).leechSeed and true or false
end

-- DIFFICULTY Hard and Ultra: the follow-up once the residual is on.
function AiResidual.follow(Ai, cart, entry)
  local b, e = cart.b, entry.def.effect
  if not (Ai.sharp and Ai.sharp.active and Ai.sharp.active(b)) then return 0 end
  if not AiResidual.playerDraining(b) then return 0 end
  local enemy = b.enemy
  if AiResidual.HEAL_EFFECTS[e] then
    if hp(enemy) * 3 < maxHp(enemy) * 2 then return AiResidual.FOLLOW_HEAL end
    return 0
  end
  if e == "EFFECT_PROTECT" then
    if (b:volatile(enemy).protectCount or 0) > 0 then return 0 end
    return AiResidual.FOLLOW_PROTECT
  end
  if e == "EFFECT_SUBSTITUTE" then
    if (b:volatile(enemy).substitute or 0) > 0 or not Ai.aboveHalf(enemy) then return 0 end
    return AiResidual.FOLLOW_SUB
  end
  return 0
end

function AiResidual.score(Ai, cart, entry, score)
  if not (cart and entry and entry.def and AiResidual.active(cart.b)) then return score end
  if AiResidual.EFFECTS[entry.def.effect] then
    st.stats.scored = st.stats.scored + 1
    return score + AiResidual.delta(Ai, cart, entry)
  end
  local d = AiResidual.follow(Ai, cart, entry)
  if d ~= 0 then st.stats.followed = st.stats.followed + 1 end
  return score + d
end

-- The `ai_classes` record: no flag, so it runs for every class with an AI
-- word, after the ten.
function AiResidual.record(Ai)
  return { kind = "layer",
    score = function(view, _, score)
      local cart = Ai.board(view)
      local entry = cart and view.move and cart.byId[view.move.id]
      if not (cart and entry and entry.def) then return score end
      return AiResidual.score(Ai, cart, entry, score)
    end }
end

function AiResidual.apply(mod, Ai, Log)
  local registry = mod.content and mod.content.ai_classes
  if not registry then return false end
  local exists = registry.get and registry:get("RESIDUAL") ~= nil
  local ok, err = pcall(exists and registry.override or registry.register, registry, "RESIDUAL",
    AiResidual.record(Ai))
  if not ok then
    if Log then Log.say("ai: RESIDUAL refused: %s", tostring(err)) end
    return false
  end
  if Log then Log.say("ai: Toxic, Poison and Leech Seed scored by the damage race") end
  return true
end

return AiResidual
