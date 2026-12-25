-- Polished Crystal's graphics catalogue (docs/dev/phase1-plan.md, PR 7).
-- A mixin, like World.lua: Extractor.lua copies these methods onto itself.
--
-- Crystal's menu graphics stage reads one screen at a time, by label, and
-- most of those labels do not exist in Polished, whose menus were redrawn.
-- The manifest instead lists every graphic the ROM INCBINs under a label
-- (`graphics`: items, footprints, battle animations, the pack, the trainer
-- card, mail, the Pokedex, the PC...), except the ones the dedicated stages
-- read (pics, minis, icons, trainers, tilesets, overworld sprites).  This
-- stage decodes each one into a PNG named after its source file, and
-- `menu_gfx.lua` maps the label to it; a screen in phase 2 picks what it
-- needs from there.
--
-- Decoding follows the build: compressed graphics go through Polished's LZ,
-- raw ones are `size` bytes at their label (plus `offset` for a file
-- INCBIN'd right after another under the same label).  Tiles are laid out at
-- the source PNG's width, column-major when rgbgfx ran with -Z; a graphic the
-- build trimmed or deduplicated (`altered`) has no meaningful width and is
-- laid out 16 tiles to a row.

local ImageWriter = require("src.import.ImageWriter")

local Graphics = {}

local SHEET_TILES = 16

local function sortedKeys(map)
  local keys = {}
  for key in pairs(map) do keys[#keys + 1] = key end
  table.sort(keys)
  return keys
end

-- A 1bpp tile as a 2bpp one of a single shade: Copy1bppTileAsDark clears the
-- low plane (colour 2), Copy1bppTileAsLight the high one (colour 1).
local function shadedTile(rows, dark)
  local out = {}
  for _, row in ipairs(rows) do
    out[#out + 1] = dark and 0 or row
    out[#out + 1] = dark and row or 0
  end
  return out
end

-- The 32 tiles _LoadFontsBattleExtra leaves at BATTLEEXTRA_GFX_START
-- (engine/gfx/load_font.asm): a dark male sign, a light female sign and the
-- shiny star (CopyColoredMaleFemaleShinyTiles), then BattleExtrasGFX's 29.
-- The signs are the chosen font's; the sheet has FontNormal's.
local BATTLE_EXTRA_TILES = 32
local FONT_BASE, MALE, FEMALE = 0x80, 0xbe, 0xbf

function Graphics:battleExtraBytes()
  local font, star = self:symbol("FontNormal"), self:symbol("ShinyIconGFX")
  local function sign(char, dark)
    return shadedTile(self.rom:bytes(font.bank, font.address + (char - FONT_BASE) * 8, 8), dark)
  end
  local parts = {
    sign(MALE, true), sign(FEMALE, false),
    self.rom:bytes(star.bank, star.address, 16),
    self:decompressLz3Symbol("BattleExtrasGFX"),
  }
  local out = {}
  for _, part in ipairs(parts) do
    for _, byte in ipairs(part) do out[#out + 1] = byte end
  end
  for i = #out, BATTLE_EXTRA_TILES * 16 + 1, -1 do out[i] = nil end
  return out
end

-- The bytes of one catalogue entry.  BattleExtrasGFX comes as the screens
-- see it in VRAM, with the three tiles the game puts before it.
function Graphics:graphicBytes(entry)
  if entry.label == "BattleExtrasGFX" then return self:battleExtraBytes() end
  local at = self:symbol(entry.label)
  if entry.lz then return self:lzAt(at.bank, at.address + (entry.offset or 0)) end
  if (entry.size or 0) == 0 then return {} end
  return self.rom:bytes(at.bank, at.address + (entry.offset or 0), entry.size)
end

-- Decodes and saves one entry; returns its record for menu_gfx.lua.
function Graphics:writeGraphic(entry)
  local bytesPerTile = entry.bits * 8
  local raw = self:graphicBytes(entry)
  local tiles = math.floor(#raw / bytesPerTile)
  if tiles == 0 then return nil end
  local wide = SHEET_TILES
  if entry.width and not entry.altered then wide = math.max(1, math.floor(entry.width / 8)) end
  local high = math.ceil(tiles / wide)
  local length = wide * high * bytesPerTile
  local bytes = {}
  for i = 1, length do bytes[i] = raw[i] or 0 end
  if entry.columns and not entry.altered then
    bytes = ImageWriter.columnsToRows(bytes, wide, high, bytesPerTile)
  end
  local decode = entry.bits == 2 and ImageWriter.decode2bpp or ImageWriter.decode1bpp
  local relative = ("gfx/%s.png"):format(entry.file)
  self:save(decode(bytes, wide * 8, high * 8, true), relative)
  return {
    label = entry.label,
    offset = entry.offset,
    image = "assets/generated/" .. relative,
    tiles = tiles,
    width = wide * 8,
    height = high * 8,
    bits = entry.bits,
    columns = entry.columns or nil,
    altered = entry.altered or nil,
  }
end

function Graphics:extractMenuGfx()
  self:beginStage("Graphics")
  local catalog = self.manifest.graphics or {}
  local keys = sortedKeys(catalog)
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM: every INCBIN'd graphic in the manifest's catalogue",
    graphics = {},
  }
  local stats = { images = 0, failures = 0 }
  for index, key in ipairs(keys) do
    local ok, record = pcall(self.writeGraphic, self, catalog[key])
    if ok and record then
      out.graphics[key] = record
      stats.images = stats.images + 1
    elseif not ok then
      stats.failures = stats.failures + 1
      stats.lastError = tostring(record)
    end
    if index % 32 == 0 then self:tick("Graphics", index, #keys) end
  end
  self.graphicsStats = stats
  self:write("menu_gfx", out)
  self:tick("Graphics", #keys, #keys)
  return out
end

-- The battle screen's own colours (phase 5, PR 2): the tables
-- _CGB_BattleColors and the move info box read (engine/gfx/cgb_layouts.asm,
-- engine/gfx/color.asm), each a run of RGB555 words at its label.
--   hpBar       HPBarInteriorPals: green, yellow, red, two colours each
--               (colours 1 and 2 of PAL_BATTLE_BG_*_HP)
--   expGender   GenderAndExpBarPals: two colours (PAL_BATTLE_BG_EXP_GENDER)
--   status      StatusIconPals: one colour per GetStatusConditionIndex value
--               (OK, PSN, PAR, SLP, BRN, FRZ, TOX, FNT)
--   categories  CategoryIconPals: two colours per category
--   types       TypeIconPals: one colour per type, and one past the last
Graphics.STATUS_ORDER = { "OK", "PSN", "PAR", "SLP", "BRN", "FRZ", "TOX", "FNT" }

function Graphics:extractBattleUi()
  self:beginStage("Battle screen colours")
  local function run(label, count)
    local at = self:symbol(label)
    return self:colors(at.bank, at.address, count)
  end
  local constants = self.manifest.constants or {}
  local typeCount = 0
  for _, index in pairs(constants.types or {}) do typeCount = math.max(typeCount, index + 1) end
  local categories = constants.moveCategoryOrder or { "PHYSICAL", "SPECIAL", "STATUS" }
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:HPBarInteriorPals, GenderAndExpBarPals, StatusIconPals, CategoryIconPals, TypeIconPals",
    hpBar = {}, status = {}, categories = {}, types = {},
  }
  local hp = run("HPBarInteriorPals", 6)
  for i, key in ipairs({ "green", "yellow", "red" }) do
    out.hpBar[key] = { hp[i * 2 - 1], hp[i * 2] }
  end
  out.expGender = run("GenderAndExpBarPals", 2)
  local status = run("StatusIconPals", #Graphics.STATUS_ORDER)
  for i, key in ipairs(Graphics.STATUS_ORDER) do out.status[key] = status[i] end
  local cat = run("CategoryIconPals", #categories * 2)
  for i, key in ipairs(categories) do out.categories[key] = { cat[i * 2 - 1], cat[i * 2] } end
  -- NUM_TYPES + 1 rows: the last one is the "???" icon's.
  local types = run("TypeIconPals", typeCount + 1)
  for name, index in pairs(constants.types or {}) do out.types[name] = types[index + 1] end
  out.typeCount = typeCount
  self:write("battle_ui", out)
  return out
end

-- wPlayerGender's order: the rows of PackPals and PokegearInterfacePals.
Graphics.PLAYERS = { "male", "female", "enby", "beta" }

-- OverworldMonIconColors: two bytes a species, normal and shiny, each one
-- more than (light << 4 | dark), two PAL_OW_* numbers (DecodeMonIconPal).
-- Returns the dark ones and the light ones, { normal, shiny } by species.
function Graphics:readOverworldIconColors()
  local at = self:symbol("OverworldMonIconColors")
  local darks, lights = {}, {}
  for index, species in ipairs(self.manifest.constants.speciesOrder or {}) do
    local dark, light = {}, {}
    for shiny = 1, 2 do
      local pair = (self.rom:byte(at.bank, at.address + (index - 1) * 2 + shiny - 1) - 1) % 0x100
      dark[shiny], light[shiny] = pair % 16, math.floor(pair / 16)
    end
    darks[species], lights[species] = dark, light
  end
  return darks, lights
end

-- The summary screen's data (phase 5, PR 3; engine/pokemon/summary/*.asm):
--   abilities   AbilityDescriptions: a dw table of strings in its own bank,
--               one per ability in constants order ("\n" between lines)
--   itemIcons   ItemIconPointers: a dba table, one per item index; each
--               pointer is turned back into the graphic's label, which
--               menu_gfx.lua carries
--   itemColors  ItemIconPalettes (the same table as CaughtBallPals): two
--               colours per item index, index 0 being the Park Ball's
-- Phase 7, PR 1b (the item's icon in the text box, ShowItemIcon):
--   keyItemIcons  KeyItemIconPointers: a dba table indexed by the key item's
--                 number (row 0 is no item), named like itemIcons
--   keyItemColors KeyItemIconPalettes: two colours per key item, from key
--                 item 1 (LoadKeyItemIconPalette reads it from 4 bytes back)
--   tmColors      TMHMTypeIconPals: two colours per type, by the move's type
--                 number (LoadTMHMIconPalette); every TM and HM draws TMHMIcon
--   overworldIconPals  OverworldMonIconColors: a mon's PAL_OW_* index when
--                 its icon walks the map (a grotto's mon, GetOverworldMonIconPalette),
--                 by species, { normal, shiny }; the forms' rows past the
--                 species are not read
--   overworldIconLights  the same for the icon's light colour, which is
--                 colour 2 of that palette (CopyMonIconLightColor)
-- Kurt's Apricorn menu (ui/ApricornMenu.lua):
--   apricornIcon    ApricornIcon, the one picture every Apricorn draws
--   apricornColors  ApricornIconPalettes: two colours per Apricorn, by its
--                   number (RED_APRICORN 1 to PNK_APRICORN 7)
function Graphics:extractSummaryUi()
  self:beginStage("Summary screen data")
  local constants = self.manifest.constants or {}
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:AbilityDescriptions, ItemIconPointers, ItemIconPalettes, KeyItemIconPointers, "
      .. "KeyItemIconPalettes, TMHMTypeIconPals, OverworldMonIconColors, Characteristics, SummaryScreen_Egg, EggPic, "
      .. "ApricornIconPalettes",
    abilities = {}, itemIcons = {}, itemColors = {}, characteristics = {}, eggStatus = {},
    keyItemIcons = {}, keyItemColors = {}, tmColors = {}, tmIcon = "TMHMIcon",
    apricornIcon = "ApricornIcon", apricornColors = {},
  }
  local at = self:symbol("AbilityDescriptions")
  for index, id in ipairs(constants.abilityOrder or {}) do
    local address = self.rom:word(at.bank, at.address + (index - 1) * 2)
    if address >= 0x4000 and address < 0x8000 then
      out.abilities[id] = self.text:string(at.bank, address)
    end
  end
  -- Every graphic's address, to name the icon pointers.
  local byAddress = {}
  for label in pairs(self.manifest.graphics or {}) do
    local ok, where = pcall(self.symbol, self, label)
    if ok and where then byAddress[where.bank * 0x10000 + where.address] = label end
  end
  local itemOrder = (constants.items or {}).itemOrder or {}
  local icons = self:symbol("ItemIconPointers")
  for index, id in ipairs(itemOrder) do
    local row = icons.address + (index - 1) * 3
    local bank = self.rom:byte(icons.bank, row)
    local address = self.rom:word(icons.bank, row + 1)
    out.itemIcons[id] = byAddress[bank * 0x10000 + address]
  end
  local pals = self:symbol("ItemIconPalettes")
  local colors = self:colors(pals.bank, pals.address, #itemOrder * 2)
  for index, id in ipairs(itemOrder) do
    out.itemColors[id] = { colors[index * 2 - 1], colors[index * 2] }
  end
  local keyOrder = (constants.items or {}).keyItemOrder or {}
  local keyIcons = self:symbol("KeyItemIconPointers")
  for index, id in ipairs(keyOrder) do
    local row = keyIcons.address + index * 3
    local bank = self.rom:byte(keyIcons.bank, row)
    local address = self.rom:word(keyIcons.bank, row + 1)
    out.keyItemIcons[id] = byAddress[bank * 0x10000 + address]
  end
  local keyPals = self:symbol("KeyItemIconPalettes")
  local keyColors = self:colors(keyPals.bank, keyPals.address, #keyOrder * 2)
  for index, id in ipairs(keyOrder) do
    out.keyItemColors[id] = { keyColors[index * 2 - 1], keyColors[index * 2] }
  end
  local aprPals = self:symbol("ApricornIconPalettes")
  local aprColors = self:colors(aprPals.bank, aprPals.address, 7 * 2)
  for n = 1, 7 do out.apricornColors[n] = { aprColors[n * 2 - 1], aprColors[n * 2] } end
  local typeCount = 0
  for _, number in pairs(constants.types or {}) do typeCount = math.max(typeCount, number + 1) end
  local tmPals = self:symbol("TMHMTypeIconPals")
  local tmColors = self:colors(tmPals.bank, tmPals.address, typeCount * 2)
  for name, number in pairs(constants.types or {}) do
    out.tmColors[name] = { tmColors[number * 2 + 1], tmColors[number * 2 + 2] }
  end
  local paint = {}
  for key, label in pairs({ normal = "VaryColorsByDVs.SmearglePals", shiny = "VaryColorsByDVs.SmeargleShinyPals" }) do
    local ok, where = pcall(self.symbol, self, label)
    if ok and where then paint[key] = self:colors(where.bank, where.address, 16) end
  end
  out.smearglePaint = paint
  out.overworldIconPals, out.overworldIconLights = self:readOverworldIconColors()
  -- data/characteristics.asm: NUM_STATS * 5 pointers, HP, Atk, Def, SAt,
  -- SDf, Spe, five lines each (.TN_PrintCharacteristics picks one).
  local chara = self:symbol("Characteristics")
  for index = 0, 29 do
    local address = self.rom:word(chara.bank, chara.address + index * 2)
    out.characteristics[index] = self.text:string(chara.bank, address)
  end
  -- SummaryScreen_Egg's hatch lines, by egg cycles left: below 6, 11, 41,
  -- and the rest.
  for index, name in ipairs({ "SoonString", "CloseString", "MoreTimeString", "ALotMoreTimeString" }) do
    local at2 = self:symbol("SummaryScreen_Egg." .. name)
    out.eggStatus[index] = self.text:string(at2.bank, at2.address)
  end
  -- EggPic (gfx/pokemon/egg/front.animated.2bpp.lz): the first 5x5 tiles
  -- are the egg at rest, in a pic's column order.
  local egg = self:symbol("EggPic")
  local ok = pcall(function()
    local stream = self:lzAt(egg.bank, egg.address)
    local pixels = {}
    for i = 1, 40 * 40 / 4 do pixels[i] = stream[i] or 0 end
    pixels = ImageWriter.columnsToRows(pixels, 5, 5)
    self:save(ImageWriter.matteColor0(ImageWriter.decode2bpp(pixels, 40, 40)), "battle/front/egg.png")
  end)
  if ok then out.eggPic = "assets/generated/battle/front/egg.png" end
  -- The badge in the text box (phase 9, PR 3): GiveBadgeScript prints the
  -- badge's name (BadgeNames, by wCurBadge: Johto 0-7, Kanto 8-15) and
  -- ShowBadgeIcon colours its icon with the badge's palette
  -- (JohtoBadgePalettes, KantoBadgePalettes: four colours each).  Both lists
  -- are 1-based here: badge n is row n + 1.
  out.badgeNames, out.badgeColors = {}, {}
  pcall(function()
    local at3 = self:symbol("BadgeNames")
    local address = at3.address
    for i = 1, 16 do
      out.badgeNames[i], address = self.text:string(at3.bank, address)
    end
  end)
  for region, label in ipairs({ "JohtoBadgePalettes", "KantoBadgePalettes" }) do
    pcall(function()
      local at4 = self:symbol(label)
      local colors2 = self:colors(at4.bank, at4.address, 32)
      for i = 0, 7 do
        out.badgeColors[(region - 1) * 8 + i + 1] =
          { colors2[i * 4 + 1], colors2[i * 4 + 2], colors2[i * 4 + 3], colors2[i * 4 + 4] }
      end
    end)
  end
  self:write("summary_ui", out)
  return out
end

-- The pack screen (phase 7, PR 5a): engine/items/pack.asm and
-- engine/gfx/cgb_layouts.asm.
--   palettes            PackPals, eight BG palettes for each of the four
--                       players (_CGB_PackPals loads one set)
--   leftColumn          Pack_InitGFX.PackLeftColumnTilemapString: rows of
--                       VRAM tile ids from (0,1), each row ended by 0, the
--                       whole string by $ff
-- The tiles are menu_gfx's PackInterfaceGFX (vTiles2 $01..$27) and the
-- pocket's Pack<gender><n>GFX (vTiles2 $28..$40).

-- A left column's tilemap string: rows of tile ids, each ended by 0, the
-- whole string by $ff.
function Graphics:tileRows(label)
  local at = self:symbol(label)
  local rows, row = {}, {}
  for i = 0, 127 do
    local byte = self.rom:byte(at.bank, at.address + i)
    if byte == 0xff then break end
    if byte == 0 then
      rows[#rows + 1] = row
      row = {}
    else
      row[#row + 1] = byte
    end
  end
  if #row > 0 then rows[#rows + 1] = row end
  return rows
end

function Graphics:extractPackUi()
  self:beginStage("Pack screen data")
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:PackPals, Pack_InitGFX.PackLeftColumnTilemapString, "
      .. "MartMenuPals, BuyMenu_InitGFX.BuyLeftColumnTilemapString, BagString, OwnedTMString, UnownedTMString",
    palettes = {},
  }
  local at = self:symbol("PackPals")
  for index, player in ipairs(Graphics.PLAYERS) do
    out.palettes[player] = self:palettes(at.bank, at.address + (index - 1) * 8 * 8, 8)
  end
  out.leftColumn = self:tileRows("Pack_InitGFX.PackLeftColumnTilemapString")
  -- Phase 11, PR 1: the mart's buy screen shares the pack's interface tiles.
  --   martPals         MartMenuPals, three BG palettes (_CGB_BuyMenu): the
  --                    screen, an unused one, the cursor column's red
  --   martLeftColumn   BuyMenu_InitGFX.BuyLeftColumnTilemapString, rows of
  --                    VRAM tile ids from (0,3), each ended by 0, then $ff
  --   martStrings      BagString, OwnedTMString, UnownedTMString
  local mart = self:symbol("MartMenuPals")
  out.martPals = self:palettes(mart.bank, mart.address, 3)
  out.martLeftColumn = self:tileRows("BuyMenu_InitGFX.BuyLeftColumnTilemapString")
  out.martStrings = {}
  for key, label in pairs({ bag = "BagString", owned = "OwnedTMString", unowned = "UnownedTMString" }) do
    local text = self:symbol(label)
    out.martStrings[key] = self.text:string(text.bank, text.address)
  end
  self:write("pack_ui", out)
  return out
end

-- The Type Chart's screen (phase 7, PR 5b): engine/items/type_chart.asm is
-- a picture, not a table drawn from the type matchups: three tile sheets,
-- a compressed tilemap and attribute map, twelve palettes and forty sprites.
--   sheets.bg0   TypeChartBG0GFX, 255 tiles to VRAM bank 1 from $8800
--   sheets.bg1   TypeChartBG1GFX, 30 tiles to VRAM bank 0 from $9000
--   sheets.ob    TypeChartOBGFX, 32 tiles to $8000 (8x16 sprites)
--   tilemap, attrmap   20x18 bytes each, row by row
--   bgPals, obPals     TypeChartPalettes: eight BG palettes, then four OBJ
--   oam          TypeChartOAMData: { y, x, tile, attr } as OAM bytes
-- The sheets are saved in the order the ROM decompresses them, 16 tiles a
-- row; the cart maps the VRAM ids onto them.
local function sheet(self, raw, tiles, relative)
  local wide = SHEET_TILES
  local high = math.ceil(tiles / wide)
  local bytes = {}
  for i = 1, wide * high * 16 do bytes[i] = raw[i] or 0 end
  self:save(ImageWriter.decode2bpp(bytes, wide * 8, high * 8, true), relative)
  return { image = "assets/generated/" .. relative, tiles = tiles, perRow = wide }
end

function Graphics:extractTypeChartUi()
  self:beginStage("Type Chart data")
  -- A blank ROM (the plumbing test) has no stream to decompress: empty.
  local function lz(label)
    local at = self:symbol(label)
    local ok, bytes = pcall(self.lzAt, self, at.bank, at.address)
    return ok and bytes or {}
  end
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:TypeChartBG0GFX, TypeChartBG1GFX, TypeChartOBGFX, TypeChartTilemap, "
      .. "TypeChartAttrmap, TypeChartPalettes, TypeChartOAMData",
    sheets = {
      bg0 = sheet(self, lz("TypeChartBG0GFX"), 255, "gfx/type_chart/vram_bg0.png"),
      bg1 = sheet(self, lz("TypeChartBG1GFX"), 30, "gfx/type_chart/vram_bg1.png"),
      ob = sheet(self, lz("TypeChartOBGFX"), 32, "gfx/type_chart/vram_ob.png"),
    },
  }
  local tilemap, attrmap = lz("TypeChartTilemap"), lz("TypeChartAttrmap")
  out.tilemap, out.attrmap = {}, {}
  for i = 1, 20 * 18 do
    out.tilemap[i] = tilemap[i] or 0
    out.attrmap[i] = attrmap[i] or 0
  end
  local at = self:symbol("TypeChartPalettes")
  local pals = self:palettes(at.bank, at.address, 12)
  out.bgPals, out.obPals = {}, {}
  for i = 1, 8 do out.bgPals[i] = pals[i] end
  for i = 1, 4 do out.obPals[i] = pals[8 + i] end
  at = self:symbol("TypeChartOAMData")
  local oam = self.rom:bytes(at.bank, at.address, 40 * 4)
  out.oam = {}
  for i = 0, 39 do
    out.oam[i + 1] = { oam[i * 4 + 1], oam[i * 4 + 2], oam[i * 4 + 3], oam[i * 4 + 4] }
  end
  self:write("type_chart_ui", out)
  return out
end

-- The Wing Case (phase 7, PR 5b2): engine/items/item_effects.asm
-- WingCase_MonSelected's strings, the stat names it prints
-- (data/battle/stat_strings.asm, through _GetStatString) and the wing's
-- overworld icon colours (WingIconPalettes, two colours per wing, in wing
-- order).  The icon itself is menu_gfx's WingIcon.
--   texts.raises    .RaisesStat       "Raises {STRBUF}."
--   texts.cancel    .CancelStr        "Don't use." padded to the box
--   texts.none      .YouDontHaveAny   "You don't have any." (a prompt)
--   texts.howMany   .UseHowManyText   "Use how many?" padded
--   texts.only      OnlyXWillBeAppliedText   "Only {NUM} will be..."
--   texts.will      XWillBeAppliedText       "{NUM} will be..."
Graphics.WING_STATS = { "health", "attack", "defense", "speed", "sp_atk", "sp_def" }

function Graphics:extractWingUi()
  self:beginStage("Wing Case data")
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:WingCase_MonSelected's strings, StatStrings, WingIconPalettes",
    texts = {}, stats = {}, colors = {}, icon = "WingIcon",
  }
  local function str(key, label)
    local at = self:symbol(label)
    out.texts[key] = self.text:string(at.bank, at.address)
  end
  local function txt(key, label)
    local at = self:symbol(label)
    out.texts[key] = self.text:text(at.bank, at.address)
  end
  pcall(txt, "raises", "WingCase_MonSelected.RaisesStat")
  pcall(str, "cancel", "WingCase_MonSelected.CancelStr")
  pcall(txt, "none", "WingCase_MonSelected.YouDontHaveAny")
  pcall(str, "howMany", "WingCase_MonSelected.UseHowManyText")
  pcall(txt, "only", "OnlyXWillBeAppliedText")
  pcall(txt, "will", "XWillBeAppliedText")
  for i, name in ipairs(Graphics.WING_STATS) do
    pcall(function()
      local at = self:symbol("StatStrings." .. name)
      out.stats[i] = self.text:string(at.bank, at.address)
    end)
  end
  pcall(function()
    local at = self:symbol("WingIconPalettes")
    local colors = self:colors(at.bank, at.address, 12)
    for i = 1, 6 do out.colors[i] = { colors[i * 2 - 1], colors[i * 2] } end
  end)
  self:write("wing_ui", out)
  return out
end

-- The Candy Jar and the candy shop (phase 9, PR 4b): engine/items/
-- item_effects.asm CandyJar_MonSelected's strings and exp table, the
-- candies' descriptions, icons and colours, and engine/items/mart.asm
-- ExpCandyMart's two lines.  The candies' names and description are in
-- items.lua's `candies` already.
--   texts.givesExp  .GivesExp          "Gives {NUM} Exp." (text_decimal)
--   texts.cancel    .CancelStr         "Don't use." padded
--   texts.none      .YouDontHaveAny    "You don't have any." (a prompt)
--   texts.howMany   .UseHowManyText    "Use how many?" padded
--   texts.intro / texts.comeAgain      the shop's first and last lines
--   amounts         .CandyExpAmounts   the exp of one candy, XS to XL
--   icons           ExpCandyIconPointers rows 1-5, as menu_gfx labels
--   colors          ExpCandyIconPalette, the two colours every candy draws in
function Graphics:extractCandyUi()
  self:beginStage("Candy Jar data")
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:CandyJar_MonSelected's strings and CandyExpAmounts, "
      .. "ExpCandyIconPointers, ExpCandyIconPalette, ExpCandyMart's lines",
    texts = {}, amounts = {}, icons = {}, colors = {},
  }
  local function str(key, label)
    local at = self:symbol(label)
    out.texts[key] = self.text:string(at.bank, at.address)
  end
  local function txt(key, label)
    local at = self:symbol(label)
    out.texts[key] = self.text:text(at.bank, at.address)
  end
  pcall(txt, "givesExp", "CandyJar_MonSelected.GivesExp")
  pcall(str, "cancel", "CandyJar_MonSelected.CancelStr")
  pcall(txt, "none", "CandyJar_MonSelected.YouDontHaveAny")
  pcall(str, "howMany", "CandyJar_MonSelected.UseHowManyText")
  pcall(txt, "intro", "ExpCandyMart.Text_ExpCandyMart_Intro")
  pcall(txt, "comeAgain", "ExpCandyMart.Text_ExpCandyMart_ComeAgain")
  local count = 5
  pcall(function()
    local at = self:symbol("CandyJar_MonSelected.CandyExpAmounts")
    for i = 1, count do
      local row = at.address + (i - 1) * 2
      out.amounts[i] = self.rom:byte(at.bank, row) * 256 + self.rom:byte(at.bank, row + 1)
    end
  end)
  pcall(function()
    local byAddress = {}
    for label in pairs(self.manifest.graphics or {}) do
      local ok, where = pcall(self.symbol, self, label)
      if ok and where then byAddress[where.bank * 0x10000 + where.address] = label end
    end
    local at = self:symbol("ExpCandyIconPointers")
    for i = 1, count do
      local row = at.address + i * 3
      local bank = self.rom:byte(at.bank, row)
      local address = self.rom:word(at.bank, row + 1)
      out.icons[i] = byAddress[bank * 0x10000 + address]
    end
  end)
  pcall(function()
    local at = self:symbol("ExpCandyIconPalette")
    local colors = self:colors(at.bank, at.address, 2)
    out.colors = { colors[1], colors[2] }
  end)
  self:write("candy_ui", out)
  return out
end

-- The Pokegear (phase 7, PR 5c): engine/pokegear/pokegear.asm and the
-- palettes of engine/gfx/cgb_layouts.asm and color.asm.
--   maps.johto/kanto/orange   JohtoMap, KantoMap, OrangeMap: 360 bytes,
--                             yxTTTTTT (the tile and its flips), to $ff
--   cards.clock/phone/radio   the RLE tilemaps (value, count) to $ff,
--                             unpacked over the <BLACK> fill
--   palMap                    TownMapPals.PalMap: a palette per tile $00-$3f
--   bgPals                    the male player's palette 0, then PokegearPals
--                             (7); interface has each player's palette 0
--                             (PokegearInterfacePals)
--   obPals                    PokegearOBPals (one a player), then PokegearFlyPalette
--   texts                     " Switch▶", "Where?" and the times of day
-- The tiles are menu_gfx's TownMapGFX (vTiles2 $00), PokegearGFX ($50) and
-- PokegearSpritesGFX (vTiles0 $00).
Graphics.POKEGEAR_BLACK = 0xf7
Graphics.POKEGEAR_TIMES = { morn = "MORN_String", day = "DAY_String", nite = "NITE_String", eve = "EVE_String" }

-- LoadStation_*: the name each station prints at (2,9).
Graphics.POKEGEAR_STATIONS = {
  OAKS_POKEMON_TALK = "OaksPkmnTalkName",
  POKEMON_MUSIC = "PokemonMusicName", LUCKY_CHANNEL = "LuckyChannelName",
  BUENAS_PASSWORD = "BuenasPasswordName", UNOWN_RADIO = "UnknownStationName",
  PLACES_AND_PEOPLE = "PlacesAndPeopleName", LETS_ALL_SING = "LetsAllSingName",
  ROCKET_RADIO = "LetsAllSingName", POKE_FLUTE_RADIO = "PokeFluteStationName",
  EVOLUTION_RADIO = "UnknownStationName",
}

Graphics.POKEGEAR_DAYS = { "Sun", "Mon", "Tues", "Wednes", "Thurs", "Fri", "Satur" }

function Graphics:extractPokegearUi()
  self:beginStage("Pokegear data")
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:JohtoMap, KantoMap, OrangeMap, the cards' RLE tilemaps, TownMapPals, PokegearPals",
    maps = {}, cards = {}, stations = {}, palMap = {}, bgPals = {}, obPals = {}, interface = {}, texts = {}, times = {},
  }
  local cells = 20 * 18
  for key, label in pairs({ johto = "JohtoMap", kanto = "KantoMap", orange = "OrangeMap" }) do
    pcall(function()
      local at = self:symbol(label)
      out.maps[key] = self.rom:bytes(at.bank, at.address, cells)
    end)
  end
  for key, label in pairs({ clock = "ClockTilemapRLE", phone = "PhoneTilemapRLE", radio = "RadioTilemapRLE" }) do
    pcall(function()
      local at = self:symbol(label)
      local map, address = {}, at.address
      for _ = 1, cells do
        local value = self.rom:byte(at.bank, address)
        if value == 0xff then break end
        local count = self.rom:byte(at.bank, address + 1)
        for _ = 1, count do if #map < cells then map[#map + 1] = value end end
        address = address + 2
      end
      while #map < cells do map[#map + 1] = Graphics.POKEGEAR_BLACK end
      out.cards[key] = map
    end)
  end
  pcall(function()
    local at = self:symbol("GetNextTownMapTilePalette.PalMap")
    for i = 0, 31 do
      local byte = self.rom:byte(at.bank, at.address + i)
      out.palMap[i * 2 + 1] = byte % 16 % 8
      out.palMap[i * 2 + 2] = math.floor(byte / 16) % 8
    end
  end)
  local function pals(label, count)
    local at = self:symbol(label)
    return self:palettes(at.bank, at.address, count)
  end
  pcall(function()
    local interface = pals("PokegearInterfacePals", #Graphics.PLAYERS)
    for index, player in ipairs(Graphics.PLAYERS) do out.interface[player] = interface[index] end
    out.bgPals = { interface[1], unpack(pals("PokegearPals", 7)) }
  end)
  pcall(function()
    out.obPals = pals("PokegearOBPals", #Graphics.PLAYERS)
    out.obPals[#Graphics.PLAYERS + 1] = pals("PokegearFlyPalette", 1)[1]
  end)
  local function str(key, label)
    pcall(function()
      local at = self:symbol(label)
      out.texts[key] = self.text:string(at.bank, at.address)
    end)
  end
  str("switch", "InitPokegearTilemap.switch")
  str("where", "TownMapBubble.Where")
  str("am", "PrintHoursMins.String_AM")
  str("pm", "PrintHoursMins.String_PM")
  -- PrintDayOfWeek: the day's stem, then "day".
  out.days = {}
  for i, label in ipairs(Graphics.POKEGEAR_DAYS) do
    pcall(function()
      local at = self:symbol("_PrintDayOfWeek." .. label)
      out.days[i] = self.text:string(at.bank, at.address)
    end)
  end
  str("day", "_PrintDayOfWeek.Day")
  out.stations = {}
  for key, label in pairs(Graphics.POKEGEAR_STATIONS) do
    pcall(function()
      local at = self:symbol(label)
      out.stations[key] = self.text:string(at.bank, at.address)
    end)
  end
  -- data/maps/flypoints.asm: landmark, spawn point, to -1.
  out.flypoints = {}
  pcall(function()
    local at = self:symbol("Flypoints")
    for i = 0, 63 do
      local landmark = self.rom:byte(at.bank, at.address + i * 2)
      if landmark == 0xff then break end
      out.flypoints[#out.flypoints + 1] = { landmark = landmark,
        spawn = self.rom:byte(at.bank, at.address + i * 2 + 1) }
    end
  end)
  for key, label in pairs(Graphics.POKEGEAR_TIMES) do
    pcall(function()
      local at = self:symbol(label)
      out.times[key] = self.text:string(at.bank, at.address)
    end)
  end
  self:write("pokegear_ui", out)
  return out
end

-- Bill's PC (phase 12, PR 6a): engine/pc/bills_pc_ui.asm's colours and
-- names, for the cart's box screen.
--   themes          GetBillsPCThemePalette.ThemePals: per theme the four
--                   colours (text, background, border, window) and its name
--                   from BillsPC_ThemeNames (`dr` offsets from the table)
--   defaultThemes   BillsPC_DefaultBoxThemes: each box's theme (1-based)
--   cursor          .BillsPC_CursorPal (the cursor's four)
--   pack            .BillsPC_PackPal (the Pack icon's four)
--   cursorModes     _BillsPC_SetCursorMode.CursorPals: two colours per mode
--                   (menu, swap, item)
--   gender          GenderAndExpBarPals' two colours (female, male)
--   obPals          PokegearOBPals' eight palettes (the mode icon's and the
--                   minis' base)
function Graphics:extractPcUi()
  self:beginStage("Bill's PC data")
  local out = {
    generation = 2, engine = "polished",
    source = "ROM:GetBillsPCThemePalette.ThemePals, BillsPC_ThemeNames, BillsPC_DefaultBoxThemes, "
      .. "BillsPC_PreviewTheme, _BillsPC_SetCursorMode.CursorPals, GenderAndExpBarPals, PokegearOBPals",
    themes = {}, defaultThemes = {},
  }
  local THEMES, BOXES = 33, 20
  pcall(function()
    local at = self:symbol("GetBillsPCThemePalette.ThemePals")
    local colors = self:colors(at.bank, at.address, THEMES * 4)
    local names = self:symbol("BillsPC_ThemeNames")
    for i = 1, THEMES do
      local row = names.address + i - 1
      local offset = self.rom:byte(names.bank, row)
      local name = self.text:string(names.bank, row + offset)
      out.themes[i] = { name = name, text = colors[i * 4 - 3], background = colors[i * 4 - 2],
        border = colors[i * 4 - 1], window = colors[i * 4] }
    end
  end)
  pcall(function()
    local at = self:symbol("BillsPC_DefaultBoxThemes")
    for i = 1, BOXES do out.defaultThemes[i] = self.rom:byte(at.bank, at.address + i - 1) + 1 end
  end)
  local function pal(key, label, n)
    pcall(function()
      local at = self:symbol(label)
      out[key] = self:colors(at.bank, at.address, n)
    end)
  end
  pal("cursor", "BillsPC_PreviewTheme.BillsPC_CursorPal", 4)
  pal("pack", "BillsPC_PreviewTheme.BillsPC_PackPal", 4)
  pal("cursorModes", "_BillsPC_SetCursorMode.CursorPals", 6)
  pal("gender", "GenderAndExpBarPals", 2)
  pal("obPals", "PokegearOBPals", 32)
  self:write("pc_ui", out)
  return out
end

return Graphics
