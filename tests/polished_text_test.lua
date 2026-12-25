-- Polished Crystal text decoding and LZ (phase 1, PR 2).
-- ROM-free: the Huffman tables, the n-gram table, the texts and the LZ streams
-- are tiny synthetic ones written for this test; the token ranges, text
-- commands and charmap come from tools/rom_manifest_polishedcrystal_3_3_0.json.
--   luajit tests/polished_text_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished text")
local check, eq = S.check, S.eq

love = require("tests.love_stub")

local Json = require("src.link.Json")
local HuffmanText = require("src.polished.HuffmanText")
local Lz = require("src.polished.Lz")

local file = assert(io.open("tools/rom_manifest_polishedcrystal_3_3_0.json", "r"))
local m = assert(Json.decode(file:read("*a")))
file:close()
local h = m.huffman

-- A fake cartridge: bytes by (bank, address).
local rom = {}
local function poke(bank, address, list)
  for i, b in ipairs(list) do rom[bank * 0x10000 + address + i - 1] = b end
end
local function byte(bank, address)
  return rom[bank * 0x10000 + address] or 0
end

-- ------- the Huffman tables
-- Two canonical trees: a (count, displacement) pair per code length, then
-- the tokens.  A displacement counts from its own address to the end of its
-- length's tokens.
--   after an A:       escape = 0, space = 10, @ = 11
--   after the rest:   A = 0, B = 10, @ = 110, pair 0 ("BA") = 111
local A, B, SPACE = 0x80, 0x81, h.firstRegularChar
local AT = h.terminator + h.tokenShift
check(AT >= h.firstShiftedToken and AT <= h.lastShiftedToken, "the terminator's token is a shifted one")
local HUFF, CONTEXTS, TREES, PAIRS = 1, 0x4800, 0x4a00, 0x4b00
poke(HUFF, CONTEXTS + A, { 2 })              -- the second pointer; the rest use the first
poke(HUFF, TREES, { 0x04, 0x4a, 0x0e, 0x4a })
poke(HUFF, TREES + 4, { 1, 6, 1, 5, 2, 5, A, B, AT, 0 })
poke(HUFF, TREES + 14, { 1, 4, 2, 4, h.escape, SPACE, AT })
poke(HUFF, PAIRS, { B, A })

-- ------- n-grams: one string, "BA", at a `dr` offset
local NG_BANK, NG = 1, 0x4000
poke(NG_BANK, NG, { 4 })                 -- entry 0 -> NG + 4
poke(NG_BANK, NG + 4, { B, A, h.terminator })

local text = HuffmanText.new({
  byte = byte, huffman = h, charmap = m.charmap, textCommands = m.textCommands,
  contexts = { HUFF, CONTEXTS }, trees = { HUFF, TREES }, pairs = { HUFF, PAIRS },
  ngrams = { NG_BANK, NG },
})

-- ------- 1. tokens
eq(table.concat({ text.tokens:characters(0) }, ","), B .. "," .. A, "a low token is a pair of characters")
eq(text.tokens:characters(A), A, "a plain token is its own character")
eq(text.tokens:characters(AT), h.terminator, "a shifted token maps back down")

-- ------- 2. a compressed string
-- pair "BA" = 111; after the A, escape and $81 = 0 10000001; after the B,
-- A = 0; after the A, @ = 11: 11101000 0001011(0) = $e8 $16
local T_BANK = 2
poke(T_BANK, 0x4000, { h.ctxt, 0xe8, 0x16, A })
local s, after = text:string(T_BANK, 0x4000)
eq(s, "BABA", "each character picks the next one's tree")
eq(after, 0x4003, "and plain bytes resume at the next whole byte")
-- A = 0, then the space = 10 and, after it, @ = 110
poke(T_BANK, 0x4010, { h.ctxt, 0x58 })
eq((text:string(T_BANK, 0x4010)), "A ", "a run starts as if after a space")

-- ------- 3. plain strings, n-grams and the WRAM names
poke(T_BANK, 0x4100, { A, h.ngramsStart, B, h.terminator })
eq((text:string(T_BANK, 0x4100)), "ABAB", "an n-gram expands from NgramStrings")
poke(T_BANK, 0x4110, { h.ngramsVarStart, SPACE, h.ngramsVarStart + 1, h.terminator })
eq((text:string(T_BANK, 0x4110)), "{PLAYER} {RIVAL}", "the last n-grams are names")
poke(T_BANK, 0x4120, { A, A, A, A, h.terminator, B })
eq((text:string(T_BANK, 0x4120, 3)), "AAA", "a fixed-width row stops at its width")

