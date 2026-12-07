-- A sleep clause, and no hammering a move that fails, in the trainer AI.
-- None of this is Polished's.
--
-- The second AI audit (docs/dev/ai-trainers-difficulty-plan.md, PR 3): Hard
-- used a sleep move on 61% of its chances and on every fresh Pokemon of the
-- player (Psychic Greg 16 in one battle, Eusine 12; 43 battles of the 984
-- with four or more), and Hypnosis, which misses one time in three, was
-- used again and again, at a quarter HP too.  One `ai_classes` layer,
-- CLAUSE (no flag: every trainer class, every DIFFICULTY; not a wild
-- battle, the Battle Tower or a prebuilt roster):
--
--   * The sleep clause: while one of the player's Pokemon sleeps from a move
--     of the trainer's, a sleep move on another is dismissed.  Rest's own
--     sleep does not count, nor a Pokemon that woke up or fainted.
--   * Once is enough (gpicart, 2026-12-01): a Pokemon of the player's the
--     trainer already put to sleep and that woke up (or was cured) is not
--     put to sleep again: a sleep move on it is dismissed.  With the
--     switching simulated player Hard still had 28 battles with four or more
--     sleep moves, the same Pokemon slept again each time it woke.
--   * A status move that missed or failed twice in a row from the same
--     Pokemon is discouraged (+4) until that Pokemon uses another move or
--     it works.  The plan said +2; on Hard a sleep move starts at -4 against
--     the plain attacks (AiValue's SLEEP, Polished's Dream Eater rule), so
--     +2 still left it level with them or ahead (Falkner's Hypnosis missed
--     three turns running).
--   * A sleep move at a quarter HP or less is discouraged (+2) when the
--     enemy is the slower one (a tie counts as slower): the player's next
--     hit lands before the target falls asleep.
--   * Sucker Punch after the player's status move: +4 once that Pokemon of
--     the player's made it fail, +2 before that on Hard and Ultra
--     (gpicart's playtest, 2026-12-03: Erika's Victreebel's Sucker Punch
--     failed into Swords Dance turn after turn).
--   * A move that fails for sure (Ai.surelyFails: Thunder Wave into a
--     Ground type, a status move on a Pokemon with a status, one its
--     ability, type, item or Substitute blocks, an attack it is immune to)
--     goes below every move of the set that may work (+SURE_FAIL)
--     (gpicart's playtest, 2026-12-02: a Raichu used Thunder Wave on a
--     Fire/Ground Typhlosion).  The other layers dismiss such a move once
--     (+10), but when the rest of the set is dismissed too (its Electric
--     attacks into the same Ground type, Agility when already faster) the
--     sure failure could still come out lowest.  When every move fails
--     nothing changes: Ai.stuckSwitch sends in another Pokemon if one
--     can do something.
--
-- What it reads comes from the battle (AiClause.note, after every move):
-- which of the player's Pokemon the trainer put to sleep, and each enemy
-- Pokemon's run of failed status moves.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")

local AiClause = {}

local function set(list)
  local out = {}
  for _, v in ipairs(list) do out[v] = true end
  return out
end

AiClause.SLEEP_EFFECTS = set({ "EFFECT_SLEEP" })
AiClause.SLEEP_MOVES = set({ "YAWN", "DARK_VOID" })
AiClause.FAILS = 2
AiClause.REPEAT, AiClause.SLOW_SLEEP = 4, 2
AiClause.SURE_FAIL = 30
AiClause.SUCKER_GUESS = 2

AiClause.state = { stats = { clause = 0, repeats = 0, slow = 0, sureFail = 0 } }
local st = AiClause.state

local function hp(mon) return (mon and mon.hp) or 0 end
local function maxHp(mon) return (mon and (mon.maxHp or (mon.stats and mon.stats.hp))) or 1 end

-- A trainer battle the layer reads: not wild, not the Battle Tower, not a
-- prebuilt roster.
function AiClause.active(b)
  if type(b) ~= "table" or b.wild or not b.trainer then return false end
  if b.inBattleTowerBattle or b.trainer.memberId == "BATTLE_TOWER" or b.trainer.prebuilt then return false end
  return true
end

function AiClause.isSleep(id, def)
  return (def and AiClause.SLEEP_EFFECTS[def.effect]) or AiClause.SLEEP_MOVES[id] or false
end

-- ------------------------------------------------------------ the record
-- After a move: `before` is the target's status before it.
function AiClause.note(b, attacker, defender, moveId, before)
  if not AiClause.active(b) or attacker ~= b.enemy then return end
  -- The trainer put a Pokemon of the player's to sleep.
  if defender and defender == b.player and before ~= "sleep" and defender.status == "sleep" then
    b.cartSleptByEnemy = b.cartSleptByEnemy or {}
    b.cartSleptByEnemy[defender] = true
  end
  local def = b:moveDef(moveId)
  if not def then return end
  local v = b:volatile(attacker)
  -- Sucker Punch: the player's Pokemon that made it fail (a status move).
  if def.effect == "EFFECT_SUCKER_PUNCH" and defender == b.player then
    b.cartSuckerBaited = b.cartSuckerBaited or {}
    b.cartSuckerBaited[defender] = (b.moveEvent ~= nil and b.moveEvent.missed == true) or nil
  end
  if (def.power or 0) > 0 then
    v.cartFailRun = nil
    return
  end
  local failed = b.moveEvent ~= nil and b.moveEvent.missed == true
  local run = v.cartFailRun
  if not failed then
    v.cartFailRun = nil
  elseif run and run.id == moveId then
    run.n = run.n + 1
  else
    v.cartFailRun = { id = moveId, n = 1 }
  end
