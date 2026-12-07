-- Phase 31, PR 1: the drivers' free checks and chain mode's assertions
-- (cart/tests/drivers/checks.lua), without LOVE: synthetic saves through the
-- engine's own SaveSerializer and gen2 Save.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
if not rawget(_G, "love") then
  local ok = pcall(require, "tests.love_stub")
  if not ok then rawset(_G, "love", { filesystem = {}, math = { random = math.random } }) end
end

local C = dofile("cart/tests/drivers/checks.lua")
local SaveSerializer = require("src.core.SaveSerializer")
local Save = require("src.core.gen2.Save")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ round trip
local function newSave()
  local s = Save.newGame({ trainerId = 1234, playerName = "KRIS" })
  s.party = { { species = "CYNDAQUIL", level = 5, hp = 20, maxHp = 20,
    moves = { { id = "TACKLE", pp = 35, maxPp = 35 } } } }
  s.position = { map = "NEW_BARK_TOWN", x = 5, y = 6, facing = "down" }
  s.inventory = { POTION = 2 }
  return s
end

local ok, why = C.roundTrip(newSave())
check(ok, "a new game's save survives the round trip: " .. table.concat(why or {}, "; "))

-- A value the serializer cannot write fails the check (the encode, not a crash).
local bad = newSave()
bad.party[1].onFaint = function() end
ok, why = C.roundTrip(bad)
check(not ok and why[1]:find("^encode"), "a function in the save fails at the encode")

-- A field the load drops or changes is reported with its path.
local fakeSave = setmetatable({
  migrate = function(d) d.party[1].level = 6 end,
}, { __index = Save })
ok, why = C.roundTrip(newSave(), { Save = fakeSave })
check(not ok, "a field the load changes fails the round trip")
check(why[1] and why[1]:find("party.1.level: 5 %-> 6"), "the diff names the path: " .. tostring(why[1]))

-- An infinite number is written as inf and does not read back.
local inf = newSave()
inf.player.money = 1 / 0
ok, why = C.roundTrip(inf, { Save = setmetatable({ normalize = function() end }, { __index = Save }) })
check(not ok, "a number the reader cannot read fails the round trip")

-- Polished's event flags past Crystal's 256 bytes: the engine's load
-- dropped them until the cart's Boot gave Save Polished's 288 (the first
-- thing this check found).
local Boot = dofile("cart/runtime/Boot.lua")
local wide = newSave()
wide.events = { [10] = 1, [258] = 192, [287] = 1 }
local before = Save.EVENT_BYTES
Save.EVENT_BYTES = 256
ok, why = C.roundTrip(wide)
check(not ok and why[1]:find("quarantined 2 lostEvents"), "Crystal's 256 bytes drop Polished's flags past 2047")
Boot.apply({ game = {}, hooks = { wrap = function() end } })
check(Save.EVENT_BYTES >= Boot.POLISHED_EVENT_BYTES, "the cart's boot gives Save at least Polished's wEventFlags")
ok, why = C.roundTrip(wide)
check(ok, "Polished's flags survive the round trip: " .. table.concat(why or {}, "; "))
-- The cart's own flags from 4000 (the Orange gyms' trainers, the Rogue
-- room, the annex): the battery's orangegyms driver lost them on a load.
local Gyms = dofile("cart/runtime/orange/Gyms.lua")
for _, last in ipairs({ Gyms.FIRST_EVENT + 11, 4103, 4111 }) do
  check(last < Save.EVENT_BYTES * 8, "flag " .. last .. " fits in Save.EVENT_BYTES")
end
wide.events[500], wide.events[514] = 255, 8
ok, why = C.roundTrip(wide)
check(ok, "the cart's flags past 4000 survive the round trip: " .. table.concat(why or {}, "; "))
wide.events[Save.EVENT_BYTES] = 1
ok = C.roundTrip(wide)
check(not ok, "a byte past the limit is still dropped")
Save.EVENT_BYTES = before

-- The eggs a script gives start at the species' hatch counter (the second
-- thing the long run found: they started at 0 and hatched on the first step).
local Species = require("cart.runtime.Species")
eq(Species.eggSteps("HATCH_FASTEST"), 5, "the fastest hatch rate is 5 cycles")
eq(Species.eggSteps("HATCH_MEDIUM_FAST"), 20, "the medium-fast rate is 20 cycles")
eq(Species.eggSteps("HATCH_SLOWEST"), 40, "the slowest is 40")
eq(Species.eggSteps("HATCH_UNKNOWN", { eggSteps = 120 }), 120, "a species that lays no egg keeps the engine's")
eq(Species.eggSteps(nil), nil, "no rate, no base, no counter")

