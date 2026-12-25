-- Polished Crystal 3.2.3's held items in battle, part 2:
-- the items that react to a hit, to the end of a move, to the end of a
-- turn or to a switch.
--
-- Every rule is read from Polished's code (tag v3.2.3); the routine is
-- named next to each.  Items are read by their held effect's name, the
-- way the cache carries it (`heldEffect`, `heldParameter`).
--
--   the hit      BattleCommand_applydamage (Focus Sash), posthiteffects
--                (Air Balloon, Rocky Helmet), supereffectivetext (Weakness
--                Policy), the miss text (Blunder Policy)
--   the move     CheckEndMoveEffects: EndMoveDamageChecks (Life Orb, Shell
--                Bell, Red Card, Eject Button), CheckStatHerbs (White Herb,
--                Eject Pack, Mirror Herb); CheckThroatSpray, CheckPowerHerb;
--                then DeferredSwitch.  Attract's Destiny Knot and the Mental
--                Herb, Room Service on Trick Room, the durations
--                (GetItemBoostedDuration: the weather rocks, Light Clay,
--                Grip Claw)
--   the turn     HandleBerserkGene and CheckMirrorHerb at its start;
--                HandleLeftovers (and Black Sludge) in block A, Binding Band
--                in HandleWrap, HandleStatusOrbs in block B
--   the field    CheckAirborne (Air Balloon, Iron Ball) for the Ground
--                moves, the hazards and Arena Trap; Heavy-Duty Boots;
--                HandleEntryItems; Shed Shell (UserCanSwitch); Smoke Ball
--                (TryToRunAwayFromBattle)
--   absorption   GetHPAbsorption / HandleBigRoot (drain moves, Leech Seed)
--
-- What an item uses up comes back after the battle (Polished's
-- BackupBattleItems: everything but berries), through Moves.state.lost.
local Util = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Util")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local BASE = MODULE:match("^(.-)[^%.]+$")
local Moves = require(BASE .. "Moves")
local A = require(BASE .. "Abilities")
local P = require(BASE .. "Abilities2")
local H = require(BASE .. "HeldItems")
local Strings = require("src.core.Strings")
local RomText = require("src.core.RomText")
local TextBox = require("src.render.TextBox")

local H2 = {}

H2.state = {
  stats = { sash = 0, balloon = 0, helmet = 0, lifeOrb = 0, shellBell = 0, ejected = 0, herbs = 0,
    policies = 0, powerHerb = 0, residual = 0, orbs = 0, durations = 0, grounded = 0, escaped = 0 },
  -- The move under way (the outermost useMove): what it dealt, whether it
  -- missed on accuracy, the deferred switch it set.
  move = nil,
  -- wDeferredSwitch outside a move (Intimidate's herbs).
  mirroring = false,
}
local st = H2.state

local MAX_STAGE = 6
-- data/battle/stat_names.asm, by the cart's stat keys and by Polished's
-- stat index (the HELD_* parameters).
H2.STAT_NAMES = { attack = "Attack", defense = "Defense", speed = "Speed", specialAttack = "Sp.Atk",
  specialDefense = "Sp.Def", accuracy = "Accuracy", evasion = "Evasion" }
H2.STAT_ORDER = { "attack", "defense", "speed", "specialAttack", "specialDefense", "accuracy", "evasion" }
H2.STAT_BY_INDEX = { [0] = "attack", "defense", "speed", "specialAttack", "specialDefense", "accuracy", "evasion" }

-- GetItemBoostedDuration's items, by what they lengthen.
H2.DURATION = { rain = "HELD_PROLONG_RAIN", sun = "HELD_PROLONG_SUN", sandstorm = "HELD_PROLONG_SANDSTORM",
  hail = "HELD_PROLONG_HAIL", screens = "HELD_PROLONG_SCREENS", wrap = "HELD_PROLONG_WRAP" }

-- ----------------------------------------------------------------- helpers
local alive = Util.alive
local maxHp = Util.maxHp
local function opponent(b, mon) return mon == b.player and b.enemy or b.player end
local function active(b, mon) return mon ~= nil and (mon == b.player or mon == b.enemy) end
local function roll(b, n) return b:roller()(n) end
local function held(b, mon) return H.held(b, mon) end
local function itemName(b, mon) return H.itemName(b, mon) end
local function say(b, label, user, target, value)
  b:emit({ kind = "message", text = b:romText(label, user, target, value) })
end
-- A line with its slots filled in order (two STRBUFs).
local function line(b, label, fallback, ...)
  return TextBox.strip(RomText(b.data, label, fallback, ...))
end
local function hasType(b, mon, t)
  for _, x in ipairs(b:battlerTypes(mon) or {}) do
    if x == t then return true end
  end
  return false
end
local function stageOf(b, mon, stat) return (b.stages[b:sideOf(mon)] or {})[stat] or 0 end
local function hurt(b, mon, amount)
  amount = math.min(mon.hp or 0, math.max(0, math.floor(amount)))
  mon.hp = (mon.hp or 0) - amount
  b:emit({ kind = "damage", side = b:sideOf(mon), amount = amount, hp = mon.hp, anim = false })
end

-- Whether a mon out holds one of `effects` (the speed coin is only
-- tossed when it matters).
local function anyHolds(b, effects)
  for _, mon in ipairs({ b.player, b.enemy }) do
    if alive(mon) and effects[held(b, mon) or ""] then return true end
  end
  return false
end

-- SetFastestTurn: the faster first, a coin on a tie.
local function fastestFirst(b)
  local p, e = b:effectiveSpeed(b.player), b:effectiveSpeed(b.enemy)
  if e > p or (e == p and roll(b, 2) == 1) then return { b.enemy, b.player } end
  return { b.player, b.enemy }
end

-- ConsumeUserItem: the item goes; BackupBattleItems gives it back after the
-- battle.  PR 6c's Berries.consume takes its place (the used item, Cud
-- Chew, Unburden, and the berries that do not come back).
function H2.consume(b, mon)
  if not mon or not mon.item then return end
  if b:sideOf(mon) == "player" and Moves.state.lost[mon] == nil then Moves.state.lost[mon] = mon.item end
  mon.item = nil
