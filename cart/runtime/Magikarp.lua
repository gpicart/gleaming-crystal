-- Polished's Magikarp lengths: the Lake of Rage's guru, his
-- house's sign, and the wild Magikarp's length check.
--
-- engine/events/magikarp.asm.  The engine has Crystal's CalcMagikarpLength
-- (Specials.magikarpLength), and Polished's differs in three ways:
--
--   * the DVs are Polished's first two DV bytes, HP/Atk and Def/Spe (the
--     engine builds Crystal's Atk/Def/Spe/Spc word);
--   * .BCLessThanDE lost Crystal's `ret nc`, so a row is taken when
--     b < d OR c < e (Crystal compared the high bytes only).  The first row
--     ("110, 1"), dead in Crystal, now takes most values; a value past the
--     table's last row reads the bytes after it (ten values of 65536, below);
--   * the length is compared and kept in millimetres (wMagikarpLengthMm,
--     wBestMagikarpLengthMm, 1066 by "Ralph" on a new game), and printed in
--     feet and inches through a 16-bit fixed-point multiply.
--
-- CheckValidMagikarpLength (engine/battle/core.asm, which the engine lacks)
-- rolls a wild Magikarp again while its length is out of bounds: at 1536 mm
-- and more, past 1616 mm unless a 5% roll skips both checks, past 1600 mm
-- unless a 20% roll skips that one; at the Lake of Rage, under 1024 mm
-- unless a 40% roll keeps it.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ... or "cart.runtime.Magikarp"
local Magikarp = {}

Magikarp.ROWS = {
  { 110, 1 }, { 310, 2 }, { 710, 4 }, { 2710, 20 }, { 7710, 50 }, { 17710, 100 },
  { 32710, 150 }, { 47710, 150 }, { 57710, 100 }, { 62710, 50 }, { 64710, 20 },
  { 65210, 5 }, { 65410, 2 }, { 65510, 1 },
}
-- The ten values no row takes walk on into Special_MagikarpHouseSign's code
-- as rows.  Measured on the 3.2.3 ROM: 65526-65527 stop at its 18th triplet,
-- 65528-65533 at its 49th, 65534 at its 54th.  65535 never meets one in the
-- bank and reads on into whatever follows; it is given 65534's length.
Magikarp.PAST_TABLE = {
  [65526] = 2193, [65527] = 2193,
  [65528] = 5171, [65529] = 5171, [65530] = 5171, [65531] = 5171, [65532] = 5171, [65533] = 5171,
  [65534] = 5649, [65535] = 5649,
}

Magikarp.DEFAULT_MM = 1066 -- BEST_MAGIKARP_LENGTH
Magikarp.DEFAULT_NAME = "Ralph"

local floor = math.floor

local function rrc(byte)
  byte = (byte or 0) % 256
  return floor(byte / 2) + (byte % 2) * 128
end

local function xor8(a, b)
  a, b = (a or 0) % 256, (b or 0) % 256
  local out, bit = 0, 1
  for _ = 1, 8 do
    if a % 2 ~= b % 2 then out = out + bit end
    a, b, bit = floor(a / 2), floor(b / 2), bit * 2
  end
  return out
end

-- The first two DV bytes (HP/Atk, Def/Spe) as a word.  A number passes; a
-- Crystal table (no HP DV) builds its HP DV from the low bits, as Stats does.
function Magikarp.dvWord(dvs)
  if type(dvs) == "number" then return dvs % 65536 end
  if type(dvs) ~= "table" then return 0 end
  local hp = dvs.hp
  if hp == nil then
    local sp = dvs.special or dvs.specialAttack or 0
    hp = ((dvs.attack or 0) % 2) * 8 + ((dvs.defense or 0) % 2) * 4 + ((dvs.speed or 0) % 2) * 2 + sp % 2
  end
  return (hp % 16) * 4096 + ((dvs.attack or 0) % 16) * 256 + ((dvs.defense or 0) % 16) * 16 + (dvs.speed or 0) % 16
end

-- CalcMagikarpLength: the length in millimetres.
function Magikarp.lengthMm(otId, dvs)
  otId = (tonumber(otId) or 0) % 65536
  local w = Magikarp.dvWord(dvs)
  local b = xor8(rrc(floor(otId / 256)), rrc(rrc(floor(w / 256))))
  local c = xor8(rrc(otId % 256), rrc(rrc(w % 256)))
  local bc = b * 256 + c
  if b == 0 and c < 10 then return bc + 190 end
  for i, row in ipairs(Magikarp.ROWS) do
    local de = row[1]
    if b < floor(de / 256) or c < de % 256 then
      local q = floor(((bc - de) % 65536) / row[2]) % 256
      return (100 * (i + 1) + q) % 65536
    end
  end
  return Magikarp.PAST_TABLE[bc] or 5649
end

-- PrintMagikarpLength's imperial branch: mm × div(1.0q16, 25.4q16, 16),
-- the product's high word, in feet and inches.
Magikarp.INCH_FACTOR = 2580
function Magikarp.feetInches(mm)
  local inches = floor(((mm or 0) % 65536) * Magikarp.INCH_FACTOR / 65536)
  return floor(inches / 12), inches % 12
end

-- With Polished's prime glyphs ($f4 ′, $f5 ″), which the cart's font maps
-- (the engine wrote ASCII ' and " for Crystal's, whose font lacks them).
function Magikarp.text(mm)
  local feet, inches = Magikarp.feetInches(mm)
  return string.format("%d\226\128\178%d\226\128\179", feet, inches)