-- ------------------------------------------------------------ diff
local d = C.diff({ a = 1, b = { c = 2 } }, { a = 1, b = { c = 3 }, e = true })
eq(#d, 2, "diff finds two paths")
eq(d[1], "b.c: 2 -> 3", "diff: the changed leaf")
eq(d[2], "e: nil -> true", "diff: the added key")
eq(#C.diff({ x = 0 / 0 }, { x = 0 / 0 }), 0, "diff: NaN equals NaN")

-- ------------------------------------------------------------ sanity
local data = {
  pokemon = { CYNDAQUIL = {}, PIDGEY = {} },
  moves = { TACKLE = {}, EMBER = {} },
  items = { POTION = { pocket = "ITEM" }, POKE_BALL = { pocket = "BALL" } },
  gen2Maps = { NEW_BARK_TOWN = {} },
}
local noBag = { Bag = false }
ok, why = C.sanity(newSave(), data, noBag)
check(ok, "a sane save passes: " .. table.concat(why or {}, "; "))

local s = newSave()
for i = 2, 7 do s.party[i] = { species = "PIDGEY", level = 3, hp = 10, maxHp = 10, moves = {} } end
ok, why = C.sanity(s, data, noBag)
check(not ok and why[1] == "party of 7", "seven in the party fails")

s = newSave(); s.party[1].species = "MISSINGNO"
ok, why = C.sanity(s, data, noBag)
check(not ok and why[1]:find("unknown species MISSINGNO"), "an unknown species fails")

s = newSave(); s.party[1].hp = 21
ok, why = C.sanity(s, data, noBag)
check(not ok and why[1]:find("HP 21 of 20"), "HP over the maximum fails")

s = newSave(); s.party[1].moves[2] = { id = "HYPER_BEAM" }
ok, why = C.sanity(s, data, noBag)
check(not ok and why[1]:find("unknown move HYPER_BEAM"), "an unknown move fails")

s = newSave(); s.party[1].moves = { "TACKLE", "EMBER", "TACKLE", "EMBER", "TACKLE" }
ok, why = C.sanity(s, data, noBag)
check(not ok and why[1]:find("5 moves"), "five moves fail")

s = newSave(); s.party[1] = { egg = true, species = "TOGEPI" }
ok = C.sanity(s, data, noBag)
check(ok, "an egg's species is not checked")

s = newSave(); s.inventory.MASTER_KEY = 1
ok, why = C.sanity(s, data, noBag)
check(not ok and why[1]:find("unknown item MASTER_KEY"), "an unknown item fails")

s = newSave(); s.inventory.POTION = 1.5
ok, why = C.sanity(s, data, noBag)
check(not ok and why[1]:find("count 1.5"), "a fractional count fails")

s = newSave(); s.player.money = 1000000
ok, why = C.sanity(s, data, noBag)
check(not ok and why[1]:find("money"), "money over the cap fails")

s = newSave(); s.cartBattlePoints = -1
ok, why = C.sanity(s, data, noBag)
check(not ok and why[1]:find("BP"), "negative BP fails")

s = newSave(); s.position.map = "NOWHERE"
ok, why = C.sanity(s, data, noBag)
check(not ok and why[1]:find("NOWHERE"), "a map that does not exist fails")

-- The pockets, through a Bag with its slot count.
local fakeBag = { slots = function(_, _, pocket) return pocket == "BALL" and 13 or 0 end,
  capacity = function(_, pocket) return pocket == "BALL" and 12 or 20 end }
ok, why = C.sanity(newSave(), data, { Bag = fakeBag })
check(not ok and why[1] == "pocket BALL: 13 slots of 12", "a full pocket's overflow fails")

-- ------------------------------------------------------------ suspect lines
check(C.suspect("[error] mod x failed: y"), "an engine error is suspect")
check(C.suspect("[warn] [gleaming_crystal] hook battle.start failed: boom -- link skipped"), "a failed hook is suspect")
check(C.suspect("[warn] gen2 script: unimplemented opcode 'x' skipped"), "an unimplemented opcode is suspect")
check(not C.suspect("[warn] [gleaming_crystal] the audio registry is deprecated; use sfx"), "a deprecation is not")
check(not C.suspect("[info] saved gold game"), "info is not")
check(C.suspect("[polished] import FAILED after 1.00 s: x"), "the cart's FAILED is suspect")
check(C.suspect("[polished] house day care: step failed: x"), "the cart's failed is suspect")
check(C.suspect("[polished] items: 3 of the engine's given, 1 new, 2 removed, 2 refused; 5 marts"), "a non-zero refused count is suspect")
check(not C.suspect("[polished] items: 3 of the engine's given, 1 new, 2 removed, 0 refused; 5 marts"), "zero refused is not")
check(C.suspect("[polished] evolutions: EEVEE refused: x"), "a refusal with its reason is suspect")
check(C.suspect("[polished]   items refused: X"), "the refusal list's lines are suspect")
check(not C.suspect("[polished] audio: 221 sound effects (15 new, 0 of Crystal's removed, 0 failed); 289 cries (0 of Crystal's removed, 0 silent, 0 headers failed)"),
  "counts of 0 failed are not suspect")
check(C.suspect("[polished] audio: 221 sound effects (15 new, 0 of Crystal's removed, 0 failed); 289 cries (0 of Crystal's removed, 0 silent, 2 headers failed)"),
  "a count of 2 failed is")
check(C.suspect("[polished] map sign: draw failed: x"), "a failure with its reason is suspect")
check(C.suspect("[polished] quick heal: the nurse's std script NOT found"), "NOT found is suspect")
check(not C.suspect("[driver] OK the battle failed as it should"), "the driver's own lines are not")

-- ------------------------------------------------------------ allow list
local path = os.tmpname()
local f = assert(io.open(path, "w"))
f:write("# a comment\n")
f:write("errors\t*\tmystery_dungeon_follower failed\t# not the cart's\n")
f:write("roundtrip\tbox\tchanged boxes%.\t# the box driver's hand-made box\n")
f:close()
local allow = C.loadAllow(path)
os.remove(path)
eq(#allow, 2, "the allow list's two rows")
check(C.allowed(allow, "errors", "violet", "[error] mod mystery_dungeon_follower failed: x"), "a * row allows every driver")
check(C.allowed(allow, "roundtrip", "box", "changed boxes.1: 1 -> 2"), "a driver row allows its driver")
check(not C.allowed(allow, "roundtrip", "party", "changed boxes.1: 1 -> 2"), "and no other")
check(not C.allowed(allow, "sanity", "box", "changed boxes.1"), "nor another check")
eq(#C.loadAllow("/nonexistent/allow.txt"), 0, "no file, no rows")

-- The repository's own list parses, every row with a known check.
allow = C.loadAllow("cart/tests/drivers/checks_allow.txt")
for _, a in ipairs(allow) do
  check(a.check == "errors" or a.check == "roundtrip" or a.check == "sanity", "known check " .. a.check)
  check(pcall(string.find, "", a.pattern), "pattern compiles: " .. a.pattern)
end

-- ------------------------------------------------------------ chain mode
local events = { E1 = true }
local game = {
  save = { player = { badges = { ZEPHYR = true }, kantoBadges = {} }, inventory = { SQUIRTBOTTLE = 1 }, party = { {} } },
  world = { events = { get = function(_, e) return events[e] end } },
}
local missing = C.missing(game, { badges = { "ZEPHYR" }, events = { "E1" }, items = { "SQUIRTBOTTLE" }, party = 1 })
eq(#missing, 0, "nothing missing")
missing = C.missing(game, { badges = { "ZEPHYR", "HIVE" }, kantoBadges = { "BOULDER" },
  events = { "E1", "E2" }, items = { "SQUIRTBOTTLE", "SECRETPOTION" }, party = 2 })
eq(table.concat(missing, ", "), "badge HIVE, Kanto badge BOULDER, event E2, item SECRETPOTION, a party of 2 (has 1)",
  "each missing thing named")

-- ------------------------------------------------------------ summary
local sum = C.summary({ player = { badges = { ZEPHYR = true, HIVE = true }, kantoBadges = {}, money = 1234 },
  party = { { species = "QUILAVA", level = 20 } }, pokedex = { seen = { A = true, B = true }, caught = { A = true } },
  playTime = { hours = 2, minutes = 5 }, position = { map = "AZALEA_TOWN" } })
eq(sum, "badges=2 kanto=0 party=1 lead=QUILAVA:20 dex=1/2 money=1234 play=2:05 map=AZALEA_TOWN", "the ledger's state line")

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
