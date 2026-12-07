-- Polished's Day Care eggs (cart/runtime/DayCare.lua), on synthetic
-- parents.  The real run is cart/tests/drivers/goldenrod.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local DayCare = dofile("cart/runtime/DayCare.lua")

local checks = require("tests.polished_harness").new()
local check = checks.check

local SPECIES = {
  BULBASAUR = { gender = "GENDER_F12_5", eggGroups = { "EGG_MONSTER", "EGG_PLANT" }, hatch = "HATCH_MEDIUM_FAST",
    egg = { species = "BULBASAUR" }, eggMoves = { "CHARM", "PETAL_DANCE" },
    levelMoves = { { level = 1, move = "TACKLE" }, { level = 1, move = "GROWL" }, { level = 7, move = "LEECH_SEED" },
      { level = 13, move = "VINE_WHIP" } } },
  IVYSAUR = { gender = "GENDER_F12_5", eggGroups = { "EGG_MONSTER", "EGG_PLANT" }, egg = { species = "BULBASAUR" } },
  CHARMANDER = { gender = "GENDER_F12_5", eggGroups = { "EGG_MONSTER", "EGG_DRAGON" }, hatch = "HATCH_MEDIUM_FAST",
    egg = { species = "CHARMANDER" }, levelMoves = { { level = 1, move = "SCRATCH" } } },
  DITTO = { gender = "GENDER_UNKNOWN", eggGroups = { "EGG_DITTO", "EGG_DITTO" } },
  MAGNEMITE = { gender = "GENDER_UNKNOWN", eggGroups = { "EGG_MINERAL", "EGG_MINERAL" }, egg = { species = "MAGNEMITE" } },
  TOGEPI = { gender = "GENDER_F87_5", eggGroups = { "EGG_NONE", "EGG_NONE" } },
  NIDOKING = { gender = "GENDER_F0", eggGroups = { "EGG_MONSTER", "EGG_GROUND" }, egg = { species = "NIDORAN_M" } },
  NIDORAN_F = { gender = "GENDER_F100" }, NIDORAN_M = { gender = "GENDER_F0" },
}

-- A random source that answers a queue, then `fallback`, `fallback + 1`...
-- (the DV loop rolls until three different stats come up).
local function seq(list, fallback)
  local i = 0
  return function(n)
    i = i + 1
    local v = list[i]
    if v == nil then v = (fallback or 0) + i - #list - 1 end
    return v % n
  end
end
local NATURES = { "HARDY", "LONELY", "BRAVE", "ADAMANT", "NAUGHTY" }
local function ctx(random, keyItems)
  return { species = function(id) return SPECIES[id] end, random = random, natures = NATURES,
    hasKeyItem = function(name) return keyItems and keyItems[name] or false end }
end
local function dvs(v, female, extra)
  local d = { hp = v, attack = v, defense = v, speed = v, specialAttack = v, specialDefense = v,
    nature = "ADAMANT", abilitySlot = 2, female = female }
  for k, x in pairs(extra or {}) do d[k] = x end
  return d
end
local function mon(species, v, female, opts)
  opts = opts or {}
  return { species = species, dvs = dvs(v, female, opts.dvs), item = opts.item, otId = opts.otId or 1,
    moves = opts.moves or {}, caught = opts.ball and { ball = opts.ball } or nil }
end

-- Compatibility.
local c = ctx(seq({}))
local mother, father = mon("BULBASAUR", 15, true), mon("BULBASAUR", 0, false)
check(DayCare.compatibility(c, mother, father) == DayCare.MODERATELY, "same species, same OT: moderately")
father.otId = 2
check(DayCare.compatibility(c, mother, father) == DayCare.HIGHLY, "same species, other OT: highly")
check(DayCare.compatibility(c, mother, mon("CHARMANDER", 0, false, { otId = 2 })) == DayCare.MODERATELY,
  "another species of a shared group: moderately")
check(DayCare.compatibility(c, mother, mon("CHARMANDER", 0, false)) == DayCare.SLIGHTLY,
  "another species, same OT: slightly")