end

-- _RaiseStat / _ForceLowerStat with STAT_SKIPTEXT, then UseStatItemText
-- (the item, the holder, the stat).  Whether the stat moved.
local STAGE_TEXT = {
  [1] = { "BattleText_ItemRaised", "The %s raised %s's %s!" },
  [2] = { "BattleText_ItemSharplyRaised", "The %s sharply raised %s's %s!" },
  [3] = { "BattleText_ItemDrasticallyRaised", "The %s drastically raised %s's %s!" },
  [-1] = { "BattleText_ItemLowered", "The %s lowered %s's %s!" },
  [-2] = { "BattleText_ItemHarshlyLowered", "The %s harshly lowered %s's %s!" },
  [-3] = { "BattleText_ItemSeverelyLowered", "The %s severely lowered %s's %s!" },
}
function H2.statItem(b, mon, stat, n, item)
  if not alive(mon) then return false end
  local before = stageOf(b, mon, stat)
  if (n > 0 and before >= MAX_STAGE) or (n < 0 and before <= -MAX_STAGE) then return false end
  local Battle = require("src.battle.gen2.Battle")
  local own = rawget(b, "emit")
  local seen = false
  b.emit = function(self, e)
    if type(e) == "table" and e.kind == "stage" and not seen then
      seen = true
      local d = math.max(-3, math.min(3, e.stages or n))
      local t = STAGE_TEXT[d] or STAGE_TEXT[n > 0 and 1 or -1]
      e.text = line(self, t[1], t[2], item, self:battlerName(mon), H2.STAT_NAMES[stat] or stat)
    end
    return (own or Battle.emit)(self, e)
  end
  local ok, r = pcall(b.changeStage, b, mon, stat, n)
  b.emit = own
  if not ok then error(r, 0) end
  return (r and seen) and true or false
end

-- ---------------------------------------------------------- CheckAirborne
-- The Iron Ball grounds its holder; then Flying types, the Air Balloon and
-- Levitate float.  `floats` is the item and type half (Levitate goes
-- through Mold Breaker in A.blocks).
function H2.grounded(b, mon) return held(b, mon) == "HELD_IRON_BALL" end
function H2.floats(b, mon)
  if H2.grounded(b, mon) then return false end
  return hasType(b, mon, "FLYING") or held(b, mon) == "HELD_AIR_BALLOON"
end

