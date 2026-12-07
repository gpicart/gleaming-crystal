-- Polished Crystal text: Huffman-compressed runs, n-grams and text commands.
--
-- Polished compresses most of its text (data/text/compressed_text.asm,
-- macros/scripts/text.asm `_dchr`): a run starts with the byte <CTXT> and goes
-- on as a bit stream walked through TextCompressionHuffmanTree until it yields
-- a terminator ("@", <DONE> or <PROMPT>), then plain bytes resume at the next
-- whole byte.  Two more things sit between a byte and a glyph: n-grams
-- (bytes NGRAMS_START..NGRAMS_END, expanded through NgramStrings, the last
-- three through a WRAM name) and the text commands below NGRAMS_START.
--
-- This module reads all three straight from the ROM with the ranges in the
-- manifest's `huffman` table, after home/text.asm (ReadHuffmanChar,
-- DecompressString, PlaceNextChar, _PlaceNgramChar, TextCommands).  The tree
-- and the n-gram strings are never copied: they come from the player's ROM.
--
-- Neutral (docs/dev/phase1-plan.md): it needs a byte reader and the
-- manifest, nothing from the engine, so a mod can carry it as it is.

local HuffmanText = {}
HuffmanText.__index = HuffmanText

-- The decoded text uses the markers Crystal's rom_text already uses
-- (RomExtractorGen2:decodeGen2Text), so a Gen 2 text box can print it.
local LAYOUT = {
  ["<NEXT>"] = "\n", ["<LINE>"] = "\n", ["<LNBRK>"] = "\n",
  ["<CONT>"] = "\v", ["<PARA>"] = "\f",
  ["<TARGET>"] = "{TARGET}", ["<USER>"] = "{USER}", ["<ENEMY>"] = "{ENEMY}",
  ["¯"] = " ", -- SpaceChar
}
local NGRAM_VARS = { "{PLAYER}", "{RIVAL}", "{TRENDY}" }
local MAX_FAR_DEPTH = 8
local MAX_TEXT_BYTES = 8192

-- opts:
--   byte(bank, address) -> 0..255   the ROM reader
--   huffman                          manifest.huffman
--   charmap                          manifest.charmap (byte -> text)
--   textCommands                     manifest.textCommands
--   tree    = { bank, address }      TextCompressionHuffmanTree
--   ngrams  = { bank, address }      NgramStrings
function HuffmanText.new(opts)
  local h = assert(opts.huffman, "HuffmanText needs the manifest's huffman table")
  local read = assert(opts.byte, "HuffmanText needs a byte reader")
  local self = setmetatable({
    -- nil past the end of the bank's window (see below)
    byte = function(bank, address)
      local low = bank == 0 and 0 or 0x4000
      if address < low or address >= low + 0x4000 then return nil end
      return read(bank, address)
    end,
    h = h,
    charmap = opts.charmap or {},
    tree = assert(opts.tree, "HuffmanText needs TextCompressionHuffmanTree"),
    ngrams = opts.ngrams,
    ngramCache = {},
    commands = {},
  }, HuffmanText)
  for index, name in ipairs(opts.textCommands or {}) do
    self.commands[index - 1] = name
  end
  self.isTerminator = {
    [h.terminator] = true, [h.done] = true, [h.prompt] = true,
  }
  return self
end

-- Addresses: bank 0 is $0000-$3fff, a switchable bank is $4000-$7fff.  A
-- reader that walks off the end of a bank's window stops there (self.byte
-- returns nil): on hardware it would read the next bank's first byte, which
-- no real text does, so only a bad pointer gets that far.

-- One step down the tree from `node` along `bit`.
function HuffmanText:child(node, bit)
  return self.byte(self.tree[1], self.tree[2] + node * 2 + bit)
end