check(DayCare.compatibility(c, mother, mon("BULBASAUR", 0, true)) == DayCare.INCOMPATIBLE, "two females: no")
check(DayCare.compatibility(c, mon("DITTO", 0), mon("DITTO", 0)) == DayCare.INCOMPATIBLE, "two Dittos: no")
check(DayCare.compatibility(c, mon("MAGNEMITE", 0), mon("DITTO", 0, false, { otId = 2 })) == DayCare.MODERATELY,
  "a genderless mon with Ditto: yes")
check(DayCare.compatibility(c, mon("MAGNEMITE", 0), mother) == DayCare.INCOMPATIBLE, "genderless without Ditto: no")
check(DayCare.compatibility(c, mon("TOGEPI", 0, true), mon("DITTO", 0)) == DayCare.INCOMPATIBLE,
  "No Eggs: never, not even with Ditto")
check(DayCare.compatibility(c, mother, mon("BULBASAUR", 15, false, { otId = 2 })) == DayCare.HIGHLY,
  "matching DVs no longer stop a pair (Crystal's rule)")
check(DayCare.ENGINE_VALUE[DayCare.HIGHLY] == 254 and DayCare.fromEngine(51) == DayCare.SLIGHTLY, "the engine's scale")

-- The egg: the species and level.
local made = DayCare.generate(ctx(seq({}, 1)), mon("IVYSAUR", 15, true), mon("CHARMANDER", 0, false, { otId = 2 }))
check(made.species == "BULBASAUR", "the mother's line: an Ivysaur lays a Bulbasaur")
made = DayCare.generate(ctx(seq({}, 1)), mon("DITTO", 0), mon("NIDOKING", 0, false))
check(made.species == "NIDORAN_M" or made.species == "NIDORAN_F", "Ditto and Nidoking: a Nidoran")
check(made.mother == 2, "with Ditto, the other one is the mother")
check(made.cycles == 5, "a hatch rate missing from the record: 5 cycles")
made = DayCare.generate(ctx(seq({}, 1)), mother, father)
check(made.cycles == 20, "HATCH_MEDIUM_FAST: 20 cycles")

-- DVs: 3 inherited, 5 with a Destiny Knot, a Power item's stat always.
local function inherited(egg, parentValue)
  local n = 0
  for _, k in ipairs(DayCare.STATS) do if egg.dvs[k] == parentValue then n = n + 1 end end
  return n
end
-- Two of the same species: the first roll picks whose species (0: the
-- first).  Then random bytes 0x33 (DV 3 everywhere), the inheritance rolls,
-- then the rest.
local rolls = { 0, 0x33, 0x33, 0x33, 0, 2, 4 } -- HP, Atk, Def from parent 1 (value 15)
made = DayCare.generate(ctx(seq(rolls, 0)), mon("BULBASAUR", 15, true), mon("BULBASAUR", 0, false, { otId = 2 }))
check(made.dvs.hp == 15 and made.dvs.attack == 15 and made.dvs.defense == 15 and made.dvs.speed == 3,
  "three DVs from the rolls: HP, Attack, Defense from the mother")
rolls = { 0, 0x33, 0x33, 0x33, 0, 0, 0, 2, 4 } -- a repeated stat does not count twice
made = DayCare.generate(ctx(seq(rolls, 0)), mon("BULBASAUR", 15, true), mon("BULBASAUR", 0, false, { otId = 2 }))
check(inherited(made, 15) == 3, "a stat rolled twice is inherited once")
rolls = { 0, 0x33, 0x33, 0x33, 1, 3, 5, 7, 9 }
made = DayCare.generate(ctx(seq(rolls, 0)),
  mon("BULBASAUR", 15, true, { item = "DESTINY_KNOT" }), mon("BULBASAUR", 0, false, { otId = 2 }))
check(inherited(made, 0) == 5, "a Destiny Knot: five DVs (from the father here)")
rolls = { 0, 0x33, 0x33, 0x33, 0, 2 }
made = DayCare.generate(ctx(seq(rolls, 0)),
  mon("BULBASAUR", 15, true, { item = "POWER_ANKLET" }), mon("BULBASAUR", 0, false, { otId = 2 }))
