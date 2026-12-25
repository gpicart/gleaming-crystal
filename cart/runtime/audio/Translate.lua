-- Translates Polished Crystal's sound programs into Crystal's dialect, so the
-- engine's synthesizer (src/core/ChipSynth.lua, which decodes Crystal's
-- numbering) plays Polished's own songs unchanged.
--
-- Polished's audio engine (polishedcrystal v3.3.0, audio/engine.asm and
-- macros/scripts/audio.asm) reads the same kind of command stream as
-- pokecrystal's: notes and octaves ($00-$D7) are identical, and so are
-- $FA-$FC, $FE and $FF.  The commands from $D8 to $F9 sit at other numbers,
-- and some change size (docs/dev/phase3-plan.md, "The translation"; 3.3.0
-- shortened tempo, pitch_offset and sound_loop):
--
--   Polished                 Crystal              bytes
--   $D8-$DB duty_cycle n     $DB n                 1 -> 2
--   $DC note_type            $D8                   same (1 operand on noise)
--   $DD transpose            $D9                   same
--   $DE tempo (db + 50)      $DA (bigdw)           2 -> 3
--   $DF volume_envelope      $DC                   same
--   $E0 pitch_sweep          $DD                   same
--   $E1 duty_cycle_pattern   $DE                   same
--   $E2 toggle_sfx           $DF                   same
--   $E3 pitch_slide          $E0                   same
--   $E4 vibrato              $E1                   same
--   $E5 toggle_noise         $E3                   same (no operand when on)
--   $E6 volume               $E5                   same
--   $E7 pitch_offset (db,    $E6 (bigdw)           2 -> 3
--       or bigdw | $8000)                          same, the flag bit off
--   $E8 tempo_relative       $E9                   same
--   $E9 restart_channel      $FC to the header's address (see below)
--   $EA new_song             $EB                   same
--   $EB/$EC sfx priority     $EC/$ED               same
--   $ED/$EE/$EF pan L/R/C    $EF $F0/$0F/$FF        1 -> 2
--   $F0-$F8 (DoNothing)      dropped                1 -> 0
--   $F9 noisesampleset kit   $E3 $E3 kit (noise on) 2 -> 3
--                            $E3 kit $E3 (noise off)
--   $FD sound_loop n, back   $FD n, address        3 -> 4
--
-- Because sizes change, every pointer (jump, loop, call, jump_if) is
-- relocated: the stream is walked from each channel's entry point the way
-- the engine would run it, every reachable command is decoded, and the
-- reachable code is laid out again in address order with unreachable gaps
-- dropped.  One program becomes one self-contained blob based at $4000,
-- the shape the `music` registry takes as `chip.blob` (the engine mounts it
-- as bank 0).
--
-- The walk carries the state that changes how bytes decode:
--   * whether noise sampling is on (Polished's and Crystal's toggle_noise
--     both turn it off WITHOUT reading the kit byte when it is on, and
--     noisesampleset needs a different spelling in each state);
--   * whether the channel parses raw sfx rows (toggle_sfx, or a sound
--     effect channel), which makes a "note" 3 or 4 bytes long;
--   * whether the channel is inside a subroutine, where $FF returns, and
--     whether a nested call has overwritten the return address.
-- An address reached with two states that decode it differently is an
-- error, and so is any byte the table does not know: a program that does not
-- translate cleanly is reported, never translated wrong.
--
-- restart_channel points at a channel header and reloads the channel from
-- it.  ChipSynth reads its operand as a stream address instead, so the
-- translation jumps to the header's own stream; the channel's state is not
-- reset (ChipSynth would not reset it either).  Polished's songs do not use
-- it; it is here so that a song that does still plays.
--
-- No LOVE here: tests/polished_cart_audio_test.lua runs it under plain LuaJIT.
local Translate = {}

local BASE = 0x4000

local function lo(word) return word % 256 end
local function hi(word) return math.floor(word / 256) % 256 end

-- ------------------------------------------------------------------ decoding

