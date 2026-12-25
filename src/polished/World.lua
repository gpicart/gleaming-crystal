-- Polished Crystal's world stages: palettes, tilesets, maps (with roofs) and
-- overworld sprites (docs/dev/phase1-plan.md, PR 3).
--
-- A mixin: Extractor.lua copies these methods onto itself, so `self` is the
-- extractor and every inherited primitive (rom reads, colours, write2bpp) is
-- at hand.  The cache keeps Crystal's file names and table shapes where the
-- data is the same (maps.lua, tilesets.lua, palettes.lua, roofs.lua,
-- sprites.lua) and adds fields where Polished differs.  What differs, checked
-- against polishedcrystal v3.3.0:
--
--   * Map headers are 7 bytes with no bank (data/maps/maps.asm `map`):
--     tileset, sign|environment, dw attributes, landmark, music,
--     phone|palette.  Every attributes block lives in one bank.
--   * Map attributes have one far pointer to a MapScriptHeader where Crystal
--     has two, and the blocks are LZ-compressed (home/map.asm ChangeMap).
--   * The MapScriptHeader holds scenes (2 bytes), callbacks (3), warps (5),
--     coord events (5), bg events (5) and objects (12), each list counted.
--   * Tilesets rows are 18 bytes, 1-based (LoadMapTileset `dec a`): one bank
--     for the LZ Meta, Coll and Attr, then three far LZ graphics pointers.
--     The palette is per block tile (Attr), not per tile id.  Every tileset
--     shares the coast's sand edges, bank 1 tiles $f0-$f6.
--   * Outdoor tilesets take tiles $0a-$12 from the map group's roof.
--   * Environments count from 0 (TOWN).  Their colours are relative offsets
--     (`dr`), four times of day (morn, day, nite, eve), and the first
--     SpecialBGPalettes rule that matches goes over some of them.
--   * SpriteHeaders rows are 4 bytes and every sheet is LZ.
--
-- Neutral, like the rest of src/polished: no Crystal-path imports.

local PACKAGE = (...):match("^(.-)[^%.]+$") or ""
local Lz = require(PACKAGE .. "Lz")

local World = {}

-- ---------------------------------------------------------------- helpers

local DAYTIMES = { "MORN", "DAY", "NITE", "EVE" }
local PALETTE_SIZE = 8         -- four RGB555 colours
local BG_PALETTES = 0x2c       -- TilesetBGPalette ("Valid indices: $00 - $2b")
local ENV_ROW_PALETTES = 7     -- LoadMapPals copies 7; the 8th is the text's
local ROOF_PAIR_BYTES = 4      -- two colours, PAL_BG_ROOF colours 1 and 2
local POKECENTER_PALETTES = 4  -- PokeCenterSpecialCase: WATER to ROOF
local MART_BLUE_SLOT = 3       -- MartSpecialCase: PAL_BG_GREEN, 1-based
local SHEET_WIDTH = 128        -- tileset sheets: 16 tiles a row
local SHEET_TILES = 512        -- two VRAM banks of 256 tile ids
local BANK_1 = 256             -- the sheet index of VRAM bank 1's tile 0
local GFX_TILES = 0x7f         -- _DoLoadTilesetGFX: c = $7f
local GFX2_FIRST_ID = 0x80     -- GFX2 goes to vTiles4, ids $80-$fe
local COAST_SAND_ID = 0xf0     -- _LoadCoastSandGFX: COAST_SAND_TILE
local COAST_SAND_TILES = 7     -- NUM_COAST_SAND_TILES
local ROOF_FIRST_TILE = 0x0a   -- LoadMapGroupRoof: vTiles2 tile $0a
local BLOCK_TILES = 16
local COLLISION_BYTES = 4
local CONDITIONAL_BG = { [5] = true, [6] = true, [9] = true } -- IFSET, IFNOTSET, GROTTOITEM
local BGEVENT_JUMPSTD = 8
local OBJECTTYPE_ITEMBALL = 1

local function hex(bank, address)
  return ("%02x:%04x"):format(bank, address)
end

-- A switchable-bank address that can hold data.  The blank ROM in the tests
-- reads zeros everywhere, and a zero pointer is not one.
local function inWindow(bank, address)
  return bank and bank > 0 and address and address >= 0x4000 and address < 0x8000
end

local function nameOf(list, index)
  return list and list[index] or nil
end

function World:lzAt(bank, address)
  return Lz.decompress(self.rom:bytes(bank, address, 0x8000 - address))
end

function World:palettes(bank, address, count)
  local out = {}
  for i = 0, count - 1 do
    out[i + 1] = self:colors(bank, address + i * PALETTE_SIZE, 4)
  end
  return out
end

function World:mapIdName(group, map)
  return self:mapNameByIds(group, map)
end

-- ---------------------------------------------------------------- palettes

-- A SpecialBGPalettes rule (engine/tilesets/tileset_palettes.asm
-- LoadSpecialMapPalette, data/maps/palettes.asm `special_bg_pal`): a selector
-- with its operand, one packed byte (type << 6 | first slot << 3 | count - 1)
-- and a word.  The first rule that matches wins, and its palettes go over the
-- environment's on `count` slots from the first one.
local SELECTORS = { "map", "landmark", "tileset", "overcast", "darkness" }
local SPECIAL_TYPES = { [0] = "single", "timeOfDay", "timeWeather", "routine" }
local SPECIAL_ROUTINES = {
  "PokeCenterSpecialCase", "MartSpecialCase", "MagnetTrainSpecialCase", "HiddenGrottoSpecialCase",
}
local MAX_SPECIAL_RULES = 255

-- The selector's operand, onto `rule`; returns the address past it.
function World:readSpecialSelector(rule, bank, cursor)
  local selector = self.rom:byte(bank, cursor)
  rule.selector = SELECTORS[selector] or selector
  cursor = cursor + 1
  if rule.selector == "map" then
    rule.group = self.rom:byte(bank, cursor)
    rule.map = self.rom:byte(bank, cursor + 1)
    rule.mapId = self:mapIdName(rule.group, rule.map)
    return cursor + 2
  elseif rule.selector == "landmark" then
    rule.landmark = self.rom:byte(bank, cursor)
    return cursor + 1
  elseif rule.selector == "tileset" then
    rule.tilesetId = self.rom:byte(bank, cursor)
    rule.tileset = nameOf(self.manifest.constants.tilesetOrder, rule.tilesetId)
    return cursor + 1
  end
  return cursor
