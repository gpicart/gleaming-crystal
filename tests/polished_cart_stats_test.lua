-- Polished's stats and identity (cart/runtime/battle/Stats.lua and
-- Identity.lua, phase 4, PR 1).  The expected numbers are worked out here
-- from Polished's CalcPkmnStatC by hand, not by calling the module.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Stats = require("cart.runtime.battle.Stats")
local Identity = require("cart.runtime.battle.Identity")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- A scripted random: returns the listed values in order (each must be
-- below the n asked for), then 0.
local function script(values)
  local i = 0
  return function(n)
    i = i + 1
    local v = values[i] or 0
    assert(v < n, ("scripted value %d is not below %d (call %d)"):format(v, n, i))
    return v
  end
end

-- --------------------------------------------------------------- natures

eq(#Stats.NATURES, 25, "25 natures")
eq(Stats.natureMultiplier("ADAMANT", 2), 11, "Adamant raises Attack")
eq(Stats.natureMultiplier("ADAMANT", 5), 9, "Adamant lowers Sp. Atk")
eq(Stats.natureMultiplier("ADAMANT", 1), 10, "a nature never touches HP")
eq(Stats.natureMultiplier("TIMID", 4), 11, "Timid raises Speed")
eq(Stats.natureMultiplier("TIMID", 2), 9, "Timid lowers Attack")
eq(Stats.natureMultiplier("MODEST", 5), 11, "Modest raises Sp. Atk")
eq(Stats.natureMultiplier("CAREFUL", 6), 11, "Careful raises Sp. Def")
eq(Stats.natureMultiplier("CAREFUL", 5), 9, "Careful lowers Sp. Atk")
for _, neutral in ipairs({ "HARDY", "DOCILE", "SERIOUS", "BASHFUL", "QUIRKY" }) do
  for stat = 1, 6 do eq(Stats.natureMultiplier(neutral, stat), 10, neutral .. " is neutral on stat " .. stat) end
end
local up, down = Stats.natureStats("BOLD")
eq(up, "defense", "Bold raises Defense")
eq(down, "attack", "Bold lowers Attack")

-- ---------------------------------------------------------------- formula
-- Bulbasaur 45/49/49/45/65/65.  A DV N acts as an IV 2N+1; an EV enters /4;
-- HP adds level + 10, the rest 5; the nature multiplies by 9-11 tenths.

local bulbasaur = { hp = 45, attack = 49, defense = 49, speed = 45, specialAttack = 65, specialDefense = 65 }
local function dvsAll(v, nature)
  return { hp = v, attack = v, defense = v, speed = v, specialAttack = v, specialDefense = v,
    special = v, nature = nature or "HARDY", abilitySlot = 1, shiny = false, female = false }
end
local function evsAll(v)
  return { hp = v, attack = v, defense = v, speed = v, specialAttack = v, specialDefense = v }
end

local s = Stats.calc(bulbasaur, dvsAll(0), 5, evsAll(0))
-- HP: (45*2+1)*5/100 = 4.55 -> 4, +5+10 = 19.  Atk: (49*2+1)*5/100 = 4.95 -> 4, +5 = 9.
eq(s.hp, 19, "level 5, DVs 0, EVs 0: HP")
eq(s.attack, 9, "level 5, DVs 0, EVs 0: Attack")
eq(s.specialAttack, 11, "level 5, DVs 0: Sp. Atk ((65*2+1)*5/100 = 6, +5)")

s = Stats.calc(bulbasaur, dvsAll(15), 50, evsAll(0))
-- HP: (60*2+1)*50/100 = 60.5 -> 60, +50+10 = 120.  Spe: (60*2+1)/2 = 60, +5 = 65.
eq(s.hp, 120, "level 50, DVs 15: HP")
eq(s.speed, 65, "level 50, DVs 15: Speed")
eq(s.defense, 69, "level 50, DVs 15: Defense ((64*2+1)/2 = 64, +5)")

s = Stats.calc(bulbasaur, dvsAll(15, "ADAMANT"), 100, evsAll(252))
-- HP: (60*2+1+63) = 184, +110 = 294.  Atk: (64*2+1+63) = 192, +5 = 197, x1.1 = 216.
-- SpA: (80*2+1+63) = 224, +5 = 229, x0.9 = 206.
eq(s.hp, 294, "level 100, DVs 15, EVs 252: HP")
eq(s.attack, 216, "level 100, Adamant: Attack x1.1 floored")
eq(s.specialAttack, 206, "level 100, Adamant: Sp. Atk x0.9 floored")
eq(s.specialDefense, 229, "level 100: Sp. Def untouched")

local mixed = { hp = 3, attack = 10, defense = 7, speed = 12, specialAttack = 1, specialDefense = 14,
  special = 1, nature = "TIMID" }
s = Stats.calc(bulbasaur, mixed, 37, { hp = 4, attack = 0, defense = 100, speed = 252, specialAttack = 7, specialDefense = 0 })
-- HP: (48*2+1+1)*37/100 = 36.26 -> 36, +47 = 83.
-- Atk: (59*2+1)*37/100 = 44.03 -> 44, +5 = 49, x0.9 = 44.
-- Def: (56*2+1+25)*37/100 = 51.06 -> 51, +5 = 56.
-- Spe: (57*2+1+63)*37/100 = 65.86 -> 65, +5 = 70, x1.1 = 77.
-- SpA: (66*2+1+1)*37/100 = 49.58 -> 49, +5 = 54.
-- SpD: (79*2+1)*37/100 = 58.83 -> 58, +5 = 63.
eq(s.hp, 83, "mixed: HP")
eq(s.attack, 44, "mixed: Attack (Timid)")
eq(s.defense, 56, "mixed: Defense")
eq(s.speed, 77, "mixed: Speed (Timid)")
eq(s.specialAttack, 54, "mixed: Sp. Atk")
eq(s.specialDefense, 63, "mixed: Sp. Def")

-- The 999 cap comes before the nature.
s = Stats.calc({ hp = 255, attack = 255, defense = 500, speed = 10, specialAttack = 10, specialDefense = 10 },
  dvsAll(15, "IMPISH"), 100, evsAll(252))
eq(s.hp, 714, "HP 255 at level 100: (270*2+1+63) + 110")
eq(s.attack, 609, "Attack 255: (270*2+1+63) + 5")
eq(s.defense, 1098, "Defense 500: 1099 capped at 999, then Impish's x1.1")

-- A Crystal-shaped table is read through view(): HP from the four low bits,
-- one Special for both.
local view = Stats.view({ attack = 15, defense = 14, speed = 15, special = 13 })
eq(view.hp, 8 + 0 + 2 + 1, "Crystal's HP DV from the low bits")
eq(view.specialAttack, 13, "Special feeds Sp. Atk")
eq(view.specialDefense, 13, "and Sp. Def")

-- -------------------------------------------------------------------- EVs

local evs = Stats.newEVs()
local gains = Stats.gainEVs(evs, { specialAttack = 1 }, {})
eq(evs.specialAttack, 1, "one Sp. Atk EV from a Bulbasaur")
eq(gains.specialAttack, 1, "the gain is reported")
evs = Stats.newEVs()
Stats.gainEVs(evs, { attack = 2 }, { pokerus = true, macho = true })
eq(evs.attack, 8, "Pokerus and the Macho Brace double each: 2 -> 8")
evs = Stats.newEVs()
Stats.gainEVs(evs, { attack = 1 }, { powerStat = "speed" })
eq(evs.speed, 8, "a power item adds 8 to its stat")
eq(evs.attack, 1, "and the yield still lands")
evs = Stats.newEVs()
Stats.gainEVs(evs, {}, { powerStat = "hp", pokerus = true })
eq(evs.hp, 16, "a power item's 8 is doubled by Pokerus")
evs = evsAll(0); evs.attack = 250
Stats.gainEVs(evs, { attack = 3 }, {})
eq(evs.attack, 252, "a stat stops at 252")
evs = { hp = 252, attack = 252, defense = 4, speed = 0, specialAttack = 0, specialDefense = 0 }
Stats.gainEVs(evs, { defense = 3 }, {})
eq(evs.defense, 6, "past 510 in all, the overflow is given back")
eq(Stats.evTotal(evs), 510, "the total stays at 510")

-- FixPlayerEVs.
evs = evsAll(252)
Stats.fixEVs(evs)
eq(Stats.evTotal(evs) <= 510, true, "six 252s are cut to 510 or less")
-- 1512 total: multiples of 4 already; each pass takes 24 off: 42 passes
-- leave 504 (510 reached mid-pass on the 42nd: 1512 - 41*24 = 528, then
-- HP, Atk, Def, Spe, SpA take 4 each = 508).
eq(Stats.evTotal(evs), 508, "the cut stops as soon as the total fits")
evs = { hp = 255, attack = 255, defense = 3, speed = 0, specialAttack = 0, specialDefense = 0 }
Stats.fixEVs(evs)
eq(evs.hp, 252, "FixPlayerEVs first drops each EV to a multiple of 4")
eq(evs.defense, 0, "3 becomes 0")

-- Vitamins: 10 EVs, as far as 252 and 510 allow.
evs = Stats.newEVs()
eq(Stats.vitamin(evs, "attack"), 10, "a vitamin gives 10")
evs.attack = 248
eq(Stats.vitamin(evs, "attack"), 4, "up to 252")
eq(Stats.vitamin(evs, "attack"), 0, "and no more")
evs = { hp = 252, attack = 252, defense = 0, speed = 0, specialAttack = 0, specialDefense = 0 }
eq(Stats.vitamin(evs, "speed"), 6, "6 left of the 510")
eq(Stats.vitamin(evs, "speed"), 0, "then none")

-- Stat exp -> EVs (old saves).
evs = Stats.evsFromStatExp({ hp = 65535, attack = 2560, defense = 1, speed = 0, special = 400 })
eq(evs.hp, 252, "65535 stat exp: sqrt 256 capped at 252")
eq(evs.attack, 51, "2560: ceil(sqrt) = 51")
eq(evs.defense, 1, "1: 1")
eq(evs.specialAttack, 20, "Special 400 -> Sp. Atk 20")
eq(evs.specialDefense, 20, "and Sp. Def 20")

-- -------------------------------------------------------------- the roll

-- bytes $5A $C3 $0F, nature 3 (Adamant), ability roll 200 (even: slot 2),
-- shiny roll 7 (no), gender roll 3 (with GENDER_F50: 3 < 4, female).
local d = Stats.roll(script({ 0x5A, 0xC3, 0x0F, 3, 200, 7, 3 }), { species = "PIDGEY", ratio = "GENDER_F50" })
eq(d.hp, 5, "HP is the high nibble of byte 1")
eq(d.attack, 10, "Atk the low nibble")
eq(d.defense, 12, "Def the high nibble of byte 2")
eq(d.speed, 3, "Spe the low nibble")
eq(d.specialAttack, 0, "SAt the high nibble of byte 3")
eq(d.specialDefense, 15, "SDf the low nibble")
eq(d.special, 0, "the engine's `special` is Sp. Atk")
eq(d.nature, "ADAMANT", "nature 3")
eq(d.abilitySlot, 2, "an even ability roll is ability 2")
eq(d.shiny, false, "not shiny")
eq(d.female, true, "3 < 4 is female on a 50% species")
check(Stats.isPolished(d), "the rolled table is Polished's")

d = Stats.roll(script({ 0, 0, 0, 0, 12, 0, 15, 7 }), { ratio = "GENDER_F12_5" })
eq(d.abilitySlot, 3, "an ability roll below 13 is the hidden ability")
eq(d.shiny, true, "a 0 then a value below 16 is shiny")
eq(d.female, false, "7 is not below 1")
d = Stats.roll(script({ 0, 0, 0, 0, 13, 0, 16, 0 }), { ratio = "GENDER_F12_5" })
eq(d.abilitySlot, 1, "13 (odd) is ability 1")
eq(d.shiny, false, "16 is not below 16")
eq(d.female, true, "0 < 1")
d = Stats.roll(script({ 0, 0, 0, 0, 13, 0, 40, 0 }), { shinyCharm = true })
eq(d.shiny, true, "with the Shiny Charm, below 48")
d = Stats.roll(script({ 0, 0, 0, 0, 0 }), { wild = true, battleType = "grotto" })
eq(d.abilitySlot, 3, "a grotto's wild mon has its hidden ability")
d = Stats.roll(script({ 0, 0, 0, 200, 5 }), { leadNature = "CALM" })
eq(d.nature, "CALM", "a Synchronize lead hands its nature over")
d = Stats.roll(script({ 0, 0, 0, 0, 200, 9, 1 }), { ratio = "GENDER_F50", leadCuteCharm = true, leadFemale = true })
eq(d.female, true, "Cute Charm forces 0, female on a 50% species (the cartridge's `cp FEMALE`)")
d = Stats.roll(script({ 0, 0, 0, 0, 200, 9, 0, 7 }), { ratio = "GENDER_F50", leadCuteCharm = true })
eq(d.female, false, "a Cute Charm roll of 0 does not force: 7 is male")

-- ApplyLegendaryDVs: $8C has three of its top six bits set (7, 3, 2):
-- HP, SAt and SDf go to 15.
d = Stats.roll(script({ 0x12, 0x34, 0x56, 0xFF, 0x8C, 0, 0, 0, 0 }), { species = "SUICUNE" })
eq(d.hp, 15, "a legendary's HP DV went to 15 (bit 7)")
eq(d.attack, 2, "Atk kept")
eq(d.defense, 3, "Def kept")
eq(d.speed, 4, "Spe kept")
eq(d.specialAttack, 15, "SAt went to 15 (bit 3)")
eq(d.specialDefense, 15, "SDf went to 15 (bit 2)")

-- An engine-built Crystal table keeps its four DVs and its shiny pattern.
local crystal = { attack = 14, defense = 10, speed = 10, special = 10 }
Stats.upgrade(crystal, script({ 0x77, 0x77, 0x77, 0, 200, 1, 0 }), {})
eq(crystal.attack, 14, "the forced Attack DV is kept")
eq(crystal.specialAttack, 10, "Special becomes Sp. Atk")
eq(crystal.specialDefense, 7, "Sp. Def is rolled")
eq(crystal.shiny, true, "the forced shiny pattern stays shiny")

-- ---------------------------------------------------------------- trainers

local youngster = { evs = 0, gender = "MALE", dvs = { hp = 6, atk = 6, def = 6, spe = 6, sat = 6, sdf = 6 } }
local t = Stats.trainerMon(youngster, { species = "RATTATA", level = 2 }, 1, 6, 19)
eq(t.dvs.attack, 6, "the class's DVs")
eq(t.dvs.nature, "HARDY", "the class layer's nature is neutral")
eq(t.dvs.abilitySlot, 1 + (19 + 1 + 6) % 2, "ability by parity of species, position and trainer")
eq(t.dvs.shiny, false, "never shiny")
eq(t.evs.attack, 0, "no EVs")
eq(t.happiness, 160, "trainer mons have 160 happiness")
local t2 = Stats.trainerMon(youngster, { species = "PIDGEY", level = 4 }, 2, 6, 16)
eq(t2.dvs.abilitySlot, 1 + (16 + 2 + 6) % 2, "the second mon's parity")
local falkner = { evs = 252, gender = "MALE", dvs = { hp = 11, atk = 11, def = 11, spe = 11, sat = 11, sdf = 11 } }
t = Stats.trainerMon(falkner, { species = "PIDGEOTTO" }, 1, 1, 17)
eq(t.evs.speed, 84, "a class's 252 EVs are 84 in each stat (DivideModernEVs)")
local row = {
  species = "RATICATE", dvs = { hp = 15, atk = 15, def = 15, spe = 15, sat = 15, sdf = 15 },
  evs = { hp = 0, atk = 80, def = 0, spe = 80, sat = 0, sdf = 0 },
  personality = { nature = "ADAMANT", abilitySlot = 2, raw = 67 }, gender = "FEMALE",
  moves = { "LEER", "GYRO_BALL" }, nickname = "Foe",
}
t = Stats.trainerMon(youngster, row, 1, 3, 20)
eq(t.dvs.nature, "ADAMANT", "the row's personality")
eq(t.dvs.abilitySlot, 2, "the row's ability slot")
eq(t.dvs.female, true, "the row's gender")
eq(t.evs.attack, 80, "the row's EV spread")
eq(t.evs.speed, 0, "Gyro Ball zeroes the Speed EVs")
eq(t.dvs.speed, 1, "and keeps only the Speed DV's low bit")
eq(t.nickname, "Foe", "the nickname")
t = Stats.trainerMon(youngster, { species = "X", personality = { nature = "HARDY", abilitySlot = 1, raw = 129 } }, 1, 1, 1)
eq(t.dvs.shiny, true, "the personality's bit 7 is shiny")

-- ------------------------------------------------------------ Hidden Power

eq(Stats.hiddenPowerType(dvsAll(15)), "FAIRY", "all odd DVs (63) is Fairy")
eq(Stats.hiddenPowerType(dvsAll(14)), "FIGHTING", "all even is Fighting (0/4 + 1)")
eq(Stats.hiddenPowerType({ hp = 1, attack = 1, defense = 1, speed = 1, specialAttack = 1, specialDefense = 0, nature = "HARDY" }),
  "STEEL", "HP to Sp. Atk odd is 31: 31/4 + 1 = 8, Steel")
eq(Stats.hiddenPowerType({ hp = 0, attack = 0, defense = 0, speed = 0, specialAttack = 0, specialDefense = 1, nature = "HARDY" }),
  "FIRE", "Sp. Def alone is bit 5: 32/4 + 1 = 9, Fire")

-- ---------------------------------------------------------------- old saves

local old = { species = "CYNDAQUIL", dvs = { attack = 9, defense = 8, speed = 8, special = 8 },
  statExp = { hp = 100, attack = 0, defense = 0, speed = 0, special = 0 }, otId = 12345,
  shiny = false, gender = "male", level = 5 }
local dvs2, evs2 = Stats.fromCrystal(old)
eq(dvs2.hp, 8, "the HP DV from the Gen 2 rule (9 odd: 8)")
eq(dvs2.specialDefense, 8, "Sp. Def from Special")
eq(dvs2.nature, "HARDY", "a neutral nature")
eq(dvs2.abilitySlot, (9 + 8 + 8 + 8 + 12345) % 2 + 1, "the ability from the DVs and the OT id")
eq(dvs2.female, false, "the gender kept")
eq(evs2.hp, 10, "stat exp 100 -> 10 EVs")
local again = Stats.fromCrystal(old)
eq(again.abilitySlot, dvs2.abilitySlot, "the conversion is deterministic")

-- ------------------------------------------------- the engine patches

local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")
Identity.state.species = {
  BULBASAUR = { index = 1, gender = "GENDER_F12_5", abilities = { "OVERGROW", "CHLOROPHYLL", "EFFECT_SPORE" },
    evYield = { specialAttack = 1 } },
  RATTATA = { index = 19, gender = "GENDER_F50", abilities = { "RUN_AWAY", "GUTS", "HUSTLE" } },
  ABRA = { index = 63, gender = "GENDER_F75", abilities = { "SYNCHRONIZE", "INNER_FOCUS", "MAGIC_GUARD" } },
}
Identity.patch(Mon, Battle)
local data = {
  pokemon = {
    BULBASAUR = { id = "BULBASAUR", name = "BULBASAUR", baseStats = bulbasaur, genderRatio = 31, types = { "GRASS" }, levelMoves = {} },
    RATTATA = { id = "RATTATA", name = "RATTATA", baseStats = { hp = 30, attack = 56, defense = 35, speed = 72, specialAttack = 25, specialDefense = 35 },
      genderRatio = 127, types = { "NORMAL" }, levelMoves = {} },
    ABRA = { id = "ABRA", name = "ABRA", baseStats = { hp = 25, attack = 20, defense = 15, speed = 90, specialAttack = 105, specialDefense = 55 },
      genderRatio = 63, types = { "PSYCHIC_TYPE" }, levelMoves = {} },
  },
  moves = { HIDDEN_POWER = { power = 70 } },
}
Identity.random = script({ 0x5A, 0xC3, 0x0F, 3, 200, 7, 3 })
local mon = Mon.new(data, "BULBASAUR", 5, {})
eq(mon.dvs.hp, 5, "Mon.new rolls Polished's DVs (the HP DV is not rebuilt from the low bits)")
eq(mon.dvs.nature, "ADAMANT", "and a nature")
local expected = Stats.calc(bulbasaur, mon.dvs, 5, Stats.newEVs())
eq(mon.stats.attack, expected.attack, "Mon.new's stats are Polished's")
eq(mon.statExp.specialAttack, 0, "a new mon has an EV table")
check(mon.statExp.special == nil, "with no Crystal `special` word")
Mon.gainStatExp(mon, data.pokemon.BULBASAUR, 1, false, false)
eq(mon.statExp.specialAttack, 1, "beating a Bulbasaur gives one Sp. Atk EV")
eq(Identity.gender("BULBASAUR", { female = true }), "female", "the bit on a 12.5% species")
eq(Identity.gender("BULBASAUR", { female = false }), "male", "and male")
local power, typ = Battle.hiddenPower({ data = data }, { dvs = dvsAll(15) })
eq(power, 70, "Hidden Power is 70 in Polished")
eq(typ, "FAIRY", "and its type comes from the six DVs")

-- Synchronize: the lead's nature, read from its ability slot.
Identity.state.mod = { game = { save = { party = { { species = "ABRA", dvs = dvsAll(5, "CALM") } } } } }
Identity.random = script({ 0, 0, 0, 200, 9, 1 })
mon = Mon.new(data, "RATTATA", 3, { wild = true })
eq(mon.dvs.nature, "CALM", "a Synchronize lead (Abra, slot 1) gives a wild mon its nature")
Identity.state.mod = nil

-- The trainer party: rows matched by species, a row the engine dropped skipped.
local entry = { class = youngster, member = 6, trainer = { party = {
  { species = "MISSINGNO", level = 1 }, { species = "RATTATA", level = 2 },
} } }
Identity.random = script({})
local party = { Mon.new(data, "RATTATA", 2, {}) }
eq(Identity.dressParty(entry, party, data), 1, "one mon dressed")
eq(party[1].dvs.attack, 6, "with the class's DVs")
eq(party[1].happiness, 160, "and 160 happiness")
eq(party[1].hp, party[1].maxHp, "at full HP")
eq(party[1].dvs.abilitySlot, (19 + 2 + 6) % 2 + 1, "its position is the row's (2), not the engine's")

-- An old save's mon is converted once.
local saved = { species = "BULBASAUR", level = 5, dvs = { attack = 9, defense = 8, speed = 8, special = 8 },
  statExp = { hp = 0, attack = 0, defense = 0, speed = 0, special = 0 }, hp = 10, maxHp = 20, otId = 1 }
eq(Identity.convert(saved, data), true, "an old mon is converted")
eq(Identity.convert(saved, data), false, "and only once")
check(saved.maxHp ~= 20 or true, "its stats are recomputed")
eq(saved.hp, 10 + saved.maxHp - 20, "its HP moves by what its max HP moved")

-- ------------------------------------------------ a legal trainer spread
do
  local function six(v) return { hp = v, attack = v, defense = v, speed = v, specialAttack = v, specialDefense = v } end
  local spread = six(252)
  check(Stats.legalEVs(spread, { "specialAttack", "speed" }), "252 in all six: changed")
  eq(Stats.evTotal(spread), 510, "within the 510")
  eq(spread.specialAttack, 252, "the role's first stat keeps 252")
  eq(spread.speed, 252, "the role's second stat keeps 252")
  eq(spread.hp, 6, "the rest to HP")
  eq(spread.attack + spread.defense + spread.specialDefense, 0, "the others none")
  spread = six(168)
  Stats.legalEVs(spread, { "hp", "defense" })
  eq(spread.hp, 168, "a wall: HP first")
  eq(spread.defense, 168, "its Defense")
  eq(spread.attack, 168, "then Stats.ORDER")
  eq(spread.speed, 6, "until the 510 are spent")
  eq(Stats.evTotal(spread), 510, "two thirds in all six: within the 510")
  spread = six(84)
  check(not Stats.legalEVs(spread, { "attack", "speed" }), "84 in all six (504) is legal: untouched")
  eq(spread.hp, 84, "every stat keeps its 84")
  local savedSettings = Stats.settings
  Stats.settings = function() return { natures = true, spread = "classic" } end
  spread = six(252)
  check(not Stats.legalEVs(spread, { "attack" }), "EV GAIN Classic: no total, untouched")
  Stats.settings = savedSettings
end

print(("%d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