-- `read(address)` returns the byte at a bank address of the program's bank.
-- `st` is the walk state: { noiseChannel, noise, rows, ret, lost }.
-- Returns one decoded command:
--   { len = input bytes, out = output bytes (array),
--     ptr = output offset of a relocated pointer, target = its input address,
--     nexts = { { address, state } ... }, op = short name }
-- or nil and a reason.
local function copyState(st, changes)
  local out = { noiseChannel = st.noiseChannel, noise = st.noise, rows = st.rows, ret = st.ret,
    lost = st.lost }
  for k, v in pairs(changes or {}) do out[k] = v end
  return out
end

-- TEMPO_OFFSET (constants/audio_constants.asm): Music_Tempo adds it to its
-- one byte.
local TEMPO_OFFSET = 50

-- Music_PitchOffset's operand: one byte up to $7F, or two with the high one
-- first and its top bit set.  Returns the offset and the operand's size.
local function pitchOffset(read, address)
  local first = read(address)
  if first < 0x80 then return first, 1 end
  return (first - 0x80) * 256 + read(address + 1), 2
end

-- Music_LoopChannel's distance byte, counted back from the byte after it.
local function loopTarget(read, address)
  return address + 1 - read(address)
end

local function decode(read, address, st)
  local cmd = read(address)
  local function word(at) return read(at) + read(at + 1) * 256 end
  local function fall(len, out, op, changes)
    return { len = len, out = out, op = op,
      nexts = { { address + len, changes and copyState(st, changes) or st } } }
  end

  if cmd < 0xD0 then
    if st.rows then
      -- ParseSFXOrCry: length, envelope, then the frequency (one byte on
      -- the noise channel, two elsewhere).
      if st.noiseChannel then
        return fall(3, { cmd, read(address + 1), read(address + 2) }, "row")
      end
      return fall(4, { cmd, read(address + 1), read(address + 2), read(address + 3) }, "row")
    end
    return fall(1, { cmd }, "note")
  elseif cmd <= 0xD7 then
    return fall(1, { cmd }, "octave")
  elseif cmd <= 0xDB then
    return fall(1, { 0xDB, cmd - 0xD8 }, "duty_cycle")
  elseif cmd == 0xDC then
    if st.noiseChannel then return fall(2, { 0xD8, read(address + 1) }, "note_type") end
    return fall(3, { 0xD8, read(address + 1), read(address + 2) }, "note_type")
  elseif cmd == 0xDD then
    return fall(2, { 0xD9, read(address + 1) }, "transpose")
  elseif cmd == 0xDE then
    local tempo = read(address + 1) + TEMPO_OFFSET
    return fall(2, { 0xDA, hi(tempo), lo(tempo) }, "tempo")
  elseif cmd == 0xDF then
    return fall(2, { 0xDC, read(address + 1) }, "volume_envelope")
  elseif cmd == 0xE0 then
    return fall(2, { 0xDD, read(address + 1) }, "pitch_sweep")
  elseif cmd == 0xE1 then
    return fall(2, { 0xDE, read(address + 1) }, "duty_cycle_pattern")
  elseif cmd == 0xE2 then
    return fall(1, { 0xDF }, "toggle_sfx", { rows = not st.rows })
  elseif cmd == 0xE3 then
    return fall(3, { 0xE0, read(address + 1), read(address + 2) }, "pitch_slide")
  elseif cmd == 0xE4 then
    return fall(3, { 0xE1, read(address + 1), read(address + 2) }, "vibrato")
  elseif cmd == 0xE5 then
    if st.noise then return fall(1, { 0xE3 }, "toggle_noise_off", { noise = false }) end
    return fall(2, { 0xE3, read(address + 1) }, "toggle_noise", { noise = true })
  elseif cmd == 0xE6 then
    return fall(2, { 0xE5, read(address + 1) }, "volume")
  elseif cmd == 0xE7 then
    local offset, size = pitchOffset(read, address + 1)
    return fall(1 + size, { 0xE6, hi(offset), lo(offset) }, "pitch_offset")
  elseif cmd == 0xE8 then
    return fall(2, { 0xE9, read(address + 1) }, "tempo_relative")
  elseif cmd == 0xE9 then
    local header = word(address + 1)
    local target = word(header + 1)
    return { len = 3, out = { 0xFC, 0, 0 }, ptr = 2, target = target, op = "restart_channel",
      nexts = { { target, copyState(st, { ret = false }) } } }
  elseif cmd == 0xEA then
    return fall(3, { 0xEB, read(address + 1), read(address + 2) }, "new_song")
  elseif cmd == 0xEB then
    return fall(1, { 0xEC }, "sfx_priority_on")
  elseif cmd == 0xEC then
    return fall(1, { 0xED }, "sfx_priority_off")
  elseif cmd == 0xED then
    return fall(1, { 0xEF, 0xF0 }, "stereo_left")
  elseif cmd == 0xEE then
    return fall(1, { 0xEF, 0x0F }, "stereo_right")
  elseif cmd == 0xEF then
    return fall(1, { 0xEF, 0xFF }, "stereo_center")
  elseif cmd <= 0xF8 then
    return fall(1, {}, "do_nothing")
  elseif cmd == 0xF9 then
    local kit = read(address + 1)
    if st.noise then return fall(2, { 0xE3, 0xE3, kit }, "noisesampleset_on") end
    return fall(2, { 0xE3, kit, 0xE3 }, "noisesampleset_off")
  elseif cmd == 0xFA then
    return fall(2, { 0xFA, read(address + 1) }, "set_condition")
  elseif cmd == 0xFB then
    local target = word(address + 2)
    return { len = 4, out = { 0xFB, read(address + 1), 0, 0 }, ptr = 3, target = target,
      op = "sound_jump_if", nexts = { { target, st }, { address + 4, st } } }
  elseif cmd == 0xFC then
    local target = word(address + 1)
    return { len = 3, out = { 0xFC, 0, 0 }, ptr = 2, target = target, op = "sound_jump",
      nexts = { { target, st } } }
  elseif cmd == 0xFD then
    local count, target = read(address + 1), loopTarget(read, address + 2)
    local nexts = { { target, st } }
    if count ~= 0 then nexts[2] = { address + 3, st } end
    return { len = 3, out = { 0xFD, count, 0, 0 }, ptr = 3, target = target, op = "sound_loop",
      nexts = nexts }
  elseif cmd == 0xFE then
    -- Polished keeps one return address: a call inside a subroutine
    -- overwrites it, and the outer subroutine can no longer return.
    -- ChipSynth keeps a stack, so the two agree as long as the outer one
    -- never reaches its $FF (checked there, through `lost`).
    local target = word(address + 1)
    return { len = 3, out = { 0xFE, 0, 0 }, ptr = 2, target = target, op = "sound_call",
      nexts = { { target, copyState(st, { ret = address + 3, lost = st.ret and true or st.lost }) } } }
  else -- $FF
    if st.ret then
      return { len = 1, out = { 0xFF }, op = "sound_ret",
        nexts = { { st.ret, copyState(st, { ret = false }) } } }
    end
    if st.lost then
      return nil, "a subroutine that made a nested call ends here; Polished would stop the "
        .. "channel and ChipSynth would return"
    end
    return { len = 1, out = { 0xFF }, op = "end", nexts = {} }
  end
