-- Polished Crystal's LZ variant, "LZP" (home/decompress.asm, `_Decompress`).
--
-- The command byte layout is pokecrystal's -- 3-bit command, 5-bit count,
-- 111ccc.. for a long count, $ff to end -- but the commands are not, so
-- src/import/Rom.lua's decoder cannot read its graphics:
--
--   count n+1 = the 5-bit count (or long count) plus one, as in pokecrystal
--   data       n+1 literal bytes
--   repeat     one byte, then n+1 more copies of it           -> n+2 bytes
--   alternate  two bytes, then n+1 bytes copied from where
--              they start (the copy chases its own tail)      -> n+3 bytes
--   zero       n+1 zeros
--   copy       n+1 bytes from an offset: normal, bit-flipped or reversed;
--              an offset byte with bit 7 set is a signed step back from the
--              next output byte ($ff is the last one written), else it is the
--              high byte of a 15-bit offset from the start of the output
--   long       111cccxl llllllll: the routine keeps only bit 0 of the
--              first byte's count bits, so the count is 9 bits
--
-- and three bytes of the long range are commands of their own.  They pack
-- one output byte in each nibble, high nibble first, after a length byte:
--
--   $fc        the nibble is the byte's high one, the low one is 0
--   $fd        the nibble picks one of 16 common bytes
--   $fe        the nibble is the byte's low one, the high one is 0
--
-- Neutral: bytes in, bytes out.

local Lz = {}

local LZ_END = 0xff
local DATA, REPEAT, ALTERNATE, ZERO = 0, 1, 2, 3
local COPY_NORMAL, COPY_FLIPPED, COPY_REVERSED, LONG = 4, 5, 6, 7
local PACK_HIGH, PACK_COMMON, PACK_LOW = 0xfc, 0xfd, 0xfe

-- `.pack16` of home/decompress.asm.
local COMMON_BYTES = {
  0x00, 0xff, 0x01, 0x02, 0x03, 0xfe, 0x80, 0x07,
  0xc0, 0x7f, 0x04, 0x0f, 0x1f, 0x3f, 0x08, 0xfc,
}

local UNPACK = {
  [PACK_HIGH] = function(nibble) return nibble * 0x10 end,
  [PACK_COMMON] = function(nibble) return COMMON_BYTES[nibble + 1] end,
  [PACK_LOW] = function(nibble) return nibble end,
}

local function flipBits(value)
  local flipped = 0
  for bit = 0, 7 do
    flipped = flipped + math.floor(value / 2 ^ bit) % 2 * 2 ^ (7 - bit)
  end
  return flipped
end

local function toBytes(data)
  if type(data) ~= "string" then return data end
  local bytes = {}
  for i = 1, #data do bytes[i] = data:byte(i) end
  return bytes
end

local function reader(bytes)
  local pos = 0
  return function()
    pos = pos + 1
    return bytes[pos] or error("Polished LZ stream ended without $ff")
  end
end

-- The 1-based index in `out` a copy starts at.
local function copySource(out, nextByte)
  local offset = nextByte()
  if offset >= 0x80 then return #out + offset - 0xff end
  return offset * 0x100 + nextByte() + 1
end

local COMMANDS = {
  [DATA] = function(out, count, nextByte)
    for _ = 1, count do out[#out + 1] = nextByte() end
  end,
  [REPEAT] = function(out, count, nextByte)
    local value = nextByte()
    for _ = 1, count + 1 do out[#out + 1] = value end
  end,
  [ALTERNATE] = function(out, count, nextByte)
    local start = #out + 1
    out[start] = nextByte()
    out[start + 1] = nextByte()
    for i = 0, count - 1 do out[#out + 1] = out[start + i] end
  end,
  [ZERO] = function(out, count)
    for _ = 1, count do out[#out + 1] = 0 end
  end,
  [COPY_NORMAL] = function(out, count, nextByte)
    local from = copySource(out, nextByte)
    for i = 0, count - 1 do out[#out + 1] = out[from + i] end
  end,
  [COPY_FLIPPED] = function(out, count, nextByte)
    local from = copySource(out, nextByte)
    for i = 0, count - 1 do out[#out + 1] = flipBits(out[from + i]) end
  end,
  [COPY_REVERSED] = function(out, count, nextByte)
    local from = copySource(out, nextByte)
    for i = 0, count - 1 do out[#out + 1] = out[from - i] end
  end,
}

local function unpackNibbles(out, unpack, nextByte)
  local count = nextByte() + 1
  local byte
  for i = 1, count do
    if i % 2 == 1 then byte = nextByte() end
    local nibble = i % 2 == 1 and math.floor(byte / 0x10) or byte % 0x10
    out[#out + 1] = unpack(nibble)
  end
end

local function commandOf(first, nextByte)
  local command = math.floor(first / 0x20)
  if command ~= LONG then return command, first % 0x20 + 1 end
  return math.floor(first / 4) % 8, (first % 2) * 0x100 + nextByte() + 1
end

-- `data` is a byte string or a Lua array of bytes; returns a Lua array.
function Lz.decompress(data)
  local nextByte = reader(toBytes(data))
  local out = {}
  local first = nextByte()
  while first ~= LZ_END do
    if UNPACK[first] then
      unpackNibbles(out, UNPACK[first], nextByte)
    else
      local command, count = commandOf(first, nextByte)
      COMMANDS[command](out, count, nextByte)
    end
    first = nextByte()
  end
  return out
end

return Lz
