-- Polished Crystal's Pokemon stage (docs/dev/phase1-plan.md, PR 5).
--
-- A mixin, like World.lua and Scripts.lua: Extractor.lua copies these
-- methods onto itself.  Writes pokemon.lua with Crystal's field names where
-- the data is the same (baseStats, types, catchRate, growthRate, eggGroups,
-- tmhm, evolutions, levelMoves, eggMoves, spriteFront, spriteBack) and new
-- ones where Polished adds data (abilities, evYield, palettes, forms).
-- What differs from Crystal, checked against polishedcrystal v3.3.0:
--
--   * Species ids are 9 bits.  A `dp` pair is the species' low byte, then a
--     byte with the ninth bit at MON_EXTSPECIES_F and the form in the low
--     five bits (macros/data.asm).
--   * Every "per species" table has one row per species id (row = id - 1,
--     EGG included), then rows for (species, form) pairs: the variant forms
--     (VariantSpeciesAndFormTable) for data, and the cosmetic forms followed
--     by the variants for pics (home/pokemon.asm GetSpeciesAndFormIndex,
--     GetCosmeticSpeciesAndFormIndex).
--   * BaseData rows are BASE_DATA_SIZE bytes with no dex number: abilities,
--     EV yields, a gender|hatch byte and NUM_TM_HM_TUTOR bits of machines.
--   * EvosAttacks: evolutions end at $ff (not 0), each ends in a `dp`, and
--     EVOLVE_PARTY's parameter is a `dp`; STAT and HOLDING carry a second
--     byte.  The learnset ends at $ff too.
--   * EggSpeciesMovesPointers: the species and form an egg hatches into,
--     then egg moves to $ff.  EvolutionMoves: one move (or 0) per row.
--   * PokemonPicPointers rows are `dbas front, back, frames` (7 bytes).
--     PokemonPicSizes has one nibble per pic row, high nibble first.
--   * PokemonPalettes rows are 8 bytes (normal, then shiny: two colours
--     each), one row later than the data row.
--   * The pic animations (docs/dev/classic-pic-loop-plan.md, PR 1):
--     AnimationPointers, AnimationExtraPointers (Crystal's "idle") and
--     BitmasksPointers have one `dw` per PIC row, like PokemonPicPointers,
--     whose third pointer is the pic's Frames blob, in the pic's bank.
--     Shapes as in Crystal (engine/gfx/pic_animation.asm): a frames blob is
--     one `dw` per frame (the first points past the list), then a bitmask id
--     and one tile per set bit; a script is (frame, duration) pairs to $ff.

local ImageWriter = require("src.import.ImageWriter")
local MonAnim = require("src.render.MonAnim")

local Pokemon = {}

local BACK_TILES = 6          -- GetMonBackpic: always 6x6
local PALETTE_ROW = 8         -- two colours normal + two shiny
local PIC_ROW = 7             -- dbas: bank, front, back, frames
local MAX_EVOS = 16
local MAX_LEARNSET = 128
local MAX_EGG_MOVES = 32
local MAX_FRAMES = 64
local MAX_SCRIPT = 128
local END = 0xff

local function bit(value, index)
  return math.floor(value / 2 ^ index) % 2
end

local function nameAt(list, value)
  return list and list[value + 1] or nil
end

-- `dp`: species low byte, then ext bit and form.
local function speciesForm(layout, low, high)
  local ext = bit(high, layout.extSpeciesBit)
  return low + ext * 256, high % (layout.formMask + 1)
end

local function inWindow(bank, address)
  return bank and bank > 0 and address and address >= 0x4000 and address < 0x8000
end

-- ---------------------------------------------------------------- names

-- speciesOrder is 1-based on the id: [1] is BULBASAUR.
function Pokemon:speciesNameById(id)
  local name = self.manifest.constants.speciesOrder[id]
  if name and not name:match("^UNUSED") then return name end
end

-- A `dp` pair read out of a table: the species' constant name (or its
-- number when the id has no name), the form's constant name when the form
-- is not plain, the raw form number and whether the gender bit is set
-- (trainer parties keep FEMALE there).
function Pokemon:readDp(low, high)
  local layout = self.manifest.constants.species
  local id, form = speciesForm(layout, low, high or 0)
  local name = self:speciesNameById(id)
  local formName = name and form > layout.plainForm and self:formName(name, form) or nil
  return name or id, formName, form, (high or 0) >= 0x80