end

-- The record (wBestMagikarpLengthMm and wMagikarpRecordHoldersName).  The
-- engine's own (save.magikarpRecord, feet and inches) is kept beside it.
function Magikarp.record(save)
  local r = save and save.cartMagikarpRecord
  if type(r) == "table" and tonumber(r.mm) then return tonumber(r.mm), r.name or Magikarp.DEFAULT_NAME end
  return Magikarp.DEFAULT_MM, Magikarp.DEFAULT_NAME
end

function Magikarp.setRecord(save, mm, name)
  if not save then return end
  save.cartMagikarpRecord = { mm = mm, name = name }
  local feet, inches = Magikarp.feetInches(mm)
  save.magikarpRecord = { feet = feet, inches = inches, name = name }
end

-- CheckValidMagikarpLength: true when the wild Magikarp must be rolled
-- again.  `random` answers 0-255 (Random).
function Magikarp.invalid(mm, atLake, random)
  random = random or function() return love and love.math and love.math.random(0, 255) or math.random(0, 255) end
  local hi, lo = floor(mm / 256) % 256, mm % 256
  if hi == 6 and random() >= 12 then -- 5 percent (5 * $ff / 100)
    if lo >= 0x50 then return true end -- LOW(1616)
    if random() >= 50 and lo >= 0x40 then return true end -- 20 percent - 1; LOW(1600)
  end
  if atLake and random() >= 100 and hi < 4 then return true end -- 40 percent - 2; HIGH(1024)
  return false
end

local function romLine(texts, label)
  local t = texts and texts[label]
  if type(t) ~= "string" then return nil end
  return t
end

-- `body` with each {STRBUF} given the next of `values`.
local function fill(body, values)
  local i = 0
  return (body:gsub("{STRBUF}", function()
    i = i + 1
    return tostring(values[i] or "")
  end))
end
Magikarp.fill = fill

function Magikarp.apply(mod, cache, Log)
  local okT, texts = pcall(cache.data, cache, "rom_text")
  texts = okT and texts or {}
  -- The cache always has the line; the fallback only keeps the slot.
  local measure = romLine(texts, "_MagikarpGuruMeasureText") or "{STRBUF}.{PROMPT}"
  local recordLine = romLine(texts, "_KarpGuruRecordText") or "Current Record\012{STRBUF} caught by\n{STRBUF}"
  -- text_promptbutton ends the record's text.
  if not recordLine:find("{PROMPT}", 1, true) then recordLine = recordLine .. "{PROMPT}" end

  local Specials = require(MODULE:match("^(.-)[^%.]+$") .. "Specials")
  local Breeding = require("src.core.gen2.Breeding")
  local function answer(vm, v) vm.scriptVar = (v or 0) % 256 end
  local function saveOf(vm)
    local world = vm.specials and vm.specials.world
    return world and world.game and world.game.save
  end

  -- CheckMagikarpLength: 3 a new record, 2 a Magikarp the record beats, 1
  -- B pressed, 0 not a Magikarp (an egg is not one).
  Specials.HANDLERS.CheckMagikarpLength = function(vm)
    local S = require("src.script.gen2.Specials").shared
    local _, mon = S.selectMon(vm, "choose")
    if not mon then return answer(vm, 1) end
    if mon.species ~= "MAGIKARP" or Breeding.isEgg(mon) then return answer(vm, 0) end
    local save = saveOf(vm)
    local player = save and save.player or {}
    local mm = Magikarp.lengthMm(mon.otId or player.id, mon.dvs)
    local shown = Magikarp.text(mm)
    vm:setStringBuffer(shown)
    vm:showRaw(fill(measure, { shown }))
    local best = Magikarp.record(save)
    if mm <= best then return answer(vm, 2) end
    Magikarp.setRecord(save, mm, mon.ot or mon.otName or player.name)
    answer(vm, 3)
  end

  -- Special_MagikarpHouseSign: the record and its holder.
  Specials.HANDLERS.MagikarpHouseSign = function(vm)
    local mm, name = Magikarp.record(saveOf(vm))
    local shown = Magikarp.text(mm)
    vm:setStringBuffer(shown)
    vm:showRaw(fill(recordLine, { shown, name }))
  end

  -- The wild Magikarp's check, around Mon.new (after Forms.lua's wrap).
  local Mon = require("src.battle.gen2.Mon")
  local Forms = require(MODULE:match("^(.-)[^%.]+$") .. "Forms")
  local newMon = Patch.original(Mon, "new")
  Patch.wrap(Mon, "new", function(data, species, level, opts)
    if species ~= "MAGIKARP" or not (opts and opts.wild) or opts.dvs then
      return newMon(data, species, level, opts)
    end
    local pending = Forms.state.pending
    local game = mod.game
    local mapId = game and game.world and game.world.map and game.world.map.id
    local playerId = game and game.save and game.save.player and game.save.player.id
    local mon
    for _ = 1, 64 do
      if pending then Forms.state.pending = pending end
      mon = newMon(data, species, level, opts)
      if not mon or not Magikarp.invalid(Magikarp.lengthMm(playerId, mon.dvs), mapId == "LAKE_OF_RAGE") then break end
    end
    return mon
  end)

  if Log then Log.say("magikarp: Polished's lengths, record and wild check") end
  return true
end

return Magikarp
