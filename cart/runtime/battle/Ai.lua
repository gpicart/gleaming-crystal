-- Polished Crystal 3.3.0's trainer AI: which layers a
-- trainer runs and how each scores a move.
--
-- Read from engine/battle/ai/move.asm (AIChooseMove: the class's layers,
-- the badge layers, Aggressive over Types), scoring.asm (the ten layers and
-- AI_Smart's 70 effect handlers), redundant.asm (AI_Basic's "already done")
-- and data/battle/ai/*.asm (the move lists).
--
-- The engine's Ai.choose (src/battle/gen2/Ai.lua) seeds every usable move
-- with 20, runs the class's `ai_classes` layers and picks the lowest score,
-- a roll between ties: Polished's _AIChooseMove does the same.  The cart:
--
--   * overrides the ten engine layers through the `ai_classes` registry
--     with Polished's, and puts Ai.LAYER_ORDER in Polished's order (the
--     flag bits' order, which is AIScoringPointers');
--   * wraps Ai.flagsOf so a trainer battle adds Polished's badge layers
--     (.AddBadgeFlags: Basic from 0 badges, Types from 2, Status 4, Setup 6,
--     Aggressive and Risky 8, Smart 16) and drops Types when Aggressive is
--     on (Aggressive deals with type matchups itself);
--   * answers each layer from the battle itself, which the engine's view
--     does not carry: the abilities (CheckTypeMatchup's Levitate and
--     nullification, AI_Status's immunities), the held items, the screens,
--     the weather, Trick Room, the hazards and the cart's own damage
--     (Rules.damage with no roll and no critical, AIDamageCalc's answer).
--
-- The battle comes from the `battle.enemy_action` hook (Ai.state.battle for
-- the length of the choice).  Without one (a test, a battle the hook did not
-- see) a layer answers the engine's own record.
--
-- Random: Polished's rolls are bytes against `n percent` (n * 255 / 100);
-- each one here is the same byte against the same threshold.  Each roll
-- names its site; DIFFICULTY Hard and Ultra answer the smart branch there
-- instead of a byte (AiSharp.lua, through Ai.sharp).
local Util = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Util")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local BASE = MODULE and MODULE:match("^(.-)[^%.]+$") or "cart.runtime.battle."
local Abilities = require(BASE .. "Abilities")
local HeldItems = require(BASE .. "HeldItems")
local EngineAi = require("src.battle.gen2.Ai")
local EngineDamage = require("src.battle.gen2.Damage")

local Ai = {}

Ai.state = {
  battle = nil,
  -- the engine's records, for a choice with no battle
  engine = {},
  stats = { choices = 0, badgeLayers = 0, cartDamage = 0, engineDamage = 0 },
}
local st = Ai.state

-- ------------------------------------------------------------------ lists
local function set(list)
  local out = {}
  for _, v in ipairs(list) do out[v] = true end
  return out
end

-- move.asm .BadgeAILayers: { badges, layer }.
Ai.BADGE_LAYERS = {
  { 0, "BASIC" }, { 2, "TYPES" }, { 4, "STATUS" }, { 6, "SETUP" },
  { 8, "AGGRESSIVE" }, { 8, "RISKY" }, { 16, "SMART" },
}
-- DIFFICULTY Hard and Ultra, a trainer battle (trainer-sets plan, PR 2):
-- the layers come with the sets.  Sets.lua gives every ordinary trainer a
-- set-up move and status moves from one badge, so Types, Status and Setup
-- start there and Smart (weather, screens, hazards, healing) at three.
-- Aggressive (the strongest attack by the cart's real damage, so the side
-- the Pokemon is better on) comes with them at one badge
-- (physical-special plan, PR 2); it drops Types, as in Polished.  Risky
-- stays at Polished's eight.
Ai.HARD_BADGE_LAYERS = {
  { 0, "BASIC" }, { 1, "TYPES" }, { 1, "STATUS" }, { 1, "SETUP" }, { 1, "AGGRESSIVE" },
  { 3, "SMART" }, { 8, "RISKY" },
}

-- AIScoringPointers: the flag bits' order.
Ai.ORDER = { "BASIC", "SETUP", "TYPES", "OFFENSIVE", "SMART", "OPPORTUNIST",
  "AGGRESSIVE", "CAUTIOUS", "STATUS", "RISKY" }

-- data/battle/ai/*.asm
Ai.STATUS_ONLY = set({ "EFFECT_SLEEP", "EFFECT_TOXIC", "EFFECT_POISON", "EFFECT_PARALYZE",
  "EFFECT_BURN", "EFFECT_FREEZE" })
Ai.ENCORE_MOVES = set({ "AGILITY", "CONVERSION", "DISABLE", "DREAM_EATER", "FOCUS_ENERGY", "GROWTH",
  "HAZE", "HONE_CLAWS", "LEECH_SEED", "LEER", "POISONPOWDER", "ROAR", "SCREECH", "SKILL_SWAP", "SPLASH",
  "STRING_SHOT", "SUBSTITUTE", "SUPER_FANG", "SWORDS_DANCE", "TELEPORT", "TRICK" })
Ai.RESIDUAL_MOVES = set({ "CONVERSION", "FOCUS_ENERGY", "LEECH_SEED", "POISONPOWDER", "SPIKES",
  "STUN_SPORE", "SUBSTITUTE", "THUNDER_WAVE", "TOXIC_SPIKES", "TRANSFORM" })
Ai.RISKY_EFFECTS = set({ "EFFECT_EXPLOSION" })
Ai.STALL_MOVES = set({ "AGILITY", "BARRIER", "BULK_UP", "CALM_MIND", "CONVERSION", "COUNTER",
  "DEFENSE_CURL", "DISABLE", "DRAGON_DANCE", "FOCUS_ENERGY", "GROWL", "GROWTH", "HAZE", "HONE_CLAWS",
  "LEECH_SEED", "LEER", "LIGHT_SCREEN", "RAGE", "REFLECT", "SCREECH", "SKILL_SWAP", "SPLASH",
  "STRING_SHOT", "SUBSTITUTE", "SWORDS_DANCE", "TRANSFORM", "TRICK" })
Ai.USEFUL_MOVES = set({ "DOUBLE_EDGE", "SING", "FLAMETHROWER", "HYDRO_PUMP", "SURF", "ICE_BEAM",
  "BLIZZARD", "HYPER_BEAM", "SLEEP_POWDER", "THUNDERBOLT", "THUNDER", "EARTHQUAKE", "TOXIC", "PSYCHIC_M",
  "HYPNOSIS", "WILL_O_WISP", "RECOVER", "FIRE_BLAST", "FRESH_SNACK", "SUPER_FANG", "MOONBLAST",
  "PLAY_ROUGH", "HURRICANE" })
-- Counter and Mirror Coat: damage sent back, never "the strongest attack".
-- (EFFECT_COUNTER_BY_CATEGORY: both, as the cart registers them, Moves.lua.)
Ai.REFLECTS = set({ "EFFECT_COUNTER", "EFFECT_MIRROR_COAT", "EFFECT_COUNTER_BY_CATEGORY" })
Ai.CONSTANT_DAMAGE = set({ "EFFECT_SUPER_FANG", "EFFECT_STATIC_DAMAGE", "EFFECT_LEVEL_DAMAGE" })

-- constants/move_effect_constants.asm: EFFECT_ATTACK_UP is 34, the stat-up
-- block runs to EFFECT_SHELL_SMASH (56), EFFECT_ATTACK_DOWN is 57 and the
-- stat-down block ends at EFFECT_EVASION_DOWN_2 (70).  AI_Setup compares
-- the effect's number against them.
Ai.EFFECT_ATTACK_UP, Ai.EFFECT_ATTACK_DOWN, Ai.EFFECT_EVASION_DOWN_2 = 34, 57, 70
-- The effects' numbers by name, from the cache's moves (Ai.apply): the
-- engine's move records carry the effect's name but not its number, so
-- without this AI_Setup never saw a stat move in the game (found in phase
-- 18).
Ai.EFFECT_IDS = {}

local DISMISS = 10
Ai.DISMISS = DISMISS

-- `n percent`: n * $ff / 100.
local function pct(n) return math.floor(n * 255 / 100) end
Ai.pct = pct

-- ------------------------------------------------------------- the board
-- What the handlers read, from the battle.  `ai.roll()` is one Random byte.
local alive = Util.alive
local function maxHp(mon) return (mon and (mon.maxHp or (mon.stats and mon.stats.hp))) or 1 end
local function hp(mon) return (mon and mon.hp) or 0 end

-- AICheckEnemyHalfHP and friends: carry when the mon has MORE than the part.
function Ai.aboveHalf(mon) return hp(mon) * 2 > maxHp(mon) end
function Ai.aboveQuarter(mon) return hp(mon) * 4 > maxHp(mon) end
function Ai.atMax(mon) return hp(mon) >= maxHp(mon) end
-- CheckPinch: HP at most a third (GetThirdMaxHP, at least 1).
function Ai.third(mon) return math.max(1, math.floor(maxHp(mon) / 3)) end

-- wEnemyTurnsTaken at the AI's choice: BattleTurn runs IncrementTurnsTaken
-- for the enemy BEFORE AIChooseMove, so it is at least 1 (the engine counts
-- the moves used, 0 on the first turn).  Polished's "enemy's first turn"
-- branches (AI_Setup's stat-up, AI_Cautious' skip, the X items') never run;
-- the cart keeps that on Normal.  On Hard and Ultra (AiSharp)
-- they run: the count is the engine's, 0 on the enemy's first turn.
-- wPlayerTurnsTaken is incremented after the choice, so the player's is
-- the engine's count.
function Ai.enemyTurns(b)
  local turns = b:volatile(b.enemy).turnsTaken or 0
  local sharp = Ai.sharp
  if sharp and sharp.firstTurn(b) then return turns end
  return turns + 1
end
function Ai.playerTurns(b) return b:volatile(b.player).turnsTaken or 0 end

local function stagesOf(b, mon)
  return (b.stages and b.stages[b:sideOf(mon)]) or {}
end

local Identity = require(BASE .. "Identity")
local function hasType(b, mon, t)
  local id = Identity.state.typeId(t)
  for _, x in ipairs(b:battlerTypes(mon) or {}) do if x == id or x == t then return true end end
  return false
end
Ai.hasType = hasType

-- AICompareSpeed: carry when the enemy is faster (a tie is not); Trick Room
-- turns it round (CheckSpeed).
function Ai.enemyFaster(b)
  local e, p = b:effectiveSpeed(b.enemy), b:effectiveSpeed(b.player)
  if (b.trickRoom or 0) > 0 then return e < p end
  return e > p
end

-- The cart's semi-invulnerable states: `vanished` with the charging move's
-- id (Fly, Bounce: flying; Dig: underground).
Ai.FLYING_MOVES = set({ "FLY", "BOUNCE" })
local function vanished(b, mon)
  local v = b:volatile(mon)
  if not v.vanished then return nil end
  local id = v.chargeMove
  if id and Ai.FLYING_MOVES[id] then return "flying" end
  if id == "DIG" then return "underground" end
  return "flying"
end

-- The player's Rollout (SUBSTATUS_ROLLOUT): the ramp on a Rollout-effect move.
local function inRollout(b, mon)
  local v = b:volatile(mon)
  local def = v.rampMove and b:moveDef(v.rampMove)
  return def ~= nil and def.effect == "EFFECT_ROLLOUT", v.rampCount or 0
end

local function weather(b) return Abilities.weather(b) end
local function ability(b, mon) return Abilities.get(b, mon) end
local function abilityAgainst(b, attacker, target) return Abilities.against(b, attacker, target) end
-- GetSolarizedWeather: the weather a battler's own moves meet.  Mega Sol
-- makes it sun for its owner, whatever the field has.
function Ai.weatherFor(b, mon)
  if ability(b, mon) == "MEGA_SOL" then return "sun" end
  return weather(b)
end
local function held(b, mon)
  local effect = HeldItems.held(b, mon)
  return effect
end

local function anyOtherAlive(party, index)
  for i, mon in ipairs(party or {}) do
    if i ~= index and alive(mon) and not mon.isEgg then return true end
  end
  return false
end
function Ai.enemyHasBench(b) return anyOtherAlive(b.enemyParty, b.enemyIndex) end
function Ai.playerLastMon(b) return not anyOtherAlive(b.party, b.playerIndex) end

-- CheckTypeMatchup from the enemy's side: the type rows (Foresight drops
-- the Ghost immunities through matchupsAgainst), the powders into Grass,
-- Overcoat or Safety Goggles, then Levitate and the nullification abilities
-- (Abilities.blocks, which the move itself would meet).  x10: 10 neutral.
function Ai.matchup(b, attacker, defender, def, moveId)
  if not def or not def.type then return 10 end
  local x = EngineDamage.typeMultiplier(def.type, b:battlerTypes(defender) or {},
    b.matchupsAgainst and b:matchupsAgainst(defender) or (b.data.type_chart or {}).matchups)
  if x == 0 then return 0 end
  if Abilities.POWDER_MOVES and Abilities.POWDER_MOVES[moveId] then
    if held(b, defender) == "HELD_SAFETY_GOGGLES" or hasType(b, defender, "GRASS") then return 0 end
  end
  local ok, block = pcall(Abilities.blocks, b, attacker, defender, def, moveId)
  if ok and block and block.how ~= "silent" then return 0 end
  return x
end

-- AIDamageCalc: the cart's damage (Rules.damage) with no roll and no
-- critical: multi-hit moves at 3 hits (4 with Loaded Dice, 5 with Skill
-- Link), double hits at 2, Magnitude at 70, the constant-damage moves by
-- their rule.  A move Rules leaves to the engine gets the engine's estimate.
-- Triple Kick's kicks hit for the power times 1, 2 and 3 (the engine's
-- damageMultiplier), so the move is worth the power times the kicks' sum,
-- on average: Triple Kick's count is a roll of 1 to 3 (10/3), Triple Axel's
-- each later kick lands on its own accuracy roll (Moves.TRIPLE_HIT_ACCURACY:
-- 1 + 2a + 3a^2), and Skill Link lands all three (6).  Before this the AI
-- read a 20-power hit and never chose Triple Axel (boss-sets touch-up,
-- PR 2's probe: 0 of 42 chances).
function Ai.tripleKicks(b, attacker, def, moveId)
  if ability(b, attacker) == "SKILL_LINK" then return 6 end
  local Moves = Ai.Moves or require(BASE .. "Moves")
  if Moves.TRIPLE_HIT_ACCURACY and Moves.TRIPLE_HIT_ACCURACY[moveId] then
    local a = (def.accuracy or 100) / 100
    if a <= 0 or a > 1 then a = 1 end
    return 1 + 2 * a + 3 * a * a
  end
  return 10 / 3
end

-- A two-turn attack of the enemy's (Fly, Dig, Phantom Force: EFFECT_FLY)
-- without a Power Herb lands once in two turns, so it is worth half its
-- hit against a one-turn attack.  The probe found Alolan Marowak still
-- choosing Phantom Force over Flare Blitz once its herb was spent (25 of
-- 38 uses).  The player's own charge moves keep their hit: when one is
-- shown, it lands.
Ai.CHARGE_EFFECTS = { EFFECT_FLY = true }
function Ai.chargeShare(b, attacker, def, damage)
  if not Ai.CHARGE_EFFECTS[def.effect] or attacker ~= b.enemy then return damage end
  if held(b, attacker) == "HELD_POWER_HERB" then return damage end
  return math.floor(damage / 2)
end

-- What a hit is worth when the AI picks its strongest attack on Hard and
-- Ultra: the damage less the recoil the user takes for it (Brave Bird,
-- Double-Edge, Flare Blitz, Wild Charge, Take Down...: a quarter, or a
-- third for Rules.THIRD_RECOIL), unless the hit knocks the player out or
-- the user takes no recoil (Rock Head, Magic Guard).  Before this, Janine's
-- Crobat always took Brave Bird over Poison Jab or Poison Fang, a quarter
-- of each hit coming back for nothing (boss-sets touch-up, after PR 4).
-- Normal keeps Polished's raw damage.
Ai.RECOIL_EFFECTS = { EFFECT_RECOIL_HIT = true, EFFECT_FLARE_BLITZ = true }
function Ai.recoilWorth(b, attacker, defender, def, moveId, damage)
  if not damage or damage <= 0 or not Ai.RECOIL_EFFECTS[def.effect] or moveId == "STRUGGLE" then return damage end
  if not (Ai.value and Ai.value.active and Ai.value.active(b)) then return damage end
  if damage >= hp(defender) then return damage end
  local a = ability(b, attacker)
  if a == "ROCK_HEAD" or a == "MAGIC_GUARD" then return damage end
  local Rules = Ai.Rules or require(BASE .. "Rules")
  local share = Rules.THIRD_RECOIL and Rules.THIRD_RECOIL[moveId] and 3 or 4
  return damage - math.floor(damage / share)
end

function Ai.damage(b, attacker, defender, def, moveId)
  if not def or (def.power or 0) <= 0 then return 0 end
  local effect = def.effect
  if Ai.CONSTANT_DAMAGE[effect] then
    if effect == "EFFECT_SUPER_FANG" then return math.max(1, math.floor(hp(defender) / 2)) end
    if effect == "EFFECT_LEVEL_DAMAGE" then return attacker.level or 1 end
    return def.power or 0
  end
  local power = def.power
  if effect == "EFFECT_MULTI_HIT" then
    local n = 3
    if held(b, attacker) == "HELD_LOADED_DICE" then n = 4 elseif ability(b, attacker) == "SKILL_LINK" then n = 5 end
    power = power * n
  elseif effect == "EFFECT_DOUBLE_HIT" then
    power = power * 2
  elseif effect == "EFFECT_TRIPLE_KICK" then
    power = power * Ai.tripleKicks(b, attacker, def, moveId)
  elseif effect == "EFFECT_MAGNITUDE" then
    power = 70
  end
  local Rules = Ai.Rules or require(BASE .. "Rules")
  local ok, damage = pcall(Rules.damage, {
    battle = b, user = attacker, target = defender, move = def, moveId = moveId,
    opts = { critical = false, noVariation = true, power = power,
      matchups = b.matchupsAgainst and b:matchupsAgainst(defender) or nil },
  })
  if ok and type(damage) == "number" then
    st.stats.cartDamage = st.stats.cartDamage + 1
    damage = Ai.chargeShare(b, attacker, def, damage)
    if ability(b, attacker) == "PARENTAL_BOND" and effect ~= "EFFECT_MULTI_HIT" and effect ~= "EFFECT_DOUBLE_HIT" then
      damage = damage + math.floor(damage / 4)
    end
    return damage
  end
  st.stats.engineDamage = st.stats.engineDamage + 1
  return nil
end

-- The per-choice table the layers share: the battle, the two mons, every
-- move's definition, damage and matchup, computed once.
local function boardOf(view)
  local cart = view.cart
  if cart then return cart end
  local b = st.battle
  if not b then return nil end
  cart = { b = b, enemy = b.enemy, player = b.player, random = view.random,
    moves = {}, byId = {} }
  -- The roll seam: Ai.sharp answers a site's byte on Hard and
  -- Ultra (AiSharp.lua); otherwise, and for a site it leaves alone, the
  -- choice's own Random byte.
  cart.roll = function(site)
    local sharp = Ai.sharp
    local byte = sharp and sharp.byte(site, b)
    if byte then return byte end
    return view.random(256)
  end
  local list = view.context and view.context.moves or {}
  local best, bestWorth, bestIndex = 0, 0, nil
  for i, move in ipairs(list) do
    local def = view.context.moveDef and view.context.moveDef(move.id) or b:moveDef(move.id)
    local entry = { id = move.id, def = def, index = i }
    if def then
      entry.matchup = Ai.matchup(b, b.enemy, b.player, def, move.id)
      local d = Ai.damage(b, b.enemy, b.player, def, move.id)
      if d == nil then
        -- the engine's estimate, as it ranked the move
        d = 0
        local Damage = EngineDamage
        if (def.power or 0) > 0 then
          d = Damage.calc({ level = b.enemy.level or 1, power = def.power, moveType = def.type,
            attacker = { attack = (b.enemy.stats or {}).attack, specialAttack = (b.enemy.stats or {}).specialAttack,
              types = b:battlerTypes(b.enemy) },
            defender = { defense = (b.player.stats or {}).defense, specialDefense = (b.player.stats or {}).specialDefense,
              types = b:battlerTypes(b.player) },
            types = (b.data.type_chart or {}).types, matchups = (b.data.type_chart or {}).matchups,
            critical = false, random = function() return 0 end }) or 0
        end
      end
      entry.damage = d
      -- AI_Aggressive's strongest: power, not Counter; the first of a tie
      -- wins (`jr c` keeps the earlier one only when strictly larger... the
      -- later one replaces it on equal damage).  Not Mirror Coat either,
      -- and not an attack the player is immune to (battle AI audit PR 1:
      -- an immune only attack was "the strongest" and never dismissed).
      -- Not Explosion either (AiSacrifice.lua: its 250 power made every
      -- other attack +1).
      local sacrifice = Ai.sacrifice and Ai.sacrifice.notStrongest(move.id, def)
      local worth = Ai.recoilWorth(b, b.enemy, b.player, def, move.id, d)
      if (def.power or 0) > 0 and not Ai.REFLECTS[def.effect] and entry.matchup ~= 0 and not sacrifice
          and worth >= bestWorth then
        best, bestWorth, bestIndex = d, worth, i
      end
    end
    cart.moves[i] = entry
    cart.byId[move.id] = entry
  end
  cart.best, cart.bestIndex = best, bestIndex
  view.cart = cart
  return cart
end
Ai.board = boardOf

-- Has the enemy (or the player, from the moves it has used) this effect.
local function enemyHas(cart, effect)
  for _, m in ipairs(cart.moves) do if m.def and m.def.effect == effect then return true end end
  return false
end
local function playerHas(b, effect)
  for _, id in ipairs(b:volatile(b.player).usedMoves or {}) do
    local def = b:moveDef(id)
    if def and def.effect == effect then return true end
  end
  return false
end

-- ------------------------------------------------- CheckPlayerMoveTypeMatchups
-- The score (7 to 13, 10 even) of the enemy mon against the player:
-- BASE_AI_SWITCH_SCORE plus how the player's moves do against it, minus how
-- its moves do against the player.  With fewer than four player moves seen,
-- the player's types stand in as STAB moves.  Shared with PR 6b's switch.
local function matchupBits(rows)
  -- e = %ABCD: A has 0.5x, B no attacking move, C has 1x, D has 2x
  local bits = { half = false, none = true, even = false, super = false }
  for _, x in ipairs(rows) do
    bits.none = false
    if x ~= 0 then
      bits.half = true
      if x >= 10 then bits.even = true end
      if x > 10 then bits.super = true end
    end
  end
  return bits
end
local function scoreBits(bits)
  if bits.super then return -1 end
  if bits.even then return 0 end
  if bits.none then return 0 end
  if bits.half then return 1 end
  return 2
end
Ai.matchupBits, Ai.scoreBits = matchupBits, scoreBits

function Ai.matchupScore(b, _enemyMon, enemyTypes, enemyMoves)
  local chart = b.data.type_chart or {}
  local function mult(moveType, types, rows)
    return EngineDamage.typeMultiplier(moveType, types, rows or chart.matchups)
  end
  local playerTypes = b:battlerTypes(b.player) or {}
  -- player's moves against the enemy mon
  local rows, seen = {}, 0
  for _, id in ipairs(b:volatile(b.player).usedMoves or {}) do
    seen = seen + 1
    local def = b:moveDef(id)
    if def and (def.power or 0) > 0 then rows[#rows + 1] = mult(def.type, enemyTypes) end
  end
  if seen < 4 then
    for _, t in ipairs(playerTypes) do rows[#rows + 1] = mult(t, enemyTypes) end
  end
  local score = scoreBits(matchupBits(rows)) + EngineAi.BASE_SWITCH_SCORE
  -- the enemy mon's moves against the player
  local mine = {}
  for _, move in ipairs(enemyMoves or {}) do
    local def = b:moveDef(move.id)
    if def and (def.power or 0) > 0 then
      mine[#mine + 1] = mult(def.type, playerTypes, b.matchupsAgainst and b:matchupsAgainst(b.player))
    end
  end
  return score - scoreBits(matchupBits(mine))
end

-- GetSwitchScores: every live mon of the enemy's party by matchupScore,
-- with its species' types and its moves.  Returns the active mon's score,
-- the best other one (0 when there is none: wEnemyAISwitchScore) and its
-- party index; the first of a tie keeps it.
function Ai.switchScores(b)
  local active, best, bestIndex = 0, 0, nil
  for i, mon in ipairs(b.enemyParty or {}) do
    if alive(mon) then
      local def = b.speciesDef and b:speciesDef(mon)
      local types = (def and def.types) or mon.types or b:battlerTypes(mon) or {}
      local score = Ai.matchupScore(b, mon, types, mon.moves)
      if i == b.enemyIndex then active = score
      elseif score > best then best, bestIndex = score, i end
    end
  end
  return active, best, bestIndex
end

-- ------------------------------------------------- the replacement
-- GetEnemySwitchTarget (engine/battle/core.asm): after a faint, Polished
-- sends the bench's best by GetSwitchScores, the first of a tie; the engine
-- sends the party's first healthy (ai-wild plan, PR 1).  The pick for a
-- trainer battle that is not a link battle, or nil (the engine's own).
-- DIFFICULTY Hard and Ultra answer through Ai.sharp.replacement.
function Ai.replacement(b)
  if type(b) ~= "table" or b.wild or not b.trainer or b.linkBattle then return nil end
  local sharp = Ai.sharp and Ai.sharp.replacement
  if sharp then
    local ok, pick = pcall(sharp, Ai, b)
    if ok and pick then return pick end
  end
  local ok, _, _, index = pcall(Ai.switchScores, b)
  if ok then return index end
  return nil
end

-- The patch: while Battle:resolveFaints runs with the enemy's Pokemon
-- down, Battle.firstHealthy asked about the enemy's party answers
-- Ai.replacement (once per call: the pick is kept, so a second question
-- in the same call gets the same answer).  The player's side and every
-- other caller keep the engine's.
st.replacements = 0
function Ai.patchReplacement(Battle)
  if Battle.cartReplacementPatched then return end
  Battle.cartReplacementPatched = true
  local firstHealthy = Patch.original(Battle, "firstHealthy")
  local resolveFaints = Patch.original(Battle, "resolveFaints")
  local faint = nil -- { battle, pick }
  Patch.wrap(Battle, "firstHealthy", function(party, ...)
    local f = faint
    if f and party ~= nil and party == f.battle.enemyParty then
      if f.pick == nil then
        local ok, pick = pcall(Ai.replacement, f.battle)
        f.pick = ok and pick or false
        if f.pick then st.replacements = st.replacements + 1 end
      end
      local mon = f.pick and party[f.pick]
      if mon and not mon.isEgg and (mon.hp or 0) > 0 then return f.pick end
    end
    return firstHealthy(party, ...)
  end)
  Patch.wrap(Battle, "resolveFaints", function(self, ...)
    local enemy = self and self.enemy
    if not (enemy and (enemy.hp or 0) <= 0 and self.trainer and not self.wild and not self.linkBattle) then
      return resolveFaints(self, ...)
    end
    local previous = faint
    faint = { battle = self, pick = nil }
    local ok, a, b2 = pcall(resolveFaints, self, ...)
    faint = previous
    if not ok then error(a, 0) end
    return a, b2
  end)
end

-- ------------------------------------------------------------- AI_Redundant
-- True when the move would fail because it is already done.
local R = {}
Ai.REDUNDANT = R
R.EFFECT_DREAM_EATER = function(b) return b.player.status ~= "sleep" end
R.EFFECT_HEAL = function(b) return Ai.atMax(b.enemy) end
R.EFFECT_HEALING_LIGHT, R.EFFECT_ROOST = R.EFFECT_HEAL, R.EFFECT_HEAL
R.EFFECT_ROAR = function(b) return Ai.playerLastMon(b) end
R.EFFECT_BATON_PASS = function(b) return not Ai.enemyHasBench(b) end
-- Teleport fails in every trainer battle (the engine's EFFECT_TELEPORT:
-- `if not self.wild then fail`); Polished's switches out, ours does not.
R.EFFECT_TELEPORT = function(b) return not b.wild or not Ai.enemyHasBench(b) end
R.EFFECT_LIGHT_SCREEN = function(b) return ((b.screens or {}).enemy or {}).lightScreen ~= nil
  and (b.screens.enemy.lightScreen or 0) > 0 end
R.EFFECT_REFLECT = function(b) return (((b.screens or {}).enemy or {}).reflect or 0) > 0 end
R.EFFECT_SAFEGUARD = function(b) return (((b.screens or {}).enemy or {}).safeguard or 0) > 0 end
R.EFFECT_FOCUS_ENERGY = function(b) return b:volatile(b.enemy).focusEnergy and true or false end
R.EFFECT_CONFUSE = function(b)
  return b:volatile(b.player).confuseCount ~= nil or (((b.screens or {}).player or {}).safeguard or 0) > 0
end
R.EFFECT_SWAGGER = function(b) return b:volatile(b.player).confuseCount ~= nil end
R.EFFECT_TRANSFORM = function(b) return b:volatile(b.enemy).transformed and true or false end
-- Substitute costs a quarter of the HP: at a quarter or less it fails.
R.EFFECT_SUBSTITUTE = function(b)
  return (b:volatile(b.enemy).substitute or 0) > 0 or not Ai.aboveQuarter(b.enemy)
end
R.EFFECT_LEECH_SEED = function(b) return b:volatile(b.player).leechSeed and true or false end
-- Disable and Encore need a move the player's Pokemon has used: a fresh
-- one (just sent in) has none and both fail.
R.EFFECT_DISABLE = function(b)
  local v = b:volatile(b.player)
  return (v.disabledTurns or 0) > 0 or not v.lastMove
end
R.EFFECT_ENCORE = function(b)
  local v = b:volatile(b.player)
  return (v.encoreTurns or 0) > 0 or not v.lastMove
end
-- Belly Drum fails at half HP or less (CheckUserHasEnoughHP) and does
-- nothing at +6.
R.EFFECT_BELLY_DRUM = function(b)
  if (stagesOf(b, b.enemy).attack or 0) >= 6 then return true end
  return hp(b.enemy) <= math.max(1, math.floor(maxHp(b.enemy) / 2))
end
R.EFFECT_SLEEP_TALK = function(b) return b.enemy.status ~= "sleep" end
R.EFFECT_MEAN_LOOK = function(b) return b:volatile(b.enemy).trapsTarget and true or false end
R.EFFECT_CURSE = function(b)
  if not hasType(b, b.enemy, "GHOST") then return false end
  return b:volatile(b.player).cursed and true or false
end
-- The layers on a side (Moves.lua's cartHazards).
function Ai.hazards(b, side)
  return ((b.cartHazards or {})[side]) or { spikes = 0, toxic = 0 }
end
R.EFFECT_SPIKES = function(b) return (Ai.hazards(b, "player").spikes or 0) >= 3 end
R.EFFECT_TOXIC_SPIKES = function(b) return (Ai.hazards(b, "player").toxic or 0) >= 2 end
R.EFFECT_FORESIGHT = function(b) return b:volatile(b.player).identified and true or false end
R.EFFECT_PERISH_SONG = function(b) return b:volatile(b.player).perish ~= nil end
R.EFFECT_SANDSTORM = function(b) return b.weather == "sandstorm" end
R.EFFECT_HAIL = function(b) return b.weather == "hail" end
R.EFFECT_RAIN_DANCE = function(b) return b.weather == "rain" end
R.EFFECT_SUNNY_DAY = function(b) return b.weather == "sun" end
R.EFFECT_ATTRACT = function(b)
  local Gender = Ai.gender
  local mine, theirs = Gender(b, b.enemy), Gender(b, b.player)
  if not mine or not theirs or mine == theirs then return true end
  return b:volatile(b.player).attract and true or false
end
R.EFFECT_FUTURE_SIGHT = function(b) return (b.moveRuleFutureSight or {}).enemy ~= nil end
R.EFFECT_TRICK_ROOM = function(b) return Ai.enemyFaster(b) end
R.EFFECT_DESTINY_BOND = function(b) return b:volatile(b.enemy).destinyBond and true or false end

-- The mon's gender, "male"/"female" or nil (genderless).
function Ai.gender(b, mon)
  if b.genderOf then return b:genderOf(mon) end
  local g = mon and mon.gender
  if g == "male" or g == "female" then return g end
  if mon and mon.dvs and mon.dvs.female ~= nil and g ~= "unknown" then
    return mon.dvs.female and "female" or "male"
  end
  return nil
end

function Ai.redundant(b, def)
  local fn = R[def.effect]
  return fn ~= nil and fn(b) == true
end

-- ------------------------------------------------------------------ layers
local L = {}
Ai.LAYERS = L

-- AI_Basic
-- An attack the player is immune to fails too: dismissed from no badges in a
-- trainer battle (battle AI audit PR 1; Polished leaves it to AI_Types).
L.BASIC = function(cart, entry, score)
  local b, def = cart.b, entry.def
  if Ai.redundant(b, def) then return score + DISMISS end
  if (def.power or 0) > 0 and entry.matchup == 0 and not b.wild and b.trainer then return score + DISMISS end
  if Ai.STATUS_ONLY[def.effect] then
    if b.player.status then return score + DISMISS end
    if (((b.screens or {}).player or {}).safeguard or 0) > 0 then return score + DISMISS end
  end
  return score
end

-- AI_Setup's stat-down arm on Hard and Ultra, or nil for Polished's: a
-- stat-down on a stat the player raised is no penalty (setup-punish plan;
-- PUNISH encourages it), and otherwise it follows the damage race
-- (AiValue.lua, battle AI audit PR 2).
function Ai.hardDown(cart, entry)
  local sharp, value = Ai.sharp, Ai.value
  if sharp and sharp.setupDown and sharp.setupDown(cart, entry) then return 0 end
  if value and value.down then return value.down(cart, entry) end
  return nil
end

-- AI_Setup: Curse is a stat-up move off a Ghost.
L.SETUP = function(cart, entry, score)
  local b, def = cart.b, entry.def
  local id = def.effectId or Ai.EFFECT_IDS[def.effect] or -1
  local kind
  if def.effect == "EFFECT_CURSE" then
    if hasType(b, b.enemy, "GHOST") then return score end
    kind = "up"
  elseif id >= Ai.EFFECT_ATTACK_UP and id < Ai.EFFECT_ATTACK_DOWN then
    kind = "up"
  elseif id >= Ai.EFFECT_ATTACK_DOWN and id <= Ai.EFFECT_EVASION_DOWN_2 then
    kind = "down"
  else
    return score
  end
  -- DIFFICULTY Hard and Ultra read the damage instead (ai-wild PR 2).
  local sharp = Ai.sharp
  if kind == "up" and sharp and sharp.setup then
    local delta = sharp.setup(cart, entry)
    if delta then return score + delta end
  end
  if kind == "down" then
    local delta = Ai.hardDown(cart, entry)
    if delta then return score + delta end
  end
  local turns = kind == "up" and Ai.enemyTurns(b) or Ai.playerTurns(b)
  if turns == 0 then
    if cart.roll("SETUP_FIRST") < pct(50) + 1 then return score end
    return score - 2
  end
  if cart.roll("SETUP_LATER") < pct(12) then return score end
  return score + 2
end

-- AI_Types: immune is dismissed, super effective with power encouraged,
-- not very effective discouraged when another damaging move has another type.
L.TYPES = function(cart, entry, score)
  local x, def = entry.matchup, entry.def
  if x == 0 then return score + DISMISS end
  if x == 10 then return score end
  if x > 10 then
    if (def.power or 0) > 0 then return score - 1 end
    return score
  end
  for _, other in ipairs(cart.moves) do
    if other.def and other.def.type ~= def.type and (other.def.power or 0) > 0 then return score + 1 end
  end
  return score
end

-- AI_Offensive
L.OFFENSIVE = function(_, entry, score)
  if (entry.def.power or 0) > 0 then return score end
  return score + 2
end

-- AI_Opportunist: one roll for the whole set.
L.OPPORTUNIST = function(cart, entry, score)
  if cart.opportunist == nil then
    local e = cart.enemy
    if Ai.aboveHalf(e) then cart.opportunist = false
    elseif not Ai.aboveQuarter(e) then cart.opportunist = true
    else cart.opportunist = not (cart.roll("OPPORTUNIST") < pct(50) + 1) end
  end
  if cart.opportunist and Ai.STALL_MOVES[entry.id] then return score + 1 end
  return score
end

-- AI_Aggressive: every damaging move but the strongest is discouraged, an
-- ineffective one dismissed; Counter and moves with no power are left.
-- An immune attack is dismissed even when no attack touches (then there is
-- no strongest); Mirror Coat is left alone like Counter (audit PR 1).
L.AGGRESSIVE = function(cart, entry, score)
  local def = entry.def
  if (def.power or 0) <= 0 or Ai.REFLECTS[def.effect] then return score end
  if entry.matchup == 0 then return score + DISMISS end
  if not cart.bestIndex or entry.index == cart.bestIndex then return score end
  return score + 1
end

-- AI_Cautious: one roll per residual move after the first turn.
L.CAUTIOUS = function(cart, entry, score)
  if Ai.enemyTurns(cart.b) == 0 then return score end
  if not Ai.RESIDUAL_MOVES[entry.id] then return score end
  if cart.roll("CAUTIOUS") < pct(90) + 1 then return score + 1 end
  return score
end

-- AI_Status: a status move the player cannot get.
Ai.STATUS_RULES = {
  EFFECT_TOXIC = { "IMMUNITY", "HELD_PREVENT_POISON", "POISON", true },
  EFFECT_POISON = { "IMMUNITY", "HELD_PREVENT_POISON", "POISON", true },
  EFFECT_PARALYZE = { "LIMBER", "HELD_PREVENT_PARALYZE", "ELECTRIC", true },
  EFFECT_BURN = { "WATER_VEIL", "HELD_PREVENT_BURN", "FIRE", false },
  EFFECT_FREEZE = { "MAGMA_ARMOR", "HELD_PREVENT_FREEZE", "ICE", false },
  EFFECT_SLEEP = { "INSOMNIA", "HELD_PREVENT_SLEEP", nil, true },
  EFFECT_CONFUSE = { "OWN_TEMPO", "HELD_PREVENT_CONFUSE", nil, false },
  EFFECT_ATTRACT = { "OBLIVIOUS", nil, nil, false, true },
}
function Ai.statusBlocked(b, entry)
  local def = entry.def
  local rule = Ai.STATUS_RULES[def.effect]
  if not rule then return false end
  local theirs = abilityAgainst(b, b.enemy, b.player)
  if def.effect == "EFFECT_SLEEP" and theirs == "VITAL_SPIRIT" then return true end
  if not rule[5] then
    if rule[3] and hasType(b, b.player, rule[3]) then return true end
    if rule[4] and entry.matchup == 0 then return true end
    if rule[2] and held(b, b.player) == rule[2] then return true end
  end
  if theirs == rule[1] then return true end
  if theirs == "LEAF_GUARD" and weather(b) == "sun" then return true end
  if (b:volatile(b.player).substitute or 0) > 0 then return true end
  return false
end
L.STATUS = function(cart, entry, score)
  -- The engine's records spell the category in lower case ("status"):
  -- until phase 18 this compare never matched in the game.
  if tostring(entry.def.category or "STATUS"):upper() ~= "STATUS" then return score end
  if Ai.statusBlocked(cart.b, entry) then return score + DISMISS end
  return score
end

-- AI_Risky: a KO is greatly encouraged; Explosion only under half HP and
-- then one time in five.
L.RISKY = function(cart, entry, score)
  local def = entry.def
  if (def.power or 0) <= 0 then return score end
  if Ai.RISKY_EFFECTS[def.effect] then
    if Ai.aboveHalf(cart.enemy) then return score end
    if cart.roll("RISKY_EXPLOSION") < pct(79) - 1 then return score end
  end
  -- `cp e / sbc d / jr nc`: a KO is damage above the HP.
  if (entry.damage or 0) > hp(cart.player) then return score - 5 end
  return score
end

-- AI_Smart: the handler for the move's effect.
L.SMART = function(cart, entry, score)
  local handler = Ai.SMART[entry.def.effect]
  if not handler then return score end
  local delta = handler(cart, entry, score)
  return score + (delta or 0)
end

-- --------------------------------------------------------- AI_Smart's table
-- Each answers the change to the move's score (negative encourages).
local S = {}
Ai.SMART = S

-- Each roll names its site (AiSharp.SITES), which only DIFFICULTY Hard and
-- Ultra read; on Normal the name is ignored.
local function r(cart, site) return cart.roll(site) end
local function coin(cart, site) return r(cart, site) < pct(50) + 1 end   -- AI_50_50's carry
local function eighty(cart, site) return r(cart, site) < pct(20) - 1 end -- AI_80_20's carry

S.EFFECT_SLEEP = function(cart)
  if not enemyHas(cart, "EFFECT_DREAM_EATER") then return 0 end
  if coin(cart, "SLEEP_DREAM") then return 0 end
  return -2
end

-- AI_Smart_SpeedControl: dismissed when the enemy already outspeeds.
local function speedControl(cart)
  if Ai.enemyFaster(cart.b) then return DISMISS end
  return 0
end
S.EFFECT_SPEED_UP, S.EFFECT_SPEED_UP_2 = speedControl, speedControl
S.EFFECT_SPEED_DOWN, S.EFFECT_SPEED_DOWN_2 = speedControl, speedControl

S.EFFECT_LEECH_HIT = function(cart, entry)
  local x = entry.matchup
  if x < 10 then
    if r(cart, "LEECH_HIT_WEAK") < pct(39) + 1 then return 0 end
    return 1
  end
  if x == 10 then return 0 end
  if Ai.atMax(cart.enemy) then return 0 end
  if eighty(cart, "LEECH_HIT_HEAL") then return 0 end
  return -1
end

S.EFFECT_EXPLOSION = function(cart)
  local b = cart.b
  if not Ai.enemyHasBench(b) and not Ai.playerLastMon(b) then return 3 end
  if Ai.aboveHalf(cart.enemy) then return 3 end
  if not Ai.aboveQuarter(cart.enemy) then return 0 end
  if r(cart, "EXPLOSION") < pct(8) then return 0 end
  return 3
end

S.EFFECT_DREAM_EATER = function(cart)
  if r(cart, "DREAM_EATER") < pct(10) then return 0 end
  return -3
end

-- AI_Smart_EvasionUp and AI_Smart_AccuracyDown share their tail.
local function evasionTail(cart, delta)
  local b = cart.b
  if b.player.status == "toxic" then
    if r(cart, "EVASION_TAIL_TOXIC") < pct(31) + 1 then return delta end
    return delta - 2
  end
  if b:volatile(b.player).leechSeed then
    if coin(cart, "EVASION_TAIL_SEED") then return delta end
    return delta - 1
  end
  local es, ps = stagesOf(b, b.enemy), stagesOf(b, b.player)
  if (ps.accuracy or 0) >= (es.evasion or 0) and inRollout(b, b.player) then return delta - 2 end
  return delta + 1
end
S.EFFECT_EVASION_UP = function(cart)
  local b, e = cart.b, cart.enemy
  if (stagesOf(b, e).evasion or 0) >= 6 then return DISMISS end
  if Ai.atMax(e) then
    if b.player.status == "toxic" then return -2 end
    if r(cart, "EVASION_UP_FULL") < pct(70) then return -2 end
    return evasionTail(cart, 0)
  end
  if Ai.aboveQuarter(e) then
    if r(cart, "EVASION_UP_QUARTER") < pct(4) then return -2 end
    if Ai.aboveHalf(e) then
      if eighty(cart, "EVASION_UP_HALF") then return -2 end
      return evasionTail(cart, 0)
    end
    if coin(cart, "EVASION_UP_MID") then return evasionTail(cart, 0) end
  end
  return evasionTail(cart, 2)
end
S.EFFECT_ACCURACY_DOWN = function(cart)
  local b, e, p = cart.b, cart.enemy, cart.player
  if Ai.atMax(p) and Ai.aboveHalf(e) then
    if b.player.status == "toxic" then return -2 end
    if r(cart, "ACCURACY_DOWN_FULL") < pct(70) then return -2 end
    return evasionTail(cart, 0)
  end
  if Ai.aboveQuarter(p) then
    if r(cart, "ACCURACY_DOWN_QUARTER") < pct(4) then return -2 end
    if Ai.aboveHalf(p) then
      if eighty(cart, "ACCURACY_DOWN_HALF") then return -2 end
      return evasionTail(cart, 0)
    end
    if coin(cart, "ACCURACY_DOWN_MID") then return evasionTail(cart, 0) end
  end
  return evasionTail(cart, 2)
end

S.EFFECT_ALWAYS_HIT = function(cart)
  local b = cart.b
  if (stagesOf(b, b.enemy).accuracy or 0) <= -3 or (stagesOf(b, b.player).evasion or 0) >= 3 then
    if eighty(cart, "ALWAYS_HIT") then return 0 end
    return -2
  end
  return 0
end

local STATS7 = { "attack", "defense", "speed", "specialAttack", "specialDefense", "accuracy", "evasion" }
S.EFFECT_HAZE = function(cart)
  local b = cart.b
  local es, ps = stagesOf(b, b.enemy), stagesOf(b, b.player)
  local want = false
  for _, k in ipairs(STATS7) do if (es[k] or 0) <= -3 then want = true end end
  for _, k in ipairs(STATS7) do if (ps[k] or 0) >= 3 then want = true end end
  if not want then return 1 end
  if r(cart, "HAZE") < pct(16) then return 0 end
  return -1
end

-- AI_Smart_Roar and AI_Smart_MeanLook call CheckPlayerMoveTypeMatchups,
-- which leaves wEnemyAISwitchScore alone, and then read it: what they get
-- is the last GetSwitchScores' best bench score.  The cart reads a fresh one.
local function switchScore(cart)
  if cart.switchScore == nil then
    local _, best = Ai.switchScores(cart.b)
    cart.switchScore = best
  end
  return cart.switchScore
end
S.EFFECT_ROAR = function(cart)
  if switchScore(cart) < EngineAi.BASE_SWITCH_SCORE then return 0 end
  return 1
end

S.EFFECT_HEAL = function(cart)
  local e = cart.enemy
  if hp(e) <= Ai.third(e) then return -2 end
  if hp(e) < math.floor(maxHp(e) / 2) then return -1 end
  if hp(e) < Ai.third(e) * 2 then return 0 end
  return 2
end
S.EFFECT_ROOST = S.EFFECT_HEAL
S.EFFECT_HEALING_LIGHT = function(cart, entry, score)
  local d = S.EFFECT_HEAL(cart, entry, score)
  local w = Ai.weatherFor(cart.b, cart.b.enemy)
  if not w then return d end
  if w == "sun" then return d - 1 end
  return d + 1
end

S.EFFECT_TOXIC = function(cart)
  if Ai.aboveHalf(cart.player) then return 0 end
  return 1
end
S.EFFECT_LEECH_SEED = S.EFFECT_TOXIC

S.EFFECT_LIGHT_SCREEN = function(cart)
  if Ai.atMax(cart.enemy) then return 0 end
  if r(cart, "LIGHT_SCREEN") < pct(8) then return 0 end
  return 1
end
S.EFFECT_REFLECT = S.EFFECT_LIGHT_SCREEN

S.EFFECT_TRAP = function(cart)
  local b = cart.b
  local pv = b:volatile(b.player)
  local encourage = false
  if not ((pv.wrapCount or 0) > 0 or hasType(b, b.player, "GHOST")) then
    encourage = b.player.status == "toxic" or pv.attract or pv.identified or inRollout(b, b.player)
      or Ai.playerTurns(b) == 0
  end
  if encourage then
    if not Ai.aboveQuarter(cart.enemy) then return 0 end
    if coin(cart, "TRAP_ENCOURAGE") then return 0 end
    return -2
  end
  if coin(cart, "TRAP_DISCOURAGE") then return 0 end
  return 1
end

S.EFFECT_CONFUSE = function(cart)
  local p = cart.player
  if Ai.aboveHalf(p) then return 0 end
  local d = 0
  if not (r(cart, "CONFUSE") < pct(10)) then d = 1 end
  if Ai.aboveQuarter(p) then return d end
  return d + 1
end

S.EFFECT_SP_DEF_UP_2 = function(cart)
  local b = cart.b
  if not Ai.aboveHalf(cart.enemy) then return 1 end
  local s = stagesOf(b, b.enemy).specialDefense or 0
  if s >= 4 then return 1 end
  if s >= 2 then return 0 end
  if eighty(cart, "SP_DEF_UP_2") then return 0 end
  return -2
end

-- AI_Smart_AvoidIfProtect: a two-turn move into a Protect or Endure the
-- player has shown, unless a Power Herb makes it one turn.
local function avoidIfProtect(cart)
  local b = cart.b
  if held(b, b.enemy) == "HELD_POWER_HERB" then return 0 end
  if playerHas(b, "EFFECT_PROTECT") or playerHas(b, "EFFECT_ENDURE") then return DISMISS end
  return 0
end
S.EFFECT_FLY = function(cart)
  local b = cart.b
  if vanished(b, b.player) then
    if not Ai.enemyFaster(b) then return 0 end
    return -3
  end
  return avoidIfProtect(cart)
end

S.EFFECT_TRICK_ROOM = function(cart)
  if Ai.enemyFaster(cart.b) then return DISMISS end
  if (cart.b.trickRoom or 0) > 0 then return 0 end
  return -3
end

S.EFFECT_PARALYZE = function(cart)
  local b = cart.b
  if not Ai.aboveQuarter(cart.player) then
    if coin(cart, "PARALYZE_LOW") then return 0 end
    return 1
  end
  if Ai.enemyFaster(b) then return 0 end
  if not Ai.aboveQuarter(cart.enemy) then return 0 end
  if eighty(cart, "PARALYZE") then return 0 end
  return -2
end

S.EFFECT_SPEED_DOWN_HIT = function(cart, entry)
  local b = cart.b
  if entry.id ~= "ICY_WIND" then return 0 end
  if not Ai.aboveQuarter(cart.enemy) then return 0 end
  if Ai.playerTurns(b) ~= 0 then return 0 end
  if Ai.enemyFaster(b) then return 0 end
  if r(cart, "ICY_WIND") < pct(12) then return 0 end
  return -2
end

S.EFFECT_SUBSTITUTE = function(cart)
  if Ai.aboveHalf(cart.enemy) then return 0 end
  return DISMISS
end

S.EFFECT_HYPER_BEAM = function(cart)
  if Ai.aboveHalf(cart.enemy) then
    if r(cart, "HYPER_BEAM_HIGH") < pct(16) then return 0 end
    if coin(cart, "HYPER_BEAM_HIGH_COIN") then return 1 end
    return 2
  end
  if Ai.aboveQuarter(cart.enemy) then return 0 end
  if coin(cart, "HYPER_BEAM_LOW") then return 0 end
  return -1
end

S.EFFECT_RAGE = function(cart)
  local b = cart.b
  if b:volatile(b.enemy).rage then
    if coin(cart, "RAGE_ON") then return 0 end
    return -1
  end
  if not Ai.aboveHalf(cart.enemy) then return 1 end
  -- "50%": AI_80_20 then `ret nc`, so it encourages on the 20% side.
  if eighty(cart, "RAGE") then return -1 end
  return 0
end

-- Counter and Mirror Coat: the REFLECT layer below (no flag), not here.

S.EFFECT_ENCORE = function(cart)
  local b = cart.b
  if not Ai.enemyFaster(b) then return 3 end
  local last = b:volatile(b.player).lastMove
  if not last then return DISMISS end
  local def = b:moveDef(last)
  local weak = true
  if def and (def.power or 0) > 0 then
    local x = Ai.matchup(b, b.player, b.enemy, def, last)
    if x < 10 then
      if x ~= 0 then return 0 end
      weak = false
    end
  end
  if weak and not Ai.ENCORE_MOVES[last] then return 3 end
  if r(cart, "ENCORE") < pct(28) - 1 then return 0 end
  return -2
end

S.EFFECT_PAIN_SPLIT = function(cart)
  if hp(cart.player) >= hp(cart.enemy) * 2 then return 0 end
  return 1
end

S.EFFECT_SLEEP_TALK = function(cart)
  local e = cart.enemy
  local wake = ability(cart.b, e) == "EARLY_BIRD" and 3 or 2
  local turns = (e.status == "sleep") and (e.statusTurns or 0) or 0
  if turns < wake then return DISMISS end
  return -10
end

S.EFFECT_DESTINY_BOND = function(cart)
  if not Ai.aboveQuarter(cart.enemy) then return 0 end
  return 1
end

S.EFFECT_HEAL_BELL = function(cart)
  local b = cart.b
  local any = false
  for _, mon in ipairs(b.enemyParty or {}) do
    if alive(mon) and mon.status then any = true end
  end
  if not any then
    if b.enemy.status then return 0 end
    return DISMISS
  end
  local d = 0
  if b.enemy.status then d = -1 end
  if b.enemy.status ~= "sleep" and b.enemy.status ~= "freeze" then return d end
  if coin(cart, "HEAL_BELL") then return d end
  return d - 2
end

-- Armor Tail blocks priority moves (3.3.0).  Sucker Punch has priority but
-- an effect of its own; Mold Breaker gets both through (abilityAgainst).
local function armorTail(b) return abilityAgainst(b, b.enemy, b.player) == "ARMOR_TAIL" end

S.EFFECT_SUCKER_PUNCH = function(cart)
  return armorTail(cart.b) and DISMISS or 0
end

S.EFFECT_PRIORITY_HIT = function(cart, entry)
  local b = cart.b
  if armorTail(b) then return DISMISS end
  if Ai.enemyFaster(b) then return 0 end
  if vanished(b, b.player) then return DISMISS end
  if (entry.damage or 0) <= hp(cart.player) then return 0 end
  return -3
end

S.EFFECT_DISABLE = function(cart, entry)
  local b = cart.b
  if Ai.enemyFaster(b) then
    local last = b:volatile(b.player).lastMove
    if last and Ai.USEFUL_MOVES[last] then
      if r(cart, "DISABLE_USEFUL") < pct(39) + 1 then return 0 end
      return -1
    end
    if (entry.def.power or 0) > 0 then return 0 end
  end
  if r(cart, "DISABLE") < pct(8) then return 0 end
  return 1
end

S.EFFECT_MEAN_LOOK = function(cart)
  local b = cart.b
  if not Ai.aboveHalf(cart.enemy) then return 1 end
  if Ai.playerLastMon(b) then return DISMISS end
  if hasType(b, b.player, "GHOST") then return DISMISS end
  local pv = b:volatile(b.player)
  if b.player.status == "toxic" or pv.attract or pv.identified or inRollout(b, b.player) then
    if eighty(cart, "MEAN_LOOK") then return 0 end
    return -3
  end
  if switchScore(cart) >= EngineAi.BASE_SWITCH_SCORE + 1 then return 0 end
  return 1
end

S.EFFECT_FLARE_BLITZ = function(cart)
  if cart.enemy.status ~= "freeze" then return 0 end
  return -5
end
S.EFFECT_SACRED_FIRE = S.EFFECT_FLARE_BLITZ

-- AI_OpponentCanSwitch: the player has a bench and nothing holds it.
function Ai.playerCanSwitch(b)
  if Ai.playerLastMon(b) then return false end
  if held(b, b.player) == "HELD_SHED_SHELL" then return true end
  if hasType(b, b.player, "GHOST") then return true end
  if (b:volatile(b.player).wrapCount or 0) > 0 then return false end
  if b:volatile(b.enemy).trapsTarget then return false end
  return true
end

S.EFFECT_CURSE = function(cart)
  local b = cart.b
  if not hasType(b, b.enemy, "GHOST") then return 0 end
  if b:volatile(b.player).cursed then return DISMISS end
  local d = 0
  if Ai.enemyHasBench(b) then d = d - 1 end
  if Ai.playerCanSwitch(b) then d = d + 1 end
  if Ai.aboveQuarter(cart.enemy) then return d end
  return d - 2
end

S.EFFECT_PROTECT = function(cart)
  local b = cart.b
  local ev, pv = b:volatile(b.enemy), b:volatile(b.player)
  local function discourage(extra)
    if r(cart, "PROTECT_DISCOURAGE") < pct(8) then return extra end
    return extra + 2
  end
  if (ev.protectCount or 0) > 0 then return discourage(1) end
  if pv.lockOn then return discourage(0) end
  local encourage = pv.chargeMove ~= nil
  if not encourage then
    local rolling, count = inRollout(b, b.player)
    if not rolling then return discourage(0) end
    encourage = b.player.status == "toxic" or pv.leechSeed or pv.cursed or count >= 3
    if not encourage then return discourage(0) end
  end
  if eighty(cart, "PROTECT_ENCOURAGE") then return 0 end
  return -1
end

S.EFFECT_FORESIGHT = function(cart)
  local b = cart.b
  if (stagesOf(b, b.enemy).accuracy or 0) <= -3 or (stagesOf(b, b.player).evasion or 0) >= 3
      or hasType(b, b.player, "GHOST") then
    if r(cart, "FORESIGHT_WANT") < pct(39) + 1 then return 0 end
    return -2
  end
  if r(cart, "FORESIGHT") < pct(8) then return 0 end
  return 1
end

S.EFFECT_PERISH_SONG = function(cart)
  local b = cart.b
  local no = 5
  if not Ai.enemyHasBench(b) then return no end
  if b:volatile(b.player).perish ~= nil then return no end
  if abilityAgainst(b, b.enemy, b.player) == "SOUNDPROOF" then return no end
  if switchScore(cart) == 0 then return no end
  if Ai.playerLastMon(b) then return -3 end
  if hasType(b, b.player, "GHOST") or held(b, b.player) == "HELD_SHED_SHELL" then return 0 end
  if (b:volatile(b.player).wrapCount or 0) > 0 or b:volatile(b.enemy).trapsTarget then return -3 end
  return 0
end

S.EFFECT_ENDURE = function(cart)
  local b = cart.b
  if (b:volatile(b.enemy).protectCount or 0) > 0 then return 2 end
  if Ai.atMax(cart.enemy) then return 2 end
  if Ai.aboveQuarter(cart.enemy) then return 1 end
  if enemyHas(cart, "EFFECT_REVERSAL") then
    if eighty(cart, "ENDURE_REVERSAL") then return 0 end
    return -3
  end
  if not b:volatile(b.enemy).lockOn then return 0 end
  if coin(cart, "ENDURE_LOCK_ON") then return 0 end
  return -2
end

S.EFFECT_ROLLOUT = function(cart)
  local b = cart.b
  local e, ev = cart.enemy, b:volatile(cart.enemy)
  local function maybe()
    if eighty(cart, "ROLLOUT_HELD_BACK") then return 0 end
    return 1
  end
  if ev.attract or ev.confuseCount ~= nil or e.status == "paralyze" then return maybe() end
  if not Ai.aboveQuarter(e) then return maybe() end
  if (stagesOf(b, e).accuracy or 0) < 0 or (stagesOf(b, b.player).evasion or 0) >= 1 then return maybe() end
  if r(cart, "ROLLOUT") < pct(79) - 1 then return -2 end
  return 0
end

S.EFFECT_ATTRACT = function(cart)
  local b = cart.b
  if Ai.playerTurns(b) == 0 then
    if r(cart, "ATTRACT_FIRST") < pct(79) - 1 then return -1 end
    return 0
  end
  if eighty(cart, "ATTRACT_LATER") then return 0 end
  return 1
end
-- Swagger shares Attract's rule on Normal; on Hard and Ultra AiValue's
-- VALUE layer scores it (battle AI audit PR 2).
S.EFFECT_SWAGGER = function(cart, entry)
  local value = Ai.value
  if value and value.active and value.active(cart.b) then return 0 end
  return S.EFFECT_ATTRACT(cart, entry)
end

S.EFFECT_SAFEGUARD = function(cart)
  if Ai.aboveHalf(cart.player) then return 0 end
  if eighty(cart, "SAFEGUARD") then return 0 end
  return 1
end

-- AI_Smart_Earthquake / Magnitude (on Dig) and AI_Smart_Gust (on Fly).
-- The player's last move, as Polished's wCurPlayerMove holds it when the
-- AI chooses (before the player's menu): not this turn's choice.
local function predicted(cart, moveId, state)
  local b = cart.b
  if b:volatile(b.player).lastMove ~= moveId then return 0 end
  if vanished(b, b.player) == state then
    if not Ai.enemyFaster(b) then return 0 end
    return -2
  end
  if Ai.enemyFaster(b) then return 0 end
  if coin(cart, "PREDICTED") then return 0 end
  return -1
end
S.EFFECT_EARTHQUAKE = function(cart) return predicted(cart, "DIG", "underground") end
S.EFFECT_MAGNITUDE = S.EFFECT_EARTHQUAKE
S.EFFECT_GUST = function(cart) return predicted(cart, "FLY", "flying") end

S.EFFECT_BATON_PASS = function(cart)
  local b = cart.b
  local sum = 0
  for _, k in ipairs(STATS7) do sum = sum + (stagesOf(b, b.enemy)[k] or 0) end
  if sum < 0 then return 2 end
  if sum < 3 then return 0 end
  return -2
end

S.EFFECT_PURSUIT = function(cart)
  if not Ai.aboveQuarter(cart.player) then
    if coin(cart, "PURSUIT_LOW") then return 0 end
    return -2
  end
  if eighty(cart, "PURSUIT") then return 0 end
  return 1
end

S.EFFECT_RAPID_SPIN = function(cart)
  local b = cart.b
  local ev = b:volatile(b.enemy)
  if (ev.wrapCount or 0) > 0 or ev.leechSeed or (Ai.hazards(b, "enemy").spikes or 0) >= 3 then
    if eighty(cart, "RAPID_SPIN") then return 0 end
    return -2
  end
  return 0
end

-- AI_Smart_Weather: one weather move, so the redundant one is dismissed.
local function weatherMove(kind)
  return function(cart)
    local now = cart.b.weather
    if now == kind then return DISMISS end
    local d = -1
    if now then d = d - 1 end
    if Ai.aboveHalf(cart.enemy) then return d end
    return d + 2
  end
end
S.EFFECT_RAIN_DANCE = weatherMove("rain")
S.EFFECT_SUNNY_DAY = weatherMove("sun")
S.EFFECT_SANDSTORM = weatherMove("sandstorm")
S.EFFECT_HAIL = weatherMove("hail")

S.EFFECT_BELLY_DRUM = function(cart)
  local b = cart.b
  if (stagesOf(b, b.enemy).attack or 0) >= 3 then return 5 end
  if Ai.atMax(cart.enemy) then return 0 end
  if Ai.aboveHalf(cart.enemy) then return 1 end
  return 6
end

S.EFFECT_JUMP_KICK = function(cart)
  local b = cart.b
  if abilityAgainst(b, b.enemy, b.player) == "NO_GUARD" or ability(b, b.enemy) == "NO_GUARD" then return 0 end
  if not Ai.enemyFaster(b) then return 0 end
  if not vanished(b, b.player) then return 0 end
  return DISMISS
end

S.EFFECT_FUTURE_SIGHT = function(cart)
  local b = cart.b
  if not Ai.enemyFaster(b) then return 1 end
  if not vanished(b, b.player) then return 1 end
  return -2
end

S.EFFECT_STOMP = function(cart)
  local b = cart.b
  if not b:volatile(b.player).minimized then return 0 end
  if eighty(cart, "STOMP") then return 0 end
  return -1
end
S.EFFECT_BODY_SLAM = S.EFFECT_STOMP

S.EFFECT_SOLAR_BEAM = function(cart)
  local b = cart.b
  if b.weather == "sun" or ability(b, b.enemy) == "MEGA_SOL" then return 0 end
  if not enemyHas(cart, "EFFECT_SUNNY_DAY") then return avoidIfProtect(cart) end
  return 2
end
S.EFFECT_SOLARBEAM = S.EFFECT_SOLAR_BEAM

S.EFFECT_THUNDER = function(cart)
  if cart.b.weather ~= "sun" then return 0 end
  if r(cart, "THUNDER") < pct(10) then return 0 end
  return 1
end

-- ------------------------------------------------- switching (PR 6b)
-- TRNATTR_AI_ITEM_SWITCH's low byte: the switch style and the item style.
Ai.SWITCH_OFTEN, Ai.SWITCH_RARELY, Ai.SWITCH_SOMETIMES = 0x01, 0x02, 0x04
Ai.ALWAYS_USE, Ai.UNKNOWN_USE, Ai.CONTEXT_USE = 0x10, 0x20, 0x40

local function bit(byte, mask) return math.floor((byte or 0) / mask) % 2 == 1 end
function Ai.itemSwitchByte(b)
  local a = b.trainer and b.trainer.attributes
  return type(a) == "table" and (a[6] or 0) or 0
end

-- AIWantsSwitchCheck: 0 (no switch) or $10/$20/$30 with the party index.
function Ai.wantsSwitch(b)
  local active, best, index = Ai.switchScores(b)
  if best == 0 or not index then return 0, nil end
  if b:volatile(b.enemy).perish == 1 then
    if best < 8 then return 0, nil end
    return 0x30, index
  end
  local d = best - active + 7
  if d < 8 then return 0, nil end
  if d >= 12 then return 0x30, index end
  if d >= 10 then return 0x20, index end
  if d >= 9 then return 0x10, index end
  return 0, nil
end

-- SwitchOften / SwitchRarely / SwitchSometimes: the byte against the weight.
-- Each row is { threshold, switch on carry }: $30's rows switch on NO carry.
Ai.SWITCH_ROLLS = {
  [Ai.SWITCH_OFTEN] = { [0x10] = { pct(50) + 1, true }, [0x20] = { pct(79) - 1, true }, [0x30] = { pct(4), false } },
  [Ai.SWITCH_RARELY] = { [0x10] = { pct(8), true }, [0x20] = { pct(12), true }, [0x30] = { pct(79) - 1, false } },
  [Ai.SWITCH_SOMETIMES] = { [0x10] = { pct(20) - 1, true }, [0x20] = { pct(50) + 1, true }, [0x30] = { pct(20) - 1, false } },
}

-- AI_UserCanSwitch for the enemy: a live bench, then Shed Shell, Run Away
-- and a Ghost type get out of anything; a trapping ability or a wrap holds.
function Ai.enemyCanSwitch(b)
  if not Ai.enemyHasBench(b) then return false end
  if held(b, b.enemy) == "HELD_SHED_SHELL" then return true end
  if ability(b, b.enemy) == "RUN_AWAY" or hasType(b, b.enemy, "GHOST") then return true end
  local P = Ai.Abilities2 or require(BASE .. "Abilities2")
  if P.trappedBy and P.trappedBy(b, b.enemy) then return false end
  if (b:volatile(b.enemy).wrapCount or 0) > 0 then return false end
  return true
end

-- ------------------------------------------- nothing works: switch out
-- Every move of the Pokemon out fails for sure: the scoring dismisses
-- them all and the choice falls to the least bad of the useless ones
-- (playtest, 2026-11-27: a Dragonite with Thunder Wave, Attract, Outrage
-- and ExtremeSpeed against a paralyzed male Mismagius used Thunder Wave
-- and Attract; another trainer used Outrage into it).  The class's switch
-- style never came into it, and most classes have none.  Not Polished's.
--
-- A move fails for sure by AI_Basic's own tests: an attack the player is
-- immune to, a move that is already done (Ai.REDUNDANT, the Pokemon out
-- only), a status move on a Pokemon with a status or one its ability,
-- type, item or Substitute blocks.
function Ai.surelyFails(b, mon, def, id)
  if not def then return false end
  local okM, matchup = pcall(Ai.matchup, b, mon, b.player, def, id)
  if not okM then return false end
  if (def.power or 0) > 0 then return matchup == 0 end
  if Ai.REFLECTS[def.effect] then return false end
  if mon == b.enemy and Ai.redundant(b, def) then return true end
  if Ai.STATUS_ONLY[def.effect] and b.player.status then return true end
  if tostring(def.category or "STATUS"):upper() == "STATUS" and mon == b.enemy then
    return Ai.statusBlocked(b, { def = def, matchup = matchup })
  end
  return false
end

-- Does every usable move of `mon` fail for sure?  False for a Pokemon
-- with no usable move (Struggle) or locked into one (the engine's).
function Ai.nothingWorks(b, mon)
  mon = mon or b.enemy
  if not mon then return false end
  local any = false
  for _, move in ipairs(mon.moves or {}) do
    local id = type(move) == "table" and move.id or move
    local usable = (type(move) ~= "table" or (move.pp or 0) > 0)
      and not (mon == b.enemy and b.moveDisabled and b:moveDisabled(mon, id))
    if id and usable then
      any = true
      if not Ai.surelyFails(b, mon, b:moveDef(id), id) then return false end
    end
  end
  return any
end

-- The bench Pokemon to bring in when nothing works, or nil: one with a
-- move that may work, the best by Polished's matchup score (the first of a
-- tie).
function Ai.stuckSwitch(b)
  if b.wild or not b.trainer or b.linkBattle then return nil end
  if Ai.enemyLockedIn(b) or not Ai.nothingWorks(b, b.enemy) then return nil end
  local best, bestIndex
  for i, mon in ipairs(b.enemyParty or {}) do
    if i ~= b.enemyIndex and alive(mon) and not Ai.nothingWorks(b, mon) then
      local def = b.speciesDef and b:speciesDef(mon)
      local types = (def and def.types) or mon.types or b:battlerTypes(mon) or {}
      local score = Ai.matchupScore(b, mon, types, mon.moves)
      if not best or score > best then best, bestIndex = score, i end
    end
  end
  if bestIndex then st.stats.stuckSwitches = (st.stats.stuckSwitches or 0) + 1 end
  return bestIndex
end

-- AI_MaybeSwitch: the party index to switch to, or nil.
function Ai.maybeSwitch(b, roll)
  if b.wild or not b.trainer then return nil end
  if not Ai.enemyCanSwitch(b) then return nil end
  -- Every move fails for sure: out, whatever the class's style.
  local stuck = Ai.stuckSwitch(b)
  if stuck then return stuck end
  -- A knock-out in hand: finish first (AiFinishFirst.lua).  Perish Song at
  -- one is no voluntary switch.
  if Ai.finishFirst and b:volatile(b.enemy).perish ~= 1 and Ai.finishFirst.finishes(Ai, b) then return nil end
  -- Boosts it built stay with it (AiSacrifice.lua).
  if Ai.sacrifice and Ai.sacrifice.keepsBoosts(Ai, b) then return nil end
  -- Just switched in, or would swap back the one just switched out.
  if Ai.sacrifice and Ai.sacrifice.pingPong(b) then return nil end
  local byte = Ai.itemSwitchByte(b)
  local style
  for _, mask in ipairs({ Ai.SWITCH_OFTEN, Ai.SWITCH_RARELY, Ai.SWITCH_SOMETIMES }) do
    if bit(byte, mask) then style = mask break end
  end
  if not style then return nil end
  local weight, index = Ai.wantsSwitch(b)
  if weight == 0 then return nil end
  if Ai.sacrifice and Ai.sacrifice.pingPong(b, index) then return nil end
  local row = Ai.SWITCH_ROLLS[style][weight]
  local carry = roll(("SWITCH_%X"):format(weight / 16)) < row[1]
  if carry == row[2] then return index end
  return nil
end

-- AIChooseMove: the AI scores its moves with Encore and the
-- Choice lock lifted.  If the move it wants cannot be used under the lock,
-- it pretends to have Perish 1 and runs AI_MaybeSwitch, which makes a switch
-- likely whenever the bench has a decent mon.  Returns the party index to
-- switch to, or nil.  A move in mid-charge or Bide picks nothing.
function Ai.lockedSwitch(b, roll)
  if b.wild or not b.trainer then return nil end
  local state = b:volatile(b.enemy)
  if state.chargeMove or state.bideTurns then return nil end
  local encore, slot = state.encore, state.cartChoiceSlot
  local effect = held(b, b.enemy)
  local choiceLocked = slot ~= nil and (effect == "HELD_CHOICE" or ability(b, b.enemy) == "GORILLA_TACTICS")
  if not encore and not choiceLocked then return nil end
  state.encore, state.cartChoiceSlot = nil, nil
  local ok, want = pcall(b.enemyMove, b)
  state.encore, state.cartChoiceSlot = encore, slot
  if not ok or not want then return nil end
  local usable
  if encore then
    usable = want == encore
  else
    usable = not b:moveDisabled(b.enemy, want)
  end
  if usable then return nil end
  local perish = state.perish
  state.perish = 1
  local index = Ai.maybeSwitch(b, roll)
  state.perish = perish
  return index
end

-- ---------------------------------------------------- items (PR 6b)
-- AI_Items' order, by the engine's item ids (Polished's X Sp.Atk is the
-- engine's X_SPECIAL).
Ai.ITEM_ORDER = { "FULL_RESTORE", "MAX_POTION", "HYPER_POTION", "SUPER_POTION", "POTION", "FULL_HEAL",
  "GUARD_SPEC", "DIRE_HIT", "X_ATTACK", "X_DEFEND", "X_SPEED", "X_SP_ATK", "X_SPECIAL", "X_SP_DEF",
  "X_ACCURACY" }
Ai.X_STATS = { X_ATTACK = "attack", X_DEFEND = "defense", X_SPEED = "speed", X_SP_ATK = "specialAttack",
  X_SPECIAL = "specialAttack", X_SP_DEF = "specialDefense", X_ACCURACY = "accuracy" }

-- .IsHighestLevel
function Ai.isHighestLevel(b)
  local top = 0
  for _, mon in ipairs(b.enemyParty or {}) do top = math.max(top, mon.level or 0) end
  return (b.enemy.level or 0) >= top
end

-- .Status: a status worth a Full Heal.
local function statusWorth(b, byte, roll)
  local e = b.enemy
  if not e.status then return false end
  if bit(byte, Ai.CONTEXT_USE) then
    if e.status == "toxic" and (e.toxicCounter or 0) >= 4 and roll("FULL_HEAL_TOXIC") < pct(50) + 1 then return true end
    return e.status == "freeze" or e.status == "sleep"
  end
  if bit(byte, Ai.ALWAYS_USE) then return true end
  return roll("FULL_HEAL") < pct(20) - 1
end

-- .HealItem
local function healWorth(b, byte, roll)
  local e = b.enemy
  if bit(byte, Ai.CONTEXT_USE) then
    if Ai.aboveHalf(e) then return false end
    if not Ai.aboveQuarter(e) then return true end
    return roll("HEAL_CONTEXT") < pct(20) - 1
  end
  if Ai.aboveHalf(e) then return false end
  if bit(byte, Ai.UNKNOWN_USE) then
    if Ai.aboveQuarter(e) then return false end
    return not (roll("HEAL_UNKNOWN") < pct(20) - 1)
  end
  if not Ai.aboveQuarter(e) then return true end
  return roll("HEAL") < pct(50) + 1
end

-- .XItem
local function xWorth(b, byte, roll)
  if Ai.enemyTurns(b) == 0 then
    if bit(byte, Ai.ALWAYS_USE) then return true end
    if roll("X_FIRST_TURN") < pct(50) + 1 then return false end
    if bit(byte, Ai.CONTEXT_USE) then return true end
    return not (roll("X_FIRST_TURN_UNKNOWN") < pct(50) + 1)
  end
  if not bit(byte, Ai.ALWAYS_USE) then return false end
  return roll("X_LATER") < pct(20) - 1
end

-- AI_TryItem: the item to use, or nil.
function Ai.tryItem(b, roll)
  if b.wild or not b.trainer then return nil end
  local carried = {}
  for _, id in ipairs(b.trainer.items or {}) do if id then carried[id] = true end end
  if next(carried) == nil or not Ai.isHighestLevel(b) then return nil end
  -- A knock-out in hand: no item (AiFinishFirst.lua).
  local finish = Ai.finishFirst
  if finish and finish.finishes(Ai, b) then return nil end
  local byte = Ai.itemSwitchByte(b)
  -- A heal needs danger, not only a low HP bar.
  local function heal(id)
    return healWorth(b, byte, roll) and (not finish or (finish.inDanger(Ai, b) and finish.outlasts(Ai, b, id)))
  end
  for _, id in ipairs(Ai.ITEM_ORDER) do
    if carried[id] then
      local use = false
      if id == "FULL_HEAL" then
        use = statusWorth(b, byte, roll)
      elseif id == "FULL_RESTORE" then
        use = heal(id) or (bit(byte, Ai.CONTEXT_USE) and statusWorth(b, byte, roll))
      elseif EngineAi.HEAL_ITEMS[id] then
        use = heal(id)
      elseif id == "GUARD_SPEC" then
        use = xWorth(b, byte, roll) and not b:volatile(b.enemy).mist
      elseif id == "DIRE_HIT" then
        use = xWorth(b, byte, roll)
      else
        local stat = Ai.X_STATS[id]
        use = xWorth(b, byte, roll) and (stagesOf(b, b.enemy)[stat] or 0) < 6
      end
      if use then return id end
    end
  end
  return nil
end

-- What the engine's enemyUseItem does not: the X items' +2, Dire Hit's
-- focus and Guard Spec's mist (EnemyUsedXItem, EnemyUsedDireHit,
-- EnemyUsedGuardSpec).  The heals and Full Heal are the engine's.
function Ai.useItem(b, id)
  if not b:enemyUseItem(id) then return false end
  local stat = Ai.X_STATS[id]
  if stat then
    b:changeStage(b.enemy, stat, 2)
  elseif id == "DIRE_HIT" then
    b:volatile(b.enemy).focusEnergy = true
  elseif id == "GUARD_SPEC" then
    b:volatile(b.enemy).mist = true
  end
  return true
end

local function rollSeam(b, roll)
  local base = roll or function() return b:roller()(256) end
  -- The roll seam, as the move choice's.
  return function(site)
    local sharp = Ai.sharp
    local byte = sharp and sharp.byte(site, b)
    if byte then return byte end
    return base(site)
  end
end

-- Polished's BattleTurn runs AIChooseMove and AI_MaybeSwitch before the
-- player's BattleMenu (engine/battle/core.asm:166-167), so a trainer never
-- sees the player's switch: it decided on the Pokemon that was out.  The
-- engine asks after the player's switch, so the cart decides the switch
-- here, before it, and Ai.switchOrItem uses that answer (playtest,
-- 2026-11-16).  AI_TryItem stays at the enemy's turn (core.asm:5742).
function Ai.decideSwitch(b, roll)
  if b.wild or not b.trainer or b.linkBattle then return end
  if Ai.enemyLockedIn(b) then return end
  roll = rollSeam(b, roll)
  b.cartSwitchDecided = { first = Ai.maybeSwitch(b, roll) or false }
  if not b.cartSwitchDecided.first then
    b.cartSwitchDecided.locked = Ai.lockedSwitch(b, roll) or false
  end
end

-- CheckEnemyLockedIn (engine/battle/core.asm), which AI_SwitchOrTryItem
-- asks first: a mon recharging, between the two turns of a charge move
-- (Dig, Fly, Solar Beam...), mid-Thrash, mid-Bide or mid-Rollout is locked
-- into its move, so the trainer neither switches nor uses an item that turn.
-- The engine's own answer skips this check, so a trainer could heal while
-- its mon stayed underground and the Dig came out a turn late (playtest,
-- 2026-11-23).
function Ai.enemyLockedIn(b)
  local state = b:volatile(b.enemy)
  if state.recharge or state.chargeMove or state.bideTurns or state.rolloutLock then return true end
  return state.rampageMove ~= nil and (state.rampageTurns or 0) > 0
end

-- The battle.enemy_switch_or_item answer: the switch first (AI_MaybeSwitch),
-- then the item (AI_TryItem).
function Ai.switchOrItem(b, roll)
  if b.wild or not b.trainer then return false end
  local decided = b.cartSwitchDecided
  b.cartSwitchDecided = nil
  if Ai.enemyLockedIn(b) then return false end
  roll = rollSeam(b, roll)
  local index
  if decided then index = decided.first or nil else index = Ai.maybeSwitch(b, roll) end
  if index then
    st.stats.switches = (st.stats.switches or 0) + 1
    if Ai.sacrifice then Ai.sacrifice.noteSwitch(b, index) end
    return { kind = "switch", index = index }
  end
  local item = Ai.tryItem(b, roll)
  if item then
    st.stats.items = (st.stats.items or 0) + 1
    return Ai.useItem(b, item)
  end
  if decided then index = decided.locked or nil else index = Ai.lockedSwitch(b, roll) end
  if index then
    st.stats.lockedSwitches = (st.stats.lockedSwitches or 0) + 1
    if Ai.sacrifice then Ai.sacrifice.noteSwitch(b, index) end
    return { kind = "switch", index = index }
  end
  return false
end

-- The patch: a player's switch turn decides the trainer's switch first.
function Ai.patchSwitchTurn(Battle)
  if Battle.cartSwitchTurnPatched then return end
  Battle.cartSwitchTurnPatched = true
  local takeTurn = Patch.original(Battle, "takeTurn")
  Patch.wrap(Battle, "takeTurn", function(self, action, ...)
    if type(action) == "table" and action.kind == "switch" and not self.over then
      local ok, err = pcall(Ai.decideSwitch, self)
      if not ok then self.cartSwitchDecided = nil; error(err, 0) end
    end
    local ok, a, b2 = pcall(takeTurn, self, action, ...)
    self.cartSwitchDecided, self.cartPreMove = nil, nil
    if not ok then error(a, 0) end
    return a, b2
  end)
end

-- Polished's BattleTurn runs AIChooseMove and AI_MaybeSwitch BEFORE the
-- player's BattleMenu (engine/battle/core.asm:159-176), so a trainer never
-- sees the item the player is about to use.  The engine applies a bag item
-- first and only then asks the enemy (Battle.lua runTurn: "the caller
-- applies the effect"), so a cured sleep was answered with Hypnosis again
-- (gpicart's playtest, 2026-11-17).  The item's turn decides the trainer's
-- switch and move first; the move is handed back by Battle:enemyMove.
function Ai.decideBeforeItem(b)
  if not (b and not b.over and not b.wild and b.trainer) then return false end
  if b.cartPreMove ~= nil then return false end
  if b.cartSwitchDecided == nil then Ai.decideSwitch(b) end
  b.cartPreMove = { move = b:enemyMove() }
  return true
end

function Ai.patchItemTurn(Battle, BattleState)
  if Battle.cartItemTurnPatched then return end
  Battle.cartItemTurnPatched = true
  local enemyMove = Patch.original(Battle, "enemyMove")
  Patch.wrap(Battle, "enemyMove", function(self, ...)
    local pre = self.cartPreMove
    if pre ~= nil then
      self.cartPreMove = nil
      return pre.move
    end
    return enemyMove(self, ...)
  end)
  if BattleState then
    local useItemBody = Patch.original(BattleState, "useItemBody")
    Patch.wrap(BattleState, "useItemBody", function(self, ...)
      if self.battle then
        local ok, err = pcall(Ai.decideBeforeItem, self.battle)
        if not ok then
          self.battle.cartPreMove, self.battle.cartSwitchDecided = nil, nil
          error(err, 0)
        end
      end
      return useItemBody(self, ...)
    end)
  end
end

-- The engine's enemyUseItem clears a Full Heal's or Full Restore's status
-- but sends no "status" event, so the HUD kept the old tag (SLP) until
-- the turn's queue ran dry and the cure looked like it had failed
-- (playtest, 2026-11-27).  The cure also leaves the sleep counter, the
-- toxic counter and Nightmare behind.  After the item's line: the status
-- event, so the tag clears with it, and the leftovers cleared.
function Ai.patchEnemyItemCure(Battle)
  if Battle.cartItemCurePatched then return end
  Battle.cartItemCurePatched = true
  local enemyUseItem = Patch.original(Battle, "enemyUseItem")
  Patch.wrap(Battle, "enemyUseItem", function(self, item, ...)
    local mon = self.enemy
    local before = mon and mon.status
    local used = enemyUseItem(self, item, ...)
    if used and mon and before and mon.status == nil then
      mon.statusTurns, mon.toxicCounter = nil, nil
      local v = self:volatile(mon)
      v.nightmare, v.toxicKept = nil, nil
      self:emit({ kind = "status", side = self:sideOf(mon), status = nil })
    end
    return used
  end)
end

-- ---------------------------------------------------------------- flags
local function countFlags(t)
  local n = 0
  if type(t) ~= "table" then return 0 end
  for _, v in pairs(t) do if v then n = n + 1 end end
  return n
end
function Ai.badges(save)
  local player = save and save.player
  return countFlags(player and player.badges) + countFlags(player and player.kantoBadges)
end

-- The class's word plus the badge layers, Types dropped under Aggressive.
-- `layers` is Ai.BADGE_LAYERS unless given (Ai.HARD_BADGE_LAYERS).
function Ai.withBadges(flags, badges, layers)
  local F = EngineAi.FLAGS
  local function has(name) return math.floor(flags / F[name]) % 2 == 1 end
  for _, row in ipairs(layers or Ai.BADGE_LAYERS) do
    if badges >= row[1] and not has(row[2]) then flags = flags + F[row[2]] end
  end
  if has("AGGRESSIVE") and has("TYPES") then flags = flags - F.TYPES end
  return flags
end

-- The badge table for a trainer battle: Hard's when AiSharp says the
-- battle is Hard's (an ordinary or boss trainer on Hard or Ultra, not a
-- prebuilt roster), Polished's otherwise.
function Ai.layersFor(b)
  local sharp = Ai.sharp
  if sharp and sharp.active and sharp.active(b) then return Ai.HARD_BADGE_LAYERS end
  return Ai.BADGE_LAYERS
end

-- ------------------------------------------------------ REFLECT (no flag)
-- Counter and Mirror Coat, one rule by the move's own category (Polished's
-- AI_Smart_Counter; Mirror Coat had none, so AI_Aggressive took it for the
-- strongest attack and Wobbuffet's failed 14 times in 18 on Hard).  A layer
-- without a flag, so it runs from no badges on every DIFFICULTY, trainer
-- battles only.  The player's shown attacks of that category: none -> +1;
-- three or more, or the last move was one -> -1 past a 39% roll.  With both
-- moves in the set and a last move, the one of the other category gets +1.
-- A move's category, "physical" or "special", as Rules.damage and the
-- engine's Counter read it (the cache's, by id), else the record's.
function Ai.categoryOf(id, def)
  local okRules, Rules = pcall(require, BASE .. "Rules")
  local cats = okRules and type(Rules) == "table" and Rules.state and Rules.state.categories
  local c = cats and id and cats[id]
  if c then return c end
  return tostring(def and def.category or ""):lower()
end

function Ai.reflectDelta(cart, entry)
  local b, def = cart.b, entry.def
  local mine = Ai.categoryOf(entry.id, def)
  local function same(id)
    local d = id and b:moveDef(id)
    return d and (d.power or 0) > 0 and Ai.categoryOf(id, d) == mine and not Ai.REFLECTS[d.effect]
  end
  local pv = b:volatile(b.player)
  local last = pv.lastMove
  local d = 0
  if last then
    local ld = b:moveDef(last)
    if ld and (ld.power or 0) > 0 and not same(last) then
      for _, other in ipairs(cart.moves) do
        if other ~= entry and other.def and Ai.REFLECTS[other.def.effect]
            and Ai.categoryOf(other.id, other.def) ~= mine then
          d = 1
        end
      end
    end
  end
  local n = 0
  for _, id in ipairs(pv.usedMoves or {}) do if same(id) then n = n + 1 end end
  if n == 0 then return d + 1 end
  if n < 3 and not same(last) then return d end
  if r(cart, "COUNTER") < pct(39) + 1 then return d end
  return d - 1
end

function Ai.registerReflect(registry, Log)
  if not registry then return false end
  local exists = registry.get and registry:get("REFLECT") ~= nil
  local ok, err = pcall(exists and registry.override or registry.register, registry, "REFLECT",
    Ai.reflectRecord())
  if not ok and Log then Log.say("ai: REFLECT refused: %s", tostring(err)) end
  return ok
end

function Ai.reflectRecord()
  return { kind = "layer",
    score = function(view, _, score)
      local cart = boardOf(view)
      local entry = cart and view.move and cart.byId[view.move.id]
      if not (cart and entry and entry.def and Ai.REFLECTS[entry.def.effect]) then return score end
      local b = cart.b
      if b.wild or not b.trainer then return score end
      return score + Ai.reflectDelta(cart, entry)
    end }
end

-- ---------------------------------------------------------------- wiring
-- One `ai_classes` record per layer: Polished's rule when the choice has a
-- battle, the engine's record when it has none.
function Ai.record(id)
  local engine = EngineAi.LAYERS[id]
  local rule = L[id]
  return { kind = "layer", flag = id,
    score = function(view, def, score)
      local cart = boardOf(view)
      local entry = cart and view.move and cart.byId[view.move.id]
      if not (cart and entry and entry.def) then
        return engine and engine.score(view, def, score) or score
      end
      return rule(cart, entry, score)
    end }
end

function Ai.patch()
  if Ai.patched then return end
  Ai.patched = true
  -- AIScoringPointers' order.
  for i = #EngineAi.LAYER_ORDER, 1, -1 do EngineAi.LAYER_ORDER[i] = nil end
  for i, id in ipairs(Ai.ORDER) do EngineAi.LAYER_ORDER[i] = id end
  local flagsOf = Patch.original(EngineAi, "flagsOf")
  Patch.wrap(EngineAi, "flagsOf", function(attributes, ...)
    local flags = flagsOf(attributes, ...)
    local b = st.battle
    -- An alpha or a static legendary (WildAi.lua, ai-wild PR 3).
    if b and b.wild and attributes == nil and Ai.wild then
      local wild = Ai.wild(b)
      if wild then return wild end
    end
    if not (b and not b.wild and b.trainer and b.trainer.attributes == attributes) then return flags end
    st.stats.badgeLayers = st.stats.badgeLayers + 1
    return Ai.withBadges(flags, Ai.badges(b.save), Ai.layersFor(b))
  end)
end

function Ai.apply(mod, cache, Log)
  Ai.patch()
  local okBattle, Battle = Patch.require("src.battle.gen2.Battle")
  if okBattle and type(Battle) == "table" then
    Ai.patchReplacement(Battle)
    Ai.patchSwitchTurn(Battle)
    local okState, BattleState = Patch.require("src.ui.gen2.BattleState")
    Ai.patchItemTurn(Battle, okState and type(BattleState) == "table" and BattleState or nil)
    Ai.patchEnemyItemCure(Battle)
  end
  local okMoves, moves = pcall(cache.data, cache, "moves")
  for _, def in pairs(okMoves and type(moves) == "table" and moves or {}) do
    if type(def) == "table" and def.effect and def.effectId then Ai.EFFECT_IDS[def.effect] = def.effectId end
  end
  local registry = mod.content and mod.content.ai_classes
  local n = 0
  if registry then
    for _, id in ipairs(Ai.ORDER) do
      local rec = Ai.record(id)
      local exists = registry.get and registry:get(id) ~= nil
      local ok, err = pcall(exists and registry.override or registry.register, registry, id, rec)
      if ok then n = n + 1 elseif Log then Log.say("ai: %s refused: %s", id, tostring(err)) end
    end
  end
  Ai.registerReflect(registry, Log)
  mod.hooks:wrap("battle.enemy_action", function(nextFn, battle)
    local previous = st.battle
    st.battle = battle
    st.stats.choices = st.stats.choices + 1
    local ok, a, b2 = pcall(nextFn, battle)
    st.battle = previous
    if not ok then error(a, 0) end
    return a, b2
  end, HookOrder.of("battle.enemy_action", "Ai"))
  mod.hooks:wrap("battle.enemy_switch_or_item", function(_, battle)
    return Ai.switchOrItem(battle)
  end, HookOrder.of("battle.enemy_switch_or_item", "Ai"))
  if Log then Log.say("ai: Polished's %d layers, the badge layers and AI_Smart's %d handlers", n,
    (function() local c = 0 for _ in pairs(S) do c = c + 1 end return c end)()) end
  return n
end

return Ai