end

-- Does another Pokemon of the player's sleep from the trainer's move?
function AiClause.clauseHolds(b)
  local slept = b.cartSleptByEnemy
  if not slept then return false end
  for mon in pairs(slept) do
    if mon ~= b.player and hp(mon) > 0 and mon.status == "sleep" then return true end
  end
  return false
end

-- Did the trainer put the player's Pokemon out to sleep before, and is it
-- awake now?
function AiClause.sleptBefore(b)
  local slept = b.cartSleptByEnemy
  return slept ~= nil and slept[b.player] == true and b.player.status ~= "sleep"
end

-- Does `entry` fail for sure while another move of the set may work?
-- Each move is tested once per choice (cart.sureFails).
function AiClause.sureFail(Ai, cart, entry)
  local b = cart.b
  local fails = cart.sureFails
  if not fails then
    fails = { works = false }
    for _, m in ipairs(cart.moves or {}) do
      if m.def then
        local ok, f = pcall(Ai.surelyFails, b, b.enemy, m.def, m.id)
        fails[m] = ok and f or false
        if not fails[m] then fails.works = true end
      end
    end
    cart.sureFails = fails
  end
  return fails[entry] == true and fails.works
end

-- Sucker Punch fails when the target picks a status move.  The player's
-- last move a status move: +REPEAT when this Pokemon of the player's
-- already made it fail (every DIFFICULTY), +SUCKER_GUESS before that on
-- Hard and Ultra (a set-up move is likely to come again).
function AiClause.lastWasStatus(b)
  local last = b:volatile(b.player).lastMove
  local def = last and b:moveDef(last)
  return def ~= nil and (def.power or 0) <= 0
end
function AiClause.sucker(Ai, b)
  if not AiClause.lastWasStatus(b) then return 0 end
  if b.cartSuckerBaited and b.cartSuckerBaited[b.player] then
    st.stats.sucker = (st.stats.sucker or 0) + 1
    return AiClause.REPEAT
  end
  if Ai.sharp and Ai.sharp.active and Ai.sharp.active(b) then return AiClause.SUCKER_GUESS end
  return 0
end

-- ------------------------------------------------------------ the layer
-- The change for `entry` (0 for none).
function AiClause.delta(Ai, cart, entry)
  local b, def = cart.b, entry.def
  if AiClause.sureFail(Ai, cart, entry) then
    st.stats.sureFail = st.stats.sureFail + 1
    return AiClause.SURE_FAIL
  end
  if def.effect == "EFFECT_SUCKER_PUNCH" then return AiClause.sucker(Ai, b) end
  if (def.power or 0) > 0 then return 0 end
  local d = 0
  local sleep = AiClause.isSleep(entry.id, def)
  if sleep and (AiClause.clauseHolds(b) or AiClause.sleptBefore(b)) then
    st.stats.clause = st.stats.clause + 1
    return Ai.DISMISS
  end
  local run = b:volatile(b.enemy).cartFailRun
  if run and run.id == entry.id and run.n >= AiClause.FAILS then
    st.stats.repeats = st.stats.repeats + 1
    d = d + AiClause.REPEAT
  end
  if sleep and hp(b.enemy) * 4 <= maxHp(b.enemy) and not Ai.enemyFaster(b) then
    st.stats.slow = st.stats.slow + 1
    d = d + AiClause.SLOW_SLEEP
  end
  return d
end

function AiClause.score(Ai, cart, entry, score)
  if not (cart and entry and entry.def and AiClause.active(cart.b)) then return score end
  return score + AiClause.delta(Ai, cart, entry)
end

function AiClause.record(Ai)
  return { kind = "layer",
    score = function(view, _, score)
      local cart = Ai.board(view)
      local entry = cart and view.move and cart.byId[view.move.id]
      if not (cart and entry and entry.def) then return score end
      return AiClause.score(Ai, cart, entry, score)
    end }
end

-- Battle:useMove, wrapped: the record after each move the trainer's
-- Pokemon makes on its own (not one Sleep Talk or Metronome called).
function AiClause.patchUseMove(Battle)
  if Battle.cartClausePatched then return end
  Battle.cartClausePatched = true
  local useMove = Patch.original(Battle, "useMove")
  Patch.wrap(Battle, "useMove", function(self, attacker, defender, moveId, ...)
    local top = (self.copyDepth or 0) == 0
    local before = defender and defender.status
    useMove(self, attacker, defender, moveId, ...)
    if top then
      local ok, err = pcall(AiClause.note, self, attacker, defender, moveId, before)
      if not ok then error(err, 0) end
    end
  end)
end

function AiClause.apply(mod, Ai, Log)
  local okBattle, Battle = Patch.require("src.battle.gen2.Battle")
  if okBattle and type(Battle) == "table" then AiClause.patchUseMove(Battle) end
  local registry = mod.content and mod.content.ai_classes
  if not registry then return false end
  local exists = registry.get and registry:get("CLAUSE") ~= nil
  local ok, err = pcall(exists and registry.override or registry.register, registry, "CLAUSE",
    AiClause.record(Ai))
  if not ok then
    if Log then Log.say("ai: CLAUSE refused: %s", tostring(err)) end
    return false
  end
  if Log then Log.say("ai: a sleep clause; a status move that keeps failing or fails for sure is put down") end
  return true
end

return AiClause
