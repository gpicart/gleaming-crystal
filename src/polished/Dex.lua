-- Polished Crystal's Pokedex, party icons and landmarks
-- (docs/dev/phase1-plan.md, PR 6).  A mixin, like World.lua:
-- Extractor.lua copies these methods onto itself.  pokedex.lua, icons.lua
-- and landmarks.lua keep Crystal's keys; what differs, checked against
-- polishedcrystal v3.3.0:
--
--   * PokedexDataPointerTable rows are `dba`, one per data row (species id
--     - 1, then the variant forms), and an entry is the kind, then two
--     pages of text, each ending in "@".  Height and weight are not in the
--     entry: they are PokemonBodyData (height, weight word, shape and body
--     colour nibbles), one row per data row too.
--   * The dex orders are `dp` lists, NUM_POKEMON long.
--   * Every species and form has its own party icon, and a "mini" with a
--     1bpp mask for the box: MiniIconPointers rows are `dbas mini, mask,
--     icon` (7 bytes), one per pic row (species, cosmetic forms, variants).
--     All three are compressed.
--   * Landmarks and SpawnPoints are Crystal's shape.

local ImageWriter = require("src.import.ImageWriter")

local Dex = {}

local POINTER_ROW = 3        -- dba
local ICON_ROW = 7           -- dbas mini, mask, icon
local ICON_TILES = 8         -- 16x32: two 16x16 frames
local MASK_TILES = 8
local LANDMARK_ROW = 4       -- x + 8, y + 16, dw name
local SPAWN_ROW = 4          -- map_id, x, y

local function inWindow(bank, address)
  return bank and bank > 0 and address and address >= 0x4000 and address < 0x8000
end

