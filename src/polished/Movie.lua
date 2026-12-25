-- Polished Crystal's title screen, intro, credits and sound tables
-- (docs/dev/phase1-plan.md, PR 7), plus the stubs.  A mixin, like
-- World.lua: Extractor.lua copies these methods onto itself.
--
--   * Title and intro are Crystal's movie: engine/movie/title.asm and
--     intro.asm draw the same scenes from the same kind of data.  They go
--     through src/import/CrystalMovie.lua, reading through a view of this
--     extractor that renames labels: the intro's tilemaps, attrmaps and
--     palettes keep the older disassembly's names (IntroTilemap001,
--     Palette_365ad), and Scene 20's two palettes are one.  CopyrightGFX is
--     compressed, and the title's copyright line starts a column further
--     right; CrystalMovie takes both as options.
--   * Credits are Polished's own: two sequences of border scenes, eight
--     palette sets of three palettes, the CreditsScript commands and the
--     strings.  The graphics are in the catalogue (menu_gfx.lua).
--   * Sound: the music, SFX and cry tables and the banks they point into,
--     dumped as Crystal's audio stage does.  Playing them is the engine's
--     job (phase 2): Polished's driver has commands Crystal's does not.

local CrystalMovie = require("src.import.CrystalMovie")
local Rom = require("src.import.Rom")
local ImageWriter = require("src.import.ImageWriter")

local Movie = {}

local INTRO_LABELS = {
  IntroUnownAAttrmap = "IntroTilemap001", IntroUnownATilemap = "IntroTilemap002",
  IntroBackgroundAttrmap = "IntroTilemap003", IntroBackgroundTilemap = "IntroTilemap004",
  IntroUnownHIAttrmap = "IntroTilemap005", IntroUnownHITilemap = "IntroTilemap006",
  IntroUnownsAttrmap = "IntroTilemap007", IntroUnownsTilemap = "IntroTilemap008",
  IntroSuicuneJumpAttrmap = "IntroTilemap009", IntroSuicuneJumpTilemap = "IntroTilemap010",
  IntroSuicuneCloseAttrmap = "IntroTilemap011", IntroSuicuneCloseTilemap = "IntroTilemap012",
  IntroSuicuneBackAttrmap = "IntroTilemap013", IntroSuicuneBackTilemap = "IntroTilemap014",
  IntroCrystalUnownsAttrmap = "IntroTilemap015", IntroCrystalUnownsTilemap = "IntroTilemap017",
  IntroUnownsPalette = "Palette_365ad",
  IntroBackgroundPalette = "Palette_e5edd",
  IntroSuicunePalette = "Palette_e77dd",
  IntroSuicuneClosePalette = "Palette_e6d6d",
  IntroCrystalUnownsPalette = "Palette_e679d",
  ["Intro_Scene20_AppearUnown.pal1"] = "Intro_Scene20_AppearUnown.pal",
  ["Intro_Scene20_AppearUnown.pal2"] = "Intro_Scene20_AppearUnown.pal",
}
local COPYRIGHT_TILES = 29     -- $1d tiles (engine/menus/intro_menu.asm Copyright)
local TILE_BYTES = 16
local CREDITS_SCENES = 8       -- four for each sequence
local CREDITS_PALETTES = 3     -- per scene, 24 bytes
local CREDITS_MAX = 1024
local CRY_ROW = 5              -- mon_cry: db index, dw pitch, length

-- What CrystalMovie reads through: this extractor with the intro's labels
-- renamed.  Writes (stage counters) land on the extractor itself.
function Movie:movieView()
  local base = self
  local view = {
    titleCopyrightColumn = 4,
    symbol = function(_, label) return base:symbol(INTRO_LABELS[label] or label) end,
    decompressLz3Symbol = function(_, label)
      return base:decompressLz3Symbol(INTRO_LABELS[label] or label)
    end,
    copyrightTiles = function()
      local tiles = base:decompressLz3Symbol("CopyrightGFX")
      while #tiles > COPYRIGHT_TILES * TILE_BYTES do table.remove(tiles) end
      return tiles
    end,
  }
  return setmetatable(view, { __index = base, __newindex = base })
end

