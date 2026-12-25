-- Polished Crystal data stages (phase 1, PR 5): src/polished/Pokemon.lua,
-- Moves.lua and Items.lua.  ROM-free: a blank image with hand-built rows in
-- Polished's layouts -- a species with evolutions, a learnset, egg moves and
-- an evolution move, a cosmetic and a variant form, pics and palettes; moves
-- with a category, a never-miss accuracy and priorities; the type chart's q4
-- multipliers; an item, a key item and a machine; and marts whose shelf
-- layout comes from the `pokemart` command that opens them.  The numbers are
-- made up; only the layouts are Polished's.
--   luajit tests/polished_data_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished data")
local check, eq = S.check, S.eq

love = require("tests.love_stub")

local Json = require("src.link.Json")
local Extractor = require("src.polished.Extractor")
local Image = require("tests.polished_rom_image")

local file = assert(io.open("tools/rom_manifest_polishedcrystal_3_3_0.json", "r"))
local manifest = assert(Json.decode(file:read("*a")))
file:close()
local consts, symbols = manifest.constants, manifest.symbols
local layout, dl = consts.species, consts.dataLayout
local word = Image.word
local rom = Image.new()
rom:plantBlankGraphics(manifest)
rom:plantFontStage(symbols)

-- Value of a name in a 0-based constant list (Lua index - 1).
local function value(list, name)
  for i, v in ipairs(list) do if v == name then return i - 1 end end
  error("no " .. name)
end
local function speciesId(name) return value(consts.speciesOrder, name) + 1 end
local function moveId(name) return value(consts.moveOrder, name) + 1 end
local function itemId(name) return value(consts.items.itemOrder, name) end
local function formValue(species, name)
  for _, row in ipairs(consts.forms.bySpecies[species] or {}) do
    if row.name == name then return row.form end
  end
  for _, row in ipairs(consts.forms.regional) do if row.name == name then return row.form end end
  error("no form " .. name)
end
-- Writes bytes at a label (plus an offset).
local function putAt(label, offset, bytes)
  local s = symbols[label]
  return rom:put(s[1], s[2] + offset, bytes)
end

local h = manifest.huffman
local A, B = 0x80, 0x81
local FREE = 0x31

-- ------- forms: one cosmetic row (Unown B) and one variant (Alolan Rattata)

local UNOWN_B = formValue("UNOWN", "UNOWN_B_FORM")
local ALOLAN = formValue("RATTATA", "ALOLAN_FORM")
local cosmetic = symbols.CosmeticSpeciesAndFormTable
rom:put(cosmetic[1], cosmetic[2], { speciesId("UNOWN"), UNOWN_B })
rom:put(cosmetic[1], cosmetic[2] + layout.numCosmeticForms * 2, { speciesId("RATTATA"), ALOLAN })

-- ------- Bulbasaur's base data (row 0) and Alolan Rattata's (first variant)

local L = dl.baseData
local function baseRow(stats, type1, type2, abilities, items, genderHatch, growth, eggs, evs, tmhm)
  local row = {}
  for i = 1, L.size do row[i] = 0 end
  local function set(offset, list) for i, v in ipairs(list) do row[offset + i] = v end end
  set(L.stats, stats)
  set(L.types, { type1, type2 })
  set(L.catchRate, { 45 })
  set(L.exp, { 64 })
  set(L.items, items)
  set(L.gender, { genderHatch })
  set(L.abilities, abilities)
  set(L.growthRate, { growth })
  set(L.eggGroups, { eggs })
  set(L.evYields, evs)
  set(L.tmhm, tmhm)
  return row
end
local ab = consts.abilityOrder
local bulbasaur = baseRow({ 45, 49, 49, 45, 65, 65 }, consts.types.GRASS, consts.types.POISON,
  { value(ab, "OVERGROW"), value(ab, "CHLOROPHYLL"), value(ab, "EFFECT_SPORE") },
  { 0, itemId("POTION") }, 0x13, value(consts.growthRateOrder, "GROWTH_MEDIUM_SLOW"), 0x17,
  { 0x00, 0x40 }, {})
rom:put(symbols.BaseData[1], symbols.BaseData[2], bulbasaur)
local variantRow = layout.numSpecies
local rattata = baseRow({ 30, 56, 35, 72, 25, 35 }, consts.types.DARK, consts.types.NORMAL,
  { 1, 2, 3 }, { dl.alwaysItem2, itemId("LEFTOVERS") }, 0xf0, 0, 0x55, { 0x40, 0x00 }, {})
rom:put(symbols.BaseData[1], symbols.BaseData[2] + variantRow * L.size, rattata)

