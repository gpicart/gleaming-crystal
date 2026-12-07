-- The DexNav (cart/runtime/DexNav.lua, ui/DexNavMenu.lua) and the wild
-- rolls' evening and surf rules (cart/runtime/WildRolls.lua), phase 12,
-- PR 5, without the ROM: each page's rows and shares on a synthetic map
-- (the evening mix, the rods' cumulative chances, Headbutt 90/10), caught
-- marks per form, the callable pages by where the player stands, SELECT's
-- weighting, the level with the surf boost and WILD SCALING, the START row,
-- and the area screen's model (DexNav PR 2).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local DexNav = require("cart.runtime.DexNav")
local DexNavMenu = require("cart.runtime.ui.DexNavMenu")
local WildRolls = require("cart.runtime.WildRolls")
local Forms = require("cart.runtime.Forms")
local DexNavView = require("cart.runtime.ui.DexNavView")
local DexNavIcons = require("cart.runtime.ui.DexNavIcons")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq
local function near(a, b, label)
  check(type(a) == "number" and math.abs(a - b) < 1e-9,
    label .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")")
end

-- Forms: Rattata's Alolan form is a variant, Magikarp's pattern cosmetic.
Forms.state.records = {
  RATTATA = { ALOLAN_FORM = { kind = "variant" } },
  MAGIKARP = { MAGIKARP_SKELLY_FORM = { kind = "cosmetic" } },
}
Forms.state.slotForms = {
  grass = { ROUTE = { NITE = { [2] = "ALOLAN_FORM" } } },
  water = { ROUTE = { ANY = { [1] = "MAGIKARP_SKELLY_FORM" } } },
}

local function slots(list)
  local out = {}
  for i, s in ipairs(list) do out[i] = { species = s[1], level = s[2] } end
  return out
end
local tables = {
  grass = { ROUTE = { rates = { MORN = 10, DAY = 10, NITE = 10 }, slots = {
    MORN = slots({ { "PIDGEY", 2 }, { "SENTRET", 2 }, { "PIDGEY", 3 }, { "SENTRET", 3 }, { "RATTATA", 2 },
      { "HOPPIP", 3 }, { "HOPPIP", 4 } }),
    DAY = slots({ { "PIDGEY", 2 }, { "SENTRET", 2 }, { "PIDGEY", 3 }, { "SENTRET", 3 }, { "RATTATA", 2 },
      { "HOPPIP", 3 }, { "HOPPIP", 4 } }),
    NITE = slots({ { "HOOTHOOT", 2 }, { "RATTATA", 2 }, { "HOOTHOOT", 3 }, { "RATTATA", 3 }, { "RATTATA", 2 },
      { "HOOTHOOT", 4 }, { "HOOTHOOT", 4 } }),
  } } },
  water = { ROUTE = { rate = 4, slots = slots({ { "MAGIKARP", 10 }, { "TENTACOOL", 15 }, { "MAGIKARP", 20 } }) } },
  trees = { ROUTE = "TREEMON_SET_ROUTE" },
  rocks = { ROUTE = "TREEMON_SET_ROCK" },
  treeSets = {
    TREEMON_SET_ROUTE = {
      common = { { chance = 50, species = "SPEAROW", level = 10 }, { chance = 50, species = "AIPOM", level = 10 } },
      rare = { { chance = 100, species = "HERACROSS", level = 12 } },
    },
    TREEMON_SET_ROCK = { common = { { chance = 90, species = "KRABBY", level = 15 },
      { chance = 10, species = "SHUCKLE", level = 15 } } },
  },
}
local fishGroup = {
  chance = 128,
  old = { { chance = 178, species = "MAGIKARP", level = 10 }, { chance = 255, species = "TENTACOOL", level = 10 } },
  good = { { chance = 99, species = 0, level = 20, day = { species = "CORSOLA", level = 20 },
    nite = { species = "STARYU", level = 20 } }, { chance = 255, species = "MAGIKARP", level = 20 } },
  super = {},
}

local function pagesAt(tod, reference)
  return DexNav.pages({ tables = tables, encounters = tables, mapId = "ROUTE", fishGroup = fishGroup, tod = tod,
    reference = reference })
end
local function byId(pages)
  local out = {}
  for _, p in ipairs(pages) do out[p.id] = p end
  return out
end
local function row(page, species, form)
  for _, r in ipairs(page and page.rows or {}) do
    if r.species == species and r.form == form then return r end
  end
end

-- ------------------------------------------------------------ the pages

local pages = pagesAt("DAY")
local ids = {}
for _, p in ipairs(pages) do ids[#ids + 1] = p.id end
eq(table.concat(ids, ","), "GRASS_MORN,GRASS_DAY,GRASS_EVE,GRASS_NITE,SURF,OLD_ROD,GOOD_ROD,HEADBUTT,ROCK_SMASH",
  "the pages in order, the empty Super Rod left out")
local P = byId(pages)
eq(P.GRASS_DAY.title, "Grass Day", "a page's title, in mixed case")
local pidgey = row(P.GRASS_DAY, "PIDGEY")
near(pidgey.share, 0.5, "Pidgey: slots 1 and 3, 30 + 20 %")
eq(pidgey.min, 2, "Pidgey's lowest level")
eq(pidgey.max, 3, "Pidgey's highest level")
near(row(P.GRASS_DAY, "HOPPIP").share, 0.05, "Hoppip: 4 + 1 %")
eq(#P.GRASS_DAY.rows, 4, "four species by day")

-- Night: Rattata in slot 2 is Alolan (a variant row), the others plain.
local alolan = row(P.GRASS_NITE, "RATTATA", "ALOLAN_FORM")
check(alolan ~= nil, "the Alolan Rattata has a row of its own")
near(alolan.share, 0.3, "Alolan Rattata: slot 2, 30 %")
near(row(P.GRASS_NITE, "RATTATA").share, 0.15, "plain Rattata: slots 4 and 5, 10 + 5 %")
near(row(P.GRASS_NITE, "HOOTHOOT").share, 0.55, "Hoothoot: 30 + 20 + 4 + 1 %")

-- The evening: the day's list 153/256, the night's 103/256.
near(row(P.GRASS_EVE, "PIDGEY").share, 0.5 * 153 / 256, "evening Pidgey: half the day's 153/256")
near(row(P.GRASS_EVE, "HOOTHOOT").share, 0.55 * 103 / 256, "evening Hoothoot: the night's 103/256")
near(row(P.GRASS_EVE, "RATTATA").share, (0.05 * 153 + 0.15 * 103) / 256, "evening Rattata: both lists")
local sum = 0
for _, r in ipairs(P.GRASS_EVE.rows) do sum = sum + r.share end
near(sum, 1, "the evening's shares add to 1")

-- Surf: the cosmetic Magikarp is grouped with its species; 0-4 extra levels.
local karp = row(P.SURF, "MAGIKARP")
check(karp ~= nil and row(P.SURF, "MAGIKARP", "MAGIKARP_SKELLY_FORM") == nil, "a cosmetic form is not a row")
near(karp.share, 0.7, "Magikarp on water: 60 + 10 %")
eq(karp.min, 10, "surf's lowest level")
eq(karp.max, 24, "surf's highest level: 20 + 4")

-- The rods: Polished's `<=` (the first row one more), Corsola by day.
near(row(P.OLD_ROD, "MAGIKARP").share, 179 / 256, "Old Rod Magikarp: (178 + 1) / 256")
near(row(P.OLD_ROD, "TENTACOOL").share, 77 / 256, "Old Rod Tentacool: 255 - 178")
check(row(P.GOOD_ROD, "CORSOLA") ~= nil and row(P.GOOD_ROD, "STARYU") == nil, "the species-0 row is Corsola by day")
near(row(P.GOOD_ROD, "CORSOLA").share, 100 / 256, "Corsola: (99 + 1) / 256")
local nite = byId(pagesAt("EVE"))
check(row(nite.GOOD_ROD, "STARYU") ~= nil, "and Staryu in the evening")

-- The rods' and the trees' forms (Encounters.listForms; Rugged Road's
-- Hisuian Qwilfish, the Apricorn trees' Hisuian Voltorb).
local Encounters = require("cart.runtime.Encounters")
local fishForms, treeForms = Encounters.listForms({
  fishGroups = { FISHGROUP_HISUIAN_QWILFISH = {
    good = { { chance = 90, species = "HORSEA", level = 20 },
      { chance = 255, species = "QWILFISH", form = "HISUIAN_FORM", level = 20 } },
  } },
  treeSets = { TREEMON_SET_APRICORNS = { common = { { chance = 90, species = "SPEAROW", level = 10 },
    { chance = 10, species = "VOLTORB", form = "HISUIAN_FORM", level = 10 } }, rare = {} } },
})
eq(fishForms.FISHGROUP_HISUIAN_QWILFISH.QWILFISH, "HISUIAN_FORM", "a rod row's form is kept")
eq(fishForms.FISHGROUP_HISUIAN_QWILFISH.HORSEA, nil, "a plain row has none")
eq(treeForms.TREEMON_SET_APRICORNS.VOLTORB, "HISUIAN_FORM", "a tree row's form is kept")
local savedRecords = Forms.state.records
Forms.state.records = setmetatable({ QWILFISH = { HISUIAN_FORM = { kind = "variant" } },
  VOLTORB = { HISUIAN_FORM = { kind = "variant" } } }, { __index = savedRecords })
Forms.state.fishForms, Forms.state.treeForms = fishForms, treeForms
eq(Forms.fishForm("FISHGROUP_HISUIAN_QWILFISH", "QWILFISH"), "HISUIAN_FORM", "fishForm")
eq(Forms.fishForm("FISHGROUP_SHORE", "QWILFISH"), nil, "another group: none")
eq(Forms.carried("QWILFISH", "QWILFISH", "HISUIAN_FORM"), "HISUIAN_FORM", "the base keeps its form")
eq(Forms.carried("OVERQWIL", "QWILFISH", "HISUIAN_FORM"), nil, "an evolution without that form drops it")
local hq = { id = "FISHGROUP_HISUIAN_QWILFISH", chance = 128, old = {}, super = {},
  good = { { chance = 178, species = "HORSEA", level = 20 }, { chance = 255, species = "QWILFISH", level = 20 } } }
local hqRows = DexNav.rodEntries(hq, "good", "DAY")
eq(hqRows[2].form, "HISUIAN_FORM", "the DexNav's rod row: Hisuian Qwilfish")
eq(hqRows[1].form, nil, "Horsea plain")
local apricorn = DexNav.pages({ tables = tables, mapId = "ROUTE", tod = "DAY",
  encounters = { trees = { ROUTE = "TREEMON_SET_APRICORNS" }, treeSets = { TREEMON_SET_APRICORNS = {
    common = { { chance = 90, species = "SPEAROW", level = 10 }, { chance = 10, species = "VOLTORB", level = 10 } },
    rare = {} } } } })
check(row(byId(apricorn).HEADBUTT, "VOLTORB", "HISUIAN_FORM") ~= nil, "the DexNav's tree row: Hisuian Voltorb")
-- A row WILD SCALING evolved past the slot's form keeps that form for the
-- call's evolution (Hisuian Sneasel -> Sneasler, not Weavile).
local sneasler = { slots = { { species = "SNEASLER", base = "SNEASEL", baseSlotForm = "HISUIAN_FORM",
  baseForm = "HISUIAN_FORM", dropSlot = true, level = 40, weight = 1, top = 40, rare = true } } }
local sroll = DexNav.roll(sneasler, nil, function() return 0 end)
eq(sroll.species, "SNEASEL", "the call rolls the slot's species")
eq(sroll.slotForm, "HISUIAN_FORM", "with the slot's form for the evolution")
eq(sroll.form, nil, "and no form pended on the evolved species")
Forms.state.records = savedRecords
Forms.state.fishForms, Forms.state.treeForms = {}, {}

-- Headbutt: the common list 90 %, the rare 10 %.  Rock Smash: one list.
near(row(P.HEADBUTT, "SPEAROW").share, 0.45, "Spearow: half the common 90 %")
near(row(P.HEADBUTT, "HERACROSS").share, 0.1, "Heracross: the rare 10 %")
near(row(P.ROCK_SMASH, "SHUCKLE").share, 0.1, "Shuckle: 10 % of the rocks")

-- WILD SCALING: reference 40 raises a table topped at 4 by 26 (40 - 10 - 4).
local scaled = byId(pagesAt("DAY", 40))
eq(row(scaled.GRASS_DAY, "PIDGEY").min, 28, "scaled Pidgey's lowest: 2 + 26")
eq(row(scaled.GRASS_DAY, "PIDGEY").max, 29, "scaled Pidgey's highest: 3 + 26")
eq(row(scaled.GRASS_DAY, "HOPPIP").max, 30, "the top slot at the reference minus 10")

-- ------------------------------------------------------------ caught

local save = { pokedex = { caught = { RATTATA = true, PIDGEY = true } }, party = {}, boxes = {} }
check(DexNav.isCaught(save, "RATTATA"), "a plain Rattata is caught by the dex flag")
check(not DexNav.isCaught(save, "RATTATA", "ALOLAN_FORM"), "an Alolan one is not, with only the flag")
DexNav.recordCatch(save, { species = "RATTATA", form = "ALOLAN_FORM" })
check(DexNav.isCaught(save, "RATTATA", "ALOLAN_FORM"), "after catching one, it is")
DexNav.recordCatch(save, { species = "MAGIKARP", form = "MAGIKARP_SKELLY_FORM" })
check(save.gleamingDexForms.MAGIKARP == nil, "a cosmetic form is not recorded")
local save2 = { pokedex = { caught = {} }, party = { { species = "RATTATA", form = "ALOLAN_FORM" } } }
check(DexNav.isCaught(save2, "RATTATA", "ALOLAN_FORM"), "an Alolan Rattata in the party counts")
local save3 = { pokedex = { caught = {} }, boxes = { { mons = { { species = "RATTATA", dvs = { form = "ALOLAN_FORM" } } } } } }
check(DexNav.isCaught(save3, "RATTATA", "ALOLAN_FORM"), "and one in a box")
DexNav.markCaught(pages, save)
check(row(P.GRASS_DAY, "PIDGEY").caught and not row(P.GRASS_DAY, "SENTRET").caught, "the marks on the rows")

-- ------------------------------------------------------------ callable

local foot, footWhy = DexNav.callable({ surfing = false, tod = "NITE", rods = { OLD_ROD = true } })
check(foot.GRASS_NITE and not foot.SURF and not foot.OLD_ROD, "on foot at night: the night's grass only")
eq(footWhy.OLD_ROD, "water", "a rod in the bag away from water: face the water")
eq(footWhy.GOOD_ROD, nil, "a rod not in the bag has no reason (it has no page)")
eq(footWhy.HEADBUTT, "tree", "Headbutt away from a tree: face a tree")
eq(footWhy.ROCK_SMASH, "rock", "Rock Smash away from a rock: face a rock")
eq(DexNav.todKey("DARK"), "NITE", "DARK reads the night's page")
check(DexNav.callable({ tod = "EVE" }).GRASS_EVE, "the evening's own page in the evening")
local surf = DexNav.callable({ surfing = true, tod = "DAY", rods = { OLD_ROD = true, GOOD_ROD = false } })
check(surf.SURF and surf.OLD_ROD and not surf.GOOD_ROD and not surf.GRASS_DAY, "surfing: SURF and the rods in the bag")
local bank = DexNav.callable({ tod = "DAY", facingWater = true, rods = { OLD_ROD = true, SUPER_ROD = true } })
check(bank.OLD_ROD and bank.SUPER_ROD and bank.GRASS_DAY and not bank.SURF,
  "facing water on foot: the rods and the land")
local tree, treeWhy = DexNav.callable({ tod = "DAY", facingTree = true })
check(not tree.HEADBUTT and treeWhy.HEADBUTT == "headbutt", "facing a tree with no one for Headbutt")
check(DexNav.callable({ tod = "DAY", facingTree = true, headbutt = true }).HEADBUTT, "facing a tree with Headbutt")
local rock, rockWhy = DexNav.callable({ tod = "DAY", facingRock = true })
check(not rock.ROCK_SMASH and rockWhy.ROCK_SMASH == "rocksmash", "facing a rock with no one for Rock Smash")
check(DexNav.callable({ tod = "DAY", facingRock = true, rockSmash = true }).ROCK_SMASH, "facing a rock with Rock Smash")
eq(DexNav.refusal(P.GRASS_DAY, row(P.GRASS_DAY, "PIDGEY"), { GRASS_DAY = true }), nil, "a caught row calls too")
eq(DexNav.refusal(P.HEADBUTT, row(P.HEADBUTT, "SPEAROW"), { GRASS_DAY = true }), "page", "no reason: can't call")
eq(DexNav.refusal(P.HEADBUTT, row(P.HEADBUTT, "SPEAROW"), foot, footWhy), "tree", "the reason from callable")
eq(DexNav.refusal(P.GRASS_DAY, row(P.GRASS_DAY, "SENTRET"), { GRASS_DAY = true }), nil, "an uncaught row calls")
-- The tree in front rolls the list its place gives.
local onTree = { HEADBUTT = true }
eq(DexNav.refusal(P.HEADBUTT, row(P.HEADBUTT, "SPEAROW"), onTree, {}, { tree = { list = "common" } }), nil,
  "Spearow on a common tree")
eq(DexNav.refusal(P.HEADBUTT, row(P.HEADBUTT, "HERACROSS"), onTree, {}, { tree = { list = "common" } }), "nottree",
  "Heracross is not on a common tree")
eq(DexNav.refusal(P.HEADBUTT, row(P.HEADBUTT, "HERACROSS"), onTree, {}, { tree = { list = "rare" } }), nil,
  "but is on a rare one")

-- ------------------------------------------------------------ the place

eq(DexNav.landLabel({ environment = "ROUTE" }, "ROUTE_29"), "Grass", "a route: Grass")
eq(DexNav.landLabel({ environment = "TOWN" }, "VIOLET_CITY"), "Grass", "a town: Grass")
eq(DexNav.landLabel({ environment = "CAVE" }, "UNION_CAVE_1F"), "Cave", "a cave: Cave")
eq(DexNav.landLabel({ environment = "DUNGEON" }, "SPROUT_TOWER_2F"), "Floor", "a tower: Floor")
eq(DexNav.landLabel({ environment = "CAVE" }, "ILEX_FOREST"), "Grass", "Ilex Forest is CAVE with grass")
eq(DexNav.landLabel({ environment = "CAVE", id = "MURKY_SWAMP" }), "Grass", "and Murky Swamp (its id from the def)")
eq(DexNav.landLabel(nil, "X"), "Grass", "no def: Grass")
local cave = DexNav.pages({ tables = tables, encounters = tables, mapId = "ROUTE", fishGroup = fishGroup, tod = "DAY",
  land = "Cave" })
eq(cave[1].title, "Cave Morn", "a land page's title carries the place")
eq(byId(cave).SURF.title, "Surf", "the others keep theirs")

-- ------------------------------------------------------------ WILD SCALING's evolutions

local pokemon = {
  RATTATA = { evolutions = { { method = "EVOLVE_LEVEL", level = 20, into = "RATICATE" } } },
  HOPPIP = { evolutions = { { method = "EVOLVE_LEVEL", level = 18, into = "SKIPLOOM" } } },
  SKIPLOOM = { evolutions = { { method = "EVOLVE_LEVEL", level = 27, into = "JUMPLUFF" } } },
  MAGIKARP = { evolutions = { { method = "EVOLVE_LEVEL", level = 22, into = "GYARADOS" } } },
  PIDGEY = { evolutions = { { method = "EVOLVE_LEVEL", level = 18, into = "PIDGEOTTO" } } },
  HERACROSS = {}, SPEAROW = { evolutions = { { method = "EVOLVE_LEVEL", level = 20, into = "FEAROW" } } },
  SHUCKLE = {}, KRABBY = { evolutions = { { method = "EVOLVE_LEVEL", level = 28, into = "KINGLER" } } },
}
local function evolvedAt(tod, reference)
  return byId(DexNav.pages({ tables = tables, encounters = tables, mapId = "ROUTE", fishGroup = fishGroup, tod = tod,
    reference = reference, pokemon = pokemon }))
end
-- Reference 40: the day's grass (top 4) goes up 26.  Pidgey (slots 1, 3)
-- is common: at 28-29 it passes 18 + 10 (Scaling.COMMON_EVOLVE_DELAY),
-- Pidgeotto; at reference 30 (18-19) it stays.  Rattata (slot 5, 2 -> 28) crosses 20; Hoppip
-- (slots 6 and 7, 3 -> 29 and 4 -> 30) crosses 18 and 27: Jumpluff.
local E = evolvedAt("DAY", 40)
check(row(E.GRASS_DAY, "PIDGEY") == nil and row(E.GRASS_DAY, "PIDGEOTTO") ~= nil,
  "a common slot 10 past its level evolves")
local E30 = evolvedAt("DAY", 30)
check(row(E30.GRASS_DAY, "PIDGEY") ~= nil and row(E30.GRASS_DAY, "PIDGEOTTO") == nil,
  "a common slot just past its level stays")
local raticate = row(E.GRASS_DAY, "RATICATE")
check(raticate ~= nil and row(E.GRASS_DAY, "RATTATA") == nil, "the rare Rattata shows as Raticate")
eq(raticate and raticate.evolvedFrom, "RATTATA", "the row knows what it evolved from")
near(raticate.share, 0.05, "Raticate keeps the slot's 5 %")
eq(raticate.min, 28, "at the scaled level")
check(row(E.GRASS_DAY, "JUMPLUFF") ~= nil, "Hoppip at 29-30 goes the whole chain")
-- The night: the Alolan Rattata (slot 2, common) stays; the plain ones
-- (slots 4 and 5, rare) evolve; plain Raticate has no Alolan form record,
-- and the rare slots carry none, so nothing is dropped.
local EN = evolvedAt("NITE", 40)
check(row(EN.GRASS_NITE, "RATTATA", "ALOLAN_FORM") ~= nil, "a common slot of the same species is not evolved")
check(row(EN.GRASS_NITE, "RATTATA") == nil and row(EN.GRASS_NITE, "RATICATE") ~= nil, "the rare ones are Raticate")
near(row(EN.GRASS_NITE, "RATICATE").share, 0.15, "slots 4 and 5: 10 + 5 %")
-- No reference: nothing evolves.
check(row(evolvedAt("DAY", nil).GRASS_DAY, "RATICATE") == nil, "without WILD SCALING, no evolution")
-- Surf: reference 34 raises the water (top 20) by 4.  The rare Magikarp
-- (slot 3, 20 + 0-4) reaches 24 from 20, 21, 22 and 23: Gyarados (the
-- catch-up rule); from 24 there is no raise left, so +4 stays a Magikarp.
local ES = evolvedAt("DAY", 34)
local shares = DexNav.surfShares()
local gyarados = row(ES.SURF, "GYARADOS")
check(gyarados ~= nil, "the surf's rare Magikarp shows as Gyarados")
near(gyarados.share, 0.1 * (shares[0] + shares[1] + shares[2] + shares[3]) / 256, "Gyarados: the boosts that evolve")
near(row(ES.SURF, "MAGIKARP").share, 0.6 + 0.1 * shares[4] / 256, "Magikarp: slot 1 and the +4 of slot 3")
eq(gyarados.min, 24, "Gyarados at 24")
-- Headbutt and Rock Smash: the last entry of a list is rare.
local EH = evolvedAt("DAY", 50)
-- The other entries are common: 10 levels late.  At 50 Spearow (38) and
-- Krabby (40) pass 20 + 10 and 28 + 10; at 35 (23 and 25) they stay.
check(row(EH.HEADBUTT, "SPEAROW") == nil and row(EH.HEADBUTT, "FEAROW") ~= nil, "Spearow (common) at 38: Fearow")
check(row(EH.ROCK_SMASH, "KRABBY") == nil and row(EH.ROCK_SMASH, "KINGLER") ~= nil, "Krabby (common) at 40: Kingler")
local EH35 = evolvedAt("DAY", 35)
check(row(EH35.HEADBUTT, "SPEAROW") ~= nil, "Spearow (common) at 23 stays")
check(row(EH35.ROCK_SMASH, "KRABBY") ~= nil and row(EH35.ROCK_SMASH, "KINGLER") == nil, "Krabby (common) at 25 stays")

-- ------------------------------------------------------------ the roll

local function seq(values)
  local i = 0
  return function(n)
    i = i + 1
    local v = values[i] or 0
    return math.min(v, n - 1)
  end
end
-- Pidgey's slots: level 2 (30) and level 3 (20); a value past 0.6 of the
-- total picks the second.
local r = DexNav.roll(row(P.GRASS_DAY, "PIDGEY"), nil, seq({ 700000 }))
eq(r.species, "PIDGEY", "the roll's species")
eq(r.level, 3, "the second slot's level")
eq(DexNav.roll(row(P.GRASS_DAY, "PIDGEY"), nil, seq({ 100000 })).level, 2, "the first slot's level")
local a = DexNav.roll(alolan, nil, seq({ 0 }))
eq(a.form, "ALOLAN_FORM", "the variant's form rides the roll")
eq(a.terrain, "grass", "and its terrain")
-- Surf: Magikarp at 10 with the boost byte 200 (below 216: +2).
eq(DexNav.surfBoost(88), 0, "boost below 89: +0")
eq(DexNav.surfBoost(89), 1, "89: +1")
eq(DexNav.surfBoost(216), 3, "216: +3")
eq(DexNav.surfBoost(255), 4, "255: +4")
local k = DexNav.roll(karp, nil, seq({ 0, 200 }))
eq(k.level, 12, "surf Magikarp 10 + 2")
eq(k.form, "MAGIKARP_SKELLY_FORM", "the slot's cosmetic form rides the roll")
eq(DexNav.roll(row(P.GRASS_DAY, "HOPPIP"), 40, seq({ 999999 })).level, 30, "WILD SCALING on the call")
shares = DexNav.surfShares()
eq(shares[0] + shares[1] + shares[2] + shares[3] + shares[4], 256, "the boost's shares add to 256")

-- An evolved row's roll: the slot's own species, the level before and
-- after the raise; the call evolves it.
local rr = DexNav.roll(raticate, 40, seq({ 0 }))
eq(rr.species, "RATTATA", "the evolved row rolls the slot's species")
eq(rr.evolved, "RATICATE", "and knows what it shows")
eq(rr.from, 2, "the level before the raise")
eq(rr.level, 28, "after it")
check(rr.rare, "a rare slot")
local gk = DexNav.roll(gyarados, 34, seq({ 0 }))
eq(gk.from, 20, "a split surf entry keeps its own boost (+0)")
eq(gk.evolved, "GYARADOS", "and its species")

-- The call (a fake world): the row's species comes out, evolved by the
-- scaling's own state.wildEvolve.
local Scaling = require("cart.runtime.battle.Scaling")
local scalingState = Scaling.state
Scaling.state = { wildEvolve = function(enc, from, mapId, form)
  local after = Scaling.wildEvolve(pokemon, enc.species, from, enc.level, mapId, form)
  if after ~= enc.species then enc.cartScaledFrom, enc.species = enc.species, after end
  return true
end }
package.loaded["src.battle.gen2.Mon"] = {
  new = function(_, species, level) return { species = species, level = level } end,
}
local started
local fakeWorld = { map = { id = "ROUTE" }, startBattle = function(_, opts) started = opts.wild end }
local fakeGame = { world = fakeWorld, save = { party = { { species = "X", hp = 10 } }, inventory = {} } }
-- Without the Nav Antenna (InfoUnlocks.lua) the call is refused.
local refused, whyNot = DexNav.call(fakeGame, { reference = 40, mapId = "ROUTE" }, raticate)
check(not refused and whyNot == "antenna", "no Nav Antenna: no call")
fakeGame.save.inventory.NAV_ANTENNA = 1
DexNav.random = function() return 0 end
check(DexNav.call(fakeGame, { reference = 40, mapId = "ROUTE" }, raticate), "the call starts")
eq(started and started.species, "RATICATE", "the call gives the row's evolved species")
eq(started and started.level, 28, "at the scaled level")
check(fakeGame.save.pokedex.seen.RATICATE, "and the Pokedex has seen it")
local fainted = { world = fakeWorld, save = { party = { { species = "X", hp = 0 } }, inventory = { NAV_ANTENNA = 1 } } }
check(not DexNav.call(fainted, {}, raticate), "no one can fight: no call")

-- Headbutt: the tree's two rolls pinned on the row, the engine's own
-- Headbutt queued.
local heracross = row(P.HEADBUTT, "HERACROSS")
fakeWorld.partyMoveUser = function(_, move) if move == "HEADBUTT" then return { species = "X" } end end
local _, why = DexNav.call(fakeGame, { tree = { x = 4, y = 6, list = "common" } }, heracross)
check(why == "nottree", "Heracross from a common tree: not on this tree")
local closed = false
check(DexNav.call(fakeGame, { tree = { x = 4, y = 6, list = "rare" } }, heracross, function() closed = true end),
  "Heracross from a rare tree")
check(closed, "the menus close first")
local q = fakeWorld.queuedFieldMove
check(q and q.action == "headbutt" and q.facingX == 4 and q.facingY == 6, "the Headbutt on that tree is queued")
eq(fakeWorld.treemonRandom(10), 0, "the tree's gate pinned open")
local hv = fakeWorld.treemonRandom(100)
check(hv >= 0 and hv < 100, "the pick inside Heracross's span (" .. hv .. ")")
eq(fakeWorld.treemonRandom, nil, "then the tree's random is the engine's again")
local aipom = row(P.HEADBUTT, "AIPOM")
DexNav.random = function(n) return n - 1 end
DexNav.call(fakeGame, { tree = { x = 1, y = 1, list = "common" } }, aipom)
fakeWorld.treemonRandom(10)
local av = fakeWorld.treemonRandom(100)
check(av >= 50 and av < 100, "Aipom's span is 50-99 of the common list (" .. av .. ")")
fakeWorld.partyMoveUser = function() return nil end
_, why = DexNav.call(fakeGame, { tree = { x = 1, y = 1, list = "common" } }, aipom)
eq(why, "headbutt", "no one for Headbutt")

-- Rock Smash: RockSmashFromMenuScript, the rock's 40 % and pick pinned.
local shuckle = row(P.ROCK_SMASH, "SHUCKLE")
fakeWorld.partyMoveUser = function(_, move)
  if move == "ROCK_SMASH" then return { species = "X", nickname = "ROCKY" } end
end
fakeWorld.stdScripts = { scripts = { SmashRockScript = { key = "S" } } }
fakeWorld.vm = { scripts = { S = { { op = "farsjump", script = "A" } }, A = { { op = "iftrue", script = "Y" } } } }
_, why = DexNav.call(fakeGame, {}, shuckle)
eq(why, "rock", "no rock in front")
check(DexNav.call(fakeGame, { rock = { lastTalked = 3 } }, shuckle), "Shuckle from the rock in front")
check(fakeWorld.queuedScript and fakeWorld.queuedScript[#fakeWorld.queuedScript].script == "Y",
  "the smash's script is queued")
eq(fakeWorld.vm.lastTalked, 3, "on that rock")
eq(fakeWorld.rockmonRandom(10), 0, "the rock's 40 % pinned")
local sv = fakeWorld.rockmonRandom(100)
check(sv >= 90 and sv < 100, "the pick in Shuckle's span, 90-99 (" .. sv .. ")")
eq(fakeGame.stringBuffer, "ROCKY", "the user's nickname for the line")

-- ------------------------------------------------------------ base forms
-- docs/dev/base-forms-plan.md: SELECT on an evolved row's card calls the
-- slot's own species at the scaled level, not evolved.
eq(DexNav.baseOf(raticate, pokemon), "RATTATA", "an evolved row offers its base")
eq(DexNav.baseOf(row(E.GRASS_DAY, "PIDGEY"), pokemon), nil, "an untouched row offers none")
eq(DexNav.baseOf(row(E.GRASS_DAY, "JUMPLUFF"), pokemon), "HOPPIP", "a two-step evolution names the first stage")
fakeWorld.partyMoveUser = nil
started = nil
check(DexNav.call(fakeGame, { reference = 40, mapId = "ROUTE" }, raticate, nil, { base = true, pokemon = pokemon }),
  "the base call starts")
eq(started and started.species, "RATTATA", "the base call gives the slot's species")
eq(started and started.level, 28, "at the scaled level")
check(fakeGame.save.pokedex.seen.RATTATA, "and the Pokedex has seen it")
local _, whyBase = DexNav.call(fakeGame, { reference = 40 }, row(E.GRASS_DAY, "PIDGEY"), nil,
  { base = true, pokemon = pokemon })
eq(whyBase, "nothing", "no base call on an untouched row")
_, whyBase = DexNav.call(fainted, { reference = 40 }, raticate, nil, { base = true, pokemon = pokemon })
eq(whyBase, "party", "the base call's refusals are the call's")
-- A row with entries the scaling did not evolve and two bases: the base
-- call rolls only the evolved entries, and the lowest stage of them.
local mixed = { species = "PIDGEOT", slots = {
  { species = "PIDGEOT", level = 40, weight = 0.5 },
  { species = "PIDGEOT", base = "PIDGEOTTO", level = 5, weight = 0.3, rare = true },
  { species = "PIDGEOT", base = "PIDGEY", level = 10, weight = 0.2, rare = true },
} }
pokemon.PIDGEOTTO = { evolutions = { { method = "EVOLVE_LEVEL", level = 36, into = "PIDGEOT" } } }
eq(DexNav.baseOf(mixed, pokemon), "PIDGEY", "two bases: the lowest stage, whatever the slot levels")
eq(DexNav.baseOf(mixed, nil), "PIDGEOTTO", "without the species table: the lowest slot level")
for _, value in ipairs({ 0, 999999 }) do
  local br = DexNav.roll(mixed, nil, seq({ value }), (DexNav.baseFilter(mixed, pokemon)), true)
  eq(br and br.species, "PIDGEY", "the base roll keeps to the base's entries (" .. value .. ")")
  eq(br and br.level, 10, "and their level")
end
-- The slot's variant form: dropped by an evolution with no such form, kept
-- by the base call.
local formRows = DexNav.group(DexNav.evolveEntries({ { species = "RATTATA", form = "ALOLAN_FORM",
  slotForm = "ALOLAN_FORM", level = 2, top = 4, rare = true, weight = 0.05, terrain = "grass", slot = 5 } },
  40, pokemon, "ROUTE"), { reference = 40 })
local alolanRow = formRows[1]
eq(alolanRow.species, "RATICATE", "the Alolan slot evolves")
eq(alolanRow.form, nil, "into a Raticate without the form")
local fr = DexNav.roll(alolanRow, 40, seq({ 0 }), (DexNav.baseFilter(alolanRow, pokemon)), true)
eq(fr.species, "RATTATA", "the base roll: Rattata")
eq(fr.form, "ALOLAN_FORM", "with the slot's form")
eq(fr.slot, 5, "and its slot, for the form hook")
eq(DexNav.roll(alolanRow, 40, seq({ 0 })).slot, nil, "the ordinary roll drops the slot, as before")
-- Headbutt and Rock Smash: the same pinned rolls on the base's span, and
-- the scaling asked to leave the next rare roll as it is.
pokemon.AIPOM = { evolutions = { { method = "EVOLVE_LEVEL", level = 30, into = "AMBIPOM" } } }
pokemon.SHUCKLE = { evolutions = { { method = "EVOLVE_LEVEL", level = 30, into = "SHUCKLE_X" } } }
local EB = evolvedAt("DAY", 50)
local ambipom = row(EB.HEADBUTT, "AMBIPOM")
check(ambipom ~= nil and ambipom.evolvedFrom == "AIPOM", "Aipom (last of the common list) shows as Ambipom")
fakeWorld.partyMoveUser = function(_, move) return { species = "X", nickname = "ROCKY", move = move } end
_, whyBase = DexNav.call(fakeGame, { tree = { x = 1, y = 1, list = "rare" } }, ambipom, nil,
  { base = true, pokemon = pokemon })
eq(whyBase, "nottree", "the base from the other list: not on this tree")
check(DexNav.call(fakeGame, { tree = { x = 1, y = 1, list = "common" } }, ambipom, nil,
  { base = true, pokemon = pokemon }), "Aipom's base call from a common tree")
eq(Scaling.state.keepBase, true, "the scaling keeps the next rare roll as it is")
fakeWorld.treemonRandom(10)
local bv = fakeWorld.treemonRandom(100)
check(bv >= 50 and bv < 100, "the pick inside Aipom's span (" .. bv .. ")")
check(DexNav.call(fakeGame, { tree = { x = 1, y = 1, list = "common" } }, ambipom),
  "the ordinary call of the same row")
eq(Scaling.state.keepBase, nil, "clears the ask")
fakeWorld.treemonRandom(10)
fakeWorld.treemonRandom(100)
local shuckleX = row(EB.ROCK_SMASH, "SHUCKLE_X")
check(shuckleX ~= nil, "the rock's last entry evolves")
check(DexNav.call(fakeGame, { rock = { lastTalked = 3 } }, shuckleX, nil, { base = true, pokemon = pokemon }),
  "the rock's base call")
eq(Scaling.state.keepBase, true, "the rock's base call asks the same")
fakeWorld.rockmonRandom(10)
sv = fakeWorld.rockmonRandom(100)
check(sv >= 90 and sv < 100, "the pick in Shuckle's span, 90-99 (" .. sv .. ")")
Scaling.state.keepBase = nil
pokemon.AIPOM, pokemon.SHUCKLE, pokemon.PIDGEOTTO = nil, nil, nil
Scaling.state = scalingState
DexNav.random = function(n) return math.random(0, n - 1) end
package.loaded["src.battle.gen2.Mon"] = nil

-- SELECT: callable pages with an uncaught row, alike; then by share.
local selPages = pagesAt("DAY")
DexNav.markCaught(selPages, { pokedex = { caught = { PIDGEY = true, SENTRET = true, RATTATA = true } } })
local page, pick = DexNav.pickRandom(selPages, { GRASS_DAY = true }, seq({ 0, 0 }))
eq(page.id, "GRASS_DAY", "SELECT's page")
eq(pick.species, "HOPPIP", "the one uncaught row by day")
local counts = {}
local sp = byId(selPages)
local callableBoth = { GRASS_DAY = true, SURF = true }
for v = 0, 1 do
  local pg = DexNav.pickRandom(selPages, callableBoth, seq({ v, 0 }))
  counts[pg.id] = (counts[pg.id] or 0) + 1
end
check(counts.GRASS_DAY == 1 and counts.SURF == 1, "each callable page alike")
local _, low = DexNav.pickRandom({ sp.SURF }, { SURF = true }, seq({ 0, 999999 }))
eq(low.species, "TENTACOOL", "within a page by share (the end of the range)")
local all = pagesAt("DAY")
DexNav.markCaught(all, { pokedex = { caught = { PIDGEY = true, SENTRET = true, RATTATA = true, HOPPIP = true } } })
check(DexNav.pickRandom(all, { GRASS_DAY = true }) == nil, "nothing to call when everything is caught")

-- ------------------------------------------------------------ the row

local captured = {}
local mod = {
  events = { on = function(_, name, fn) captured[name] = fn end },
  hooks = { wrap = function(_, name, fn, _prio) captured[name] = fn end },
}
DexNav.apply(mod)
local function items() return { { value = "pokedex" }, { value = "pokemon" }, { value = "pack" } } end
local game = { save = { engineFlags = { [11] = true }, party = {} }, world = { map = { id = "ROUTE" } } }
local out = captured["ui.start_menu.items"](function(_, list) return list end, game, items())
eq(out[1].value, "pokedex", "the Pokedex first")
eq(out[2].value, "pokemon", "the party second")
eq(out[3].label, "DexNav", "DEXNAV third, under the party")
check(out[3].value == nil and type(out[3].onSelect) == "function", "a mod row: onSelect and no value")
eq(out[3].desc[1], "Search the", "its description")
eq(DexNav.rowAt({ { value = "pokedex" }, { value = "pack" } }), 2, "no party: under the Pokedex")
eq(DexNav.rowAt({ { value = "pack" } }), 2, "neither: at the end")
local noDex = { save = { engineFlags = {}, party = {} }, world = { map = {} } }
eq(#captured["ui.start_menu.items"](function(_, list) return list end, noDex, items()), 3,
  "no DEXNAV without the Pokedex")
local BugContest = require("src.core.gen2.BugContest")
local isActive = BugContest.isActive
BugContest.isActive = function() return true end
eq(#captured["ui.start_menu.items"](function(_, list) return list end, game, items()), 3, "no DEXNAV in the contest")
BugContest.isActive = isActive
local caughtSave = { pokedex = { caught = {} } }
captured["pokemon.caught"]({ game = { save = caughtSave }, mon = { species = "RATTATA", form = "ALOLAN_FORM" } })
check(caughtSave.gleamingDexForms.RATTATA.ALOLAN_FORM, "pokemon.caught records the variant")

-- ------------------------------------------------------------ wild rolls

local function vanilla(_, ctx) return { species = "X", level = 10, daytime = ctx.daytime } end
WildRolls.random = function() return 152 end
eq(WildRolls.outer(vanilla, {}, { kind = "wild", terrain = "grass", daytime = "EVE" }).daytime, "DAY",
  "the evening's step below 153 reads the day's list")
WildRolls.random = function() return 153 end
eq(WildRolls.outer(vanilla, {}, { kind = "sweet_scent", terrain = "grass", daytime = "EVE" }).daytime, "NITE",
  "153 and up the night's")
eq(WildRolls.outer(vanilla, {}, { kind = "contest", terrain = "grass", daytime = "EVE" }).daytime, "EVE",
  "the contest untouched")
eq(WildRolls.outer(vanilla, {}, { kind = "wild", terrain = "grass", daytime = "DAY" }).daytime, "DAY",
  "the day untouched")
WildRolls.random = function() return 230 end
eq(WildRolls.inner(vanilla, {}, { kind = "wild", terrain = "water" }).level, 13, "surf: 230 gives +3")
eq(WildRolls.inner(vanilla, {}, { kind = "wild", terrain = "grass" }).level, 10, "grass: no boost")
eq(WildRolls.inner(vanilla, {}, { kind = "dexnav", terrain = "water" }).level, 10, "the DexNav's own call: none")
local Enc = { grassRate = function(_, _, tod) return ({ DAY = 10, NITE = 4 })[tod] end }
WildRolls.patchRate(Enc)
eq(Enc.grassRate({}, "ROUTE", "EVE"), 4, "the evening's rate is the night's")
eq(Enc.grassRate({}, "ROUTE", "DAY"), 10, "the day's unchanged")

-- ------------------------------------------------------------ the area

eq(DexNav.nextTod("MORN"), "DAY", "SELECT: Morn to Day")
eq(DexNav.nextTod("NITE"), "MORN", "Nite wraps to Morn")
eq(DexNav.placeName("UNION CAVE"), "Union Cave", "a name in capitals goes to mixed case")
eq(DexNav.placeName("ROUTE 29"), "Route 29", "with its number")
eq(DexNav.placeName("UNION CAVE\n1F"), "Union Cave 1F", "a word with a digit stays, the newline a space")
eq(DexNav.placeName("Ilex Forest"), "Ilex Forest", "a mixed-case name stays")
for _, id in ipairs(DexNavIcons.ORDER) do
  check(DexNavIcons.valid(DexNavIcons.WAYS[id].rows), "the " .. id .. " tile is 10x10")
end
eq(DexNavIcons.forPage("GRASS_DAY", "Cave"), "cave", "the land's tile by the place")
eq(DexNavIcons.forPage("GOOD_ROD", "Cave"), "rod", "a rod's")
eq(DexNavIcons.forPage("HEADBUTT"), "tree", "Headbutt's")

local areaPages = pagesAt("DAY")
local ways = DexNav.areaWays(areaPages, "NITE", "Grass")
local wayIds = {}
for _, w in ipairs(ways) do wayIds[#wayIds + 1] = w.page.id .. ":" .. w.tile end
eq(table.concat(wayIds, ","),
  "GRASS_NITE:grass,SURF:surf,OLD_ROD:rod,GOOD_ROD:rod,HEADBUTT:tree,ROCK_SMASH:rock",
  "the ways: the land of the hour shown, then the others")
-- A way of nine species goes on to a second line.
local big = { page = { id = "HEADBUTT", rows = {} }, tile = "tree" }
for i = 1, 9 do big.page.rows[i] = { species = "S" .. i } end
local lines = DexNav.areaLines({ ways[1], big })
eq(#lines, 3, "nine species: two lines for the way")
check(lines[2].first and not lines[3].first, "the tile on the way's first line only")
eq(#lines[2].rows, 7, "seven on the first")
eq(lines[3].rows[1].species, "S8", "the rest on the second")

-- The count: every page of every hour, a species once.
local countSave = { pokedex = { caught = { PIDGEY = true, HOOTHOOT = true } } }
local caughtN, totalN = DexNav.completion({ pagesAt("DAY"), pagesAt("NITE") }, countSave)
-- Pidgey, Sentret, Rattata, Hoppip, Hoothoot, Alolan Rattata; Magikarp,
-- Tentacool; Corsola, Staryu; Spearow, Aipom, Heracross; Krabby, Shuckle.
eq(totalN, 15, "the count's total over both hours")
eq(caughtN, 2, "and the caught")
-- The area's key (docs/dev/dexnav-complete-plan.md): every species once,
-- sorted, a variant form on its own.
local _, _, areaKey = DexNav.completion({ pagesAt("DAY"), pagesAt("NITE") }, countSave)
check(areaKey:find("RATTATA|ALOLAN_FORM", 1, true) and areaKey:find("RATTATA|,", 1, true), "the key: both Rattata")
local _, _, againKey = DexNav.completion({ pagesAt("NITE"), pagesAt("DAY") }, {})
eq(againKey, areaKey, "the key does not depend on the order or the catches")
-- The box after the catch: due once, not for a species of elsewhere, again
-- when the area grows.
local newsSave = {}
check(not DexNav.completeNews(newsSave, "R29", 9, 10, "A|,B|", "A|"), "not complete: no box")
check(not DexNav.completeNews(newsSave, "R29", 2, 2, "A|,B|", "C|"), "a catch not of the area: no box")
check(not DexNav.completeNews(newsSave, "R29", 2, 2, "A|,B|", "A"), "the key must match whole")
check(DexNav.completeNews(newsSave, "R29", 2, 2, "A|,B|", "B|"), "the last species caught: the box")
DexNav.markComplete(newsSave, "R29", "A|,B|")
check(not DexNav.completeNews(newsSave, "R29", 2, 2, "A|,B|", "A|"), "once per area")
check(DexNav.completeNews(newsSave, "R30", 2, 2, "A|,B|", "A|"), "each map on its own")
check(DexNav.completeNews(newsSave, "R29", 3, 3, "A|,B|,C|", "C|"), "the area grew: the box again")
check(not DexNav.completeNews(newsSave, "R29", 0, 0, "", "A|"), "an empty map: no box")
eq(DexNav.speciesKey("VULPIX", "ALOLAN_FORM"), "VULPIX|ALOLAN_FORM", "a form's key")
eq(DexNav.speciesKey("PIDGEY"), "PIDGEY|", "a plain key")
check(DexNav.isSeen({ pokedex = { seen = { PIDGEY = true } } }, "PIDGEY"), "seen")
check(not DexNav.isSeen({ pokedex = { seen = {} } }, "PIDGEY"), "not seen")

eq(DexNavView.count(6, 12), "6/12", "the count's text")
check(select(2, DexNavView.count(12, 12)), "complete")
eq(DexNavView.count(0, 0), nil, "no count on an empty map")
eq(DexNavView.barFill(0.004, 60), 1, "a small share still shows a pixel")
eq(DexNavView.barFill(0.5, 60), 30, "half the bar")
eq(DexNavView.cellX(7) + DexNavView.CELL, 159, "the seventh cell ends at the screen's edge")
eq(DexNavView.lineY(4) + DexNavView.LINE_H, DexNavView.FOOT_Y, "four lines end at the footer")

-- The menu's keys on a fake game.
local byTod = {}
for _, tod in ipairs(DexNav.TODS) do
  byTod[tod] = DexNav.markCaught(pagesAt(tod), { pokedex = { caught = { PIDGEY = true } } })
end
local menuSave = { pokedex = { caught = { PIDGEY = true }, seen = { PIDGEY = true, SENTRET = true } },
  inventory = { NAV_ANTENNA = 1, NAV_BOOSTER = 1 } }
local menuGame = { save = menuSave }
local info = { pages = byTod.DAY, byTod = byTod, now = "DAY", callable = { GRASS_DAY = true }, why = {},
  start = "GRASS_DAY", land = "Grass", place = "Route 29", caught = 1, total = 15, mapId = "ROUTE" }
local menu = DexNavMenu.new({}, menuGame, { info = info, names = { PIDGEY = "Pidgey", SENTRET = "Sentret" } })
eq(menu:currentPage().id, "GRASS_DAY", "it opens on the land line of the hour")
eq(menu:currentRow().species, "PIDGEY", "on its first species")
check(not menu:press("left"), "left at the line's start stays")
menu:press("right")
eq(menu:currentRow().species, "SENTRET", "right: the next species")
for _ = 1, 10 do menu:press("right") end
eq(menu.col, #menu.lines[1].rows, "right stops at the line's end")
menu:press("down")
eq(menu:currentPage().id, "SURF", "down: the next line")
eq(menu.col, #menu.lines[2].rows, "keeping the column, or the line's last")
for _ = 1, 10 do menu:press("down") end
eq(menu:currentPage().id, "ROCK_SMASH", "down stops at the last line")
eq(menu.top, #menu.lines - DexNavMenu.LINES, "the view scrolled to keep it")
check(menu:view().up and not menu:view().down, "the arrows: more above")
for _ = 1, 10 do menu:press("up") end
eq(menu.line, 1, "up to the first line")
eq(menu.top, 0, "and the view back")
-- The view: names, unseen, caught, evolved.
local v = menu:view()
eq(v.place, "Route 29", "the bar's place")
eq(v.tod, "Day", "the hour shown")
check(v.now, "which is now")
check(v.lines[1].tile == "grass" and v.lines[1].cells[1].caught, "Pidgey's cell: caught")
check(v.lines[1].cells[2].seen and not v.lines[1].cells[2].caught, "Sentret's: seen, not caught")
check(not v.lines[1].cells[3].seen, "Rattata's: never seen")
menu.col = 3
v = menu:view()
eq(v.footer.name, DexNavMenu.UNSEEN, "a never-seen species is ?????")
eq(v.footer.levels, "Lv 2", "its levels still show")
eq(v.footer.percent, "5%", "and its share")
eq(v.footer.keys, DexNavMenu.KEYS, "the keys")
menu.col = 1
eq(menu:view().footer.name, "Pidgey", "a seen one by name")
-- SELECT: the hour shown, look only.
menu:nextTod()
eq(menu.tod, "EVE", "SELECT: the evening")
eq(menu:currentPage().id, "GRASS_EVE", "the land line is the evening's")
check(not menu:view().now, "the pill says it is not now")
eq(menu:refusal(menu:currentPage(), menu:currentRow()), "hour", "another hour is look only")
menu:pickRandom()
eq(menu.message, DexNavMenu.REFUSALS.hour, "START there too")
eq(menu:view().footer.state, DexNavMenu.REFUSALS.hour, "the reason on the footer's state line")
eq(menu:view().footer.stateKind, "refusal", "as a refusal")
menu:nextTod(); menu:nextTod(); menu:nextTod()
eq(menu.tod, "DAY", "the ring back to now")
eq(menu:refusal(menu:currentPage(), menu:currentRow()), nil, "the hour of now calls")
-- A page that cannot be called: its reason.
menu:select("HEADBUTT")
eq(menu:refusal(menu:currentPage(), menu:currentRow()), "page", "Headbutt, no reason given: can't call")
info.why.HEADBUTT = "tree"
eq(menu:refusal(menu:currentPage(), menu:currentRow()), "tree", "or the reason: face a tree")
-- The state line: outbreak over chain over evolved.
local evolvedInfo = { pages = { { id = "GRASS_DAY", rows = {
  { species = "RATICATE", evolvedFrom = "RATTATA", min = 28, max = 28, share = 1, slots = {} } } } },
  callable = {}, start = "GRASS_DAY", mapId = "ROUTE" }
local evoMenu = DexNavMenu.new({}, { save = { pokedex = { seen = { RATICATE = true } } } }, { info = evolvedInfo,
  names = { RATICATE = "Raticate" } })
local ev = evoMenu:view()
check(ev.footer.evolved and ev.footer.stateKind == "evolved", "an evolved row: the mark and its line")
eq(ev.footer.state, "Evolved by Wild Scaling", "the line")
check(ev.lines[1].cells[1].evolved, "the cell's mark")
local chainSave = { pokedex = { seen = { RATICATE = true } }, inventory = { NAV_BOOSTER = 1 } }
local Chain = require("cart.runtime.DexNavChain")
Chain.set(chainSave, { species = "RATICATE", count = 7, map = "ROUTE" })
local chainMenu = DexNavMenu.new({}, { save = chainSave }, { info = evolvedInfo, names = { RATICATE = "Raticate" } })
eq(chainMenu:view().footer.state, "Chain ×7", "the chain over the evolution")
-- The complete area's line, after the species' own states.
local fullInfo = { pages = byTod.DAY, byTod = byTod, now = "DAY", callable = { GRASS_DAY = true }, why = {},
  start = "GRASS_DAY", land = "Grass", place = "Route 29", caught = 15, total = 15, mapId = "ROUTE" }
local fullMenu = DexNavMenu.new({}, menuGame, { info = fullInfo, names = { PIDGEY = "Pidgey" } })
check(fullMenu:complete(), "the area is complete")
eq(fullMenu:view().footer.state, DexNavMenu.COMPLETE, "the complete line on the footer")
eq(fullMenu:view().footer.stateKind, "complete", "in its colour")
check(DexNavView.STATE_COLOURS.complete ~= nil, "the colour exists")
check(not menu:complete(), "1/15 is not complete")

check(chainMenu:view().lines[1].cells[1].chained, "the cell's star")
chainMenu.card = true
check(chainMenu:view().chain ~= nil, "the card's chain row")
chainSave.inventory.NAV_BOOSTER = nil
check(not chainMenu:view().chain, "no Nav Booster: no chain row on the card")
chainMenu.card = false
check(not chainMenu:view().lines[1].cells[1].chained, "no Nav Booster: no star")
chainSave.inventory.NAV_BOOSTER = 1
-- An empty map.
local emptyMenu = DexNavMenu.new({}, { save = {} }, { info = { pages = {}, callable = {} } })
check(emptyMenu:view().empty and emptyMenu:view().footer == nil, "an empty map: nothing to show")


-- The species card (PR 3).
local stepsFrom = {}
for _, step in ipairs(Chain.STEPS) do stepsFrom[#stepsFrom + 1] = step.from end
table.sort(stepsFrom)
for i, pill in ipairs(DexNavMenu.CHAIN_PILLS) do
  eq(pill.from, stepsFrom[i], "the " .. pill.label .. " pill lights at the chain's step")
end
local todShare = DexNav.todShares(byTod, "HOOTHOOT")
eq(#todShare, 4, "a share for each time of day")
eq(todShare[2].share, 0, "Hoothoot does not live here by day")
check(todShare[4].share > 0, "but does at night")
local cardMenu = DexNavMenu.new({}, menuGame, { info = info, names = { PIDGEY = "Pidgey", SENTRET = "Sentret" } })
check(cardMenu:openCard(), "A opens the card")
local card = cardMenu:view()
check(card.card, "the view is the card")
eq(card.name, "Pidgey", "its name")
eq(card.caughtText, "Caught", "caught")
eq(card.way.name, "Grass", "the way's pill: the land")
eq(card.way.tile, "grass", "with its tile")
eq(#card.where, 4, "the land: four times of day")
check(card.where[2].shown and card.where[2].label == "Day" and not card.where[1].shown, "the hour shown")
eq(card.where[2].percent, "50%", "with Pidgey's share")
eq(card.chain.text, "No chain", "no chain")
check(not card.chain.pills[1].lit, "the rewards unlit")
check(card.button.ok and card.button.label == DexNavMenu.CALL, "A Call")
check(cardMenu:cardStep(1), "right: the next species")
card = cardMenu:view()
eq(card.species, "SENTRET", "Sentret")
eq(card.caughtText, "Not caught yet", "not caught")
check(not cardMenu:cardStep(-1) or cardMenu:currentRow().species == "PIDGEY", "left: back")
check(not cardMenu:cardStep(-1), "left stops at the way's first")
cardMenu.col = 3
card = cardMenu:view()
eq(card.name, DexNavMenu.UNSEEN, "a never-seen species: ?????")
eq(#card.types, 0, "no types given away")
eq(card.levels, "Lv 2", "its levels still")
-- Across a way's two lines: the card goes on to the second.
local nine = { id = "HEADBUTT", rows = {} }
for i = 1, 9 do nine.rows[i] = { species = "S" .. i, min = 10, max = 10, share = 1 / 9, slots = {} } end
local treeMenu = DexNavMenu.new({}, { save = {} }, { info = { pages = { nine }, callable = {}, start = "HEADBUTT",
  mapId = "ROUTE" } })
treeMenu.col = 7
treeMenu:openCard()
check(treeMenu:cardStep(1), "right at the line's end")
eq(treeMenu:currentRow().species, "S8", "goes on to the way's second line")
eq(treeMenu.line, 2, "the cursor's line follows")
local tc = treeMenu:view()
eq(#tc.where, 1, "another way: one bar")
eq(tc.where[1].label, "Headbutt", "with the way's name")
check(not tc.button.ok and tc.button.label == DexNavMenu.REFUSALS.antenna, "no Nav Antenna: grey, it says so")
treeMenu.game.save.inventory = { NAV_ANTENNA = 1 }
tc = treeMenu:view()
check(not tc.button.ok and tc.button.label == DexNavMenu.REFUSALS.page, "grey, with the reason")
-- Another hour: look only on the card too.
local hourMenu = DexNavMenu.new({}, menuGame, { info = info, names = {} })
hourMenu:nextTod()
hourMenu:openCard()
eq(hourMenu:view().button.label, DexNavMenu.REFUSALS.hour, "another hour's card: look only")
check(hourMenu:view().where[3].shown, "the evening shown")
-- The chain and the evolution on the card.
chainMenu:openCard()
local cc = chainMenu:view()
eq(cc.chain.text, "Chain ×7", "the chain's count")
check(cc.chain.pills[1].lit and not cc.chain.pills[2].lit, "IV lit at 7, 2 IV not")
eq(cc.evolvedText, "Evolved by Wild Scaling", "the evolution's line")
check(cc.evolved, "and the mark")
eq(DexNavView.typeName("PSYCHIC_TYPE"), "Psychic", "a type's label")
eq(DexNavView.typeName("NORMAL"), "Normal", "Normal")
local wrapped = DexNavView.wrap("Evolved by Wild Scaling", DexNavView.FACTS_W)
eq(#wrapped, 2, "the evolution's line wraps on the card")
eq(DexNavView.wrap("a b c", 100, function(t) return #t end)[1], "a b c", "a short text stays whole")

-- The base form's button on the card (docs/dev/base-forms-plan.md).
local baseRow = { species = "RATICATE", evolvedFrom = "RATTATA", min = 28, max = 28, share = 1, slots = {
  { species = "RATICATE", base = "RATTATA", level = 2, weight = 1, rare = true } } }
local plainRow = { species = "PIDGEY", min = 2, max = 3, share = 1,
  slots = { { species = "PIDGEY", level = 2, weight = 1 } } }
local baseInfo = { pages = { { id = "GRASS_DAY", rows = { baseRow, plainRow } } }, now = "DAY",
  callable = { GRASS_DAY = true }, why = {}, start = "GRASS_DAY", mapId = "ROUTE" }
local baseSave = { pokedex = { seen = { RATICATE = true } }, party = { { species = "X", hp = 10 } },
  inventory = { NAV_ANTENNA = 1 } }
local pressed
local baseGame = { save = baseSave, input = { wasPressed = function(_, key) return key == pressed end } }
local baseMenu = DexNavMenu.new({}, baseGame,
  { info = baseInfo, names = { RATICATE = "Raticate", RATTATA = "Rattata" } })
baseMenu:openCard()
local bc = baseMenu:view()
eq(bc.base and bc.base.label, "SEL Base: ?????", "an unseen base form is ?????")
eq(bc.base.species, "RATTATA", "the base's species")
eq(#DexNavView.buttonBoxes(bc), 2, "the button splits in two")
baseSave.pokedex.seen.RATTATA = true
eq(baseMenu:view().base.label, "SEL Base: Rattata", "a seen base form by its name")
local realCall = DexNav.call
local callOpts, callRow
DexNav.call = function(_, _, called, _, o) callRow, callOpts = called, o return true end
pressed = "select"
baseMenu:update()
check(callRow == baseRow and callOpts and callOpts.base, "SELECT calls the base form")
callOpts = nil
pressed = "a"
baseMenu.closed = false
baseMenu:update()
check(callOpts == nil, "A calls the row as before")
baseMenu.closed = false
baseMenu:cardStep(1)
local pc = baseMenu:view()
eq(pc.base, nil, "an untouched row has no base button")
eq(#DexNavView.buttonBoxes(pc), 1, "and one button")
callRow = nil
pressed = "select"
baseMenu:update()
eq(callRow, nil, "SELECT does nothing on its card")
baseMenu:cardStep(-1)
baseMenu.tod = "NITE"
local hc = baseMenu:view()
check(hc.base ~= nil and not hc.button.ok, "another hour: the refusal")
eq(#DexNavView.buttonBoxes(hc), 1, "takes the whole row")
DexNav.call = realCall

print(("dexnav: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
