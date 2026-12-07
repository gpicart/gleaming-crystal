-- Polished Crystal 3.2.3's berries in battle, and the
-- abilities that live on them: Gluttony, Unnerve, Cud Chew, Harvest,
-- Unburden, Pickpocket, and Pickup in battle.
--
-- Every rule is read from Polished's code (tag v3.2.3); the routine is
-- named next to each.  Berries are read by their held effect's name, the
-- way the cache carries it (`heldEffect`, `heldParameter`).
--
--   when HP drops  SubtractHP's HandleUserHealingItems: the status and
--                  confusion berries, then (unless Knock Off or Bug Bite is
--                  about to take the item) the HP berries (HandleHPHealing-
--                  Item) and the pinch berries (HandleStatBoostBerry);
--                  CheckEnigmaBerry after a super-effective hit
--   on a status    PostStatus / FinishConfusingTargetAnim: the status and
--                  confusion berries (the engine's cureHeldStatus)
--   the hit        posthiteffects: Jaboca and Rowap; EndMoveDamageChecks:
--                  Kee and Maranga, then Pickpocket
--   the order      CheckMoveSpeed: the Custap Berry in a pinch
--   the turn's end HandleLeppaBerry, then HandleHealingItems (the faster
--                  first); block B: Cud Chew, Harvest, Pickup
--   Bug Bite       BattleCommand_bugbite: the user eats the target's berry
--                  (the Steal* routines)
--
-- ConsumeUserItem keeps the last item each mon used up (Harvest, Pickup),
-- sets Cud Chew's berry and Unburden's flag; a berry the player's mon eats
-- is gone after the battle (_ConsumeUserItem clears the backup).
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
local H2 = require(BASE .. "HeldItems2")
-- Ten of Polished's berries keep Crystal's id in the engine (ORAN_BERRY is
-- BERRY, SITRUS_BERRY is GOLD_BERRY...): runtime/Items.lua's RENAMES.
local Items = require((BASE:gsub("battle%.$", "")) .. "Items")
local Strings = require("src.core.Strings")
local RomText = require("src.core.RomText")
local TextBox = require("src.render.TextBox")

local B = {}

B.state = {
  stats = { hp = 0, status = 0, confusion = 0, pinch = 0, enigma = 0, offend = 0, defend = 0, custap = 0,
    leppa = 0, bugBite = 0, cudChew = 0, harvest = 0, pickup = 0, pickpocket = 0, unnerved = 0 },
  -- The move under way (the outermost useMove): its effect, and the target
  -- whose item Knock Off or Bug Bite will take (SUBSTATUS_PENDING_ITEMLOSS).
  move = nil,
}
local st = B.state

-- An item is Polished's `id` (under its own id or the engine's).
local function is(item, id) return item ~= nil and (item == id or item == Items.engineId(id)) end

-- data/items/edible_berries.asm: the berries Unnerve keeps a foe from
-- eating (not Berry Juice, not the EV berries, not Jaboca or Rowap).
B.EDIBLE = {}
for _, id in ipairs({ "CHERI_BERRY", "CHESTO_BERRY", "PECHA_BERRY", "RAWST_BERRY", "ASPEAR_BERRY", "LEPPA_BERRY",
  "ORAN_BERRY", "PERSIM_BERRY", "LUM_BERRY", "SITRUS_BERRY", "FIGY_BERRY", "LIECHI_BERRY", "GANLON_BERRY",
  "SALAC_BERRY", "PETAYA_BERRY", "APICOT_BERRY", "LANSAT_BERRY", "STARF_BERRY", "ENIGMA_BERRY", "CUSTAP_BERRY",
  "KEE_BERRY", "MARANGABERRY" }) do
  B.EDIBLE[id] = true
  B.EDIBLE[Items.engineId(id)] = true
end

-- constants/battle_constants.asm: the status bits a HELD_HEAL_STATUS
-- parameter masks (SLP_MASK 7, PSN 8, BRN 16, FRZ 32, PAR 64, TOX 128;
-- badly poisoned is PSN and TOX).  ALL_STATUS (Lum) also cures confusion.
B.STATUS_BITS = { sleep = 7, poison = 8, toxic = 8 + 128, burn = 16, freeze = 32, paralyze = 64 }
B.ALL_STATUS = 255
-- constants/type_constants.asm: PHYSICAL 0, SPECIAL 1.
B.CATEGORY = { [0] = "physical", "special" }
local MULTIPLE_STATS = 7
local MAX_STAGE = 6

