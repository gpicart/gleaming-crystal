-- Moves that cost the user its own Pokemon, and the boosts it built, in the
-- trainer AI.  None of this is Polished's.
--
-- gpicart's playtest (2026-11-30): Koga's Forretress and Weezing used
-- Explosion at full HP, and a Pokemon of his used Double Team four times
-- and then switched out, throwing the evasion away.
--
-- Why Explosion went off at full HP: the engine runs Explosion and
-- Self-Destruct as EFFECT_SELFDESTRUCT (Moves.ALIASES), so Polished's two
-- rules keyed on EFFECT_EXPLOSION (AI_Smart_Explosion, AI_Risky) never
-- matched, and AI_Aggressive took Explosion's 250 power for the strongest
-- attack.  On the battle AI report 68 of 76 Explosions on Normal and 16 of
-- 19 on Hard came at full HP.
--
-- One `ai_classes` layer, SACRIFICE (no flag: every trainer class, every
-- DIFFICULTY; not a wild battle, the Battle Tower or a prebuilt roster).
-- The user is "cornered" when
--   * it is at a third of its HP or less, or
--   * the player's threat (AiSharp.threat's moves: the shown ones and the
--     assumed STAB, maximum roll, less those it is immune to) knocks it
--     out this turn before it moves, or
--   * every other move it has fails for sure (Ai.surelyFails).
--
--   * Explosion, Self-Destruct, Memento, Healing Wish, Lunar Dance, Final
--     Gambit: dismissed unless cornered; dismissed with no bench while the
--     player has more than one Pokemon (the battle is lost on the spot).
--     Cornered: an attack that knocks the player out (the board's damage,
--     no roll) -> -5, +2 when another attack knocks out too; one that
--     takes half its HP -> -1; weaker -> +2.
--     Memento and the healing wishes -> -1.
--   * Destiny Bond works only when the user moves first and is then
--     knocked out: the player's threat knocks it out and the user is faster
--     -> -3; the player knocks it out first -> +3 (it never goes off);
--     otherwise dismissed unless cornered, and 0 when cornered.
--   * A Ghost's Curse at half HP or less (it faints from the cost): +3
--     unless cornered.
--   * Evasion moves (Double Team, Minimize...): from +2 evasion +2, from +4
--     dismissed.
--
-- And the switch (AiSacrifice.keepsBoosts, read by Ai.maybeSwitch): a
-- Pokemon with +2 or more in its stages (the sum of its raised stats)
-- stays in, unless every move fails, Perish Song is at one, or (Hard and
-- Ultra) a move the player has shown knocks it out first and its evasion
-- is under +2.
local MODULE = ...
local BASE = MODULE and MODULE:match("^(.-)[^%.]+$") or "cart.runtime.battle."

local AiSacrifice = {}

local function set(list)
  local out = {}
  for _, v in ipairs(list) do out[v] = true end
  return out
end

-- By effect (the engine's name and Polished's) and by move id, since a
-- move with no engine effect runs as EFFECT_NORMAL_HIT.
AiSacrifice.BOOM_EFFECTS = set({ "EFFECT_SELFDESTRUCT", "EFFECT_EXPLOSION" })
AiSacrifice.BOOM_MOVES = set({ "EXPLOSION", "SELFDESTRUCT", "SELF_DESTRUCT", "MISTY_EXPLOSION" })
AiSacrifice.FAINT_MOVES = set({ "MEMENTO", "HEALING_WISH", "LUNAR_DANCE" })
AiSacrifice.FAINT_EFFECTS = set({ "EFFECT_MEMENTO", "EFFECT_HEALING_WISH", "EFFECT_LUNAR_DANCE" })
AiSacrifice.GAMBIT_MOVES = set({ "FINAL_GAMBIT" })
AiSacrifice.EVASION_EFFECTS = set({ "EFFECT_EVASION_UP", "EFFECT_EVASION_UP_2", "EFFECT_MINIMIZE" })

AiSacrifice.KO, AiSacrifice.HEAVY, AiSacrifice.WEAK = -5, -1, 2
AiSacrifice.FAINT = -1
AiSacrifice.BOND_FIRST, AiSacrifice.BOND_LATE = -3, 3
AiSacrifice.CURSE_COST = 3
AiSacrifice.EVASION_SOFT, AiSacrifice.EVASION_HARD = 2, 4
AiSacrifice.EVASION_SOFT_DELTA = 2
-- The sum of raised stages that makes a Pokemon stay in.
AiSacrifice.KEEP_FROM = 2

