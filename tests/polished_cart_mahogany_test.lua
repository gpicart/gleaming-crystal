-- Phase 9, PR 2: Route 42 to the Lake of Rage, without the ROM.  Polished's
-- Magikarp lengths (cart/runtime/Magikarp.lua) against values the 3.2.3 ROM
-- computed in PyBoy (CalcMagikarpLength and PrintMagikarpLength called on
-- each input), the record, the wild check; the Hidden Power guru and
-- FindThatSpecies (cart/runtime/Specials.lua).  The real run is
-- cart/tests/drivers/mahogany.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Magikarp = dofile("cart/runtime/Magikarp.lua")
local Specials = dofile("cart/runtime/Specials.lua")
local Stats = dofile("cart/runtime/battle/Stats.lua")
local TextBuffers = dofile("cart/runtime/TextBuffers.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- { OT ID, DV word (HP/Atk, Def/Spe), length in mm } from the ROM.  404
-- such rows matched when the module was written; these are a sample.
local ROM = {
  { 0, 0, 190 }, { 65535, 65535, 190 }, { 4660, 43981, 451 }, { 54321, 0, 644 },
  { 60687, 48930, 361 }, { 35013, 18158, 435 }, { 24398, 843, 953 }, { 44345, 60780, 576 },
  { 10592, 43781, 634 }, { 5360, 49678, 1044 }, { 22205, 59247, 351 }, { 55389, 20598, 397 },
  { 22076, 31196, 387 }, { 6728, 14542, 452 }, { 17357, 8300, 1052 }, { 50287, 13326, 398 },
  { 38165, 26864, 524 }, { 29399, 55280, 1090 }, { 11496, 34961, 362 }, { 27510, 51975, 885 },
  { 36855, 44782, 410 }, { 5661, 26146, 352 }, { 690, 53895, 588 }, { 7181, 49652, 653 },
}
for _, row in ipairs(ROM) do
  eq(Magikarp.lengthMm(row[1], row[2]), row[3], ("length of ID %d, DVs %04x"):format(row[1], row[2]))
end

-- The DV word from the cart's DV table: HP/Atk, Def/Spe.
eq(Magikarp.dvWord({ hp = 10, attack = 11, defense = 12, speed = 13, specialAttack = 1, specialDefense = 2 }),
  0xABCD, "the DV word is HP/Atk, Def/Spe")
eq(Magikarp.lengthMm(4660, { hp = 10, attack = 11, defense = 12, speed = 13 }), 451, "a DV table measures as its word")

-- PrintMagikarpLength (imperial) on the ROM.
local PRINTED = { [190] = "0'7\"", [451] = "1'5\"", [644] = "2'1\"", [1066] = "3'5\"", [1536] = "5'0\"",
  [1600] = "5'2\"", [1616] = "5'3\"", [1786] = "5'10\"", [2193] = "7'2\"", [5171] = "16'11\"",
  [304] = "0'11\"", [999] = "3'3\"" }
for mm, text in pairs(PRINTED) do
  text = text:gsub("'", "\226\128\178"):gsub('"', "\226\128\179")
  eq(Magikarp.text(mm), text, mm .. " mm prints as " .. text)
end

-- The record: Ralph's 1066 mm on a new game, then the player's.
local save = { player = { name = "Kris", id = 4660 } }
local mm, name = Magikarp.record(save)
eq(mm, 1066, "a new game's record is 1066 mm")
eq(name, "Ralph", "held by Ralph")
Magikarp.setRecord(save, 1200, "Kris")
mm, name = Magikarp.record(save)
eq(mm, 1200, "a new record is kept")
eq(name, "Kris", "with its holder")
eq(save.magikarpRecord.feet, 3, "and the engine's record in feet")

-- CheckValidMagikarpLength with scripted rolls.
local function rolls(list)
  local i = 0
  return function() i = i + 1; return list[i] or 255 end
end
eq(Magikarp.invalid(1700, false, rolls({ 200 })), true, "1700 mm is rolled again")
eq(Magikarp.invalid(1700, false, rolls({ 5 })), false, "unless the 5% roll skips the checks")
eq(Magikarp.invalid(1605, false, rolls({ 200, 200 })), true, "1605 mm is rolled again")
eq(Magikarp.invalid(1605, false, rolls({ 200, 20 })), false, "unless the 20% roll skips that check")
eq(Magikarp.invalid(1580, false, rolls({ 200, 200 })), false, "1580 mm stays")
eq(Magikarp.invalid(2193, false, rolls({})), false, "a length past 1791 mm is not checked")
eq(Magikarp.invalid(900, true, rolls({ 200 })), true, "at the Lake, a length under 1024 mm is rolled again")
eq(Magikarp.invalid(900, true, rolls({ 50 })), false, "unless the 40% roll keeps it")
eq(Magikarp.invalid(900, false, rolls({ 200 })), false, "elsewhere it stays")

-- The guru's handlers, on a stub VM.
local function vm(party, picked)
  local v = { scriptVar = 0, specials = {
    world = { game = { save = { party = party, player = { name = "Kris", id = 1 } } } },
    selectPartyMon = function(_, done) done(picked, party[picked]) end,
    monName = function(species) return species:sub(1, 1) .. species:sub(2):lower() end,
  } }
  function v:setStringBuffer(s) self.stringBuffer = s end
  function v:showRaw(s) self.shown = s end
  return v
end
local karp = { species = "MAGIKARP", otId = 4660, dvs = { hp = 10, attack = 11, defense = 12, speed = 13 }, ot = "Kris" }
local v = vm({ karp }, 1)
v.specials.world.game.save.cartMagikarpRecord = nil
Magikarp.apply({ game = nil }, { data = function() return {} end })
-- Magikarp.apply registers on the Specials module `require` loads.
local real = require("cart.runtime.Specials")
real.HANDLERS.CheckMagikarpLength(v)
eq(v.scriptVar, 2, "a 1'5\" Magikarp does not beat Ralph's")
eq(v.stringBuffer, "1\226\128\1785\226\128\179", "its length is in the buffer, with the primes")
eq(v.shown and v.shown:find(v.stringBuffer, 1, true) ~= nil, true, "the guru says it")
local big = { species = "MAGIKARP", otId = 5360, dvs = 49678, ot = "Kris" }
v = vm({ big }, 1)
real.HANDLERS.CheckMagikarpLength(v)
eq(v.scriptVar, 2, "a 1044 mm Magikarp does not beat 1066 mm either")
v = vm({ { species = "MAGIKARP", otId = 29399, dvs = 55280, ot = "Kris" } }, 1)
real.HANDLERS.CheckMagikarpLength(v)
eq(v.scriptVar, 3, "a 1090 mm Magikarp is a new record")
eq(v.specials.world.game.save.cartMagikarpRecord.mm, 1090, "and it is kept")
v = vm({ { species = "PIDGEY" } }, 1)
real.HANDLERS.CheckMagikarpLength(v)
eq(v.scriptVar, 0, "a Pidgey is not a Magikarp")
v = vm({ karp }, nil)
real.HANDLERS.CheckMagikarpLength(v)
eq(v.scriptVar, 1, "B in the party list")

-- FindThatSpecies: MAGIKARP is 129 in Polished's order.
Specials.state.speciesByIndex = { [129] = "MAGIKARP", [19] = "RATTATA" }
v = vm({ { species = "PIDGEY" }, karp }, 1)
v.scriptVar, v.cartScriptVarHigh = 129, 0
Specials.HANDLERS.FindThatSpecies(v)
eq(v.scriptVar, 1, "a Magikarp in the party is found")
v = vm({ { species = "PIDGEY" } }, 1)
v.scriptVar, v.cartScriptVarHigh = 129, 0
Specials.HANDLERS.FindThatSpecies(v)
eq(v.scriptVar, 0, "none in the party is not")

-- The Hidden Power guru: the mon in wStringBuffer3, its type in 1.
Specials.state.stats = Stats
Specials.state.typeNames = { FIRE = "Fire", DARK = "Dark" }
Specials.state.textBuffers = TextBuffers
local dark = { species = "PIDGEY", nickname = "Pidge",
  dvs = { hp = 15, attack = 15, defense = 15, speed = 15, specialAttack = 15, specialDefense = 15, nature = 0 } }
v = vm({ dark }, 1)
Specials.HANDLERS.HiddenPowerGuru(v)
eq(v.scriptVar, 2, "the guru reads a mon")
eq(v.stringBuffer, Specials.state.typeNames[Stats.hiddenPowerType(dark.dvs)] or Stats.hiddenPowerType(dark.dvs),
  "its Hidden Power's type name is in wStringBuffer1")
local filled = TextBuffers.fill("Your {STRBUF}\nhas a Hidden Power\nof {STRBUF}!", { 0xd09f, 0xd074 },
  { [0xd09f] = "Pidge" }, v.stringBuffer)
eq(filled:find("Your Pidge", 1, true) ~= nil, true, "the guru's line names the mon")
v = vm({ { species = "PIDGEY", isEgg = true, egg = true } }, 1)
Specials.HANDLERS.HiddenPowerGuru(v)
eq(v.scriptVar, 1, "an egg has no Hidden Power yet")
v = vm({ dark }, nil)
Specials.HANDLERS.HiddenPowerGuru(v)
eq(v.scriptVar, 0, "no mon picked")

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