-- ----------------------------------------------------------------- helpers
local alive = Util.alive
local maxHp = Util.maxHp
local function opponent(b, mon) return mon == b.player and b.enemy or b.player end
local function active(b, mon) return mon ~= nil and (mon == b.player or mon == b.enemy) end
local function roll(b, n) return b:roller()(n) end
local function say(b, label, user, target, value)
  b:emit({ kind = "message", text = b:romText(label, user, target, value) })
end
local function line(b, label, fallback, ...)
  return TextBox.strip(RomText(b.data, label, fallback, ...))
end
local function band(a, m)
  local r, bit = 0, 1
  while a > 0 and m > 0 do
    if a % 2 == 1 and m % 2 == 1 then r = r + bit end
    a, m, bit = math.floor(a / 2), math.floor(m / 2), bit * 2
  end
  return r
end
local function itemDef(b, item) return item and b:itemDef(item) or nil end
local function itemName(b, item)
  local def = itemDef(b, item)
  return (def and def.name) or tostring(item)
end
local function isBerry(b, item)
  local def = itemDef(b, item)
  return def ~= nil and def.pocket == "BERRIES"
end
local function effectOf(b, item)
  local def = itemDef(b, item)
  if not def then return nil, 0 end
  return def.heldEffect, def.heldParameter or 0
end
local function category(id) return Moves.state.categories[id] or "status" end
local function stageOf(b, mon, stat) return (b.stages[b:sideOf(mon)] or {})[stat] or 0 end

-- The last item each mon used up (wPartyUsedItems / wOTPartyUsedItems), by
-- battle.
local USED = setmetatable({}, { __mode = "k" })
local function used(b)
  local t = USED[b]
  if not t then
    t = setmetatable({}, { __mode = "k" })
    USED[b] = t
  end
  return t
end
B.used = used

-- GetUserItemAfterUnnerve: the item's effect, unless it is an edible berry
-- and the foe out has Unnerve.
function B.edible(b, mon)
  if not mon or not mon.item then return nil, 0 end
  local foe = opponent(b, mon)
  if B.EDIBLE[mon.item] and alive(foe) and A.get(b, foe) == "UNNERVE" then return nil, 0 end
  return H.held(b, mon)
end

-- QuarterPinchOrGluttony: a quarter of max HP or less (half with
-- Gluttony).
function B.pinch(b, mon)
  local cut = math.max(1, math.floor(maxHp(mon) / 4))
  if A.get(b, mon) == "GLUTTONY" then cut = math.max(1, math.floor(maxHp(mon) / 2)) end
  return (mon.hp or 0) <= cut
end

-- -------------------------------------------------------- using an item
-- The player's backup item (BackupBattleItems): Moves.state.lost keeps
-- what the mon goes back to after the battle (false: nothing).
local function backup(b, mon, item)
  if b:sideOf(mon) ~= "player" then return end
  local lost = Moves.state.lost
  if lost[mon] == nil then lost[mon] = item end
end
-- SetBackupItem: what the mon holds now is what it keeps.
local function setBackup(b, mon)
  if b:sideOf(mon) == "player" then Moves.state.lost[mon] = nil end
end

-- SetCudChewBerry: a Cud Chew mon eats a berry again at the end of the
-- next turn.
local function setCudChew(b, mon, item)
  if A.get(b, mon) == "CUD_CHEW" and isBerry(b, item) then
    b:volatile(mon).cartCudChew = { item = item, wait = true }
  end
end

