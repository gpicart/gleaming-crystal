-- Phase 14, PR 5: the Battle Point marts and the challenge state
-- (BT_GetPointsForTrainer, Special_BattleTower_CommitChallengeResult,
-- BT_CheckSaveOwnership, the streak signs' numbers).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local BattleTower = require("cart.runtime.BattleTower")
local BPMart = require("cart.runtime.BPMart")
local Items = require("cart.runtime.Items")
local Specials = require("cart.runtime.Specials")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- The BP mart's numbers.
eq(BPMart.text(100, 5), "  100 BP", "the balance: five digits, then BP")
eq(BPMart.text(48, 3), " 48 BP", "a row's price: three digits")
eq(BPMart.maxQuantity(100, 48), 2, "100 points buy two at 48")
eq(BPMart.maxQuantity(5000, 1), 99, "at most 99")
eq(BPMart.maxQuantity(10, 48), 1, "at least 1 (the refusal comes at the purchase)")

-- The lists' points, by Polished's 0-based mart id.
local marts = { lists = {} }
for i = 1, 44 do marts.lists[i] = { items = { { item = "ITEM_" .. i } } } end
marts.lists[39] = { items = { { item = "CHOICE_BAND", points = 48 }, { item = "EXPERT_BELT", points = 32 } } }
local _, _, _, points = Items.martLists(marts)
eq(points[38] and points[38][Items.engineId("CHOICE_BAND")], 48, "MART_BATTLETOWER_1's Choice Band: 48 points")
eq(points[0], nil, "a money mart has no points")
local state = { lists = select(1, Items.martLists(marts)), special = {}, points = points }
local d = Items.martFor(state, "MARTTYPE_BP", 38, function() end)
eq(d, Items.MART_DIALOG.MARTTYPE_BP, "MARTTYPE_BP opens the clerks' BP dialog")
eq(Items.stagedPoints and Items.stagedPoints[Items.engineId("EXPERT_BELT")], 32, "its prices staged")

-- The state: owned only with a save file.
local save = {}
BattleTower.env = { owned = function() return false end }
eq(BattleTower.status(save), nil, "no save file: not the player's")
eq(BattleTower.challengeState(save), 0, "GetChallengeState answers 0")
check(not BattleTower.setChallengeState(save, 2), "and nothing is set")
local writes = 0
BattleTower.env = { owned = function() return true end, writeThrough = function() writes = writes + 1 end }
BattleTower.setupRentalMode(save)
check(BattleTower.inRentalMode(save), "SetupRentalMode: bit 3")
BattleTower.setChallengeState(save, BattleTower.WON_CHALLENGE)
eq(BattleTower.challengeState(save), 4, "the state in bits 0-2")
check(BattleTower.inRentalMode(save), "the rental bit kept")
eq(writes, 2, "each change written through to the file")
BattleTower.setChallengeState(save, 1 + 8 + 16)
eq(BattleTower.sram(save).status, 9, "a value's upper bits are masked off")

-- BT_GetPointsForTrainer: the Tower's and the Factory's.
save = {}
local towerRun, factoryRun = {}, {}
for i = 0, 6 do towerRun[#towerRun + 1] = BattleTower.pointsForTrainer(save, i) end
eq(table.concat(towerRun, ","), "1,2,2,3,3,4,5", "a Tower run from a streak of 0")
BattleTower.setupRentalMode(save)
for i = 0, 6 do factoryRun[#factoryRun + 1] = BattleTower.pointsForTrainer(save, i) end
eq(table.concat(factoryRun, ","), "1,1,1,2,2,2,3", "a Factory run from a streak of 0")
BattleTower.streaks(save).factoryCur = 70
eq(BattleTower.pointsForTrainer(save, 6), 8, "capped at 8")
BattleTower.streaks(save).factoryCur = 250
eq(BattleTower.pointsForTrainer(save, 6), 8, "past 255: 8")

-- CommitChallengeResult: won with the Tycoon last.
save = {}
local given = 0
BattleTower.env.giveBP = function(n) given = given + n end
local sram = BattleTower.sram(save)
sram.status, sram.curTrainerAndSwap = BattleTower.WON_CHALLENGE, 7
sram.trainers = { 1, 2, 3, 4, 5, 6, BattleTower.TOWERTYCOON }
local result, pts = BattleTower.commitChallengeResult(save)
eq(result, 1, "TRUE: Palmer was beaten")
eq(pts, 20, "20 points for seven")
eq(given, 20, "given through givebp")
local st = BattleTower.streaks(save)
eq(st.towerCur .. "/" .. st.towerTop, "7/7", "the streak and its record")
eq(sram.status, 0, "the state back to 0")
-- Lost at the fourth: the streak back to 0, the record kept.
sram.status, sram.curTrainerAndSwap, sram.trainers = BattleTower.LOST_CHALLENGE, 3, { 1, 2, 3 }
result, pts = BattleTower.commitChallengeResult(save)
eq(result, 0, "FALSE on a loss")
eq(pts, 8, "8 points for three from a streak of 7")
eq(st.towerCur .. "/" .. st.towerTop, "0/10", "streak 0, record 10")
-- The Factory, won without the Head: two swaps counted, no TRUE.
sram.status = BattleTower.WON_CHALLENGE + BattleTower.RENTALMODE
sram.curTrainerAndSwap = 7 + 2 * 8
sram.trainers = { 1, 2, 3, 4, 5, 6, 7 }
result, pts = BattleTower.commitChallengeResult(save)
eq(result, 0, "the last trainer not the Head")
eq(pts, 12, "12 rental points")
eq(st.factoryCur .. "/" .. st.swapCount .. "/" .. st.towerTop, "7/2/10", "the Factory's own streak and swaps")
-- Lost in rental mode: the swaps back to 0.
sram.status, sram.curTrainerAndSwap = BattleTower.LOST_CHALLENGE + BattleTower.RENTALMODE, 1 + 8
result = BattleTower.commitChallengeResult(save)
eq(st.factoryCur .. "/" .. st.factoryTop .. "/" .. st.swapCount, "0/8/0", "streak and swaps reset, record 8")

-- The streak signs' numbers.
eq(table.concat(BattleTower.signNumbers(save, { "factoryCur", "factoryTop", "swapCount" }), ","), "0,8,0",
  "the Factory sign's three numbers")
eq(Specials.fillNumbers("Streak: {NUM} wins\nRecord: {NUM} wins", { 3, 12 }), "Streak: 3 wins\nRecord: 12 wins",
  "the {NUM}s filled in order")
eq(Specials.fillNumbers("got {NUM}", 5), "got 5", "a single number as before")
eq(Specials.fillNumbers("{NUM}\nminute{PLURAL} left", 5), "5\nminutes left", "{PLURAL} by the number (phase 36)")
eq(Specials.fillNumbers("{NUM}\nminute{PLURAL} left", 1), "1\nminute left", "one stays singular")

-- The specials through the VM's script variable.
local H = BattleTower.handlers(function() return save end)
local vm = { scriptVar = BattleTower.SAVED_AND_LEFT }
H.BattleTower_SetChallengeState(vm)
H.BattleTower_GetChallengeState(vm)
eq(vm.scriptVar, BattleTower.SAVED_AND_LEFT, "SetChallengeState then GetChallengeState")

print(("polished_cart_bpmart_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
