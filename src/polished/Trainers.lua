-- Polished Crystal's trainers (docs/dev/phase1-plan.md, PR 6).
-- A mixin, like World.lua: Extractor.lua copies these methods onto itself.
-- trainers.lua keeps Crystal's `classes[CLASS] = { id, index, name,
-- encounterMusic, baseMoney, attributes, items, trainers }` and adds what
-- Polished has on top.  What differs, checked against polishedcrystal
-- v3.3.0 (data/trainers/*.asm, engine/battle/read_trainer_party.asm):
--
--   * TrainerGroups rows are `dba` (bank, address); one class (Inver) points
--     at WRAM, where its party is built at run time, and has no parties.
--   * A group has no end marker; the number of parties per class comes from
--     the manifest (the `def_trainer` rows under each class).
--   * A party is a size byte (the bytes after it), the trainer's name, a
--     flags byte (TRNTYPE_* bits) and then, per Pokemon: level, `dp`
--     species and form (bit 7 is the gender), then by flag an item, a DV
--     spread index, a personality byte (shiny, ability, nature), a nickname,
--     an EV spread index and four moves.  Spreads index DVSpreads (three
--     bytes, two DVs each) and EVSpreads (five bytes, packed).
--   * A level above MAX_LEVEL is LEVEL_FROM_BADGES + N, as in the wild.
--   * Per class: TrainerClassAttributes (items, base money, AI layers and
--     item/switch flags), TrainerClassDVsAndPersonality (EVs, DVs and the
--     gender of the class), TrainerEncounterMusic (row 0 is TRAINER_NONE),
--     TrainerPicPointers (from class 1, up to NUM_TRAINER_CLASS_PICS) and
--     TrainerPalettes (from class 1 too).  CustomTrainerPalettes, right
--     after it, is for single trainers (TRAINERPAL_*, from 1).

local ImageWriter = require("src.import.ImageWriter")

local Trainers = {}

local PIC_TILES = 7          -- GetTrainerPic: always 7x7
local CLASS_DVS_ROW = 5      -- TrainerClassDVsAndPersonality: EVs, 3 DV bytes, gender
local PALETTE_ROW = 4        -- two colours
local EV_SPREAD_ROW = 5
local STATS = { "hp", "atk", "def", "spe", "sat", "sdf" }

local function inWindow(bank, address)
  return bank and bank > 0 and address and address >= 0x4000 and address < 0x8000
end

local function hasBit(value, index)
  return math.floor(value / 2 ^ index) % 2 == 1
end

-- The names of the bits set in a byte or word.
local function bitNames(value, order)
  local out = {}
  for index, name in ipairs(order) do
    if hasBit(value, index - 1) and not name:match("^UNUSED") then out[#out + 1] = name end
  end
  return out
end

-- Three bytes, two DVs each, high nibble first.
local function dvs(bytes)
  local out = {}
  for i, stat in ipairs(STATS) do
    local byte = bytes[math.floor((i - 1) / 2) + 1]
    out[stat] = (i % 2 == 1) and math.floor(byte / 16) or byte % 16
  end
  return out
end

-- An EVSpreads row (engine/battle/read_trainer_party.asm): EVs are multiples
-- of 4, so each of the six fits in six bits.  The first three bytes hold HP, Attack
-- and Defense in their low six bits and Speed's six in their top pairs, highest
-- first; the Specials are plain bytes.
local function packedEvs(row)
  local function low(byte) return byte % 0x40 * 4 end
  local function top(byte) return math.floor(byte / 0x40) end
  return {
    hp = low(row[1]), atk = low(row[2]), def = low(row[3]),
    spe = (top(row[1]) * 16 + top(row[2]) * 4 + top(row[3])) * 4,
    sat = row[4], sdf = row[5],
  }
end

function Trainers:readSpread(label, index, width)
  local at = self:symbol(label)
  return self.rom:bytes(at.bank, at.address + index * width, width)
end

function Trainers:readPersonality(byte)
  local layout = self.manifest.constants.trainerLayout
  local consts = self.manifest.constants
  -- ABILITY_MASK is bits 5-6 and NATURE_MASK the low five: shift each mask
  -- down to its lowest set bit.
  local shift = 1
  while (layout.abilityMask / shift) % 2 == 0 do shift = shift * 2 end
  local abilitySlot = math.floor(byte / shift) % ((layout.abilityMask / shift) + 1)
  local nature = byte % (layout.natureMask + 1)
  return {
    shiny = byte >= layout.shinyMask or nil,
    abilitySlot = abilitySlot,         -- 1, 2, or 3 for the hidden ability
    nature = consts.natureOrder[nature + 1] or nature,
    raw = byte,
  }
end

-- One party: returns the record and the address after it.
function Trainers:readParty(bank, address)
  local consts = self.manifest.constants
  local layout = consts.trainerLayout
  local wild = consts.wildLayout
  local bits = layout.typeBits
  local itemOrder = consts.items.itemOrder
  local size = self.rom:byte(bank, address)
  local finish = address + 1 + size
  local name, pc = self.text:string(bank, address + 1)
  local flags = self.rom:byte(bank, pc)
  pc = pc + 1
  local function has(bit) return hasBit(flags, bit) end
  local party = {}
  while pc < finish and #party < 6 do
    local level = self.rom:byte(bank, pc)
    local species, form, formId, female = self:readDp(self.rom:byte(bank, pc + 1), self.rom:byte(bank, pc + 2))
    pc = pc + 3
    local mon = { level = level, species = species, form = form }
    if level > wild.maxLevel then mon.levelFromBadges = level - wild.levelFromBadges end
    if has(bits.item) then
      local item = self.rom:byte(bank, pc)
      if item ~= 0 then mon.item = itemOrder[item + 1] or item end
      pc = pc + 1
    end
    if has(bits.dvs) then
      local index = self.rom:byte(bank, pc)
      mon.dvs = dvs(self:readSpread("DVSpreads", index, layout.numStats / 2))
      mon.dvSpread = index
      pc = pc + 1
    end
    if has(bits.personality) then
      mon.personality = self:readPersonality(self.rom:byte(bank, pc))
      mon.gender = female and "FEMALE" or "MALE"
      pc = pc + 1
    end
    if has(bits.nickname) then
      local nickname
      nickname, pc = self.text:string(bank, pc)
      if nickname ~= "" then mon.nickname = nickname end
    end
    if has(bits.evs) then
      local index = self.rom:byte(bank, pc)
      mon.evs, mon.evSpread = packedEvs(self:readSpread("EVSpreads", index, EV_SPREAD_ROW)), index
      pc = pc + 1
    end
    if has(bits.moves) then
      mon.moves = {}
      for i = 0, layout.numMoves - 1 do
        local move = self.rom:byte(bank, pc + i)
        if move ~= 0 then mon.moves[#mon.moves + 1] = consts.moveOrder[move] or move end
      end
      pc = pc + layout.numMoves
    end
    mon.formId = formId
    party[#party + 1] = mon
  end
  return {
    name = name,
    flags = bitNames(flags, { "ITEM", "EVS", "DVS", "PERSONALITY", "NICKNAME", "MOVES" }),
    flagsRaw = flags,
    party = party,
    size = size,
    consistent = pc == finish or nil,
  }, finish
end

function Trainers:readTrainerPic(classIndex, name, stats)
  local at = self:symbol("TrainerPicPointers")
  local base = at.address + (classIndex - 1) * 3
  local bank = self.rom:byte(at.bank, base)
  local address = self.rom:word(at.bank, base + 1)
  if not inWindow(bank, address) then return nil end
  local relative = ("battle/trainers/%s.png"):format(name:lower())
  local ok, err = pcall(function()
    local stream = self:lzAt(bank, address)
    local pixels = {}
    for i = 1, PIC_TILES * PIC_TILES * 16 do pixels[i] = stream[i] or 0 end
    pixels = ImageWriter.columnsToRows(pixels, PIC_TILES, PIC_TILES)
    self:save(ImageWriter.decode2bpp(pixels, PIC_TILES * 8, PIC_TILES * 8), relative)
  end)
  if ok then
    stats.pics = stats.pics + 1
    return "assets/generated/" .. relative
  end
  stats.picFailures = stats.picFailures + 1
  stats.lastPicError = tostring(err)
end

-- The pics' colours, by class and by the name of a single trainer's own.
function Trainers:readTrainerPalettes()
  local consts = self.manifest.constants
  local layout = consts.trainerLayout
  local at = self:symbol("TrainerPalettes")
  local out = {}
  local function read(order, count, firstRow)
    for value = 1, count do
      out[order[value + 1]] =
        self:colors(at.bank, at.address + (firstRow + value - 1) * PALETTE_ROW, 2)
    end
  end
  read(consts.trainerClassOrder, layout.numTrainerClassPics, 0)
  read(consts.trainerPalOrder, layout.numTrainerPals, layout.numTrainerClassPics)
  return out
end

function Trainers:extractTrainers(results)
  self:beginStage("Trainers")
  local consts = self.manifest.constants
  local layout = consts.trainerLayout
  local classOrder = consts.trainerClassOrder
  local names = results and results.text and results.text.names
    and results.text.names.trainerClasses or {}
  local counts = consts.trainerPartyCounts
  local members = consts.trainerClassMembers
  local stats = { classes = 0, parties = 0, mons = 0, pics = 0, picFailures = 0, inconsistent = 0 }

  local palettes = self:readTrainerPalettes()
  local groups = self:symbol("TrainerGroups")
  local attrs = self:symbol("TrainerClassAttributes")
  local classDvs = self:symbol("TrainerClassDVsAndPersonality")
  local music = self:symbol("TrainerEncounterMusic")
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:TrainerGroups + TrainerClassAttributes + TrainerClassDVsAndPersonality"
      .. " + TrainerEncounterMusic + TrainerPicPointers + TrainerPalettes",
    classes = {},
    pics = {},
    palettes = palettes,
  }

  for classIndex = 1, layout.numTrainerClassPics do
    local class = classOrder[classIndex + 1]
    local pic = self:readTrainerPic(classIndex, class, stats)
    out.pics[class] = pic
    if classIndex <= consts.numTrainerClasses then
      local row = self.rom:bytes(attrs.bank, attrs.address + (classIndex - 1) * layout.attributesSize,
        layout.attributesSize)
      local function b(offset) return row[offset + 1] end
      local function w(offset) return b(offset) + b(offset + 1) * 256 end
      local items = {}
      for _, offset in ipairs({ layout.item1, layout.item2 }) do
        if b(offset) ~= 0 then items[#items + 1] = consts.items.itemOrder[b(offset) + 1] or b(offset) end
      end
      local dvRow = self.rom:bytes(classDvs.bank, classDvs.address + (classIndex - 1) * CLASS_DVS_ROW,
        CLASS_DVS_ROW)
      local musicId = self.rom:byte(music.bank, music.address + classIndex)

      local trainers = {}
      local bank = self.rom:byte(groups.bank, groups.address + (classIndex - 1) * 3)
      local address = self.rom:word(groups.bank, groups.address + (classIndex - 1) * 3 + 1)
      local ids = members[class] or {}
      local runtime = not inWindow(bank, address)
      if not runtime then
        for n = 1, counts[class] or 0 do
          if not inWindow(bank, address) then break end
          local party
          party, address = self:readParty(bank, address)
          party.id = ids[n] or ("%s%d"):format(class, n)
          party.index = n
          trainers[n] = party
          stats.parties = stats.parties + 1
          stats.mons = stats.mons + #party.party
          if not party.consistent then stats.inconsistent = stats.inconsistent + 1 end
        end
      end

      out.classes[class] = {
        id = class,
        index = classIndex,
        name = names[classIndex],
        encounterMusic = consts.musicOrder[musicId + 1] or musicId,
        baseMoney = b(layout.baseMoney),
        attributes = row,
        items = items,
        ai = bitNames(w(layout.aiMoveWeights), consts.aiFlagOrder),
        itemSwitch = bitNames(w(layout.aiItemSwitch), consts.aiItemSwitchOrder),
        evs = dvRow[1],
        dvs = dvs({ dvRow[2], dvRow[3], dvRow[4] }),
        gender = dvRow[5] >= layout.genderMask and "FEMALE" or "MALE",
        pic = pic,
        palette = palettes[class],
        runtimeParty = runtime or nil,
        trainers = trainers,
      }
      stats.classes = stats.classes + 1
    end
    self:tick("Trainers", classIndex, layout.numTrainerClassPics)
  end

  self.trainerStats = stats
  self:write("trainers", out)
  return out
end

return Trainers
