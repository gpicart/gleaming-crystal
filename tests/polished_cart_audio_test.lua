-- The song translator and the cart's audio wiring (phase 3, PR 1):
-- cart/runtime/audio/Translate.lua and cart/runtime/Audio.lua.  ROM-free:
-- hand-built command streams in Polished's dialect, checked byte by byte
-- against Crystal's, and run through the engine's own decoder (ChipSynth,
-- from .upstream/) where it matters.  The whole corpus is checked by
-- tests/polished_cart_audio_diff_test.lua against a real cache.
--   luajit tests/polished_cart_audio_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart audio")
local check, eq = S.check, S.eq

local Translate = require("cart.runtime.audio.Translate")
local Audio = require("cart.runtime.Audio")
local ChipSynth = require("src.core.ChipSynth")

local function hex(s)
  local out = {}
  for i = 1, #s do out[i] = ("%02X"):format(s:byte(i)) end
  return table.concat(out, " ")
end

-- A bank whose bytes start at `at` (default $4000).
local function bank(bytes, at)
  at = at or 0x4000
  local mem = {}
  for i, b in ipairs(bytes) do mem[at + i - 1] = b end
  return function(address)
    local v = mem[address]
    if v == nil then error(("read of unset $%04X"):format(address)) end
    return v
  end, mem
end

local function one(stream, number, rows)
  local read = bank(stream)
  return Translate.program(read, { { number = number or 1, address = 0x4000, rows = rows } })
end

-- ------------------------------------------------------------- the table

local cases = {
  { "notes and octaves are the same", { 0xD3, 0x10, 0x2F, 0x00, 0xFF }, "D3 10 2F 00 FF" },
  { "duty cycle takes an operand", { 0xD9, 0xDB, 0xFF }, "DB 01 DB 03 FF" },
  { "note_type moves to $D8", { 0xDC, 0x0C, 0xA7, 0xFF }, "D8 0C A7 FF" },
  { "transpose moves to $D9", { 0xDD, 0x12, 0xFF }, "D9 12 FF" },
  { "tempo moves to $DA: a byte plus 50", { 0xDE, 0x34, 0xFF }, "DA 00 66 FF" },
  { "tempo past $FF carries into the high byte", { 0xDE, 0xFF, 0xFF }, "DA 01 31 FF" },
  { "volume_envelope moves to $DC", { 0xDF, 0x82, 0xFF }, "DC 82 FF" },
  { "pitch_sweep moves to $DD", { 0xE0, 0x17, 0xFF }, "DD 17 FF" },
  { "duty_cycle_pattern moves to $DE", { 0xE1, 0x1B, 0xFF }, "DE 1B FF" },
  { "pitch_slide moves to $E0", { 0xE3, 0x05, 0x34, 0xFF }, "E0 05 34 FF" },
  { "vibrato moves to $E1", { 0xE4, 0x12, 0x23, 0xFF }, "E1 12 23 FF" },
  { "volume moves to $E5", { 0xE6, 0x77, 0xFF }, "E5 77 FF" },
  { "pitch_offset moves to $E6: one byte under $80", { 0xE7, 0x02, 0xFF }, "E6 00 02 FF" },
  { "pitch_offset: two bytes, the flag bit off", { 0xE7, 0x81, 0x02, 0xFF }, "E6 01 02 FF" },
  { "tempo_relative moves to $E9", { 0xE8, 0xFE, 0xFF }, "E9 FE FF" },
  { "new_song moves to $EB", { 0xEA, 0x05, 0x00, 0xFF }, "EB 05 00 FF" },
  { "sfx priority moves to $EC/$ED", { 0xEB, 0xEC, 0xFF }, "EC ED FF" },
  { "panning becomes $EF with the tracks", { 0xED, 0xEE, 0xEF, 0xFF }, "EF F0 EF 0F EF FF FF" },
  { "$F0-$F8 do nothing and go", { 0xF0, 0x10, 0xF8, 0xFF }, "10 FF" },
  { "set_condition stays", { 0xFA, 0x02, 0xFF }, "FA 02 FF" },
}
for _, c in ipairs(cases) do
  local r, err = one(c[2])
  eq(r and hex(r.blob) or err, c[3], c[1])