-- ------- evolutions and learnset (EvosAttacksPointers is `dw`, same bank)

local evo = consts.evolveMethodOrder
local EVOS = 0x7000
local ext = 280 -- a species past 255: low byte, then the ext bit and a form
putAt("EvosAttacksPointers", 0, { word(EVOS) })
rom:put(symbols.EvosAttacksPointers[1], EVOS, {
  value(evo, "EVOLVE_LEVEL"), 16, speciesId("IVYSAUR"), 1,
  value(evo, "EVOLVE_HOLDING"), itemId("LEFTOVERS"), 2, speciesId("VENUSAUR"), 1,
  value(evo, "EVOLVE_PARTY"), speciesId("REMORAID"), 1, ext - 256, 0x20 + 1,
  0xff,
  1, moveId("TACKLE"),
  7, moveId("KARATE_CHOP"),
  0xff,
})
putAt("EvolutionMoves", 0, { moveId("KARATE_CHOP") })

-- Egg moves: the species an egg hatches into, then moves to $ff.
local EGG = 0x7100
putAt("EggSpeciesMovesPointers", 0, { word(EGG) })
rom:put(symbols.EggSpeciesMovesPointers[1], EGG, { speciesId("BULBASAUR"), 1, moveId("TACKLE"), 0xff })

-- ------- machines: TM 1 teaches Karate Chop, the first tutor Tackle

local tmhm = consts.items.tmhmOrder
local firstTutor
for i, name in ipairs(tmhm) do if name:match("^MT_") then firstTutor = firstTutor or i end end
putAt("TMHMMoves", 0, { moveId("KARATE_CHOP") })
putAt("TMHMMoves", firstTutor - 1, { moveId("TACKLE") })
-- Bulbasaur's tmhm bits: machine 1 and the first tutor.
local tutorByte, tutorBit = math.floor((firstTutor - 1) / 8), (firstTutor - 1) % 8
rom:put(symbols.BaseData[1], symbols.BaseData[2] + L.tmhm, { 1 })
rom:put(symbols.BaseData[1], symbols.BaseData[2] + L.tmhm + tutorByte,
  { 2 ^ tutorBit + (tutorByte == 0 and 1 or 0) })

-- ------- pics: sizes are nibbles, rows are `dbas front, back, frames`

