-- Polished's Battle Tower and Battle Factory: the challenge's
-- state, engine/events/battle_tower/battle_tower.asm.
--
-- PR 5 brings the state, the points and the specials the buildings call
-- around a challenge; the challenge itself (the participants, the opponents,
-- the battles) is PR 6's, the rentals PR 7's.
--
-- Two kinds of memory, as on the ROM:
--
--   * WRAM, saved with the game: the streaks (wBattleTowerCurStreak,
--     wBattleTowerTopStreak, wBattleFactoryCurStreak, ...TopStreak) and
--     wBattleFactorySwapCount.  `save.cartTowerStreaks`.
--   * SRAM, written at once: sBattleTowerChallengeState (the state in bits
--     0-2, the rental mode in bit 3), sBT_CurTrainerAndSwap, sBTTrainers,
--     sBT_PartySelections, sBT_OTMonParties, sBT_MonParty.
--     `save.cartTowerSram`, and the same block written into the save file on
--     disk at each change: a challenge left without saving (a reset in the
--     battle room) is found on the next CONTINUE, and a saved-and-left room
--     resumes, since the save file holds the game as it was at the
--     receptionist (Special_TryQuickSave) with the challenge as it is now.
--
-- BT_CheckSaveOwnership: with no save file the tower is not the player's
-- (GetChallengeState answers 0).  The cart's save slot is always the
-- player's own.
local BattleTower = {}

-- constants/battle_tower_constants.asm
BattleTower.NO_CHALLENGE = 0
BattleTower.SAVED_AND_LEFT = 1
BattleTower.CHALLENGE_IN_PROGRESS = 2
BattleTower.LOST_CHALLENGE = 3
BattleTower.WON_CHALLENGE = 4
BattleTower.CHALLENGEMASK = 7
BattleTower.RENTALMODE = 8
BattleTower.TRAINERMASK = 7
BattleTower.SWAPMASK = 0x38
BattleTower.STREAK_LENGTH = 7
BattleTower.NUM_TRAINERS = 132
BattleTower.TOWERTYCOON = 132
BattleTower.FACTORYHEAD = 133

local function band(a, b)
  local r, bit = 0, 1
  a, b = math.floor(a or 0), math.floor(b or 0)
  while a > 0 and b > 0 do
    if a % 2 == 1 and b % 2 == 1 then r = r + bit end
    a, b, bit = math.floor(a / 2), math.floor(b / 2), bit * 2
  end
  return r
end
BattleTower.band = band

-- The blocks, created on demand.
function BattleTower.sram(save)
  save.cartTowerSram = save.cartTowerSram or { status = 0, curTrainerAndSwap = 0, trainers = {},
    selections = {}, otParties = {}, monParty = {} }
  return save.cartTowerSram
end

function BattleTower.streaks(save)
  save.cartTowerStreaks = save.cartTowerStreaks or { towerCur = 0, towerTop = 0, factoryCur = 0,
    factoryTop = 0, swapCount = 0 }
  return save.cartTowerStreaks
end

-- The hooks the module needs from the game: `owned()` (a save file exists),
-- `writeThrough(save)` (the SRAM block into the file on disk), `giveBP(n)`.
BattleTower.env = {}

function BattleTower.owned()
  local f = BattleTower.env.owned
  return f == nil or f() and true or false
end

local function commit(save)
  local f = BattleTower.env.writeThrough
  if f then f(save) end
end

-- BT_GetTowerStatus: nil when the save is not the player's.
function BattleTower.status(save)
  if not BattleTower.owned() then return nil end
  return BattleTower.sram(save).status or 0
end

function BattleTower.challengeState(save)
  local s = BattleTower.status(save)
  return s and band(s, BattleTower.CHALLENGEMASK) or 0
end

function BattleTower.inRentalMode(save)
  local s = BattleTower.status(save)
  return s ~= nil and band(s, BattleTower.RENTALMODE) ~= 0
end