end

-- note_type on the noise channel reads one byte, in both dialects
eq(hex(one({ 0xDC, 0x0C, 0xFF }, 4).blob), "D8 0C FF", "note_type on the noise channel: one operand")

-- toggle_noise: on reads the kit; the kit byte stays
eq(hex(one({ 0xE5, 0x03, 0x21, 0xFF }, 4).blob), "E3 03 21 FF", "toggle_noise moves to $E3")
-- noisesampleset: on -> off then on with the kit; off -> on with the kit, then off
eq(hex(one({ 0xE5, 0x01, 0xF9, 0x04, 0x21, 0xFF }, 4).blob), "E3 01 E3 E3 04 21 FF",
  "noisesampleset with noise on: off, then on with the kit")
eq(hex(one({ 0xF9, 0x04, 0x21, 0xFF }, 4).blob), "E3 04 E3 21 FF",
  "noisesampleset with noise off: on with the kit, then off again")

-- toggle_sfx makes notes into raw rows (4 bytes; 3 on the noise channel)
eq(hex(one({ 0xE2, 0x31, 0xA2, 0x34, 0x07, 0xFF }, 1).blob), "DF 31 A2 34 07 FF",
  "toggle_sfx: the next note is a row")
eq(hex(one({ 0x31, 0xA2, 0x34, 0xFF }, 8, true).blob), "31 A2 34 FF",
  "a sound effect's noise channel reads three-byte rows")

-- ------------------------------------------------------------ relocation

-- duty (1 -> 2) before a loop target, a call and a jump: every pointer moves
-- $4000: D8        duty 0             -> DB 00
-- $4001: 10        note               -> 10              (out $4002)
-- $4002: FD 02 04  loop 2, 4 back to $4001 -> FD 02 02 40
-- $4005: FE 0B 40  call $400B         -> FE 0D 40
-- $4008: FC 00 40  jump $4000         -> FC 00 40
-- $400B: ED        pan left           -> EF F0           (out $400D)
-- $400C: 20 FF                        -> 20 FF
local r = one({ 0xD8, 0x10, 0xFD, 0x02, 0x04, 0xFE, 0x0B, 0x40, 0xFC, 0x00, 0x40,
  0xED, 0x20, 0xFF })
eq(hex(r.blob), "DB 00 10 FD 02 02 40 FE 0D 40 FC 00 40 EF F0 20 FF", "pointers are relocated")
eq(r.channels[1].address, 0x4000, "the channel starts at the blob's base")

-- unreachable bytes are dropped, and a channel that starts later moves
local read = bank({ 0xAA, 0xBB, 0xD8, 0x10, 0xFF, 0x77, 0x20, 0xFF })
r = Translate.program(read, { { number = 1, address = 0x4002 }, { number = 2, address = 0x4006 } })
eq(hex(r.blob), "DB 00 10 FF 20 FF", "only reachable code is kept")
eq(r.channels[2].address, 0x4004, "the second channel's start moves with it")

-- conditional jump: both ways are walked and the pointer moves
r = one({ 0xD8, 0xFB, 0x01, 0x07, 0x40, 0x10, 0xFF, 0x20, 0xFF })
eq(hex(r.blob), "DB 00 FB 01 08 40 10 FF 20 FF", "jump_if is relocated and both ways kept")

-- toggle_noise reached again with noise on turns it off without the kit: the
-- kit byte is then a note, the same byte in both dialects
r = one({ 0xE5, 0x02, 0x21, 0xFD, 0x03, 0x06, 0xFF }, 4)
eq(hex(r.blob), "E3 02 21 FD 03 00 40 FF", "a looped toggle_noise lays out once")
eq(r.counts.toggle_noise_off, 1, "and the walk saw it turn noise off")
-- but noisesampleset reached in both states cannot be spelled once
local _, err = one({ 0xF9, 0x02, 0xE5, 0x01, 0xFD, 0x03, 0x07, 0xFF }, 4)
check(err and err:find("two ways"), "noisesampleset reached with noise on and off is an error (%s)", tostring(err))