-- ConsumeUserItem (and ConsumeStolenOpponentItem with `stolen`): the item
-- goes.  It is kept as the mon's used item (not an Air Balloon, not a
-- stolen one) and as Cud Chew's berry; a berry of the player's is gone for
-- good unless the backup is another item; Unburden's flag goes up.
function B.consume(b, mon, stolen)
  if not mon or not mon.item then return end
  local item = mon.item
  if not stolen and H.held(b, mon) ~= "HELD_AIR_BALLOON" then
    used(b)[mon] = item
    setCudChew(b, mon, item)
  end
  if b:sideOf(mon) == "player" then
    local lost = Moves.state.lost
    if isBerry(b, item) then
      if lost[mon] == nil or lost[mon] == item then lost[mon] = false end
    elseif lost[mon] == nil then
      lost[mon] = item
    end
  end
  mon.item = nil
  if A.get(b, mon) == "UNBURDEN" then b:volatile(mon).cartUnburden = true end
end

-- ---------------------------------------------------- the berries' arms
-- Each arm takes the effect and parameter to use (the held item's, or a
-- berry eaten again or stolen) and returns true when it did something.

-- _HeldHPHealingItem: the parameter's HP, a quarter for Sitrus (and
-- Enigma), a third for Figy.
local function hpBerry(b, mon, effect, param, item)
  if effect ~= "HELD_BERRY" then return false end
  local amount = param or 0
  if is(item, "SITRUS_BERRY") or is(item, "ENIGMA_BERRY") then
    amount = math.max(1, math.floor(maxHp(mon) / 4))
  elseif is(item, "FIGY_BERRY") then
    amount = math.max(1, math.floor(maxHp(mon) / 3))
  end
  st.stats.hp = st.stats.hp + 1
  b:heal(mon, amount, { anim = "RECOVER" })
  return true
end

-- DoHeldConfusionHealingItem.
local function unconfuse(b, mon)
  local v = b:volatile(mon)
  if not v.confuseCount then return false end
  v.confuseCount = nil
  return true
end

-- _HeldStatusHealingItem: the statuses its mask names (and confusion for
-- ALL_STATUS).
local function statusBerry(b, mon, effect, param)
  if effect ~= "HELD_HEAL_STATUS" then return false end
  local healed = false
  if param == B.ALL_STATUS and unconfuse(b, mon) then healed = true end
  local bits = mon.status and B.STATUS_BITS[mon.status]
  if bits and band(bits, param or 0) ~= 0 then
    mon.status, mon.statusTurns, mon.toxicCounter = nil, nil, nil
    local v = b:volatile(mon)
    v.nightmare, v.toxicKept = nil, nil
    healed = true
  end
  if healed then st.stats.status = st.stats.status + 1 end
  return healed
end

-- _HeldConfusionHealingItem.
local function confusionBerry(b, mon, effect)
  if effect ~= "HELD_HEAL_CONFUSE" or not unconfuse(b, mon) then return false end
  st.stats.confusion = st.stats.confusion + 1
  return true
end

