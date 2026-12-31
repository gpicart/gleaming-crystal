-- Status and stat moves with a reason, on DIFFICULTY Hard and Ultra
-- (docs/dev/battle-ai-audit-plan.md, PR 2).  None of this is Polished's.
--
-- The audit (1,966 battles) found Hard's status moves chosen by ties and
-- first-turn rules: Swagger was Hard's most used status move (it shared
-- Attract's rule: every fresh player Pokemon), Leer and Growl came on the
-- first turn of every player Pokemon, Defense Curl scored like Swords
-- Dance, a status move without a rule tied the best attack (sleep used in
-- 30% of its chances, Will-O-Wisp at 15% HP), and Rest came at 63% HP.
--
-- One `ai_classes` layer, VALUE (no flag: every class with an AI word,
-- after the ten), a no-op off Hard and Ultra and outside trainer battles
-- (not the Battle Tower or a prebuilt roster).  It reads what AiResidual
-- reads: the user's best attack (the board's damage) and the hits it
-- takes (AiSharp.threat: the shown moves and the assumed STAB, maximum
-- roll).
--
--   * Swagger: -1 against a special attacker (Sp. Atk above Attack) that
--     is not confused, when the user takes three hits or more; +2
--     otherwise.  (Ai.lua's AI_Smart rule for it steps aside on Hard.)
--   * Sleep on a target with no status: -2 unless the user is knocked out
--     before it acts.  Burn: -1 against a physical attacker, +1 against a
--     special one.
--   * Low HP: at a third of the HP or less, with the next hit knocking the
--     user out, a status move that does not stop that hit gets +2.  Sleep
--     and paralysis from a faster user, Protect, Detect, Endure and
--     Substitute stop it; a heal from a faster user does too.
--   * Rest above half HP: +2 unless the set has Sleep Talk.
--   * Spikes and Toxic Spikes: -2 on the user's first turn when the player
--     has three Pokemon or more and the user takes two hits or more; +2
--     when the player has two or fewer.
--   * Belly Drum: dismissed when the player moves first and its shown or
--     assumed hit leaves the user at half HP or less (it would fail).
--
-- Through Ai.value (AI_Setup's seam, read in Ai.lua and AiSharp.lua):
--
--   * down(cart, entry): a stat-down move follows the damage race instead
--     of the player's first turn: -2 when the user takes three hits or
--     more, its best attack needs more than two, the stat is above -2 and
--     the stat matters (Attack against a physical attacker, Sp. Atk against
--     a special one, Defense or Sp. Def on the side of the user's best
--     attack, Speed against a faster player); +2 otherwise.  Accuracy and
--     evasion drops keep Polished's rule until the stat is at -2; from there
--     they are dismissed while an attack does damage (no Flash turn after
--     turn).  PUNISH's exemption comes first.
--   * defensive(cart, entry): a Defense-only or Sp. Def-only boost passes
--     AiSharp.setup only when the player's strongest threat is on that
--     side.
local MODULE = ...
local BASE = MODULE and MODULE:match("^(.-)[^%.]+$") or "cart.runtime.battle."

local AiValue = {}

local function set(list)
  local out = {}
  for _, v in ipairs(list) do out[v] = true end
  return out
end

AiValue.SWAGGER_YES, AiValue.SWAGGER_NO = -1, 2
AiValue.SLEEP, AiValue.BURN = -2, 1
AiValue.LOW, AiValue.REST, AiValue.HAZARD = 2, 2, 2
AiValue.DOWN_YES, AiValue.DOWN_NO = -2, 2
AiValue.DOWN_FLOOR = -2
AiValue.HAZARD_TARGETS = 3

-- The stat a status stat-down lowers (the race reads these; accuracy and
-- evasion have SPENT_STATS).
AiValue.DOWN_STATS = {
  EFFECT_ATTACK_DOWN = "attack", EFFECT_ATTACK_DOWN_2 = "attack",
  EFFECT_DEFENSE_DOWN = "defense", EFFECT_DEFENSE_DOWN_2 = "defense",
  EFFECT_SPEED_DOWN = "speed", EFFECT_SPEED_DOWN_2 = "speed",
  EFFECT_SP_ATK_DOWN = "specialAttack", EFFECT_SP_ATK_DOWN_2 = "specialAttack",
  EFFECT_SP_DEF_DOWN = "specialDefense", EFFECT_SP_DEF_DOWN_2 = "specialDefense",
}
-- The drops that only keep Polished's rule down to DOWN_FLOOR.
AiValue.SPENT_STATS = {
  EFFECT_ACCURACY_DOWN = "accuracy", EFFECT_ACCURACY_DOWN_2 = "accuracy",
  EFFECT_EVASION_DOWN = "evasion", EFFECT_EVASION_DOWN_2 = "evasion",
}
-- Boosts that only raise a defence.
AiValue.DEFENSIVE = {
  EFFECT_DEFENSE_UP = "physical", EFFECT_DEFENSE_UP_2 = "physical",
  EFFECT_SP_DEF_UP = "special", EFFECT_SP_DEF_UP_2 = "special",
  EFFECT_DEFENSE_CURL = "physical",
}
AiValue.HAZARDS = set({ "EFFECT_SPIKES", "EFFECT_TOXIC_SPIKES" })
-- Status moves that stop the next hit whatever the speed.
AiValue.STOPS_HIT = set({ "EFFECT_PROTECT", "EFFECT_ENDURE", "EFFECT_SUBSTITUTE" })
AiValue.HEALS = set({ "EFFECT_HEAL", "EFFECT_ROOST", "EFFECT_HEALING_LIGHT" })

AiValue.state = { stats = { scored = 0, down = 0, defensive = 0 } }
local st = AiValue.state

local function hp(mon) return (mon and mon.hp) or 0 end
local function maxHp(mon) return (mon and (mon.maxHp or (mon.stats and mon.stats.hp))) or 1 end
local function hits(total, per)
  if (per or 0) <= 0 then return math.huge end
  return math.max(1, math.ceil(total / per))
end
local function alive(mon) return mon ~= nil and hp(mon) > 0 and not mon.isEgg end

local function sharp() return require(BASE .. "AiSharp") end
local function residual() return require(BASE .. "AiResidual") end

-- A trainer battle on Hard or Ultra, not the Battle Tower or a prebuilt
-- roster.
function AiValue.active(b)
  return residual().active(b) and sharp().hard(b.save)
end

-- Is the player's Pokemon a special attacker (Sp. Atk above Attack, as
-- AiSharp.assumedMoves reads it)?
function AiValue.playerSpecial(b)
  local s = b.player and b.player.stats or {}
  return (s.specialAttack or 0) > (s.attack or 0)
end

-- The facts every rule reads, once per board.
function AiValue.facts(Ai, cart)
  if cart.value then return cart.value end
  local b = cart.b
  local S = sharp()
  local threat, koPriority = S.threat(Ai, b, b.enemy, true)
  local f = { threat = threat or 0, koPriority = koPriority }
  f.taken = (f.threat > 0) and hits(hp(b.enemy), f.threat) or residual().UNKNOWN_HITS
  f.toKo = hits(hp(b.player), cart.best)
  f.special = AiValue.playerSpecial(b)
  f.faster = Ai.enemyFaster(b)
  cart.value = f
  return f
end

-- Is the user knocked out before `def` acts?
function AiValue.koFirst(Ai, cart, def)
  local f = AiValue.facts(Ai, cart)
  if f.koPriority == nil then return false end
  return sharp().playerFirst(Ai, cart.b, def, f.koPriority)
end

-- The side of the player's strongest threat (shown and assumed), or nil.
function AiValue.threatSide(Ai, b)
  local S = sharp()
  local list = S.shownMoves(b)
  for _, m in ipairs(S.assumedMoves(Ai, b)) do list[#list + 1] = m end
  local best, side = 0, nil
  for _, m in ipairs(list) do
    if (m.def.power or 0) > 0 then
      local ok, d = pcall(Ai.damage, b, b.player, b.enemy, m.def, m.id)
      d = ok and d or 0
      if d > best then best, side = d, Ai.categoryOf(m.id, m.def) end
    end
  end
  return side
end

local function playerLeft(b)
  local n = 0
  for _, mon in ipairs(b.party or {}) do if alive(mon) then n = n + 1 end end
  return n
end

local function hasEffect(cart, effect)
  for _, m in ipairs(cart.moves) do if m.def and m.def.effect == effect then return true end end
  return false
end

function AiValue.swagger(Ai, cart)
  local b = cart.b
  local f = AiValue.facts(Ai, cart)
  if f.special and b:volatile(b.player).confuseCount == nil and f.taken >= 3 then return AiValue.SWAGGER_YES end
  return AiValue.SWAGGER_NO
end

-- Does `def` stop the hit that knocks the user out?
function AiValue.stopsHit(Ai, cart, def)
  local e = def.effect
  if AiValue.STOPS_HIT[e] then return true end
  local f = AiValue.facts(Ai, cart)
  if not f.faster then return false end
  if e == "EFFECT_SLEEP" or e == "EFFECT_PARALYZE" then return true end
  if AiValue.HEALS[e] then return true end
  return false
end

-- Spikes and Toxic Spikes by the player's Pokemon left; Belly Drum that a
-- faster hit would make fail.
function AiValue.field(Ai, cart, def)
  local b = cart.b
  local f = AiValue.facts(Ai, cart)
  if def.effect == "EFFECT_BELLY_DRUM" then
    if sharp().playerFirst(Ai, b, def, 0) and hp(b.enemy) - f.threat <= math.floor(maxHp(b.enemy) / 2) then
      return Ai.DISMISS
    end
    return 0
  end
  local left = playerLeft(b)
  if left <= 2 then return AiValue.HAZARD end
  if Ai.enemyTurns(b) == 0 and left >= AiValue.HAZARD_TARGETS and f.taken >= 2 then return -AiValue.HAZARD end
  return 0
end

-- The change to a status move's score (0 for none).
function AiValue.delta(Ai, cart, entry)
  local b, def = cart.b, entry.def
  if (def.power or 0) > 0 then return 0 end
  local e = def.effect
  local d = 0
  local f = AiValue.facts(Ai, cart)
  if e == "EFFECT_SWAGGER" then
    d = d + AiValue.swagger(Ai, cart)
  elseif e == "EFFECT_SLEEP" and not b.player.status then
    if not AiValue.koFirst(Ai, cart, def) then d = d + AiValue.SLEEP end
  elseif e == "EFFECT_BURN" and not b.player.status then
    d = d + (f.special and AiValue.BURN or -AiValue.BURN)
  elseif e == "EFFECT_HEAL" and entry.id == "REST" then
    if Ai.aboveHalf(b.enemy) and not hasEffect(cart, "EFFECT_SLEEP_TALK") then d = d + AiValue.REST end
  elseif AiValue.HAZARDS[e] or e == "EFFECT_BELLY_DRUM" then
    d = d + AiValue.field(Ai, cart, def)
  end
  -- Low HP: the next hit knocks the user out.
  if hp(b.enemy) <= Ai.third(b.enemy) and f.threat >= hp(b.enemy) and not AiValue.stopsHit(Ai, cart, def) then
    d = d + AiValue.LOW
  end
  return d
end

function AiValue.score(Ai, cart, entry, score)
  if not (cart and entry and entry.def and AiValue.active(cart.b)) then return score end
  local d = AiValue.delta(Ai, cart, entry)
  if d ~= 0 then st.stats.scored = st.stats.scored + 1 end
  return score + d
end

local function playerStage(b, stat)
  local stages = (b.stages and b.stages[b.sideOf and b:sideOf(b.player) or "player"]) or {}
  return stages[stat] or 0
end

-- An accuracy or evasion drop that has done what it can: the stat is at
-- DOWN_FLOOR already and an attack does damage.
function AiValue.spentDrop(cart, entry)
  local stat = AiValue.SPENT_STATS[entry.def.effect]
  return stat ~= nil and playerStage(cart.b, stat) <= AiValue.DOWN_FLOOR and (cart.best or 0) > 0
end

-- AI_Setup's "down" arm on Hard (Ai.value.down): the change, or nil to
-- keep Polished's rule.
function AiValue.down(cart, entry)
  local Ai = st.Ai
  if not (Ai and cart and entry and entry.def and AiValue.active(cart.b)) then return nil end
  if AiValue.spentDrop(cart, entry) then return Ai.DISMISS end
  local stat = AiValue.DOWN_STATS[entry.def.effect]
  if not stat then return nil end
  local b = cart.b
  local f = AiValue.facts(Ai, cart)
  local matters
  if stat == "attack" then matters = not f.special
  elseif stat == "specialAttack" then matters = f.special
  elseif stat == "speed" then matters = not f.faster
  else
    local bestEntry = cart.bestIndex and cart.moves[cart.bestIndex]
    local side = bestEntry and Ai.categoryOf(bestEntry.id, bestEntry.def)
    matters = (stat == "defense" and side == "physical") or (stat == "specialDefense" and side == "special")
  end
  st.stats.down = st.stats.down + 1
  if matters and f.taken >= 3 and f.toKo > 2 and playerStage(b, stat) > AiValue.DOWN_FLOOR then
    return AiValue.DOWN_YES
  end
  return AiValue.DOWN_NO
end

-- AiSharp.setup's extra test for a defence-only boost: true when it may
-- pass (not one, or the threat is on its side).
function AiValue.defensive(cart, entry)
  local Ai = st.Ai
  if not (Ai and cart and entry and entry.def and AiValue.active(cart.b)) then return true end
  local side = AiValue.DEFENSIVE[entry.def.effect]
  if not side then return true end
  if entry.def.effect == "EFFECT_DEFENSE_CURL" and hasEffect(cart, "EFFECT_ROLLOUT") then return true end
  st.stats.defensive = st.stats.defensive + 1
  return AiValue.threatSide(Ai, cart.b) == side
end

function AiValue.record(Ai)
  return { kind = "layer",
    score = function(view, _, score)
      local cart = Ai.board(view)
      local entry = cart and view.move and cart.byId[view.move.id]
      if not (cart and entry and entry.def) then return score end
      return AiValue.score(Ai, cart, entry, score)
    end }
end

function AiValue.install(Ai)
  st.Ai = Ai
  Ai.value = { down = AiValue.down, defensive = AiValue.defensive, active = AiValue.active }
end

function AiValue.apply(mod, Ai, Log)
  AiValue.install(Ai)
  local registry = mod.content and mod.content.ai_classes
  if not registry then return false end
  local exists = registry.get and registry:get("VALUE") ~= nil
  local ok, err = pcall(exists and registry.override or registry.register, registry, "VALUE", AiValue.record(Ai))
  if not ok then
    if Log then Log.say("ai: VALUE refused: %s", tostring(err)) end
    return false
  end
  if Log then Log.say("ai: Hard's status and stat moves scored with a reason") end
  return true
end

return AiValue