end

-- One period after another, `count` palettes each.
function World:palettesByTime(bank, address, count)
  local out = {}
  for day, time in ipairs(DAYTIMES) do
    out[time] = self:palettes(bank, address + (day - 1) * count * PALETTE_SIZE, count)
  end
  return out
end

-- What a rule's word points at: a list of palettes, one list per period, or
-- (`timeWeather`) the four periods and then the four overcast ones.
function World:readSpecialSource(kind, bank, address, count)
  if kind == "single" then return self:palettes(bank, address, count) end
  local out = self:palettesByTime(bank, address, count)
  if kind == "timeWeather" then
    out.overcast = self:palettesByTime(bank, address + #DAYTIMES * count * PALETTE_SIZE, count)
  end
  return out
end

-- The names of the routines a `routine` rule can call, by address.
function World:specialRoutines()
  local out = {}
  for _, label in ipairs(SPECIAL_ROUTINES) do
    local at = self.symbols[label]
    if at then out[at[2]] = label end
  end
  return out
end

-- The word of a rule: a routine, another BG slot of the same map
-- (`wBGPals1 palette PAL_BG_*`, a copy) or palettes in the table's bank.
function World:resolveSpecialSource(rule, bank, source, routines, sources)
  local wram = self.symbols.wBGPals1
  if rule.type == "routine" then
    rule.routine = routines[source] or hex(bank, source)
  elseif wram and source >= wram[2] then
    rule.copyOf = math.floor((source - wram[2]) / PALETTE_SIZE) + 1
  elseif inWindow(bank, source) then
    -- One address can serve rules of several shapes (NavelRockPalette).
    local key = ("%s:%s:%d"):format(hex(bank, source), rule.type, rule.count)
    sources[key] = sources[key] or self:readSpecialSource(rule.type, bank, source, rule.count)
    rule.source = key
  end
end

function World:readSpecialPalettes(sources)
  local at = self:symbol("SpecialBGPalettes")
  local routines = self:specialRoutines()
  local rules, cursor = {}, at.address
  while #rules < MAX_SPECIAL_RULES and self.rom:byte(at.bank, cursor) ~= 0 do
    local rule = {}
    cursor = self:readSpecialSelector(rule, at.bank, cursor)
    local packed = self.rom:byte(at.bank, cursor)
    rule.type = SPECIAL_TYPES[math.floor(packed / 0x40)]
    rule.first = math.floor(packed / 8) % 8 + 1 -- 1-based BG slot
    rule.count = packed % 8 + 1
    self:resolveSpecialSource(rule, at.bank, self.rom:word(at.bank, cursor + 1), routines, sources)
    cursor = cursor + 3
    rules[#rules + 1] = rule
  end
  return rules
end

-- environment -> time of day -> 7 pool indices, 1-based into `bg`.  Each
-- slot is a `dr`: a byte offset from the slot's own address.
function World:readEnvironmentColors()
  local at = self:symbol("EnvironmentColorsPointers")
  local out = {}
  for slot, name in ipairs(self.manifest.constants.environmentOrder) do
    local entry = at.address + slot - 1
    local row = entry + self.rom:byte(at.bank, entry)
    local byTime = {}
    for day, time in ipairs(DAYTIMES) do
      local indices = {}
      for i = 0, ENV_ROW_PALETTES - 1 do
        indices[i + 1] = self.rom:byte(at.bank, row + (day - 1) * 8 + i) + 1
      end
      byTime[time] = indices
    end
    out[name] = byTime
  end
  return out
end

-- Roof colour pairs: one row per map group (group 0 included), morn/day,
-- nite and eve.
function World:readRoofPalettes(label)
  local at = self:symbol(label)
  local out = {}
  for group = 0, self.manifest.constants.world.numMapGroups do
    local base = at.address + group * ROOF_PAIR_BYTES * 3
    out[group] = {
      mornDay = self:colors(at.bank, base, 2),
      nite = self:colors(at.bank, base + ROOF_PAIR_BYTES, 2),
      eve = self:colors(at.bank, base + ROOF_PAIR_BYTES * 2, 2),
    }
  end
  return out
end

function World:labelPalettes(label, count)
  local at = self:symbol(label)
  return self:palettes(at.bank, at.address, count)
end

-- The colours the special routines load.
function World:readRoutinePalettes(data)
  local grotto = self:labelPalettes("HiddenGrottoPalette", ENV_ROW_PALETTES * 2)
  local genericMart = self:symbol("GenericMart_BlockData")
  data.pokeCenter = self:labelPalettes("PokeCenterPalette", POKECENTER_PALETTES)
  data.mart = self:labelPalettes("MartPalette", 1)
  data.martBlue = self:labelPalettes("MartBluePalette", 1)[1]
  data.martBlueSlot = MART_BLUE_SLOT
  data.genericMartBlocks = { bank = genericMart.bank, address = genericMart.address }
  data.hiddenGrotto = {
    day = { unpack(grotto, 1, ENV_ROW_PALETTES) },
    nite = { unpack(grotto, ENV_ROW_PALETTES + 1) },
  }
  -- The map the grotto was entered from: the BG slot whose colours the
  -- leaves (PAL_BG_GREEN) and the roof slot take.
  data.hiddenGrottoCopies = { BELLCHIME_TRAIL = 2, CHERRYGROVE_BAY = 1, YELLOW_FOREST = 4 }
end

-- Object palettes (engine/gfx/sprite_palettes.asm LookupOBPalette): the
-- time-of-day sets are time-major, NUM_OW_TIME_OF_DAY_PALS rows per time;
-- single-object palettes follow them in the id space, whatever the weather.
function World:readObjectPalettes(data)
  local function byTime(label, count)
    local at = self:symbol(label)
    return self:palettesByTime(at.bank, at.address, count)
  end
  local consts = self.manifest.constants
  local timed = consts.world.owTimeOfDayPals
  data.objects = byTime("MapObjectPals", timed)
  data.overcastObjects = byTime("OvercastOBPalette", timed)
  data.darknessObjects = self:labelPalettes("DarknessOBPalette", timed)
  data.singleObjects = self:labelPalettes("SingleObjectPals", consts.world.owIndividualPals)
  data.timeOfDayObjectPalettes = timed
  data.objectPaletteOrder = consts.owPaletteOrder
end

function World:extractPalettes()
  self:beginStage("Palettes")
  local sources = {}
  local data = {
    generation = 2,
    engine = "polished",
    source = "ROM:TilesetBGPalette/EnvironmentColorsPointers/SpecialBGPalettes/"
      .. "RoofPals/MapObjectPals",
    daytimes = { DAYTIMES[1], DAYTIMES[2], DAYTIMES[3], DAYTIMES[4] },
    -- The pool every environment row indexes.
    bg = self:labelPalettes("TilesetBGPalette", BG_PALETTES),
    environments = self:readEnvironmentColors(),
    -- LoadMapPals puts the map group's pair over colours 1 and 2 of the roof
    -- slot (PAL_BG_ROOF + 1) on TOWN, ROUTE and ISOLATED maps, roof drawing or
    -- not, except on three tilesets; an overcast map takes overcastRoofs'.
    roofSlot = 7,
    roofs = self:readRoofPalettes("RoofPals"),
    overcastRoofs = self:readRoofPalettes("OvercastRoofPals"),
    roofEnvironments = { "TOWN", "ROUTE", "ISOLATED" },
    roofSkipTilesets = {
      TILESET_SNOWTOP_MOUNTAIN = true, TILESET_FOREST = true, TILESET_FARAWAY_ISLAND = true,
    },
    -- Laid over the environment's, first match wins.  `source` keys
    -- specialSources, `copyOf` is another BG slot, and `routine` names the
    -- code that picks the colours (readRoutinePalettes).
    special = self:readSpecialPalettes(sources),
    specialSources = sources,
  }
  self:tick("Palettes", 1, 2)
  self:readRoutinePalettes(data)
  self:readObjectPalettes(data)
  self:write("palettes", data)
  self:tick("Palettes", 2, 2)
  return data
end

-- ---------------------------------------------------------------- tilesets

-- Copies up to `limit` tiles of decompressed 2bpp into the sheet at `first`,
-- but for the tiles `skip` = { first, last } names.
local function placeTiles(sheet, pixels, first, limit, skip)
  local tiles = math.min(limit, math.floor(#pixels / 16))
  for tile = 0, tiles - 1 do
    if not (skip and tile >= skip[1] and tile <= skip[2]) then
      for i = 1, 16 do sheet[(first + tile) * 16 + i] = pixels[tile * 16 + i] end
    end
  end
end

local function rows(raw, width)
  local out = {}
  for offset = 1, #raw - width + 1, width do
    local row = {}
    for i = 0, width - 1 do row[i + 1] = raw[offset + i] end
    out[#out + 1] = row
  end
  return out
end

function World:readFarGfx(bank, address)
  if not inWindow(bank, address) then return {} end
  -- _DoLoadTilesetGFX0: a stream that starts with $ff is empty.
  if self.rom:byte(bank, address) == 0xff then return {} end
  return self:lzAt(bank, address)
end

-- Tilesets' row n (0-based): the bank of Meta, Coll and Attr and their
-- pointers, the three far graphics pointers and the animation program.
function World:readTilesetRow(index)
  local at = self:symbol("Tilesets")
  local rom, bank = self.rom, at.bank
  local row = at.address + index * self.manifest.constants.world.tilesetLength
  local gfx = {}
  for g = 1, 3 do
    local far = row + 7 + (g - 1) * 3
    gfx[g] = { bank = rom:byte(bank, far), address = rom:word(bank, far + 1) }
  end
  return {
    bank = rom:byte(bank, row),
    meta = rom:word(bank, row + 1),
    collision = rom:word(bank, row + 3),
    attributes = rom:word(bank, row + 5),
    gfx = gfx,
    anim = rom:word(bank, row + 16),
  }
end

-- The sheet is VRAM as LoadTilesetGFX leaves it: index = bank * 256 + tile
-- id.  GFX0 -> bank 0 ids $00-$7e, GFX1 -> bank 1 ids $00-$7e, GFX2 -> bank 1
-- ids $80-$fe, and the coast's sand edges over bank 1 ids $f0-$f6 of every
-- tileset; bank 0 $80-$ff is the font.  `outdoor` tilesets leave $0a-$12 to
-- the map group's roof.
function World:tilesetSheet(gfx, outdoor)
  local sheet = {}
  for i = 1, SHEET_TILES * 16 do sheet[i] = 0 end
  local roofLast = ROOF_FIRST_TILE + self.manifest.constants.world.roofLength - 1
  local function place(source, first, skip)
    placeTiles(sheet, self:readFarGfx(source.bank, source.address), first, GFX_TILES, skip)
  end
  place(gfx[1], 0, outdoor and { ROOF_FIRST_TILE, roofLast } or nil)
  place(gfx[2], BANK_1)
  place(gfx[3], BANK_1 + GFX2_FIRST_ID)
  placeTiles(sheet, self:coastSand(), BANK_1 + COAST_SAND_ID, COAST_SAND_TILES)
  return sheet
end

function World:coastSand()
  local at = self:symbol("CoastSandTileGFX")
  self.coastSandTiles = self.coastSandTiles or self:readFarGfx(at.bank, at.address)
  return self.coastSandTiles
end

-- A tileset's blocks: tiles, attributes and collision, a row each.
function World:readTilesetBlocks(row)
  if not inWindow(row.bank, row.meta) then return {}, {}, {} end
  return rows(self:lzAt(row.bank, row.meta), BLOCK_TILES),
    rows(self:lzAt(row.bank, row.attributes), BLOCK_TILES),
    rows(self:lzAt(row.bank, row.collision), COLLISION_BYTES)
end

function World:readTileset(id, name, animStrips)
  local world = self.manifest.constants.world
  local row = self:readTilesetRow(id - 1)
  local outdoor = id < world.noRoofTilesets
  local sheet = self:tilesetSheet(row.gfx, outdoor)
  local base = name:lower():gsub("^tileset_", "")
  local height = SHEET_TILES / (SHEET_WIDTH / 8) * 8
  self:write2bpp(sheet, SHEET_WIDTH, height, "tilesets/" .. base .. ".png")
  local blocks, attributes, collision = self:readTilesetBlocks(row)
  local animated = row.anim ~= 0
  return {
    id = name,
    index = id,
    generation = 2,
    engine = "polished",
    source = ("ROM:Tilesets[%d]"):format(id - 1),
    image = "assets/generated/tilesets/" .. base .. ".png",
    imageWidth = SHEET_WIDTH, imageHeight = height,
    tilesPerRow = SHEET_WIDTH / 8,
    -- A block's tile i draws sheet tile (bank * 256 + blocks[b][i]), where
    -- bank is bit 3 of attributes[b][i]; bits 0-2 are its BG palette slot
    -- and bits 5-7 x flip, y flip and priority, as on the GBC.
    blocks = blocks,
    attributes = attributes,
    collision = collision,
    roofTiles = outdoor and { first = ROOF_FIRST_TILE, count = world.roofLength } or nil,
    -- The animation program (bank of _AnimateTileset), and its rows.
    animAddress = animated and row.anim or nil,
    animProgram = animated and self:readTilesetAnim(row.anim,
      { strips = animStrips, sheet = sheet, tileset = base }) or nil,
    data = { bank = row.bank, meta = row.meta, collision = row.collision, attributes = row.attributes },
  }
end

function World:extractTilesets()
  self:beginStage("Tilesets")
  local order = self.manifest.constants.tilesetOrder
  local out, animStrips = {}, {}
  for id, name in ipairs(order) do
    out[name] = self:readTileset(id, name, animStrips)
    self:tick("Tilesets", id, #order)
  end
  self:write("tilesets", out)
  return out
end

-- The functions a tileset animation row can name (engine/tilesets/
-- tileset_anims.asm, all in _AnimateTileset's bank), reverse-mapped by
-- address (docs/dev/tile-anims-plan.md).
local ANIM_CLOCK = {
  "DoneTileAnimation", "StandingTileFrame", "StandingTileFrame8",
  "ScrollFourTilesUpDownLeftRight", "FlickeringCaveEntrancePalette", "CycleJudgeMachinePalette",
}
local ANIM_MAX_ROWS = 64
local VTILES1, VTILES2 = 0x8800, 0x9000

-- The routines that write frames over tiles.  Each writes `tiles` tiles from
-- the row's own on, out of `count` frames of as many tiles, one frame after
-- another: from the ROM (`label`), or from still tiles of the tileset itself
-- (`from`, a sheet index).  `offsets` are the frames' byte offsets where they
-- do not follow one another.
local ANIM_FRAMES = {
  AnimateFountainTile = { tiles = 1, count = 5, label = "AnimateFountainTile.FountainTileFrames" },
  AnimateWaterTile = { tiles = 1, count = 4, label = "AnimateWaterTile.WaterTileFrames" },
  AnimateCaveWaterTile = { tiles = 1, count = 4, label = "AnimateCaveWaterTile.CaveWaterTileFrames" },
  AnimateRockTiles = { tiles = 3, count = 4, label = "AnimateRockTiles.RockTileFrames" },
  AnimateBuoyTiles = { tiles = 4, count = 4, label = "AnimateBuoyTiles.BuoyTileFrames" },
  AnimateKantoBuoyTiles = { tiles = 4, count = 8, label = "AnimateKantoBuoyTiles.KantoBuoyTileFrames" },
  AnimateRainTiles = { tiles = 2, count = 8, label = "AnimateRainTiles.RainTileFrames" },
  AnimateKantoWaterTile = { tiles = 1, count = 8, label = "AnimateKantoWaterTile.KantoWaterTileFrames" },
  AnimateFarawayWaterTiles = { tiles = 2, count = 8, label = "AnimateFarawayWaterTiles.FarawayWaterTileFrames" },
  AnimateSpinnerTile = { tiles = 1, count = 2, from = 0x08 },
  AnimateTurbineTiles = { tiles = 4, count = 2, label = "AnimateTurbineTiles.TurbineTileFrames" },
  AnimateForestTreeTiles = { tiles = 4, count = 2, from = 0x144 },
  AnimateFlowerTile = { tiles = 1, count = 2, label = "AnimateFlowerTile.FlowerTileFrames" },
  AnimateKantoFlowerTile = { tiles = 1, count = 4, label = "AnimateKantoFlowerTile.KantoFlowerTileFrames" },
  AnimateLavaBubbleTile1 = { tiles = 1, count = 4, label = "_FinishAnimateLavaBubbleTile.LavaBubbleFrames" },
  AnimateLavaBubbleTile2 = { tiles = 1, count = 4, label = "_FinishAnimateLavaBubbleTile.LavaBubbleFrames" },
  AnimateBigStarTile1 = { tiles = 1, count = 4, from = 0x145 },
  AnimateBigStarTile2 = { tiles = 1, count = 4, from = 0x145 },
  AnimateSmallStarsTile1 = { tiles = 1, count = 4, from = 0x149 },
  AnimateSmallStarsTile2 = { tiles = 1, count = 4, from = 0x149 },
  AnimateDoubleStarTile = { tiles = 1, count = 2, from = 0x14d },
  AnimateWaterBubbleTiles = { tiles = 2, count = 8, from = 0x18b },
  AnimateTowerPillarTiles1 = { tiles = 4, count = 5, from = 0x12d },
  AnimateTowerPillarTiles2 = { tiles = 3, count = 5, from = 0x141 },
  AnimateTowerPillarTiles3 = { tiles = 3, count = 5, from = 0x151 },
  AnimateTowerPillarTiles4 = { tiles = 3, count = 5, from = 0x161 },
  AnimateWhirlpoolTiles = { tiles = 4, count = 4, label = "AnimateWhirlpoolTiles.WhirlpoolTileFrames" },
  AnimateTinyWaterTiles = { tiles = 4, count = 2, from = 0x14a },
  AnimateTinyRockTiles = { tiles = 4, count = 2, from = 0x152 },
  AnimateLCDTile = { tiles = 1, count = 8, from = 0x120 },
  AnimateWaterfallTiles = { tiles = 2, count = 4, label = "AnimateWaterfallTiles.WaterfallTileFrames" },
  AnimateGameCornerTiles = { tiles = 4, count = 2, label = "AnimateGameCornerTiles.GameCornerTileFrames" },
  AnimateFlagTiles1 = { tiles = 2, count = 2, from = 0x1ce },
  AnimateFlagTiles2 = { tiles = 2, count = 2, from = 0x1d2 },
  AnimateFireTiles = { tiles = 2, count = 4, from = 0x77 },
  AnimateTorchTile = { tiles = 1, count = 2, from = 0x111 },
  AnimateLampLightTiles = { tiles = 1, count = 2, from = 0x66 },
  -- The noise on the Judge Machine's screen: any even byte offset of 32, by
  -- the divider register.  Eight of them stand for the noise.
  AnimateJudgeMachineTiles = { tiles = 2, count = 8, from = 0x15c,
    offsets = { 0, 22, 44, 10, 60, 34, 52, 16 } },
  AnimateTubeLightTiles = { tiles = 4, count = 2, from = 0x48 },
}

-- The bytes a routine's frames start at: a reader of `n` bytes from an
-- offset, and the name their strips go by.  nil when they are not there.
function World:animFrameSource(spec, bank, build)
  if spec.from then
    local base = spec.from * 16
    return function(offset, n)
      local out = {}
      for i = 1, n do out[i] = build.sheet[base + offset + i] or 0 end
      return out
    end, ("%s_%03x"):format(build.tileset, spec.from)
  end
  local at = self.symbols[spec.label]
  if not (at and at[1] == bank and inWindow(bank, at[2])) then return nil end
  return function(offset, n) return self.rom:bytes(bank, at[2] + offset, n) end,
    ("polished_%02x_%04x"):format(bank, at[2])
end

-- One written tile's frames as an 8 x (count * 8) strip, saved once however
-- many rows and tilesets copy it.
function World:animStrip(strips, read, name, spec, tile)
  local key = name .. "_" .. tile
  if not strips[key] then
    local bytes = {}
    for frame = 0, spec.count - 1 do
      local offset = spec.offsets and spec.offsets[frame + 1] or frame * spec.tiles * 16
      for _, b in ipairs(read(offset + tile * 16, 16)) do bytes[#bytes + 1] = b end
    end
    local rel = "tilesets/anim/" .. key .. ".png"
    self:write2bpp(bytes, 8, spec.count * 8, rel)
    strips[key] = "assets/generated/" .. rel
  end
  return strips[key]
end

-- The tiles a row writes and the strips their frames come from, on the row:
-- `writes` = { { dest = sheet index, strip, count } ... }.
function World:resolveAnimRow(row, bank, build)
  local spec = row.func and ANIM_FRAMES[row.func]
  if not (spec and row.tile) then return end
  local read, name = self:animFrameSource(spec, bank, build)
  if not read then return end
  row.writes = {}
  for tile = 0, spec.tiles - 1 do
    row.writes[tile + 1] = { dest = row.tile + tile, count = spec.count,
      strip = self:animStrip(build.strips, read, name, spec, tile) }
  end
end

-- The sheet index a row's argument names (`tileframe`): a vTiles2 or vTiles1
-- address with the VRAM bank in its low bit.
local function animTile(arg)
  if arg < VTILES1 or arg >= VTILES2 + 0x800 then return nil end
  local id = math.floor((arg - VTILES2) / 16)
  if id < 0 then id = id + 0x100 end
  return arg % 2 * BANK_1 + id
end

function World:animFunctionNames(bank)
  local out = {}
  local function add(name)
    local at = self.symbols[name]
    if at and at[1] == bank then out[at[2]] = name end
  end
  for _, name in ipairs(ANIM_CLOCK) do add(name) end
  for name in pairs(ANIM_FRAMES) do add(name) end
  return out
end

-- One tileset's program as the ROM has it: _AnimateTileset runs one row a
-- frame and DoneTileAnimation starts it over, so the row count is a pass.
-- Each row: the function's name (nil for home's DoNothing), the raw argument
-- and the tile it names, as a sheet index.  Interpreting it is the cart's
-- (runtime/TileAnims.lua).  `build` (optional) = { strips, sheet, tileset }
-- resolves the frames too.
function World:readTilesetAnim(address, build)
  local bank = self.symbols.DoneTileAnimation[1]
  if not inWindow(bank, address) then return nil end
  local names = self:animFunctionNames(bank)
  local program = {}
  for at = address, address + (ANIM_MAX_ROWS - 1) * 4, 4 do
    if at + 3 >= 0x8000 then return nil end
    local arg = self.rom:word(bank, at)
    local row = { func = names[self.rom:word(bank, at + 2)], arg = arg, tile = animTile(arg) }
    if build then self:resolveAnimRow(row, bank, build) end
    program[#program + 1] = row
    if row.func == "DoneTileAnimation" then return { rows = program } end
  end
  return nil
end

-- ---------------------------------------------------------------- roofs

function World:extractRoofs()
  local consts = self.manifest.constants
  local world = consts.world
  local gfx = self:symbol("MapGroupRoofGFX")
  local bank = self:symbol("NewBarkRoofGFX").bank -- BANK("Roof Graphics")
  local groups = self:symbol("MapGroupRoofs")
  local out = { generation = 2, engine = "polished", roofs = {}, mapGroupRoofs = {} }
  local names = {}
  for index = 0, world.numRoofs - 1 do
    local name = (nameOf(consts.roofOrder, index + 1) or ("ROOF_" .. index)):gsub("^ROOF_", "")
    names[index] = name
    local address = self.rom:word(gfx.bank, gfx.address + index * 2)
    local pixels = {}
    if inWindow(bank, address) then pixels = self:lzAt(bank, address) end
    local bytes = world.roofLength * 16
    for i = 1, bytes do pixels[i] = pixels[i] or 0 end
    for i = #pixels, bytes + 1, -1 do pixels[i] = nil end
    local rel = "tilesets/roofs/" .. name:lower() .. ".png"
    self:write2bpp(pixels, world.roofLength * 8, 8, rel)
    out.roofs[name] = { id = name, index = index, image = "assets/generated/" .. rel }
  end
  -- One byte per map group, group 0 included; $ff is no roof.
  for group = 1, world.numMapGroups do
    local value = self.rom:byte(groups.bank, groups.address + group)
    if names[value] then out.mapGroupRoofs[group] = names[value] end
  end
  self:write("roofs", out)
  return out
end

-- ---------------------------------------------------------------- maps

function World:readMapHeader(group, map)
  local world = self.manifest.constants.world
  local pointers = self:symbol("MapGroupPointers")
  local bank = pointers.bank
  local first = self.rom:word(bank, pointers.address + (group - 1) * 2)
  local entry = first + (map - 1) * world.mapLength
  if not inWindow(bank, entry) then return nil end
  local signEnv = self.rom:byte(bank, entry + 1)
  local phonePal = self.rom:byte(bank, entry + 6)
  return {
    tileset = self.rom:byte(bank, entry),
    environment = signEnv % 8,
    sign = math.floor(signEnv / 16),
    attributes = self.rom:word(bank, entry + 2),
    landmark = self.rom:byte(bank, entry + 4),
    music = self.rom:byte(bank, entry + 5),
    phone = math.floor(phonePal / 16),
    palette = phonePal % 16,
  }
end

-- pokemon_event: the radius byte is the species' low byte, and the sight
-- byte carries its ninth bit and the form.  The aquarium's fish are laid out
-- the same way and only take their colours from elsewhere.
local MON_SPRITES = { SPRITE_MON_ICON = true, SPRITE_AQUARIUM_MON = true }

local function monIcon(world, radius, sight)
  local ext = math.floor(sight / 2 ^ world.monExtSpeciesBit) % 2
  return { species = radius + ext * 256, form = sight % 32 }
end

-- One `object_event` (macros/scripts/maps.asm): sprite, y, x, movement,
-- radius, palette, time and type (a nibble each), sight, dw script, dw flag.
function World:readObjectEvent(bank, address, index)
  local consts, rom = self.manifest.constants, self.rom
  local raw = rom:bytes(bank, address, 8)
  local spriteId, movement, radius, palette = raw[1], raw[4], raw[5], raw[6]
  local time, kind, sight = math.floor(raw[7] / 16), raw[7] % 16, raw[8]
  local pointer, flag = rom:word(bank, address + 8), rom:word(bank, address + 10)
  local object = {
    index = index,
    spriteId = spriteId,
    sprite = nameOf(consts.spriteOrder, spriteId + 1) or spriteId,
    y = raw[2] - 4,
    x = raw[3] - 4,
    movementId = movement,
    movement = nameOf(consts.spriteMovementOrder, movement + 1) or movement,
    radius = { y = math.floor(radius / 16), x = radius % 16 },
    -- PAL_NPC_* = PAL_OW_* + 1; 0 keeps the sheet's own palette.
    paletteId = palette > 0 and palette - 1 or nil,
    palette = palette > 0 and nameOf(consts.owPaletteOrder, palette) or nil,
    -- A mask of (1 << MORN/DAY/NITE/EVE); $ff is every time, as in Crystal
    -- (the nibble holds $f for it).
    timeOfDay = time == 0xf and 0xff or time,
    typeId = kind,
    type = nameOf(consts.objectTypeOrder, kind + 1) or kind,
    sight = sight,
    script = pointer,
    scriptKey = hex(bank, pointer),
    eventFlag = flag ~= 0xffff and flag or nil,
  }
  if kind == OBJECTTYPE_ITEMBALL then
    object.item, object.quantity = pointer % 256, math.floor(pointer / 256)
  end
  if MON_SPRITES[object.sprite] then
    object.radius = nil
    object.monIcon = monIcon(consts.world, radius, sight)
  end
  return object
end

-- The MapScriptHeader (macros/scripts/maps.asm, home/map.asm
-- _LoadMapAttributes_ReadEvents): six counted lists, back to back.
function World:readMapScriptHeader(bank, address)
  local consts = self.manifest.constants
  local world = consts.world
  local rom = self.rom
  local cursor = address
  local function count()
    local n = rom:byte(bank, cursor)
    cursor = cursor + 1
    return n
  end

  local sceneScripts = {}
  for i = 0, count() - 1 do
    local script = rom:word(bank, cursor)
    sceneScripts[i] = { sceneId = i, script = script, scriptKey = hex(bank, script) }
    cursor = cursor + world.sceneScriptSize
  end

  local callbacks = {}
  for _ = 1, count() do
    local kind = rom:byte(bank, cursor)
    local script = rom:word(bank, cursor + 1)
    callbacks[#callbacks + 1] = {
      type = kind,
      callback = nameOf(consts.mapCallbackOrder, kind + 1) or kind,
      script = script,
      scriptKey = hex(bank, script),
    }
    cursor = cursor + world.callbackSize
  end

  local warps = {}
  for i = 1, count() do
    local destGroup = rom:byte(bank, cursor + 3)
    local destMap = rom:byte(bank, cursor + 4)
    warps[i] = {
      y = rom:byte(bank, cursor), x = rom:byte(bank, cursor + 1),
      destWarp = rom:byte(bank, cursor + 2),
      destGroup = destGroup, destMapNum = destMap,
      destMap = self:mapIdName(destGroup, destMap),
    }
    cursor = cursor + world.warpEventSize
  end

  local coordEvents = {}
  for i = 1, count() do
    local script = rom:word(bank, cursor + 3)
    coordEvents[i] = {
      sceneId = rom:byte(bank, cursor),
      y = rom:byte(bank, cursor + 1), x = rom:byte(bank, cursor + 2),
      script = script, scriptKey = hex(bank, script),
    }
    cursor = cursor + world.coordEventSize
  end

  local bgEvents = {}
  for i = 1, count() do
    local kind = rom:byte(bank, cursor + 2)
    local ev = { y = rom:byte(bank, cursor), x = rom:byte(bank, cursor + 1), kind = kind }
    if kind >= world.bgEventItem then
      -- BGEVENT_ITEM + item: the item rides in the type byte and the word is
      -- the event flag that marks it found.
      ev.event = "BGEVENT_ITEM"
      ev.item = kind - world.bgEventItem
      ev.eventFlag = rom:word(bank, cursor + 3)
    else
      ev.event = nameOf(consts.bgEventOrder, kind + 1) or kind
      if kind == BGEVENT_JUMPSTD then
        ev.std = rom:byte(bank, cursor + 3)
        ev.stdScript = nameOf(consts.stdScriptNames, ev.std + 1)
        ev.stdArg = rom:byte(bank, cursor + 4)
      else
        local pointer = rom:word(bank, cursor + 3)
        if CONDITIONAL_BG[kind] then
          -- `dw event` and the script right after it (BGEventJumptable
          -- .thenread: inc hl twice and run from there).
          ev.eventFlag = inWindow(bank, pointer) and rom:word(bank, pointer) or nil
          ev.script = pointer + 2
        else
          ev.script = pointer
        end
        ev.scriptKey = hex(bank, ev.script)
      end
    end
    bgEvents[i] = ev
    cursor = cursor + world.bgEventSize
  end

  local objectCount = count()
  local objectEventsAddr = cursor
  local objects = {}
  for i = 1, objectCount do
    objects[i] = self:readObjectEvent(bank, cursor, i)
    cursor = cursor + world.objectEventSize
  end

  return {
    sceneScripts = sceneScripts, callbacks = callbacks, warps = warps,
    coordEvents = coordEvents, bgEvents = bgEvents, objects = objects,
    objectEventsAddr = objectEventsAddr,
  }
end

function World:extractMaps()
  self:beginStage("Maps")
  local consts = self.manifest.constants
  local world = consts.world
  local attributesBank = self:symbol("NewBarkTown_MapAttributes").bank
  local out = {}
  local skipped = {}
  for index, name in ipairs(consts.mapOrder) do
    local spec = self.manifest.maps[name]
    local header = self:readMapHeader(spec.group, spec.map)
    local at = header and header.attributes
    if not (header and inWindow(attributesBank, at)) then
      skipped[#skipped + 1] = name
    else
      local bank = attributesBank
      local width = self.rom:byte(bank, at + 2)
      local height = self.rom:byte(bank, at + 1)
      assert(width == spec.width and height == spec.height,
        name .. ": attributes dims mismatch manifest")
      local blocksBank = self.rom:byte(bank, at + 3)
      local blocksAddr = self.rom:word(bank, at + 4)
      local eventsBank = self.rom:byte(bank, at + 6)
      local eventsAddr = self.rom:word(bank, at + 7)
      local flags = self.rom:byte(bank, at + 9)

      local blocks = {}
      if inWindow(blocksBank, blocksAddr) then
        local raw = self:lzAt(blocksBank, blocksAddr)
        assert(#raw >= width * height, name .. ": block data shorter than the map")
        for i = 1, width * height do blocks[i] = raw[i] end
      end
      local events = inWindow(eventsBank, eventsAddr)
        and self:readMapScriptHeader(eventsBank, eventsAddr) or {}
      local paletteId = header.palette % world.inDarkness

      out[name] = {
        id = name,
        generation = 2,
        engine = "polished",
        group = spec.group, map = spec.map,
        width = width, height = height,
        borderBlock = self.rom:byte(bank, at),
        tileset = nameOf(consts.tilesetOrder, header.tileset) or header.tileset,
        tilesetId = header.tileset,
        environment = nameOf(consts.environmentOrder, header.environment + 1) or header.environment,
        environmentId = header.environment,
        sign = nameOf(consts.signOrder, header.sign + 1) or header.sign,
        landmark = header.landmark,
        music = header.music,
        -- The phone nibble is TRUE to block calls, so zero means service.
        phoneService = header.phone == 0,
        palette = nameOf(consts.paletteOrder, paletteId + 1) or paletteId,
        paletteId = paletteId,
        -- IN_DARKNESS: a cave that needs Flash (DarknessBGPalette).
        inDarkness = header.palette >= world.inDarkness,
        blocks = blocks,
        blockdata = { bank = blocksBank, address = blocksAddr, compressed = true },
        connections = self:readConnections(bank, at + 10, flags),
        warps = events.warps or {},
        coordEvents = events.coordEvents or {},
        bgEvents = events.bgEvents or {},
        objects = events.objects or {},
        objectEventsAddr = events.objectEventsAddr,
        sceneScripts = events.sceneScripts or {},
        callbacks = events.callbacks or {},
        -- Polished keeps scripts and events in one MapScriptHeader.
        scripts = { bank = eventsBank, address = eventsAddr },
        events = { bank = eventsBank, address = eventsAddr },
        source = ("ROM:MapGroupPointers[%d][%d]"):format(spec.group, spec.map),
      }
    end
    self:tick("Maps", index, #consts.mapOrder)
  end
  self.skippedMaps = skipped
  self:extractRoofs()
  self:write("maps", out)
  return out
end

-- ---------------------------------------------------------------- sprites

-- SpriteHeaders (data/sprites/sprites.asm): `dab` sheet, then
-- ((type - 1) << 6) | palette.  Row n is sprite id n + 1, for the first
-- NUM_OVERWORLD_SPRITES ids; the ids above are Pokemon and variable sprites
-- that the engine resolves at run time.  Each sheet is LZ, 16x16 frames of
-- four tiles stacked into a 16-pixel-wide strip, like Crystal's.
function World:extractSprites()
  self:beginStage("Overworld sprites")
  local consts = self.manifest.constants
  local world = consts.world
  local at = self:symbol("SpriteHeaders")
  local count = consts.numOverworldSprites
  local out, written = {}, {}
  for id = 1, count do
    local name = nameOf(consts.spriteOrder, id + 1) or ("SPRITE_%02X"):format(id)
    local row = at.address + (id - 1) * world.spriteDataLength
    local pointer = self.rom:word(at.bank, row)
    local bank = self.rom:byte(at.bank, row + 2)
    local typePal = self.rom:byte(at.bank, row + 3)
    local spriteType = math.floor(typePal / 64) + 1
    local palette = typePal % 64
    local pixels = inWindow(bank, pointer) and self:lzAt(bank, pointer) or {}
    local tiles = math.floor(#pixels / 16)
    local frames = math.floor(tiles / 4)
    local key = hex(bank, pointer)
    local base = name:lower():gsub("^sprite_", "")
    if tiles > 0 and not written[key] then
      -- Two tiles a row.  Every sheet is whole 16x16 frames except
      -- BIG_GYARADOS_SPRITE's 30 tiles (GetSprite: 15 a half), which keep
      -- their order for the engine to lay out.
      local rowsOfTiles = math.ceil(tiles / 2)
      for i = #pixels + 1, rowsOfTiles * 32 do pixels[i] = 0 end
      for i = #pixels, rowsOfTiles * 32 + 1, -1 do pixels[i] = nil end
      self:write2bpp(pixels, 16, rowsOfTiles * 8, "sprites/" .. base .. ".png", true)
      written[key] = "assets/generated/sprites/" .. base .. ".png"
    end
    out[name] = {
      id = name,
      index = id,
      engine = "polished",
      source = ("ROM:SpriteHeaders[%d]"):format(id - 1),
      image = written[key],
      tiles = tiles,
      frames = frames,
      walker = frames >= 6,
      spriteType = nameOf(consts.spriteTypeOrder, spriteType) or spriteType,
      palette = nameOf(consts.owPaletteOrder, palette + 1) or palette,
      paletteId = palette,
    }
    self:tick("Overworld sprites", id, count)
  end
  self:write("sprites", out)
  return out
end

-- ---------------------------------------------------------------- decorations

-- DecorationAttributes (data/decorations/attributes.asm): six bytes a row,
-- type, name, command, event flag (dw) and the tile or sprite byte; row n is
-- DECO_* n.  The table has no exported label in the build's symbols this
-- manifest was made from, so it is found through its only reader,
-- GetDecorationData (engine/overworld/decorations.asm):
--
--   ld hl, DecorationAttributes / ld bc, 6 / rst AddNTimes / ret
--
-- in the same bank as the table (it is INCLUDEd right after the code).  The
-- byte pattern must occur exactly once; otherwise the stage writes no rows.
-- (`%z` is the zero byte: LuaJIT patterns stop at a literal one.)
-- Rows run while the type byte is a decoration type (1-6).
local DECO_ROW_BYTES = 6
local DECO_TYPES = 6
local GET_DECORATION_DATA = "\33(..)\1\6%z[\199\207\215\223\231\239\247\255]\201"

function World:findDecorationAttributes()
  local data = self.rom.data
  local first, _, pointer = data:find(GET_DECORATION_DATA)
  if not first then return nil, "GetDecorationData not found" end
  if data:find(GET_DECORATION_DATA, first + 1) then
    return nil, "GetDecorationData pattern is not unique"
  end
  local bank = math.floor((first - 1) / 0x4000)
  local address = pointer:byte(1) + pointer:byte(2) * 0x100
  if not inWindow(bank, address) then return nil, "pointer outside its bank" end
  return { bank = bank, address = address }
end

-- DecorationNames (data/decorations/names.asm): `li` strings, read through
-- their only reader, GetDecoName's ._getdeconame:
--
--   push bc / ld hl, DecorationNames / call GetNthString / ld d, h /
--   ld e, l / pop bc / ret
--
-- in the same bank as the list.  Answers the names from index 0 (Cancel),
-- or nil and why.
local DECORATION_NAMES = "\197\33(..)\205..\84\93\193\201"
local DECORATION_NAME_COUNT = 27 -- NUM_DECO_NAMES

function World:readDecorationNames()
  local data = self.rom.data
  local first, _, pointer = data:find(DECORATION_NAMES)
  if not first then return nil, "GetDecoName's name lookup not found" end
  if data:find(DECORATION_NAMES, first + 1) then return nil, "name lookup pattern is not unique" end
  local bank = math.floor((first - 1) / 0x4000)
  local address = pointer:byte(1) + pointer:byte(2) * 0x100
  if not inWindow(bank, address) then return nil, "name list outside its bank" end
  local names = {}
  for i = 0, DECORATION_NAME_COUNT - 1 do
    names[i], address = self.text:string(bank, address)
  end
  return names, ("ROM:DecorationNames %s"):format(hex(bank, pointer:byte(1) + pointer:byte(2) * 0x100))
end

-- MomItems_1 and MomItems_2 (data/items/mom_phone.asm): `momitem` rows of
-- eight bytes, `dt trigger, dt cost, db kind, db item` (`dt` is three
-- bytes, big-endian).  No label is
-- exported, so MomItems_2 is found by its first four triggers (900, 4000,
-- 7000, 10000 saved, Polished's and Crystal's alike); MomItems_1 is the
-- five rows right before it.  `item` is an item number for kind 1
-- (MOM_ITEM) and a DECO_* row for kind 2 (MOM_DOLL).
local MOM_ITEMS_2 = "%z\3\132.....%z\15\160.....%z\27\88.....%z\39\16"
local MOM_ROW = 8

function World:readMomItems()
  local data = self.rom.data
  local first = data:find(MOM_ITEMS_2)
  if not first then return nil, nil, "MomItems_2 not found" end
  if data:find(MOM_ITEMS_2, first + 1) then return nil, nil, "MomItems_2 pattern is not unique" end
  local offset = first - 1
  local function row(at)
    local b = { data:byte(at + 1, at + MOM_ROW) }
    return {
      trigger = b[1] * 0x10000 + b[2] * 0x100 + b[3],
      cost = b[4] * 0x10000 + b[5] * 0x100 + b[6],
      kind = b[7], item = b[8],
    }
  end
  local items2 = {}
  for i = 0, 15 do
    local r = row(offset + i * MOM_ROW)
    if (r.kind ~= 1 and r.kind ~= 2) or (i > 0 and r.trigger <= items2[i].trigger) then break end
    items2[i + 1] = r
  end
  local items1 = {}
  for i = 0, 4 do items1[i + 1] = row(offset - (5 - i) * MOM_ROW) end
  for _, r in ipairs(items1) do
    if r.trigger ~= 0 or (r.kind ~= 1 and r.kind ~= 2) then return nil, nil, "MomItems_1 is not five rows" end
  end
  local bank = math.floor(offset / 0x4000)
  return items1, items2, ("ROM:MomItems_2 %s"):format(hex(bank, offset % 0x4000 + (bank > 0 and 0x4000 or 0)))
end

function World:extractDecorations()
  self:beginStage("Decorations")
  local at, why = self:findDecorationAttributes()
  local rows2 = {}
  if at then
    local row = 0
    while true do
      local address = at.address + row * DECO_ROW_BYTES
      if not inWindow(at.bank, address + DECO_ROW_BYTES - 1) then break end
      local kind = self.rom:byte(at.bank, address)
      if kind < 1 or kind > DECO_TYPES then break end
      rows2[row] = {
        type = kind,
        name = self.rom:byte(at.bank, address + 1),
        command = self.rom:byte(at.bank, address + 2),
        flag = self.rom:word(at.bank, address + 3),
        sprite = self.rom:byte(at.bank, address + 5),
      }
      row = row + 1
    end
  end
  local out = {
    engine = "polished",
    source = at and ("ROM:DecorationAttributes %s"):format(hex(at.bank, at.address))
      or ("not found: " .. tostring(why)),
    -- row index = DECO_* id, from 0
    rows = rows2,
  }
  -- Phase 25, PR 1: the names (DecorationNames, from 0) and Mom's two
  -- shopping lists, whose dolls are rows of the table above.
  out.names, out.namesSource = self:readDecorationNames()
  out.momItems1, out.momItems2, out.momSource = self:readMomItems()
  self:write("decorations", out)
  self:tick("Decorations", 1, 1)
  return out
end

return World