-- The Ground row Polished's chart leaves out ("checks airborne state
-- instead"): a Ground move does not affect a mon that floats.
local GROUNDLESS = setmetatable({}, { __mode = "k" })
function H2.matchups(b, mon, rows)
  if not mon or not rows or not H2.floats(b, mon) then return rows end
  local types = b:battlerTypes(mon) or {}
  local key = table.concat(types, "/")
  local byRows = GROUNDLESS[rows]
  if not byRows then
    byRows = {}
    GROUNDLESS[rows] = byRows
  end
  local out = byRows[key]
  if not out then
    out = {}
    for i, row in ipairs(rows) do out[i] = row end
    for _, t in ipairs(types) do out[#out + 1] = { attacker = "GROUND", defender = t, multiplier = 0 } end
    byRows[key] = out
  end
  return out
end

-- ------------------------------------------------------------- the hit
-- BattleCommand_applydamage: Endure, then the items: a Focus Sash at full
-- HP holds on and goes (ahead of Sturdy; the Focus Band is the engine's).
function H2.sashes(b, attacker, defender, damage, opts)
  if not (opts and (opts.move or opts.moveId)) or attacker == defender or not alive(defender) then return false end
  local v = b:volatile(defender)
  if v.endure or (v.substitute or 0) > 0 then return false end
  return (damage or 0) >= defender.hp and defender.hp >= maxHp(defender)
    and held(b, defender) == "HELD_FOCUS_SASH"
end

-- supereffectivetext: the Weakness Policy, the holder still up: +2 Attack,
-- +2 Sp. Atk, then it goes.
function H2.weaknessPolicy(b, mon)
  if not alive(mon) or held(b, mon) ~= "HELD_WEAKNESS_POLICY" then return end
  local item = itemName(b, mon)
  local a = H2.statItem(b, mon, "attack", 2, item)
  local s = H2.statItem(b, mon, "specialAttack", 2, item)
  if a or s then
    st.stats.policies = st.stats.policies + 1
    H2.consume(b, mon)
  end
end

-- posthiteffects, after the hit abilities: the target's Air Balloon pops
-- (the target still up); the Rocky Helmet hurts a contact attacker by a
-- sixth (not through Magic Guard, the holder up or not).  A Substitute
-- that took the hit stops both.
function H2.posthit(b, ctx)
  local attacker, defender, def = ctx.attacker, ctx.defender, ctx.def
  if not defender or attacker == defender or (ctx.dealt or 0) <= 0 then return end
  if not active(b, attacker) or not active(b, defender) then return end
  if A.stoppedBySubstitute(b, ctx) then return end
  if alive(defender) and held(b, defender) == "HELD_AIR_BALLOON" then
    st.stats.balloon = st.stats.balloon + 1
    say(b, "AirBalloonPoppedText", attacker, defender)
    H2.consume(b, defender)
  end
  if alive(attacker) and held(b, defender) == "HELD_ROCKY_HELMET" and A.contact(def, ctx.moveId, b, attacker)
      and A.get(b, attacker) ~= "MAGIC_GUARD" then
    st.stats.helmet = st.stats.helmet + 1
    hurt(b, attacker, math.max(1, math.floor(maxHp(attacker) / 6)))
    say(b, "BattleText_UserHurtByItem", attacker, defender, itemName(b, defender))
  end
end

-- ------------------------------------------------------- deferred switch
-- SetDeferredSwitch: the first one set this move wins.
--   { mon = who goes, forced = Red Card's random pick, holder = whose item
--     is used up, opp = the item is the move user's foe's, user = the move's
--     user (Suction Cups), uturn = U-turn's own }
function H2.defer(b, switch)
  local m = st.move
  if m and m.battle == b then
    if not m.deferred then m.deferred = switch end
    return true
  end
  return false
end

local function bench(b, mon)
  local party
  if mon == b.player then party = b.party elseif not b.wild then party = b.enemyParty end
  local activeIndex = mon == b.player and b.playerIndex or b.enemyIndex
  local out = {}
  for i, m in ipairs(party or {}) do
    if i ~= activeIndex and alive(m) and not m.isEgg then out[#out + 1] = i end
  end
  return out
end

-- The drag of a Red Card: a random mon from the bench, the engine's
-- forced-switch arm without its "ends the round".
local function drag(b, mon, index)
  local Battle = require("src.battle.gen2.Battle")
  P.switchOut(b, mon, opponent(b, mon))
  b:clearVolatile(mon)
  local incoming
  if mon == b.player then
    incoming = b.party[index]
    b:clearVolatile(incoming)
    b.playerIndex, b.player = index, incoming
    b.participants[index] = true
    b.stages.player = Battle.newStages()
    b:checkAmuletCoin(incoming)
  else
    incoming = b.enemyParty[index]
    b:clearVolatile(incoming)
    b.enemyIndex, b.enemy = index, incoming
    b.stages.enemy = Battle.newStages()
    b:resetParticipants()
  end
  b:emit({ kind = "send", side = b:sideOf(incoming), mon = incoming, hp = incoming.hp or 0,
    status = incoming.status or false, level = incoming.level, experience = incoming.experience,
    text = b:romText("DraggedOutText", incoming, incoming) })
  b:breakTrapsOnSend(incoming)
  b:spikesDamage(incoming)
end

-- The holder goes back: the first able mon in party order (as U-turn
-- picks it; the choice menu mid-turn needs the battle screen).
local function goBack(b, mon, index)
  if mon == b.player then
    local player = b.save and b.save.player
    b:emit({ kind = "message", text = Strings("%s went\nback to %s!", b:battlerName(mon),
      (player and player.name) or "you") })
    b:switch(index)
  else
    b:switchEnemy(index)
  end
end

-- DeferredSwitch: the one going must be up with someone to come in; the
-- item is used up ("activated"); the move user's Suction Cups holds a
-- foe's item back; the side that switched does not move this turn.
function H2.runSwitch(b, sw)
  if not sw or b.over then return end
  if sw.uturn then return Moves.switchOut(b, sw.user, sw.target) end
  local mon = sw.mon
  if not alive(mon) or not active(b, mon) then return end
  local list = bench(b, mon)
  if #list == 0 then return end
  if sw.holder and sw.holder.item then
    say(b, "BattleText_UsersStringBuffer1Activated", sw.holder, sw.holder, itemName(b, sw.holder))
    H2.consume(b, sw.holder)
  end
  if sw.opp and sw.user and A.get(b, sw.user) == "SUCTION_CUPS" then
    A.run(b, function()
      A.banner(b, sw.user)
      say(b, "UnaffectedText", sw.user, sw.user)
    end)
    return
  end
  st.stats.ejected = st.stats.ejected + 1
  local side = b:sideOf(mon)
  if sw.forced then
    drag(b, mon, list[roll(b, #list) + 1])
  else
    goBack(b, mon, list[1])
  end
  b.moveRulePursuitSpent = b.moveRulePursuitSpent or {}
  b.moveRulePursuitSpent[side] = b.turn
end

-- -------------------------------------------------------- the move's end
-- CheckWhiteHerbEjectPack, the faster first: a lowered stat sends an Eject
-- Pack's holder back, or a White Herb resets every lowered stat and goes.
local function statHerb(b, mon, user)
  if not alive(mon) then return end
  local effect = held(b, mon)
  if effect ~= "HELD_WHITE_HERB" and effect ~= "HELD_EJECT_PACK" then return end
  local s = b.stages[b:sideOf(mon)]
  local lowered = false
  for _, stat in ipairs(H2.STAT_ORDER) do
    if (s[stat] or 0) < 0 then
      if effect == "HELD_EJECT_PACK" then
        if mon == user then
          H2.defer(b, { mon = mon, holder = mon })
        else
          H2.defer(b, { mon = mon, holder = mon, opp = true, user = user })
        end
        return
      end
      s[stat] = 0
      lowered = true
    end
  end
  if lowered then
    st.stats.herbs = st.stats.herbs + 1
    say(b, "RegainedStatsWithItem", mon, mon, itemName(b, mon))
    H2.consume(b, mon)
  end
end

function H2.anyLowered(b, mon)
  for _, stat in ipairs(H2.STAT_ORDER) do
    if stageOf(b, mon, stat) < 0 then return true end
  end
  return false
end

-- CheckMirrorHerb: both up; the faster first, a Mirror Herb copies the
-- raises its foe made since the last check, then goes; every pending raise
-- is dropped either way.
local MIRROR = { HELD_MIRROR_HERB = true }
function H2.mirrorHerb(b)
  if not alive(b.player) or not alive(b.enemy) or not anyHolds(b, MIRROR) then
    for _, mon in ipairs({ b.player, b.enemy }) do if mon then b:volatile(mon).cartPendingBoosts = nil end end
    return
  end
  -- What each side's foe raised (the raiser keeps the record).
  local raised = { [b.player] = b:volatile(b.enemy).cartPendingBoosts, [b.enemy] = b:volatile(b.player).cartPendingBoosts }
  b:volatile(b.player).cartPendingBoosts, b:volatile(b.enemy).cartPendingBoosts = nil, nil
  for _, mon in ipairs(fastestFirst(b)) do
    local pending = raised[mon]
    if pending and alive(mon) and held(b, mon) == "HELD_MIRROR_HERB" then
      local item, any = itemName(b, mon), false
      st.mirroring = true
      local ok, err = pcall(function()
        for _, stat in ipairs(H2.STAT_ORDER) do
          if (pending[stat] or 0) > 0 and H2.statItem(b, mon, stat, pending[stat], item) then any = true end
        end
      end)
      st.mirroring = false
      if not ok then error(err, 0) end
      if any then
        st.stats.herbs = st.stats.herbs + 1
        H2.consume(b, mon)
      end
    end
  end
end

local STAT_HERBS = { HELD_WHITE_HERB = true, HELD_EJECT_PACK = true }
function H2.statHerbs(b, user)
  if anyHolds(b, STAT_HERBS) then
    for _, mon in ipairs(fastestFirst(b)) do statHerb(b, mon, user) end
  end
  H2.mirrorHerb(b)
end

-- CheckStatHerbsAfterAbility, once Moody has moved its stats: the Mirror
-- Herb, then the White Herb or the Eject Pack, whose switch happens at
-- once (nothing else is under way).
function H2.herbsAfterAbility(b, mon)
  H2.mirrorHerb(b)
  if held(b, mon) == "HELD_EJECT_PACK" and H2.anyLowered(b, mon) then
    H2.runSwitch(b, { mon = mon, holder = mon })
  else
    statHerb(b, mon, mon)
  end
end

-- CheckMentalHerb: infatuation, Encore and Disable go, each with its line,
-- and the herb with them.
function H2.mentalHerb(b, mon)
  if not alive(mon) or held(b, mon) ~= "HELD_MENTAL_HERB" then return end
  local v = b:volatile(mon)
  local cured = {}
  if v.attract then v.attract = nil cured[#cured + 1] = "CuredInfatuationWithItem" end
  if v.encore then v.encore, v.encoreTurns = nil, nil cured[#cured + 1] = "CuredEncoreWithItem" end
  if v.disabled then v.disabled, v.disabledTurns = nil, nil cured[#cured + 1] = "CuredDisableWithItem" end
  if #cured == 0 then return end
  st.stats.herbs = st.stats.herbs + 1
  local item = itemName(b, mon)
  for _, label in ipairs(cured) do say(b, label, mon, mon, item) end
  H2.consume(b, mon)
end

-- BattleCommand_attract's tail: the one that fell in love holds a Destiny
-- Knot, and the one that charmed it falls too (not through Oblivious).
function H2.destinyKnot(b, holder, charmer)
  if not alive(holder) or not alive(charmer) or held(b, holder) ~= "HELD_DESTINY_KNOT" then return end
  local v = b:volatile(charmer)
  if v.attract then return end
  if A.get(b, charmer) == "OBLIVIOUS" then
    b:emit({ kind = "message", text = line(b, "ObliviousPreventedDestinyKnot", "%s's %s prevents %s infatuating it!",
      b:battlerName(charmer), A.name("OBLIVIOUS"), itemName(b, holder)) })
    return
  end
  v.attract = true
  say(b, "DestinyKnotInfatuatedUser", charmer, holder, itemName(b, holder))
end

-- What a move set going, snapshotted before it.
local function snapshot(b, attacker, defender)
  local s = { weather = b.weather, trickRoom = b.trickRoom or 0, screens = {}, mons = {} }
  for _, side in ipairs({ "player", "enemy" }) do
    local sc = b.screens and b.screens[side] or {}
    s.screens[side] = { reflect = sc.reflect or 0, lightScreen = sc.lightScreen or 0 }
  end
  for _, mon in ipairs({ attacker, defender }) do
    if mon and not s.mons[mon] then
      local v = b:volatile(mon)
      s.mons[mon] = { attract = v.attract, encore = v.encore, disabled = v.disabled, wrap = v.wrapCount,
        charge = v.chargeMove }
    end
  end
  return s
end

-- The things a move started, checked once it is done: the durations
-- (Light Clay; the rocks and the Grip Claw ask Moves.hooks.duration),
-- Room Service, the Destiny Knot and the Mental Herb.
local function started(b, m, s)
  local attacker = m.attacker
  local side = b:sideOf(attacker)
  local sc = b.screens and b.screens[side]
  if sc and held(b, attacker) == "HELD_PROLONG_SCREENS" then
    local _, param = held(b, attacker)
    for _, field in ipairs({ "reflect", "lightScreen" }) do
      if (s.screens[side][field] or 0) == 0 and (sc[field] or 0) > 0 then
        st.stats.durations = st.stats.durations + 1
        sc[field] = param or sc[field]
      end
    end
  end
  -- BattleCommand_trickroom: HandleRoomService, the faster first.
  if s.trickRoom == 0 and (b.trickRoom or 0) > 0 and anyHolds(b, { HELD_ROOM_SERVICE = true }) then
    for _, mon in ipairs(fastestFirst(b)) do H2.roomService(b, mon) end
  end
  -- Attract (or Cute Charm), Encore and Disable.
  local fell = {}
  for mon, before in pairs(s.mons) do
    local v = b:volatile(mon)
    if active(b, mon) and v.attract and not before.attract then fell[#fell + 1] = mon end
  end
  for _, mon in ipairs(fell) do H2.destinyKnot(b, mon, opponent(b, mon)) end
  local herb = false
  for mon, before in pairs(s.mons) do
    local v = b:volatile(mon)
    if active(b, mon) and ((v.attract and not before.attract) or (v.encore and not before.encore)
        or (v.disabled and not before.disabled)) then
      herb = true
    end
  end
  if herb and anyHolds(b, { HELD_MENTAL_HERB = true }) then
    for _, mon in ipairs(fastestFirst(b)) do H2.mentalHerb(b, mon) end
  end
end

-- RoomServiceItem: -1 Speed (forced), then the item goes.
function H2.roomService(b, mon)
  if not alive(mon) or held(b, mon) ~= "HELD_ROOM_SERVICE" then return end
  if H2.statItem(b, mon, "speed", -1, itemName(b, mon)) then
    st.stats.herbs = st.stats.herbs + 1
    H2.consume(b, mon)
  end
end

-- CheckEndMoveEffects (not under Sheer Force's negation), CheckThroatSpray,
-- CheckPowerHerb, then DeferredSwitch.
function H2.endMove(b, m, s)
  local attacker, defender, def = m.attacker, m.defender, m.def
  started(b, m, s)
  -- The miss text: the Blunder Policy, +2 Speed.
  if m.accuracyMissed and alive(attacker) and active(b, attacker) and held(b, attacker) == "HELD_BLUNDER_POLICY" then
    if H2.statItem(b, attacker, "speed", 2, itemName(b, attacker)) then
      st.stats.policies = st.stats.policies + 1
      H2.consume(b, attacker)
    end
  end
  local foe = defender ~= attacker and defender or nil
  if def and not A.sheerForce(b, attacker, def) then
    if m.dealt > 0 and foe then
      -- .EndMoveUserItems
      if alive(attacker) and active(b, attacker) then
        local effect = held(b, attacker)
        if effect == "HELD_LIFE_ORB" then
          if A.get(b, attacker) ~= "MAGIC_GUARD" then
            st.stats.lifeOrb = st.stats.lifeOrb + 1
            hurt(b, attacker, maxHp(attacker) / 10)
            say(b, "BattleText_UserLostSomeOfItsHP", attacker, foe)
          end
        elseif effect == "HELD_SHELL_BELL" and (attacker.hp or 0) < maxHp(attacker) then
          st.stats.shellBell = st.stats.shellBell + 1
          b:heal(attacker, math.floor(m.dealt / 8))
          say(b, "BattleText_UserRecoveredWithItem", attacker, foe, itemName(b, attacker))
        end
      end
      -- .EndMoveOpponentItems: Kee and Maranga (the berries, PR 6c), else
      -- HELD_SWITCH_TARGET's switch bits.
      if alive(foe) and active(b, foe) and not (H2.defendHit and H2.defendHit(b, attacker, foe, m.moveId)) then
        local effect, param = held(b, foe)
        if effect == "HELD_SWITCH_TARGET" then
          param = param or 0
          local target = math.floor(param / 4) % 2 == 1
          local forced = math.floor(param / 8) % 2 == 1
          H2.defer(b, { mon = target and foe or attacker, forced = forced, holder = foe, opp = true, user = attacker })
        end
      end
      -- Pickpocket (PR 6c).
      if H2.pickpocket then H2.pickpocket(b, attacker, foe, def, m.moveId) end
    end
    if active(b, attacker) then H2.statHerbs(b, attacker) end
  end
  -- CheckThroatSpray: a sound move that did not miss.
  if not b.over and not m.missed and alive(attacker) and active(b, attacker)
      and held(b, attacker) == "HELD_THROAT_SPRAY" and A.SOUND_MOVES[m.moveId] then
    local _, param = held(b, attacker)
    local stat = H2.STAT_BY_INDEX[param or 3] or "specialAttack"
    if H2.statItem(b, attacker, stat, 1, itemName(b, attacker)) then
      st.stats.policies = st.stats.policies + 1
      H2.consume(b, attacker)
    end
  end
  -- CheckPowerHerb: the charge turn just started; the move runs again
  -- at once (ResetTurn).
  local before = s.mons[attacker]
  local v = b:volatile(attacker)
  if alive(attacker) and active(b, attacker) and v.chargeMove == m.moveId and before and before.charge ~= m.moveId
      and held(b, attacker) == "HELD_POWER_HERB" then
    st.stats.powerHerb = st.stats.powerHerb + 1
    say(b, "BattleText_UserChargedWithItem", attacker, foe, itemName(b, attacker))
    H2.consume(b, attacker)
    m.again = true
  end
  if m.deferred and not m.again then H2.runSwitch(b, m.deferred) end
end

-- ------------------------------------------------------------- the turn
-- HandleBerserkGene, the faster first: Attack +2 (forced), the gene goes,
-- and the holder is confused for 2 or 3 turns (not with Own Tempo, not
-- twice; Safeguard does not stop it).  A gene that raises nothing stays.
function H2.berserkGene(b, mon)
  if not alive(mon) or held(b, mon) ~= "HELD_BERSERK_GENE" then return false end
  if not H2.statItem(b, mon, "attack", 2, itemName(b, mon)) then return false end
  H2.consume(b, mon)
  local v = b:volatile(mon)
  if A.get(b, mon) == "OWN_TEMPO" or v.confuseCount then return true end
  v.confuseCount = 2 + roll(b, 2)
  b:emit({ kind = "message", text = b:romText("BecameConfusedText", mon, mon) })
  return true
end

-- HandleLeftovers (block A, after the holder's abilities): Leftovers, and
-- the Black Sludge on a Poison type, give back a sixteenth when not full;
-- the Black Sludge takes an eighth from anyone else (Magic Guard or not).
function H2.leftovers(b, mon)
  if not alive(mon) then return end
  local effect = held(b, mon)
  local sludge = effect == "HELD_BLACK_SLUDGE"
  if effect ~= "HELD_LEFTOVERS" and not sludge then return end
  st.stats.residual = st.stats.residual + 1
  if sludge and not hasType(b, mon, "POISON") then
    hurt(b, mon, math.max(1, math.floor(maxHp(mon) / 8)))
    say(b, "BattleText_UserHurtByItem", mon, mon, itemName(b, mon))
    return
  end
  if (mon.hp or 0) >= maxHp(mon) then return end
  b:heal(mon, math.max(1, math.floor(maxHp(mon) / 16)))
  say(b, "BattleText_UserRecoveredWithItem", mon, mon, itemName(b, mon))
end

-- HandleStatusOrbs (block B, after the holder's abilities): the orb's
-- status through CanStatusTarget's type and ability checks, not
-- Safeguard.
function H2.statusOrb(b, mon)
  if not alive(mon) or mon.status then return end
  local effect = held(b, mon)
  local status = (effect == "HELD_SELF_BRN" and "burn") or (effect == "HELD_SELF_PSN" and "toxic") or nil
  if not status then return end
  if status == "burn" and hasType(b, mon, "FIRE") then return end
  if status == "toxic" and (hasType(b, mon, "STEEL") or b:statusRefusedByType(mon, nil, status)) then return end
  if A.statusImmune(b, mon, status, nil) then return end
  st.stats.orbs = st.stats.orbs + 1
  b:applyStatus(mon, status, nil, {})
end

-- HandleEntryItems: the Air Balloon says so; Room Service lowers Speed
-- while Trick Room is up (3.3.0's fix: 3.2.3 used it up without one).
function H2.entryItems(b, mon)
  if not alive(mon) then return end
  local effect = held(b, mon)
  if effect == "HELD_AIR_BALLOON" then
    say(b, "NotifyAirBalloonText", mon, mon, itemName(b, mon))
  elseif effect == "HELD_ROOM_SERVICE" and (b.trickRoom or 0) > 0 then
    H2.roomService(b, mon)
  end
end

-- ------------------------------------------------------------ patches
function H2.patch(Battle, Effects)
  -- The outermost move: what it set going and what it dealt.
  local useMove = Patch.original(Battle, "useMove")
  Patch.wrap(Battle, "useMove", function(self, attacker, defender, moveId)
    if #A.state.stack > 0 or not attacker or not moveId or (st.move and st.move.battle == self) then
      return useMove(self, attacker, defender, moveId)
    end
    local m = { battle = self, attacker = attacker, defender = defender, moveId = moveId,
      def = self:moveDef(moveId), dealt = 0 }
    local s = snapshot(self, attacker, defender)
    st.move = m
    local ok, err = pcall(useMove, self, attacker, defender, moveId)
    if not ok then st.move = nil error(err, 0) end
    m.missed = self.moveEvent ~= nil and self.moveEvent.missed == true
    ok, err = pcall(H2.endMove, self, m, s)
    st.move = nil
    if not ok then error(err, 0) end
    if m.again then
      Battle.useMove(self, attacker, defender, moveId)
      if m.deferred then H2.runSwitch(self, m.deferred) end
    end
  end)

  -- The Focus Sash ahead of Sturdy; the Weakness Policy after the super-
  -- effective line; what the move dealt to its target.
  local dealDamage = Patch.original(Battle, "dealDamage")
  Patch.wrap(Battle, "dealDamage", function(self, attacker, defender, damage, opts)
    opts = opts or {}
    local sash = H2.sashes(self, attacker, defender, damage, opts)
    if sash then damage = defender.hp - 1 end
    local sub = (self:volatile(defender).substitute or 0) > 0
    local dealt = dealDamage(self, attacker, defender, damage, opts)
    if sash then
      st.stats.sash = st.stats.sash + 1
      say(self, "HungOnText", attacker, defender, itemName(self, defender))
      H2.consume(self, defender)
    end
    local m = st.move
    if m and m.battle == self and attacker == m.attacker and defender ~= attacker and (opts.move or opts.moveId) then
      m.dealt = m.dealt + (tonumber(dealt) or 0)
    end
    if not sub and (opts.move or opts.moveId) and (opts.effectiveness or 10) > 10 and attacker ~= defender then
      H2.weaknessPolicy(self, defender)
    end
    return dealt
  end)

  -- The miss text's Blunder Policy: an accuracy miss of the move's user.
  local accuracyRoll = Patch.original(Battle, "accuracyRoll")
  Patch.wrap(Battle, "accuracyRoll", function(self, def, attacker, defender, ...)
    local hit = accuracyRoll(self, def, attacker, defender, ...)
    local m = st.move
    if not hit and m and m.battle == self and attacker == m.attacker then m.accuracyMissed = true end
    return hit
  end)

  -- _RaiseStat queues what a mon raised for its foe's Mirror Herb.
  local changeStage = Patch.original(Battle, "changeStage")
  Patch.wrap(Battle, "changeStage", function(self, target, stat, n)
    local before = target and stageOf(self, target, stat)
    local r = changeStage(self, target, stat, n)
    if target and not st.mirroring then
      local gained = stageOf(self, target, stat) - before
      if gained > 0 then
        local v = self:volatile(target)
        v.cartPendingBoosts = v.cartPendingBoosts or {}
        v.cartPendingBoosts[stat] = (v.cartPendingBoosts[stat] or 0) + gained
      end
    end
    return r
  end)

  -- CheckAirborne for the Ground moves.
  local matchupsAgainst = Patch.original(Battle, "matchupsAgainst")
  Patch.wrap(Battle, "matchupsAgainst", function(self, defender)
    return H2.matchups(self, defender, matchupsAgainst(self, defender))
  end)

  -- The top of BattleTurn: HandleBerserkGene (the faster first), then
  -- CheckMirrorHerb.  The engine asks for the player, then the enemy.
  Patch.replace(Battle, "checkBerserkGene", function(self, mon)
    if mon ~= self.player then return false end
    local any = false
    if anyHolds(self, { HELD_BERSERK_GENE = true }) then
      for _, x in ipairs(fastestFirst(self)) do
        if H2.berserkGene(self, x) then any = true end
      end
    end
    H2.mirrorHerb(self)
    return any
  end)

  -- HandleLeftovers moved to block A (P.blockA, below); the engine's
  -- Leftovers arm stays quiet.  HandleHealingItems ends on CheckMirrorHerb.
  local tickHeldItem = Patch.original(Battle, "tickHeldItem")
  Patch.wrap(Battle, "tickHeldItem", function(self, mon, category)
    if category == "leftovers" then return end
    local r = tickHeldItem(self, mon, category)
    local last = self.mirrored and self.player or self.enemy
    if category == "healing" and mon == last and not self.over then H2.mirrorHerb(self) end
    return r
  end)

  -- UserCanSwitch: a Shed Shell gets out of everything.
  local switchLocked = Patch.original(Battle, "switchLocked")
  Patch.wrap(Battle, "switchLocked", function(self)
    if alive(self.player) and held(self, self.player) == "HELD_SHED_SHELL" then return false end
    return switchLocked(self)
  end)
  local enemyTrySwitchOrItem = Patch.original(Battle, "enemyTrySwitchOrItem")
  Patch.wrap(Battle, "enemyTrySwitchOrItem", function(self)
    if self.wild or not (alive(self.enemy) and held(self, self.enemy) == "HELD_SHED_SHELL") then
      return enemyTrySwitchOrItem(self)
    end
    local mine, theirs = self:volatile(self.player), self:volatile(self.enemy)
    local traps, wrap = mine.trapsTarget, theirs.wrapCount
    mine.trapsTarget, theirs.wrapCount = nil, nil
    local ok, r = pcall(enemyTrySwitchOrItem, self)
    if mine.trapsTarget == nil then mine.trapsTarget = traps end
    if self:volatile(self.enemy) == theirs and theirs.wrapCount == nil then theirs.wrapCount = wrap end
    if not ok then error(r, 0) end
    return r
  end)

  -- TryToRunAwayFromBattle: after Run Away, the Smoke Ball always gets
  -- away, with its line.
  local tryRun = Patch.original(Battle, "tryRun")
  Patch.wrap(Battle, "tryRun", function(self, pSpd)
    if self:noEscapeBattleType() or self.trainer or not alive(self.player)
        or A.get(self, self.player) == "RUN_AWAY" or held(self, self.player) ~= "HELD_ESCAPE" then
      return tryRun(self, pSpd)
    end
    self.runRefused = nil
    st.stats.escaped = st.stats.escaped + 1
    say(self, "BattleText_UserFledUsingAStringBuffer1", self.player, self.enemy, itemName(self, self.player))
    self:emit({ kind = "run", text = self:romText("BattleText_GotAwaySafely") })
    self:endBattle("run")
    return true
  end)

  -- HandleLeechSeed's GetHPAbsorption: the seeder gets half the sap (Big
  -- Root first); SapHealth's drain moves the same, Draining Kiss on 3/4
  -- of the damage.
  local tickSeedAndCurse = Patch.original(Battle, "tickSeedAndCurse")
  Patch.wrap(Battle, "tickSeedAndCurse", function(self, mon)
    local v = self:volatile(mon)
    if not (v.leechSeed and alive(mon)) then return tickSeedAndCurse(self, mon) end
    st.seeding = { battle = self, seeder = opponent(self, mon) }
    local ok, err = pcall(tickSeedAndCurse, self, mon)
    st.seeding = nil
    if not ok then error(err, 0) end
  end)
  local heal = Patch.original(Battle, "heal")
  Patch.wrap(Battle, "heal", function(self, mon, amount, opts)
    local seeding = st.seeding
    if seeding and seeding.battle == self and mon == seeding.seeder then
      st.seeding = nil
      return heal(self, mon, Moves.hooks.absorb(self, mon, amount), opts)
    end
    local ctx = A.state.stack[#A.state.stack]
    if ctx and ctx.battle == self and mon == ctx.attacker and Effects.DRAIN[ctx.def.effect]
        and (ctx.dealt or 0) > 0 and amount == Effects.drainAmount(ctx.dealt) then
      local base = ctx.dealt
      if ctx.moveId == "DRAINING_KISS" then base = base + math.floor(base / 2) end
      return heal(self, mon, Moves.hooks.absorb(self, mon, base), opts)
    end
    return heal(self, mon, amount, opts)
  end)
end

local function hooks()
  local h = Moves.hooks
  -- CheckAirborne for the hazards and Arena Trap.
  local airborne = Patch.original(h, "airborne")
  Patch.wrap(h, "airborne", function(b, mon)
    if H2.grounded(b, mon) then return false end
    if held(b, mon) == "HELD_AIR_BALLOON" then return true end
    return airborne(b, mon)
  end)
  h.hazardsBlocked = function(b, mon) return held(b, mon) == "HELD_HEAVY_BOOTS" end
  h.grounded = H2.grounded
  -- GetItemBoostedDuration.
  h.duration = function(b, mon, kind)
    local want = H2.DURATION[kind]
    if not want or not mon then return nil end
    local effect, param = held(b, mon)
    if effect ~= want then return nil end
    st.stats.durations = st.stats.durations + 1
    return param
  end
  -- HandleWrap: the trapper's Binding Band, asked when the trap is set.
  h.trapDivisor = function(b, mon)
    local trapper = opponent(b, mon)
    if alive(trapper) and held(b, trapper) == "HELD_BINDING_BAND" then return 6 end
    return 8
  end
  -- HandleBigRoot: +30%, then half (at least 1).
  h.absorb = function(b, mon, amount)
    if held(b, mon) == "HELD_BIG_ROOT" then amount = math.floor(amount * 13 / 10) end
    return math.max(1, math.floor(amount / 2))
  end
  -- U-turn's switch waits for the held items.
  h.switchOut = function(b, user, target)
    if not H2.defer(b, { uturn = true, user = user, target = target }) then Moves.switchOut(b, user, target) end
  end
  h.switchFree = function(b, mon) return held(b, mon) == "HELD_SHED_SHELL" end
  H.posthit = H2.posthit

  -- Block A and block B, after each mon's abilities.
  local blockA = Patch.original(P, "blockA")
  local blockB = Patch.original(P, "blockB")
  local moody = Patch.original(P, "moody")
  Patch.wrap(P, "moody", function(b, mon)
    moody(b, mon)
    H2.herbsAfterAbility(b, mon)
  end)
  Patch.wrap(P, "blockA", function(b, mon)
    blockA(b, mon)
    H2.leftovers(b, mon)
  end)
  Patch.wrap(P, "blockB", function(b, mon)
    blockB(b, mon)
    H2.statusOrb(b, mon)
  end)
  -- SpikesDamage's HandleEntryItems, ahead of the entry abilities.
  local entryBoth = Patch.original(A, "entryBoth")
  local entrySwitched = Patch.original(A, "entrySwitched")
  local ENTRY = { HELD_AIR_BALLOON = true, HELD_ROOM_SERVICE = true }
  Patch.wrap(A, "entryBoth", function(b)
    if anyHolds(b, ENTRY) then
      for _, mon in ipairs(fastestFirst(b)) do H2.entryItems(b, mon) end
    end
    return entryBoth(b)
  end)
  Patch.wrap(A, "entrySwitched", function(b, mon)
    H2.entryItems(b, mon)
    return entrySwitched(b, mon)
  end)
  -- CheckStatHerbsAfterIntimidate (the White Herb; an Eject Pack waits for
  -- the next move).
  local intimidate = A.ENTRY.INTIMIDATE
  if intimidate then
    A.ENTRY.INTIMIDATE = function(b, mon, foe)
      intimidate(b, mon, foe)
      if anyHolds(b, { HELD_WHITE_HERB = true }) then
        for _, x in ipairs(fastestFirst(b)) do
          if held(b, x) == "HELD_WHITE_HERB" then statHerb(b, x, mon) end
        end
      end
    end
  end
end

function H2.apply(_mod, _cache, Log)
  hooks()
  local Battle = require("src.battle.gen2.Battle")
  local Effects = require("src.battle.gen2.Effects")
  H2.patch(Battle, Effects)
  if Log then Log.say("held items: the hit, the move's end, the turn and the field on") end
end

return H2