end

-- The constant name of a species' form: its own forms first
-- (UNOWN_B_FORM), then the regional ones shared by many (ALOLAN_FORM).
function Pokemon:formName(species, form)
  local forms = self.manifest.constants.forms
  for _, row in ipairs((forms.bySpecies or {})[species] or {}) do
    if row.form == form then return row.name end
  end
  for _, row in ipairs(forms.regional or {}) do
    if row.form == form then return row.name end
  end
end

-- "unown_b" for UNOWN + UNOWN_B_FORM, "rattata_alolan" for ALOLAN_FORM.
local function picName(species, formName)
  local base = species:lower()
  if not formName then return base end
  local suffix = formName:gsub("_FORM$", "")
  if suffix:sub(1, #species + 1) == species .. "_" then suffix = suffix:sub(#species + 2) end
  return base .. "_" .. suffix:lower()
end

-- The file name the Pokemon's pics and icons are saved under.
function Pokemon:picName(species, formName)
  return picName(species, formName)
end

-- ---------------------------------------------------------------- machines

-- TMHMMoves: the move each machine number teaches (TMs, HMs, then tutors).
function Pokemon:readMachines()
  local consts = self.manifest.constants
  local order = consts.items.tmhmOrder
  local at = self:symbol("TMHMMoves")
  local out = {}
  for number = 1, #order do
    local move = self.rom:byte(at.bank, at.address + number - 1)
    out[number] = { id = order[number], number = number, move = consts.moveOrder[move] }
  end
  return out
end

-- ---------------------------------------------------------------- rows

function Pokemon:readEvos(bank, pc)
  local consts = self.manifest.constants
  local layout = consts.species
  local methods = consts.evolveMethodOrder
  local evolutions = {}
  for _ = 1, MAX_EVOS do
    local method = self.rom:byte(bank, pc)
    if method == END then return evolutions, pc + 1 end
    local name = nameAt(methods, method) or method
    local row = { method = name }
    if name == "EVOLVE_PARTY" then
      row.partySpecies, row.partyForm = speciesForm(layout,
        self.rom:byte(bank, pc + 1), self.rom:byte(bank, pc + 2))
      row.party = self:speciesNameById(row.partySpecies)
      pc = pc + 3
    else
      local parameter = self.rom:byte(bank, pc + 1)
      pc = pc + 2
      if name == "EVOLVE_LEVEL" then
        row.level = parameter
      elseif name == "EVOLVE_ITEM" or name == "EVOLVE_TRADE" then
        row.item = nameAt(consts.items.itemOrder, parameter)
      elseif name == "EVOLVE_HOLDING" then
        row.item = nameAt(consts.items.itemOrder, parameter)
        row.time = nameAt(consts.evolveTimeOrder, self.rom:byte(bank, pc))
        pc = pc + 1
      elseif name == "EVOLVE_STAT" then
        row.level = parameter
        row.comparison = nameAt(consts.evolveStatOrder, self.rom:byte(bank, pc))
        pc = pc + 1
      elseif name == "EVOLVE_HAPPINESS" then
        row.time = nameAt(consts.evolveTimeOrder, parameter)
      elseif name == "EVOLVE_LOCATION" then
        row.landmark = nameAt(consts.landmarkOrder, parameter)
      elseif name == "EVOLVE_MOVE" then
        row.move = consts.moveOrder[parameter]
      else
        row.parameter = parameter
      end
    end
    local species, form = speciesForm(layout, self.rom:byte(bank, pc), self.rom:byte(bank, pc + 1))
    pc = pc + 2
    row.intoId, row.form = species, form
    row.into = self:speciesNameById(species)
    row.formName = row.into and form > layout.plainForm and self:formName(row.into, form) or nil
    evolutions[#evolutions + 1] = row
  end
  return evolutions, nil
end

function Pokemon:readLearnset(bank, pc)
  local moves = {}
  if not pc then return moves end
  for _ = 1, MAX_LEARNSET do
    local level = self.rom:byte(bank, pc)
    if level == END then break end
    moves[#moves + 1] = { level = level, move = self.manifest.constants.moveOrder[self.rom:byte(bank, pc + 1)] }
    pc = pc + 2
  end
  return moves
end

function Pokemon:readEggMoves(row)
  local at = self:symbol("EggSpeciesMovesPointers")
  local layout = self.manifest.constants.species
  local address = self.rom:word(at.bank, at.address + row * 2)
  if not inWindow(at.bank, address) then return nil, {} end
  -- A species that lays no egg (Ditto, the legendaries, Smeargle, Tauros)
  -- points at a bare $ff: no egg species and no moves, not the list after.
  if self.rom:byte(at.bank, address) == END then return nil, {} end
  local species, form = speciesForm(layout, self.rom:byte(at.bank, address),
    self.rom:byte(at.bank, address + 1))
  local moves = {}
  for offset = 2, MAX_EGG_MOVES + 1 do
    local move = self.rom:byte(at.bank, address + offset)
    if move == END then break end
    moves[#moves + 1] = self.manifest.constants.moveOrder[move]
  end
  local name = self:speciesNameById(species)
  return { species = name, speciesId = species, form = form,
    formName = name and form > layout.plainForm and self:formName(name, form) or nil }, moves
end

-- One data row: base data, evolutions and learnset, egg data, the move
-- learned on evolving, and the palettes.
function Pokemon:readDataRow(row, machines)
  local consts = self.manifest.constants
  local L = consts.dataLayout.baseData
  local base = self:symbol("BaseData")
  local bytes = self.rom:bytes(base.bank, base.address + row * L.size, L.size)
  local function b(offset) return bytes[offset + 1] end
  local typeById = {}
  for name, value in pairs(consts.types) do typeById[value] = name end

  local items = { nameAt(consts.items.itemOrder, b(L.items)), nameAt(consts.items.itemOrder, b(L.items + 1)) }
  local alwaysItem2 = b(L.items) == consts.dataLayout.alwaysItem2 or nil
  if alwaysItem2 then items[1] = nil end
  if items[1] == "NO_ITEM" then items[1] = nil end
  if items[2] == "NO_ITEM" then items[2] = nil end

  local gender, hatch = math.floor(b(L.gender) / 16), b(L.gender) % 16
  local ev1, ev2 = b(L.evYields), b(L.evYields + 1)

  local tmhm, tutorMoves = {}, {}
  for index = 0, math.ceil(consts.dataLayout.numTmHmTutor / 8) - 1 do
    local value = b(L.tmhm + index)
    for i = 0, 7 do
      local machine = machines[index * 8 + i + 1]
      if machine and bit(value, i) == 1 then
        if machine.id:match("^MT_") then
          tutorMoves[#tutorMoves + 1] = machine.move
        else
          tmhm[#tmhm + 1] = machine.move
        end
      end
    end
  end

  local evosAt = self:symbol("EvosAttacksPointers")
  local evoAddress = self.rom:word(evosAt.bank, evosAt.address + row * 2)
  local evolutions, learnsetAt = {}, nil
  if inWindow(evosAt.bank, evoAddress) then
    evolutions, learnsetAt = self:readEvos(evosAt.bank, evoAddress)
  end
  local egg, eggMoves = self:readEggMoves(row)
  local evoMovesAt = self:symbol("EvolutionMoves")
  local evolutionMove = self.rom:byte(evoMovesAt.bank, evoMovesAt.address + row)

  local pal = self:symbol("PokemonPalettes")
  local palAddress = pal.address + (row + 1) * PALETTE_ROW

  return {
    baseStats = {
      hp = b(L.stats), attack = b(L.stats + 1), defense = b(L.stats + 2),
      speed = b(L.stats + 3), specialAttack = b(L.stats + 4), specialDefense = b(L.stats + 5),
    },
    types = { typeById[b(L.types)] or b(L.types), typeById[b(L.types + 1)] or b(L.types + 1) },
    catchRate = b(L.catchRate),
    baseExp = b(L.exp),
    items = items,
    alwaysItem2 = alwaysItem2,
    gender = gender == consts.dataLayout.genderUnknown and "GENDER_UNKNOWN"
      or nameAt(consts.genderOrder, gender),
    hatch = hatch == consts.dataLayout.hatchUnknown and "HATCH_UNKNOWN"
      or nameAt(consts.hatchOrder, hatch),
    abilities = {
      nameAt(consts.abilityOrder, b(L.abilities)),
      nameAt(consts.abilityOrder, b(L.abilities + 1)),
      nameAt(consts.abilityOrder, b(L.abilities + 2)),
    },
    growthRateId = b(L.growthRate),
    growthRate = nameAt(consts.growthRateOrder, b(L.growthRate)),
    eggGroups = {
      nameAt(consts.eggGroupOrder, math.floor(b(L.eggGroups) / 16)),
      nameAt(consts.eggGroupOrder, b(L.eggGroups) % 16),
    },
    -- ev_yield: two bits a stat, HP/Atk/Def/Spe in the first byte and
    -- SAt/SDf at the top of the second (data/pokemon/base_stats.asm).
    evYield = {
      hp = math.floor(ev1 / 64) % 4, attack = math.floor(ev1 / 16) % 4,
      defense = math.floor(ev1 / 4) % 4, speed = ev1 % 4,
      specialAttack = math.floor(ev2 / 64) % 4, specialDefense = math.floor(ev2 / 16) % 4,
    },
    tmhm = tmhm,
    tutorMoves = tutorMoves,
    evolutions = evolutions,
    levelMoves = self:readLearnset(evosAt.bank, learnsetAt),
    egg = egg,
    eggMoves = eggMoves,
    evolutionMove = evolutionMove ~= 0 and consts.moveOrder[evolutionMove] or nil,
    palettes = {
      normal = self:colors(pal.bank, palAddress, 2),
      shiny = self:colors(pal.bank, palAddress + 4, 2),
    },
  }
end

-- ---------------------------------------------------------------- pic animations

-- A frames blob: the list of frames (bitmask slot + tile ids) and the
-- bitmasks they use, or nil when it does not read back cleanly.
function Pokemon:readPicFrames(bank, address, maskBank, maskAddress, tiles)
  local width = MonAnim.BITMASK_BYTES[tiles]
  if not (width and inWindow(bank, address) and inWindow(maskBank, maskAddress)) then return nil end
  local first = self.rom:word(bank, address)
  local count = (first - address) / 2
  if count < 1 or count > MAX_FRAMES or count % 1 ~= 0 then return nil end
  -- tools/pokemon_animation.c print_frames writes every tile id at or past
  -- $7f - (49 - tiles * tiles) one higher, so that the frames never name
  -- VRAM tile $7f (the blank one); the ids past it are one lower in the
  -- tile stream.
  local skip = 0x7f - (49 - tiles * tiles)
  local bitmasks, slots, frames = {}, {}, {}
  for index = 1, count do
    local pointer = self.rom:word(bank, address + (index - 1) * 2)
    if not inWindow(bank, pointer) then return nil end
    local id = self.rom:byte(bank, pointer)
    local slot = slots[id]
    if not slot then
      slot = #bitmasks + 1
      slots[id] = slot
      bitmasks[slot] = self.rom:bytes(maskBank, maskAddress + id * width, width)
    end
    local list = {}
    for i = 0, tiles * tiles - 1 do
      if bit(bitmasks[slot][math.floor(i / 8) + 1] or 0, i % 8) == 1 then
        local tile = self.rom:byte(bank, pointer + #list + 1)
        list[#list + 1] = tile > skip and tile - 1 or tile
      end
    end
    frames[index] = { bitmask = slot, tiles = list }
  end
  return frames, bitmasks
end

-- A script is packed (macros/scripts/pic_anims.asm, unpacked by
-- GetMonAnimPointer): each byte is a command in bits 5-6 and its parameter in
-- bits 0-4.  A frame's duration is a byte of its own, except the implicit
-- one.  Bit 7 ends the script on whichever byte comes last, so a frame byte
-- that has it is no frame.
local PIC_END, PIC_PARAM = 0x80, 0x1f
local PIC_FRAME, PIC_SETREPEAT, PIC_DOREPEAT = 0, 1, 2
local IMPLICIT_DURATION = 6

-- The row a script byte starts, and the last byte it took with its address.
-- No row for the end byte of a script whose last byte would not hold it.
function Pokemon:readPicCommand(bank, address)
  local value = self.rom:byte(bank, address)
  local command = math.floor(value / 32) % 4
  local param = value % (PIC_PARAM + 1)
  if command == PIC_SETREPEAT then return { MonAnim.SETREPEAT, param }, value, address end
  if command == PIC_DOREPEAT then return { MonAnim.DOREPEAT, param }, value, address end
  if command ~= PIC_FRAME then return { param, IMPLICIT_DURATION }, value, address end
  if value >= PIC_END then return nil, value, address end
  local duration = self.rom:byte(bank, address + 1)
  return { param, duration % PIC_END }, duration, address + 1
end

-- A script: { frame, duration } rows up to its end, or nil without one.
-- The repeat pair ($fe count, $fd target) is as MonAnim runs it.
function Pokemon:readPicScript(bank, address)
  if not inWindow(bank, address) then return nil end
  local rows = {}
  for _ = 1, MAX_SCRIPT do
    local row, last, at = self:readPicCommand(bank, address)
    rows[#rows + 1] = row
    if last >= PIC_END then return rows end
    address = at + 1
  end
  return nil
end

-- The highest frame a script names (0: only the base picture).
local function highestFrame(rows)
  local top = 0
  for _, row in ipairs(rows) do
    local command = row[1]
    if command ~= MonAnim.SETREPEAT and command ~= MonAnim.DOREPEAT and command > top then
      top = command
    end
  end
  return top
end

-- One column of whole pictures, the base first, built from the front pic's
-- tile stream; nil if a frame names a tile past the stream.
local function picAnimSheet(stream, tiles, frames, bitmasks)
  local size = tiles * 8
  local available = math.floor(#stream / 16)
  local sheet = ImageWriter.blank(size, size * (#frames + 1), 0, 0, 0, 0)
  local data = { tiles = tiles, frames = frames, bitmasks = bitmasks }
  for index = 0, #frames do
    local map = MonAnim.tileMap(data, index)
    if not map then return nil end
    local raw = {}
    for _, id in ipairs(map) do
      if id >= available then return nil end
      for offset = 1, 16 do raw[#raw + 1] = stream[id * 16 + offset] end
    end
    ImageWriter.blit(sheet, ImageWriter.matteColor0(ImageWriter.decode2bpp(
      ImageWriter.columnsToRows(raw, tiles, tiles), size, size)), 0, index * size)
  end
  return sheet
end

-- Everything pic row `row` needs to animate: the engine's anim row
-- ({ tiles, sheet, count, frames, bitmasks, play, idle }), or nil and the
-- reason when the data does not read back cleanly.  `stream` is the front
-- pic's whole tile stream (the base pic, then the frames' extra tiles).
function Pokemon:readPicAnim(row, name, bank, framesAddress, tiles, stream)
  local anim = self:symbol("AnimationPointers")
  local extra = self:symbol("AnimationExtraPointers")
  local masks = self:symbol("BitmasksPointers")
  local frames, bitmasks = self:readPicFrames(bank, framesAddress, masks.bank,
    self.rom:word(masks.bank, masks.address + row * 2), tiles)
  if not frames then return nil, "frames" end
  local play = self:readPicScript(anim.bank, self.rom:word(anim.bank, anim.address + row * 2))
  local idle = self:readPicScript(extra.bank, self.rom:word(extra.bank, extra.address + row * 2))
  if not (play and idle and #play > 0) then return nil, "script" end
  if highestFrame(play) > #frames or highestFrame(idle) > #frames then return nil, "frame out of range" end
  local sheet = picAnimSheet(stream, tiles, frames, bitmasks)
  if not sheet then return nil, "tiles" end
  local relative = ("battle/anim/%s.png"):format(name)
  self:save(sheet, relative)
  return { tiles = tiles, sheet = "assets/generated/" .. relative, count = #frames,
    frames = frames, bitmasks = bitmasks, play = play, idle = idle }
end

-- A back pic with its page clear.  The picture is cut at the waist, so the
-- white that touches its bottom edge is the body going on below, never the
-- page: matteColor0 floods from all four edges, so it runs on a copy with a
-- black row under the last one.  (Until v44 a white-bodied back pic, like
-- Sirfetch'd's, was hollow over any ground that is not white.)
function Pokemon.matteBack(image)
  local width, height = image:getWidth(), image:getHeight()
  local framed = ImageWriter.blank(width, height + 1, 0, 0, 0, 1)
  ImageWriter.blit(framed, image, 0, 0)
  ImageWriter.matteColor0(framed)
  ImageWriter.blit(image, framed, 0, 0, 0, 0, width, height)
  return image
end

-- Front and back pics of one pic row, written as PNGs.  Returns the paths
-- (nil where the pic did not decode), the front size in tiles and the
-- animation row (nil when it did not read back: counted in stats).
function Pokemon:readPicRow(row, name, stats)
  local sizes = self:symbol("PokemonPicSizes")
  local packed = self.rom:byte(sizes.bank, sizes.address + math.floor(row / 2))
  local tiles = row % 2 == 0 and math.floor(packed / 16) or packed % 16
  local at = self:symbol("PokemonPicPointers")
  local base = at.address + row * PIC_ROW
  local bank = self.rom:byte(at.bank, base)
  local paths, frontStream = {}, nil
  for _, pic in ipairs({
    { key = "spriteFront", offset = 1, tiles = tiles, folder = "front" },
    { key = "spriteBack", offset = 3, tiles = BACK_TILES, folder = "back" },
  }) do
    local address = self.rom:word(at.bank, base + pic.offset)
    if pic.tiles > 0 and inWindow(bank, address) then
      local relative = ("battle/%s/%s.png"):format(pic.folder, name)
      local ok, err = pcall(function()
        local stream = self:lzAt(bank, address)
        if pic.folder == "front" then frontStream = stream end
        local size = pic.tiles * 8
        local pixels = {}
        for i = 1, size * size / 4 do pixels[i] = stream[i] or 0 end
        pixels = ImageWriter.columnsToRows(pixels, pic.tiles, pic.tiles)
        local image = ImageWriter.decode2bpp(pixels, size, size)
        local matte = pic.folder == "back" and Pokemon.matteBack or ImageWriter.matteColor0
        self:save(matte(image), relative)
      end)
      if ok then
        paths[pic.key] = "assets/generated/" .. relative
        stats.pics = stats.pics + 1
      else
        stats.picFailures = stats.picFailures + 1
        stats.lastPicError = tostring(err)
      end
    end
  end
  local anim
  if frontStream then
    local ok, result, why = pcall(self.readPicAnim, self, row, name, bank,
      self.rom:word(at.bank, base + 5), tiles, frontStream)
    if ok and result then
      anim = result
      stats.anims = stats.anims + 1
    else
      stats.animFailures = stats.animFailures + 1
      stats.animFailed[#stats.animFailed + 1] = ("%s (%s)"):format(name, ok and tostring(why) or tostring(result))
    end
  end
  return paths, tiles, anim
end

function Pokemon:extractPokemon(results)
  self:beginStage("Pokemon")
  local consts = self.manifest.constants
  local layout = consts.species
  local names = results and results.text and results.text.names
    and results.text.names.pokemon or {}
  local machines = self:readMachines()
  local stats = { species = 0, variants = 0, cosmetic = 0, pics = 0, picFailures = 0,
    anims = 0, animFailures = 0, animFailed = {} }

  local growth = {}
  local growthAt = self:symbol("GrowthRates")
  for index, name in ipairs(consts.growthRateOrder) do
    local row = growthAt.address + (index - 1) * 4
    local packed = self.rom:byte(growthAt.bank, row)
    local squared = self.rom:byte(growthAt.bank, row + 1)
    growth[name] = {
      id = name, index = index - 1,
      numerator = math.floor(packed / 16), denominator = packed % 16,
      squared = squared >= 0x80 and -(squared - 0x80) or squared,
      linear = self.rom:byte(growthAt.bank, row + 2),
      constant = self.rom:byte(growthAt.bank, row + 3),
    }
  end

  local tmhmMoves, tutorMoves = {}, {}
  for _, machine in ipairs(machines) do
    if machine.id:match("^MT_") then tutorMoves[#tutorMoves + 1] = machine.move
    else tmhmMoves[#tmhmMoves + 1] = machine.move end
  end
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:BaseData + EvosAttacks + EggSpeciesMoves + PokemonPicPointers + PokemonPalettes"
      .. " + AnimationPointers + AnimationExtraPointers + BitmasksPointers",
    growthRates = growth,
    tmhmMoves = tmhmMoves,
    tutorMoves = tutorMoves,
  }

  local total = layout.numSpecies + layout.numCosmeticForms + layout.numVariantForms
  for id, species in ipairs(consts.speciesOrder) do
    if not species:match("^UNUSED") then
      local row = id - 1
      local entry = self:readDataRow(row, machines)
      entry.id, entry.index, entry.row = species, id, row
      entry.name = names[id]
      entry.source = ("ROM:BaseData[%d]"):format(row)
      local paths, tiles, anim = self:readPicRow(row, picName(species), stats)
      entry.picSize = tiles
      entry.anim = anim
      entry.spriteFront, entry.spriteBack = paths.spriteFront, paths.spriteBack
      entry.forms = {}
      out[species] = entry
      stats.species = stats.species + 1
    end
    self:tick("Pokemon", id, total)
  end

  -- The form rows: cosmetic forms (pics only), then variants (their own
  -- data row, palettes and pics).
  local formRows = results and results.constants and results.constants.formRows or {}
  for i, pair in ipairs(formRows) do
    local species = self:speciesNameById(pair.species)
    local parent = species and out[species]
    if parent then
      local formName = self:formName(species, pair.form) or ("FORM_%d"):format(pair.form)
      local picRow = layout.numSpecies + i - 1
      local form
      if i <= layout.numCosmeticForms then
        form = { kind = "cosmetic" }
        stats.cosmetic = stats.cosmetic + 1
      else
        local dataRow = layout.numSpecies + i - 1 - layout.numCosmeticForms
        form = self:readDataRow(dataRow, machines)
        form.kind, form.row = "variant", dataRow
        form.source = ("ROM:BaseData[%d]"):format(dataRow)
        stats.variants = stats.variants + 1
      end
      form.id, form.form = formName, pair.form
      local paths, tiles, anim = self:readPicRow(picRow, picName(species, formName), stats)
      form.picSize = tiles
      form.anim = anim
      form.spriteFront, form.spriteBack = paths.spriteFront, paths.spriteBack
      parent.forms[formName] = form
    end
    self:tick("Pokemon", layout.numSpecies + i, total)
  end

  self.pokemonStats = stats
  self:write("pokemon", out)
  return out
end

return Pokemon