-- The character a leaf node stands for (ReadHuffmanChar's tail).
function HuffmanText:leafChar(node)
  local h = self.h
  if node < h.firstShiftedLeafNode then return node end
  return node - (h.firstShiftedLeafNode - h.firstShiftedLeafChar)
end

-- A cursor over a byte string that expands <CTXT> runs as it goes.  next()
-- returns the next character code; `cursor.address` is always the next
-- whole byte the raw stream would read.
function HuffmanText:cursor(bank, address)
  local text = self
  local c = { bank = bank, address = address, compressed = false,
    bits = 0, left = 0, read = 0 }

  local function rawByte()
    local value = text.byte(c.bank, c.address)
    if value == nil then return nil end
    c.address = c.address + 1
    c.read = c.read + 1
    return value
  end

  local function nextBit()
    if c.left == 0 then
      c.bits = rawByte()
      if c.bits == nil then return nil end
      c.left = 8
    end
    c.left = c.left - 1
    return math.floor(c.bits / 2 ^ c.left) % 2
  end

  function c.next()
    if c.read > MAX_TEXT_BYTES then return nil end
    if c.compressed then
      local node = text.h.rootNode
      local steps = 0
      repeat
        local bit = nextBit()
        node = bit and text:child(node, bit)
        steps = steps + 1
        -- off the bank, or not a tree walk: a bad pointer
        if node == nil or steps > 64 then return nil end
      until node >= text.h.firstLeafNode
      local char = text:leafChar(node)
      if text.isTerminator[char] then
        -- DecompressString leaves the string pointer after the last byte it
        -- loaded, so plain bytes resume on the next whole byte.
        c.compressed = false
        c.left = 0
      end
      return char
    end
    local value = rawByte()
    if value == nil then return nil end
    if value == text.h.ctxt then
      c.compressed = true
      c.left = 0
      return c.next()
    end
    return value
  end

  return c
end

-- The string an n-gram byte stands for.  NgramStrings is a table of one-byte
-- relative offsets (`dr`): entry n points at its own address + offset.  The
-- strings are `rawchar` text ending in "@"; the last three entries point at a
-- `dw` WRAM name instead (wPlayerName, wRivalName, wTrendyPhrase).
function HuffmanText:ngram(code)
  local h = self.h
  local index = code - h.ngramsStart
  if code >= h.ngramsVarStart then
    return NGRAM_VARS[code - h.ngramsVarStart + 1] or ("{BYTE:%02X}"):format(code)
  end
  local cached = self.ngramCache[code]
  if cached then return cached end
  if not self.ngrams then
    cached = self.charmap[tostring(code)] or ("{BYTE:%02X}"):format(code)
  else
    local bank, base = self.ngrams[1], self.ngrams[2]
    local entry = base + index
    local offset = self.byte(bank, entry) or 0
    local at = entry + offset
    local out = {}
    for i = 0, 15 do
      local b = self.byte(bank, at + i)
      if b == nil or b == h.terminator then break end
      out[#out + 1] = self:glyph(b)
    end
    cached = table.concat(out)
  end
  self.ngramCache[code] = cached
  return cached
end

-- One printable character (a code at or above NGRAMS_START that is neither a
-- terminator nor <CTXT>) as text.
function HuffmanText:glyph(code)
  local h = self.h
  if code >= h.ngramsStart and code <= h.ngramsEnd then
    return self:ngram(code)
  end
  local name = self.charmap[tostring(code)]
  if name == nil then return ("{BYTE:%02X}"):format(code) end
  return LAYOUT[name] or name
end

-- A name or other plain string: characters until "@" (or `maxBytes` raw
-- bytes, for fixed-width name tables), n-grams expanded.  Returns the text
-- and the address after the last byte read.
function HuffmanText:string(bank, address, maxBytes)
  local c = self:cursor(bank, address)
  local out = {}
  while true do
    if maxBytes and c.read >= maxBytes and not c.compressed then break end
    local char = c.next()
    if char == nil or self.isTerminator[char] then break end
    if char < self.h.ngramsStart then break end
    out[#out + 1] = self:glyph(char)
  end
  return table.concat(out), c.address
end

-- A text script (`text`, `text_far`, `text_ram`...): the commands of
-- home/text.asm TextCommands, with the strings in between.  Returns the
-- decoded text in Crystal's rom_text markers and the address after its last
-- byte (where a script's `writethistext` carries on), and, when `buffers` is
-- a table, appends each `text_ram` address to it.
--
-- Command bytes ($00..NGRAMS_START-1) end any string in progress and run;
-- any other byte starts or continues a string.  "@" ends a string and returns
-- to the commands; at the command level it ends the text, as <DONE> and
-- <PROMPT> always do.
function HuffmanText:text(bank, address, buffers)
  local out = {}
  local ended, after = self:runText(bank, address, out, buffers, 0)
  if ended == "done" then out[#out + 1] = "{DONE}" end
  if ended == "prompt" then out[#out + 1] = "{PROMPT}" end
  return table.concat(out), after
end

-- Returns "end" ("@" at the command level), "done", "prompt" or "stop"
-- (text_asm, or something unreadable), and the address after the last byte
-- this level read.
function HuffmanText:runText(bank, address, out, buffers, depth)
  local h = self.h
  local c = self:cursor(bank, address)
  local inString = false
  while true do
    local char = c.next()
    if char == nil then return "stop", c.address end
    if char == h.done then return "done", c.address end
    if char == h.prompt then return "prompt", c.address end
    if char == h.terminator then
      if not inString then return "end", c.address end
      inString = false
    elseif char < h.ngramsStart and not c.compressed then
      inString = false
      local command = self.commands[char]
      if command == "<RAM>" then
        out[#out + 1] = "{STRBUF}"
        local lo, hi = self.byte(c.bank, c.address), self.byte(c.bank, c.address + 1)
        if not (lo and hi) then return "stop", c.address end
        if buffers then buffers[#buffers + 1] = lo + hi * 256 end
        c.address = c.address + 2
      elseif command == "<NUM>" then
        out[#out + 1] = "{NUM}"
        c.address = c.address + 3
      elseif command == "<SOUND>" then
        c.address = c.address + 1
      elseif command == "<FAR>" then
        -- `dab`: address word, then bank.  The far text runs as a call: when
        -- it ends with "@" the commands carry on after the pointer.
        local lo, hi = self.byte(c.bank, c.address), self.byte(c.bank, c.address + 1)
        local farBank = self.byte(c.bank, c.address + 2)
        c.address = c.address + 3
        if not (lo and hi and farBank) or depth >= MAX_FAR_DEPTH then return "stop", c.address end
        local ended = self:runText(farBank, lo + hi * 256, out, buffers, depth + 1)
        if ended ~= "end" then return ended, c.address end
      elseif command == "<PLURAL>" then
        out[#out + 1] = "{PLURAL}"
      elseif command == "<ASM>" then
        return "stop", c.address
      end
      -- <START> opens a string at the next byte; <WAIT>, <PAUSE> and <DAY>
      -- print nothing the cache can hold.
      if command == "<START>" then inString = true end
    else
      inString = true
      out[#out + 1] = self:glyph(char)
    end
  end
end

return HuffmanText
