-- Polished Crystal's LZ variant (home/decompress.asm, `_Decompress`).
--
-- The command byte layout is pokecrystal's -- 3-bit command, 5-bit count,
-- 111ccc.. for a long count, $ff to end -- but Polished's routine writes
-- different amounts for two commands, so src/import/Rom.lua's decoder comes
-- up short on its graphics (BattleExtrasGFX decodes to 486 of 512 bytes):
--
--   count n+1 = the 5-bit count (or long count) plus one, as in pokecrystal
--   data       n+1 literal bytes
--   iterate    one byte, then n+1 more copies of it          -> n+2 bytes
--   alternate  two bytes, then n+1 bytes copied from where
--              they start (the copy chases its own tail)      -> n+3 bytes
--   zero       n+1 zeros
--   copy       n+1 bytes from an offset: normal, bit-flipped or reversed;
--              an offset byte with bit 7 set is a 7-bit lookback from the
--              current position (-1 - low bits), else a 15-bit offset from
--              the start of the output
--   long       111cccxl llllllll: the routine keeps only bit 0 of the
--              first byte's count bits, so the count is 9 bits
--
-- Neutral: bytes in, bytes out.

local Lz = {}

local LZ_END = 0xff
local DATA, ITERATE, ALTERNATE, ZERO = 0, 1, 2, 3
local COPY_FLIPPED, COPY_REVERSED, LONG = 5, 6, 7

local function flipBits(value)
  local flipped = 0
  for bit = 0, 7 do
    flipped = flipped + math.floor(value / 2 ^ bit) % 2 * 2 ^ (7 - bit)
  end
  return flipped
end

-- `data` is a byte string or a Lua array of bytes; returns a Lua array.
function Lz.decompress(data)
  local bytes = data
  if type(data) == "string" then
    bytes = {}
    for i = 1, #data do bytes[i] = data:byte(i) end
  end
  local pos = 1
  local function nextByte()
    local value = bytes[pos]
    if value == nil then error("Polished LZ stream ended without $ff") end
    pos = pos + 1
    return value
  end

  local out = {}
  while true do
    local first = nextByte()
    if first == LZ_END then break end
    local command, count
    if math.floor(first / 0x20) == LONG then
      command = math.floor(first / 4) % 8
      count = (first % 2) * 0x100 + nextByte() + 1
    else
      command = math.floor(first / 0x20)
      count = first % 0x20 + 1
    end

    if command == DATA then
      for _ = 1, count do out[#out + 1] = nextByte() end
    elseif command == ITERATE then
      local value = nextByte()
      for _ = 1, count + 1 do out[#out + 1] = value end
    elseif command == ALTERNATE then
      local start = #out + 1
      out[start] = nextByte()
      out[start + 1] = nextByte()
      for i = 0, count - 1 do out[#out + 1] = out[start + i] end
    elseif command == ZERO then
      for _ = 1, count do out[#out + 1] = 0 end
    else
      local offset = nextByte()
      local from
      if offset >= 0x80 then
        from = #out - (offset % 0x80) -- 1-based: next index - 1 - low bits
      else
        from = offset * 0x100 + nextByte() + 1
      end
      if command == COPY_FLIPPED then
        for i = 0, count - 1 do out[#out + 1] = flipBits(out[from + i]) end
      elseif command == COPY_REVERSED then
        for i = 0, count - 1 do out[#out + 1] = out[from - i] end
      else
        for i = 0, count - 1 do out[#out + 1] = out[from + i] end
      end
    end
  end
  return out
end

return Lz
