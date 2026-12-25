-- Polished Crystal script stages (phase 1, PR 4): src/polished/Scripts.lua
-- and Opcodes.lua.  ROM-free: a blank image with one map whose objects run
-- hand-built scripts in Polished's command layouts (macros/scripts/events.asm)
-- -- a forward jump, inline text, a 13-byte givepoke, a variable-width
-- pokepic, a far call, a jumpstd -- plus a "command" object, a generic
-- trainer, a Pokemon object, and the three tables that seed a new game.
-- The numbers are made up; only the layouts are Polished's.
--   luajit tests/polished_scripts_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished scripts")
local check, eq = S.check, S.eq

love = require("tests.love_stub")

local Json = require("src.link.Json")
local CacheFormat = require("src.polished.CacheFormat")
local Extractor = require("src.polished.Extractor")
local Opcodes = require("src.polished.Opcodes")
local Image = require("tests.polished_rom_image")

local file = assert(io.open("tools/rom_manifest_polishedcrystal_3_3_0.json", "r"))
local manifest = assert(Json.decode(file:read("*a")))
file:close()
local consts, symbols = manifest.constants, manifest.symbols
local word = Image.word
local rom = Image.new()
rom:plantBlankGraphics(manifest)
rom:plantFontStage(symbols)

local op = {}
for code, info in pairs(Opcodes.fromManifest(manifest)) do op[info.name] = code end

local function index(list, value)
  for i, v in ipairs(list) do if v == value then return i end end
end

