-- Phase 14, PR 5: the Battle Point shops and the buildings
-- (docs/dev/phase14-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/bpmart.lua
--
-- 1. Route 40's gate to the Battle Tower: the doors open after the League,
--    the pan up into 1F, the player seen inside.
-- 2. The Tower's first clerk (MARTTYPE_BP): the balance in Battle Points,
--    the list's prices, the quantity's limit, a purchase paid in points.
-- 3. The receptionist's intro and Info, the rules, the streak sign, the
--    Trick tutor's offer.
-- 4. A challenge's end found on entering 1F (the scene script): won with
--    Palmer beaten (the Ability Patch, the points, EVENT_BEAT_PALMER, the
--    streak and its record), lost (the streak back to 0), left without
--    saving.  Each time the state goes back to 0 in the save file on disk.
-- 5. Vermilion's Battle Factory with the power: its clerk, its receptionist,
--    its sign, a won rental challenge with Thorton beaten (the Mint Leaf,
--    the swaps).
--
-- Stand-ins, all logged: the party, the League beaten, the Battle Points,
-- the save file written, the challenge's end in the save's SRAM block (the
-- battle room is PR 6's), the power, the flights.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "bpmart")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  LISTENED_TO_TRICK_INTRO = 166, BATTLE_TOWER_INTRO = 696, BATTLE_FACTORY_INTRO = 697,
  BEAT_PALMER = 1459, BEAT_THORTON = 1460,
}

local function runtimeModule(name)
  local ok, m = pcall(require, "mods.gleaming_crystal.runtime." .. name)
  return ok and m or nil
end

return function(game)
  L.open("bpmart")
  L.U.wait(30)
  local save = game.save
  L.check(game.world and game.world.map, "the world is up")
  local function ev(name) return game.world.events:get(EV[name]) and true or false end
  local function set(name, on) game.world.events:set(EV[name], on ~= false) end
  local function text(m) return P.joined(P.since(m)) end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end
  local function at(id) return game.world.map.id == id end
  local Items = runtimeModule("Items")
  local BattleTower = runtimeModule("BattleTower")
  local BPMart = runtimeModule("BPMart")
  L.check(BattleTower and BPMart, "the cart's Battle Tower and BP mart modules")
  if not (BattleTower and BPMart) then return L.fail("no modules") end
  local function itemId(id) return Items and Items.engineId and Items.engineId(id) or id end
  local function count(id) return (save.inventory or {})[itemId(id)] or 0 end
  local ScriptMenu = require("src.ui.gen2.ScriptMenu")
  local yes = function() if game.world.choicebox then return "a" end end
  local no = function() if game.world.choicebox then return "b" end end
  P.input = yes
  local S = K.sea(game, W, P)
  local function goTo(to)
    K.cutTrees(game, W, P)
    K.smashRocks(game, W, P)
    return S.goTo(to)
  end
  -- Picks row `n` (1-based) of the next script menu; yes to the rest.
  local function menuRow(n)
    local keys
    P.input = function(top)
      if top and getmetatable(top) == ScriptMenu then
        keys = keys or {}
        if #keys == 0 and not keys.done then
          for _ = 2, n do keys[#keys + 1] = "down" end
          keys[#keys + 1] = "a"
          keys.done = true
        end
        return table.remove(keys, 1)
      end
      if game.world.choicebox then return "a" end
    end
  end

  save.party = {}
  for i, s in ipairs({ "TYRANITAR", "SCIZOR", "LAPRAS" }) do save.party[i] = K.mon(game.data, s, 50) end
  K.heal(game)
  K.afterHallOfFame(game)
  K.restorePower(game)
  save.repelSteps = 99999
  save.cartBattlePoints = 100
  L.say("stand-in: a Tyranitar, a Scizor and a Lapras L50, a repel, 100 Battle Points")
  -- TryQuickSave's file: the tower is the player's only with a save file
  -- (BT_CheckSaveOwnership).
  if game.writeSave then game:writeSave() end
  local Save = require("src.core.gen2.Save")
  L.check(Save.exists(save.version), "a save file on disk")
  L.say("stand-in: the game saved")

  -- 1. To the Tower.
  L.say("stand-in: flown to Route 40")
  game.world:warpToMapId("ROUTE_40", 9, 6, "up"); P.settle(game)
  goTo("ROUTE_40_BATTLE_TOWER_GATE")
  goTo("BATTLE_TOWER_OUTSIDE")
  L.check(at("BATTLE_TOWER_OUTSIDE"), "outside the Battle Tower (%s)", game.world.map.id)
  L.check(P.npcAt(game.world, 8, 9) == nil, "the doors open after the League (EVENT_BATTLE_TOWER_OPEN)")
  P.shot(game, "outside")
  goTo("BATTLE_TOWER_1F")
  P.settle(game)
  L.check(at("BATTLE_TOWER_1F"), "into the Battle Tower (%s)", game.world.map.id)
  L.check(not game.world.playerHidden, "the player seen inside (the pan up hid them)")
  L.check((game.world.mapScenes.BATTLE_TOWER_1F or 0) == 1, "the scene script ran once (setscene 1)")
  L.check(BattleTower.challengeState(save) == BattleTower.NO_CHALLENGE, "no challenge")
  P.shot(game, "1f")

  -- 2. The first clerk.
  local function top() local t = game.stack:top() return t and t.martType and t end
  local function openClerk(x, y, label)
    local mart
    for _, c in ipairs({ { x, y + 1, "up" }, { x - 1, y, "right" }, { x + 1, y, "left" }, { x, y + 2, "up" } }) do
      if game.world.map:isWalkableCell(c[1], c[2]) and W.route(game.world, c[1], c[2]) then
        P.walkTo(game, c[1], c[2])
        game.world.player.facing = c[3]
        W.step(game, c[3], true)
        L.U.tap(game, "a")
        for _ = 1, 300 do
          mart = top()
          if mart then break end
          L.U.wait(4)
        end
        break
      end
    end
    L.check(mart ~= nil, "%s opens", label)
    return mart
  end
  local function closeMart()
    for _ = 1, 60 do
      if not top() then break end
      L.U.tap(game, "b")
      L.U.wait(8)
    end
    W.settle(game.world)
  end
  local function key(k, frames) L.U.tap(game, k) L.U.wait(frames or 12) end
  local function waitPhase(m, phase)
    for _ = 1, 300 do
      if m.phase == phase and not m.message and not m.confirm then return m end
      if m.message or m.confirm then L.U.tap(game, "a") end
      L.U.wait(4)
    end
    L.fail("the mart never reached %s (at %s)", phase, tostring(m.phase))
  end
  local function intro(m)
    local i = m.text and m.text.intro
    local first = type(i) == "table" and i[1]
    return type(first) == "table" and table.concat(first, " ") or tostring(first)
  end

  local function buy(x, y, label)
    local m = openClerk(x, y, label)
    if not m then return end
    L.check(m.martType == BPMart.TYPE, "%s: MARTTYPE_BP (%s)", label, tostring(m.martType))
    L.say("%s's intro: %s", label, intro(m))
    L.check(intro(m):find("Exchange Service", 1, true) ~= nil, "%s: BTMartHowMayIHelpYouText", label)
    m = waitPhase(m, "buy")
    if not m then return end
    L.U.wait(20)
    P.shot(game, label:gsub("%W", "") .. "-list")
    L.check(m:money() == save.cartBattlePoints, "the balance is the Battle Points (%s)", tostring(m:money()))
    L.check(m.cartMoneyText(save.cartBattlePoints) == ("%5d BP"):format(save.cartBattlePoints), "the balance's line")
    local entry = m:selected()
    L.check(entry and (entry.price or 0) > 0, "the first row's price in points (%s: %s)", tostring(entry and entry.id),
      tostring(entry and entry.price))
    if not (entry and entry.price and entry.price > 0) then closeMart() return end
    local before, points = save.inventory[entry.id] or 0, save.cartBattlePoints
    key("a", 30)
    for _ = 1, 200 do
      if m.phase == "buyQuantity" or m.confirm then break end
      if m.message then L.U.tap(game, "a") end
      L.U.wait(4)
    end
    if m.phase == "buyQuantity" then
      L.check(m.qtyMax == BPMart.maxQuantity(points, entry.price), "the quantity's limit: %d (%d points, %d each)",
        m.qtyMax or -1, points, entry.price)
      P.shot(game, label:gsub("%W", "") .. "-quantity")
      key("a", 20)
    end
    for _ = 1, 200 do
      if m.confirm and m:yesNoVisible() then break end
      if m.message then L.U.tap(game, "a") end
      L.U.wait(4)
    end
    L.say("%s: phase %s, confirm %s, message %s, bag %d, points %d",
      label, tostring(m.phase), tostring(m.confirm ~= nil),
      tostring(m.message ~= nil), save.inventory[entry.id] or 0, save.cartBattlePoints)
    local line = m.confirm and table.concat((m.confirm.pages or {})[m.confirm.page] or {}, " ") or ""
    L.say("%s: %s", label, line)
    L.check(line:find("will cost", 1, true) and line:find("BP", 1, true), "BTMartCostsThisMuchText")
    P.shot(game, label:gsub("%W", "") .. "-confirm")
    key("a", 30)
    waitPhase(m, "buy")
    L.check((save.inventory[entry.id] or 0) == before + 1, "%s: the item in the bag", label)
    L.check(save.cartBattlePoints == points - entry.price, "%s: paid %d points (%d left)", label, entry.price,
      save.cartBattlePoints)
    closeMart()
    L.check(not top(), "%s closes", label)
  end
  buy(14, 8, "the Tower's first clerk")
  -- Short of points: the refusal.
  local m = openClerk(16, 8, "the Tower's second clerk")
  if m then
    local kept = save.cartBattlePoints
    save.cartBattlePoints = 0
    L.say("stand-in: no Battle Points")
    waitPhase(m, "buy")
    key("a", 30)
    local said
    for _ = 1, 200 do
      if m.message then said = table.concat((m.message.pages or {})[m.message.page] or {}, " ") break end
      if m.phase == "buyQuantity" then key("a", 20) end
      if m.confirm and m:yesNoVisible() then key("a", 20) end
      L.U.wait(4)
    end
    L.say("short: %s", tostring(said))
    L.check(said and said:find("don't have enough", 1, true), "BTMartInsufficientFundsText")
    L.check(save.cartBattlePoints == 0, "nothing paid")
    P.shot(game, "short")
    closeMart()
    save.cartBattlePoints = kept
  end

  -- 3. The receptionist, the rules, the sign, the tutor.
  menuRow(3)
  local mk = P.mark()
  P.talkAt(game, 10, 7, "the receptionist")
  P.settle(game)
  P.input = yes
  local said = text(mk)
  L.say("the receptionist: %s", short(said, 600))
  L.check(said:find("Battle Tower", 1, true) and said:find("welcomes you", 1, true), "the welcome")
  L.check(said:find("facility made for", 1, true) ~= nil, "the explanation (yes to the intro)")
  L.check(said:find("serve", 1, true) ~= nil, "Cancel: \"We hope to serve you again.\"")
  L.check(ev("BATTLE_TOWER_INTRO"), "EVENT_BATTLE_TOWER_INTRO")
  mk = P.mark()
  P.talkFacing(game, 11, 7, "up", "the rules")
  P.settle(game)
  said = text(mk)
  L.say("the rules: %s", short(said, 400))
  L.check(said:find("Three", 1, true) ~= nil, "the rules read")
  local st = BattleTower.streaks(save)
  st.towerCur, st.towerTop = 3, 12
  L.say("stand-in: a streak of 3, a record of 12")
  mk = P.mark()
  P.talkFacing(game, 9, 7, "up", "the streak sign")
  P.settle(game)
  said = text(mk)
  L.say("the sign: %s", short(said))
  L.check(said:find("Streak: 3 wins", 1, true) and said:find("Record: 12 wins", 1, true), "the sign's numbers")
  P.shot(game, "sign")
  st.towerCur, st.towerTop = 0, 0
  save.inventory[itemId("SILVER_LEAF")] = nil
  P.input = no
  mk = P.mark()
  P.talkAt(game, 6, 14, "the Trick tutor")
  P.settle(game)
  P.input = yes
  said = text(mk)
  L.say("the tutor: %s", short(said, 400))
  L.check(ev("LISTENED_TO_TRICK_INTRO"), "EVENT_LISTENED_TO_TRICK_INTRO")
  L.check(said:find("Trick?", 1, true) ~= nil and not said:find("Leaf", 1, true), "the offer, free: no leaf in the bag")

  -- 4. A challenge's end, found by the scene script on 1F.
  local function onDisk()
    local disk = Save.load(save.version)
    return disk and disk.cartTowerSram and disk.cartTowerSram.status
  end
  local function challenge(map, status, beaten, trainers, label)
    local sram = BattleTower.sram(save)
    sram.status, sram.curTrainerAndSwap, sram.trainers = status, beaten, trainers or {}
    game.world.mapScenes[map] = 0
    L.say("stand-in: %s (the battle room's state, scene 0)", label)
    local mark = P.mark()
    if map == "BATTLE_TOWER_1F" then
      game.world:warpToMapId(map, 10, 9, "down")
    else
      game.world:warpToMapId(map, 12, 7, "down")
    end
    P.settle(game)
    for _ = 1, 3 do P.settle(game) end
    return text(mark)
  end
  local bp, patch = save.cartBattlePoints, count("ABILITYPATCH")
  local seven = { 1, 2, 3, 4, 5, 6, BattleTower.TOWERTYCOON }
  said = challenge("BATTLE_TOWER_1F", BattleTower.WON_CHALLENGE, 7, seven, "a Tower room won, Palmer last")
  L.say("won: %s", short(said, 400))
  L.check(said:find("Congratulations", 1, true) ~= nil, "the congratulations")
  L.check(count("ABILITYPATCH") == patch + 1, "the Ability Patch")
  L.check(save.cartBattlePoints == bp + 20, "seven trainers from a streak of 0: 20 points (%d)",
    save.cartBattlePoints - bp)
  L.check(ev("BEAT_PALMER"), "EVENT_BEAT_PALMER")
  L.check(st.towerCur == 7 and st.towerTop == 7, "the streak 7, its record 7 (%d, %d)", st.towerCur, st.towerTop)
  L.check(BattleTower.challengeState(save) == 0, "the state back to 0")
  L.check(onDisk() == 0, "and on disk (%s)", tostring(onDisk()))
  L.check((game.world.mapScenes.BATTLE_TOWER_1F or 0) == 1, "once only (setscene 1)")
  P.shot(game, "won")
  bp = save.cartBattlePoints
  said = challenge("BATTLE_TOWER_1F", BattleTower.LOST_CHALLENGE, 3, { 1, 2, 3 }, "a Tower room lost at the fourth")
  L.say("lost: %s", short(said, 300))
  L.check(save.cartBattlePoints == bp + 8, "three trainers from a streak of 7: 8 points (%d)",
    save.cartBattlePoints - bp)
  L.check(st.towerCur == 0 and st.towerTop == 10, "the streak back to 0, the record 10 (%d, %d)", st.towerCur,
    st.towerTop)
  L.check(count("ABILITYPATCH") == patch + 1, "no prize")
  BattleTower.setChallengeState(save, BattleTower.CHALLENGE_IN_PROGRESS)
  L.check(onDisk() == BattleTower.CHALLENGE_IN_PROGRESS, "a challenge's state written through at once")
  said = challenge("BATTLE_TOWER_1F", BattleTower.CHALLENGE_IN_PROGRESS, 0, {}, "a reset in the battle room")
  L.say("left: %s", short(said, 300))
  L.check(said:find("didn't save", 1, true) ~= nil, "the line that the player did not save before leaving the room")
  L.check(BattleTower.challengeState(save) == 0 and onDisk() == 0, "the challenge declared invalid")

  -- 5. The Battle Factory.
  L.say("stand-in: flown to Vermilion")
  game.world:warpToMapId("VERMILION_CITY", 10, 6, "up"); P.settle(game)
  P.walkTo(game, 29, 10)
  goTo("BATTLE_FACTORY_1F")
  L.check(at("BATTLE_FACTORY_1F"), "into the Battle Factory with the power (%s)", game.world.map.id)
  P.shot(game, "factory")
  buy(18, 6, "the Factory's first clerk")
  menuRow(3)
  mk = P.mark()
  P.talkAt(game, 12, 5, "the Factory's receptionist")
  P.settle(game)
  P.input = yes
  said = text(mk)
  L.say("the Factory's receptionist: %s", short(said, 600))
  L.check(said:find("Battle Factory", 1, true) and said:find("welcomes you", 1, true), "the welcome")
  L.check(said:find("rental", 1, true) ~= nil, "the explanation")
  L.check(ev("BATTLE_FACTORY_INTRO"), "EVENT_BATTLE_FACTORY_INTRO")
  mk = P.mark()
  P.talkFacing(game, 14, 5, "up", "the Factory's rules")
  P.settle(game)
  L.say("the Factory's rules: %s", short(text(mk), 300))
  bp = save.cartBattlePoints
  local leaf = count("MINT_LEAF")
  local sram = BattleTower.sram(save)
  local rental = BattleTower.WON_CHALLENGE + BattleTower.RENTALMODE
  sram.curTrainerAndSwap = 7 + 2 * 8
  said = challenge("BATTLE_FACTORY_1F", rental, 7 + 2 * 8, { 1, 2, 3, 4, 5, 6, BattleTower.FACTORYHEAD },
    "a Factory challenge won, Thorton last, two swaps")
  L.say("factory won: %s", short(said, 400))
  L.check(count("MINT_LEAF") == leaf + 1, "the Mint Leaf")
  L.check(save.cartBattlePoints == bp + 12, "seven rental trainers from a streak of 0: 12 points (%d)",
    save.cartBattlePoints - bp)
  L.check(ev("BEAT_THORTON"), "EVENT_BEAT_THORTON")
  L.check(st.factoryCur == 7 and st.factoryTop == 7 and st.swapCount == 2, "the Factory's streak 7 and two swaps")
  L.check(st.towerTop == 10, "the Tower's record untouched")
  mk = P.mark()
  P.talkFacing(game, 10, 5, "up", "the Factory's sign")
  P.settle(game)
  said = text(mk)
  L.say("the Factory's sign: %s", short(said))
  L.check(said:find("Streak: 7 wins", 1, true) and said:find("Swaps this run: 2", 1, true), "the sign's three numbers")
  P.shot(game, "factory-sign")
  L.pass("the Battle Point shops and the buildings")
end
