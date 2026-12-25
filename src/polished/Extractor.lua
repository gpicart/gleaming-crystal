-- Polished Crystal 3.3.0 extractor (phase 1, docs/dev/phase1-plan.md).
--
-- Same shape as src/import/RomExtractorGen2.lua -- new(rom, manifest,
-- progress, sha1) and run() -- and built on it: the instance inherits Gold /
-- Crystal's primitives through the metatable (Rom reads, LZ3, 2bpp, colours)
-- and replaces every stage whose format Polished changed.  Stages are never
-- inherited: each one listed in CacheFormat.STAGES is written here, and the
-- ones not written yet are counted, so a phase-1 import can stop short and
-- say how far it got.
--
-- Inherited primitives and their edition branches.  RomExtractorGen2 picks
-- Crystal's behaviour with `self.edition == "crystal"`; this sets
-- `edition = "polished"`, so every such branch takes GOLD's path.  The ones
-- that matter, checked against polishedcrystal v3.3.0:
--   * picBank / palMapBank: not used.  Polished reads pics through
--     PokemonPicPointers (`dbas`, real banks) and tileset palette maps
--     through its own Tilesets rows; the stages here never call them.
--   * decodeGen2Text: not used; text goes through HuffmanText.
--   * symbol, color, colors, write2bpp: no edition branch, safe to inherit.
--   * decompressLz3Symbol: replaced.  Polished's LZ writes more bytes for
--     two commands than pokecrystal's (src/polished/Lz.lua), and every
--     inherited caller of Rom.decompressLz3 is a stage this file rewrites.
--
-- Neutral: siblings load relative to this package, the cache writer comes in
-- as a parameter, and nothing here touches GameVersion or the Crystal code
-- paths, so it runs as is inside the cart.

local PACKAGE = (...):match("^(.-)[^%.]+$") or ""
local Base = require("src.import.RomExtractorGen2")
local ImageWriter = require("src.import.ImageWriter")
local LuaWriter = require("src.import.LuaWriter")
local CacheFormat = require(PACKAGE .. "CacheFormat")
local HuffmanText = require(PACKAGE .. "HuffmanText")
local Lz = require(PACKAGE .. "Lz")
local World = require(PACKAGE .. "World")
local Scripts = require(PACKAGE .. "Scripts")
local Pokemon = require(PACKAGE .. "Pokemon")
local Moves = require(PACKAGE .. "Moves")
local Items = require(PACKAGE .. "Items")
local Encounters = require(PACKAGE .. "Encounters")
local Trainers = require(PACKAGE .. "Trainers")
local Dex = require(PACKAGE .. "Dex")
local Graphics = require(PACKAGE .. "Graphics")
local Movie = require(PACKAGE .. "Movie")
local Events = require(PACKAGE .. "Events")
local BattleAnims = require(PACKAGE .. "BattleAnims")
local CableCar = require(PACKAGE .. "CableCar")

local Extractor = setmetatable({}, { __index = Base })
Extractor.__index = Extractor

-- The world stages (palettes, tilesets, maps and roofs, sprites), the
-- script stages (std scripts, map scripts and texts with the phone tables,
-- initial events) and the data stages (Pokemon, moves and type chart, items,
-- marts, encounters, trainers, Pokedex, landmarks, icons), and the rest
-- (title, intro, credits, the graphics catalogue, audio, stubs).
for _, mixin in ipairs({ World, Scripts, Pokemon, Moves, Items, Encounters, Trainers, Dex,
    Graphics, Movie, Events, BattleAnims.Stage, CableCar }) do
  for name, method in pairs(mixin) do Extractor[name] = method end
end

-- The default writer: the same CacheFs-backed writers RomExtractorGen2 uses.
-- A mod passes its own (mod.cache) instead.
local DEFAULT_WRITER = {
  lua = function(path, value) LuaWriter.write(path, value) end,
  png = function(image, path) ImageWriter.save(image, path) end,
  bin = function(path, bytes)
    local ok, err = require("src.import.CacheFs").write(path, bytes)
    if not ok then error("could not write " .. path .. ": " .. tostring(err)) end
  end,
}

