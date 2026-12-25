-- Polished Crystal's world stages: palettes, tilesets, maps (with roofs) and
-- overworld sprites (docs/dev/phase1-plan.md, PR 3).
--
-- A mixin: Extractor.lua copies these methods onto itself, so `self` is the
-- extractor and every inherited primitive (rom reads, colours, write2bpp) is
-- at hand.  The cache keeps Crystal's file names and table shapes where the
-- data is the same (maps.lua, tilesets.lua, palettes.lua, roofs.lua,
-- sprites.lua) and adds fields where Polished differs.  What differs, checked
-- against polishedcrystal v3.2.3:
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
--     The palette is per block tile (Attr), not per tile id.
--   * Outdoor tilesets take tiles $0a-$12 from the map group's roof.
--   * Environment colours are relative offsets (`dr`), four times of day
--     (morn, day, nite, eve), and SpecialBGPalettes rules win over them.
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
local ENV_SLOTS = 8            -- EnvironmentColorsPointers: unused slot + 7
local ENV_ROW_PALETTES = 7     -- LoadMapPals copies 7; the 8th is the text's
local ROOF_PAIR_BYTES = 4      -- two colours, PAL_BG_ROOF colours 1 and 2
local OVERCAST_ROOF_ROWS = 3   -- Azalea, Lake of Rage, Goldenrod
local SPECIAL_PAL_PALETTES = 7 -- LoadSevenBGPalettes
local MART_BLUE_SLOT = 2       -- MartSpecialCase: PAL_BG_GREEN
local SHEET_WIDTH = 128        -- tileset sheets: 16 tiles a row
local SHEET_TILES = 512        -- two VRAM banks of 256 tile ids
local GFX_TILES = 0x7f         -- _DoLoadTilesetGFX: c = $7f
local GFX2_FIRST_ID = 0x80     -- GFX2 goes to vTiles4, ids $80-$fe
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

-- One SpecialBGPalettes rule (data/maps/palettes.asm, engine/tilesets/
-- tileset_palettes.asm LoadSpecialMapPalette): a selector with its operand,
-- a type, and a word in the table's bank.  The first rule that matches wins.
local SELECTORS = { "map", "landmark", "tileset", "overcast", "darkness" }
local SPECIAL_TYPES = { "single", "timeOfDay", "routine" }
local SPECIAL_ROUTINES = { "PokeCenterSpecialCase", "MartSpecialCase" }

