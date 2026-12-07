-- A Transform survives the party menu and the summary in battle
-- (cart/runtime/battle/Identity.lua, Identity.refreshTransformed; gpicart's
-- playtest, 2026-12-04: "Ditto's Transform wears off after a few turns").
-- The engine's Mon.refreshStats runs on every party menu and summary open,
-- in battle too; on a Ditto that copied a Machamp it rebuilt the stats from
-- Machamp's base stats at the Ditto's level and DVs.  The expected numbers
-- are worked out by hand from Stats.calc's formula.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Identity = require("cart.runtime.battle.Identity")
local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

Identity.state.species = {
  DITTO = { index = 132, gender = "GENDER_UNKNOWN", abilities = { "LIMBER", "LIMBER", "IMPOSTER" } },
  MACHAMP = { index = 68, gender = "GENDER_F25", abilities = { "GUTS", "NO_GUARD", "STEADFAST" } },
}
Identity.patch(Mon, Battle)

local DATA = {
  pokemon = {
    DITTO = { id = "DITTO", name = "DITTO", types = { "NORMAL" }, genderRatio = 255, levelMoves = {},
      baseStats = { hp = 48, attack = 48, defense = 48, speed = 48, specialAttack = 48, specialDefense = 48 } },
    MACHAMP = { id = "MACHAMP", name = "MACHAMP", types = { "FIGHTING" }, genderRatio = 63, levelMoves = {},
      baseStats = { hp = 90, attack = 130, defense = 80, speed = 55, specialAttack = 65, specialDefense = 85 } },
  },
  moves = {
    TRANSFORM = { id = "TRANSFORM", power = 0, type = "NORMAL", accuracy = 100, pp = 10, effect = "EFFECT_TRANSFORM" },
    CROSS_CHOP = { id = "CROSS_CHOP", power = 100, type = "FIGHTING", accuracy = 80, pp = 5,
      effect = "EFFECT_NORMAL_HIT" },
  },
  types = {},
  text = { TransformedText = "<USER>\ntransformed into\n<STRBUF>!" },
}

local function dvs(v)
  return { hp = v, attack = v, defense = v, speed = v, specialAttack = v, specialDefense = v, special = v,
    nature = "HARDY", abilitySlot = 1, shiny = false, female = false }
end
local function newMon(species, level)
  local m = Mon.new(DATA, species, level, { dvs = dvs(15) })
  m.moves = { { id = species == "DITTO" and "TRANSFORM" or "CROSS_CHOP", pp = 5, maxPp = 5 } }
  m.item = nil
  return m
end

-- Ditto 20 (DVs 15 = IV 31, no EVs): HP (48*2+31)*20/100 = 25 +30 = 55,
-- the rest (48*2+31)*20/100 = 25 +5 = 30.  Machamp 60: Attack
-- (130*2+31)*60/100 = 174 +5 = 179, Speed (55*2+31)*60/100 = 84 +5 = 89.
local ditto, machamp = newMon("DITTO", 20), newMon("MACHAMP", 60)
eq(ditto.stats.hp, 55, "Ditto 20: HP 55")
eq(ditto.stats.attack, 30, "Ditto 20: Attack 30")
eq(machamp.stats.attack, 179, "Machamp 60: Attack 179")
local b = Battle.new({ data = DATA, party = { ditto }, wild = machamp,
  save = { player = { id = 7, name = "KRIS", badges = {} } } })
b:takeEvents()
Battle.MOVE_EFFECTS.EFFECT_TRANSFORM(b, ditto, machamp)
check(b:volatile(ditto).transformed, "Ditto transforms")
eq(ditto.species, "MACHAMP", "into a Machamp")
eq(ditto.stats.attack, 179, "with the Machamp's Attack")
eq(ditto.stats.speed, 89, "and its Speed")
eq(ditto.stats.hp, 55, "and its own HP")

-- The party menu opens (Mon.refreshStats on every party mon).
Mon.refreshStats(ditto, DATA)
eq(ditto.species, "MACHAMP", "party menu: still a Machamp")
check(b:volatile(ditto).transformed, "party menu: still transformed")
eq(ditto.stats.attack, 179, "party menu: the copied Attack stays (was 57 from Machamp's base at level 20)")
eq(ditto.stats.speed, 89, "party menu: the copied Speed stays")
eq(ditto.stats.hp, 55, "party menu: the HP is the Ditto's own")
eq(ditto.maxHp, 55, "party menu: max HP the Ditto's own")
eq(ditto.moves[1].id, "CROSS_CHOP", "party menu: the copied moves stay")
eq(ditto.name, "DITTO", "party menu: the name stays the Ditto's")
eq(ditto.types[1], "FIGHTING", "party menu: the copied type stays")
-- Twice (the summary after the party menu).
Mon.refreshStats(ditto, DATA)
eq(ditto.stats.attack, 179, "a second refresh: the copied Attack stays")

-- The level up in battle: the party record moves, the copy does not.
ditto.level = 21
Mon.refreshStats(ditto, DATA)
eq(ditto.stats.attack, 179, "level 21: the copy keeps the Machamp's Attack")
-- Ditto 21: HP (127*21/100 = 26) +31 = 57, Attack 26 +5 = 31.
eq(ditto.stats.hp, 57, "level 21: the HP is the Ditto's new HP")
eq(b:volatile(ditto).preTransform.stats.attack, 31, "level 21: the kept record has the Ditto's new Attack")

-- The battle ends: the Ditto is a Ditto, with its own numbers.
b:untransform(ditto)
eq(ditto.species, "DITTO", "after the battle: a Ditto")
eq(ditto.stats.attack, 31, "after the battle: its own Attack")
eq(ditto.stats.speed, 31, "after the battle: its own Speed")
eq(ditto.stats.hp, 57, "after the battle: its own HP")
eq(ditto.moves[1].id, "TRANSFORM", "after the battle: its own move")
eq(ditto.types[1], "NORMAL", "after the battle: its own type")

-- A mon that never transformed refreshes as before.
local plain = newMon("MACHAMP", 60)
plain.stats.attack = 1
Mon.refreshStats(plain, DATA)
eq(plain.stats.attack, 179, "a plain mon: refreshStats recomputes")

print(("%d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