function BattleTower.setChallengeState(save, value)
  local s = BattleTower.status(save)
  if s == nil then return false end
  local sram = BattleTower.sram(save)
  sram.status = (s - band(s, BattleTower.CHALLENGEMASK)) + band(value, BattleTower.CHALLENGEMASK)
  commit(save)
  return true
end

function BattleTower.setupRentalMode(save)
  local sram = BattleTower.sram(save)
  local s = sram.status or 0
  if band(s, BattleTower.RENTALMODE) == 0 then sram.status = s + BattleTower.RENTALMODE end
  commit(save)
end

function BattleTower.curTrainer(save)
  return band(BattleTower.sram(save).curTrainerAndSwap, BattleTower.TRAINERMASK)
end

function BattleTower.curSwaps(save)
  return math.floor(band(BattleTower.sram(save).curTrainerAndSwap, BattleTower.SWAPMASK) / 8)
end

-- BT_GetCurStreakAddr: the mode's current streak, and its top.
function BattleTower.curStreak(save)
  local st = BattleTower.streaks(save)
  if BattleTower.inRentalMode(save) then return st.factoryCur or 0, "factoryCur", "factoryTop" end
  return st.towerCur or 0, "towerCur", "towerTop"
end

-- BT_GetPointsForTrainer: the points trainer `index` (0-based) of the
-- current run gives, from the mode's streak.
function BattleTower.pointsForTrainer(save, index)
  local streak = BattleTower.curStreak(save)
  if streak > 255 or streak + index > 255 then return 8 end
  local sum = streak + index
  local run = math.floor(sum / 7) + 1
  local t = sum % 7 + 1
  local bp
  if BattleTower.inRentalMode(save) then
    bp = run
    if t >= 4 then bp = bp + 1 end
    if t >= 7 then bp = bp + 1 end
  else
    if t == 7 then t = 8 end
    bp = math.floor(t / 2) + run
  end
  if bp > 8 then bp = 8 end
  return bp
end

-- Special_BattleTower_CommitChallengeResult: the points for each trainer
-- beaten, the swaps, the streak and its record; the streak back to 0 unless
-- the challenge was won.  TRUE when the last trainer beaten was the
-- Tycoon or the Head.  The challenge state goes back to 0 (sram).
function BattleTower.commitChallengeResult(save)
  local beaten = BattleTower.curTrainer(save)
  local points = 0
  for i = beaten - 1, 0, -1 do points = points + BattleTower.pointsForTrainer(save, i) end
  local give = BattleTower.env.giveBP
  if give then give(points) else
    save.cartBattlePoints = math.min(65535, (save.cartBattlePoints or 0) + points)
  end
  local st = BattleTower.streaks(save)
  local rental = BattleTower.inRentalMode(save)
  if rental then
    st.swapCount = math.min(99, (st.swapCount or 0) + BattleTower.curSwaps(save))
  end
  local cur, curKey, topKey = BattleTower.curStreak(save)
  cur = math.min(65535, cur + beaten)
  st[curKey] = cur
  if cur > (st[topKey] or 0) then st[topKey] = cur end
  local result = 0
  if BattleTower.challengeState(save) == BattleTower.WON_CHALLENGE then
    local last = BattleTower.sram(save).trainers[beaten] -- 1-based: trainer beaten - 1
    if last and last >= BattleTower.NUM_TRAINERS then result = 1 end
  else
    st[curKey] = 0
    if rental then st.swapCount = 0 end
  end
  local sram = BattleTower.sram(save)
  sram.status = 0
  commit(save)
  return result, points
end

