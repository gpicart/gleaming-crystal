-- Polished Crystal table stages (phase 1, PR 6): src/polished/
-- Encounters.lua, Trainers.lua and Dex.lua, plus the phone and decoration
-- tables of Scripts.lua.  ROM-free: a blank image with hand-built rows in
-- Polished's layouts -- grass and water records with a form and a
-- badge-relative level, a fish group with the time-of-day fish decoded from
-- code, trees, the bug contest, roamers read out of InitRoamMons; a trainer
-- class whose party sets every TRNTYPE flag; a Pokedex entry with its body
-- data; party icons and minis; landmarks and spawns; phone contacts, a
-- special call and the decoration scripts.  The numbers are made up; only the
-- layouts are Polished's.
--   luajit tests/polished_tables_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished tables")
local check, eq = S.check, S.eq

love = require("tests.love_stub")

local Json = require("src.link.Json")
local Extractor = require("src.polished.Extractor")
local Opcodes = require("src.polished.Opcodes")
local Image = require("tests.polished_rom_image")

local file = assert(io.open("tools/rom_manifest_polishedcrystal.json", "r"))
local manifest = assert(Json.decode(file:read("*a")))
file:close()
local consts, symbols = manifest.constants, manifest.symbols
local layout, wild, tl = consts.species, consts.wildLayout, consts.trainerLayout
local word = Image.word
local rom = Image.new()
rom:plantBlankGraphics(manifest)
rom:plantFontStage(symbols)

local function value(list, name)
  for i, v in ipairs(list) do if v == name then return i - 1 end end
  error("no " .. name)
end
local function speciesId(name) return value(consts.speciesOrder, name) + 1 end
local function moveId(name) return value(consts.moveOrder, name) + 1 end
local function itemId(name) return value(consts.items.itemOrder, name) end
local function putAt(label, offset, bytes)
  local s = assert(symbols[label], label)
  return rom:put(s[1], s[2] + offset, bytes)
end
local function bankOf(label) return symbols[label][1] end

local op = {}
for code, info in pairs(Opcodes.fromManifest(manifest)) do op[info.name] = code end

local h = manifest.huffman
local A, B = 0x80, 0x81
local AT = h.terminator          -- "@"
local FREE = 0x31
local ZEROS = { 0xed, 0xff, 0xff } -- 512 zero bytes in Polished LZ
local PLAIN = layout.plainForm
local ALOLAN
for _, row in ipairs(consts.forms.regional) do if row.name == "ALOLAN_FORM" then ALOLAN = row.form end end
local town = manifest.maps.NEW_BARK_TOWN
local route = manifest.maps.ROUTE_29

-- A `dp` pair: low byte, then the form (and the ext bit past 255).
local function dp(name, form)
  local id = speciesId(name)
  return { id % 256, (form or PLAIN) + (id >= 256 and layout.extSpeciesMask or 0) }
end

-- The first variant form: Alolan Rattata (pic row past the cosmetic forms).
putAt("CosmeticSpeciesAndFormTable", layout.numCosmeticForms * 2, { speciesId("RATTATA"), ALOLAN })
local variantPicRow = layout.numSpecies + layout.numCosmeticForms
local variantDataRow = layout.numSpecies

-- =============================================================== encounters

for _, label in ipairs({ "KantoGrassWildMons", "OrangeGrassWildMons", "JohtoWaterWildMons",
    "KantoWaterWildMons", "OrangeWaterWildMons", "SwarmGrassWildMons", "SwarmWaterWildMons" }) do
  putAt(label, 0, { 0xff })
end