-- a call inside a subroutine: Polished keeps one return address
r = one({ 0xFE, 0x04, 0x40, 0xFF, 0xFE, 0x0A, 0x40, 0xFC, 0x04, 0x40, 0x10, 0xFF })
check(r ~= nil, "a nested call that never returns translates")
_, err = one({ 0xFE, 0x04, 0x40, 0xFF, 0xFE, 0x08, 0x40, 0xFF, 0x10, 0xFF })
check(err and err:find("nested"), "one whose outer subroutine returns is an error (%s)", tostring(err))

-- restart_channel goes to the header's stream
r = one({ 0x10, 0xE9, 0x05, 0x40, 0xFF, 0x00, 0x08, 0x40, 0x20, 0xFF })
eq(hex(r.blob), "10 FC 04 40 20 FF", "restart_channel jumps to the header's address")

-- what does not decode is an error, never a guess
_, err = one({ 0x10, 0xFC, 0x00, 0x90 })
check(err and err:find("leaves the bank"), "a pointer out of the bank is an error (%s)", tostring(err))

-- headers
read = bank({ 0x80, 0x10, 0x40, 0x01, 0x20, 0x40, 0x02, 0x30, 0x40 })
local h = Translate.header(read, 0x4000)
eq(#h, 3, "three channels in the header")
eq(h[1].number .. "@" .. ("%04X"):format(h[1].address), "1@4010", "channel 1")
eq(h[3].number .. "@" .. ("%04X"):format(h[3].address), "3@4030", "channel 3")

-- ------------------------------------------------- through the engine

-- The translated stream, decoded by ChipSynth itself: tempo, duty, panning
-- and the note come out as Polished meant them.
ChipSynth.setStereo(true)
r = one({ 0xDE, 0x100 - 50, 0xD9, 0xEE, 0xDC, 0x01, 0xA0, 0xD4, 0x13, 0xFF })
local engine = ChipSynth.newEngine({ audio = { generation = 2 } },
  { chip = { blob = r.blob, channels = r.channels } })
local channel = engine.channels[1]
local event = channel:nextEvent()
eq(engine.tempo, 0x100, "ChipSynth reads the tempo as $0100")
eq(channel.duty, 1, "the duty from the opcode")
eq(event.panLeft, false, "panned right: not on the left")
eq(event.panRight, true, "but on the right")
eq(event.volume, 10, "the envelope from note_type")
check(event.register and event.register > 0, "a tone (%s)", tostring(event.register))

-- --------------------------------------------------------------- drumkits

-- Polished's two-level relative tables: Drumkits at $5000, two kits.
local mem = {}
local function put(at, ...) for i, b in ipairs({ ... }) do mem[at + i - 1] = b end end
-- Drumkits: kit0 at $5002 (rel 2), kit1 at $5012 (rel $11 from $5001)
put(0x5000, 0x02, 0x11)
-- kit0's 16 entries at $5002: pitch p -> instrument $5030 for all but pitch 1 -> $5036
for p = 0, 15 do put(0x5002 + p, (0x5030 - (0x5002 + p))) end
put(0x5003, 0x5036 - 0x5003)
for p = 0, 15 do put(0x5012 + p, (0x5039 - (0x5012 + p))) end
put(0x5030, 0x20, 0x11, 0x00, 0xFF, 0x00, 0x00) -- Drum00: one row then $FF... (padding)
put(0x5036, 0x21, 0xC1, 0x33)
put(0x5039, 0xFF)
put(0x5034, 0x00, 0x00)
mem[0x5033] = 0xFF
local function drumRead(a) return mem[a] or 0x00 end
local image = assert(Translate.drumkits(drumRead, 0x5000, 2))
eq(#image, 0x4000, "the drum bank is a whole bank")
local function word(at) return image:byte(at - 0x4000 + 1) + image:byte(at - 0x4000 + 2) * 256 end
local kit0, kit1 = word(0x4000), word(0x4002)
eq(kit0, 0x4004, "kit 0's table follows the kit table")
eq(kit1, 0x4004 + 32, "kit 1's table follows kit 0's")
local function rows(at)
  local out = {}
  for i = 0, 8 do
    local b = image:byte(at - 0x4000 + 1 + i)
    out[#out + 1] = ("%02X"):format(b)
    if b == 0xFF and i % 3 == 0 then break end
  end
  return table.concat(out, " ")
end
eq(rows(word(kit0 + 2)), "21 C1 33 FF", "kit 0, pitch 1: its own instrument, rows to $FF")
eq(rows(word(kit0 + 4)), "20 11 00 FF", "kit 0, pitch 2: the shared one")
eq(rows(word(kit1 + 6)), "FF", "kit 1: an empty instrument")
-- and ChipSynth reads them as Polished meant
local drumEngine = ChipSynth.newEngine({ audio = { generation = 2, programBytes = image,
  bankOrder = { 0x80 }, drumkits = { bank = 0x80, address = 0x4000 } } },
  { chip = { blob = string.char(0xFF), channels = { { number = 4, address = 0x4000 } } } })
local segments = drumEngine:drumInstrumentGen2(0, 1)
eq(#segments, 1, "one row in kit 0, pitch 1")
eq(segments[1].volume .. "/" .. segments[1].parameter, "12/51", "with its envelope and noise parameter")

-- ------------------------------------------------------------------ waves

local waveBytes = {}
for i = 1, 32 do waveBytes[i] = (i % 2 == 1) and 0x0F or 0x80 end
local waves = Translate.waves(bank(waveBytes), 0x4000, 2)
eq(#waves, 2, "two waves")
eq(#waves[1], 32, "32 samples each")
eq(waves[1][1], -1, "nibble 0 is -1")
eq(waves[1][2], 7 / 8, "nibble 15 is 7/8")
eq(waves[1][3], 0, "nibble 8 is 0")

-- ------------------------------------------------------------- Audio.lua

-- Map music bytes: Polished's specials reach the engine's rules.
local order = { "Music_Nothing", "Music_Town", "Music_GoldenrodCity" }
for i = #order + 1, 140 do order[i] = "Music_Song" .. i end
local function mm(byte) local b, s = Audio.mapMusic(byte, order) return b .. ":" .. tostring(s) end
eq(mm(1), "1:Music_Town", "a plain song keeps its byte")
eq(mm(0), "0:nil", "Music_Nothing is silence")
eq(mm(130), "0:Music_Song131", "a song id of $80 or more is cleared (the engine would read the Radio Tower rule)")
eq(mm(100), "0:Music_Song101", "and so is 100 (the engine's Mahogany mart)")
eq(mm(0xFF), (0x80 + 2) .. ":Music_GoldenrodCity", "$FF: the engine's Radio Tower rule, on Goldenrod's song")
eq(mm(0xFE), "100:Music_CherrygroveCity", "$FE: the engine's Mahogany mart")
eq(mm(0xFD), "0:Music_LavenderTownFRLG", "$FD: Lavender's song before the exorcism")

local maps = { A = { music = 1 }, B = { music = 0 }, C = { music = 0xFE }, D = { music = 130 } }
local songs = { Music_Town = {}, Music_CherrygroveCity = {}, Music_Song131 = {} }
local out, counts = Audio.mapSongs(maps, order, songs)
eq(out.A, "Music_Town", "map A plays its song")
eq(out.B, false, "map B is silent")
eq(out.C, "Music_CherrygroveCity", "map C, the alternate's default")
eq(maps.D.music, 0, "map D's byte is cleared")
eq(maps.D.polishedMusic, 130, "Polished's byte is kept")
eq(counts.song .. "/" .. counts.silent .. "/" .. counts.alternate, "3/1/1", "counted")
Audio.mapSongs(maps, order, songs)
eq(maps.D.polishedMusic, 130, "a second pass reads Polished's byte again")

-- Translate.bank: two effects, three channels, one shared subroutine.
local effectBank = {}
local function eb(a, ...) for i, v in ipairs({ ... }) do effectBank[a + i - 1] = v end end
eb(0x4000, 0x04, 0x10, 0x40)                    -- Sfx_A: channel 5
eb(0x4003, 0x45, 0x20, 0x40, 0x07, 0x30, 0x40)  -- Sfx_B: channels 6 and 8
eb(0x4010, 0x01, 0xF0, 0x34, 0x12, 0xFE, 0x40, 0x40, 0xFF) -- a row, call, end
eb(0x4020, 0xE2, 0xFE, 0x40, 0x40, 0xFF)        -- toggle_sfx, call, end
eb(0x4030, 0x02, 0xA1, 0x55, 0xFF)              -- a noise row, end
eb(0x4040, 0xD9, 0xFF)                          -- duty_cycle 1, ret
local function ebRead(a) return effectBank[a] or 0 end
local bank2 = assert(Translate.bank(ebRead, { 0x4000, 0x4003 }))
eq(#bank2.image, 0x4000, "a bank image is a whole bank")
eq(hex(bank2.image:sub(1, 9)), "04 09 40 45 11 40 07 16 40", "the headers first, pointers moved")
eq(hex(bank2.image:sub(10, 29)),
  "01 F0 34 12 FE 1A 40 FF DF FE 1A 40 FF 02 A1 55 FF DB 01 FF",
  "then one program, the subroutine laid out once")
eq(bank2.headers[0x4003], 0x4003, "a header's new address")
eq(bank2.bytes, 29, "bytes used")
check(Translate.bank(function(a) return a == 0x4000 and 0x04 or (a == 0x4001 and 0x00) or 0 end,
  { 0x4000 }) == nil, "a pointer out of the bank fails the bank")

-- Audio.effects: one bad header in a bank costs only itself.
eb(0x4009, 0x04, 0x00, 0x48)                    -- Sfx_C: channel 5 at $4800
eb(0x4800, 0xFC, 0x00, 0x00)                    -- a jump out of the bank
local outs, effects = Audio.effects(function() return ebRead end, {
  { Sfx_A = { bank = 2, address = 0x4000 }, Sfx_B = { bank = 2, address = 0x4003 },
    Sfx_C = { bank = 2, address = 0x4009 } },
  { Cry_A = { bank = 2, address = 0x4000 } },
})
eq(#effects.images, 1, "one bank")
eq(effects.banks[1], 2, "numbered as Polished's")
eq(outs[1].Sfx_B.address, 0x4003, "an effect's header in the image")
eq(outs[2].Cry_A.address, outs[1].Sfx_A.address, "a header two tables share is translated once")
check(outs[1].Sfx_C == nil, "an effect that does not translate is left out")
check(tostring(effects.failed.Sfx_C):find("leaves the bank"), "with its reason (%s)",
  tostring(effects.failed.Sfx_C))
eq(hex(effects.images[1]:sub(1, 9)), "04 09 40 45 11 40 07 16 40", "and the rest of its bank is as before")

-- Audio.effectDefs and the cry pitch.
eq(Audio.cryPitch(-81), 65455, "a negative pitch wraps like Crystal's")
eq(Audio.cryPitch(238), 238, "a positive one stays")
local sfxDefs, cryDefs, silent = Audio.effectDefs({
  sfx = { Sfx_3RdPlace = { bank = 2, address = 0x4000 }, Sfx_Other = { bank = 2, address = 0x4003 } },
  cryHeaders = { Cry_A = { bank = 2, address = 0x4003 } },
}, { cries = { PIKACHU = { cry = "Cry_A", pitch = -81, length = 129 }, MEW = { cry = "Cry_Gone" } } })
eq(sfxDefs.Sfx_Other.generation, 2, "an effect is a Gen 2 header (the priority gate)")
check(sfxDefs.Sfx_3RdPlace.fanfare, "the third-place jingle ducks the music")
eq(sfxDefs.Sfx_3rdPlace.address, 0x4000, "and also answers to Crystal's label")
check(sfxDefs.Sfx_3rdPlace.fanfare == nil, "where the engine already ducks it by name")
eq(cryDefs.PIKACHU.header.address .. "/" .. cryDefs.PIKACHU.pitch .. "/" .. cryDefs.PIKACHU.length,
  "16387/65455/129", "a cry: header, pitch, length")
eq(cryDefs.PIKACHU.header.generation, 2, "a Gen 2 header")
eq(table.concat(silent, ","), "MEW", "a species whose header failed is silent")

-- Audio.convert on a stand-in cache: one song, the drums, the waves.
local programs = {}
local function at(b, a, ...) for i, v in ipairs({ ... }) do programs[b * 0x10000 + a + i - 1] = v end end
-- bank 1: a song header at $4000 (two channels) and its streams; the drums
-- and the waves
at(1, 0x4000, 0x40, 0x10, 0x40, 0x03, 0x20, 0x40)
at(1, 0x4010, 0xD8, 0x10, 0xFF)
at(1, 0x4020, 0xE5, 0x00, 0x11, 0xFF)
for k = 0, 6 do at(1, 0x5000 + k, 0x10 - k + 7) end -- kits at $5010 + 7... all point near
for p = 0, 15 do at(1, 0x5017 + p, 0x40 - p) end
at(1, 0x5057, 0x20, 0x11, 0x22, 0xFF)
local bytes = {}
for a = 0x4000, 0x7FFF do bytes[#bytes + 1] = string.char(programs[0x10000 + a] or 0) end
for a = 0x4000, 0x7FFF do bytes[#bytes + 1] = string.char(ebRead(a)) end
local rawPrograms = table.concat(bytes)
local written = {}
local stand = {
  data = function(_, name)
    assert(name == "audio")
    return { bankOrder = { 1, 2 }, musicOrder = { "Music_Nothing", "Music_Test" },
      songs = { Music_Nothing = { bank = 1, address = 0x4000 }, Music_Test = { bank = 1, address = 0x4000 } },
      drumkits = { bank = 1, address = 0x5000 }, waveBanks = { ["1"] = { bank = 1, address = 0x6000 } },
      sfx = { Sfx_A = { bank = 2, address = 0x4000 } }, cryHeaders = { Cry_B = { bank = 2, address = 0x4003 } } }
  end,
  read = function(_, path)
    assert(path == "assets/generated/audio/programs.bin")
    return rawPrograms
  end,
  write = function(_, path, value) written[path] = value end,
}
local converted = Audio.convert(stand, function(t) return t end)
eq(converted.songs, 1, "one song (Music_Nothing is not translated)")
eq(converted.failed, 0, "none failed")
local index = written["data/generated/cart_audio.lua"]
eq(index.order[1], "Music_Test", "the song is indexed")
eq(#index.waves, 13, "with Polished's 13 waves")
eq(table.concat(index.bankOrder, ","), "128,2", "the drum bank, then the sound banks; none of Crystal's")
eq(#written[Audio.PROGRAMS], 2 * 0x4000, "the programs file is those two banks")
eq(converted.sfx .. "/" .. converted.cries, "1/1", "one effect, one cry header")
eq(index.sfx.Sfx_A.bank .. "/" .. index.sfx.Sfx_A.address, "2/16384", "the effect's header")
eq(index.cryHeaders.Cry_B.address, 0x4003, "the cry's")
local drum = written[Audio.PROGRAMS]:sub(1, 0x4000)
eq(drum:byte(Audio.WAVE_ADDRESS - 0x4000 + 1), programs[0x16000] or 0, "the wave rows sit in the drum bank")
eq(#drum, 0x4000, "which is one bank")
eq(hex(written[Audio.SONGS]), "DB 00 10 FF E3 00 11 FF", "the translated streams")
local defs = Audio.songDefs(index, written[Audio.SONGS])
eq(hex(defs.Music_Test.chip.blob), "DB 00 10 FF E3 00 11 FF", "a def's blob is its slice")
eq(defs.Music_Test.chip.channels[2].number, 4, "channel 4")
eq(defs.Music_Test.chip.channels[2].address, 0x4004, "at its translated address")
check(defs.Music_Test.chip.waves == index.waves, "the waves are shared")

S.finish()