function Extractor.new(romData, manifest, progress, romSha1, writer)
  local self = Base.new(romData, manifest, progress, romSha1)
  setmetatable(self, Extractor)
  self.edition = "polished"
  self.opcodes = nil -- Polished's own table arrives with the scripts stage
  self.writer = writer or DEFAULT_WRITER
  self.stageTotal = #CacheFormat.STAGES
  self.stagesDone = 0
  local h = manifest.huffman
  self.text = HuffmanText.new({
    byte = function(bank, address) return self.rom:byte(bank, address) end,
    huffman = h,
    charmap = manifest.charmap,
    textCommands = manifest.textCommands,
    contexts = self.symbols.HuffmanContexts,
    trees = self.symbols.HuffmanTrees,
    pairs = self.symbols.HuffmanPairs,
    ngrams = self.symbols.NgramStrings,
  })
  return self
end

-- ---------------------------------------------------------------- plumbing

function Extractor:write(name, value)
  self.writer.lua("data/generated/" .. name .. ".lua", value)
end

function Extractor:save(image, relative)
  self.writer.png(image, "assets/generated/" .. relative)
end

local TRACE = os.getenv("POKEPORT_IMPORT_TRACE") == "1"

function Extractor:beginStage(name)
  self.stage = self.stage + 1
  if TRACE then
    io.write(("[polished import] %d/%d %s\n"):format(self.stage, self.stageTotal, name))
    io.flush()
  end
  if self.progress then self.progress(self.stage - 1, self.stageTotal, name, 0, 1) end
end

function Extractor:tick(name, current, total)
  if self.progress then
    self.progress(self.stage - 1 + current / total, self.stageTotal, name, current, total)
  end
end

-- Runs every stage this extractor implements, in CacheFormat.STAGES order.
-- Returns the stage results by key.  Afterwards `stagesDone` / `stageTotal`
-- say how much of the cache exists, and `partial` is true until every stage
-- is written (the caller must not publish a partial cache as ready).
function Extractor:run()
  local results = {}
  for _, stage in ipairs(CacheFormat.STAGES) do
    local method = stage.method and self[stage.method]
    if method then
      results[stage.key] = method(self, results)
      self.stagesDone = self.stagesDone + 1
    else
      -- Not written yet: keep the progress bar honest and move on.
      self.stage = self.stage + 1
    end
  end
  self.partial = self.stagesDone < self.stageTotal
  if self.progress then
    self.progress(self.stageTotal, self.stageTotal,
      self.partial and "Partial" or "Ready", 1, 1)
  end
  return results
end

-- Graphics are compressed with Polished's LZ variant.  The stream ends at
-- its $ff, so reading to the end of the bank is safe (RomExtractorGen2 does
-- the same).
function Extractor:decompressLz3Symbol(label)
  local at = self:symbol(label)
  return Lz.decompress(self.rom:bytes(at.bank, at.address, 0x8000 - at.address))
end

-- ---------------------------------------------------------------- constants

local function copy(value)
  if type(value) ~= "table" then return value end
  local out = {}
  for k, v in pairs(value) do out[k] = copy(v) end
  return out
end