check(made.dvs.speed == 15, "a Power Anklet passes its holder's Speed")
check(inherited(made, 15) == 3, "and counts as one of the three")

-- Nature: the Everstone holder's.
made = DayCare.generate(ctx(seq({}, 1)),
  mon("BULBASAUR", 15, true, { dvs = { nature = "BRAVE" }, item = "EVERSTONE" }), mon("BULBASAUR", 0, false))
check(made.dvs.nature == "BRAVE", "an Everstone passes the nature")

-- The ability slot: 60% the mother's.
made = DayCare.generate(ctx(seq({ 0, 0x33, 0x33, 0x33, 0, 2, 4, 11, 2 }, 0)),
  mon("BULBASAUR", 15, true, { dvs = { abilitySlot = 3 } }), mon("BULBASAUR", 0, false, { otId = 2 }))
check(made.dvs.abilitySlot == 3, "a roll of 2 of 5: the mother's slot (hidden here)")
made = DayCare.generate(ctx(seq({ 0, 0x33, 0x33, 0x33, 0, 2, 4, 11, 1, 30 }, 0)),
  mon("BULBASAUR", 15, true, { dvs = { abilitySlot = 3 } }), mon("BULBASAUR", 0, false, { otId = 2 }))
check(made.dvs.abilitySlot == 1, "a roll of 1 of 5, then 30 of 40: slot 1")
made = DayCare.generate(ctx(seq({ 0, 0x33, 0x33, 0x33, 0, 2, 4, 11, 0 }, 0)),
  mon("BULBASAUR", 15, true, { item = "ABILITY_CAP" }), mon("BULBASAUR", 0, false, { otId = 2 }))
check(made.dvs.abilitySlot == 3, "an Ability Capsule and a 0 of 4: the hidden ability")

-- Moves: level 1, shared level-up moves, then egg moves (father first).
local m = DayCare.eggMoves(ctx(seq({})), "BULBASAUR",
  { moves = { "CHARM" } }, { moves = { "PETAL_DANCE", "LEECH_SEED" } },
  { moves = { "LEECH_SEED", "CHARM" } }, { moves = { "PETAL_DANCE", "LEECH_SEED" } })
check(table.concat(m, ",") == "TACKLE,GROWL,LEECH_SEED,PETAL_DANCE" or table.concat(m, ",") == "GROWL,LEECH_SEED,PETAL_DANCE,CHARM",
  "level 1, the shared Leech Seed, the father's Petal Dance, the mother's Charm: " .. table.concat(m, ","))
