-- Polished Crystal's wild encounters (docs/dev/phase1-plan.md, PR 6).
-- A mixin, like World.lua: Extractor.lua copies these methods onto itself.
-- encounters.lua keeps Crystal's keys (grass, water, fishGroups, trees,
-- rocks, treeSets, treeMonsAsleep, bugContest, swarmGrass, swarmWater,
-- roamMaps, roamMons) and adds what Polished has on top.  What differs,
-- checked against polishedcrystal v3.2.3 (data/wild/*.asm,
-- engine/overworld/wildmons.asm, engine/events/fish.asm, treemons.asm):
--
--   * Every species is a `dp` pair, so a slot can name a form.
--   * A level above MAX_LEVEL is LEVEL_FROM_BADGES + N: the encounter is
--     BadgeBaseLevels[badges] + N (AdjustLevelForBadges).  Such a slot keeps
--     its raw `level` and says `levelFromBadges = N`.
--   * Grass has three rates and lists (morning, day, night); the evening
--     uses the day list 60% of the time and the night list otherwise
--     (GetTimeOfDayNotEve).  The slot probabilities are a table of their own
--     (GrassMonProbTable, WaterMonProbTable).
--   * The Orange Islands have grass and water tables of their own.
--   * Fishing: a map's group comes from FishMonMaps, not the map header.  A
--     group row is the bite chance, the bite-or-item chance and three rods;
--     a rod row whose species is 0 is the time-of-day fish, decoded from
--     Fish.TimeEncounter.  FishItems is the item each rod can pull up.
--   * Trees, rocks and the bug contest: `db %, dp species, db level` rows
--     (the contest's are min and max levels, with no terminator).
--   * AsleepTreeMons: four `dr` offsets (morning, day, night, evening) to
--     `dp` lists ending in a 0 byte.
--   * Hidden grottoes (phase 7, PR 1b; engine/events/hidden_grottoes.asm,
--     data/events/hidden_grottoes/*.asm): HiddenGrottoData is 11 bytes per
--     grotto, from HIDDENGROTTO_ROUTE_32 = 1 (the warp back, the rare item,
--     the level byte, four `dp` mons: two common, uncommon, rare), and three
--     weighted tables (`db total`, then `db chance, value` rows to $ff): the
--     mon's slot, the item ($ff is the grotto's rare item) and the hidden item.

local Encounters = {}

local END = 0xff
local MAX_TABLE = 512
local MAX_ROD = 8
local MAX_TREE = 16
local MAX_ASLEEP = 64
local TREE_ROW = 4           -- db %, dp species, db level
local CONTEST_ROW = 5        -- db %, dp species, db min, max
local TREEMAP_ROW = 3        -- map_id, db set
local FISHMAP_ROW = 3        -- map_id, db group
local TIMES = { "MORN", "DAY", "NITE" }
local ASLEEP_TIMES = { "MORN", "DAY", "NITE", "EVE" }
local WINDOW_END = 0x8000

-- Whether `length` bytes at `address` stay inside the banked window; a
-- table with no terminator (a blank test image) stops there.
local function fits(address, length)
  return address >= 0x4000 and address + length <= WINDOW_END
end

function Encounters:wildMon(level, low, high)
  local wild = self.manifest.constants.wildLayout
  local species, form = self:readDp(low, high)
  local slot = { level = level, species = species, form = form }
  if level > wild.maxLevel then slot.levelFromBadges = level - wild.levelFromBadges end
  return slot
end

-- A table of `def_grass_wildmons` (or water) records, keyed by map, to $ff.
function Encounters:readWildTable(label, grass)
  local wild = self.manifest.constants.wildLayout
  local at = self:symbol(label)
  local length = grass and wild.grassLength or wild.waterLength
  local count = grass and wild.numGrassMon or wild.numWaterMon
  local out = {}
  for record = 0, MAX_TABLE - 1 do
    local base = at.address + record * length
    if not fits(base, length) then break end
    local group = self.rom:byte(at.bank, base)
    if group == END then break end
    local row = self.rom:bytes(at.bank, base, length)
    local function b(offset) return row[offset + 1] end
    local map = self:mapNameByIds(group, b(1))
    local function slots(first)
      local list = {}
      for slot = 0, count - 1 do
        local o = first + slot * 3
        list[slot + 1] = self:wildMon(b(o), b(o + 1), b(o + 2))
      end
      return list
    end
    local entry
    if grass then
      local rates, lists = {}, {}
      for t, time in ipairs(TIMES) do
        rates[time] = b(1 + t)
        lists[time] = slots(2 + #TIMES + (t - 1) * count * 3)
      end
      entry = { map = map, rates = rates, slots = lists }
    else
      entry = { map = map, rate = b(2), slots = slots(3) }
    end
    if map then out[map] = entry end
  end
  return out
end

function Encounters:readProbabilities(label, count)
  local at = self:symbol(label)
  local out = {}
  for i = 0, count - 1 do out[i + 1] = self.rom:byte(at.bank, at.address + i) end
  return out
end

-- Fish.TimeEncounter: `cp NITE / sbc a / and DAY - NIGHT / add NIGHT`, so
-- the two species come from the code's own immediates.
function Encounters:readTimeFish()
  local at = self.symbols["Fish.TimeEncounter"]
  if not at then return nil end
  local code = self.rom:bytes(at[1], at[2], 16)
  for i = 1, #code - 6 do
    if code[i] == 0xfe and code[i + 2] == 0x9f and code[i + 3] == 0xe6 and code[i + 5] == 0xc6 then
      local night = code[i + 6]
      local day = (night + code[i + 4]) % 256
      return {
        before = code[i + 1],   -- wTimeOfDay below this (MORN, DAY): `day`
        day = self:readDp(day, 0),
        night = self:readDp(night, 0),
      }
    end
  end
end

function Encounters:readRod(bank, address, timeFish)
  local list = {}
  for i = 0, MAX_ROD - 1 do
    if not fits(address + i * TREE_ROW, TREE_ROW) then break end
    local row = self.rom:bytes(bank, address + i * TREE_ROW, TREE_ROW)
    local entry = self:wildMon(row[4], row[2], row[3])
    entry.chance = row[1]
    if row[2] == 0 then
      entry.species, entry.form = nil, nil
      entry.timeOfDay = true
      if timeFish then entry.day, entry.night = timeFish.day, timeFish.night end
    end
    list[#list + 1] = entry
    if row[1] >= 0xfe then break end -- the 100% row ends a list
  end
  return list
end

function Encounters:readFishing()
  local wild = self.manifest.constants.wildLayout
  local order = self.manifest.constants.fishGroupOrder
  local at = self:symbol("FishGroups")
  local timeFish = self:readTimeFish()
  local groups = {}
  for index = 1, wild.numFishGroups do
    local base = at.address + (index - 1) * wild.fishGroupLength
    local row = self.rom:bytes(at.bank, base, wild.fishGroupLength)
    local id = order[index]
    groups[id] = {
      id = id,
      index = index - 1,
      chance = row[1],
      itemChance = row[2],
      old = self:readRod(at.bank, row[3] + row[4] * 256, timeFish),
      good = self:readRod(at.bank, row[5] + row[6] * 256, timeFish),
      super = self:readRod(at.bank, row[7] + row[8] * 256, timeFish),
    }
  end
  local itemAt = self:symbol("FishItems")
  local itemOrder = self.manifest.constants.items.itemOrder
  local items = {}
  for i, rod in ipairs({ "old", "good", "super" }) do
    local id = self.rom:byte(itemAt.bank, itemAt.address + i - 1)
    items[rod] = itemOrder[id + 1] or id
  end
  return groups, items, timeFish
end

-- TreeMonMaps, RockMonMaps and FishMonMaps: `map_id, db value` to $ff.
function Encounters:readMapTable(label, names)
  local at = self:symbol(label)
  local out = {}
  for i = 0, MAX_TABLE - 1 do
    local base = at.address + i * TREEMAP_ROW
    if not fits(base, TREEMAP_ROW) then break end
    local group = self.rom:byte(at.bank, base)
    if group == END then break end
    local map = self:mapNameByIds(group, self.rom:byte(at.bank, base + 1))
    local value = self.rom:byte(at.bank, base + 2)
    if map then out[map] = names and names[value + 1] or value end
  end
  return out
end

function Encounters:readTreeList(bank, address)
  local list = {}
  for _ = 1, MAX_TREE do
    if not fits(address, TREE_ROW) then break end
    local chance = self.rom:byte(bank, address)
    if chance == END then return list, address + 1 end
    local row = self.rom:bytes(bank, address, TREE_ROW)
    local entry = self:wildMon(row[4], row[2], row[3])
    entry.chance = chance
    list[#list + 1] = entry
    address = address + TREE_ROW
  end
  return list, address
end

-- TreeMons: one word per set; each set is a common list, then a rare one,
-- except the rock set, which has only the first.
function Encounters:readTreeSets()
  local order = self.manifest.constants.treeMonSetOrder
  local at = self:symbol("TreeMons")
  local out = {}
  for index, name in ipairs(order) do
    local address = self.rom:word(at.bank, at.address + (index - 1) * 2)
    local common, after = self:readTreeList(at.bank, address)
    if name == "TREEMON_SET_ROCK" then
      out[name] = { common = common }
    else
      out[name] = { common = common, rare = (self:readTreeList(at.bank, after)) }
    end
  end
  return out
end

function Encounters:readAsleepTreeMons()
  local at = self:symbol("AsleepTreeMons")
  local out = {}
  for i, time in ipairs(ASLEEP_TIMES) do
    local entry = at.address + i - 1
    local address = entry + self.rom:byte(at.bank, entry)
    local list = {}
    for _ = 1, MAX_ASLEEP do
      if not fits(address, 2) then break end
      local low = self.rom:byte(at.bank, address)
      if low == 0 then break end
      local species, form = self:readDp(low, self.rom:byte(at.bank, address + 1))
      list[#list + 1] = form and { species = species, form = form } or species
      address = address + 2
    end
    out[time] = list
  end
  return out
end

function Encounters:readContestMons()
  local at = self:symbol("ContestMons")
  local finish = self:symbol("ContestMonsEnd")
  local out = {}
  local count = math.floor((finish.address - at.address) / CONTEST_ROW)
  for i = 0, count - 1 do
    local row = self.rom:bytes(at.bank, at.address + i * CONTEST_ROW, CONTEST_ROW)
    local species, form = self:readDp(row[2], row[3])
    out[i + 1] = { chance = row[1], species = species, form = form, min = row[4], max = row[5] }
  end
  return out
end

-- BugContestantPointers (data/events/bug_contest_winners.asm): row 0 is
-- the player's and is skipped; each of the ten after it points at `db class,
-- id` and three `contest_winner` rows (`dp` species, `dw` score), best
-- first.  The class is named by trainerClassOrder; `trainer` is the class's
-- 1-based trainer number, as trainers.lua lists them.
function Encounters:readBugContestants()
  local at = self:symbol("BugContestantPointers")
  local classOrder = self.manifest.constants.trainerClassOrder or {}
  local out = {}
  for slot = 1, 10 do
    local address = self.rom:word(at.bank, at.address + slot * 2)
    -- A blank ROM's pointer is $0000, outside the bank.
    if not fits(address, 14) then return {} end
    local row = self.rom:bytes(at.bank, address, 14)
    local mons = {}
    for m = 0, 2 do
      local base = 3 + m * 4
      local species, form = self:readDp(row[base], row[base + 1])
      mons[m + 1] = { species = species, form = form, score = row[base + 2] + row[base + 3] * 256 }
    end
    out[slot] = { class = classOrder[row[1] + 1] or row[1], trainer = row[2], mons = mons }
  end
  return out
end

-- RoamMaps: `map_id`, a count, that many `map_id`s and a 0, to $ff.
function Encounters:readRoamMaps()
  local at = self:symbol("RoamMaps")
  local out = {}
  local address = at.address
  for _ = 1, 64 do
    if not fits(address, 3) then break end
    local group = self.rom:byte(at.bank, address)
    if group == END then break end
    local count = self.rom:byte(at.bank, address + 2)
    if not fits(address, 3 + count * 2 + 1) then break end
    local to = {}
    for i = 0, count - 1 do
      to[#to + 1] = self:mapNameByIds(self.rom:byte(at.bank, address + 3 + i * 2),
        self.rom:byte(at.bank, address + 4 + i * 2))
    end
    out[#out + 1] = { map = self:mapNameByIds(group, self.rom:byte(at.bank, address + 1)), to = to }
    address = address + 3 + count * 2 + 1
  end
  return out
end

-- InitRoamMons is straight-line code: `ld a, n` (or `inc a`, `xor a`) and
-- `ld [wRoamMonN<field>], a`.  The roster is read out of those writes;
-- roam_struct starts species, level, map group, map number.
local LD_A_N, LD_NN_A, INC_A, XOR_A, RET = 0x3e, 0xea, 0x3c, 0xaf, 0xc9

function Encounters:readRoamMons()
  local at = self:symbol("InitRoamMons")
  local base = self.symbols.wRoamMon1 and self.symbols.wRoamMon1[2]
  local length = self.manifest.constants.wildLayout.roamMonLength
  local writes = {}
  local pc, a = at.address, 0
  for _ = 1, 64 do
    local op = self.rom:byte(at.bank, pc)
    if op == RET then break end
    if op == XOR_A then a, pc = 0, pc + 1
    elseif op == INC_A then a, pc = (a + 1) % 256, pc + 1
    elseif op == LD_A_N then a, pc = self.rom:byte(at.bank, pc + 1), pc + 2
    elseif op == LD_NN_A then
      writes[self.rom:word(at.bank, pc + 1)] = a
      pc = pc + 3
    else
      return nil
    end
  end
  if not base then return nil end
  local out = {}
  for slot = 0, 2 do
    local s = base + slot * length
    local species = writes[s]
    if not species or species == 0 then break end
    out[#out + 1] = {
      species = self:readDp(species, 0),
      level = writes[s + 1],
      map = self:mapNameByIds(writes[s + 2] or 0, writes[s + 3] or 0),
    }
  end
  return out
end

local GROTTO_ROW = 11

-- A `db total` / `db chance, value` / `db -1` table (GetHiddenGrottoTableEntry).
function Encounters:readGrottoTable(label, value)
  local at = self:symbol(label)
  local total = self.rom:byte(at.bank, at.address)
  local rows = {}
  local address = at.address + 1
  while fits(address, 2) and #rows < MAX_TREE do
    local chance = self.rom:byte(at.bank, address)
    if chance == END then break end
    rows[#rows + 1] = { chance = chance, value = value(self.rom:byte(at.bank, address + 1)) }
    address = address + 2
  end
  return { total = total, rows = rows }
end

function Encounters:readHiddenGrottoes()
  local order = self.manifest.constants.hiddenGrottoOrder or {}
  local itemOrder = self.manifest.constants.items.itemOrder
  local function item(id)
    if id == END then return "ITEM_FROM_MEM" end
    return itemOrder[id + 1] or id
  end
  local at = self:symbol("HiddenGrottoData")
  local grottoes = {}
  for index, name in ipairs(order) do
    local row = at.address + (index - 1) * GROTTO_ROW
    local function byte(n) return self.rom:byte(at.bank, row + n) end
    local mons = {}
    for m = 0, 3 do
      local species, form = self:readDp(byte(3 + m * 2), byte(4 + m * 2))
      mons[m + 1] = { species = species, form = form }
    end
    grottoes[index] = { id = name, warp = byte(0), item = item(byte(1)), level = byte(2), mons = mons }
  end
  return {
    grottoes = grottoes,
    mons = self:readGrottoTable("HiddenGrottoPokemonIndexes", function(v) return v end),
    items = self:readGrottoTable("HiddenGrottoItems", item),
    hiddenItems = self:readGrottoTable("HiddenGrottoHiddenItems", item),
  }
end

function Encounters:extractEncounters()
  self:beginStage("Wild Pokemon")
  local wild = self.manifest.constants.wildLayout
  local grass, water = {}, {}
  local regions = {}
  for _, region in ipairs({ "Johto", "Kanto", "Orange" }) do
    for map, entry in pairs(self:readWildTable(region .. "GrassWildMons", true)) do
      grass[map] = entry
      regions[map] = region:upper()
    end
    for map, entry in pairs(self:readWildTable(region .. "WaterWildMons", false)) do
      water[map] = entry
      regions[map] = regions[map] or region:upper()
    end
  end
  self:tick("Wild Pokemon", 1, 4)

  local fishGroups, fishItems, timeFish = self:readFishing()
  local fishMaps = self:readMapTable("FishMonMaps", self.manifest.constants.fishGroupOrder)
  self:tick("Wild Pokemon", 2, 4)

  local setOrder = self.manifest.constants.treeMonSetOrder
  local badgeAt = self:symbol("BadgeBaseLevels")
  local badgeLevels = {}
  for i = 0, wild.numBadges do badgeLevels[i] = self.rom:byte(badgeAt.bank, badgeAt.address + i) end
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:*GrassWildMons + *WaterWildMons + FishGroups + TreeMons + RoamMaps + HiddenGrottoData",
    grass = grass,
    water = water,
    regions = regions,
    grassProbabilities = self:readProbabilities("GrassMonProbTable", wild.numGrassMon),
    waterProbabilities = self:readProbabilities("WaterMonProbTable", wild.numWaterMon),
    fishGroups = fishGroups,
    fishMaps = fishMaps,
    fishItems = fishItems,
    timeFish = timeFish,
    trees = self:readMapTable("TreeMonMaps", setOrder),
    rocks = self:readMapTable("RockMonMaps", setOrder),
    treeSets = self:readTreeSets(),
    treeMonsAsleep = self:readAsleepTreeMons(),
    bugContest = self:readContestMons(),
    bugContestants = self:readBugContestants(),
    swarmGrass = self:readWildTable("SwarmGrassWildMons", true),
    swarmWater = self:readWildTable("SwarmWaterWildMons", false),
    roamMaps = self:readRoamMaps(),
    roamMons = self:readRoamMons(),
    badgeBaseLevels = badgeLevels,
    levelFromBadges = wild.levelFromBadges,
    hiddenGrottoes = self:readHiddenGrottoes(),
  }
  self:tick("Wild Pokemon", 3, 4)
  self:write("encounters", out)
  self:tick("Wild Pokemon", 4, 4)
  return out
end

return Encounters