AiSacrifice.state = { stats = { scored = 0, dismissed = 0, stayed = 0 } }
local st = AiSacrifice.state

local function hp(mon) return (mon and mon.hp) or 0 end
local function maxHp(mon) return (mon and (mon.maxHp or (mon.stats and mon.stats.hp))) or 1 end

local function sharp() return require(BASE .. "AiSharp") end

-- A trainer battle the layer reads: not wild, not the Battle Tower, not a
-- prebuilt roster.
function AiSacrifice.active(b)
  if type(b) ~= "table" or b.wild or not b.trainer then return false end
  if b.inBattleTowerBattle or b.trainer.memberId == "BATTLE_TOWER" or b.trainer.prebuilt then return false end
  return true
end

-- What kind of sacrifice `entry` is: "boom", "faint", "gambit", "bond",
-- "curse" (a Ghost's Curse that would faint the user), or nil.
function AiSacrifice.kind(Ai, b, entry)
  local def, id = entry.def, entry.id
  local effect = def and def.effect
  if AiSacrifice.BOOM_EFFECTS[effect] or AiSacrifice.BOOM_MOVES[id] then return "boom" end
  if AiSacrifice.FAINT_EFFECTS[effect] or AiSacrifice.FAINT_MOVES[id] then return "faint" end
  if AiSacrifice.GAMBIT_MOVES[id] then return "gambit" end
  if effect == "EFFECT_DESTINY_BOND" or id == "DESTINY_BOND" then return "bond" end
  if effect == "EFFECT_CURSE" and Ai.hasType and Ai.hasType(b, b.enemy, "GHOST")
      and hp(b.enemy) * 2 <= maxHp(b.enemy) then
    return "curse"
  end
  return nil
end

-- The player's threat to the user: does it knock it out this turn, and
-- does it move first against `def`?  AiSharp.threat's moves (shown and
-- assumed, maximum roll), less those the user is immune to (Levitate into
-- Earth Power, a Ghost against a Normal move).
function AiSacrifice.threatened(Ai, b, def)
  local S = sharp()
  local list = S.shownMoves(b)
  local okA, assumed = pcall(S.assumedMoves, Ai, b)
  if okA then for _, m in ipairs(assumed) do list[#list + 1] = m end end
  local koPriority
  for _, m in ipairs(list) do
    if (m.def.power or 0) > 0 then
      local okM, x = pcall(Ai.matchup, b, b.player, b.enemy, m.def, m.id)
      local okD, d = pcall(Ai.damage, b, b.player, b.enemy, m.def, m.id)
      if okM and x ~= 0 and okD and (d or 0) >= hp(b.enemy) then
        local p = m.def.priority or 0
        if koPriority == nil or p > koPriority then koPriority = p end
      end
    end
  end
  if koPriority == nil then return false, false end
  local okF, first = pcall(S.playerFirst, Ai, b, def, koPriority)
  return true, okF and first or false
end

-- Does every other usable move of the user fail for sure?
function AiSacrifice.othersFail(Ai, cart, entry)
  local b = cart.b
  local any = false
  for _, m in ipairs(cart.moves) do
    if m ~= entry and m.def then
      any = true
      local ok, fails = pcall(Ai.surelyFails, b, b.enemy, m.def, m.id)
      if not (ok and fails) then return false end
    end
  end
  return any
end

function AiSacrifice.cornered(Ai, cart, entry)
  local b = cart.b
  if hp(b.enemy) * 3 <= maxHp(b.enemy) then return true end
  local kos, first = AiSacrifice.threatened(Ai, b, entry.def)
  if kos and first then return true end
  return AiSacrifice.othersFail(Ai, cart, entry)
end

-- The change to a sacrifice's score (positive discourages), or nil when
-- `entry` is none.
function AiSacrifice.delta(Ai, cart, entry)
  local b = cart.b
  local kind = AiSacrifice.kind(Ai, b, entry)
  if not kind then return nil end
  if kind == "bond" then
    local kos, first = AiSacrifice.threatened(Ai, b, entry.def)
    if kos then return first and AiSacrifice.BOND_LATE or AiSacrifice.BOND_FIRST end
    if AiSacrifice.cornered(Ai, cart, entry) then return 0 end
    return Ai.DISMISS
  end
  if kind == "curse" then
    if AiSacrifice.cornered(Ai, cart, entry) then return 0 end
    return AiSacrifice.CURSE_COST
  end
  -- The user faints for sure: with no bench and the player on more than
  -- one Pokemon, that loses the battle.
  if not Ai.enemyHasBench(b) and not Ai.playerLastMon(b) then return Ai.DISMISS end
  if not AiSacrifice.cornered(Ai, cart, entry) then return Ai.DISMISS end
  if kind == "faint" then return AiSacrifice.FAINT end
  return AiSacrifice.boom(Ai, cart, entry, kind)
end

-- A cornered attack that faints the user: what it does to the player.
function AiSacrifice.boom(Ai, cart, entry, kind)
  local b = cart.b
  local damage = entry.damage or 0
  if kind == "gambit" then damage = hp(b.enemy) end
  if (entry.matchup or 10) == 0 then return Ai.DISMISS end
  if damage >= hp(b.player) then
    -- Another attack knocks out as well: that one, and the user lives.
    for _, m in ipairs(cart.moves) do
      if m ~= entry and m.def and (m.def.power or 0) > 0 and (m.matchup or 10) ~= 0
          and not AiSacrifice.kind(Ai, b, m) and (m.damage or 0) >= hp(b.player) then
        return AiSacrifice.WEAK
      end
    end
    return AiSacrifice.KO
  end
  if damage * 2 >= hp(b.player) then return AiSacrifice.HEAVY end
  return AiSacrifice.WEAK
end

-- Evasion moves past +2.
function AiSacrifice.evasionDelta(b, entry)
  if not AiSacrifice.EVASION_EFFECTS[entry.def.effect] then return 0 end
  local side = b.sideOf and b:sideOf(b.enemy) or "enemy"
  local evasion = ((b.stages and b.stages[side]) or {}).evasion or 0
  if evasion >= AiSacrifice.EVASION_HARD then return 10 end
  if evasion >= AiSacrifice.EVASION_SOFT then return AiSacrifice.EVASION_SOFT_DELTA end
  return 0
end

function AiSacrifice.score(Ai, cart, entry, score)
  if not (cart and entry and entry.def and AiSacrifice.active(cart.b)) then return score end
  local d = AiSacrifice.delta(Ai, cart, entry)
  if d == nil then d = AiSacrifice.evasionDelta(cart.b, entry) end
  if d ~= 0 then
    st.stats.scored = st.stats.scored + 1
    if d >= Ai.DISMISS then st.stats.dismissed = st.stats.dismissed + 1 end
  end
  return score + d
end

-- Is `entry` a sacrifice AI_Aggressive must not count as the strongest
-- attack?  (Explosion's 250 power made every other attack +1.)
function AiSacrifice.notStrongest(id, def)
  local effect = def and def.effect
  return AiSacrifice.BOOM_EFFECTS[effect] or AiSacrifice.BOOM_MOVES[id] or AiSacrifice.GAMBIT_MOVES[id] or false
end

-- ------------------------------------------------------------ the switch
-- The sum of the user's raised stages and its evasion.
local function raised(b)
  local side = b.sideOf and b:sideOf(b.enemy) or "enemy"
  local stages = (b.stages and b.stages[side]) or {}
  local n = 0
  for _, v in pairs(stages) do
    v = tonumber(v) or 0
    if v > 0 then n = n + v end
  end
  return n, stages.evasion or 0
end

-- Does the enemy stay in to keep its boosts?  Ai.maybeSwitch reads it
-- after the nothing-works switch.
function AiSacrifice.keepsBoosts(Ai, b)
  if not AiSacrifice.active(b) then return false end
  local n, evasion = raised(b)
  if n < AiSacrifice.KEEP_FROM then return false end
  if b:volatile(b.enemy).perish == 1 then return false end
  local S = sharp()
  if S.active(b) and evasion < AiSacrifice.EVASION_SOFT then
    -- A shown move (not an assumed one) knocks it out first: it may go.
    local ok, best, koPriority = pcall(S.threat, Ai, b, b.enemy, false)
    if ok and koPriority ~= nil and (best or 0) >= hp(b.enemy) then
      local slower = koPriority > 0 or not Ai.enemyFaster(b)
      if slower then return false end
    end
  end
  st.stats.stayed = st.stats.stayed + 1
  return true
end

-- ------------------------------------------------------- no ping-pong
-- gpicart's playtest (2026-11-30): Karen swapped Honchkrow and Gengar
-- three turns running against his Scizor.  Each looked better than the
-- other to the matchup score, so each switch-in switched straight out.
-- A Pokemon the AI switched in stays at least one turn, and the one it
-- switched out does not come back by a switch for the next three turns,
-- unless Perish Song is at one or a move the player has shown knocks the
-- one out first.  (Every move failing still gets out:
-- Ai.stuckSwitch runs first.)
AiSacrifice.STAY_TURNS, AiSacrifice.BACK_TURNS = 1, 3

-- And a budget: two switches against the same Pokemon of the player, then
-- the trainer fights it out until the player's Pokemon changes (gpicart's
-- playtest, 2026-12-02: three Gengar and an Alakazam took turns coming in
-- against his Scizor; the rule above only remembers the last switch, so a
-- rotation through three never tripped it).  Perish Song at one and every
-- move failing (Ai.stuckSwitch) still get out.
AiSacrifice.SWITCHES_PER_FOE = 2

-- Ai.switchOrItem calls this when the AI switches.
function AiSacrifice.noteSwitch(b, to)
  b.cartAiSwitch = { turn = b.turn or 0, from = b.enemyIndex, to = to }
  local count = b.cartAiSwitchCount
  if not count or count.foe ~= b.player then count = { foe = b.player, n = 0 } end
  count.n = count.n + 1
  b.cartAiSwitchCount = count
end

-- Has the trainer used up its switches against the player's Pokemon out?
function AiSacrifice.spent(b)
  local count = b.cartAiSwitchCount
  return count ~= nil and count.foe == b.player and count.n >= AiSacrifice.SWITCHES_PER_FOE
end

-- Is a switch to `index` (nil: any) a ping-pong?
function AiSacrifice.pingPong(b, index)
  local last = b.cartAiSwitch
  if not last or not AiSacrifice.active(b) then return false end
  if b:volatile(b.enemy).perish == 1 then return false end
  if AiSacrifice.spent(b) then return true end
  local since = (b.turn or 0) - last.turn
  -- Real danger: a move the player has shown knocks it out first.
  local Ai = st.Ai
  if Ai then
    local okT, best, koPriority = pcall(sharp().threat, Ai, b, b.enemy, false)
    if okT and koPriority ~= nil and (best or 0) >= hp(b.enemy)
        and (koPriority > 0 or not Ai.enemyFaster(b)) then
      return false
    end
  end
  if last.to == b.enemyIndex and since <= AiSacrifice.STAY_TURNS then return true end
  if index ~= nil and index == last.from and since <= AiSacrifice.BACK_TURNS then return true end
  return false
end

-- The `ai_classes` record: no flag, so it runs for every class with an AI
-- word, after the ten.
function AiSacrifice.record(Ai)
  return { kind = "layer",
    score = function(view, _, score)
      local cart = Ai.board(view)
      local entry = cart and view.move and cart.byId[view.move.id]
      if not (cart and entry and entry.def) then return score end
      return AiSacrifice.score(Ai, cart, entry, score)
    end }
end

function AiSacrifice.apply(mod, Ai, Log)
  Ai.sacrifice = AiSacrifice
  st.Ai = Ai
  local registry = mod.content and mod.content.ai_classes
  if not registry then return false end
  local exists = registry.get and registry:get("SACRIFICE") ~= nil
  local ok, err = pcall(exists and registry.override or registry.register, registry, "SACRIFICE",
    AiSacrifice.record(Ai))
  if not ok then
    if Log then Log.say("ai: SACRIFICE refused: %s", tostring(err)) end
    return false
  end
  if Log then Log.say("ai: Explosion, Destiny Bond and the like only when cornered; boosts kept") end
  return true
end

return AiSacrifice