end

Translate.decode = decode

local function stateKey(st)
  return (st.noiseChannel and "N" or "t") .. (st.noise and "1" or "0") .. (st.rows and "r" or "m")
    .. tostring(st.ret or "-") .. (st.lost and "L" or "")
end

local function sameBytes(a, b, from)
  from = from or 1
  for i = 1, #b do
    if a[from + i - 1] ~= b[i] then return false end
  end
  return true
end

-- ------------------------------------------------------------------- program

-- Translates one program.
--   read(address) -> byte, over the program's bank ($4000-$7FFF)
--   entries: { { number = channel 1-8, address = stream start,
--               rows = true for a channel that starts parsing sfx rows } }
--   base: where the blob will sit (default $4000; Translate.bank puts the
--         headers first)
-- Returns { blob, channels = { { number, address } }, counts = op -> n,
-- commands = n } or nil and an error.
function Translate.program(read, entries, base)
  base = base or BASE
  local decoded = {}  -- address -> { [stateKey] = command }
  local stack = {}
  local counts, total = {}, 0
  local function push(address, st)
    stack[#stack + 1] = { address, st }
  end
  for _, entry in ipairs(entries) do
    push(entry.address, { noiseChannel = (entry.number - 1) % 4 == 3, noise = false,
      rows = entry.rows == true, ret = false })
  end
  while #stack > 0 do
    local item = table.remove(stack)
    local address, st = item[1], item[2]
    if address < BASE or address > 0x7FFF then
      return nil, ("a pointer leaves the bank: $%04X"):format(address)
    end
    local key = stateKey(st)
    local at = decoded[address]
    if not (at and at[key]) then
      local ok, cmd, why = pcall(decode, read, address, st)
      if not ok then return nil, ("$%04X: %s"):format(address, tostring(cmd)) end
      if not cmd then return nil, ("$%04X: %s"):format(address, why) end
      cmd.address = address
      at = at or {}
      decoded[address] = at
      at[key] = cmd
      counts[cmd.op] = (counts[cmd.op] or 0) + 1
      total = total + 1
      for _, n in ipairs(cmd.nexts) do push(n[1], n[2]) end
    end
  end

  -- One command per address.  Two states may decode an address the same way
  -- (most commands), or as a prefix of each other where nothing changes size
  -- (toggle_noise turning noise off reads one byte, turning it on reads two,
  -- and the kit byte is then a note in both dialects): the longer one wins
  -- and the shorter is laid out inside it.  Anything else is a conflict.
  local starts = {}
  local chosen = {}
  for address, byKey in pairs(decoded) do
    local best
    for _, cmd in pairs(byKey) do
      if not best or cmd.len > best.len then best = cmd end
    end
    for _, cmd in pairs(byKey) do
      if cmd ~= best then
        local prefix = cmd.len == #cmd.out and best.len == #best.out
          and sameBytes(best.out, cmd.out) and not cmd.ptr and not best.ptr
        if not prefix and not (cmd.len == best.len and #cmd.out == #best.out
            and sameBytes(best.out, cmd.out) and cmd.target == best.target) then
          return nil, ("$%04X decodes two ways (%s / %s)"):format(address, best.op, cmd.op)
        end
      end
    end
    chosen[address] = best
    starts[#starts + 1] = address
  end
  table.sort(starts)

  -- Layout, in address order.  A command that starts inside the previous
  -- one is only allowed where the previous one keeps its size and its bytes
  -- from there on are this command's.
  local outAt = {}
  local bytes = {}
  local pos = 0
  local cover -- the command whose input range we are inside
  for _, address in ipairs(starts) do
    local cmd = chosen[address]
    if cover and address < cover.address + cover.len then
      local offset = address - cover.address
      local fits = cover.len == #cover.out and not cover.ptr and not cmd.ptr
        and address + cmd.len <= cover.address + cover.len
        and #cmd.out == cmd.len and sameBytes(cover.out, cmd.out, offset + 1)
      if not fits then
        return nil, ("$%04X starts inside $%04X (%s) and does not fit there"):format(
          address, cover.address, cover.op)
      end
      outAt[address] = outAt[cover.address] + offset
    else
      outAt[address] = pos
      cmd.outPos = pos
      for _, b in ipairs(cmd.out) do
        pos = pos + 1
        bytes[pos] = b
      end
      cover = cmd
    end
  end
  if base + pos > 0x10000 then return nil, ("the program is too long (%d bytes)"):format(pos) end

  -- Pointers.
  for _, address in ipairs(starts) do
    local cmd = chosen[address]
    if cmd.ptr and cmd.outPos then
      local to = outAt[cmd.target]
      if not to then
        return nil, ("$%04X: %s to $%04X, which the walk never reached"):format(
          address, cmd.op, cmd.target)
      end
      local value = base + to
      bytes[cmd.outPos + cmd.ptr] = lo(value)
      bytes[cmd.outPos + cmd.ptr + 1] = hi(value)
    end
  end

  local chars = {}
  for i = 1, pos do chars[i] = string.char(bytes[i]) end
  local channels = {}
  for i, entry in ipairs(entries) do
    channels[i] = { number = entry.number, address = base + outAt[entry.address] }
  end
  return { blob = table.concat(chars), channels = channels, counts = counts, commands = total }
end

-- A song or sound header: channel count in the top two bits of the first
-- byte, then one { channel id, address } row per channel.
function Translate.header(read, address)
  local count = math.floor(read(address) / 64) + 1
  local entries = {}
  for i = 0, count - 1 do
    local at = address + i * 3
    entries[#entries + 1] = { number = read(at) % 16 + 1,
      address = read(at + 1) + read(at + 2) * 256 }
  end
  return entries
end

-- One song: its header, then the program.
function Translate.song(read, address)
  return Translate.program(read, Translate.header(read, address))
end

-- --------------------------------------------------------------------- banks

local BANK_SIZE = 0x4000

-- Every sound effect (or cry) of one bank, as a bank image the engine reads
-- by header, the way it reads Crystal's own sound banks: the headers first,
-- in the order given and in the original's shape (the channel count and id
-- byte kept, each pointer moved to the translated stream), then one program
-- for all of them, so code two effects share is laid out once.  Effects and
-- cries parse their notes as sfx rows from the start (_PlaySFX sets
-- SOUND_SFX on every channel, _PlayCry sets SOUND_CRY).
--   read: the source bank's reader; addresses: header addresses, no repeats
-- Returns { image (16 KiB), headers = { source address -> image address },
-- counts, commands, bytes } or nil and an error.
function Translate.bank(read, addresses)
  local entries, rows = {}, {}
  local headerBytes = 0
  for _, address in ipairs(addresses) do
    local header = Translate.header(read, address)
    for i, entry in ipairs(header) do
      entry.rows = true
      entries[#entries + 1] = entry
      rows[#rows + 1] = { first = read(address + (i - 1) * 3), entry = #entries }
    end
    headerBytes = headerBytes + #header * 3
  end
  local result, err = Translate.program(read, entries, BASE + headerBytes)
  if not result then return nil, err end
  local size = headerBytes + #result.blob
  if size > BANK_SIZE then
    return nil, ("the bank is too long (%d bytes)"):format(size)
  end
  local out, headers = {}, {}
  local at = BASE
  local row = 1
  for _, address in ipairs(addresses) do
    headers[address] = at
    local count = math.floor(read(address) / 64) + 1
    for _ = 1, count do
      local spec = rows[row]
      local target = result.channels[spec.entry].address
      out[#out + 1] = string.char(spec.first, lo(target), hi(target))
      at = at + 3
      row = row + 1
    end
  end
  out[#out + 1] = result.blob
  out[#out + 1] = string.rep("\0", BANK_SIZE - size)
  return { image = table.concat(out), headers = headers, counts = result.counts,
    commands = result.commands, bytes = size }
end

-- --------------------------------------------------------------------- waves

-- Polished's WaveSamples rows (16 bytes, 32 nibbles each) as the -1..1
-- samples ChipSynth's `chip.waves` takes.  Already normalized, so the
-- engine's nibble detection (normalizeWaves) cannot misread a quiet wave.
function Translate.waves(read, address, count)
  local waves = {}
  for w = 0, count - 1 do
    local values = {}
    for i = 0, 15 do
      local packed = read(address + w * 16 + i)
      values[#values + 1] = (math.floor(packed / 16) - 8) / 8
      values[#values + 1] = (packed % 16 - 8) / 8
    end
    waves[w + 1] = values
  end
  return waves
end

-- ------------------------------------------------------------------ drumkits

-- Polished's Drumkits are relative pointers, one byte each (`dr`, target =
-- the entry's own address + the byte), two levels deep: a kit table, then a
-- table of instruments per kit (GetNoiseSample).  Crystal's are words
-- (`dw`), which is what ChipSynth's drumInstrumentGen2 reads:
--   [Drumkits + kit * 2] -> kit, [kit + pitch * 2] -> instrument.
-- An instrument is a run of noise_note rows ended by $FF, the same in both.
--
-- Returns a bank image (a string of `size` bytes, default $4000) based at
-- $4000: the kit table, one 16-entry table per kit, then a verbatim copy of
-- the instrument bytes.  Pitches past a kit's own table read whatever
-- Polished would read there, so even an out-of-table drum plays the same.
Translate.DRUM_PITCHES = 16

function Translate.drumkits(read, address, kits, size)
  size = size or 0x4000
  local tableBytes = kits * 2 + kits * Translate.DRUM_PITCHES * 2
  -- Every instrument the tables reach, as input addresses.
  local targets, low, high = {}, nil, nil
  for kit = 0, kits - 1 do
    local entry = address + kit
    local kitAt = entry + read(entry)
    targets[kit] = {}
    for pitch = 0, Translate.DRUM_PITCHES - 1 do
      local at = kitAt + pitch
      local instrument = at + read(at)
      targets[kit][pitch] = instrument
      -- the instrument's rows, up to $FF (ReadNoiseSample's own loop)
      local last = instrument
      for _ = 1, 64 do
        if last > 0x7FFF or read(last) == 0xFF then break end
        last = last + 3
      end
      low = math.min(low or instrument, instrument)
      high = math.max(high or last, last)
    end
  end
  local copyFrom, copyLength = low, high - low + 1
  if tableBytes + copyLength > size then
    return nil, ("the drumkits need %d bytes"):format(tableBytes + copyLength)
  end
  local out = {}
  local function put(at, value) out[at - BASE + 1] = value end
  local kitBase = BASE + kits * 2
  for kit = 0, kits - 1 do
    local kitAt = kitBase + kit * Translate.DRUM_PITCHES * 2
    put(BASE + kit * 2, lo(kitAt))
    put(BASE + kit * 2 + 1, hi(kitAt))
    for pitch = 0, Translate.DRUM_PITCHES - 1 do
      local to = BASE + tableBytes + (targets[kit][pitch] - copyFrom)
      put(kitAt + pitch * 2, lo(to))
      put(kitAt + pitch * 2 + 1, hi(to))
    end
  end
  for i = 0, copyLength - 1 do
    local at = copyFrom + i
    put(BASE + tableBytes + i, at <= 0x7FFF and read(at) or 0xFF)
  end
  local chars = {}
  for i = 1, size do chars[i] = string.char(out[i] or 0) end
  return table.concat(chars)
end

-- ---------------------------------------------------------------------- banks

-- A reader over the extractor's programs.bin: `bankOrder` lists the banks in
-- file order, $4000 bytes each.  Returns read(bank) -> function(address).
function Translate.bankReader(raw, bankOrder)
  local offsets = {}
  for index, bank in ipairs(bankOrder) do offsets[bank] = (index - 1) * 0x4000 end
  return function(bank)
    local offset = offsets[bank]
    if not offset then error(("bank $%02X is not in the sound programs"):format(bank), 2) end
    return function(address)
      if address < BASE or address > 0x7FFF then
        error(("read outside the bank: $%02X:%04X"):format(bank, address), 2)
      end
      local value = raw:byte(offset + address - BASE + 1)
      if not value then error(("read past the file: $%02X:%04X"):format(bank, address), 2) end
      return value
    end
  end
end

return Translate
