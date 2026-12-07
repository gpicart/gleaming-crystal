-- Polished's daily Lucky Number.
--
-- Crystal draws the Radio Tower's number once a week (the engine's
-- Specials: a countdown to Friday, the flag cleared with the draw).
-- Polished draws it once a day and changes the prizes:
--
--   * engine/menus/intro_menu.asm LoadOrRegenerateLuckyIDNumber (what
--     Special_ResetLuckyNumberShowFlag runs): a new number when
--     sLuckyNumberDay is not wCurDay + 1, else the kept one.  It does NOT
--     touch the flag.
--   * engine/overworld/time.asm CheckDailyResetTimer clears
--     wLuckyNumberShowFlag with the daily flags, so ENGINE_LUCKY_NUMBER_SHOW
--     ("won today") lasts until the day turns.
--   * engine/events/lucky_number.asm Special_CheckForLuckyNumberWinners:
--     hScriptVar is how many trailing digits (0 to 5) the best mon's ID
--     shares with the number; RadioTower1F's script gives the Master Ball
--     for 5, a Bottle Cap for 4, a PP Max for 3, a PP Up for 2 and a Rare
--     Candy for 1.  The walk goes from the last box down to box 1 and then
--     the party, each from its last slot; a mon replaces the best only with
--     MORE digits, so on a tie the first one walked wins; 5 stops the walk.
--     Eggs do not count.  The special prints the match itself
--     (_LuckyNumberMatchPartyText or _LuckyNumberMatchPCText, the mon's ID
--     and the box's name).
--   * Special_PrintTodaysLuckyNumber: the number, five digits with leading
--     zeros, in wStringBuffer3 (the man's one {STRBUF}).
--
-- The cart keeps the number where the engine does (save.luckyNumber: the
-- Pokegear's Lucky Number Show reads it) and the day it was drawn in
-- save.polishedLuckyDay.  The daily reset is the cart's: the first map
-- entered on a new day clears the flag and draws again.  Nothing reads
-- either between the day turning and the next map, so the number seen is
-- the ROM's rule: one a day, kept all day.
local GameClock = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".GameClock")
local MODULE = ...
local LuckyNumber = {}

LuckyNumber.FLAG = "ENGINE_LUCKY_NUMBER_SHOW"

-- Five digits with leading zeros (PrintNum's PRINTNUM_LEADINGZEROS | 2, 5).
function LuckyNumber.digits(n)
  return string.format("%05d", math.floor(tonumber(n) or 0) % 100000)
end

-- How many trailing digits two IDs share, 0 to 5.
function LuckyNumber.shared(a, b)
  local left, right = LuckyNumber.digits(a), LuckyNumber.digits(b)
  local n = 0
  for i = 5, 1, -1 do
    if left:sub(i, i) ~= right:sub(i, i) then break end
    n = n + 1
  end
  return n
end

-- The draw: true when the day changed and a new number was drawn.
-- `random()` answers 0..65535 (two Random bytes).
function LuckyNumber.refresh(save, today, random)
  if type(save) ~= "table" or today == nil then return false end
  if save.polishedLuckyDay == today and save.luckyNumber ~= nil then return false end
  save.polishedLuckyDay = today
  save.luckyNumber = random() % 65536
  return true
end

-- The winner: digits, the mon, the box it is in (nil for the party).
-- `party` is a list of mons, `boxes` a list of lists, `isEgg(mon)`.
function LuckyNumber.best(number, party, boxes, isEgg)
  local best, mon, box = 0, nil, nil
  local function consider(m, where)
    if type(m) ~= "table" or (isEgg and isEgg(m)) then return false end
    local n = LuckyNumber.shared(m.otId, number)
    if n > best then best, mon, box = n, m, where end
    return best >= 5
  end
  local last = 0
  for i in pairs(boxes or {}) do
    if type(i) == "number" and i > last then last = i end
  end
  for b = last, 1, -1 do
    local list = boxes[b] or {}
    for slot = #list, 1, -1 do
      if consider(list[slot], b) then return best, mon, box end
    end
  end
  for slot = #(party or {}), 1, -1 do
    if consider(party[slot], nil) then return best, mon, box end
  end
  return best, mon, box
end

local function fill(body, values)
  local i = 0
  return (body:gsub("{STRBUF}", function()
    i = i + 1
    return tostring(values[i] or "")
  end))
end
LuckyNumber.fill = fill

function LuckyNumber.apply(mod, cache, Log)
  local runtime = MODULE:match("^(.-)[^%.]+$")
  local Specials = require(runtime .. "Specials")
  local Breeding = require("src.core.gen2.Breeding")
  local okT, texts = pcall(cache.data, cache, "rom_text")
  texts = okT and type(texts) == "table" and texts or {}
  -- The cache always has both lines; the fallbacks only keep the slots.
  local inParty = texts._LuckyNumberMatchPartyText or "{STRBUF}{PROMPT}"
  local inBox = texts._LuckyNumberMatchPCText or "{STRBUF}\n{STRBUF}{PROMPT}"

  local function random() return math.random(0, 65535) end
  local function world() return mod.game and mod.game.world end
  local function saveOf(vm)
    local w = vm and vm.specials and vm.specials.world or world()
    return w and w.game and w.game.save
  end
  local function answer(vm, v) vm.scriptVar = (v or 0) % 256 end

  -- The day turned: the flag down and a new number.
  local function daily()
    local w = world()
    local save = w and w.game and w.game.save
    if LuckyNumber.refresh(save, GameClock.today(), random) then
      local id = w:engineFlagId(LuckyNumber.FLAG)
      if id ~= nil then w:setEngineFlag(id, false) end
    end
  end
  mod.events:on("map.entered", function() pcall(daily) end)

  Specials.HANDLERS.ResetLuckyNumberShowFlag = function(vm)
    LuckyNumber.refresh(saveOf(vm), GameClock.today(), random)
  end
  Specials.HANDLERS.PrintTodaysLuckyNumber = function(vm)
    local save = saveOf(vm)
    vm:setStringBuffer(LuckyNumber.digits(save and save.luckyNumber))
  end
  Specials.HANDLERS.CheckForLuckyNumberWinners = function(vm)
    local save = saveOf(vm)
    answer(vm, 0)
    if not save then return end
    local party = require("src.script.gen2.Specials").shared.party(vm)
    local n, mon, box = LuckyNumber.best(save.luckyNumber, party, save.boxes, Breeding.isEgg)
    local wait = require("src.script.gen2.Vm").SPECIALS.WaitSFX
    if wait then wait(vm) end
    answer(vm, n)
    if n == 0 then return end
    local id = LuckyNumber.digits(mon.otId)
    if box then
      vm:showRaw(fill(inBox, { id, Specials.boxName(save, box) }))
    else
      vm:showRaw(fill(inParty, { id }))
    end
  end
  if Log then Log.say("lucky number: daily, Polished's five prizes") end
end

return LuckyNumber
