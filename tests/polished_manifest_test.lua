-- Polished Crystal manifest shape (phase 1, PR 1).
-- ROM-free: reads tools/rom_manifest_polishedcrystal.json out of the source
-- tree, which tools/make_polished_manifest.py generates from the
-- polishedcrystal v3.2.3 checkout and its .sym.
--   luajit tests/polished_manifest_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished manifest")
local check, eq = S.check, S.eq

love = require("tests.love_stub")

local Json = require("src.link.Json")

local function manifest(path)
  local file = assert(io.open(path, "r"))
  local data = assert(Json.decode(file:read("*a")))
  file:close()
  return data
end

local function size(tbl)
  local n = 0
  for _ in pairs(tbl or {}) do n = n + 1 end
  return n
end

local function indexOf(list, value)
  for i, v in ipairs(list or {}) do
    if v == value then return i end
  end
end

local m = manifest("tools/rom_manifest_polishedcrystal.json")
local c = m.constants or {}

-- ------- 1. the ROM it describes

-- The cache marker is built from this sha1 (rom-cache-v18-polished:<sha1>).
-- The cart's manifest names the same ROM to the launcher by size and md5.
eq(m.romSha1, "6930b48af5844d373e3c9130f26d6dd1084cf4ed", "the 3.2.3 retail ROM's sha1")
local cart = manifest("cart/manifest.json")
local rom = (cart.required_imports or {})[1] or {}
eq(rom.file, "polishedcrystal-3.2.3.gbc", "the cart asks the launcher for that ROM")
eq(rom.size, 2097152, "a 2 MiB ROM")
eq(m.generation, 2, "generation 2")
eq(m.engine, "polished", "engine polished")
eq(m.incomplete, nil, "no longer a phase-0 probe")

-- ------- 2. species: 9-bit ids, EGG at 255, a hole at $100