-- Plain text: <START>, two letters, then <DONE> (no Huffman run).
local h = manifest.huffman
local A, B = 0x80, 0x81
local function text(...)
  local out = { 0x00, ... }
  out[#out + 1] = h.done
  return out
end

-- ------- one map: header, attributes, blocks, MapScriptHeader

local FREE, FAR = 0x31, 0x32
local town = manifest.maps.NEW_BARK_TOWN
local pointers = symbols.MapGroupPointers
local attributesBank = symbols.NewBarkTown_MapAttributes[1]
rom:put(pointers[1], pointers[2] + (town.group - 1) * 2, { word(0x6000) })
rom:put(pointers[1], 0x6000 + (town.map - 1) * 7, { 1, 0x01, word(0x6000), 0, 0, 0 })
rom:put(attributesBank, 0x6000, { 0, town.height, town.width, FREE, word(0x5000), FREE, word(0x5100), 0 })
rom:put(FREE, 0x5000, { 0xe0 + math.floor((town.width * town.height - 1) / 256),
  (town.width * town.height - 1) % 256 })
rom:put(FREE, 0x5002 + town.width * town.height, { 0xff })

local SCRIPT, COMMAND_TEXT, TRAINER, MON_TEXT = 0x6000, 0x6400, 0x6500, 0x6600
local function object(sprite, kind, sight, pointer, flag)
  return { sprite, 4, 4, 0, 0, 0, 0xf0 + kind, sight, word(pointer), word(flag or 0xffff) }
end
local events = rom:put(FREE, 0x5100, {
  0, 0, 0, 0,                                   -- no scenes, callbacks, warps, coord events
  1, 1, 1, 8, 0, 0,                             -- bg: BGEVENT_JUMPSTD std 0
  4,
  object(1, 0, 0, SCRIPT, 1670),                -- OBJECTTYPE_SCRIPT
  object(2, 5, op.jumptextfaceplayer, COMMAND_TEXT), -- OBJECTTYPE_COMMAND
  object(3, 3, 0, TRAINER),                     -- OBJECTTYPE_GENERICTRAINER
  object(4, 4, 0, MON_TEXT),                    -- OBJECTTYPE_POKEMON
})
check(events < 0x6000, "the planted header fits")

-- The object script.  `iftruefwd` skips the inline text and the jumpstd.
local thisText = text(A, B)
local skipped = 1 + #thisText + 2
local NICK, OT, FARSCRIPT, MOVES, SWAPS = 0x6300, 0x6310, 0x5000, 0x6320, 0x6330
local POINTED = 0x6390 -- the script three loadmems name
local afterJump = rom:put(FREE, SCRIPT, {
  op.checkevent, word(42),
  op.iftruefwd, skipped,
  op.writethistext, thisText,
  op.jumpstd, 0,
})
rom:put(FREE, afterJump, {
  op.givepoke, 44, 0x20 + 2, 5, 0, 1, 0, 1, word(NICK), word(OT), 0x02, 0x06,
  op.farscall, FAR, word(FARSCRIPT),
  op.pokepic, 0,
  op.cry, 25, 0,
  op.applymovement, 2, word(MOVES),
  op.givepoke, 63, 0x01, 5, 7, 1, 0, 0,
  op.gettrainername, 9, 4, 1,
  op.warpfacing, 1, town.group, town.map, 6, 9,
  op.getmonname, 44, 0x20, 0,
  op.giveegg, 152, 0x41,
  op.playmusic, 12,
  op.readvar, 10,
  op.digmod, 5, town.group, town.map,
  op.toggleevent, word(43),
  op.nooryes,
  op.usepaletteswap, word(SWAPS),
  op.loadmem, word(0xd194), FREE,
  op.loadmem, word(0xd195), POINTED % 256,
  op.loadmem, word(0xd196), math.floor(POINTED / 256),
  op["end"],
})
rom:put(FREE, POINTED, { op.closetext, op["end"] })
rom:put(FREE, NICK, { A, B, h.terminator })
rom:put(FREE, OT, { B, h.terminator })
-- step, step, teleport_from, step_dig $48, remove_object
rom:put(FREE, MOVES, { 0x01, 0x02, 0x49, 0x4c, 0x48, 0x48, 0x09 })
-- `paletteswap` rows: x range, y range, palette, outside, inside
local tilesetPals = symbols.TilesetBGPalette
rom:put(FREE, SWAPS, {
  0, 255, 12, 20, 2, 6, 1, 3, 2,                -- a tileset palette, a roof
  4, 9, 0, 255, 3, word(0), word(0x7f00),       -- nothing, a list
  0xff,
})
rom:put(tilesetPals[1], 0x7f00, { word(0x7fff) })
rom:put(FAR, FARSCRIPT, { op["end"] })
rom:put(FREE, COMMAND_TEXT, text(A))
rom:put(FREE, TRAINER, { word(0x0500), 3, 1, word(0x6700), word(0x6710), text(B) })
rom:put(FREE, 0x6700, text(A))
rom:put(FREE, 0x6710, text(B))
rom:put(FREE, MON_TEXT, text(B, A))

-- Std script 0: `end`, in StdScripts' bank.
local std = symbols.StdScripts
rom:put(std[1], std[2], { word(0x7f00) })
rom:put(std[1], 0x7f00, { op["end"] })

-- ------- the new game's tables

local varSprites = symbols.wVariableSprites[2]
local SCENE = 0xda02
rom:put(symbols.InitialEvents[1], symbols.InitialEvents[2], { word(5), word(7), word(0xffff) })
rom:put(symbols.InitialEngineFlags[1], symbols.InitialEngineFlags[2], { word(1), word(0xffff) })
rom:put(symbols.InitialVariableSpritesAndMapScenes[1], symbols.InitialVariableSpritesAndMapScenes[2], {
  word(varSprites + 4), 10, word(SCENE), 1, word(0xffff),
})
rom:put(symbols.MapScenes[1], symbols.MapScenes[2], { town.group, town.map, word(SCENE), 0xff })

-- ------- the run

local written = {}
local extractor = Extractor.new(rom:build(), manifest, nil, manifest.romSha1, {
  lua = function(path, value) written[path] = value end,
  png = function(img, path) written[path] = img end,
  bin = function(path, bytes) written[path] = bytes end,
})
-- The stages this suite is about, in the import's order.
local results = {}
for _, stageKey in ipairs({ "constants", "maps", "stdScripts", "scripts", "initialEvents" }) do
  local stage = CacheFormat.stage(stageKey)
  local ok, result = xpcall(extractor[stage.method], debug.traceback, extractor, results)
  check(ok, stageKey .. " runs on the planted ROM: " .. tostring(result))
  results[stageKey] = ok and result or nil
end

local scripts = written["data/generated/scripts.lua"] or {}
local texts = written["data/generated/text.lua"] or {}
local maps = written["data/generated/maps.lua"] or {}
local map = maps.NEW_BARK_TOWN or { objects = {}, bgEvents = {} }
local key = Opcodes.key

local stdTable = written["data/generated/std_scripts.lua"] or {}
local first = consts.stdScriptOrder[1]
eq(stdTable.byId and stdTable.byId[0], first, "std id 0")
eq(stdTable.scripts and stdTable.scripts[first] and stdTable.scripts[first].key,
  key(std[1], 0x7f00), "std scripts are words in StdScripts' bank")
eq(map.bgEvents[1] and map.bgEvents[1].scriptKey, key(std[1], 0x7f00), "a jumpstd sign runs the std")

local main = scripts[key(FREE, SCRIPT)] or {}
eq(main[1] and main[1].op, "checkevent", "first command")
eq(main[1] and main[1].event, 42, "its event")
eq(main[2] and main[2].script, key(FREE, afterJump), "a forward jump counts from the next command")
eq(main[3] and main[3].op, "writethistext", "inline text")
eq(main[3] and texts[main[3].text], "AB{DONE}", "is decoded")
eq(main[4] and main[4].op, "jumpstd", "and the walk carries on after it")
eq(main[4] and main[4].std, first, "jumpstd names its std")
eq(#main, 4, "jumpstd ends the walk; the jump target is a script of its own")

local branch = scripts[key(FREE, afterJump)] or {}
local give = branch[1] or {}
eq(give.op, "givepoke", "givepoke")
eq(give.species, 300, "dp: the ninth species bit")
eq(give.form, 2, "and the form")
eq(give.nickname, "AB", "a trainer givepoke carries a nickname")
eq(give.otName, "B", "an OT name")
eq(give.otId, 518, "and a big-endian OT id")
eq(branch[2] and branch[2].script, key(FAR, FARSCRIPT), "farscall is bank, then address")
check(scripts[key(FAR, FARSCRIPT)] ~= nil, "and its target is walked")
eq(branch[3] and branch[3].op, "pokepic", "pokepic 0")
eq(branch[3] and #branch[3].args, 1, "is one byte wide")
eq(branch[4] and branch[4].species, 25, "cry with a species is two bytes")
eq(branch[5] and branch[5].object, 2, "applymovement object")
local moves = (scripts.movements or {})[branch[5] and branch[5].movement or ""] or {}
eq(table.concat(moves, ","), "1,2,76,79,72,73", "a movement keeps Crystal's numbers, and remove_object ends it")
-- Crystal's field names, which upstream's Gen 2 VM reads before the raw bytes
local gift = branch[6] or {}
eq(gift.trainer, 0, "a plain gift names its trainer byte")
eq(gift.item, 7, "so its item is not read as one")
eq(give.trainer, 1, "a trainer gift sets it")
eq(give.name, "AB", "and carries the nickname as Crystal's `name`")
local trainerName = branch[7] or {}
eq(trainerName.group, 9, "gettrainername: the class first, as in Crystal (HIKER 39, ANTHONY1 in the ROM)")
eq(trainerName.trainer, 4, "then the member")
eq(trainerName.buffer, 1, "then the buffer")
local warp = branch[8] or {}
eq(warp.group, town.group, "a map_id is a group")
eq(warp.map, town.map, "and a map number, as the VM reads it")
eq(warp.mapName, "NEW_BARK_TOWN", "the constant is mapName")
eq(warp.facing, 1, "warpfacing: facing")
eq(warp.x, 6, "x")
local monName = branch[9] or {}
eq(monName.species, 300, "getmonname: a dp species")
eq(monName.buffer, 0, "then the buffer")
local egg = branch[10] or {}
eq(egg.species, 152, "giveegg species")
eq(egg.level, 1, "an egg has no level byte: EGG_LEVEL")
eq(branch[11] and branch[11].id, 12, "playmusic: id")
eq(branch[12] and branch[12].var, 10, "readvar: var")
eq(branch[4] and branch[4].id, 25, "cry: id is the species")
local dig = branch[13] or {}
eq(dig.warp, 5, "digmod: the warp")
eq(dig.mapName, "NEW_BARK_TOWN", "and the map it is in")
eq(branch[14] and branch[14].event, 43, "toggleevent names its event")
eq(branch[15] and branch[15].op, "nooryes", "nooryes has no operands")
local swaps = branch[16] and branch[16].swaps or {}
eq(#swaps, 2, "usepaletteswap: rows up to -1")
local swap = swaps[1] or {}
eq(swap.y and swap.y[2], 20, "their ranges")
eq(swap.palette, 2, "the palette they change")
eq(swap.outside and swap.outside.bg, 6, "to a tileset palette outside")
eq(swap.inside and swap.inside.roof, 3, "to a map group's roof inside")
eq(swaps[2] and swaps[2].outside, nil, "a null side changes nothing")
local list = swaps[2] and swaps[2].inside and swaps[2].inside.palettes or {}
eq(#list, 8, "a list is four times of day, plain and overcast")
eq(list[1] and list[1][1] and list[1][1][1], 255, "in RGB")
local pointed = scripts[key(FREE, POINTED)] or {}
eq(pointed[1] and pointed[1].op, "closetext", "the script three loadmems point at is read too")
eq(branch[20] and branch[20].op, "end", "end")

local objects = map.objects
eq(objects[1] and objects[1].scriptKey, key(FREE, SCRIPT), "a script object runs its script")
eq(objects[1] and objects[1].timeOfDay, 0xff, "the time nibble's $f is every time of day")
local command = objects[2] and objects[2].command or {}
eq(command.op, "jumptextfaceplayer", "a command object's sight byte is the command")
eq(texts[command.text or ""], "A{DONE}", "its pointer is the operand")
local trainer = objects[3] and objects[3].trainer or {}
eq(trainer.eventFlag, 0x0500, "generic trainer flag")
eq(trainer.class, 3, "class")
eq(texts[trainer.seenText or ""], "A{DONE}", "seen text")
eq(texts[trainer.afterText or ""], "B{DONE}", "the after-battle text follows the header")
eq(objects[3] and objects[3].scriptKey, nil, "a generic trainer has no script")
eq(texts[objects[4] and objects[4].text or ""], "BA{DONE}", "a Pokemon object's pointer is its text")

local initial = written["data/generated/initial_events.lua"] or {}
eq(#(initial.flags or {}), 2, "initial events end at $ffff")
eq(initial.flags and initial.flags[2], 7, "in order")
eq(#(initial.engineFlags or {}), 1, "one engine flag")
local sprite = (initial.sprites or {})[1] or {}
eq(sprite.slot, 4, "an address in wVariableSprites is a variable sprite")
eq(sprite.sprite, consts.spriteOrder[11], "and its value a sprite id")
local scene = (initial.scenes or {})[1] or {}
eq(scene.scene, 1, "any other address is a scene")
eq(scene.maps and scene.maps[1], "NEW_BARK_TOWN", "named through MapScenes")

check(index(consts.stdScriptOrder, first) == 1, "std order starts at id 0")
S.finish()