-- Every (species, form, data row, pic row) the per-Pokemon tables have rows
-- for: species ids first, then the cosmetic forms (pics only) and the
-- variants.
function Dex:pokemonRows(results)
  local consts = self.manifest.constants
  local layout = consts.species
  local rows = {}
  for id, species in ipairs(consts.speciesOrder) do
    if not species:match("^UNUSED") then
      -- The egg has icon rows but no Pokedex entry of its own (its pointer
      -- row repeats the first species').
      local hasData = id ~= layout.egg
      rows[#rows + 1] = { species = species, dataRow = hasData and id - 1 or nil, picRow = id - 1 }
    end
  end
  local formRows = results and results.constants and results.constants.formRows or {}
  for i, pair in ipairs(formRows) do
    local species = self:speciesNameById(pair.species)
    if species then
      local row = {
        species = species,
        form = self:formName(species, pair.form) or ("FORM_%d"):format(pair.form),
        picRow = layout.numSpecies + i - 1,
      }
      if i > layout.numCosmeticForms then
        row.dataRow = layout.numSpecies + i - 1 - layout.numCosmeticForms
      end
      rows[#rows + 1] = row
    end
  end
  return rows
end

-- ---------------------------------------------------------------- pokedex

function Dex:readDexEntry(dataRow)
  local at = self:symbol("PokedexDataPointerTable")
  local base = at.address + dataRow * POINTER_ROW
  local bank = self.rom:byte(at.bank, base)
  local address = self.rom:word(at.bank, base + 1)
  if not inWindow(bank, address) then return nil end
  local kind, page1, page2
  kind, address = self.text:string(bank, address)
  page1, address = self.text:string(bank, address)
  page2 = self.text:string(bank, address)
  return { kind = kind, text = page1, text2 = page2 }
end

function Dex:readBody(dataRow)
  local consts = self.manifest.constants
  local size = consts.trainerLayout.bodyDataSize
  local at = self:symbol("PokemonBodyData")
  local row = self.rom:bytes(at.bank, at.address + dataRow * size, size)
  local shape, color = math.floor(row[4] / 16), row[4] % 16
  return {
    height = row[1],                      -- decimetres
    weight = row[2] + row[3] * 256,       -- hectograms
    shape = consts.shapeOrder[shape + 1] or shape,
    color = consts.bodyColorOrder[color + 1] or color,
  }
end

function Dex:readDexOrder(label)
  local at = self:symbol(label)
  local out = {}
  for i = 0, self.manifest.constants.species.numPokemon - 1 do
    local species, form = self:readDp(self.rom:byte(at.bank, at.address + i * 2),
      self.rom:byte(at.bank, at.address + i * 2 + 1))
    out[i + 1] = form and { species = species, form = form } or species
  end
  return out
end

function Dex:extractPokedex(results)
  self:beginStage("Pokedex")
  local entries, forms = {}, {}
  local rows = self:pokemonRows(results)
  local count = 0
  for index, row in ipairs(rows) do
    if row.dataRow then
      local ok, entry = pcall(self.readDexEntry, self, row.dataRow)
      if ok and entry then
        local body = self:readBody(row.dataRow)
        for k, v in pairs(body) do entry[k] = v end
        entry.id, entry.dataRow = row.species, row.dataRow
        if row.form then
          entry.form = row.form
          forms[row.species] = forms[row.species] or {}
          forms[row.species][row.form] = entry
        else
          entries[row.species] = entry
        end
        count = count + 1
      end
    end
    if index % 32 == 0 then self:tick("Pokedex", index, #rows) end
  end
  local data = {
    generation = 2,
    engine = "polished",
    source = "ROM:PokedexDataPointerTable + PokemonBodyData + NewPokedexOrder",
    entries = entries,
    forms = forms,
    newOrder = self:readDexOrder("NewPokedexOrder"),
    alphabeticalOrder = self:readDexOrder("AlphabeticalPokedexOrder"),
  }
  self.dexStats = { entries = count }
  self:write("pokedex", data)
  self:tick("Pokedex", #rows, #rows)
  return data
end

-- ---------------------------------------------------------------- icons

function Dex:readIconRow(picRow, name, stats)
  local at = self:symbol("MiniIconPointers")
  local base = at.address + picRow * ICON_ROW
  local bank = self.rom:byte(at.bank, base)
  local out = {}
  for _, part in ipairs({
    { key = "mini", offset = 1, folder = "minis", suffix = "", bits = 2, tiles = ICON_TILES },
    { key = "mask", offset = 3, folder = "minis", suffix = "_mask", bits = 1, tiles = MASK_TILES },
    { key = "icon", offset = 5, folder = "icons", suffix = "", bits = 2, tiles = ICON_TILES },
  }) do
    local address = self.rom:word(at.bank, base + part.offset)
    if inWindow(bank, address) then
      local relative = ("%s/polished/%s%s.png"):format(part.folder, name, part.suffix)
      local ok, err = pcall(function()
        local stream = self:lzAt(bank, address)
        local length = part.tiles * 8 * part.bits
        local raw = {}
        for i = 1, length do raw[i] = stream[i] or 0 end
        local image = part.bits == 2 and ImageWriter.decode2bpp(raw, 16, 32, true)
          or ImageWriter.decode1bpp(raw, 16, 32, true)
        self:save(image, relative)
      end)
      if ok then
        out[part.key] = "assets/generated/" .. relative
        stats.images = stats.images + 1
      else
        stats.failures = stats.failures + 1
        stats.lastError = tostring(err)
      end
    end
  end
  return out
end

-- The markers a party or box icon carries (HeldItemIcons, four 8x8 tiles,
-- HELDTYPE_*): an item, an item with no effect when held, a mail, a Berry.
-- The sheet stacks them with the mail and the item first, the two rows the
-- engine's own party menu knows (PartyMenu.heldMarkerRow).
local HELD_ICON_TILES = { mail = 2, item = 0, inert = 1, berry = 3 }
Dex.HELD_ICON_ROWS = { "mail", "item", "inert", "berry" }

function Dex:writeHeldItemIcons()
  local at = self:symbol("HeldItemIcons")
  local bytes, rows = {}, {}
  for index, kind in ipairs(Dex.HELD_ICON_ROWS) do
    rows[kind] = index - 1
    for _, byte in ipairs(self.rom:bytes(at.bank, at.address + HELD_ICON_TILES[kind] * 16, 16)) do
      bytes[#bytes + 1] = byte
    end
  end
  local relative = "icons/polished/held_item_markers.png"
  self:write2bpp(bytes, 8, 8 * #Dex.HELD_ICON_ROWS, relative, true)
  return { image = "assets/generated/" .. relative, width = 8, height = 8, rows = rows }
end

function Dex:extractIcons(results)
  self:beginStage("Icons")
  local stats = { images = 0, failures = 0 }
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:MiniIconPointers",
    species = {},
    forms = {},
    width = 16, height = 32, frames = 2,
  }
  local rows = self:pokemonRows(results)
  for index, row in ipairs(rows) do
    local icon = self:readIconRow(row.picRow, self:picName(row.species, row.form), stats)
    icon.picRow = row.picRow
    if row.form then
      out.forms[row.species] = out.forms[row.species] or {}
      out.forms[row.species][row.form] = icon
    else
      out.species[row.species] = icon
    end
    if index % 32 == 0 then self:tick("Icons", index, #rows) end
  end
  out.heldItem = self:writeHeldItemIcons()

  self.iconStats = stats
  self:write("icons", out)
  self:tick("Icons", #rows, #rows)
  return out
end

-- ---------------------------------------------------------------- the screen

-- Polished's own Pokedex screen (docs/dev/pokedex-plan.md, PR 1):
-- everything engine/pokedex/*.asm reads that the other stages do not.
--
--   tilemaps    DexTilemaps: ten LZ streams, each a 32x19 tilemap followed
--               by its attribute map (gfx/pokedex/%.bin is the two
--               concatenated), as { tiles, attrs }: 608 bytes each, row by
--               row
--   pals        PokedexPals (BG0, BG1, BG4, BG5, then OB0's colours 1-3 and
--               OB1-OB3), BodyColorPals (one colour a body colour),
--               DexModeSearchPals (BG2), Pokedex_QuestionMarkPal (two
--               colours), DexAreaPals (BG3-BG7 of the Area page),
--               UnownModePals (BG2, BG3), TypeIconPals (one colour a type)
--   vwf         VWFWidths and VWFCharacterGFX: a width and eight 1bpp rows
--               per character, from ' ' ($7f) on
--   oam         DexDisplayOAMData, the bottom bar's cursor and indicator
--               bytes, five a page
--   strings     the few strings the screens print outside their tilemaps,
--               and the name tables Bio and Search print (TypeNames,
--               EggGroupNames, BodyColorNames, GrowthRateNames,
--               HatchSpeedNames, all `dr` tables: an entry is the offset
--               from itself to its string), and UnownWords
Dex.DEX_TILEMAPS = {
  main = "DexTilemap_Main", description = "DexTilemap_Description", bio = "DexTilemap_Bio",
  stats = "DexTilemap_Stats", search = "DexTilemap_Search", mode = "DexTilemap_Mode",
  unown = "DexTilemap_Unown", kanto = "DexTilemap_Kanto", johto = "DexTilemap_Johto",
  orange = "DexTilemap_Orange",
}
Dex.DEX_MAP_W, Dex.DEX_MAP_H = 32, 19
Dex.VWF_FIRST = 0x7f

-- A `dr` table of `count` entries: each byte is the distance from itself to
-- its string.
function Dex:relativeStrings(label, count)
  local at = self:symbol(label)
  local out = {}
  for i = 0, count - 1 do
    local offset = self.rom:byte(at.bank, at.address + i)
    out[i + 1] = self.text:string(at.bank, at.address + i + offset)
  end
  return out
end

function Dex:extractPokedexUi(results)
  self:beginStage("Pokedex screen data")
  local consts = self.manifest.constants
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:DexTilemaps, PokedexPals, BodyColorPals, DexModeSearchPals, Pokedex_QuestionMarkPal, "
      .. "DexAreaPals, UnownModePals, TypeIconPals, VWFWidths, VWFCharacterGFX, DexDisplayOAMData, "
      .. "TypeNames, EggGroupNames, BodyColorNames, GrowthRateNames, HatchSpeedNames, UnownWords",
    width = Dex.DEX_MAP_W, height = Dex.DEX_MAP_H,
    tilemaps = {}, pals = {}, strings = {},
  }
  local size = Dex.DEX_MAP_W * Dex.DEX_MAP_H
  for key, label in pairs(Dex.DEX_TILEMAPS) do
    local at = self:symbol(label)
    -- A blank or damaged ROM leaves the map blank (the extractor test).
    local ok, stream = pcall(self.lzAt, self, at.bank, at.address)
    if not ok then stream = {} end
    local tiles, attrs = {}, {}
    for i = 1, size do
      tiles[i] = stream[i] or 0x7f
      attrs[i] = stream[size + i] or 0
    end
    out.tilemaps[key] = { tiles = tiles, attrs = attrs }
  end
  self:tick("Pokedex screen data", 1, 4)

  local function pals(label, count)
    local at = self:symbol(label)
    local colors = self:colors(at.bank, at.address, count * 4)
    local list = {}
    for p = 0, count - 1 do
      list[p] = { colors[p * 4 + 1], colors[p * 4 + 2], colors[p * 4 + 3], colors[p * 4 + 4] }
    end
    return list
  end
  -- PokedexPals: BG0, BG1, BG4, BG5 (four colours), then OB0's three
  -- (its colour 0 is not written), then OB1-OB3.
  do
    local at = self:symbol("PokedexPals")
    local c = self:colors(at.bank, at.address, 4 * 4 + 3 + 3 * 4)
    local bg = {}
    for i, slot in ipairs({ 0, 1, 4, 5 }) do
      local b = (i - 1) * 4
      bg[slot] = { c[b + 1], c[b + 2], c[b + 3], c[b + 4] }
    end
    local ob = { [0] = { { 255, 255, 255 }, c[17], c[18], c[19] } }
    for p = 1, 3 do
      local b = 19 + (p - 1) * 4
      ob[p] = { c[b + 1], c[b + 2], c[b + 3], c[b + 4] }
    end
    out.pals.bg, out.pals.ob = bg, ob
  end
  local bodyOrder = consts.bodyColorOrder or {}
  do
    local at = self:symbol("BodyColorPals")
    local colors = self:colors(at.bank, at.address, #bodyOrder)
    out.pals.bodyColors = {}
    for i, name in ipairs(bodyOrder) do out.pals.bodyColors[name] = colors[i] end
  end
  out.pals.modeSearch = pals("DexModeSearchPals", 1)[0]
  do
    local at = self:symbol("Pokedex_QuestionMarkPal")
    out.pals.questionMark = self:colors(at.bank, at.address, 2)
  end
  local area = pals("DexAreaPals", 5)
  out.pals.area = {}
  for i = 0, 4 do out.pals.area[i + 3] = area[i] end
  local unown = pals("UnownModePals", 2)
  out.pals.unown = { [2] = unown[0], [3] = unown[1] }
  local typeCount = 0
  for _, number in pairs(consts.types or {}) do typeCount = math.max(typeCount, number + 1) end
  do
    local at = self:symbol("TypeIconPals")
    local colors = self:colors(at.bank, at.address, typeCount + 1)
    out.pals.types = {}
    for name, number in pairs(consts.types or {}) do out.pals.types[name] = colors[number + 1] end
    out.pals.types[""] = colors[typeCount + 1]
  end
  self:tick("Pokedex screen data", 2, 4)

  do
    local widths = self:symbol("VWFWidths")
    local gfx = self:symbol("VWFCharacterGFX")
    local count = gfx.address - widths.address
    local vwf = { first = Dex.VWF_FIRST, widths = {}, glyphs = {} }
    for i = 0, count - 1 do
      vwf.widths[i] = self.rom:byte(widths.bank, widths.address + i)
      vwf.glyphs[i] = self.rom:bytes(gfx.bank, gfx.address + i * 8, 8)
    end
    out.vwf = vwf
  end
  do
    local at = self:symbol("DexDisplayOAMData")
    out.oam = self.rom:bytes(at.bank, at.address, 22)
  end
  self:tick("Pokedex screen data", 3, 4)

  local function str(label)
    local at = self:symbol(label)
    return (self.text:string(at.bank, at.address))
  end
  local s = out.strings
  s.results = str("Pokedex_Main.ResultString")
  s.feet = str("PokedexStr_Feet")
  s.unownMode = str("_Pokedex_Mode.UnownMode")
  s.byName = str("_Pokedex_Search.byNameString")
  do
    local at = self:symbol("_Pokedex_Mode.MenuDescriptions")
    local address = at.address
    s.modeDescriptions = {}
    for i = 1, 4 do s.modeDescriptions[i], address = self.text:string(at.bank, address) end
  end
  local typeNames = self:relativeStrings("TypeNames", typeCount)
  s.types = {}
  for name, number in pairs(consts.types or {}) do s.types[name] = typeNames[number + 1] end
  -- By constant name.  The egg groups start at 1 (EGG_MONSTER); the order's
  -- row 1 is the unused 0.
  local function named(label, order, first)
    local count = #order - (first - 1)
    local list = self:relativeStrings(label, count)
    local map = {}
    for i = 1, count do map[order[i + first - 1]] = list[i] end
    return map
  end
  s.eggGroups = named("EggGroupNames", consts.eggGroupOrder or {}, 2)
  s.bodyColors = named("BodyColorNames", bodyOrder, 1)
  s.growthRates = named("GrowthRateNames", consts.growthRateOrder or {}, 1)
  s.hatchRates = named("HatchSpeedNames", consts.hatchOrder or {}, 1)
  s.unownWords = self:relativeStrings("UnownWords", 28)
  -- FootprintPointers: a word a data row (GetSpeciesAndFormIndex: species,
  -- then the variant forms), into the Footprints bank; each pointer named
  -- back to its graphic, which menu_gfx.lua carries.
  do
    local byAddress = {}
    for label, record in pairs(self.manifest.graphics or {}) do
      if label:match("Footprint$") then
        local ok, where = pcall(self.symbol, self, label)
        if ok and where then byAddress[where.address] = record end
      end
    end
    local at = self:symbol("FootprintPointers")
    out.footprints, out.footprintForms = {}, {}
    for _, row in ipairs(self:pokemonRows(results)) do
      if row.dataRow then
        local address = self.rom:word(at.bank, at.address + row.dataRow * 2)
        local record = byAddress[address]
        local path = record and record.file and ("assets/generated/gfx/" .. record.file .. ".png")
        if path then
          if row.form then
            out.footprintForms[row.species] = out.footprintForms[row.species] or {}
            out.footprintForms[row.species][row.form] = path
          else
            out.footprints[row.species] = path
          end
        end
      end
    end
  end
  self:write("pokedex_ui", out)
  self:tick("Pokedex screen data", 4, 4)
  return out
end

-- ---------------------------------------------------------------- landmarks

-- The name as the Pokegear's plate prints it: _UpdateLandmarkName turns the
-- name's '¯' ($5e, a space everywhere else) into <LNBRK>, so "New Bark¯Town"
-- takes two rows.  The decoded name has a space there; this puts a "\n" on
-- the same character.  nil when the name has no '¯'.
Dex.PLATE_BREAK = 0x5e
Dex.TERMINATOR = 0x53 -- Polished's '@'

function Dex.plateName(name, rom, bank, pointer)
  local cut
  for i = 0, 63 do
    local b = rom:byte(bank, pointer + i)
    if b == Dex.TERMINATOR then break end
    if b == Dex.PLATE_BREAK and not cut then cut = i end
  end
  if not cut then return nil end
  local chars = {}
  for ch in name:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = ch end
  if chars[cut + 1] ~= " " then return nil end
  chars[cut + 1] = "\n"
  return table.concat(chars)
end

function Dex:extractLandmarks()
  self:beginStage("Landmarks")
  local consts = self.manifest.constants
  local at = self:symbol("Landmarks")
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:Landmarks + SpawnPoints",
    order = consts.landmarkOrder,
    landmarks = {},
    spawns = {},
  }
  for index, id in ipairs(consts.landmarkOrder) do
    local base = at.address + (index - 1) * LANDMARK_ROW
    local pointer = self.rom:word(at.bank, base + 2)
    local name = inWindow(at.bank, pointer) and self.text:string(at.bank, pointer) or nil
    out.landmarks[id] = {
      id = id,
      index = index - 1,
      x = self.rom:byte(at.bank, base) - 8,
      y = self.rom:byte(at.bank, base + 1) - 16,
      name = name and name:gsub("<BSP>", "\n") or nil,
      plate = name and inWindow(at.bank, pointer) and Dex.plateName(name, self.rom, at.bank, pointer) or nil,
    }
  end
  self:tick("Landmarks", 1, 2)
  local spawnAt = self:symbol("SpawnPoints")
  for index, id in ipairs(consts.spawnOrder) do
    local base = spawnAt.address + (index - 1) * SPAWN_ROW
    local row = self.rom:bytes(spawnAt.bank, base, SPAWN_ROW)
    out.spawns[id] = {
      id = id,
      index = index - 1,
      map = self:mapNameByIds(row[1], row[2]),
      x = row[3],
      y = row[4],
    }
  end
  self:write("landmarks", out)
  self:tick("Landmarks", 2, 2)
  return out
end

return Dex