-- Grass: map, three rates, then seven slots per time of day.
local grass = { town.group, town.map, 10, 20, 30 }
for t = 1, 3 do
  for slot = 1, wild.numGrassMon do
    if t == 1 and slot == 1 then
      grass[#grass + 1] = { 3, dp("PIDGEY") }
    elseif t == 3 and slot == 2 then
      grass[#grass + 1] = { wild.levelFromBadges + 2, dp("RATTATA", ALOLAN) }
    else
      grass[#grass + 1] = { 4, dp("SENTRET") }
    end
  end
end
grass[#grass + 1] = 0xff
putAt("JohtoGrassWildMons", 0, grass)
putAt("OrangeWaterWildMons", 0, { route.group, route.map, 5,
  { 20, dp("TENTACOOL") }, { 21, dp("TENTACOOL") }, { 22, dp("MAGIKARP") }, 0xff })
putAt("GrassMonProbTable", 0, { 30, 60, 80, 90, 95, 98, 100 })
putAt("WaterMonProbTable", 0, { 60, 90, 100 })
local badgeLevels = {}
for i = 0, wild.numBadges do badgeLevels[i + 1] = 5 + i * 3 end
putAt("BadgeBaseLevels", 0, badgeLevels)

-- Fishing: group 0 (Shore) with one rod list shared by all three rods; the
-- 100% row has species 0, the time-of-day fish.
local fishBank = bankOf("FishGroups")
local ROD = 0x7e00
rom:put(fishBank, ROD, { 0x80, dp("MAGIKARP"), 10, 0xff, 0, 0, 15 })
putAt("FishGroups", 0, { 50, 70, word(ROD), word(ROD), word(ROD) })
local staryu, corsola = speciesId("STARYU"), speciesId("CORSOLA")
putAt("Fish.TimeEncounter", 0, { 0xfe, 2, 0x9f, 0xe6, (corsola - staryu) % 256, 0xc6, staryu })
putAt("FishItems", 0, { itemId("POTION"), itemId("LEFTOVERS"), 0 })
putAt("FishMonMaps", 0, { town.group, town.map, 0, 0xff })

-- Trees: Route 29 uses the third set; every set points at one common list
-- and an empty rare list.
putAt("TreeMonMaps", 0, { route.group, route.map, 2, 0xff })
putAt("RockMonMaps", 0, { 0xff })
local treeBank = bankOf("TreeMons")
local TREES = 0x7e00
local sets = {}
for i = 1, #consts.treeMonSetOrder do sets[i] = word(TREES) end
putAt("TreeMons", 0, sets)
rom:put(treeBank, TREES, { 50, dp("SPEAROW"), 6, 50, dp("EXEGGCUTE", ALOLAN), 8, 0xff, 0xff })
-- AsleepTreeMons: four `dr` offsets, all landing on one list right after.
putAt("AsleepTreeMons", 0, { 4, 3, 2, 1, dp("CATERPIE"), 0 })

-- The bug contest: rows fill ContestMons..ContestMonsEnd.
putAt("ContestMons", 0, { 20, dp("SCYTHER"), 13, 14 })

-- Roamers: RoamMaps and the code of InitRoamMons.
putAt("RoamMaps", 0, { town.group, town.map, 1, route.group, route.map, 0, 0xff })
local roam = symbols.wRoamMon1[2]
putAt("InitRoamMons", 0, {
  0x3e, speciesId("RAIKOU"), 0xea, word(roam),
  0x3e, 40, 0xea, word(roam + 1),
  0x3e, route.group, 0xea, word(roam + 2),
  0x3e, route.map, 0xea, word(roam + 3),
  0xaf, 0xea, word(roam + wild.roamMonLength),
  0xc9,
})

-- =============================================================== trainers

local falkner = value(consts.trainerClassOrder, "FALKNER")
local PARTY = 0x4000
putAt("TrainerGroups", (falkner - 1) * 3, { FREE, word(PARTY) })
local typeBits = tl.typeBits
local allFlags = 0
for _, bit in pairs(typeBits) do allFlags = allFlags + 2 ^ bit end
local function party(name, flags, mons)
  local body = { name, AT, flags, mons }
  local count = 0
  local function size(list) for _, b in ipairs(list) do
    if type(b) == "table" then size(b) else count = count + 1 end end end
  size(body)
  return { count, body }
end
local first = party({ A, B }, allFlags, {
  -- level, dp (bit 7 of the high byte: female), item, DV spread,
  -- personality (shiny, hidden ability, nature 5), nickname, EV spread, moves
  10, speciesId("PIDGEY"), PLAIN + 0x80, itemId("POTION"), 1, 0x80 + 0x60 + 5, { A, AT }, 2,
  moveId("TACKLE"), moveId("KARATE_CHOP"), 0, 0,
  -- a badge-relative level, a form, no item, a bare "@" nickname
  wild.levelFromBadges + 3, dp("RATTATA", ALOLAN), 0, 0, 0x20, { AT }, 0, 0, 0, 0, 0,
})
local second = party({ B }, 0, { 5, dp("SENTRET") })
local after = rom:put(FREE, PARTY, first)
rom:put(FREE, after, second)
putAt("DVSpreads", 3, { 0xfe, 0xdc, 0xba })
putAt("EVSpreads", 2 * tl.numStats, { 252, 0, 4, 0, 252, 0 })

local attributes = {}
for i = 1, tl.attributesSize do attributes[i] = 0 end
attributes[tl.item1 + 1] = itemId("POTION")
attributes[tl.baseMoney + 1] = 25
local aiWord = 2 ^ value(consts.aiFlagOrder, "AI_BASIC") + 2 ^ value(consts.aiFlagOrder, "AI_TYPES")
attributes[tl.aiMoveWeights + 1] = aiWord
local switchWord = 2 ^ value(consts.aiItemSwitchOrder, "SWITCH_SOMETIMES")
  + 2 ^ value(consts.aiItemSwitchOrder, "CONTEXT_USE")
attributes[tl.aiItemSwitch + 1] = switchWord
putAt("TrainerClassAttributes", (falkner - 1) * tl.attributesSize, attributes)
putAt("TrainerClassDVsAndPersonality", (falkner - 1) * 5, { 32, 0xff, 0xee, 0xdd, 0x80 })
putAt("TrainerEncounterMusic", falkner, { 3 })
putAt("TrainerPicPointers", (falkner - 1) * 3, { FREE, word(0x6000) })
rom:put(FREE, 0x6000, ZEROS)
local falknerPal = value(consts.trainerPalOrder, "FALKNER")
local function rgb(r, g, b) return word(r + g * 32 + b * 1024) end
putAt("TrainerPalettes", (falknerPal - 1) * 4, { rgb(31, 0, 0), rgb(0, 0, 31) })

-- =============================================================== pokedex, icons, landmarks

local DEX = 0x6100
putAt("PokedexDataPointerTable", 0, { FREE, word(DEX) })
rom:put(FREE, DEX, { A, B, AT, A, AT, B, AT })
putAt("PokedexDataPointerTable", variantDataRow * 3, { FREE, word(DEX + 3) })
local shape = value(consts.shapeOrder, "SHAPE_QUADRUPED")
local color = value(consts.bodyColorOrder, "BODY_COLOR_GREEN")
putAt("PokemonBodyData", 0, { 7, word(69), shape * 16 + color })
putAt("NewPokedexOrder", 0, { dp("CHIKORITA") })
putAt("AlphabeticalPokedexOrder", 0, { dp("ABRA") })

local ICONS = 0x6200
rom:put(FREE, ICONS, ZEROS)
putAt("MiniIconPointers", 0, { FREE, word(ICONS), word(ICONS), word(ICONS) })
putAt("MiniIconPointers", variantPicRow * 7, { FREE, word(ICONS), 0, 0, word(ICONS) })

local NAME = 0x7f00
putAt("Landmarks", 4, { 20 + 8, 30 + 16, word(NAME) })
putAt("Landmarks", NAME - symbols.Landmarks[2], { A, B, AT })
putAt("SpawnPoints", 0, { town.group, town.map, 6, 9 })

-- =============================================================== phone and decorations

local phoneBank = bankOf("PhoneContacts")
local CALLEE, CALLER, SPECIAL = 0x7f00, 0x7f10, 0x7f20
rom:put(phoneBank, CALLEE, { op["end"] })
rom:put(phoneBank, CALLER, { op["end"] })
rom:put(phoneBank, SPECIAL, { op["end"] })
local mom = value(consts.phoneContactOrder, "PHONE_MOM")
putAt("PhoneContacts", mom * tl.phoneContactSize, {
  0, 1, town.group, town.map, 2, phoneBank, word(CALLEE), 4, phoneBank, word(CALLER),
})
putAt("SpecialPhoneCallList", 0, { word(symbols.SpecialCallOnlyWhenOutside[2]), mom, phoneBank, word(SPECIAL) })
for _, label in ipairs({ "WrongNumber.script", "PhoneOutOfAreaScript", "PhoneScript_JustTalkToThem",
    "DecorationDesc_NullPoster", "DecorationDesc_Ornament.OrnamentScript",
    "DecorationDesc_GiantOrnament.BigDollScript", "DecorationDesc_Console.ConsoleScript" }) do
  putAt(label, 0, { op["end"] })
end
local posterBank = bankOf("DecorationDesc_PosterPointers")
local POSTER = 0x7f40
rom:put(posterBank, POSTER, { op["end"] })
putAt("DecorationDesc_PosterPointers", 0, { 7, word(POSTER), 0xff })

-- =============================================================== the run

local written = {}
local extractor = Extractor.new(rom:build(), manifest, nil, manifest.romSha1, {
  lua = function(path, value_) written[path] = value_ end,
  png = function(img, path) written[path] = img end,
  bin = function(path, bytes) written[path] = bytes end,
})
local ok, err = xpcall(extractor.run, debug.traceback, extractor)
check(ok, "the planted ROM runs to the end: " .. tostring(err))

-- ------- encounters

local enc = written["data/generated/encounters.lua"] or {}
local g = (enc.grass or {}).NEW_BARK_TOWN or { rates = {}, slots = {} }
eq(g.rates.MORN, 10, "morning rate")
eq(g.rates.NITE, 30, "night rate")
local morn = g.slots.MORN or {}
eq(#morn, wild.numGrassMon, "seven slots per time of day")
eq(morn[1] and morn[1].species, "PIDGEY", "first morning slot")
eq(morn[1] and morn[1].level, 3, "its level")
eq(morn[1] and morn[1].form, nil, "a plain form is no form")
local nite = (g.slots.NITE or {})[2] or {}
eq(nite.species, "RATTATA", "a night slot")
eq(nite.form, "ALOLAN_FORM", "names its form")
eq(nite.levelFromBadges, 2, "LEVEL_FROM_BADGES + 2")
eq(enc.regions and enc.regions.NEW_BARK_TOWN, "JOHTO", "region of a Johto table")
local w = (enc.water or {}).ROUTE_29 or { slots = {} }
eq(w.rate, 5, "water rate")
eq(w.slots[3] and w.slots[3].species, "MAGIKARP", "three water slots")
eq(enc.regions and enc.regions.ROUTE_29, "ORANGE", "the Orange tables have a region of their own")
eq(enc.grassProbabilities and enc.grassProbabilities[7], 100, "grass probabilities are cumulative")
eq(enc.waterProbabilities and #enc.waterProbabilities, 3, "water probabilities")
eq(enc.badgeBaseLevels and enc.badgeBaseLevels[0], 5, "badge base level, no badges")
eq(enc.badgeBaseLevels and enc.badgeBaseLevels[wild.numBadges], 5 + wild.numBadges * 3, "all badges")

local shore = (enc.fishGroups or {}).FISHGROUP_SHORE or { old = {} }
eq(shore.chance, 50, "bite chance")
eq(shore.itemChance, 70, "item chance")
eq(#shore.old, 2, "a rod list ends at its 100% row")
eq(shore.old[1] and shore.old[1].species, "MAGIKARP", "rod species")
local timeRow = shore.old[2] or {}
eq(timeRow.timeOfDay, true, "species 0 is the time-of-day fish")
eq(timeRow.day, "CORSOLA", "decoded from the code: day")
eq(timeRow.night, "STARYU", "and night")
eq(enc.timeFish and enc.timeFish.before, 2, "the time compared against")
eq(enc.fishItems and enc.fishItems.old, "POTION", "old rod item")
eq(enc.fishItems and enc.fishItems.good, "LEFTOVERS", "good rod item")
eq(enc.fishMaps and enc.fishMaps.NEW_BARK_TOWN, "FISHGROUP_SHORE", "FishMonMaps names the group")

eq(enc.trees and enc.trees.ROUTE_29, consts.treeMonSetOrder[3], "a map's tree set")
local town3 = (enc.treeSets or {})[consts.treeMonSetOrder[3]] or { common = {} }
eq(#town3.common, 2, "a common tree list ends at $ff")
eq(town3.common[2] and town3.common[2].form, "ALOLAN_FORM", "tree rows carry forms")
eq(town3.rare and #town3.rare, 0, "then the rare list")
eq((enc.treeSets or {}).TREEMON_SET_ROCK and enc.treeSets.TREEMON_SET_ROCK.rare, nil, "rocks have no rare list")
eq(enc.treeMonsAsleep and enc.treeMonsAsleep.EVE and enc.treeMonsAsleep.EVE[1], "CATERPIE",
  "asleep lists through `dr` offsets")
local contest = enc.bugContest or {}
eq(contest[1] and contest[1].species, "SCYTHER", "contest species")
eq(contest[1] and contest[1].max, 14, "contest max level")
eq(#contest, math.floor((symbols.ContestMonsEnd[2] - symbols.ContestMons[2]) / 5), "rows up to ContestMonsEnd")
eq(enc.roamMaps and enc.roamMaps[1] and enc.roamMaps[1].to[1], "ROUTE_29", "roam map neighbours")
eq(enc.roamMaps and #enc.roamMaps, 1, "roam maps end at $ff")
local roamer = enc.roamMons and enc.roamMons[1] or {}
eq(roamer.species, "RAIKOU", "roamer from InitRoamMons' code")
eq(roamer.level, 40, "its level")
eq(roamer.map, "ROUTE_29", "its map")
eq(enc.roamMons and #enc.roamMons, 1, "`xor a` into a slot ends the roster")

-- ------- trainers

local trainers = written["data/generated/trainers.lua"] or { classes = {}, palettes = {} }
local class = trainers.classes.FALKNER or { trainers = {} }
eq(class.index, falkner, "class index")
eq(class.baseMoney, 25, "base money")
eq(class.items and class.items[1], "POTION", "class items")
eq(class.items and #class.items, 1, "a zero item is none")
eq(class.ai and #class.ai, 2, "AI layers from a word of bits")
eq(class.ai and class.ai[2], "AI_TYPES", "named")
eq(class.itemSwitch and class.itemSwitch[1], "SWITCH_SOMETIMES", "item and switch flags")
eq(class.evs, 32, "class EVs")
eq(class.dvs and class.dvs.hp, 15, "class DVs")
eq(class.dvs and class.dvs.sdf, 13, "the sixth DV")
eq(class.gender, "FEMALE", "class gender")
eq(class.encounterMusic, consts.musicOrder[4], "music: row 0 is TRAINER_NONE")
check(class.pic ~= nil and written[class.pic] ~= nil, "pic written")
local pal = class.palette or {}
eq(pal[1] and pal[1][1], 255, "palette from TRAINERPAL value 1")
eq(pal[2] and pal[2][3], 255, "two colours")
eq(#class.trainers, consts.trainerPartyCounts.FALKNER, "party count from the manifest")

local p1 = class.trainers[1] or { party = {} }
eq(p1.name, "AB", "trainer name")
eq(p1.consistent, true, "the size byte matches what was read")
eq(p1.flags and #p1.flags, 6, "every TRNTYPE flag")
eq(#p1.party, 2, "two Pokemon")
local m1 = p1.party[1] or {}
eq(m1.species, "PIDGEY", "species")
eq(m1.level, 10, "level")
eq(m1.item, "POTION", "item")
eq(m1.dvs and m1.dvs.hp, 15, "DV spread: high nibble first")
eq(m1.dvs and m1.dvs.atk, 14, "low nibble")
eq(m1.dvs and m1.dvs.sdf, 10, "sixth DV")
eq(m1.personality and m1.personality.shiny, true, "shiny bit")
eq(m1.personality and m1.personality.abilitySlot, 3, "hidden ability: bits 5-6")
eq(m1.personality and m1.personality.nature, consts.natureOrder[6], "nature: low five bits")
eq(m1.gender, "FEMALE", "gender from the dp high bit")
eq(m1.nickname, "A", "nickname")
eq(m1.evs and m1.evs.hp, 252, "EV spread")
eq(m1.evs and m1.evs.def, 4, "EV spread, third stat")
eq(m1.moves and #m1.moves, 2, "zero moves are none")
eq(m1.moves and m1.moves[2], "KARATE_CHOP", "moves")
local m2 = p1.party[2] or {}
eq(m2.form, "ALOLAN_FORM", "a form")
eq(m2.levelFromBadges, 3, "a badge-relative level")
eq(m2.item, nil, "no item")
eq(m2.nickname, nil, "a bare @ is no nickname")
eq(m2.personality and m2.personality.abilitySlot, 1, "first ability")
eq(m2.gender, "MALE", "no gender bit")
local p2 = class.trainers[2] or { party = {} }
eq(p2.name, "B", "the next party follows the size byte")
eq(p2.party[1] and p2.party[1].species, "SENTRET", "a plain party")
eq(p2.consistent, true, "and is consistent")
eq(p2.id, "FALKNER2", "parties without a constant are numbered")

-- ------- pokedex, icons, landmarks

local dex = written["data/generated/pokedex.lua"] or { entries = {}, forms = {} }
local bulba = dex.entries.BULBASAUR or {}
eq(bulba.kind, "AB", "kind")
eq(bulba.text, "A", "first page")
eq(bulba.text2, "B", "second page")
eq(bulba.height, 7, "height in decimetres")
eq(bulba.weight, 69, "weight in hectograms")
eq(bulba.shape, "SHAPE_QUADRUPED", "shape nibble")
eq(bulba.color, "BODY_COLOR_GREEN", "colour nibble")
eq(dex.entries.EGG, nil, "the egg has no entry")
local alolanDex = (dex.forms.RATTATA or {}).ALOLAN_FORM or {}
eq(alolanDex.kind, "A", "a variant's entry comes after the species rows")
eq(alolanDex.dataRow, variantDataRow, "at its data row")
eq(dex.newOrder and dex.newOrder[1], "CHIKORITA", "new dex order")
eq(dex.alphabeticalOrder and dex.alphabeticalOrder[1], "ABRA", "alphabetical order")

local icons = written["data/generated/icons.lua"] or { species = {}, forms = {} }
local bulbaIcon = icons.species.BULBASAUR or {}
check(bulbaIcon.icon and written[bulbaIcon.icon] ~= nil, "party icon written")
check(bulbaIcon.mini and written[bulbaIcon.mini] ~= nil, "mini written")
check(bulbaIcon.mask and bulbaIcon.mask:match("_mask%.png$"), "mini mask written")
local alolanIcon = (icons.forms.RATTATA or {}).ALOLAN_FORM or {}
eq(alolanIcon.picRow, variantPicRow, "a variant's icons follow the cosmetic rows")
check(alolanIcon.icon and alolanIcon.icon:match("rattata_alolan%.png$"), "named after the form")
eq(alolanIcon.mask, nil, "a zero pointer is no image")
check(icons.heldItem and written[icons.heldItem.image] ~= nil, "held item markers")

local landmarks = written["data/generated/landmarks.lua"] or { landmarks = {}, spawns = {} }
local newBark = landmarks.landmarks[consts.landmarkOrder[2]] or {}
eq(newBark.x, 20, "landmark x without the sprite offset")
eq(newBark.y, 30, "landmark y")
eq(newBark.name, "AB", "landmark name")
local home = landmarks.spawns.SPAWN_HOME or {}
eq(home.map, "NEW_BARK_TOWN", "spawn map")
eq(home.y, 9, "spawn y")

-- ------- phone and decorations

local events = written["data/generated/events.lua"] or { phone = {}, specialCalls = {} }
local scripts = written["data/generated/scripts.lua"] or {}
local key = Opcodes.key
local momRow = events.phone[mom] or {}
eq(momRow.contact, "PHONE_MOM", "phone rows are 0-based")
eq(momRow.map, "NEW_BARK_TOWN", "contact map")
eq(momRow.trainerClass, 0, "the class byte, as in Crystal's cache")
eq(momRow.trainerClassName, "TRAINER_NONE", "and its name")
eq(momRow.callee, key(phoneBank, CALLEE), "callee script")
eq(momRow.callerTime, 4, "caller time")
check(scripts[key(phoneBank, CALLER)] ~= nil, "phone scripts are walked")
local call = events.specialCalls[1] or {}
eq(call.call, consts.specialCallOrder[2], "row 0 is call 1")
eq(call.condition, "ONLY_WHEN_OUTSIDE", "condition routine named")
eq(call.contact, mom, "special call contact, as a byte")
eq(call.contactName, "PHONE_MOM", "and by name")
check(scripts[key(phoneBank, SPECIAL)] ~= nil, "special call script walked")
check(events.phoneScripts and events.phoneScripts.WrongNumberScript ~= nil, "wrong number script")
local poster = events.decorations and events.decorations.DECODESC_POSTER or { posters = {} }
eq(poster.posters[1] and poster.posters[1].decoration, 7, "poster rows")
eq(poster.posters[1] and poster.posters[1].script, key(posterBank, POSTER), "poster script")
check(events.decorations and events.decorations.DECODESC_CONSOLE ~= nil, "console script")

S.finish()
