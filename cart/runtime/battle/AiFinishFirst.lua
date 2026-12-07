-- Finish before healing, in the trainer AI.  None of this is Polished's.
--
-- The second AI audit (docs/dev/ai-trainers-difficulty-plan.md, PR 1):
-- Polished's AI_TryItem reads the HP and never the damage, so a trainer
-- used a potion with a move in hand that knocked the player's Pokemon out
-- (43 times on Normal, 80 on Hard, 73 on Ultra over the 984 trainers) and
-- switched out in the same spot (14 and 24).  Every DIFFICULTY, trainer
-- battles only (not the Battle Tower or a prebuilt roster):
--
--   * Finish first (AiFinishFirst.finishes, read by Ai.tryItem and
--     Ai.maybeSwitch): when a usable attack knocks the player's Pokemon
--     out at the minimum roll (85%, AiSharp's lethal reading), the trainer
--     uses no item and makes no voluntary switch.  Unless the player moves
--     first and a move it has SHOWN knocks the enemy out at the maximum
--     roll: then only a knock-out that goes first (priority, or speed) keeps
--     it in; with none, the switch is decided as before, and a healing item
--     only when the healed HP outlasts that knock-out (AiFinishFirst.outlasts;
--     else it attacks and hopes for a miss).  An
--     enemy asleep or frozen cannot attack, so it never finishes.  The
--     nothing-works switch and Perish Song's are not voluntary.
--   * A healing item needs danger (AiFinishFirst.inDanger): at or under
--     half HP, and the player's best damage (AiSharp.threat: the shown
--     moves and the assumed STAB, maximum roll) takes what is left in two
--     hits or fewer.  A Full Restore's status cure keeps its rule; Full
--     Heal and the X items keep theirs.
--   * DIFFICULTY Normal at a quarter HP or less (the LOWHP layer, no flag):
--     a stat-down or a set-up move is discouraged (+2), and a healing move
--     is discouraged (+2) unless it heals more than the player's last hit
--     took (its best damage when its last move was no attack).  Hard and
--     Ultra read the damage race already (AiValue.lua).
local MODULE = ...
local BASE = MODULE and MODULE:match("^(.-)[^%.]+$") or "cart.runtime.battle."

local AiFinishFirst = {}

AiFinishFirst.MIN_ROLL = 85
AiFinishFirst.LOW = 2

AiFinishFirst.state = { stats = { kept = 0, noHeal = 0, low = 0 } }
local st = AiFinishFirst.state

local function hp(mon) return (mon and mon.hp) or 0 end
local function maxHp(mon) return (mon and (mon.maxHp or (mon.stats and mon.stats.hp))) or 1 end
local function sharp() return require(BASE .. "AiSharp") end

local function set(list)
  local out = {}
  for _, v in ipairs(list) do out[v] = true end
  return out
end
AiFinishFirst.HEALS = set({ "EFFECT_HEAL", "EFFECT_ROOST", "EFFECT_HEALING_LIGHT" })

-- A trainer battle the rules read: not wild, not the Battle Tower, not a
-- prebuilt roster.
function AiFinishFirst.active(b)
  if type(b) ~= "table" or b.wild or not b.trainer then return false end
  if b.inBattleTowerBattle or b.trainer.memberId == "BATTLE_TOWER" or b.trainer.prebuilt then return false end
  return true
end