function World:readSpecialPalettes(sources)
  local consts = self.manifest.constants
  local at = self:symbol("SpecialBGPalettes")
  local routines = {}
  for _, label in ipairs(SPECIAL_ROUTINES) do
    local s = self.symbols[label]
    if s then routines[s[2]] = label end
  end
  local rules, cursor = {}, at.address
  for _ = 1, 255 do
    local selector = self.rom:byte(at.bank, cursor)
    if selector == 0 then break end
    local rule = { selector = SELECTORS[selector] or selector }
    cursor = cursor + 1
    if selector == 1 then
      rule.group = self.rom:byte(at.bank, cursor)
      rule.map = self.rom:byte(at.bank, cursor + 1)
      rule.mapId = self:mapIdName(rule.group, rule.map)
      cursor = cursor + 2
    elseif selector == 2 then
      rule.landmark = self.rom:byte(at.bank, cursor)
      cursor = cursor + 1
    elseif selector == 3 then
      rule.tilesetId = self.rom:byte(at.bank, cursor)
      rule.tileset = nameOf(consts.tilesetOrder, rule.tilesetId)
      cursor = cursor + 1
    end
    local kind = self.rom:byte(at.bank, cursor)
    local source = self.rom:word(at.bank, cursor + 1)
    cursor = cursor + 3
    rule.type = SPECIAL_TYPES[kind] or kind
    if kind == 3 then
      rule.routine = routines[source] or hex(at.bank, source)
    elseif inWindow(at.bank, source) then
      local key = hex(at.bank, source)
      if not sources[key] then
        if kind == 1 then
          sources[key] = self:palettes(at.bank, source, SPECIAL_PAL_PALETTES)
        else
          local byTime = {}
          for day, name in ipairs(DAYTIMES) do
            byTime[name] = self:palettes(at.bank,
              source + (day - 1) * 8 * PALETTE_SIZE, SPECIAL_PAL_PALETTES)
          end
          sources[key] = byTime
        end
      end
      rule.source = key
    end
    rules[#rules + 1] = rule
  end
  return rules
end

function World:extractPalettes()
  self:beginStage("Palettes")
  local consts = self.manifest.constants
  local world = consts.world
  local steps = 5

  -- The pool every environment row indexes.
  local bgAt = self:symbol("TilesetBGPalette")
  local bg = self:palettes(bgAt.bank, bgAt.address, BG_PALETTES)

  -- environment -> time of day -> 7 pool indices, 1-based into `bg`.  Each
  -- slot is a `dr`: a byte offset from the slot's own address.
  local envAt = self:symbol("EnvironmentColorsPointers")
  local environments = {}
  for slot = 1, ENV_SLOTS - 1 do
    local name = nameOf(consts.environmentOrder, slot)
    local entry = envAt.address + slot
    local row = entry + self.rom:byte(envAt.bank, entry)
    if name and inWindow(envAt.bank, row) then
      local byTime = {}
      for day, time in ipairs(DAYTIMES) do
        local indices = {}
        for i = 0, ENV_ROW_PALETTES - 1 do
          indices[i + 1] = self.rom:byte(envAt.bank, row + (day - 1) * 8 + i) + 1
        end
        byTime[time] = indices
      end
      environments[name] = byTime
    end
  end
  self:tick("Palettes", 1, steps)

  -- Roof colour pairs: one row per map group (group 0 included), morn/day,
  -- nite and eve; the overcast table has one row per overcast index - 1.
  local function roofRows(label, count)
    local at = self:symbol(label)
    local rows = {}
    for row = 0, count - 1 do
      local base = at.address + row * ROOF_PAIR_BYTES * 3
      rows[row] = {
        mornDay = self:colors(at.bank, base, 2),
        nite = self:colors(at.bank, base + ROOF_PAIR_BYTES, 2),
        eve = self:colors(at.bank, base + ROOF_PAIR_BYTES * 2, 2),
      }
    end
    return rows
  end
  local roofs = roofRows("RoofPals", world.numMapGroups + 1)
  local overcastRoofs = roofRows("OvercastRoofPals", OVERCAST_ROOF_ROWS)
  self:tick("Palettes", 2, steps)

  local sources = {}
  local special = self:readSpecialPalettes(sources)
  local function seven(label)
    local at = self:symbol(label)
    return self:palettes(at.bank, at.address, SPECIAL_PAL_PALETTES)
  end
  local martBlue = self:symbol("MartBluePalette")
  local genericMart = self:symbol("GenericMart_BlockData")
  self:tick("Palettes", 3, steps)

  -- Object palettes (engine/gfx/sprite_palettes.asm): the time-of-day sets
  -- are time-major, NUM_OW_TIME_OF_DAY_PALS rows per time; single-object
  -- palettes follow them in the id space; darkness has one of each.
  local tod, single = world.owTimeOfDayPals, world.owIndividualPals
  local function byTime(label)
    local at = self:symbol(label)
    local out = {}
    for day, time in ipairs(DAYTIMES) do
      out[time] = self:palettes(at.bank, at.address + (day - 1) * tod * PALETTE_SIZE, tod)
    end
    return out
  end
  local singleAt = self:symbol("SingleObjectPals")
  local darkAt = self:symbol("DarknessOBPalette")
  local objects = byTime("MapObjectPals")
  local overcastObjects = byTime("OvercastOBPalette")
  local singleObjects = self:palettes(singleAt.bank, singleAt.address, single)
  local darknessObjects = self:palettes(darkAt.bank, darkAt.address, tod + single)
  self:tick("Palettes", 4, steps)

  local data = {
    generation = 2,
    engine = "polished",
    source = "ROM:TilesetBGPalette/EnvironmentColorsPointers/SpecialBGPalettes/"
      .. "RoofPals/MapObjectPals",
    daytimes = { DAYTIMES[1], DAYTIMES[2], DAYTIMES[3], DAYTIMES[4] },
    roofSlot = 7, -- PAL_BG_ROOF + 1; the pair goes over its colours 1 and 2
    bg = bg,
    environments = environments,
    roofs = roofs,
    overcastRoofs = overcastRoofs,
    -- LoadMapPals puts the group's pair on TOWN, ROUTE and ISOLATED maps
    -- (roof drawing or not) and never on the snowtop tileset; an overcast
    -- map takes overcastRoofs[index - 1] instead.
    roofEnvironments = { "TOWN", "ROUTE", "ISOLATED" },
    roofSkipTileset = nameOf(consts.tilesetOrder, world.snowtopTileset),
    -- Checked before the environment, first match wins.  `source` keys
    -- specialSources; a `routine` rule names the code that picks palettes
    -- (PokeCenterSpecialCase: pokeCenter, then a region floor colour over
    -- the roof slot; MartSpecialCase: mart, then martBlue over slot 2 when
    -- the map uses genericMartBlocks).
    special = special,
    specialSources = sources,
    pokeCenter = seven("PokeCenterPalette"),
    mart = seven("MartPalette"),
    martBlue = self:colors(martBlue.bank, martBlue.address, 4),
    martBlueSlot = MART_BLUE_SLOT + 1,
    genericMartBlocks = { bank = genericMart.bank, address = genericMart.address },
    objects = objects,
    overcastObjects = overcastObjects,
    singleObjects = singleObjects,
    darknessObjects = darknessObjects,
    timeOfDayObjectPalettes = tod,
    objectPaletteOrder = consts.owPaletteOrder,
  }
  self:write("palettes", data)
  self:tick("Palettes", steps, steps)
  return data
end

-- ---------------------------------------------------------------- tilesets

-- Copies up to `limit` tiles of decompressed 2bpp into the sheet at `first`.
local function placeTiles(sheet, pixels, first, limit, skipFrom, skipTo)
  local tiles = math.min(limit, math.floor(#pixels / 16))
  for tile = 0, tiles - 1 do
    if not (skipFrom and tile >= skipFrom and tile <= skipTo) then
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

function World:extractTilesets()
  self:beginStage("Tilesets")
  local consts = self.manifest.constants
  local world = consts.world
  local order = consts.tilesetOrder
  local at = self:symbol("Tilesets")
  local length = world.tilesetLength
  local out = {}
  local animAt = self.symbols.DoneTileAnimation
  local animBank = animAt and animAt[1]
  local animStrips = {}
  for id, name in ipairs(order) do
    local row = at.address + (id - 1) * length
    local dataBank = self.rom:byte(at.bank, row)
    local meta = self.rom:word(at.bank, row + 1)
    local coll = self.rom:word(at.bank, row + 3)
    local attr = self.rom:word(at.bank, row + 5)
    local gfx = {}
    for g = 0, 2 do
      gfx[g] = {
        bank = self.rom:byte(at.bank, row + 7 + g * 3),
        address = self.rom:word(at.bank, row + 8 + g * 3),
      }
    end
    local anim = self.rom:word(at.bank, row + 16)

    -- The sheet is VRAM as LoadTilesetGFX leaves it: index = bank * 256 +
    -- tile id.  GFX0 -> bank 0 ids $00-$7e, GFX1 -> bank 1 ids $00-$7e,
    -- GFX2 -> bank 1 ids $80-$fe; bank 0 $80-$ff is the font.  Outdoor
    -- tilesets leave $0a-$12 to the map group's roof.
    local outdoor = id < world.noRoofTilesets
    local sheet = {}
    for i = 1, SHEET_TILES * 16 do sheet[i] = 0 end
    local roofLast = ROOF_FIRST_TILE + world.roofLength - 1
    placeTiles(sheet, self:readFarGfx(gfx[0].bank, gfx[0].address), 0, GFX_TILES,
      outdoor and ROOF_FIRST_TILE or nil, outdoor and roofLast or nil)
    placeTiles(sheet, self:readFarGfx(gfx[1].bank, gfx[1].address), 256, GFX_TILES)
    placeTiles(sheet, self:readFarGfx(gfx[2].bank, gfx[2].address),
      256 + GFX2_FIRST_ID, GFX_TILES)
    local base = name:lower():gsub("^tileset_", "")
    local height = SHEET_TILES / (SHEET_WIDTH / 8) * 8
    self:write2bpp(sheet, SHEET_WIDTH, height, "tilesets/" .. base .. ".png")

    local blocks, attributes, collision = {}, {}, {}
    if inWindow(dataBank, meta) then
      blocks = rows(self:lzAt(dataBank, meta), BLOCK_TILES)
      attributes = rows(self:lzAt(dataBank, attr), BLOCK_TILES)
      collision = rows(self:lzAt(dataBank, coll), COLLISION_BYTES)
    end

    out[name] = {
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
      animAddress = anim ~= 0 and anim or nil,
      animProgram = anim ~= 0 and animBank and self:readTilesetAnim(animBank, anim, animStrips) or nil,
      data = { bank = dataBank, meta = meta, collision = coll, attributes = attr },
    }
    self:tick("Tilesets", id, #order)
  end
  self:write("tilesets", out)
  return out
end

-- The functions a tileset animation row can name (engine/tilesets/
-- tileset_anims.asm: `dw argument, function`, all in _AnimateTileset's bank),
-- reverse-mapped by address (docs/dev/tile-anims-plan.md).
local ANIM_FUNCTIONS = {
  "DoneTileAnimation", "StandingTileFrame", "StandingTileFrame8", "DoNothing",
  "ScrollTileRightLeft", "ScrollTileRight", "ScrollTileLeft", "ScrollTileUp", "ScrollTileDown",
  "WriteTileToBuffer", "ReadTileFromBuffer",
  "AnimateWaterTile", "AnimateKantoWaterTile", "AnimateFarawayWaterTile",
  "AnimateRainPuddleTile", "AnimateRainWaterTile", "AnimateFlowerTile", "AnimateKantoFlowerTile",
  "AnimateWhirlpoolTile", "AnimateTowerPillarTile", "AnimateTinyWaterTile", "AnimateFountain",
  "AnimateLCDTile", "SpinnerAnimation",
  "LavaBubbleAnim1", "LavaBubbleAnim2", "LavaBubbleAnim3", "LavaBubbleAnim4",
  "ForestTreeLeftAnimation", "ForestTreeRightAnimation",
  "ForestTreeLeftAnimation2", "ForestTreeRightAnimation2",
  "ForestTree2LeftAnimation", "ForestTree2RightAnimation",
  "ForestTree2LeftAnimation2", "ForestTree2RightAnimation2",
  "FlickeringCaveEntrancePalette",
}
local ANIM_MAX_ROWS = 64
local VTILES2 = 0x9000

-- The routines that copy frames into a tile (PR 2): where their frames are
-- and how many, and the tile they write when the row's argument does not
-- name it.  `pointer` routines take a `dw vTiles2 tile, frames` pair in the
-- bank instead (WhirlpoolFrames1, FarawayWaterFrames1, TinyWaterTileFrames,
-- TowerPillarTilePointer1, ...).
local ANIM_FRAMES = {
  AnimateWaterTile = { label = "AnimateWaterTile.WaterTileFrames", count = 4 },
  AnimateKantoWaterTile = { label = "AnimateKantoWaterTile.KantoWaterTileFrames", count = 4 },
  AnimateRainPuddleTile = { label = "AnimateRainPuddleTile.RainPuddleTileFrames", count = 8 },
  AnimateRainWaterTile = { label = "AnimateRainWaterTile.RainWaterTileFrames", count = 8 },
  AnimateFountain = { label = "AnimateFountain.FountainTile1", count = 5 },
  AnimateFlowerTile = { label = "AnimateFlowerTile.FlowerTileFrames", count = 2, tile = 0x03 },
  AnimateKantoFlowerTile = { label = "AnimateKantoFlowerTile.KantoFlowerTileFrames", count = 4, tile = 0x03 },
  AnimateLCDTile = { label = "AnimateLCDTile.LCDTileFrames", count = 8, tile = 0x5e },
  LavaBubbleAnim1 = { label = "LavaBubbleFrames", count = 4, tile = 0x5b },
  LavaBubbleAnim2 = { label = "LavaBubbleFrames", count = 4, tile = 0x38 },
  LavaBubbleAnim3 = { label = "LavaBubbleFrames", count = 4, tile = 0x3d },
  LavaBubbleAnim4 = { label = "LavaBubbleFrames", count = 4, tile = 0x3c },
  AnimateWhirlpoolTile = { pointer = true, count = 4 },
  AnimateFarawayWaterTile = { pointer = true, count = 8 },
  AnimateTinyWaterTile = { pointer = true, count = 2 },
  AnimateTowerPillarTile = { pointer = true, count = 5 },
  -- PR 3: the gated ones (the cart reads their gates, TileAnims.GATE).
  SpinnerAnimation = { label = "SpinnerAnimation.SpinnerTileFrames", count = 2, tile = 0x50 },
  ForestTreeLeftAnimation = { label = "ForestTreeLeftFrames", count = 2, tile = 0x50 },
  ForestTreeLeftAnimation2 = { label = "ForestTreeLeftFrames", count = 2, tile = 0x50 },
  ForestTreeRightAnimation = { label = "ForestTreeRightFrames", count = 2, tile = 0x53 },
  ForestTreeRightAnimation2 = { label = "ForestTreeRightFrames", count = 2, tile = 0x53 },
  ForestTree2LeftAnimation = { label = "ForestTree2LeftFrames", count = 2, tile = 0x5c },
  ForestTree2LeftAnimation2 = { label = "ForestTree2LeftFrames", count = 2, tile = 0x5c },
  ForestTree2RightAnimation = { label = "ForestTree2RightFrames", count = 2, tile = 0x5f },
  ForestTree2RightAnimation2 = { label = "ForestTree2RightFrames", count = 2, tile = 0x5f },
}

-- One routine's frames as an 8 x (count * 8) strip, written once per
-- address however many tilesets use it.
function World:animStrip(strips, bank, address, count)
  local key = ("%02x_%04x"):format(bank, address)
  if not strips[key] then
    local rel = "tilesets/anim/polished_" .. key .. ".png"
    self:write2bpp(self.rom:bytes(bank, address, count * 16), 8, count * 8, rel)
    strips[key] = "assets/generated/" .. rel
  end
  return strips[key]
end

-- The tile a row writes and the strip it copies from, on the row.
function World:resolveAnimRow(row, bank, strips)
  local spec = row.func and ANIM_FRAMES[row.func]
  if not spec then return end
  local tile, at = row.tile or spec.tile
  if spec.pointer then
    if not inWindow(bank, row.arg) then return end
    local dest = self.rom:word(bank, row.arg)
    if dest < VTILES2 or dest >= VTILES2 + 0x800 then return end
    tile, at = math.floor((dest - VTILES2) / 16), self.rom:word(bank, row.arg + 2)
  else
    local sym = self.symbols[spec.label]
    at = sym and sym[1] == bank and sym[2]
  end
  if not (tile and at and inWindow(bank, at)) then return end
  row.dest, row.count = tile, spec.count
  row.strip = self:animStrip(strips, bank, at, spec.count)
end

-- One tileset's program as the ROM has it: _AnimateTileset runs one row a
-- frame and DoneTileAnimation starts it over, so the row count is a pass.
-- Each row: the function's name (or nil when the address is not one of
-- ANIM_FUNCTIONS), the raw argument, and the vTiles2 tile the argument names
-- when it names one.  Interpreting it is the cart's (runtime/TileAnims.lua).
function World:readTilesetAnim(bank, address, strips)
  if not (address and inWindow(bank, address)) then return nil end
  local byAddress = {}
  for _, name in ipairs(ANIM_FUNCTIONS) do
    local at = self.symbols[name]
    if at and at[1] == bank then byAddress[at[2]] = name end
  end
  local program = {}
  for index = 0, ANIM_MAX_ROWS - 1 do
    local at = address + index * 4
    if at + 3 >= 0x8000 then return nil end
    local arg = self.rom:word(bank, at)
    local name = byAddress[self.rom:word(bank, at + 2)]
    local row = { func = name, arg = arg }
    if arg >= VTILES2 and arg < VTILES2 + 0x800 then row.tile = math.floor((arg - VTILES2) / 16) end
    if strips then self:resolveAnimRow(row, bank, strips) end
    program[#program + 1] = row
    if name == "DoneTileAnimation" then return { rows = program } end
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
        environment = nameOf(consts.environmentOrder, header.environment) or header.environment,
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
