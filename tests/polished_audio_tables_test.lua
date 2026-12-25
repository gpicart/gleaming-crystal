-- Movie:extractAudio's tables (src/polished/Movie.lua) in 3.3.0's layouts:
-- Music and Cries with a bank for each row, SFX with one for the section,
-- five-byte PokemonCries rows, and the banks gathered into programs.bin.
-- ROM-free: the tables are planted in a blank image.
--   luajit tests/polished_audio_tables_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished audio tables")
local check, eq = S.check, S.eq

love = require("tests.love_stub")

local Json = require("src.link.Json")
local Rom = require("src.import.Rom")
local Movie = require("src.polished.Movie")
local Image = require("tests.polished_rom_image")

local word = Image.word

local function readManifest()
  local file = assert(io.open("tools/rom_manifest_polishedcrystal_3_3_0.json", "r"))
  local manifest = assert(Json.decode(file:read("*a")))
  file:close()
  return manifest
end

-- Banks no table of the manifest's own names, so each one found in the
-- result came from a row.
local SONG_BANK, CRY_BANK, OTHER_CRY_BANK = 0x51, 0x52, 0x53

local function plant(manifest)
  local rom = Image.new()
  local function put(label, offset, bytes)
    local at = assert(manifest.symbols[label], label)
    rom:put(at[1], at[2] + offset, bytes)
  end
  put("Music", 3, { SONG_BANK, word(0x4100) })
  put("SFX", 2, { word(0x4200) })
  put("Cries", 0, { CRY_BANK, word(0x4300) })
  put("Cries", 2 * 3, { OTHER_CRY_BANK, word(0x4400) })
  -- Bulbasaur: the third cry; Ivysaur: the first, with a negative pitch.
  put("PokemonCries", 0, { 2, word(0x80), word(0x181), 0, word(0x10000 - 81), word(0x100) })
  rom:put(SONG_BANK, 0x4000, { 0xAB })
  return rom:build()
end

local function extract(manifest, data)
  local written = {}
  local extractor = setmetatable({
    manifest = manifest,
    symbols = manifest.symbols,
    rom = Rom.new(data),
    beginStage = function() end,
    tick = function() end,
    symbol = function(_, label)
      local at = assert(manifest.symbols[label], label)
      return { bank = at[1], address = at[2] }
    end,
    write = function() end,
    writer = { bin = function(path, bytes) written[path] = bytes end },
  }, { __index = Movie })
  return extractor:extractAudio({ maps = {} }), written
end

local manifest = readManifest()
local audio, written = extract(manifest, plant(manifest))
local consts = manifest.constants

local function place(row) return ("%02x:%04x"):format(row.bank, row.address) end

eq(place(audio.songs[consts.musicOrder[2]]), "51:4100", "a song's row carries its bank")
eq(place(audio.cryHeaders[consts.cryOrder[1]]), "52:4300", "so does a cry's")
eq(place(audio.cryHeaders[consts.cryOrder[3]]), "53:4400", "and two cries can sit in two banks")
eq(place(audio.sfx[consts.sfxOrder[2]]), ("%02x:4200"):format(manifest.symbols[consts.sfxOrder[1]][1]),
  "an effect sits in the section's bank")

local bulba, ivy = audio.cries.BULBASAUR, audio.cries.IVYSAUR
eq(bulba.cry .. "/" .. bulba.pitch .. "/" .. bulba.length, consts.cryOrder[3] .. "/128/385",
  "a species' row: cry, pitch, length")
eq(ivy.cry .. "/" .. ivy.pitch .. "/" .. ivy.length, consts.cryOrder[1] .. "/-81/256",
  "the next row is five bytes on, and its pitch is signed")
eq(audio.cries.EGG, nil, "the egg has no cry")

local at
for i, bank in ipairs(audio.bankOrder) do if bank == SONG_BANK then at = i end end
check(at ~= nil, "a song's bank is gathered")
local programs = written[audio.programFile]
eq(#programs, #audio.bankOrder * 0x4000, "programs.bin holds every bank whole")
eq(programs:byte((at - 1) * 0x4000 + 1), 0xAB, "in bankOrder's order")

S.finish()
