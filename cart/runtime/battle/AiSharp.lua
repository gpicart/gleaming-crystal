-- The sharper trainer AI of DIFFICULTY Hard and Ultra.
--
-- None of this is Polished's: Polished 3.3.0's AI is Ai.lua, whole, and
-- DIFFICULTY Normal keeps it as it is.  On Hard and Ultra, for a trainer
-- battle (not the Battle Tower's), this module answers three things through
-- Ai.lua's seam (Ai.sharp):
--
--   * No coin flips.  Every roll of the AI names its site; each site here
--     answers the branch that plays better instead of a Random byte: an
--     encouragement Polished applies "n percent of the time" is applied, a
--     discouragement it skips "n percent of the time" is kept, a heal or a
--     status cure at its threshold is used.  "carry" answers byte 0 (below
--     every threshold), "pass" byte 255 (above every one).  A site that is
--     not listed keeps its roll: the four that Polished reaches by peeking
--     at the move the player chose this turn (Counter, Encore, Disable on a
--     useful move, Earthquake/Gust on Dig/Fly) stay a coin, so the sharper
--     AI never leans on that peek.  Ties between equally scored moves still
--     roll (EngineAi.choose), so the game is not fully predictable.
--   * The first turn.  Ai.enemyTurns answers the engine's count (0 on the
--     enemy's first turn), so AI_Setup's first-turn stat-up, AI_Cautious'
--     first-turn skip and the X items' first-turn branch run as Polished's
--     code reads (they are dead code on the ROM: BattleTurn counts the
--     enemy's turn before AIChooseMove).
--   * A full bag.  A boss class with one item in its two bag slots (the
--     Johto leaders' first battles: `db SUPER_POTION, 0`) carries two of it.
--
--
-- PR 2:
--   * The lethal layer (LETHAL, one more `ai_classes` layer, after the
--     ten): a move whose minimum roll (85%, no critical) knocks the
--     player's Pokemon out is encouraged (-3), the best of several more
--     (-5: a priority move first, then the most accurate; two points
--     clear of the rest, past AI_Aggressive's +1 on a weaker move).  When
--     the player
--     moves first (speed, Trick Room, priority; a tie counts as the player
--     first) and a move it has SHOWN knocks the enemy out at the maximum
--     roll, a priority move that knocks out is encouraged further (-7).
--   * Switching with a reason, over Polished's AI_MaybeSwitch: the enemy
--     switches when none of its attacks touches the player's Pokemon
--     (immune or a quarter) and a bench Pokemon has one that does, or when
--     a shown move of a faster player knocks it out and it has no priority
--     move that knocks out first.  Any switch needs a bench Pokemon that
--     keeps more than half its HP against the shown moves and takes the
--     last one better, or matches up better, than the one on the field.  The incoming Pokemon is the bench's best
--     by Polished's matchup score, the one that resists the player's last
--     shown move breaking ties, and never one a shown move knocks out at
--     the maximum roll while another is alive.
--
-- The ai-wild plan (2026-11-15):
--   * PR 1: the replacement after a faint is AiSharp.incoming's pick,
--     among those that win the race if any does; when none does, the one
--     that comes closest of those that get to act, else the least of them,
--     so the ace is not thrown in for nothing (AiSharp.keepAce).
--   * PR 2: the assumed STAB (the types on the screen, a move of each the
--     player has not shown) counts in the threat for stat moves and the
--     priority knock-out, not for the switches; a stat-up move is
--     encouraged when the enemy survives two hits, cannot knock out now
--     and the stat is under +2, and discouraged otherwise.
--
-- The AI reads only what a player could know: the moves the player has
-- used (wPlayerUsedMoves, which Polished reads too), the HP bars, the
-- field.  Never the move chosen this turn, nor unseen moves.
local MODULE = ...
local BASE = MODULE and MODULE:match("^(.-)[^%.]+$") or "cart.runtime.battle."

local AiSharp = {}

AiSharp.CARRY, AiSharp.PASS = 0, 255

-- The roll sites (Ai.lua) and their smart branch.  Polished's comment on
-- the site, then why.
AiSharp.SITES = {
  -- AI_Setup: a stat-down on the player's first turn, 50% encouraged ->
  -- encouraged.  (A stat-up reads the damage instead: AiSharp.setup.)
  SETUP_FIRST = "pass",
  -- AI_Setup: a stat-down after the first turn, 88% discouraged -> always.
  SETUP_LATER = "pass",
  -- AI_Opportunist between a quarter and half HP, 50% -> stalling moves
  -- discouraged.
  OPPORTUNIST = "pass",
  -- AI_Cautious: residual moves after the first turn, 90% discouraged.
  CAUTIOUS = "carry",
  -- AI_Risky: Explosion under half HP, 20% considered for a KO -> always.
  RISKY_EXPLOSION = "pass",
  -- AI_Smart, encouragements a roll skips -> applied; discouragements a
  -- roll skips -> kept.
  SLEEP_DREAM = "pass",          -- sleep with Dream Eater in the set
  LEECH_HIT_WEAK = "pass",       -- a resisted drain move, discouraged
  LEECH_HIT_HEAL = "pass",       -- a drain move when hurt, encouraged
  EXPLOSION = "pass",            -- Explosion at a quarter to half HP, discouraged
  DREAM_EATER = "pass",          -- encouraged
  EVASION_TAIL_TOXIC = "pass",   -- the player badly poisoned: evasion encouraged
  EVASION_TAIL_SEED = "pass",    -- the player seeded: evasion encouraged
  EVASION_UP_FULL = "carry",     -- at full HP, 70% encouraged
  EVASION_UP_QUARTER = "pass",   -- 4% encouraged -> not
  EVASION_UP_HALF = "pass",      -- above half: 80% encouraged
  EVASION_UP_MID = "pass",       -- a quarter to half: discouraged
  ACCURACY_DOWN_FULL = "carry",  -- as Evasion Up
  ACCURACY_DOWN_QUARTER = "pass",
  ACCURACY_DOWN_HALF = "pass",
  ACCURACY_DOWN_MID = "pass",
  ALWAYS_HIT = "pass",           -- a sure-hit move under accuracy drops, encouraged
  HAZE = "pass",                 -- Haze with stages to clear, encouraged
  LIGHT_SCREEN = "pass",         -- a screen when hurt, discouraged
  TRAP_ENCOURAGE = "pass",
  TRAP_DISCOURAGE = "pass",
  CONFUSE = "pass",              -- confusing a hurt player, discouraged
  SP_DEF_UP_2 = "pass",          -- Amnesia-likes at high HP, encouraged
  PARALYZE_LOW = "pass",         -- paralysing a player at a quarter, discouraged
  PARALYZE = "pass",             -- paralysing a faster player, encouraged
  ICY_WIND = "pass",             -- Icy Wind on the player's first turn, encouraged
  HYPER_BEAM_HIGH = "pass",      -- Hyper Beam above half HP, discouraged
  HYPER_BEAM_HIGH_COIN = "pass", -- ...by 2 rather than 1
  HYPER_BEAM_LOW = "pass",       -- Hyper Beam under a quarter, encouraged
  RAGE_ON = "pass",              -- Rage once raging, encouraged
  RAGE = "pass",                 -- Rage above half HP: 80% left alone
  HEAL_BELL = "pass",            -- curing sleep or freeze, encouraged
  DISABLE = "pass",              -- Disable when slower, discouraged
  MEAN_LOOK = "pass",            -- trapping a toxic/attracted player, encouraged
  PROTECT_DISCOURAGE = "pass",
  PROTECT_ENCOURAGE = "pass",
  FORESIGHT_WANT = "pass",
  FORESIGHT = "pass",
  ENDURE_REVERSAL = "pass",      -- Endure with Reversal, encouraged
  ENDURE_LOCK_ON = "pass",
  ROLLOUT_HELD_BACK = "pass",    -- Rollout while confused/paralysed, discouraged
  ROLLOUT = "carry",             -- Rollout otherwise, 77% encouraged
  ATTRACT_FIRST = "carry",       -- Attract on the player's first turn, 77% encouraged
  ATTRACT_LATER = "pass",        -- later, discouraged
  SAFEGUARD = "pass",
  PURSUIT_LOW = "pass",          -- Pursuit on a player at a quarter, encouraged
  PURSUIT = "pass",              -- otherwise discouraged
  RAPID_SPIN = "pass",
  STOMP = "pass",                -- on a Minimized player, encouraged
  THUNDER = "pass",              -- Thunder in the sun, discouraged
  -- AI_MaybeSwitch: $10 (a mild matchup loss) never switches, $20 and $30
  -- always do ($10/$20 rows switch on carry, $30 rows on no carry).
  SWITCH_1 = "pass",
  SWITCH_2 = "carry",
  SWITCH_3 = "pass",
  -- AI_TryItem: a cure or a heal at its threshold is used; an X item on the
  -- first turn is used; an X item after it is not.
  FULL_HEAL_TOXIC = "carry",
  FULL_HEAL = "carry",
  HEAL_CONTEXT = "carry",
  HEAL_UNKNOWN = "pass",
  HEAL = "carry",
  X_FIRST_TURN = "pass",
  X_FIRST_TURN_UNKNOWN = "pass",
  X_LATER = "pass",
}

-- The sites left to the roll, on purpose (see the header).
AiSharp.ROLLED = { COUNTER = true, ENCORE = true, DISABLE_USEFUL = true, PREDICTED = true }

AiSharp.state = { Options = nil, stats = { bytes = 0, firstTurns = 0, bags = 0 } }
local st = AiSharp.state

function AiSharp.difficulty(save)
  local Options = st.Options
  if not Options then return "normal" end
  return Options.get(save, "difficulty") or "normal"
end

function AiSharp.hard(save)
  local d = AiSharp.difficulty(save)
  return d == "hard" or d == "ultra"
end

-- A trainer battle on Hard or Ultra that is not the Battle Tower's (its AI
-- levels are the Tower's own) or another prebuilt roster.
function AiSharp.active(b)
  if type(b) ~= "table" then return false end
  -- An alpha or a static legendary with an AI (WildAi.lua, ai-wild PR 3).
  if b.wild and b.cartWildAi then return AiSharp.hard(b.save) end
  if b.wild or not b.trainer then return false end
  if b.inBattleTowerBattle or b.trainer.memberId == "BATTLE_TOWER" or b.trainer.prebuilt then return false end
  return AiSharp.hard(b.save)
end

-- The byte for a site, or nil to roll.
function AiSharp.byte(site, b)
  if not site or AiSharp.ROLLED[site] then return nil end
  local branch = AiSharp.SITES[site]
  if not branch or not AiSharp.active(b) then return nil end
  st.stats.bytes = st.stats.bytes + 1
  return branch == "carry" and AiSharp.CARRY or AiSharp.PASS
end

function AiSharp.firstTurn(b)
  if not AiSharp.active(b) then return false end
  st.stats.firstTurns = st.stats.firstTurns + 1
  return true
end

-- Is the battle's class a boss (Scaling's definition: classes 4 to 31 but
-- Rival0, and the cart's extra rivals)?
function AiSharp.isBoss(b)
  local Scaling = require(BASE .. "Scaling")
  local trainer = b and b.trainer
  if not trainer then return false end
  local Identity = require(BASE .. "Identity")
  local byClass = Identity.state.trainers[trainer.classId] or Identity.state.trainers[trainer.class]
  if byClass then
    for _, entry in pairs(byClass) do return Scaling.isBoss(entry.class) end
  end
  return Scaling.isBoss(trainer.class)
end

-- The full bag: one item in the class's bag becomes two of it.
function AiSharp.fillBag(b)
  if not AiSharp.active(b) or not AiSharp.isBoss(b) then return false end
  local items = b.trainer.items
  if type(items) ~= "table" or #items ~= 1 then return false end
  items[2] = items[1]
  st.stats.bags = st.stats.bags + 1
  return true
end

-- ------------------------------------------------------------ lethal
local function hp(mon) return (mon and mon.hp) or 0 end
local function alive(mon) return mon ~= nil and hp(mon) > 0 and not mon.isEgg end

AiSharp.MIN_ROLL = 85

local function priorityOf(def) return (def and def.priority) or 0 end

-- The player's shown moves (wPlayerUsedMoves) as definitions.
function AiSharp.shownMoves(b)
  local out = {}
  for _, id in ipairs(b:volatile(b.player).usedMoves or {}) do
    local def = b:moveDef(id)
    if def then out[#out + 1] = { id = id, def = def } end
  end
  return out
end

-- The assumed STAB (ai-wild plan, PR 2): for each type of the player's
-- Pokemon with no shown attack of that type, one move of that type a
-- player could expect from what the screen shows.  Its power follows the
-- player's badges, its category the Pokemon's higher attacking stat; 100
-- accuracy, no priority, no effect.  Nothing once four moves are shown.
AiSharp.ASSUMED_POWER = { { 8, 90 }, { 5, 80 }, { 2, 60 }, { 0, 40 } }
function AiSharp.assumedPower(badges)
  for _, row in ipairs(AiSharp.ASSUMED_POWER) do
    if (badges or 0) >= row[1] then return row[2] end
  end
  return 40
end
function AiSharp.assumedMoves(Ai, b)
  local used = b:volatile(b.player).usedMoves or {}
  if #used >= 4 then return {} end
  local shownTypes = {}
  for _, m in ipairs(AiSharp.shownMoves(b)) do
    if (m.def.power or 0) > 0 and m.def.type then shownTypes[m.def.type] = true end
  end
  local stats = b.player.stats or {}
  local category = (stats.specialAttack or 0) > (stats.attack or 0) and "SPECIAL" or "PHYSICAL"
  local power = AiSharp.assumedPower(Ai.badges(b.save))
  local out = {}
  for _, t in ipairs(b:battlerTypes(b.player) or {}) do
    if not shownTypes[t] then
      shownTypes[t] = true
      local id = "CART_ASSUMED_" .. t .. "_" .. category
      -- Rules.damage reads a move's category by its id.
      local okRules, Rules = pcall(require, BASE .. "Rules")
      local cats = okRules and type(Rules) == "table" and Rules.state and Rules.state.categories
      if cats and not cats[id] then cats[id] = category:lower() end
      out[#out + 1] = { id = id, def = { id = id, name = id, type = t, power = power, accuracy = 100,
        priority = 0, category = category, effect = "EFFECT_NORMAL_HIT", assumed = true } }
    end
  end
  return out
end

-- The most a shown move does to `target` (the maximum roll), and the
-- highest priority among the shown attacks that knock it out.  With
-- `assume`, the assumed STAB counts too.
function AiSharp.threat(Ai, b, target, assume)
  local best, koPriority = 0, nil
  local list = AiSharp.shownMoves(b)
  if assume then
    for _, m in ipairs(AiSharp.assumedMoves(Ai, b)) do list[#list + 1] = m end
  end
  for _, m in ipairs(list) do
    if (m.def.power or 0) > 0 then
      local ok, d = pcall(Ai.damage, b, b.player, target, m.def, m.id)
      d = ok and d or 0
      if d > best then best = d end
      if d >= hp(target) then
        local p = priorityOf(m.def)
        if koPriority == nil or p > koPriority then koPriority = p end
      end
    end
  end
  return best, koPriority
end

-- Does the player's Pokemon act before the enemy's `def`?  A speed tie
-- counts as the player first.
function AiSharp.playerFirst(Ai, b, def, playerPriority)
  local mine, theirs = priorityOf(def), playerPriority or 0
  if mine ~= theirs then return theirs > mine end
  return not Ai.enemyFaster(b)
end

-- The per-choice facts, once per board.
function AiSharp.lethalBoard(Ai, cart)
  if cart.lethal then return cart.lethal end
  local b = cart.b
  local L = { kos = {}, best = nil }
  local _, koPriority = AiSharp.threat(Ai, b, b.enemy, true)
  L.threatened = koPriority ~= nil
  L.threatPriority = koPriority or 0
  local rank
  for _, entry in ipairs(cart.moves) do
    local def = entry.def
    if def and (def.power or 0) > 0 and (entry.matchup or 10) > 0 then
      local min = math.floor((entry.damage or 0) * AiSharp.MIN_ROLL / 100)
      if min >= hp(b.player) and hp(b.player) > 0 then
        L.kos[entry.index] = true
        local acc = def.accuracy or 100
        if def.ignoresAccuracy or acc <= 0 then acc = 101 end
        local key = priorityOf(def) * 1000 + acc
        if not rank or key > rank then rank, L.best = key, entry.index end
      end
    end
  end
  cart.lethal = L
  return L
end

AiSharp.LETHAL_KO, AiSharp.LETHAL_BEST, AiSharp.LETHAL_FIRST = -3, -5, -7

function AiSharp.lethalScore(Ai, cart, entry, score)
  if not (cart and entry and AiSharp.active(cart.b)) then return score end
  local L = AiSharp.lethalBoard(Ai, cart)
  if not L.kos[entry.index] then return score end
  -- The player would strike first with a knock-out: a move that goes
  -- before it and knocks out comes first of all.
  if L.threatened and priorityOf(entry.def) > L.threatPriority
      and AiSharp.playerFirst(Ai, cart.b, nil, L.threatPriority) then
    return score + AiSharp.LETHAL_FIRST
  end
  if entry.index == L.best then return score + AiSharp.LETHAL_BEST end
  return score + AiSharp.LETHAL_KO
end

-- The `ai_classes` record: no flag, so it runs for every class with an AI
-- word, after the ten; a no-op off Hard.
function AiSharp.lethalRecord(Ai)
  return { kind = "layer",
    score = function(view, _, score)
      local cart = Ai.board(view)
      local entry = cart and view.move and cart.byId[view.move.id]
      if not (cart and entry and entry.def) then return score end
      return AiSharp.lethalScore(Ai, cart, entry, score)
    end }
end

-- ------------------------------------------------------------ finish
-- DIFFICULTY Normal takes a sure knock-out (battle AI audit PR 4): in a
-- trainer battle off Hard, the move that knocks the player's Pokemon out
-- at the minimum roll gets -2, from no badges; of several, LETHAL's best
-- (a priority move first, then the most accurate).  Polished's AI found
-- it only with AI_Risky (8 badges): 10 to 16% of the knock-outs were
-- missed up to 7 badges.  Nothing else of Hard's comes to Normal.
AiSharp.FINISH = -2

function AiSharp.finishActive(b)
  if type(b) ~= "table" or b.wild or not b.trainer then return false end
  if b.inBattleTowerBattle or b.trainer.memberId == "BATTLE_TOWER" or b.trainer.prebuilt then return false end
  return not AiSharp.hard(b.save)
end

function AiSharp.finishScore(Ai, cart, entry, score)
  if not (cart and entry and AiSharp.finishActive(cart.b)) then return score end
  local L = AiSharp.lethalBoard(Ai, cart)
  if L.best ~= nil and entry.index == L.best then
    st.stats.finish = (st.stats.finish or 0) + 1
    return score + AiSharp.FINISH
  end
  return score
end

function AiSharp.finishRecord(Ai)
  return { kind = "layer",
    score = function(view, _, score)
      local cart = Ai.board(view)
      local entry = cart and view.move and cart.byId[view.move.id]
      if not (cart and entry and entry.def) then return score end
      return AiSharp.finishScore(Ai, cart, entry, score)
    end }
end

-- ------------------------------------------------------------ stat moves
-- AI_Setup on Hard (ai-wild plan, PR 2): a stat-up move is encouraged when
-- the player's threat (shown and assumed, maximum roll) leaves the enemy
-- more than half its HP (it survives two hits), no move of the enemy's
-- knocks out now, and the stat it raises is under +2; discouraged
-- otherwise.  The stages each effect raises; a move with none passes the
-- third test.
AiSharp.SETUP_STATS = {
  EFFECT_ATTACK_UP = { "attack" }, EFFECT_DEFENSE_UP = { "defense" }, EFFECT_SPEED_UP = { "speed" },
  EFFECT_SP_ATK_UP = { "specialAttack" }, EFFECT_SP_DEF_UP = { "specialDefense" },
  EFFECT_ACCURACY_UP = { "accuracy" }, EFFECT_EVASION_UP = { "evasion" },
  EFFECT_ATTACK_UP_2 = { "attack" }, EFFECT_DEFENSE_UP_2 = { "defense" }, EFFECT_SPEED_UP_2 = { "speed" },
  EFFECT_SP_ATK_UP_2 = { "specialAttack" }, EFFECT_SP_DEF_UP_2 = { "specialDefense" },
  EFFECT_ACCURACY_UP_2 = { "accuracy" }, EFFECT_EVASION_UP_2 = { "evasion" },
  EFFECT_BULK_UP = { "attack", "defense" }, EFFECT_CALM_MIND = { "specialAttack", "specialDefense" },
  EFFECT_GROWTH = { "attack", "specialAttack" }, EFFECT_DRAGON_DANCE = { "attack", "speed" },
  EFFECT_HONE_CLAWS = { "attack", "accuracy" }, EFFECT_DEFENSE_CURL = { "defense" },
  EFFECT_MINIMIZE = { "evasion" }, EFFECT_SHELL_SMASH = { "attack", "specialAttack", "speed" },
  EFFECT_CURSE = { "attack", "defense" },
}
AiSharp.SETUP_CAP = 2
AiSharp.SETUP_YES, AiSharp.SETUP_NO = -2, 2

function AiSharp.setupReasons(Ai, cart, entry)
  local b = cart.b
  local threat = AiSharp.threat(Ai, b, b.enemy, true)
  local survives = threat * 2 < hp(b.enemy)
  local L = AiSharp.lethalBoard(Ai, cart)
  local noKo = next(L.kos) == nil
  local stages = (b.stages and b.stages[b.sideOf and b:sideOf(b.enemy) or "enemy"]) or {}
  local low = true
  for _, stat in ipairs(AiSharp.SETUP_STATS[entry.def.effect] or {}) do
    if (stages[stat] or 0) >= AiSharp.SETUP_CAP then low = false end
  end
  return survives, noKo, low, threat
end

function AiSharp.setup(cart, entry)
  local Ai = st.Ai
  if not (Ai and cart and entry and entry.def and AiSharp.active(cart.b)) then return nil end
  local survives, noKo, low = AiSharp.setupReasons(Ai, cart, entry)
  st.stats.setups = (st.stats.setups or 0) + 1
  -- A defence-only boost also needs the threat on its side (AiValue.lua).
  local defensive = not Ai.value or not Ai.value.defensive or Ai.value.defensive(cart, entry)
  if survives and noKo and low and defensive then return AiSharp.SETUP_YES end
  return AiSharp.SETUP_NO
end

-- ------------------------------------------------------------ punish
-- The player's set-up answered (setup-punish plan, gpicart's playtest
-- 2026-11-26: Cap's Blissey watched a Swords Dance go to +6).  Polished's
-- AI only Hazes at +3 and discourages every stat-down after the first
-- turn.  When the player's Pokemon is at +2 or more in one of
-- PUNISH_STATS, a move that undoes or stops the boost is encouraged; one
-- stronger at +4.  A knock-out still comes first (LETHAL).
AiSharp.PUNISH_STATS = { "attack", "specialAttack", "speed", "evasion" }
AiSharp.PUNISH_FROM, AiSharp.PUNISH_STRONG = 2, 4
AiSharp.PUNISH_SCORE = { HAZE = -4, ROAR = -4, ENCORE = -4, DROP = -3, PERISH = -2 }
-- Encore's AI_Smart rule discourages it (+3) when the enemy is slower or
-- the player's last move was a status move; after a set-up move that lock
-- is what is wanted, so the +3 is undone.
AiSharp.ENCORE_SMART = 3
-- A status stat-down's effect and the stat it lowers.
AiSharp.DROP_STATS = {
  EFFECT_ATTACK_DOWN = "attack", EFFECT_ATTACK_DOWN_2 = "attack",
  EFFECT_SP_ATK_DOWN = "specialAttack", EFFECT_SP_ATK_DOWN_2 = "specialAttack",
  EFFECT_SPEED_DOWN = "speed", EFFECT_SPEED_DOWN_2 = "speed",
}

local function stagesFor(b, who)
  local side = b.sideOf and b:sideOf(who) or (who == b.player and "player" or "enemy")
  return (b.stages and b.stages[side]) or {}
end

-- The player's highest boost among PUNISH_STATS (0 for none).
function AiSharp.playerBoost(b)
  local ps, top = stagesFor(b, b.player), 0
  for _, k in ipairs(AiSharp.PUNISH_STATS) do top = math.max(top, ps[k] or 0) end
  return top
end

-- Was the player's last move a stat-up move?
function AiSharp.lastWasSetup(b)
  local last = b:volatile(b.player).lastMove
  local def = last and b:moveDef(last)
  return def ~= nil and AiSharp.SETUP_STATS[def.effect] ~= nil
end

local function sumStages(stages)
  local n = 0
  for _, v in pairs(stages) do n = n + (tonumber(v) or 0) end
  return n
end

-- Does the stat-down `def` lower a stat the player has raised?
function AiSharp.dropsBoost(b, def)
  if (def.power or 0) > 0 then return false end
  local stat = AiSharp.DROP_STATS[def.effect]
  return stat ~= nil and (stagesFor(b, b.player)[stat] or 0) >= 1
end

-- ------------------------------------------------------- the race
-- gpicart's playtest, 2026-12-03: Erika's Sunflora (Leech Seed, Giga
-- Drain, Flamethrower, Earth Power) hit his Dragonite with a resisted
-- Flamethrower turn after turn while it Dragon Danced; Politoed's Ice
-- Beam sat on the bench.  PUNISH only woke at +2 with a move that undoes
-- the boost, and the switch only at +4 with such a move on the bench.
-- A trainer that cannot win the race against a Pokemon setting up does
-- something about it from the first boost: it switches to a Pokemon that
-- can, or slows the boost down with a status move.
--
-- Losing the race: the player is at +2 or more in Attack, Sp. Atk or
-- Speed (+1 right after a set-up move), and the enemy's best attack (no roll) takes less than
-- RACE_SHARE of the player's HP.
AiSharp.RACE_STATS = { "attack", "specialAttack", "speed" }
AiSharp.RACE_SHARE = 2
AiSharp.RACE_STATUS = -4

-- The most `attacker`'s attacks do to the player's Pokemon (no roll; 0
-- when nothing touches it).  A move with no PP left does not count.
function AiSharp.bestHit(Ai, b, attacker)
  local best = 0
  for _, move in ipairs(attacker.moves or {}) do
    local id = type(move) == "table" and move.id or move
    local def = id and b:moveDef(id)
    if def and (def.power or 0) > 0 and (type(move) ~= "table" or (move.pp or 1) > 0) then
      local okX, x = pcall(Ai.matchup, b, attacker, b.player, def, id)
      if okX and x > 0 then
        local ok, d = pcall(Ai.damage, b, attacker, b.player, def, id)
        if ok and (d or 0) > best then best = d end
      end
    end
  end
  return best
end

-- The player's highest boost among RACE_STATS (0 for none).
function AiSharp.raceBoost(b)
  local ps, top = stagesFor(b, b.player), 0
  for _, k in ipairs(AiSharp.RACE_STATS) do top = math.max(top, ps[k] or 0) end
  return top
end

-- Does `attacker` hit the player's Pokemon hard enough to win the race
-- (RACE_SHARE hits or fewer)?
function AiSharp.winsRace(Ai, b, attacker)
  return AiSharp.bestHit(Ai, b, attacker) * AiSharp.RACE_SHARE >= hp(b.player)
end

-- Is the enemy on the field losing the race to a boosted player?
function AiSharp.losingRace(Ai, b)
  local boost = AiSharp.raceBoost(b)
  if hp(b.player) <= 0 or boost < 1 then return false end
  -- At +1 only right after a set-up move (not a Flame Charge's or Speed
  -- Boost's lone stage).
  if boost < 2 and not AiSharp.lastWasSetup(b) then return false end
  return not AiSharp.winsRace(Ai, b, b.enemy)
end

-- A status move that slows the boosted Pokemon down, while the race is
-- lost: sleep, Toxic or Leech Seed (its HP runs out), burn on raised
-- Attack, paralysis on raised Speed.  AI_Status and RESIDUAL still
-- dismiss one the player cannot get.
function AiSharp.slowsBoost(b, def)
  local p, ps = b.player, stagesFor(b, b.player)
  local e = def.effect
  if e == "EFFECT_LEECH_SEED" then return not b:volatile(p).leechSeed end
  if p.status then return false end
  if e == "EFFECT_SLEEP" or e == "EFFECT_TOXIC" then return true end
  if e == "EFFECT_BURN" then return (ps.attack or 0) >= 1 end
  if e == "EFFECT_PARALYZE" then return (ps.speed or 0) >= 1 end
  return false
end

-- Can bench Pokemon `mon` take the race over?  It wins it or carries a
-- move that undoes the boost, and lives long enough to act: the switch-in
-- hit, and one more when the boosted Pokemon is faster (the player's shown
-- and assumed moves, maximum roll, at the boosted stages).  `free`: it
-- comes in after a faint and takes no switch-in hit.
function AiSharp.raceAnswer(Ai, b, mon, free)
  if not (AiSharp.winsRace(Ai, b, mon) or AiSharp.hasAnswer(Ai, b, mon)) then return false end
  local speed = (mon.stats and mon.stats.speed) or 0
  local hits = (speed > b:effectiveSpeed(b.player) and 1 or 2) - (free and 1 or 0)
  if hits <= 0 then return true end
  return AiSharp.threat(Ai, b, mon, true) * hits < hp(mon)
end

-- The change for `entry` (0 for none).  Only status moves: an attack's
-- answer is LETHAL's.  Losing the race, every rule wakes at +1, and a
-- status move that slows the boost counts too; Encore right after a
-- set-up move always wakes at +1.
function AiSharp.punishDelta(Ai, cart, entry)
  local b, def = cart.b, entry.def
  if not (def and AiSharp.active(b)) then return 0 end
  if (def.power or 0) > 0 then return 0 end
  local boost = AiSharp.playerBoost(b)
  local losing = AiSharp.losingRace(Ai, b)
  -- Encore right after a set-up move locks it in from the first stage.
  local early = losing or (def.effect == "EFFECT_ENCORE" and AiSharp.lastWasSetup(b))
  if boost < (early and 1 or AiSharp.PUNISH_FROM) then return 0 end
  local extra = boost >= AiSharp.PUNISH_STRONG and -1 or 0
  local S = AiSharp.PUNISH_SCORE
  local e = def.effect
  local d = 0
  if losing and AiSharp.slowsBoost(b, def) then
    d = AiSharp.RACE_STATUS
  elseif e == "EFFECT_HAZE" then
    if sumStages(stagesFor(b, b.enemy)) < sumStages(stagesFor(b, b.player)) then d = S.HAZE end
  elseif e == "EFFECT_ROAR" then
    if not Ai.playerLastMon(b) then d = S.ROAR end
  elseif e == "EFFECT_ENCORE" then
    if AiSharp.lastWasSetup(b) then
      d = S.ENCORE - AiSharp.ENCORE_SMART
    end
  elseif e == "EFFECT_PERISH_SONG" then
    if Ai.enemyHasBench(b) then d = S.PERISH end
  elseif AiSharp.dropsBoost(b, def) then
    d = S.DROP
  end
  if d == 0 then return 0 end
  st.stats.punish = (st.stats.punish or 0) + 1
  return d + extra
end

-- AI_Setup's stat-down penalty is skipped for a stat-down that lowers a
-- raised stat (Hard and Ultra).
function AiSharp.setupDown(cart, entry)
  if not (cart and entry and entry.def and AiSharp.active(cart.b)) then return false end
  return AiSharp.dropsBoost(cart.b, entry.def)
end

function AiSharp.punishRecord(Ai)
  return { kind = "layer",
    score = function(view, _, score)
      local cart = Ai.board(view)
      local entry = cart and view.move and cart.byId[view.move.id]
      if not (cart and entry and entry.def) then return score end
      return score + AiSharp.punishDelta(Ai, cart, entry)
    end }
end

-- Does `mon` carry an answer to the boost (a move PUNISH encourages)?
function AiSharp.hasAnswer(_Ai, b, mon)
  for _, move in ipairs(mon.moves or {}) do
    local id = type(move) == "table" and move.id or move
    local def = id and b:moveDef(id)
    if def and (def.power or 0) <= 0 then
      local e = def.effect
      if e == "EFFECT_HAZE" or e == "EFFECT_ROAR" or e == "EFFECT_ENCORE" or e == "EFFECT_PERISH_SONG"
          or AiSharp.dropsBoost(b, def) then
        return true
      end
    end
  end
  return false
end

-- ------------------------------------------------------------ switching
-- Does any of `mon`'s attacks touch the player's Pokemon (better than a
-- quarter)?  nil when it has no attack at all.
function AiSharp.touches(Ai, b, mon)
  local any, touch = false, false
  for _, move in ipairs(mon.moves or {}) do
    local id = type(move) == "table" and move.id or move
    local def = id and b:moveDef(id)
    if def and (def.power or 0) > 0 then
      any = true
      local ok, x = pcall(Ai.matchup, b, mon, b.player, def, id)
      if not ok then x = 10 end
      if x > 2 then touch = true end
    end
  end
  if not any then return nil end
  return touch
end

-- The bench Pokemon to bring in, by Polished's matchup score; ties go to
-- the one resisting the player's last shown move; one a shown move knocks
-- out is skipped while another is alive.  `only(mon)` filters.
function AiSharp.incoming(Ai, b, only)
  local list = {}
  for i, mon in ipairs(b.enemyParty or {}) do
    if i ~= b.enemyIndex and alive(mon) and (not only or only(mon)) then
      list[#list + 1] = AiSharp.rowFor(Ai, b, mon, i)
    end
  end
  local function better(a, c)
    if a.dies ~= c.dies then return not a.dies end
    if a.score ~= c.score then return a.score > c.score end
    if a.resist ~= c.resist then return a.resist < c.resist end
    return a.index < c.index
  end
  table.sort(list, better)
  return list[1] and list[1].index or nil, list[1]
end

-- One Pokemon's row for the choice: Polished's matchup score, how it takes
-- the player's last shown move (10 neutral), whether a shown move knocks it
-- out (`dies`) or takes half its HP or more (`heavy`), at the maximum roll.
function AiSharp.rowFor(Ai, b, mon, index)
  local last = b:volatile(b.player).lastMove
  local lastDef = last and b:moveDef(last)
  local def = b.speciesDef and b:speciesDef(mon)
  local types = (def and def.types) or mon.types or b:battlerTypes(mon) or {}
  local score = Ai.matchupScore(b, mon, types, mon.moves)
  local resist = 10
  if lastDef and (lastDef.power or 0) > 0 then
    local ok, x = pcall(Ai.matchup, b, b.player, mon, lastDef, last)
    resist = ok and x or 10
  end
  local best = AiSharp.threat(Ai, b, mon)
  return { index = index, score = score, resist = resist, dies = best >= hp(mon), heavy = best * 2 >= hp(mon) }
end

-- Is the incoming row worth a switch from the Pokemon on the field?  It
-- must survive the shown moves with more than half its HP, and, unless the
-- one on the field is knocked out, take the last shown move better or
-- match up better than it
-- (gpicart's playtest: a Bellsprout swapped for another Bellsprout into the
-- same Ember, again and again).
function AiSharp.worthSwitch(row, current)
  if not row or row.dies or row.heavy then return false end
  if not current or current.dies then return true end
  return row.resist < current.resist or row.score > current.score
end

-- How a bench Pokemon that comes in for free fares against the player's:
-- the hits it needs and the hits it takes (shown and assumed moves, maximum
-- roll), and who is faster.  `wins`: it knocks out first.
function AiSharp.raceRow(Ai, b, mon, index)
  local best, threat = AiSharp.bestHit(Ai, b, mon), AiSharp.threat(Ai, b, mon, true)
  local row = { index = index, level = mon.level or 0, best = best, share = threat / math.max(1, hp(mon)) }
  row.deals = best > 0 and math.ceil(hp(b.player) / best) or math.huge
  row.takes = threat > 0 and math.ceil(hp(mon) / threat) or math.huge
  row.first = ((mon.stats and mon.stats.speed) or 0) > b:effectiveSpeed(b.player)
  row.wins = row.deals < row.takes or (row.first and row.deals == row.takes and best > 0)
  row.acts = best > 0 and (row.first or row.takes >= 2)
  -- The hits it is short of winning, half a hit more when it moves second.
  row.short = row.deals - row.takes + (row.first and 0 or 0.5)
  return row
end

-- With no Pokemon on the bench that wins: the one closest to it among those
-- that get to act, then the one hurt least; with none of those either, the
-- lowest level, then the party's order (a trainer's ace is last and
-- highest).
function AiSharp.keepAce(rows)
  local pick
  for _, r in ipairs(rows) do
    if r.acts and (not pick or r.short < pick.short or (r.short == pick.short and r.share < pick.share)) then
      pick = r
    end
  end
  if pick then return pick.index end
  for _, r in ipairs(rows) do
    if not pick or r.level < pick.level then pick = r end
  end
  return pick and pick.index or nil
end

-- The bench by the race: AiSharp.incoming among the winners, else keepAce.
function AiSharp.raceReplacement(Ai, b)
  local rows, wins = {}, {}
  for i, mon in ipairs(b.enemyParty or {}) do
    if i ~= b.enemyIndex and alive(mon) then
      local row = AiSharp.raceRow(Ai, b, mon, i)
      rows[#rows + 1] = row
      if row.wins then wins[mon] = true end
    end
  end
  if next(wins) then return (AiSharp.incoming(Ai, b, function(mon) return wins[mon] end)) end
  return AiSharp.keepAce(rows)
end

-- The replacement after a faint (ai-wild plan, PR 1): on Hard the race
-- above, nil elsewhere (Polished's GetSwitchScores pick).
function AiSharp.replacement(Ai, b)
  if not AiSharp.active(b) then return nil end
  -- A boosted player Pokemon: one that takes the race over first.
  local pick
  if AiSharp.raceBoost(b) >= 2 and hp(b.player) > 0 then
    pick = AiSharp.incoming(Ai, b, function(mon) return AiSharp.raceAnswer(Ai, b, mon, true) end)
  end
  if not pick and hp(b.player) > 0 then pick = AiSharp.raceReplacement(Ai, b) end
  pick = pick or AiSharp.incoming(Ai, b)
  if pick then st.stats.replacements = (st.stats.replacements or 0) + 1 end
  return pick
end

-- Does one of the enemy's attacks knock the player's Pokemon out now (the
-- minimum roll)?
function AiSharp.koNow(Ai, b)
  for _, move in ipairs(b.enemy.moves or {}) do
    local id = type(move) == "table" and move.id or move
    local def = id and b:moveDef(id)
    if def and (def.power or 0) > 0 then
      local d = Ai.damage(b, b.enemy, b.player, def, id) or 0
      if math.floor(d * AiSharp.MIN_ROLL / 100) >= hp(b.player) and hp(b.player) > 0 then return true end
    end
  end
  return false
end

-- Does one of the enemy's attacks knock the player's Pokemon out now and
-- go first (before the player's shown knock-out priority, or a plain move
-- when the enemy is faster)?
function AiSharp.koFirst(Ai, b)
  local _, koPriority = AiSharp.threat(Ai, b, b.enemy)
  for _, move in ipairs(b.enemy.moves or {}) do
    local id = type(move) == "table" and move.id or move
    local def = id and b:moveDef(id)
    if def and (def.power or 0) > 0 and (type(move) ~= "table" or (move.pp or 1) > 0) then
      local x = Ai.matchup(b, b.enemy, b.player, def, id)
      local d = Ai.damage(b, b.enemy, b.player, def, id) or 0
      if x > 0 and math.floor(d * AiSharp.MIN_ROLL / 100) >= hp(b.player) and hp(b.player) > 0
          and not AiSharp.playerFirst(Ai, b, def, koPriority or 0) then
        return true
      end
    end
  end
  return false
end

-- Ai.wantsSwitch on Hard: Polished's weight, the two reasons on top, and
-- the incoming Pokemon by the rules above.
function AiSharp.wantsSwitch(Ai, original, b)
  local weight, index = original(b)
  if not AiSharp.active(b) then return weight, index end
  local ev = b:volatile(b.enemy)
  if ev.perish == 1 then return weight, index end
  -- No attack that touches the player's Pokemon: a bench Pokemon with one
  -- comes in, if the shown moves leave it more than half its HP
  -- (gpicart's playtest, 2026-12-02: a Gengar whose attacks bounced off
  -- his Scizor sent its two Gengar teammates and Alakazam one after the
  -- other into Night Slash; each fell, the first Gengar came back and
  -- switched again).
  if AiSharp.touches(Ai, b, b.enemy) == false then
    local pick = AiSharp.incoming(Ai, b, function(mon)
      return AiSharp.touches(Ai, b, mon) == true and AiSharp.threat(Ai, b, mon) * 2 < hp(mon)
    end)
    if pick then
      st.stats.switches = (st.stats.switches or 0) + 1
      return 0x30, pick
    end
  end
  -- A knock-out of its own that goes first: stay (battle AI audit PR 3).
  if AiSharp.koFirst(Ai, b) then return 0, nil end
  -- A faster player's shown move knocks it out, and it cannot strike
  -- first; only above a third of its HP (battle AI audit PR 3: three
  -- switches in four were this one, half of them at a quarter HP or less,
  -- a Pokemon sent back to be knocked out on its next turn in).
  local _, koPriority = AiSharp.threat(Ai, b, b.enemy)
  if koPriority ~= nil and hp(b.enemy) > Ai.third(b.enemy) then
    local first = false
    for _, move in ipairs(b.enemy.moves or {}) do
      local id = type(move) == "table" and move.id or move
      local def = id and b:moveDef(id)
      if def and (def.power or 0) > 0 and priorityOf(def) > koPriority then
        local d = Ai.damage(b, b.enemy, b.player, def, id) or 0
        if math.floor(d * AiSharp.MIN_ROLL / 100) >= hp(b.player) then first = true end
      end
    end
    local slower = koPriority > 0 or not Ai.enemyFaster(b)
    if slower and not first then
      local pick, row = AiSharp.incoming(Ai, b)
      if pick and AiSharp.worthSwitch(row, AiSharp.rowFor(Ai, b, b.enemy, b.enemyIndex)) then
        st.stats.switches = (st.stats.switches or 0) + 1
        return 0x30, pick
      end
    end
  end
  -- Losing the race to a boosted player, with no move here that undoes
  -- the boost: a bench Pokemon that wins it, or carries such a move, comes
  -- in, if the player's shown and assumed moves leave it standing (the
  -- race, gpicart's playtest 2026-12-03).
  -- At a third of its HP or less it stays: it falls soon, and the answer
  -- comes in for free after the faint (AiSharp.replacement).
  if AiSharp.losingRace(Ai, b) and not AiSharp.hasAnswer(Ai, b, b.enemy)
      and hp(b.enemy) > Ai.third(b.enemy) then
    local pick = AiSharp.incoming(Ai, b, function(mon)
      return AiSharp.raceAnswer(Ai, b, mon)
    end)
    if pick then
      st.stats.switches = (st.stats.switches or 0) + 1
      st.stats.race = (st.stats.race or 0) + 1
      return 0x30, pick
    end
  end
  -- The player at +4 or more in Attack or Sp. Atk, nothing here to answer
  -- it and no knock-out: a bench Pokemon with an answer comes in
  -- (setup-punish plan).
  local ps = stagesFor(b, b.player)
  if math.max(ps.attack or 0, ps.specialAttack or 0) >= AiSharp.PUNISH_STRONG
      and not AiSharp.hasAnswer(Ai, b, b.enemy) and not AiSharp.koNow(Ai, b) then
    local pick, row = AiSharp.incoming(Ai, b, function(mon) return AiSharp.hasAnswer(Ai, b, mon) end)
    if pick and row and not row.dies then
      st.stats.switches = (st.stats.switches or 0) + 1
      return 0x30, pick
    end
  end
  if weight ~= 0 then
    local pick, row = AiSharp.incoming(Ai, b)
    -- Polished's own reason to leave, but no one better to bring in: stay.
    if not (pick and AiSharp.worthSwitch(row, AiSharp.rowFor(Ai, b, b.enemy, b.enemyIndex))) then
      return 0, nil
    end
    index = pick
  end
  return weight, index
end

-- Installs the seam.  `Ai` is battle/Ai.lua.
function AiSharp.install(Ai, Options)
  st.Options = Options or st.Options
  st.Ai = Ai
  Ai.sharp = { byte = AiSharp.byte, firstTurn = AiSharp.firstTurn, replacement = AiSharp.replacement,
    setup = AiSharp.setup, setupDown = AiSharp.setupDown, active = AiSharp.active }
  if not Ai.sharpSwitchWrapped then
    Ai.sharpSwitchWrapped = true
    local original = Ai.wantsSwitch
    st.polishedWantsSwitch = original
    Ai.wantsSwitch = function(b) return AiSharp.wantsSwitch(Ai, original, b) end
  end
end

function AiSharp.apply(mod, Ai, Options, Log)
  AiSharp.install(Ai, Options)
  local registry = mod.content and mod.content.ai_classes
  if registry then
    local exists = registry.get and registry:get("LETHAL") ~= nil
    local ok, err = pcall(exists and registry.override or registry.register, registry, "LETHAL",
      AiSharp.lethalRecord(Ai))
    if not ok and Log then Log.say("ai: LETHAL refused: %s", tostring(err)) end
    local had = registry.get and registry:get("PUNISH") ~= nil
    local okP, errP = pcall(had and registry.override or registry.register, registry, "PUNISH",
      AiSharp.punishRecord(Ai))
    if not okP and Log then Log.say("ai: PUNISH refused: %s", tostring(errP)) end
    local hadF = registry.get and registry:get("FINISH") ~= nil
    local okF, errF = pcall(hadF and registry.override or registry.register, registry, "FINISH",
      AiSharp.finishRecord(Ai))
    if not okF and Log then Log.say("ai: FINISH refused: %s", tostring(errF)) end
  end
  -- The payload's `battle` is the battle screen; the core (with the
  -- trainer and its bag) is its `.battle`.  Reading the screen left the full
  -- bag off in every game (2026-11-18).
  mod.events:on("battle.started", function(p)
    local b = p and p.battle
    if type(b) == "table" and type(b.battle) == "table" then b = b.battle end
    if b then AiSharp.fillBag(b) end
  end)
  local n = 0
  for _ in pairs(AiSharp.SITES) do n = n + 1 end
  if Log then Log.say("ai: DIFFICULTY Hard/Ultra's sharper AI, %d roll sites, the first turn, the full bag", n) end
end

return AiSharp