-- CopyrightString's three lines at hlcoord 2, 7, on Copyright's
-- PREDEFPAL_GAMEFREAK_LOGO_BG (engine/menus/intro_menu.asm Copyright).
-- Polished's `<NEXT>` goes down two rows (Crystal's lines are one apart),
-- so the lines are on rows 7, 9 and 11, as on the ROM.
local COPYRIGHT_LINES = {
  { 0x60, 0x61, 0x62, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6a, 0x6b, 0x6c },
  { 0x60, 0x61, 0x62, 0x63, 0x64, 0x65, 0x66, 0x6d, 0x6e, 0x6f, 0x70, 0x71, 0x72, 0x7a, 0x7b, 0x7c },
  { 0x60, 0x61, 0x62, 0x63, 0x64, 0x65, 0x66, 0x73, 0x74, 0x75, 0x76, 0x77, 0x78, 0x79, 0x7a, 0x7b, 0x7c },
}
local COPYRIGHT_BG = { { 0, 0, 0 }, { 66, 90, 90 }, { 173, 173, 173 }, { 255, 255, 255 } }

-- The copyright's tiles and splash card again, from the decompressed
-- CopyrightGFX: the engine's CrystalMovie reads Crystal's uncompressed
-- tiles straight from the symbol, which on Polished's ROM is an LZ stream
-- (the card came out as noise).
function Movie:rewriteCopyright()
  local raw = self:movieView().copyrightTiles()
  if #raw < COPYRIGHT_TILES * TILE_BYTES then return false end
  self:write2bpp(raw, COPYRIGHT_TILES * 8, 8, "title/copyright.png")
  if not (love and love.image) then return true end
  local splash = ImageWriter.blank(160, 144, 0, 0, 0, 1)
  for row, line in ipairs(COPYRIGHT_LINES) do
    for column, id in ipairs(line) do
      local tile = (id - 0x60) * TILE_BYTES
      for y = 0, 7 do
        local low, high = raw[tile + y * 2 + 1], raw[tile + y * 2 + 2]
        for x = 0, 7 do
          local bit = 7 - x
          local shade = math.floor(high / 2 ^ bit) % 2 * 2 + math.floor(low / 2 ^ bit) % 2
          -- Shade n is the predef's colour n (the engine's colorize of a
          -- decoded tile); shade 0 is the card's backdrop.
          if shade ~= 0 then
            local c = COPYRIGHT_BG[shade + 1]
            splash:setPixel((1 + column) * 8 + x, (5 + row * 2) * 8 + y, c[1] / 255, c[2] / 255, c[3] / 255, 1)
          end
        end
      end
    end
  end
  self:save(splash, "title/copyright_splash.png")
  return true
end

function Movie:extractTitle()
  local data = CrystalMovie.extractTitle(self:movieView())
  self:rewriteCopyright()
  data.engine = "polished"
  -- The new game's gradient over the top three rows (InitIntroGradient's
  -- tiles in gfx/new_game/intro_gradient.png, IntroGradientPalette's four
  -- colours from _CGB_IntroPals and _CGB_IntroGenderPals).
  local ok, at = pcall(self.symbol, self, "IntroGradientPalette")
  if ok and at then data.introGradient = self:colors(at.bank, at.address, 4) end
  -- The naming screen's colours (_CGB_NamingScreen): the standard Bill's PC
  -- theme (text, background, border, window), the eight OBJ palettes the
  -- cursor and the player's icon take (PokegearOBPals), and the gender
  -- icons' red and blue (GenderAndExpBarPals).
  local naming = {}
  for key, spec in pairs({ theme = { "GetBillsPCThemePalette.ThemePals", 4 },
      objects = { "PokegearOBPals", 32 }, gender = { "GenderAndExpBarPals", 2 } }) do
    local found, where = pcall(self.symbol, self, spec[1])
    if found and where then naming[key] = self:colors(where.bank, where.address, spec[2]) end
  end
  if next(naming) then data.naming = naming end
  -- The play style screen (SetInitialOptions, phase 12): its blue and
  -- select/start palettes, and the descriptions SELECT prints.
  local found, pals = pcall(self.symbol, self, "SetInitialOptions.BGPalettes")
  if found and pals then
    local init = { colors = self:colors(pals.bank, pals.address, 8), texts = {} }
    for _, key in ipairs({ "Natures", "EVs", "Experience", "PerfectIVs", "NextPage", "PrevPage" }) do
      local ok2, at2 = pcall(self.symbol, self, "InitialOptionDescriptions.InitialOptionDesc_" .. key)
      if ok2 and at2 then init.texts[key] = self.text:text(at2.bank, at2.address) end
    end
    data.initOptions = init
  end
  self:write("title", data)
  return data
