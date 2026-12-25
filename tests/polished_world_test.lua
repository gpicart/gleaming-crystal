-- Polished Crystal world stages (phase 1, PR 3): src/polished/World.lua.
-- ROM-free: a blank 2 MiB image with a handful of hand-built structures
-- planted where the manifest's symbols say they live -- one map header, its
-- attributes, LZ blocks and MapScriptHeader, two connections, one special
-- palette rule and one sprite sheet -- in the layouts of
-- macros/scripts/maps.asm, data/maps/*.asm and data/sprites/sprites.asm.
-- The numbers are made up; only the layout is Polished's.
--   luajit tests/polished_world_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished world")
local check, eq = S.check, S.eq

love = require("tests.love_stub")

local Json = require("src.link.Json")
local Extractor = require("src.polished.Extractor")

local file = assert(io.open("tools/rom_manifest_polishedcrystal_3_3_0.json", "r"))
local manifest = assert(Json.decode(file:read("*a")))
file:close()
local consts = manifest.constants
local symbols = manifest.symbols

-- ------- building the image

local Image = require("tests.polished_rom_image")
local word = Image.word
local rom = Image.new()
local function put(bank, address, bytes) return rom:put(bank, address, bytes) end

local function index(list, value)
  for i, v in ipairs(list) do if v == value then return i end end
end

local FREE = 0x31 -- no symbol of the manifest lives in this bank
local town = manifest.maps.NEW_BARK_TOWN
local west = manifest.maps.ROUTE_29
local east = manifest.maps.ROUTE_27
local W, H = town.width, town.height

-- The map header: MapGroupPointers[group - 1] -> the group's first header,
-- seven bytes each (tileset, sign|environment, dw attributes, landmark,
-- music, phone|palette).
local pointers = symbols.MapGroupPointers
local attributesBank = symbols.NewBarkTown_MapAttributes[1]
local headers, attributes = 0x6000, 0x6000
put(pointers[1], pointers[2] + (town.group - 1) * 2, { word(headers) })
put(pointers[1], headers + (town.map - 1) * 7, {
  1,             -- tileset id 1
  0x20,          -- sign 2, environment 0 (TOWN)
  word(attributes),
  0x05, 0x07,    -- landmark, music
  0x1b,          -- phone nibble 1 (no service), palette 3 | IN_DARKNESS
})

-- Attributes: border, height, width, dba blocks, dba MapScriptHeader,
-- connection flags (WEST | EAST), then one 12-byte connection per flag.
local blocks, events = 0x5000, 0x6000
put(attributesBank, attributes, {
  0x05, H, W, FREE, word(blocks), FREE, word(events), 0x03,
  -- west: Route 29, offset 0 (x = 0, y = 0 * -2)
  west.group, west.map, 0, 0, 0, 0, H + 3, west.width, 0, west.width * 2 - 1, 0, 0,
  -- east: Route 27, offset 2 (y = 2 * -2 = -4)
  east.group, east.map, 0, 0, 0, 0, H + 1, east.width, 0xfc, 0, 0, 0,
})

-- Blocks: one long "data" command (111 000 0l llllllll) of W * H literal
-- bytes, the end marker, and two bytes past it that must not be read.
local literal = { 0xe0 + math.floor((W * H - 1) / 256), (W * H - 1) % 256 }
for i = 0, W * H - 1 do literal[#literal + 1] = i % 7 end
literal[#literal + 1] = 0xff
put(FREE, blocks, literal)

-- MapScriptHeader: scenes, callbacks, warps, coord events, bg events,
-- objects, each a count and its rows.
local conditional = 0x6200
local spriteRival = index(consts.spriteOrder, "SPRITE_RIVAL") - 1
local monIcon = consts.world.spriteMonIcon
local header = {
  1, word(0x4321),                          -- scene 0
  1, 1, word(0x4444),                       -- callback MAPCALLBACK_NEWMAP
  1, 3, 6, 1, town.group, town.map,          -- warp at x 6, y 3
  1, 0, 8, 1, word(0x4567),                 -- coord event at x 1, y 8
  4,
  8, 8, 7, word(0x4520),                    -- BGEVENT_JUMPTEXT
  2, 3, consts.world.bgEventItem + 25, word(243), -- hidden item 25
  9, 9, 6, word(conditional),               -- BGEVENT_IFNOTSET
  4, 4, 8, 1, 0,                            -- BGEVENT_JUMPSTD std 1
  2,
  -- object_event 3, 2, SPRITE_RIVAL, movement 2, radius 1/2, PAL_NPC 1,
  -- every time, OBJECTTYPE_SCRIPT, sight 0, script, event flag
  spriteRival, 2 + 4, 3 + 4, 2, 0x12, 1, 0xf0, 0, word(0x419a), word(1670),
  -- a pokemon_event: species 300 (low byte 44, ninth bit in the sight
  -- byte's bit 5), form 2, no flag
  monIcon, 5 + 4, 7 + 4, 2, 44, 0, 0x34, 0x20 + 2, word(0x4600), word(0xffff),
}
put(FREE, events, header)
put(FREE, conditional, { word(0x0123) })

-- One special palette rule per selector and the end byte.  After the
-- operand, one byte: type << 6 | first slot << 3 | count - 1.
local special = symbols.SpecialBGPalettes
local pokeCenter = symbols.PokeCenterSpecialCase
put(special[1], special[2], {
  3, 14, 0xc0, word(pokeCenter[2]),          -- tileset 14: routine
  1, town.group, town.map, 0x06, word(0x7000), -- map: seven palettes
  2, 0x26, 0x59, word(0x7100),               -- landmark: slots 4-5, by time of day
  4, 0x88, word(0x7200),                     -- overcast: slot 2, by time and weather
  5, 0x18, word(symbols.wBGPals1[2] + 16),   -- darkness: slot 4 copies slot 3
  0,
})

-- SPRITE_CHRIS's header and a sheet of 384 zero bytes (a long "zero"
-- command, 111 011 01 $7f = $17f + 1).
local sprites = symbols.SpriteHeaders
put(sprites[1], sprites[2], { word(0x5800), FREE, 0x00 })
put(FREE, 0x5800, { 0xed, 0x7f, 0xff })

-- GetDecorationData (ld hl, table / ld bc, 6 / rst $18 / ret) and a table
-- of three rows behind it, then a row whose type byte is not a decoration
-- type; the stage finds the table through the code.
put(FREE, 0x6800, { 0x21, word(0x6810), 0x01, 0x06, 0x00, 0xdf, 0xc9 })
put(FREE, 0x6810, {
  1, 0, 0, word(0), 0,         -- 0: CANCEL
  1, 1, 2, word(0), 0,         -- 1: PUT IT AWAY (bed)
  2, 0x13, 1, word(0x225), 0x83, -- 2: a bed, block $83
  0x82, 0x10, 0xa2, 0xa4, 0xab, 0x53, -- not a row
})

rom:plantBlankGraphics(manifest)
rom:plantFontStage(symbols)

-- ------- the run

local written = {}
local writer = {
  lua = function(path, value) written[path] = value end,
  png = function(img, path) written[path] = img end,
  bin = function(path, bytes) written[path] = bytes end,
}
local extractor = Extractor.new(rom:build(), manifest, nil, manifest.romSha1, writer)
local ok, err = xpcall(extractor.run, debug.traceback, extractor)
check(ok, "the planted ROM runs to the end: " .. tostring(err))

local maps = written["data/generated/maps.lua"] or {}
local count = 0
for _ in pairs(maps) do count = count + 1 end
eq(count, 1, "only the planted map has a header")
eq(#(extractor.skippedMaps or {}), #consts.mapOrder - 1, "the others are counted as skipped")

local map = maps.NEW_BARK_TOWN or {}
eq(map.width, W, "width from the attributes")
eq(map.borderBlock, 5, "border block")
eq(map.tileset, consts.tilesetOrder[1], "tileset ids are 1-based")
eq(map.environment, "TOWN", "environment from the low bits")
eq(map.sign, consts.signOrder[3], "sign from the high nibble")
eq(map.landmark, 5, "landmark")
eq(map.music, 7, "music")
eq(map.phoneService, false, "a phone nibble blocks calls")
eq(map.palette, consts.paletteOrder[4], "palette from the low three bits")
eq(map.inDarkness, true, "IN_DARKNESS is bit 3")
eq(#(map.blocks or {}), W * H, "blocks trimmed to width x height")
eq(map.blocks and map.blocks[W * H], (W * H - 1) % 7, "the last block")

local conn = map.connections or {}
eq(conn.west and conn.west.mapId, "ROUTE_29", "west connection")
eq(conn.east and conn.east.mapId, "ROUTE_27", "east connection")
eq(conn.east and conn.east.offset, 2, "east offset from its y")
eq(conn.north, nil, "no north flag, no north connection")

eq(map.sceneScripts and map.sceneScripts[0] and map.sceneScripts[0].script, 0x4321,
  "scene scripts are two bytes")
local callback = (map.callbacks or {})[1] or {}
eq(callback.callback, "MAPCALLBACK_NEWMAP", "callback type")
eq(callback.script, 0x4444, "callback script")
local warp = (map.warps or {})[1] or {}
eq(warp.x, 6, "warp x after y")
eq(warp.destMap, "NEW_BARK_TOWN", "warp destination")
local coord = (map.coordEvents or {})[1] or {}
eq(coord.script, 0x4567, "coord events are five bytes")
eq(coord.x, 1, "coord x")

local bg = map.bgEvents or {}
eq(bg[1] and bg[1].event, "BGEVENT_JUMPTEXT", "jumptext sign")
eq(bg[1] and bg[1].script, 0x4520, "its text")
eq(bg[2] and bg[2].item, 25, "a hidden item rides in the type byte")
eq(bg[2] and bg[2].eventFlag, 243, "and its flag in the word")
eq(bg[3] and bg[3].eventFlag, 0x0123, "a conditional sign reads its flag")
eq(bg[3] and bg[3].script, conditional + 2, "and runs the script right after it")
eq(bg[4] and bg[4].stdScript, consts.stdScriptNames[2], "jumpstd names its std script")

local objects = map.objects or {}
eq(#objects, 2, "two objects")
local rival = objects[1] or {}
eq(rival.sprite, "SPRITE_RIVAL", "sprite id")
eq(rival.x, 3, "x minus 4")
eq(rival.y, 2, "y minus 4")
eq(rival.radius and rival.radius.y, 1, "radius y")
eq(rival.paletteId, 0, "PAL_NPC_* is PAL_OW_* + 1")
eq(rival.timeOfDay, 0xff, "time of day mask")
eq(rival.eventFlag, 1670, "event flag")
local mon = objects[2] or {}
eq(mon.monIcon and mon.monIcon.species, 300, "a mon icon's species has nine bits")
eq(mon.monIcon and mon.monIcon.form, 2, "and a form")
eq(mon.paletteId, nil, "palette 0 keeps the sheet's")
eq(mon.eventFlag, nil, "flag -1 is no flag")
local headerLength = 0
for _, b in ipairs(header) do headerLength = headerLength + (type(b) == "table" and 2 or 1) end
eq(map.objectEventsAddr, events + headerLength - 2 * consts.world.objectEventSize,
  "objectEventsAddr points past the count")

local palettes = written["data/generated/palettes.lua"] or {}
local rules = palettes.special or {}
eq(#rules, 5, "the rules end at the zero byte")
eq(rules[1] and rules[1].routine, "PokeCenterSpecialCase", "a routine rule names its routine")
eq(rules[1] and rules[1].tileset, consts.tilesetOrder[14], "tileset selector")
eq(rules[2] and rules[2].mapId, "NEW_BARK_TOWN", "map selector")
eq(#((palettes.specialSources or {})[rules[2] and rules[2].source or ""] or {}), 7,
  "a single rule loads seven palettes")
eq(rules[3] and rules[3].landmark, 0x26, "landmark selector")
local byTime = (palettes.specialSources or {})[rules[3] and rules[3].source or ""] or {}
eq(byTime.EVE and #byTime.EVE, 2, "a time-of-day rule has its count of palettes per time")
eq(rules[3] and rules[3].first, 4, "and lays them from its first slot, 1-based")
eq(rules[4] and rules[4].type, "timeWeather", "type from the top two bits")
eq(rules[5] and rules[5].selector, "darkness", "a selector with no operand")
eq(rules[5] and rules[5].copyOf, 3, "a word in wBGPals1 copies another slot")

local sheet = (written["data/generated/sprites.lua"] or {}).SPRITE_CHRIS or {}
eq(sheet.frames, 6, "a 384-byte sheet is six frames")
eq(sheet.spriteType, "WALKING_SPRITE", "type from the top two bits")
eq(sheet.palette, "PAL_OW_RED", "palette from the rest")
check(written["assets/generated/sprites/chris.png"] ~= nil, "the sheet is written")

local decorations = written["data/generated/decorations.lua"] or {}
local decoRows = decorations.rows or {}
eq(decorations.source, ("ROM:DecorationAttributes %02x:6810"):format(FREE), "the table is found through its reader")
check(decoRows[0] ~= nil and decoRows[2] ~= nil and decoRows[3] == nil,
  "three rows, from 0, and the stray bytes are not one")
eq(decoRows[2] and decoRows[2].sprite, 0x83, "a row's block byte")
eq(decoRows[2] and decoRows[2].flag, 0x225, "its event flag")
eq(decoRows[2] and decoRows[2].command, 1, "its command")

local roofs = written["data/generated/roofs.lua"] or {}
eq(roofs.roofs and roofs.roofs.NEW_BARK and roofs.roofs.NEW_BARK.index, 0, "roofs by name")

S.finish()