-- ------- 4. text commands
local cmd = {}
for i, name in ipairs(m.textCommands) do cmd[name] = i - 1 end
local LINE
for code, name in pairs(m.charmap) do if name == "<LINE>" then LINE = tonumber(code) end end

-- A string, <RAM>, a line break, a compressed tail and <DONE>.
poke(T_BANK, 0x4200, {
  A, h.terminator,                 -- "A", back to the commands
  cmd["<RAM>"], 0x34, 0x12,        -- text_ram $1234
  cmd["<START>"], LINE, B,          -- text: "\nB"
  h.ctxt, 0xe8, 0x16,              -- "BABA@" compressed: ends the string
  h.done,
})
local buffers = {}
eq(text:text(T_BANK, 0x4200, buffers), "A{STRBUF}\nBBABA{DONE}",
  "strings and commands interleave")
eq(buffers[1], 0x1234, "text_ram's address is reported")

-- <FAR> runs as a call: the far text's "@" returns to the caller.
poke(3, 0x5000, { B, B, h.terminator, h.terminator })
poke(T_BANK, 0x4300, {
  A, h.terminator,
  cmd["<FAR>"], 0x50, 0x00, 3,      -- high byte first
  cmd["<NUM>"], 0, 0, 0,
  h.prompt,
})
eq(text:text(T_BANK, 0x4300), "ABB{NUM}{PROMPT}", "text_far comes back to its caller")

-- text_farend sets the address's top bit: the text ends with the far one.
poke(T_BANK, 0x4380, { cmd["<FAR>"], 0xd0, 0x00, 3, A, h.done })
local far, farAfter = text:text(T_BANK, 0x4380)
eq(far, "BB", "text_farend does not come back")
eq(farAfter, 0x4384, "and the bytes after the pointer are the next thing")

-- <ASM> stops: the rest is code.
poke(T_BANK, 0x4400, { A, h.terminator, cmd["<ASM>"], 0xc9 })
eq(text:text(T_BANK, 0x4400), "A", "text_asm ends what the cache can hold")

-- A pointer to garbage does not hang.
poke(T_BANK, 0x4500, { h.ctxt, 0x00, 0x00 })
local ok = pcall(function() return text:text(T_BANK, 0x4500) end)
check(ok, "a run of zero bits ends instead of looping")

-- A string that runs off the end of its bank stops there.
poke(T_BANK, 0x7ffe, { A, B })
eq((text:string(T_BANK, 0x7ffe)), "AB", "a string stops at the end of its bank")
poke(T_BANK, 0x7ffd, { cmd["<FAR>"], 0x50, 0x00 })
eq(text:text(T_BANK, 0x7ffd), "", "a pointer cut by the bank's end is not followed")

-- ------- 5. Polished's LZ
local function list(t) return table.concat(t, ",") end
eq(list(Lz.decompress({ 0x02, 1, 2, 3, 0xff })), "1,2,3", "data: n+1 literal bytes")
eq(list(Lz.decompress({ 0x21, 7, 0xff })), "7,7,7", "iterate: one byte, then n+1 more")
eq(list(Lz.decompress({ 0x41, 1, 2, 0xff })), "1,2,1,2",
  "alternate: two bytes, then n+1 copied from where they start")
eq(list(Lz.decompress({ 0x61, 0xff })), "0,0", "zero: n+1 zeros")
eq(list(Lz.decompress({ 0x01, 1, 2, 0x81, 0xfe, 0xff })), "1,2,1,2",
  "copy: a signed step back from the next output byte")
eq(list(Lz.decompress({ 0x01, 1, 2, 0x80, 0x00, 0x00, 0xff })), "1,2,1",
  "copy: a 15-bit offset from the start")
eq(list(Lz.decompress({ 0x00, 0x80, 0xa0, 0xff, 0xff })), "128,1",
  "copy flipped reverses each byte's bits")
eq(list(Lz.decompress({ 0x01, 1, 2, 0xc1, 0xff, 0xff })), "1,2,2,1",
  "copy reversed walks backwards")
eq(list(Lz.decompress({ 0xfc, 2, 0x12, 0x30, 0xff })), "16,32,48",
  "packed high nibbles, an odd count leaves the last one unread")
eq(list(Lz.decompress({ 0xfd, 1, 0x1f, 0xff })), "255,252", "packed common bytes")
eq(list(Lz.decompress({ 0xfe, 1, 0x12, 0xff })), "1,2", "packed low nibbles")
local long = Lz.decompress({ 0xed, 0x00, 0xff }) -- 111 011 01: zero, count 0x100 + 1
eq(#long, 0x101, "a long count keeps bit 0 of its high bits")
local ok2 = pcall(Lz.decompress, { 0x02, 1 })
check(not ok2, "a stream without $ff is an error")

S.finish()