local ZEROS = { 0xed, 0xff, 0xff } -- 512 zero bytes in Polished LZ
local PICS = 0x6000
rom:put(FREE, PICS, ZEROS)
local function picRow(row) putAt("PokemonPicPointers", row * 7, { FREE, word(PICS), word(PICS), word(PICS) }) end
-- Bulbasaur's front: 2048 zero bytes (128 tiles: the 5x5 base pic and the
-- frames' tiles), and a frames blob of its own.  The other rows' frames
-- pointer is the pics' stream, which does not read as frames.
local ANIM_PIC, FRAMES = 0x6100, 0x6200
rom:put(FREE, ANIM_PIC, { 0xed, 0xff, 0xed, 0xff, 0xed, 0xff, 0xed, 0xff, 0xff })
putAt("PokemonPicPointers", 0, { FREE, word(ANIM_PIC), word(PICS), word(FRAMES) })
-- Two frames: one tile at bit 0, then one at bit 24 (the fourth mask
-- byte's low bit).  The second names tile $68: past $7f - (49 - 25) = $67,
-- so it is tile $67 in the stream (tools/pokemon_animation.c).
rom:put(FREE, FRAMES, { word(FRAMES + 4), word(FRAMES + 6), 0, 26, 1, 0x68 })
local masksAt = symbols.BitmasksPointers
putAt("BitmasksPointers", 0, { word(masksAt[2] + 0x400) })
putAt("BitmasksPointers", 0x400, { 1, 0, 0, 0, 0, 0, 0, 1 })
local animAt = symbols.AnimationPointers
putAt("AnimationPointers", 0, { word(animAt[2] + 0x400) })
putAt("AnimationPointers", 0x400, { 0x01, 8, 0x22, 0x62, 0x02, 4, 0xc1 })
local extraAt = symbols.AnimationExtraPointers
putAt("AnimationExtraPointers", 0, { word(extraAt[2] + 0x400) })
putAt("AnimationExtraPointers", 0x400, { 0x80 })
picRow(layout.numSpecies)                            -- Unown B (cosmetic)
picRow(layout.numSpecies + layout.numCosmeticForms)  -- Alolan Rattata (variant)
local function picSize(row, tiles)
  putAt("PokemonPicSizes", math.floor(row / 2), { row % 2 == 0 and tiles * 16 or tiles })
end
picSize(0, 5)                                        -- even rows: high nibble
picSize(layout.numSpecies, 6)
picSize(layout.numSpecies + layout.numCosmeticForms, 7)

-- Palettes: row + 1, normal then shiny.
local function rgb(r, g, b) return word(r + g * 32 + b * 1024) end
putAt("PokemonPalettes", 8, { rgb(31, 0, 0), rgb(0, 31, 0), rgb(0, 0, 31), rgb(31, 31, 31) })

-- ------- moves, priorities, type chart

local M = dl.move
local cat = consts.moveCategoryOrder
local function moveRow(id, bytes) putAt("Moves", (id - 1) * M.size, bytes) end
moveRow(moveId("KARATE_CHOP"), { 2, 0, 50, consts.types.FIGHTING, 100, 25, 0, value(cat, "PHYSICAL") })
moveRow(moveId("AERIAL_ACE"), { 4, 2, 60, consts.types.FLYING, 0xff, 20, 0, value(cat, "PHYSICAL") })
moveRow(moveId("GROWL"), { 45, 0, 0, consts.types.NORMAL, 100, 40, 0, value(cat, "STATUS") })
putAt("MoveDescriptions", (moveId("KARATE_CHOP") - 1) * 2, { word(0x7200) })
rom:put(symbols.MoveDescriptions[1], 0x7200, { A, 0x56, B, h.done })
putAt("MovePriorities", 0, {
  0, 10, moveId("AERIAL_ACE"), 1, moveId("KARATE_CHOP"), 0xfc, 0xff,
})
putAt("TypeMatchups", 0, {
  consts.types.FIRE, consts.types.GRASS, 0x20,
  consts.types.FIRE, consts.types.WATER, 0x08,
  0xfe,
  consts.types.NORMAL, consts.types.GHOST, 0x00,
  0xff,
})

-- ------- items

local IA, KA = dl.itemAttributes, dl.keyItemAttributes
local menu = consts.itemMenuOrder
local potion = itemId("POTION")
putAt("ItemAttributes", (potion - 1) * IA.size, {
  word(300), value(consts.heldEffectOrder, "HELD_NONE"), 20,
  value(consts.pocketOrder, "MEDICINE"),
  value(menu, "ITEMMENU_PARTY") * 16 + value(menu, "ITEMMENU_CLOSE"),
})
putAt("ItemDescriptions", (potion - 1) * 2, { word(0x7300) })
rom:put(symbols.ItemDescriptions[1], 0x7300, { B, A, h.done })
putAt("KeyItemAttributes", 0, { 0x80, value(menu, "ITEMMENU_CLOSE") * 16 })

-- ------- marts: a TM shelf and a plain one, opened by scripts

local TM_SHELF, PLAIN_SHELF = 0x7400, 0x7410
local marts = symbols.Marts
local tmMart = value(consts.martOrder, "MART_GOLDENROD_5F_TM")
rom:put(marts[1], marts[2] + tmMart * 2, { word(TM_SHELF) })
rom:put(marts[1], marts[2], { word(PLAIN_SHELF) })
rom:put(marts[1], TM_SHELF, { 1, 0, word(10000), 0xff })             -- machine 0, 10000
rom:put(marts[1], PLAIN_SHELF, { 1, potion, 0xff })
putAt("BlueCardMartData", 0, { 1, potion, 3, 0xff })

-- ------- the run

local written = {}
local extractor = Extractor.new(rom:build(), manifest, nil, manifest.romSha1, {
  lua = function(path, value_) written[path] = value_ end,
  png = function(img, path) written[path] = img end,
  bin = function(path, bytes) written[path] = bytes end,
})
local ok, results = xpcall(extractor.run, debug.traceback, extractor)
check(ok, "the planted ROM runs to the end: " .. tostring(results))
results = ok and results or {}

local pokemon = written["data/generated/pokemon.lua"] or {}
local bulba = pokemon.BULBASAUR or { baseStats = {}, forms = {} }
eq(bulba.baseStats.hp, 45, "hp")
eq(bulba.baseStats.specialDefense, 65, "the sixth stat")
eq(bulba.types and bulba.types[2], "POISON", "second type")
eq(bulba.abilities and bulba.abilities[1], "OVERGROW", "first ability")
eq(bulba.abilities and bulba.abilities[3], "EFFECT_SPORE", "hidden ability")
eq(bulba.items and bulba.items[1], nil, "no common item")
eq(bulba.items and bulba.items[2], "POTION", "rare item")
eq(bulba.gender, consts.genderOrder[2], "gender is the high nibble")
eq(bulba.hatch, consts.hatchOrder[4], "hatch is the low nibble")
eq(bulba.growthRate, "GROWTH_MEDIUM_SLOW", "growth rate")
eq(bulba.eggGroups and bulba.eggGroups[1], consts.eggGroupOrder[2], "egg group one")
eq(bulba.evYield and bulba.evYield.specialAttack, 1, "EV yield in the second byte's top bits")
eq(bulba.evYield and bulba.evYield.hp, 0, "no HP EVs")
eq(bulba.tmhm and bulba.tmhm[1], "KARATE_CHOP", "machine bits name machine moves")
eq(bulba.tutorMoves and bulba.tutorMoves[1], "TACKLE", "and tutor moves apart")

local evos = bulba.evolutions or {}
eq(#evos, 3, "evolutions end at $ff")
eq(evos[1] and evos[1].into, "IVYSAUR", "level evolution")
eq(evos[1] and evos[1].level, 16, "its level")
eq(evos[2] and evos[2].item, "LEFTOVERS", "a holding evolution's item")
eq(evos[2] and evos[2].time, consts.evolveTimeOrder[3], "and its second byte")
eq(evos[2] and evos[2].into, "VENUSAUR", "after both bytes")
eq(evos[3] and evos[3].party, "REMORAID", "a party evolution's parameter is a species")
eq(evos[3] and evos[3].intoId, ext, "the ninth species bit")
eq(evos[3] and evos[3].into, consts.speciesOrder[ext], "named")
eq(#(bulba.levelMoves or {}), 2, "the learnset ends at $ff")
eq(bulba.levelMoves and bulba.levelMoves[2] and bulba.levelMoves[2].move, "KARATE_CHOP", "learnset move")
eq(bulba.evolutionMove, "KARATE_CHOP", "evolution move")
eq(bulba.egg and bulba.egg.species, "BULBASAUR", "egg species")
eq(bulba.eggMoves and bulba.eggMoves[1], "TACKLE", "egg moves")
eq(bulba.picSize, 5, "pic size: row 0 is the high nibble")
check(bulba.spriteFront ~= nil and written[bulba.spriteFront] ~= nil, "front pic written")
check(bulba.spriteBack ~= nil, "back pic written")
local red = bulba.palettes and bulba.palettes.normal and bulba.palettes.normal[1] or {}
eq(red[1], 255, "palette row is one past the data row")
eq(bulba.palettes and bulba.palettes.shiny and bulba.palettes.shiny[1][3], 255, "shiny follows")

local anim = bulba.anim or { frames = {}, play = {}, idle = {} }
eq(anim.tiles, 5, "anim: the front pic's size")
eq(anim.count, 2, "anim: the first frame pointer gives the count")
eq(anim.frames[1] and anim.frames[1].tiles[1], 26, "anim: a frame's tile id")
eq(anim.frames[2] and anim.frames[2].bitmask, 2, "anim: each bitmask once, in order")
eq(anim.frames[2] and anim.frames[2].tiles[1], 0x67, "anim: ids past the blank VRAM tile are one lower")
eq(anim.bitmasks and anim.bitmasks[2] and anim.bitmasks[2][4], 1, "anim: 4 mask bytes for a 5x5 pic")
eq(#anim.play, 5, "anim: the main script up to its end bit")
eq(anim.play[2] and anim.play[2][1], 0xfe, "anim: the repeat pair is unpacked")
eq(anim.play[3] and table.concat(anim.play[3], ","), "2,6", "anim: a frame with the implicit duration")
eq(anim.play[4] and table.concat(anim.play[4], ","), "2,4", "anim: a frame with its own")
eq(anim.play[5] and table.concat(anim.play[5], ","), "253,1", "anim: the end bit is not in the last row")
eq(#anim.idle, 0, "anim: an empty extra script")
eq(anim.sheet, "assets/generated/battle/anim/bulbasaur.png", "anim: the sheet is named after the pic")
local sheet = written[anim.sheet]
check(sheet ~= nil, "anim: the sheet is written")
eq(sheet and select(2, sheet:getDimensions()), 40 * 3, "anim: one column of whole pictures, base first")
eq(extractor.pokemonStats and extractor.pokemonStats.anims, 1, "anim: one pic animates")
eq(extractor.pokemonStats and extractor.pokemonStats.animFailures, 2,
  "anim: the rows whose frames do not read back are counted")

local unownB = (pokemon.UNOWN or { forms = {} }).forms.UNOWN_B_FORM or {}
eq(unownB.kind, "cosmetic", "a cosmetic form")
eq(unownB.picSize, 6, "has its own pic row and size")
check(unownB.spriteFront and unownB.spriteFront:match("unown_b%.png$"), "named after the form")
local alolan = (pokemon.RATTATA or { forms = {} }).forms.ALOLAN_FORM or { baseStats = {} }
eq(alolan.kind, "variant", "a variant form")
eq(alolan.baseStats.attack, 56, "reads the row past NUM_SPECIES")
eq(alolan.types and alolan.types[1], "DARK", "its own types")
eq(alolan.alwaysItem2, true, "ALWAYS_ITEM_2")
eq(alolan.items and alolan.items[2], "LEFTOVERS", "always holds its second item")
eq(alolan.gender, "GENDER_UNKNOWN", "gender nibble $f")
check(alolan.spriteFront and alolan.spriteFront:match("rattata_alolan%.png$"),
  "variant pics come after the cosmetic rows")

local moves = written["data/generated/moves.lua"] or {}
local chop = moves.KARATE_CHOP or {}
eq(chop.category, "PHYSICAL", "the eighth byte is the category")
eq(chop.power, 50, "power")
eq(chop.type, "FIGHTING", "type")
eq(chop.accuracy, 100, "accuracy is a percentage")
eq(chop.priority, -4, "a signed priority")
eq(chop.description, "A\nB", "description")
local ace = moves.AERIAL_ACE or {}
eq(ace.accuracy, nil, "$ff accuracy")
eq(ace.ignoresAccuracy, true, "skips the check")
eq(ace.priority, 1, "priority")
eq(moves.switchPriority, 10, "NO_MOVE's row is switching")
eq(moves.GROWL and moves.GROWL.category, "STATUS", "status move")

local chart = written["data/generated/type_chart.lua"] or { matchups = {}, foresightMatchups = {} }
eq(#chart.matchups, 2, "matchups end at $fe")
eq(chart.matchups[1] and chart.matchups[1].multiplier, 20, "q4 $20 is x2 (tenths)")
eq(chart.matchups[2] and chart.matchups[2].multiplier, 5, "q4 $08 is x0.5")
eq(#chart.foresightMatchups, 1, "the Foresight block")

local items = written["data/generated/items.lua"] or { keyItems = {}, machines = {} }
local potionRow = items.POTION or {}
eq(potionRow.price, 300, "price")
eq(potionRow.pocket, "MEDICINE", "pocket byte")
eq(potionRow.heldParameter, 20, "held parameter")
eq(potionRow.fieldMenu, "ITEMMENU_PARTY", "field menu nibble")
eq(potionRow.battleMenu, "ITEMMENU_CLOSE", "battle menu nibble")
eq(potionRow.description, "BA", "description")
local bike = items.keyItems[consts.items.keyItemOrder[1]] or {}
eq(bike.selectable, true, "key items: selectable")
eq(bike.fieldMenu, "ITEMMENU_CLOSE", "key items: menus")
local tm1 = items.machines[1] or {}
eq(tm1.label, "TM01", "machine label")
eq(tm1.move, "KARATE_CHOP", "machine move")
eq((items.machines[firstTutor] or {}).label, "MT01", "tutor numbering restarts")

-- Marts: the shelf layout comes from the script that opens each one.
local opened = {
  scripts = { scripts = {
    ["31:4000"] = { { op = "pokemart", args = { value(consts.martTypeOrder, "MARTTYPE_TM"), tmMart } } },
    ["31:4010"] = { { op = "pokemart", args = { value(consts.martTypeOrder, "MARTTYPE_BARGAIN"), 0 } } },
  } },
  maps = { SOME_MAP = { objects = { { command = { op = "pokemart",
    args = { value(consts.martTypeOrder, "MARTTYPE_STANDARD"), 0 } } } } } },
  items = items,
}
extractor:extractMarts(opened)
local martsOut = written["data/generated/marts.lua"] or { lists = {} }
local tmShelf = martsOut.lists[tmMart + 1] or { items = {} }
eq(tmShelf.type, "MARTTYPE_TM", "type from the pokemart command")
eq(tmShelf.items[1] and tmShelf.items[1].item, tmhm[1], "a TM shelf holds machine numbers")
eq(tmShelf.items[1] and tmShelf.items[1].price, 10000, "and prices")
local plain = martsOut.lists[1] or { items = {} }
eq(plain.type, "MARTTYPE_STANDARD", "a shop with its own table does not claim mart 0")
eq(plain.items[1] and plain.items[1].item, "POTION", "plain shelf")
eq(plain.items[1] and plain.items[1].price, 300, "priced from ItemAttributes")
eq(martsOut.blueCard and martsOut.blueCard[1] and martsOut.blueCard[1].points, 3, "Blue Card points")

S.finish()