-- _HeldStatBoostBerry: HELD_RAISE_STAT's stat (low nibble; MULTIPLE_STATS
-- is a random one of the five not at +6) by the high nibble plus one;
-- HELD_RAISE_CRIT is Focus Energy, unless it is up already.
local function statBerry(b, mon, effect, param, item)
  if effect == "HELD_RAISE_CRIT" then
    local v = b:volatile(mon)
    if v.focusEnergy then return false end
    v.focusEnergy = true
    st.stats.pinch = st.stats.pinch + 1
    b:emit({ kind = "message", text = b:romText("BattleText_ItemRaisedCrit", mon, mon, itemName(b, item)) })
    return true
  end
  if effect ~= "HELD_RAISE_STAT" then return false end
  param = param or 0
  local index, n = param % 16, math.floor(param / 16) + 1
  if index == MULTIPLE_STATS then
    local open = {}
    for i = 0, 4 do
      if stageOf(b, mon, H2.STAT_BY_INDEX[i]) < MAX_STAGE then open[#open + 1] = i end
    end
    if #open == 0 then return false end
    index = open[roll(b, #open) + 1]
  end
  local stat = H2.STAT_BY_INDEX[index]
  if not stat or not H2.statItem(b, mon, stat, n, itemName(b, item)) then return false end
  st.stats.pinch = st.stats.pinch + 1
  return true
end

-- ConvertDefendHitBerryToStatBoost: Kee is +1 Defense, Maranga +1 Sp. Def.
local function defendAsStat(effect, param)
  if effect ~= "HELD_DEFEND_HIT" then return nil end
  return "HELD_RAISE_STAT", (B.CATEGORY[param] == "physical") and 1 or 4
end

-- PreparePPRestore / LeppaRestorePP: up to 10 PP back on the first move
-- that `want` picks (GetZeroPPMove at the turn's end, GetNonfullPPMove when
-- eaten again or stolen), with its line.
local function leppa(b, mon, want, item)
  for slot, move in ipairs(mon.moves or {}) do
    local full = move.maxPp or move.pp or 0
    if move.id and full > 0 and want(move, full) then
      if item then
        local v = b:volatile(mon)
        local restored = math.min(full, (move.pp or 0) + 10)
        move.pp = restored
        local party = b:partyMoves(mon)
        local p = party and party[slot]
        if p and p ~= move and p.id == move.id and not v.preTransform then p.pp = math.min(p.maxPp or full, restored) end
        st.stats.leppa = st.stats.leppa + 1
        local moveDef = b:moveDef(move.id)
        b:emit({ kind = "message", text = line(b, "BattleText_UserRecoveredPPUsing", "%s restored PP of %s using %s!",
          b:battlerName(mon), (moveDef and moveDef.name) or move.id, itemName(b, item)) })
      end
      return true
    end
  end
  return false
end
local function zeroPp(move) return (move.pp or 0) == 0 end
local function notFull(move, full) return (move.pp or 0) < full end

-- UseBattleItem / ReconsumeBattleItem / StealBattleItem: the line.
local function recovered(b, mon, item)
  b:emit({ kind = "status", side = b:sideOf(mon), status = mon.status,
    text = b:romText("RecoveredUsingText", mon, mon, itemName(b, item)) })
end

-- --------------------------------------------------- the holder's berries
-- UseHeldStatusHealingItem.
function B.useStatusBerry(b, mon)
  if not alive(mon) then return false end
  local effect, param = B.edible(b, mon)
  local item = mon.item
  if not statusBerry(b, mon, effect, param) then return false end
  recovered(b, mon, item)
  B.consume(b, mon)
  return true
end
-- UseConfusionHealingItem.
function B.useConfusionBerry(b, mon)
  if not alive(mon) then return false end
  local effect = B.edible(b, mon)
  local item = mon.item
  if not confusionBerry(b, mon, effect) then return false end
  recovered(b, mon, item)
  B.consume(b, mon)
  return true
end
-- HandleHPHealingItem: half HP or less (a Figy Berry waits for a pinch).
function B.useHpBerry(b, mon)
  if not alive(mon) or mon.hp * 2 > maxHp(mon) then return false end
  local effect, param = B.edible(b, mon)
  if effect ~= "HELD_BERRY" then return false end
  local item = mon.item
  if is(item, "FIGY_BERRY") and not B.pinch(b, mon) then return false end
  hpBerry(b, mon, effect, param, item)
  recovered(b, mon, item)
  B.consume(b, mon)
  return true
end
-- HandleStatBoostBerry: in a pinch.
function B.useStatBerry(b, mon)
  if not alive(mon) or not B.pinch(b, mon) then return false end
  local effect, param = B.edible(b, mon)
  local item = mon.item
  if not statBerry(b, mon, effect, param, item) then return false end
  B.consume(b, mon)
  return true
end

-- HandleUserHealingItems: what SubtractHP runs on the mon that lost HP.
function B.afterHpLoss(b, mon)
  if not alive(mon) or not mon.item then return end
  B.useStatusBerry(b, mon)
  B.useConfusionBerry(b, mon)
  local m = st.move
  if m and m.battle == b and m.pending == mon then return end
  B.useHpBerry(b, mon)
  B.useStatBerry(b, mon)
end

-- CheckEnigmaBerry: a super-effective hit, the holder not at full HP: a
-- quarter back.
function B.enigma(b, mon)
  if not alive(mon) or (mon.hp or 0) >= maxHp(mon) then return end
  local effect = B.edible(b, mon)
  if effect ~= "HELD_ENIGMA_BERRY" then return end
  local item = mon.item
  st.stats.enigma = st.stats.enigma + 1
  hpBerry(b, mon, "HELD_BERRY", 0, item)
  recovered(b, mon, item)
  B.consume(b, mon)
end

-- HandleLeppaBerry, the faster first: a move out of PP.
function B.leppaAtEnd(b, mon)
  if not alive(mon) then return end
  local effect = B.edible(b, mon)
  if effect ~= "HELD_RESTORE_PP" or not leppa(b, mon, zeroPp) then return end
  local item = mon.item
  B.consume(b, mon)
  leppa(b, mon, zeroPp, item)
end

-- HandleHealingItems, for one mon: HP, status, the pinch berries (and the
-- Mirror Herb they may feed), confusion.
function B.healingItems(b, mon)
  if not alive(mon) then return end
  B.useHpBerry(b, mon)
  B.useStatusBerry(b, mon)
  B.useStatBerry(b, mon)
  H2.mirrorHerb(b)
  B.useConfusionBerry(b, mon)
end

local function fastestFirst(b)
  local p, e = b:effectiveSpeed(b.player), b:effectiveSpeed(b.enemy)
  if e > p or (e == p and roll(b, 2) == 1) then return { b.enemy, b.player } end
  return { b.player, b.enemy }
end

-- The end of the turn: HandleLeppaBerry, then HandleHealingItems.
function B.endTurn(b)
  if b.over then return end
  local order = fastestFirst(b)
  for _, mon in ipairs(order) do B.leppaAtEnd(b, mon) end
  for _, mon in ipairs(order) do B.healingItems(b, mon) end
end

-- -------------------------------------------------------- the hit's berries
-- posthiteffects: the target's Jaboca (physical) or Rowap (special) Berry
-- takes an eighth from the attacker (not through Magic Guard; the holder
-- up or not), then goes.
function B.offendHit(b, ctx)
  local attacker, defender = ctx.attacker, ctx.defender
  if not defender or attacker == defender or (ctx.dealt or 0) <= 0 then return end
  if not active(b, attacker) or not active(b, defender) or not alive(attacker) then return end
  if alive(defender) and (b:volatile(defender).substitute or 0) > 0 then return end
  local effect, param = B.edible(b, defender)
  if effect ~= "HELD_OFFEND_HIT" or category(ctx.moveId) ~= B.CATEGORY[param] then return end
  if A.get(b, attacker) == "MAGIC_GUARD" then return end
  st.stats.offend = st.stats.offend + 1
  local item = defender.item
  local amount = math.min(attacker.hp, math.max(1, math.floor(maxHp(attacker) / 8)))
  attacker.hp = attacker.hp - amount
  b:emit({ kind = "damage", side = b:sideOf(attacker), amount = amount, hp = attacker.hp, anim = false })
  say(b, "BattleText_UserHurtByItem", attacker, defender, itemName(b, item))
  B.consume(b, defender)
  B.afterHpLoss(b, attacker)
end

-- EndMoveDamageChecks' .EndMoveOpponentItems: Kee (physical) and Maranga
-- (special) raise a stat by one, then go.  True when the foe's item was one.
function B.defendHit(b, attacker, foe, moveId)
  local effect, param = B.edible(b, foe)
  if effect ~= "HELD_DEFEND_HIT" then return false end
  if category(moveId) ~= B.CATEGORY[param] then return true end
  local stat = B.CATEGORY[param] == "physical" and "defense" or "specialDefense"
  if H2.statItem(b, foe, stat, 1, itemName(b, foe.item)) then
    st.stats.defend = st.stats.defend + 1
    B.consume(b, foe)
  end
  return true
end

-- EndMoveDamageChecks: Pickpocket (through Mold Breaker) takes a contact
-- attacker's item (CanStealItem: not from a Sticky Hold, not mail; a wild
-- mon never steals; the thief's hands must be empty).
function B.pickpocket(b, attacker, foe, def, moveId)
  if not alive(foe) or not active(b, foe) or foe.item then return end
  if A.against(b, attacker, foe) ~= "PICKPOCKET" or not A.contact(def, moveId, b, attacker) then return end
  if not Moves.canLoseItem(attacker) or (b.wild and foe == b.enemy) then return end
  if A.get(b, attacker) == "STICKY_HOLD" and alive(attacker) then return end
  local item = attacker.item
  A.run(b, function()
    A.banner(b, foe)
    st.stats.pickpocket = st.stats.pickpocket + 1
    backup(b, attacker, item)
    if not b.wild then backup(b, foe, false) end
    attacker.item, foe.item = nil, item
    if b.wild then setBackup(b, foe) end
    b:emit({ kind = "message", text = b:romText("StoleText", foe, attacker, itemName(b, item)) })
  end)
end

-- CheckMoveSpeed: a Custap Berry in a pinch lets its holder go first, and
-- goes.
function B.custap(b, mon)
  local effect = B.edible(b, mon)
  if effect ~= "HELD_CUSTAP_BERRY" or not B.pinch(b, mon) then return false end
  st.stats.custap = st.stats.custap + 1
  say(b, "BattleText_UserItemLetItMoveFirst", mon, opponent(b, mon), itemName(b, mon.item))
  B.consume(b, mon)
  return true
end

-- ------------------------------------------------------------- Bug Bite
-- BattleCommand_bugbite: not through the target's Unnerve (or Sticky Hold,
-- asked before), not an EV berry.  The user eats the berry: the Steal*
-- routines in turn (confusion, status, HP, the pinch berries with no
-- pinch, Kee and Maranga, Leppa); if none did anything, "ate" and "But
-- nothing happened."
function B.canBugBite(b, attacker, defender)
  local item = defender.item
  if not item or not isBerry(b, item) then return false end
  if A.against(b, attacker, defender) == "UNNERVE" then return false end
  return effectOf(b, item) ~= "HELD_NO_BUG_BITE"
end

-- Eat `item` (its effect and parameter) as `mon`: the arms the Steal* and
-- Reconsume* routines share.  True when one did something.
local function eat(b, mon, item)
  local effect, param = effectOf(b, item)
  if effect == "HELD_ENIGMA_BERRY" then effect = "HELD_BERRY" end
  if confusionBerry(b, mon, effect) or statusBerry(b, mon, effect, param) then
    recovered(b, mon, item)
    return true
  end
  if effect == "HELD_BERRY" and (mon.hp or 0) < maxHp(mon) then
    hpBerry(b, mon, effect, param, item)
    recovered(b, mon, item)
    return true
  end
  if statBerry(b, mon, effect, param, item) then return true end
  local e2, p2 = defendAsStat(effect, param)
  if e2 and statBerry(b, mon, e2, p2, item) then return true end
  if effect == "HELD_RESTORE_PP" and leppa(b, mon, notFull) then
    leppa(b, mon, notFull, item)
    return true
  end
  return false
end

function B.bugBite(b, attacker, defender)
  if not B.canBugBite(b, attacker, defender) then return end
  local item = defender.item
  st.stats.bugBite = st.stats.bugBite + 1
  if alive(attacker) and eat(b, attacker, item) then
    setCudChew(b, attacker, item)
    B.consume(b, defender, true)
    return
  end
  b:emit({ kind = "message", text = b:romText("BattleText_UserAteItem", attacker, defender, itemName(b, item)) })
  B.consume(b, defender, true)
  say(b, "NothingHappenedText", attacker, defender)
end

-- ----------------------------------------------------- block B abilities
-- CudChewAbility: the berry eaten last turn, eaten again (the Reconsume*
-- routines; nothing is used up).
function B.cudChew(b, mon)
  local v = b:volatile(mon)
  local c = v.cartCudChew
  if not c then return end
  if c.wait then
    c.wait = false
    return
  end
  v.cartCudChew = nil
  if not alive(mon) then return end
  A.run(b, function()
    local shown = false
    local own = rawget(b, "emit")
    local Battle = require("src.battle.gen2.Battle")
    b.emit = function(self, e)
      if not shown then
        shown = true
        b.emit = own
        A.banner(b, mon)
      end
      return (own or Battle.emit)(self, e)
    end
    local ok, err = pcall(eat, b, mon, c.item)
    b.emit = own
    if not ok then error(err, 0) end
    if shown then st.stats.cudChew = st.stats.cudChew + 1 end
  end)
end

-- HarvestAbility: no item held, the last one used up a berry: back, always
-- in the sun, else half the time.  The player's mon keeps it.
function B.harvest(b, mon)
  if A.weather(b) ~= "sun" and roll(b, 256) >= 128 then return end
  if mon.item then return end
  local item = used(b)[mon]
  if not item or not isBerry(b, item) then return end
  used(b)[mon] = nil
  mon.item = item
  st.stats.harvest = st.stats.harvest + 1
  A.run(b, function()
    A.banner(b, mon)
    say(b, "HarvestedItemText", mon, mon, itemName(b, item))
  end)
  setBackup(b, mon)
end

-- PickupAbility: no item held, the foe used one up: it is picked up (a
-- wild mon does not).  The player's mon keeps it after a wild battle only.
function B.pickup(b, mon)
  if mon.item then return end
  if mon == b.enemy and b.wild then return end
  local foe = opponent(b, mon)
  local item = foe and used(b)[foe]
  if not item then return end
  used(b)[foe] = nil
  if not b.wild then backup(b, mon, false) end
  mon.item = item
  st.stats.pickup = st.stats.pickup + 1
  A.run(b, function()
    A.banner(b, mon)
    say(b, "PickedItemText", mon, mon, itemName(b, item))
  end)
  if b.wild then setBackup(b, mon) end
end

-- EndturnAbilityTableB's berry rows (one ability per mon: these, Moody or
-- Speed Boost).
function B.blockB(b, mon)
  if not alive(mon) then return end
  local a = A.get(b, mon)
  if a == "CUD_CHEW" then
    B.cudChew(b, mon)
  elseif a == "HARVEST" then
    B.harvest(b, mon)
  elseif a == "PICKUP" then
    B.pickup(b, mon)
  end
end

-- ------------------------------------------------ when HP drops (watch)
-- SubtractHP runs the berries on every HP loss.  The engine takes HP in
-- many places, so the cart looks at both mons' HP after each place that
-- can take it (the hit, the move, each residual) and runs
-- HandleUserHealingItems on a mon that has less than at the last look.
-- An Unnerve mon that fainted lets its foe's berries go at once
-- (SuppressUserAbilities).
local SEEN = setmetatable({}, { __mode = "k" })
local function seenOf(b)
  local seen = SEEN[b]
  if not seen then
    seen = setmetatable({}, { __mode = "k" })
    SEEN[b] = seen
  end
  return seen
end
-- Before a place that can take HP: a mon not looked at yet (just in) is
-- looked at now.
function B.look(b)
  if not b then return end
  local seen = seenOf(b)
  for _, mon in ipairs({ b.player, b.enemy }) do
    if mon and seen[mon] == nil then seen[mon] = mon.hp or 0 end
  end
end
function B.watch(b)
  if not b or b.over then return end
  local seen = seenOf(b)
  for _, mon in ipairs({ b.player, b.enemy }) do
    if mon then
      local before = seen[mon]
      local now = mon.hp or 0
      if before and now < before and alive(mon) then B.afterHpLoss(b, mon) end
      seen[mon] = mon.hp or 0
      local foe = opponent(b, mon)
      if foe and not alive(foe) and A.raw(b, foe) == "UNNERVE" and alive(mon) then
        local v = b:volatile(foe)
        if not v.cartUnnerveGone then
          v.cartUnnerveGone = true
          st.stats.unnerved = st.stats.unnerved + 1
          B.leppaAtEnd(b, mon)
          B.healingItems(b, mon)
          seen[mon] = mon.hp or 0
        end
      end
    end
  end
end

-- ------------------------------------------------------------ patches
B.WATCHED = { "tickStatus", "tickSeedAndCurse", "tickWrap", "tickWeather", "applyFieldResiduals", "spikesDamage",
  "tickFutureSight", "tickScreens", "tickPerish" }

function B.patch(Battle, Effects)
  -- The move under way: whose item Knock Off or Bug Bite will take.
  local useMove = Patch.original(Battle, "useMove")
  Patch.wrap(Battle, "useMove", function(self, attacker, defender, moveId)
    B.look(self)
    local outer = st.move
    if outer and outer.battle == self then
      local r = useMove(self, attacker, defender, moveId)
      B.watch(self)
      return r
    end
    local def = moveId and self:moveDef(moveId)
    local m = { battle = self, attacker = attacker, defender = defender }
    local effect = def and def.effect
    if defender and defender ~= attacker and defender.item then
      if effect == "EFFECT_KNOCK_OFF" and Moves.canLoseItem(defender)
          and not Moves.hooks.keepsItem(self, attacker, defender) then
        m.pending = defender
      elseif effect == "EFFECT_BUG_BITE" and B.canBugBite(self, attacker, defender)
          and not Moves.hooks.keepsItem(self, attacker, defender) then
        m.pending = defender
      end
    end
    st.move = m
    local ok, r = pcall(useMove, self, attacker, defender, moveId)
    st.move = nil
    if not ok then error(r, 0) end
    B.watch(self)
    return r
  end)

  -- The hit: the berries on the HP lost, then Enigma on a super-effective
  -- one (not when a Substitute took it).
  local dealDamage = Patch.original(Battle, "dealDamage")
  Patch.wrap(Battle, "dealDamage", function(self, attacker, defender, damage, opts)
    opts = opts or {}
    B.look(self)
    local sub = defender and (self:volatile(defender).substitute or 0) > 0
    local r = dealDamage(self, attacker, defender, damage, opts)
    B.watch(self)
    if not sub and attacker ~= defender and (opts.move or opts.moveId) and (opts.effectiveness or 10) > 10 then
      B.enigma(self, defender)
    end
    return r
  end)

  -- The residuals.
  for _, name in ipairs(B.WATCHED) do
    local f = Patch.original(Battle, name)
    Patch.wrap(Battle, name, function(self, ...)
      B.look(self)
      local r = f(self, ...)
      B.watch(self)
      return r
    end)
  end

  -- PostStatus / FinishConfusingTargetAnim: Polished's status and
  -- confusion berries instead of Crystal's.
  Patch.replace(Battle, "cureHeldStatus", function(self, mon)
    local a = B.useStatusBerry(self, mon)
    local c = B.useConfusionBerry(self, mon)
    return a or c
  end)

  -- The turn's end: the engine's Mystery Berry and Berry arms make way for
  -- HandleLeppaBerry and HandleHealingItems, after block B.
  Patch.replace(Battle, "tickMysteryBerry", function() end)
  local tickHeldItem = Patch.original(Battle, "tickHeldItem")
  Patch.wrap(Battle, "tickHeldItem", function(self, mon, category)
    if category ~= "healing" then return tickHeldItem(self, mon, category) end
    local first = self.mirrored and self.enemy or self.player
    if mon == first then
      B.watch(self)
      B.endTurn(self)
      B.watch(self)
    end
  end)
end

local function hooks()
  H2.consume = B.consume
  H.custap = B.custap
  H2.defendHit = B.defendHit
  H2.pickpocket = B.pickpocket
  Moves.hooks.eatBerry = B.bugBite
  P.unburden = function(b, mon) return b:volatile(mon).cartUnburden == true end
  -- Jaboca and Rowap after the 6b items of the hit.
  local posthit = H.posthit
  H.posthit = function(b, ctx)
    if posthit then posthit(b, ctx) end
    B.offendHit(b, ctx)
  end
  -- Block B: the berry abilities, then the rest (Moody, Speed Boost, the
  -- status heals, the orbs).
  local blockB = Patch.original(P, "blockB")
  Patch.wrap(P, "blockB", function(b, mon)
    B.look(b)
    B.blockB(b, mon)
    local r = blockB(b, mon)
    B.watch(b)
    return r
  end)
  local blockA = Patch.original(P, "blockA")
  Patch.wrap(P, "blockA", function(b, mon)
    B.look(b)
    local r = blockA(b, mon)
    B.watch(b)
    return r
  end)
end

function B.apply(mod, cache, Log)
  hooks()
  local Battle = require("src.battle.gen2.Battle")
  local Effects = require("src.battle.gen2.Effects")
  B.patch(Battle, Effects)
  if Log then Log.say("berries: the pinch, the hit, the turn's end, Bug Bite and the berry abilities on") end
end

return B
