-- Phase 13, PR 8: Pallet, Viridian, Pewter and Mt. Moon.  Oak's CountSeen
-- and rating table, Daisy's massage, the Trainer House's daily pick and
-- Polished's spin tiles.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Specials = require("cart.runtime.Specials")
local OakRating = require("cart.runtime.OakRating")
local TrainerHouseB1F = require("cart.runtime.TrainerHouseB1F")
local SpinTiles = require("cart.runtime.SpinTiles")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- CountSeen: TRUE at or above the 16-bit hScriptVar (setval16 NUM_POKEMON).
local function seenVm(n, want)
  local seen = {}
  for i = 1, n do seen["MON" .. i] = true end
  local world = { game = { save = { pokedex = { seen = seen } } } }
  return { specials = { world = world }, scriptVar = want % 256, cartScriptVarHigh = math.floor(want / 256) }
end
local vm = seenVm(289, 289)
Specials.HANDLERS.CountSeen(vm)
eq(vm.scriptVar, 1, "289 seen of NUM_POKEMON 289: the Oval Charm")
vm = seenVm(288, 289)
Specials.HANDLERS.CountSeen(vm)
eq(vm.scriptVar, 0, "288 seen: not yet")
check(Specials.HANDLERS.DaisyMassage ~= nil, "Daisy's massage answered")

-- Polished's rating table: nineteen rows, the caps past 255.
local rom = {}
for i = 1, 19 do rom[("_OakRating%02d"):format(i)] = ("line %d{DONE}"):format(i) end
local rows = OakRating.table(rom)
eq(#rows, 19, "nineteen ratings")
eq(OakRating.find(rows, 0).text, "line 1", "none caught: the first line")
eq(OakRating.find(rows, 229).text, "line 16", "229 caught: row 16")
eq(OakRating.find(rows, 230).text, "line 17", "230 caught: row 17 (cap 259)")
eq(OakRating.find(rows, 259).text, "line 17", "259 caught: still row 17")
eq(OakRating.find(rows, 260).text, "line 18", "260 caught: row 18 (cap 288)")
eq(OakRating.find(rows, 289).text, "line 19", "289 caught: the perfect Pokedex")
eq(OakRating.find(rows, 120).sfx, "Sfx_CaughtMon", "rows 9 and 10 play SFX_CAUGHT_MON")

-- The Trainer House's daily pick.
local function seq(values)
  local i = 0
  return function() i = i + 1; return values[i] or 0 end
end
local all = function() return true end
local none = function() return false end
eq(TrainerHouseB1F.pick(0, seq({ 1 }), all), 2, "0 draws: RandomRange 1 + 1 is Carrie")
eq(TrainerHouseB1F.pick(3, seq({ 0 }), all), 3, "today's pick is kept")
eq(TrainerHouseB1F.pick(9, seq({ 0 }), all), 1, "out of range draws again")
eq(TrainerHouseB1F.pick(4, seq({ 4, 2 }), none), 3, "En without the birds, Madoka without the beasts: drawn again")
eq(TrainerHouseB1F.OPPONENTS[4].needs, "SpecialBirdsCheck", "En wants the birds")
eq(TrainerHouseB1F.OPPONENTS[5].needs, "SpecialBeastsCheck", "Madoka wants the beasts")
eq(TrainerHouseB1F.OPPONENTS[1].class, 2, "Cal is Polished's class 2")

-- Spin tiles: an arrow starts or turns the slide, a stop tile ends it, a
-- plain tile keeps it.
eq(SpinTiles.next(nil, 0x81), "up", "COLL_SPIN_UP")
eq(SpinTiles.next("up", 0x84), "right", "COLL_SPIN_RIGHT turns it")
eq(SpinTiles.next("left", 0x00), "left", "a plain tile keeps it")
eq(SpinTiles.next("down", 0x80), nil, "COLL_STOP_SPIN ends it")
eq(SpinTiles.next(nil, 0x00), nil, "no slide on a plain tile")
check(SpinTiles.isSpin(0x80) and SpinTiles.isSpin(0x84) and not SpinTiles.isSpin(0x85),
  "$80 to $84 are spin tiles, $85 the puddle is not")

print(("pallet: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