check(m[#m] == "CHARM" and #m == 4, "the oldest goes when the four are full")

-- The ball: the mother's.
made = DayCare.generate(ctx(seq({}, 1)),
  mon("CHARMANDER", 15, true, { ball = "LURE_BALL" }), mon("IVYSAUR", 0, false, { ball = "MOON_BALL", otId = 2 }))
check(made.ball == "LURE_BALL" and made.species == "CHARMANDER", "the mother's ball and species")

-- Shiny: 1/256, then below 1 (+2 Shiny Charm, +5 other OT) of 16.
local function shinyWith(roll16, keyItems, otId)
  -- 3 DV bytes, 3 inheritance rolls and the one that finds none left, the
  -- ability roll (2 = mother's), the nature, then the shiny roll 0 and the
  -- 16 roll.
  local r = { 0, 0x33, 0x33, 0x33, 0, 2, 4, 11, 2, 0, 0, roll16 }
  local mm = DayCare.generate(ctx(seq(r, 1), keyItems),
    mon("BULBASAUR", 15, true), mon("BULBASAUR", 0, false, { otId = otId or 1 }))
  return mm.dvs.shiny
end
check(shinyWith(0) == true and shinyWith(1) == false, "same OT, no charm: 1 of 16")
check(shinyWith(2, { SHINY_CHARM = true }) == true, "the Shiny Charm: 3 of 16")
check(shinyWith(5, nil, 2) == true and shinyWith(6, nil, 2) == false, "other OTs: 6 of 16")
check(shinyWith(7, { SHINY_CHARM = true }, 2) == true and shinyWith(8, { SHINY_CHARM = true }, 2) == false,
  "both: 8 of 16")

-- SHINY ODDS: the option's roll after Polished's said no (gpicart's
-- playtest, 2026-12-03: eggs ignored it).
local Options = require("cart.runtime.Options")
local function eggWithOdds(odds, polishedRolls, extraRoll)
  -- The same rolls as shinyWith, Polished's shiny bytes given, then the
  -- option's roll.
  local r = { 0, 0x33, 0x33, 0x33, 0, 2, 4, 11, 2, 0 }
  for _, v in ipairs(polishedRolls) do r[#r + 1] = v end
  r[#r + 1] = extraRoll
  local c2 = ctx(seq(r, 1))
  local seen
  c2.extraShiny = function(rand)
    seen = true
    return Options.extraShiny(odds, rand)
  end
  local mm = DayCare.generate(c2, mon("BULBASAUR", 15, true), mon("BULBASAUR", 0, false))
  return mm.dvs.shiny, seen
end
check(eggWithOdds("always", { 1 }, 5) == true, "SHINY ODDS Always: every egg shiny")
check(eggWithOdds("default", { 1 }, 0) == false, "SHINY ODDS Default: Polished's odds only")
check(eggWithOdds(16, { 1 }, 0) == true and eggWithOdds(16, { 1 }, 1) == false, "SHINY ODDS 1/16: one more roll of 16")
local s, asked = eggWithOdds("always", { 0, 0 }, 5)
check(s == true and not asked, "Polished's own shiny skips the option's roll")
check(eggWithOdds(16, { 0, 15 }, 3) == false, "Polished's roll said no and so did 1/16")

-- The Odd Egg: RandomRange(100) against the odds table.
check(DayCare.oddEggIndex(0) == 1 and DayCare.oddEggIndex(9) == 1 and DayCare.oddEggIndex(10) == 2,
  "the Odd Egg's first row is 0-9")
check(DayCare.oddEggIndex(92) == 9 and DayCare.oddEggIndex(93) == 10 and DayCare.oddEggIndex(99) == 10,
  "Happiny is 91-92, Munchlax 93-99")
local odd = DayCare.oddEgg({ species = function() return { gender = "GENDER_F0" } end }, 40, true)
check(odd.species == "TYROGUE" and odd.moves[4] == "DIZZY_PUNCH", "row 4 is Tyrogue with Dizzy Punch")
check(odd.dvs.shiny and odd.dvs.abilitySlot == 3 and odd.dvs.nature == "QUIRKY" and odd.dvs.attack == 11,
  "shiny, hidden ability, Quirky, 11s")
check(odd.dvs.female == false and odd.cycles == 20, "an all-male species stays male; 20 cycles")
local Mon = { PARTY_SIZE = 6, new = function(_, species, level) return { species = species, level = level } end }
local save = { party = { {}, {}, {}, {}, {}, {} }, currentBox = 1 }
local Boxes = { isFull = function() return false end, box = function(sv) sv.boxes = sv.boxes or { {} } return sv.boxes[1] end }
local where = DayCare.giveOddEgg({ random = function() return 0 end, species = function() return nil end },
  { moves = {} }, Mon, save, Boxes)
check(where == 2 and save.boxes[1][1].isEgg and save.boxes[1][1].eggSteps == 20, "a full party sends it to the box (2)")

-- The Mystri Stage's egg (GiveMystriEgg): Togepi, its four moves, 15s.
local mystri = DayCare.mystriEgg()
check(mystri.species == "TOGEPI" and mystri.moves[4] == "AEROBLAST" and mystri.dvs.attack == 15,
  "Togepi with Aeroblast and 15s")
check(mystri.dvs.shiny and mystri.dvs.female and mystri.dvs.abilitySlot == 3 and mystri.dvs.nature == "QUIRKY",
  "shiny, female, hidden ability, Quirky")
local roomy = { party = {}, currentBox = 1 }
check(DayCare.giveSpecialEgg({ moves = {} }, Mon, roomy, Boxes, mystri) == 1 and roomy.party[1].isEgg,
  "into the party (1)")

print(("polished_cart_breeding_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