eq(#c.speciesOrder, 291, "291 species ids (NUM_SPECIES = $123)")
eq(c.species.numSpecies, 291, "numSpecies")
eq(c.species.numPokemon, 289, "289 real species")
eq(c.speciesOrder[1], "BULBASAUR", "id 1 is Bulbasaur")
eq(c.speciesOrder[251], "CELEBI", "id 251 is Celebi, as in Crystal")
eq(c.speciesOrder[255], "EGG", "id 255 is EGG")
eq(c.speciesOrder[256], "UNUSED_FF", "id 256 is the unused hole")
eq(c.speciesOrder[257], "MISMAGIUS", "id 257 is the first extended species")
eq(c.speciesOrder[291], "ANNIHILAPE", "id 291 is the last")
eq(c.species.extSpeciesBit, 5, "the ext-species bit is bit 5 of the form byte")
eq(c.species.formMask, 0x1f, "five form bits")
eq(c.species.firstCosmeticFormIndex, 0x124, "cosmetic form rows start at $124")
eq(c.species.numCosmeticForms + c.species.numVariantForms, 0x15c - 0x124 + 46,
  "56 cosmetic + 46 variant form rows")

-- ------- 3. forms

local unown = c.forms and c.forms.bySpecies and c.forms.bySpecies.UNOWN or {}
eq(#unown, 28, "28 Unown forms")
eq(unown[1] and unown[1].name, "UNOWN_A_FORM", "Unown A first")
eq(unown[1] and unown[1].form, 1, "as form 1")
local regional = {}
for _, f in ipairs(c.forms and c.forms.regional or {}) do regional[f.name] = f.form end
eq(regional.ALOLAN_FORM, 2, "ALOLAN_FORM is 2")
eq(regional.PALDEAN_FORM, 5, "PALDEAN_FORM is 5")

-- ------- 4. the other id spaces

eq(#c.moveOrder, 255, "255 moves")
-- Polished swaps moves in place over Crystal's ids (78 of them differ) and
-- has 255 ids to Crystal's 251; it does not renumber the list.
eq(c.moveOrder[1], "ACROBATICS", "Acrobatics takes Pound's id 1")
eq(c.moveOrder[2], "KARATE_CHOP", "Karate Chop keeps id 2")
eq(indexOf(c.moveOrder, "KARATE_CHOP") ~= nil, true, "Karate Chop is a move")
eq(#c.tilesetOrder, 45, "45 tilesets")
eq(#c.mapOrder, 605, "605 maps")
eq(size(m.maps), 605, "605 map rows")
local nb = m.maps.NEW_BARK_TOWN
check(nb ~= nil, "New Bark Town is a map")
if nb then
  eq(nb.width, 10, "New Bark Town is 10 blocks wide")
  eq(nb.height, 9, "and 9 tall")
end
local items = c.items or {}
eq(items.itemOrder and items.itemOrder[1], "NO_ITEM", "item id 0 is NO_ITEM")
eq(#items.itemOrder, 255, "254 items + NO_ITEM")
eq(#items.keyItemOrder, 38, "38 key items")
eq(#items.tmhmOrder, 112, "75 TMs + 6 HMs + 31 tutors")
eq(items.tmhmOrder[1], "TM_DYNAMICPUNCH", "TM01")
eq(items.tmhmOrder[76], "HM_CUT", "HM01 follows the TMs")
eq(#c.abilityOrder, 155, "155 abilities with NO_ABILITY")
eq(#c.natureOrder, 25, "25 natures")
eq(c.moveCategoryOrder[1], "PHYSICAL", "categories start at PHYSICAL")
eq(c.types.FAIRY, 17, "FAIRY is type 17")
eq(c.trainerClassOrder[1], "TRAINER_NONE", "trainer class 0")
eq(c.trainerClassOrder[5], "FALKNER", "Falkner is class 4")
eq(#c.musicOrder, 194, "194 songs")
eq(#c.sfxOrder, 215, "215 sound effects")
eq(#c.stdScriptOrder, #c.stdScriptNames, "one StdScripts row per std constant")
eq(c.specialOrder[1], "WarpToSpawnPoint", "special 0")

-- the world stages' row sizes (macros/scripts/maps.asm, data/maps/maps.asm)
local world = c.world or {}
eq(world.mapLength, 7, "map headers are 7 bytes, no bank")
eq(world.sceneScriptSize, 2, "scene scripts are 2 bytes")
eq(world.coordEventSize, 5, "coord events are 5 bytes")
eq(world.objectEventSize, 13, "object events are 13 bytes")
eq(world.tilesetLength, 18, "tileset rows are 18 bytes")
eq(world.spriteDataLength, 4, "SpriteHeaders rows are 4 bytes")
eq(world.connectionBits and world.connectionBits.north, 3, "north is bit 3")
eq(c.spriteOrder[world.spriteMonIcon + 1], "SPRITE_MON_ICON", "the mon icon sprite id")
eq(c.spriteTypeOrder[1], "WALKING_SPRITE", "sprite types start at 1")
eq(c.owPaletteOrder[1], "PAL_OW_RED", "object palettes start at 0")
eq(#c.roofOrder, world.numRoofs, "one name per roof")

-- the data stages' row sizes (constants/pokemon_data_constants.asm,
-- battle_constants.asm, item_data_constants.asm, mart_constants.asm)
local data = c.dataLayout or {}
eq(data.baseData and data.baseData.size, 34, "BaseData rows are 34 bytes")
eq(data.baseData and data.baseData.abilities, 13, "abilities follow the gender|hatch byte")
eq(data.baseData and data.baseData.tmhm, 20, "machine bits start at byte 20")
eq(data.numTmHmTutor, 112, "75 TMs, 6 HMs and 31 tutors")
eq(data.move and data.move.size, 8, "move rows are 8 bytes")
eq(data.move and data.move.category, 7, "the category is the eighth")
eq(data.itemAttributes and data.itemAttributes.size, 6, "item attribute rows are 6 bytes")
eq(data.keyItemAttributes and data.keyItemAttributes.size, 2, "key item rows are 2 bytes")
eq(data.alwaysItem2, 0xff, "ALWAYS_ITEM_2")
eq(#(c.genderOrder or {}), 9, "nine gender ratios")
eq(#(c.hatchOrder or {}), 8, "eight hatch rates")
eq(c.evolveTimeOrder and c.evolveTimeOrder[2], "TR_ANYTIME", "evolution times start at 1")
eq(#(c.martOrder or {}), 44, "44 marts")
eq(c.martTypeOrder and c.martTypeOrder[10], "MARTTYPE_TM", "mart types")

-- ------- 5. text

local h = m.huffman or {}
eq(h.ctxt, 0x5d, "<CTXT> is $5d")
eq(h.firstLeafNode, 0x7f, "leaf nodes start at $7f")
eq(h.firstShiftedLeafNode, 0xec, "shifted leaves start at $ec")
eq(h.firstShiftedLeafChar, 0x4d, "and stand for chars from $4d")
eq(h.ngramsStart, 0x0a, "n-grams start at $0a")
eq(#m.textCommands, 10, "ten text commands below the n-grams")
eq(m.textCommands[9], "<FAR>", "$08 is <FAR>")
eq(m.charmap["127"], " ", "$7f is a space")
eq(m.charmap["128"], "A", "$80 is A")
eq(m.charmap["83"], "@", "$53 is the terminator")
local fontA
for _, row in ipairs(m.fontCharmap or {}) do
  if row.seq == "A" then fontA = row.code end
end
eq(fontA, 0x80, "the font row for A is tile $80")
check(#m.textLabels > 900, ("text labels (%d)"):format(#m.textLabels))

-- ------- 6. script commands

eq(#m.scriptCommands, 220, "220 script commands")
local byName = {}
for i, cmd in ipairs(m.scriptCommands) do byName[cmd.name] = { id = i - 1, cmd = cmd } end
eq(byName.scall and byName.scall.id, 0, "scall is command 0")
eq(byName.farscall and byName.farscall.cmd.size, 3, "farscall takes a far pointer")
eq(byName.checkpoke and byName.checkpoke.cmd.size, 2, "checkpoke takes species + form")
local givepoke = byName.givepoke and byName.givepoke.cmd or {}
eq(givepoke.sizes and table.concat(givepoke.sizes, ","), "7,13",
  "givepoke is 7 bytes, or 13 with a trainer block")
local pokepic = byName.pokepic and byName.pokepic.cmd or {}
eq(pokepic.sizes and table.concat(pokepic.sizes, ","), "1,2",
  "pokepic is the party mon (1 byte) or species + form (2)")

-- ------- 7. symbols

for _, name in ipairs({
  "TextCompressionHuffmanTree", "NgramStrings", "PokemonNames", "BaseData",
  "PokemonPicPointers", "MapGroupPointers", "Tilesets", "TrainerGroups",
  "Moves", "CosmeticSpeciesAndFormTable", "StdScripts", "SpecialsPointers",
}) do
  check(type(m.symbols[name]) == "table", "the manifest names " .. name)
end
eq(m.symbols.TextCompressionHuffmanTree and m.symbols.TextCompressionHuffmanTree[1], 0,
  "the Huffman tree lives in bank 0")

S.finish()