-- The enemy's usable attacks that knock the player's Pokemon out at the
-- minimum roll, as { id, def } rows.
function AiFinishFirst.koMoves(Ai, b)
  local out = {}
  local e, p = b.enemy, b.player
  if not (e and p) or hp(p) <= 0 then return out end
  for _, move in ipairs(e.moves or {}) do
    local id = type(move) == "table" and move.id or move
    local usable = (type(move) ~= "table" or (move.pp or 1) > 0)
      and not (b.moveDisabled and b:moveDisabled(e, id))
    local def = id and usable and b:moveDef(id)
    if def and (def.power or 0) > 0 then
      local okM, x = pcall(Ai.matchup, b, e, p, def, id)
      local okD, d = pcall(Ai.damage, b, e, p, def, id)
      if okM and okD and (x or 10) > 0
          and math.floor((d or 0) * AiFinishFirst.MIN_ROLL / 100) >= hp(p) then
        out[#out + 1] = { id = id, def = def }
      end
    end
  end
  return out
end

-- Does the enemy finish the player's Pokemon this turn rather than heal
-- or switch?
function AiFinishFirst.finishes(Ai, b)
  if not AiFinishFirst.active(b) then return false end
  local e = b.enemy
  if not e or e.status == "sleep" or e.status == "freeze" then return false end
  local kos = AiFinishFirst.koMoves(Ai, b)
  if #kos == 0 then return false end
  local S = sharp()
  -- A shown move of the player knocks the enemy out (maximum roll).
  local okT, _, koPriority = pcall(S.threat, Ai, b, e, false)
  if okT and koPriority ~= nil then
    for _, m in ipairs(kos) do
      local okF, playerFirst = pcall(S.playerFirst, Ai, b, m.def, koPriority)
      if okF and not playerFirst then
        st.stats.kept = st.stats.kept + 1
        return true
      end
    end
    return false
  end
  st.stats.kept = st.stats.kept + 1
  return true
end

-- With a knock-out in hand but the player first (finishes said no): is
-- the healing item `id` worth the turn?  Only when the healed HP outlasts
-- the player's shown knock-out (maximum roll); else the enemy attacks and
-- hopes for a miss.  Always with no knock-out in hand.
function AiFinishFirst.outlasts(Ai, b, id)
  if not AiFinishFirst.active(b) then return true end
  if #AiFinishFirst.koMoves(Ai, b) == 0 then return true end
  local EngineAi = require("src.battle.gen2.Ai")
  local e = b.enemy
  local amount = (EngineAi.HEAL_ITEMS or {})[id] or math.huge
  local healed = math.min(maxHp(e), hp(e) + amount)
  local okT, threat = pcall(sharp().threat, Ai, b, e, false)
  if okT and healed > (threat or 0) then return true end
  st.stats.noHeal = st.stats.noHeal + 1
  return false
end

-- Is the enemy in danger enough for a healing item?
function AiFinishFirst.inDanger(Ai, b)
  if not AiFinishFirst.active(b) then return true end
  local e = b.enemy
  if hp(e) * 2 > maxHp(e) then return false end
  local okT, threat = pcall(sharp().threat, Ai, b, e, true)
  if okT and (threat or 0) * 2 >= hp(e) then return true end
  st.stats.noHeal = st.stats.noHeal + 1
  return false
end

-- ------------------------------------------------- Normal at a quarter
-- How much a healing move gives back (its effect's share of the HP).
function AiFinishFirst.healAmount(b, entry)
  local e = b.enemy
  local full = maxHp(e)
  if entry.id == "REST" then return full - hp(e) end
  if entry.def.effect == "EFFECT_HEALING_LIGHT" then
    local okW, Abilities = pcall(require, BASE .. "Abilities")
    local w = okW and Abilities.weather and Abilities.weather(b)
    if w == "sun" then return math.floor(full * 2 / 3) end
    if w then return math.floor(full / 4) end
  end
  return math.floor(full / 2)
end

-- What the player's last hit took (its last move's damage), else its best
-- damage (shown and assumed).
function AiFinishFirst.lastHit(Ai, b)
  local last = b:volatile(b.player).lastMove
  local def = last and b:moveDef(last)
  if def and (def.power or 0) > 0 then
    local ok, d = pcall(Ai.damage, b, b.player, b.enemy, def, last)
    if ok and d then return d end
  end
  local okT, threat = pcall(sharp().threat, Ai, b, b.enemy, true)
  return okT and threat or 0
end

function AiFinishFirst.isDown(def)
  return (def.power or 0) <= 0 and tostring(def.effect or ""):match("^EFFECT_.*_DOWN") ~= nil
end

-- The LOWHP change for `entry` (0 for none).
function AiFinishFirst.lowDelta(Ai, cart, entry)
  local b, def = cart.b, entry.def
  if (def.power or 0) > 0 then return 0 end
  if hp(b.enemy) * 4 > maxHp(b.enemy) then return 0 end
  local S = sharp()
  if S.SETUP_STATS[def.effect] or AiFinishFirst.isDown(def) then return AiFinishFirst.LOW end
  if AiFinishFirst.HEALS[def.effect] then
    if AiFinishFirst.healAmount(b, entry) <= AiFinishFirst.lastHit(Ai, b) then return AiFinishFirst.LOW end
  end
  return 0
end

-- Normal only: a trainer battle off Hard and Ultra.
function AiFinishFirst.lowActive(b)
  return AiFinishFirst.active(b) and not sharp().hard(b.save)
end

function AiFinishFirst.lowScore(Ai, cart, entry, score)
  if not (cart and entry and entry.def and AiFinishFirst.lowActive(cart.b)) then return score end
  local d = AiFinishFirst.lowDelta(Ai, cart, entry)
  if d ~= 0 then st.stats.low = st.stats.low + 1 end
  return score + d
end

function AiFinishFirst.lowRecord(Ai)
  return { kind = "layer",
    score = function(view, _, score)
      local cart = Ai.board(view)
      local entry = cart and view.move and cart.byId[view.move.id]
      if not (cart and entry and entry.def) then return score end
      return AiFinishFirst.lowScore(Ai, cart, entry, score)
    end }
end

function AiFinishFirst.apply(mod, Ai, Log)
  Ai.finishFirst = AiFinishFirst
  local registry = mod.content and mod.content.ai_classes
  if not registry then return false end
  local exists = registry.get and registry:get("LOWHP") ~= nil
  local ok, err = pcall(exists and registry.override or registry.register, registry, "LOWHP",
    AiFinishFirst.lowRecord(Ai))
  if not ok then
    if Log then Log.say("ai: LOWHP refused: %s", tostring(err)) end
    return false
  end
  if Log then Log.say("ai: a knock-out before a potion or a switch; potions only in danger") end
  return true
end

return AiFinishFirst