-- The specials of PR 5.  `vm.scriptVar` is hScriptVar.
function BattleTower.handlers(saveOf)
  local function answer(vm, v) vm.scriptVar = (v or 0) % 256 end
  local H = {}
  H.BattleTower_GetChallengeState = function(vm)
    answer(vm, BattleTower.challengeState(saveOf(vm)))
  end
  H.BattleTower_SetChallengeState = function(vm)
    BattleTower.setChallengeState(saveOf(vm), vm.scriptVar or 0)
  end
  H.BattleTower_SetupRentalMode = function(vm)
    BattleTower.setupRentalMode(saveOf(vm))
  end
  H.BattleTower_CommitChallengeResult = function(vm)
    answer(vm, (BattleTower.commitChallengeResult(saveOf(vm))))
  end
  return H
end

-- A copy of the SRAM block (tables of numbers and tables).
local function copy(t)
  if type(t) ~= "table" then return t end
  local out = {}
  for k, v in pairs(t) do out[k] = copy(v) end
  return out
end
BattleTower.copy = copy

-- The streak signs (BGEVENT_JUMPTEXT): BattleTower1FStreakText prints
-- wBattleTowerCurStreak and wBattleTowerTopStreak, BattleFactory1FStreakText
-- the Factory's two and wBattleFactorySwapCount, each a `text_decimal`.
BattleTower.SIGNS = {
  { map = "BATTLE_TOWER_1F", x = 9, y = 7, keys = { "towerCur", "towerTop" } },
  { map = "BATTLE_FACTORY_1F", x = 10, y = 5, keys = { "factoryCur", "factoryTop", "swapCount" } },
}

function BattleTower.signNumbers(save, keys)
  local st = BattleTower.streaks(save)
  local out = {}
  for i, k in ipairs(keys) do out[i] = st[k] or 0 end
  return out
end

function BattleTower.apply(_mod, Specials, Log, cache)
  local Save = require("src.core.gen2.Save")
  local function worldOf(vm) return vm and vm.specials and vm.specials.world end
  local function gameOf(vm) local w = worldOf(vm) return w and w.game end
  local current
  local function saveOf(vm)
    local game = gameOf(vm)
    current = game and game.save or current
    return current or {}
  end
  BattleTower.env.owned = function()
    return current ~= nil and Save.exists(current.version) or false
  end
  -- The SRAM block into the save file on disk, the rest of the file as it is.
  BattleTower.env.writeThrough = function(save)
    if not (save and Save.exists(save.version)) then return end
    local disk = Save.load(save.version)
    if not disk then return end
    disk.cartTowerSram = copy(save.cartTowerSram)
    Save.save(disk)
  end
  for name, fn in pairs(BattleTower.handlers(saveOf)) do Specials.HANDLERS[name] = fn end
  local maps = cache and cache:data("maps") or {}
  for _, sign in ipairs(BattleTower.SIGNS) do
    for _, ev in ipairs((maps[sign.map] or {}).bgEvents or {}) do
      if ev.x == sign.x and ev.y == sign.y and ev.text and Specials.TEXT_NUMBERS then
        Specials.TEXT_NUMBERS[ev.text] = function(vm)
          return BattleTower.signNumbers(saveOf(vm), sign.keys)
        end
      end
    end
  end
  -- Special_BattleTower_MaxVolume: `wMusicFade` zeroed and the master volume
  -- up after the walk to the elevator's `musicfadeout MUSIC_NONE`.  The
  -- engine starts each song at full volume: nothing to undo.
  Specials.HANDLERS.BattleTower_MaxVolume = function() end
  -- SaveOptions (engine/menus/save.asm): the options into SRAM, before the
  -- battle room's soft reset.
  Specials.HANDLERS.SaveOptions = function(vm)
    local game = gameOf(vm)
    if game and game.persistOptions then pcall(game.persistOptions, game) end
  end
  -- SoftReset (home/init.asm): back to the copyright splash; the next
  -- CONTINUE loads the save file, with the challenge's SRAM block.
  Specials.HANDLERS.SoftReset = function(vm)
    local game = gameOf(vm)
    if game and game.softReset then game:softReset() end
  end
  if Log then Log.say("battle tower: the challenge state (written through to the save file), the points, the streaks and their signs") end
  return true
end

return BattleTower