function Extractor:extractConstants()
  self:beginStage("Game constants")
  local data = copy(self.manifest.constants)
  data.generation = 2
  data.engine = "polished"
  -- The cosmetic and variant form rows, read from the ROM: row n of every
  -- "species + variants" table past EGG is the (species, form) pair in
  -- CosmeticSpeciesAndFormTable, which VariantSpeciesAndFormTable continues.
  -- Each entry is `dp species, form`: species low byte, then the ext-species
  -- bit (the species' high bit) and five form bits.
  local layout = data.species
  local count = layout.numCosmeticForms + layout.numVariantForms
  local at = self:symbol("CosmeticSpeciesAndFormTable")
  local rows = {}
  for i = 0, count - 1 do
    local low = self.rom:byte(at.bank, at.address + i * 2)
    local high = self.rom:byte(at.bank, at.address + i * 2 + 1)
    local ext = math.floor(high / 2 ^ layout.extSpeciesBit) % 2
    rows[#rows + 1] = {
      index = layout.firstCosmeticFormIndex + i,
      species = low + ext * 256,
      form = high % (layout.formMask + 1),
    }
  end
  data.formRows = rows
  self:write("constants", data)
  self:tick("Game constants", 1, 1)
  return data
end

-- ---------------------------------------------------------------- fonts

-- 1bpp tiles as black ink on transparency, 16 tiles to a row.
local function inkFrom1bpp(bytes, tiles, perRow)
  perRow = perRow or 16
  local rows = math.ceil(tiles / perRow)
  local image = ImageWriter.blank(perRow * 8, rows * 8, 0, 0, 0, 0)
  for tile = 0, tiles - 1 do
    local tx, ty = tile % perRow * 8, math.floor(tile / perRow) * 8
    for y = 0, 7 do
      local row = bytes[tile * 8 + y + 1] or 0
      for x = 0, 7 do
        if math.floor(row / 2 ^ (7 - x)) % 2 == 1 then
          image:setPixel(tx + x, ty + y, 0, 0, 0, 1)
        end
      end
    end
  end
  return image
end

-- 2bpp tiles as ink: every pixel with either plane set prints.  Polished's
-- battle extras draw the HP and EXP bar fills in the lightest shade, so the
-- Crystal rule (only the darker two) leaves holes in the bars.
local function inkFrom2bpp(bytes, tiles, perRow)
  perRow = perRow or 16
  local rows = math.ceil(tiles / perRow)
  local shaded = ImageWriter.decode2bpp(bytes, perRow * 8, rows * 8)
  local image = ImageWriter.blank(perRow * 8, rows * 8, 0, 0, 0, 0)
  for y = 0, rows * 8 - 1 do
    for x = 0, perRow * 8 - 1 do
      if shaded:getPixel(x, y) < 0.95 then image:setPixel(x, y, 0, 0, 0, 1) end
    end
  end
  return image
end

-- In the order of the options menu's font list (LoadStandardFont's table).
-- gfx/font.asm FontTiles: NUM_FONTS fonts of 114 1bpp tiles, loaded from
-- tile 'A' ($80) by _LoadStandardFont; FontCommon's 6 tiles go at '↑' ($f2)
-- and the chosen frame's TEXTBOX_FRAME_TILES (8) at '┌' ($f8)
-- (engine/gfx/load_font.asm).
local FONT_GLYPHS = 114
local FONT_BASE = 0x80
local COMMON_TILES = 6
local COMMON_BASE = 0xf2
local FRAME_TILES = 8
local NUM_FRAMES = 20
local FRAME_BASE = 0xf8
local BATTLE_EXTRA_TILES = 32
local FONT_NAMES = {
  "FontNormal", "FontNarrow", "FontBold", "FontItalic",
  "FontSerif", "FontChicago", "FontMICR", "FontUnown",
}

function Extractor:read1bpp(label, tiles, offsetTiles)
  local at = self:symbol(label)
  return self.rom:bytes(at.bank, at.address + (offsetTiles or 0) * 8, tiles * 8)
end