end

function Movie:extractIntro()
  local data = CrystalMovie.extractIntro(self:movieView())
  data.engine = "polished"
  self:write("intro", data)
  return data
end

-- ---------------------------------------------------------------- credits

function Movie:readCreditsScript()
  local consts = self.manifest.constants
  local cmd = consts.creditsCommands
  local names = {}
  for name, value in pairs(cmd) do names[value] = name end
  local takesArgument = {
    [cmd.CREDITS_WAIT] = true, [cmd.CREDITS_SCENE] = true, [cmd.CREDITS_WAIT2] = true,
  }
  local at = self:symbol("CreditsScript")
  local out, pc = {}, at.address
  for _ = 1, CREDITS_MAX do
    local byte = self.rom:byte(at.bank, pc)
    local name = names[byte]
    if name then
      local entry = { op = name }
      if takesArgument[byte] then
        entry.value = self.rom:byte(at.bank, pc + 1)
        pc = pc + 2
      else
        pc = pc + 1
      end
      out[#out + 1] = entry
      if byte == cmd.CREDITS_END then break end
    else
      -- A string id, then the line it goes on (counted in pairs of rows).
      out[#out + 1] = {
        op = "STRING",
        string = consts.creditsStringOrder[byte + 1] or byte,
        line = self.rom:byte(at.bank, pc + 1),
      }
      pc = pc + 2
    end
  end
  return out
end

function Movie:extractCredits()
  self:beginStage("Credits")
  local consts = self.manifest.constants
  local pointers = self:symbol("CreditsStringsPointers")
  local strings = {}
  for index, name in ipairs(consts.creditsStringOrder) do
    local address = self.rom:word(pointers.bank, pointers.address + (index - 1) * 2)
    if address >= 0x4000 and address < 0x8000 then
      strings[name] = self.text:string(pointers.bank, address)
    end
  end
  self:tick("Credits", 1, 3)

  local pal = self:symbol("CreditsPalettes")
  local palettes = {}
  for scene = 0, CREDITS_SCENES - 1 do
    local set = {}
    for i = 0, CREDITS_PALETTES - 1 do
      set[i + 1] = self:colors(pal.bank, pal.address + (scene * CREDITS_PALETTES + i) * 8, 4)
    end
    palettes[scene + 1] = set
  end
  self:tick("Credits", 2, 3)

  local data = {
    generation = 2,
    engine = "polished",
    source = "ROM:CreditsScript + CreditsStringsPointers + CreditsPalettes",
    script = self:readCreditsScript(),
    strings = strings,
    stringOrder = consts.creditsStringOrder,
    palettes = palettes,
    -- Leaf's credits (SPAWN_LEAF) use the second sequence and scene + 4.
    graphics = {
      border = "CreditsBorderGFX",
      theEnd = "TheEndGFX",
      sequences = { "CreditsSequence1GFX", "CreditsSequence2GFX" },
      copyright = "CopyrightGFX",
    },
  }
  self:write("credits", data)
  self:tick("Credits", 3, 3)
  return data
end

-- ---------------------------------------------------------------- audio

function Movie:extractAudio(results)
  self:beginStage("Audio")
  local consts = self.manifest.constants
  local banks, bankSet = {}, {}
  local function useBank(bank)
    if bank and bank > 0 and not bankSet[bank] then
      bankSet[bank] = true
      banks[#banks + 1] = bank
    end
  end

  -- Music and Cries are `dba` tables: every row has its own bank.
  local function bankedTable(label, order)
    local at = self:symbol(label)
    local out = {}
    for index, name in ipairs(order) do
      local row = self.rom:bytes(at.bank, at.address + (index - 1) * 3, 3)
      out[name] = { bank = row[1], address = row[2] + row[3] * 256, id = index - 1 }
      useBank(row[1])
    end
    return out
  end
  -- SFX is a `fardw` table: one bank for the whole section, the bank of the
  -- entries' own labels.
  local function farTable(label, order)
    local at = self:symbol(label)
    local first = order[1] and self.symbols[order[1]]
    local bank = first and first[1]
    local out = {}
    for index, name in ipairs(order) do
      out[name] = { bank = bank, address = self.rom:word(at.bank, at.address + (index - 1) * 2),
        id = index - 1 }
    end
    useBank(bank)
    return out
  end
  local songs = bankedTable("Music", consts.musicOrder)
  local sfx = farTable("SFX", consts.sfxOrder)
  local cryHeaders = bankedTable("Cries", consts.cryOrder)
  self:tick("Audio", 1, 3)

  local criesAt = self:symbol("PokemonCries")
  local cries = {}
  for id, species in ipairs(consts.speciesOrder) do
    if not species:match("^UNUSED") and id ~= consts.species.egg then
      local row = self.rom:bytes(criesAt.bank, criesAt.address + (id - 1) * CRY_ROW, CRY_ROW)
      local pitch = row[2] + row[3] * 256
      if pitch >= 0x8000 then pitch = pitch - 0x10000 end
      cries[species] = {
        cry = consts.cryOrder[row[1] + 1],
        pitch = pitch,
        length = row[4] + row[5] * 256,
      }
    end
  end
  local wave, drums = self:symbol("WaveSamples"), self:symbol("Drumkits")
  useBank(wave.bank)
  useBank(drums.bank)
  table.sort(banks)
  self:tick("Audio", 2, 3)

  -- The banks the tables point into, in bank order, as Crystal's stage
  -- writes them.
  local chunks = {}
  for index, bank in ipairs(banks) do
    local first = Rom.offset(bank, 0x4000) + 1
    chunks[index] = self.rom.data:sub(first, first + 0x3fff)
  end
  local programFile = "assets/generated/audio/programs.bin"
  assert(self.writer.bin, "the cache writer has no bin()")
  self.writer.bin(programFile, table.concat(chunks))

  local mapSongs = {}
  local maps = results and results.maps or {}
  for name, map in pairs(maps) do
    local music = type(map.music) == "number" and consts.musicOrder[map.music + 1]
    if music then mapSongs[name] = music end
  end

  -- The music player's titles (data/music_player/song_info.asm, cache
  -- v34, for the house's record player): one row per song from
  -- MUSIC_CRYSTAL_OPENING on (row r names musicOrder[r + 1]), a title
  -- string then three bytes (origin, composer, extra credit).  Keyed by
  -- song label; the title as the ROM's text decodes it.
  local songTitles, titlesSource = {}, nil
  local infoAt = self.symbols and self.symbols.SongInfo
  if infoAt and self.text and self.text.string then
    local bank, address = infoAt[1], infoAt[2]
    for r = 1, #consts.musicOrder - 1 do
      local title, nextAddress = self.text:string(bank, address)
      if not nextAddress then break end
      songTitles[consts.musicOrder[r + 1]] = title
      address = nextAddress + 3
    end
    titlesSource = ("ROM:SongInfo %02x:%04x"):format(bank, infoAt[2])
  end

  local data = {
    generation = 2,
    engine = "polished",
    runtime = true,
    songTitles = songTitles,
    songTitlesSource = titlesSource,
    source = "ROM:Music + SFX + Cries + PokemonCries + WaveSamples + Drumkits",
    programFile = programFile,
    bankOrder = banks,
    songs = songs,
    musicOrder = consts.musicOrder,
    mapSongs = mapSongs,
    sfx = sfx,
    sfxOrder = consts.sfxOrder,
    cryHeaders = cryHeaders,
    cryOrder = consts.cryOrder,
    cries = cries,
    waveBanks = { ["1"] = { bank = wave.bank, address = wave.address, name = "WaveSamples" } },
    drumkits = { bank = drums.bank, address = drums.address, name = "Drumkits" },
  }
  self:write("audio", data)
  self:tick("Audio", 3, 3)
  return data
end

-- ---------------------------------------------------------------- stubs

-- `field.lua` is what the engine reads for overworld odds and ends; Crystal
-- fills only the magnet train there.  Phase 2 fills it as the overworld
-- needs it.
function Movie:extractStubs()
  self:beginStage("Remaining data (stubs)")
  local data = {
    generation = 2,
    engine = "polished",
    source = "stub: filled in phase 2 (docs/dev/phase1-plan.md)",
  }
  self:write("field", data)
  self:tick("Remaining data (stubs)", 1, 1)
  return data
end

return Movie
