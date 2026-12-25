-- A blank 2 MiB ROM image with bytes planted at bank:address, for the
-- ROM-free Polished extractor tests.  Not a suite: the tests require it.
--
--   local Image = require("tests.polished_rom_image")
--   local rom = Image.new()
--   rom:put(bank, address, { 1, 2, Image.word(0x4321) })  -- words splice in
--   local data = rom:build()

local Image = {}
Image.__index = Image

local ROM_SIZE = 2 * 1024 * 1024

function Image.new()
  return setmetatable({ patches = {} }, Image)
end

function Image.word(value)
  return { value % 256, math.floor(value / 256) }
end

-- Writes bytes at bank:address; nested tables (words, rows) are spliced in
-- at any depth.  Returns the address after the last byte.
function Image:put(bank, address, bytes)
  -- Bank 0 is the home bank at $0000-$3fff; the others map $4000-$7fff.
  local at = bank == 0 and address or bank * 0x4000 + address - 0x4000
  local count = 0
  local function emit(list)
    for _, b in ipairs(list) do
      if type(b) == "table" then
        emit(b)
      else
        self.patches[at + count] = b % 256
        count = count + 1
      end
    end
  end
  emit(bytes)
  return address + count
end

function Image:build()
  local offsets = {}
  for offset in pairs(self.patches) do offsets[#offsets + 1] = offset end
  table.sort(offsets)
  local parts, at = {}, 0
  for _, offset in ipairs(offsets) do
    if offset > at then parts[#parts + 1] = string.rep("\0", offset - at) end
    parts[#parts + 1] = string.char(self.patches[offset])
    at = offset + 1
  end
  parts[#parts + 1] = string.rep("\0", ROM_SIZE - at)
  return table.concat(parts)
end

-- What every Polished run needs to get past the font stage: BattleExtrasGFX
-- as 512 zeros (more than its 29 tiles) in Polished LZ (111 011 01 $ff) and
-- the end byte.
function Image:plantFontStage(symbols)
  local battle = symbols.BattleExtrasGFX
  self:put(battle[1], battle[2], { 0xed, 0xff, 0xff })
end

-- What the PR 7 stages need to get through a blank ROM: an empty Polished
-- LZ stream (the end byte alone) at every compressed graphic of the
-- catalogue, at the intro's tilemaps, which CrystalMovie decompresses, and
-- at the title's Suicune, which TitleScreen does.
-- Plant it before the test's own data, so a test that writes near one of
-- these labels wins.
function Image:plantBlankGraphics(manifest)
  local symbols = manifest.symbols
  local function plant(label, offset)
    local at = symbols[label]
    if at then self:put(at[1], at[2] + (offset or 0), { 0xff }) end
  end
  for _, entry in pairs(manifest.graphics or {}) do
    if entry.lz then plant(entry.label, entry.offset) end
  end
  for label in pairs(symbols) do
    if label:match("^IntroTilemap%d+$") or label:match("^TitleSuicuneUnownsGFX%d$")
        or label == "CableCarAssets" then
      plant(label)
    end
  end
end

return Image