function Extractor:extractFont()
  self:beginStage("Fonts")
  local common = self:read1bpp("FontCommon", COMMON_TILES)
  local frames = self:read1bpp("Frames", NUM_FRAMES * FRAME_TILES)
  local images = {}
  for index, label in ipairs(FONT_NAMES) do
    -- One sheet per font in the options menu, laid out like the VRAM page
    -- from $80: the font's glyphs, then FontCommon, then frame 1.
    local bytes = self:read1bpp(label, FONT_GLYPHS)
    for i, b in ipairs(common) do bytes[FONT_GLYPHS * 8 + i] = b end
    for i = 1, FRAME_TILES * 8 do bytes[(FONT_GLYPHS + COMMON_TILES) * 8 + i] = frames[i] end
    local name = label:gsub("^Font", ""):lower()
    local path = index == 1 and "fonts/font.png" or ("fonts/font_" .. name .. ".png")
    self:save(inkFrom1bpp(bytes, 128), path)
    images[#images + 1] = { name = name, image = "assets/generated/" .. path }
    self:tick("Fonts", index, #FONT_NAMES + 2)
  end
  self:save(inkFrom1bpp(frames, NUM_FRAMES * FRAME_TILES, FRAME_TILES), "fonts/frames.png")

  -- _LoadFontsBattleExtra: 32 tiles from BATTLEEXTRA_GFX_START ($5f), the
  -- gender signs, the shiny star, and the HP and EXP bars (Graphics.lua).
  self:save(inkFrom2bpp(self:battleExtraBytes(), BATTLE_EXTRA_TILES), "fonts/font_battle_extra.png")
  self:tick("Fonts", #FONT_NAMES + 2, #FONT_NAMES + 2)

  -- SignPals (engine/events/map_name_sign.asm): one palette per SIGN_*, the
  -- map name sign's PAL_BG_TEXT, in signOrder (phase 8, PR 1).
  local signPals = {}
  local signOrder = (self.manifest.constants or {}).signOrder or {}
  local okSign, signAt = pcall(self.symbol, self, "SignPals")
  if okSign and signAt then
    for index, name in ipairs(signOrder) do
      signPals[name] = self:colors(signAt.bank, signAt.address + (index - 1) * 8, 4)
    end
  end

  local data = {
    generation = 2,
    engine = "polished",
    source = "ROM:FontTiles, FontCommon, Frames, ShinyIconGFX, BattleExtrasGFX, SignPals",
    signPals = signPals,
    image = "assets/generated/fonts/font.png",
    fonts = images,
    imageFrames = "assets/generated/fonts/frames.png",
    imageBattleExtra = "assets/generated/fonts/font_battle_extra.png",
    mainBase = FONT_BASE, glyphsPerRow = 16, glyphs = FONT_GLYPHS,
    commonBase = COMMON_BASE, frameBase = FRAME_BASE, frameTiles = FRAME_TILES,
    frames = NUM_FRAMES,
    battleExtraBase = self.manifest.huffman.battleExtraStart,
    charmap = self.manifest.fontCharmap or {},
  }
  self:write("font", data)
  return data
end

-- ---------------------------------------------------------------- text

-- The name tables, read whole.  `list`: consecutive "@"-terminated strings
-- (`li`); `fixed`: rows of a fixed width (`rawchar` padded with "@");
-- `words`: a table of `dw` pointers; `relative`: a table of one-byte `dr`
-- offsets from each entry's own address.  `first` is the id of row 0.
local NAME_TABLES = {
  { key = "pokemon", label = "PokemonNames", kind = "fixed", width = 10,
    count = function(c) return c.species.numSpecies + 1 end, first = 0 },
  { key = "moves", label = "MoveNames", kind = "list",
    count = function(c) return #c.moveOrder end, first = 1 },
  { key = "items", label = "ItemNames", kind = "list",
    count = function(c) return #c.items.itemOrder end, first = 0 },
  { key = "keyItems", label = "KeyItemNames", kind = "list",
    count = function(c) return #c.items.keyItemOrder + 1 end, first = 0 },
  { key = "apricorns", label = "ApricornNames", kind = "list",
    count = function(c) return #c.items.apricornOrder end, first = 1 },
  { key = "wings", label = "WingNames", kind = "list",
    count = function(c) return #c.items.wingOrder end, first = 0 },
  { key = "specialItems", label = "SpecialItemNames", kind = "list",
    count = function(c) return #c.items.specialItemOrder end, first = 0 },
  { key = "trainerClasses", label = "TrainerClassNames", kind = "list",
    count = function(c) return c.numTrainerClasses end, first = 1 },
  { key = "abilities", label = "AbilityNames", kind = "words",
    count = function(c) return #c.abilityOrder end, first = 0 },
  { key = "natures", label = "NatureNames", kind = "relative",
    count = function(c) return #c.natureOrder end, first = 0 },
  { key = "types", label = "TypeNames", kind = "relative",
    count = function(c) local n = 0 for _ in pairs(c.types) do n = n + 1 end return n end,
    first = 0 },
}

function Extractor:readNames(spec)
  local at = self:symbol(spec.label)
  local count = spec.count(self.manifest.constants)
  local out = {}
  local address = at.address
  for row = 0, count - 1 do
    local id = spec.first + row
    if spec.kind == "fixed" then
      out[id] = self.text:string(at.bank, at.address + row * spec.width, spec.width)
    elseif spec.kind == "list" then
      out[id], address = self.text:string(at.bank, address)
    elseif spec.kind == "words" then
      local pointer = self.rom:word(at.bank, at.address + row * 2)
      out[id] = self.text:string(at.bank, pointer)
    elseif spec.kind == "relative" then
      local entry = at.address + row
      out[id] = self.text:string(at.bank, entry + self.rom:byte(at.bank, entry))
    end
  end
  return out
end

function Extractor:extractText()
  self:beginStage("Text")
  local labels = self.manifest.textLabels or {}
  local texts = {}
  for index, label in ipairs(labels) do
    local at = self.symbols[label]
    if at then texts[label] = self.text:text(at[1], at[2]) end
    if index % 64 == 0 then self:tick("Text", index, #labels + #NAME_TABLES) end
  end
  self:write("rom_text", texts)

  local names = { generation = 2, engine = "polished" }
  for index, spec in ipairs(NAME_TABLES) do
    names[spec.key] = self:readNames(spec)
    self:tick("Text", #labels + index, #labels + #NAME_TABLES)
  end
  self:write("names", names)
  return { text = texts, names = names }
end

return Extractor
