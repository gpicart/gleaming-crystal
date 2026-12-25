-- Polished Crystal extractor plumbing (phase 1, PR 2).
-- ROM-free: runs src/polished/Extractor.lua over a blank 2 MiB image with
-- the real manifest and a writer that keeps files in memory.  What it checks
-- is the shape -- which stages run, which files each leaves, how a partial
-- import reports itself -- not the data, which needs the player's ROM.
--   luajit tests/polished_extractor_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished extractor")
local check, eq = S.check, S.eq

love = require("tests.love_stub")

local Json = require("src.link.Json")
local CacheFormat = require("src.polished.CacheFormat")
local Extractor = require("src.polished.Extractor")

local file = assert(io.open("tools/rom_manifest_polishedcrystal_3_3_0.json", "r"))
local manifest = assert(Json.decode(file:read("*a")))
file:close()

-- ------- 1. the stage plan

local keys, seen = {}, {}
for _, stage in ipairs(CacheFormat.STAGES) do
  check(not seen[stage.key], "stage key " .. stage.key .. " is unique")
  seen[stage.key] = true
  keys[#keys + 1] = stage.key
  if stage.method then
    check(type(Extractor[stage.method]) == "function",
      "stage " .. stage.key .. " names a method the extractor has")
  end
end
eq(keys[1], "constants", "constants run first")
check(#CacheFormat.REQUIRED_FILES > 0, "the cache has required files")
eq(CacheFormat.stage("text").method, "extractText", "stage() finds a stage by key")

-- ------- 2. a run over a blank ROM

-- Blank, except for a valid LZ stream where the battle extras live (512
-- zeros) and an empty one at every other compressed graphic.
local Image = require("tests.polished_rom_image")
local image = Image.new()
image:plantBlankGraphics(manifest)
image:plantFontStage(manifest.symbols)
-- The first row of FontNormal's male sign, female sign and the star.
local fontAt, starAt = manifest.symbols.FontNormal, manifest.symbols.ShinyIconGFX
image:put(fontAt[1], fontAt[2] + 0x3e * 8, { 0x3c })
image:put(fontAt[1], fontAt[2] + 0x3f * 8, { 0x18 })
image:put(starAt[1], starAt[2], { 0x81, 0x42 })
local rom = image:build()

local written = {}
local writer = {
  lua = function(path, value) written[path] = value end,
  png = function(image2, path) written[path] = image2 end,
  bin = function(path, bytes) written[path] = bytes end,
}
local steps, last = 0, nil
local extractor = Extractor.new(rom, manifest, function(progress, total, stage)
  steps = steps + 1
  last = { progress = progress, total = total, stage = stage }
end, manifest.romSha1, writer)

eq(extractor.edition, "polished", "the extractor runs Polished's paths")
local ok, err = pcall(extractor.run, extractor)
check(ok, "a blank ROM runs to the end: " .. tostring(err))

local implemented = 0
for _, stage in ipairs(CacheFormat.STAGES) do
  if stage.method then
    implemented = implemented + 1
    for _, path in ipairs(stage.files or {}) do
      check(written[path] ~= nil, stage.key .. " writes " .. path)
    end
  end
end
eq(extractor.stagesDone, implemented, "every stage with a method ran")
eq(extractor.stageTotal, #CacheFormat.STAGES, "out of every planned stage")
eq(extractor.partial, implemented < #CacheFormat.STAGES, "partial until all exist")
eq(last and last.progress, last and last.total, "the progress bar ends full")

local constants = written["data/generated/constants.lua"] or {}
eq(constants.engine, "polished", "constants say whose they are")
local layout = constants.species or {}
eq(#(constants.formRows or {}), (layout.numCosmeticForms or 0) + (layout.numVariantForms or 0),
  "one form row per cosmetic and variant form")
local names = written["data/generated/names.lua"] or {}
eq(type(names.pokemon), "table", "names carries the species names")
local font = written["data/generated/font.lua"] or {}
eq(font.mainBase, 0x80, "fonts load at 'A'")
eq(#(font.fonts or {}), 8, "eight fonts")

-- _LoadFontsBattleExtra puts three tiles of its own before BattleExtrasGFX,
-- so the bars start where the charmap says ($62).
local extras = extractor:battleExtraBytes()
eq(#extras, 32 * 16, "the battle extras fill 32 tiles")
eq(extras[1] .. " " .. extras[2], "0 60", "the male sign is dark")
eq(extras[17] .. " " .. extras[18], "24 0", "the female sign is light")
eq(extras[33] .. " " .. extras[34], "129 66", "the shiny star comes as it is")
local record = (written["data/generated/menu_gfx.lua"] or {}).graphics.BattleExtrasGFX
eq(record.tiles, 32, "the battle's sheet has the same 32 tiles")

S.finish()
