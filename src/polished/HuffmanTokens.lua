-- Polished Crystal's compressed text runs, v3.3.0's coder
-- (engine/text/compressed_text.asm ReadHuffmanToken, with the tables of
-- data/text/compressed_text.asm).
--
-- There is a tree per class of previous character, not one for all text:
--
--   HuffmanContexts   256 bytes: previous character -> offset into
--   HuffmanTrees      `dw` pointers to the trees, same bank
--   a tree            canonical: for each code length, how many codes it has
--                     and a one-byte displacement (from its own address) to
--                     the end of that length's tokens; then the tokens
--   HuffmanPairs      two characters a row
--
-- A token below the space character is a row of HuffmanPairs; $ec-$fb stand
-- for the low control characters; $ff says the next eight bits are the
-- token; the rest are characters.  A run starts as if after a space.
--
-- Neutral: a byte reader and the manifest's `huffman` table in, no engine.

local HuffmanTokens = {}
HuffmanTokens.__index = HuffmanTokens

local MAX_CODE_BITS = 32 -- a longer code is a bad pointer, not text

-- opts: byte(bank, address), huffman (the manifest's), and the three tables
-- as { bank, address }: contexts, trees, pairs.  A reader of plain strings
-- can do without the tables; a run needs them.
function HuffmanTokens.new(opts)
  return setmetatable({
    byte = opts.byte,
    h = opts.huffman,
    contexts = opts.contexts,
    trees = opts.trees,
    pairs = opts.pairs,
  }, HuffmanTokens)
end

-- Bits of a byte stream, most significant first.  Each run starts on a whole
-- byte, so a reader never outlives its run.
local function bitReader(nextByte)
  local value, left = 0, 0
  return function()
    if left == 0 then
      value = nextByte()
      if value == nil then return nil end
      left = 8
    end
    left = left - 1
    return math.floor(value / 2 ^ left) % 2
  end
end

function HuffmanTokens:treeAddress(previous)
  local offset = self.byte(self.contexts[1], self.contexts[2] + previous)
  if offset == nil then return nil end
  local bank, row = self.trees[1], self.trees[2] + offset
  local low, high = self.byte(bank, row), self.byte(bank, row + 1)
  return low and high and low + high * 256
end

-- The token a code stands for.  `code` is the prefix with every shorter code
-- subtracted, so it goes negative at the length that holds it: that is then
-- the distance back from the end of the length's tokens.
function HuffmanTokens:symbol(previous, nextBit)
  local bank, at = self.trees[1], self:treeAddress(previous)
  local code = 0
  for _ = 1, MAX_CODE_BITS do
    local bit = at and nextBit()
    local count = bit and self.byte(bank, at)
    if not count then return nil end
    code = code * 2 + bit - count
    if code < 0 then
      local displacement = self.byte(bank, at + 1)
      return displacement and self.byte(bank, at + 1 + (displacement + code) % 256)
    end
    at = at + 2
  end
  return nil
end

local function escaped(nextBit)
  local value = 0
  for _ = 1, 8 do
    local bit = nextBit()
    if bit == nil then return nil end
    value = value * 2 + bit
  end
  return value
end

-- The one or two characters a token stands for.
function HuffmanTokens:characters(token)
  local h = self.h
  if token < h.firstRegularChar then
    local bank, row = self.pairs[1], self.pairs[2] + token * 2
    return self.byte(bank, row), self.byte(bank, row + 1)
  end
  if token >= h.firstShiftedToken then return token - h.tokenShift end
  return token
end

-- A run's characters, one per call; nil when the bits run out or make no
-- sense.  nextByte() reads the run.
function HuffmanTokens:run(nextByte)
  assert(self.contexts and self.trees and self.pairs, "a compressed run needs the Huffman tables")
  local nextBit = bitReader(nextByte)
  local previous, pending = self.h.firstRegularChar, nil -- the space
  return function()
    local char = pending
    pending = nil
    if char == nil then
      local token = self:symbol(previous, nextBit)
      if token == self.h.escape then token = escaped(nextBit) end
      if token == nil then return nil end
      char, pending = self:characters(token)
    end
    previous = char
    return char
  end
end

return HuffmanTokens
