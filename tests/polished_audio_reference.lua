-- A decoder of Polished Crystal's own sound dialect, for tests only.
--
-- It is the other half of the differential test: the engine's synthesizer
-- (ChipSynth, gen1recomp src/core/ChipSynth.lua) decodes Crystal's dialect,
-- and this decodes Polished's, written from polishedcrystal v3.3.0
-- audio/engine.asm (MusicCommands and the Music_* handlers) and
-- macros/scripts/audio.asm.  It does not use cart/runtime/audio/Translate.lua.
--
-- It plugs into ChipSynth instead of standing alone, so that the two sides
-- keep the same state model and produce events of the same shape: a channel
-- of a ChipSynth engine gets this metatable, and its nextEventGen2 reads
-- Polished's numbering and operands into the same fields ChipSynth's own
-- Crystal decoder sets.  The engine's drum lookup is swapped for Polished's
-- relative-pointer Drumkits (GetNoiseSample).  Then a song played from
-- Polished's own bytes and the same song played from the translated blob
-- must give the same events.
local Reference = {}

local bit = require("bit")

local function fadeValue(nibble)
  if bit.band(nibble, 8) ~= 0 then return -bit.band(nibble, 7) end
  return nibble
end

local WAVE_LEVEL = { [0] = 0, 1, 0.5, 0.25 }

-- Builds the channel class from a live engine's channel metatable, so the
-- helpers (tone, drumEvent, frequencyGen2, durationTicksGen2...) are
-- ChipSynth's own.
function Reference.channelClass(Channel)
  local P = setmetatable({}, { __index = Channel })
  P.__index = P
  -- ChipSynth's own slide arithmetic (a local of ChipSynth.lua, from
  -- engine.asm's Music_SlidePitchTo handling, which Polished keeps): read
  -- from its Crystal decoder's upvalues, so both sides slide alike.
  for i = 1, 200 do
    local name, value = debug.getupvalue(Channel.nextEventGen2, i)
    if not name then break end
    if name == "pitchSlide" then P.pitchSlideRegisters = value end
    if name == "FRAME_TICKS" then P.FRAME_TICKS = value end
  end
  assert(P.pitchSlideRegisters and P.FRAME_TICKS, "ChipSynth's pitchSlide was not found")

  function P:nextEventGen2()
    if self.ended then return nil end
    for _ = 1, 100000 do
      local commandAddress = self.address
      local command = self:byte()

      if command < 0xD0 and self.sfx and not self.executeMusic then
        -- ParseSFXOrCry: length, intensity, frequency (lo, hi; one byte on
        -- the noise channel)
        local ticks = self:durationTicksGen2(command)
        local packed = self:byte()
        local volume = bit.rshift(packed, 4)
        local fade = fadeValue(bit.band(packed, 0x0F))
        if self.noise then
          local parameter = bit.band(self:byte() + self.frequencyOffset, 0xFF)
          return self:noiseEvent(ticks, volume, fade, parameter)
        end
        local register = bit.band(self:word() + self.frequencyOffset, 0x7FF)
        if self.wave then
          -- On the wave channel the packed byte's low nibble picks the
          -- wave and the volume's two low bits its level, as ChipSynth's
          -- Crystal decoder reads them since v0.4.7 (phase 37, PR 1).
          self.waveInstrument = bit.band(packed, 0x0F)
          self.waveLevel = WAVE_LEVEL[bit.band(volume, 3)]
        end
        return self:tone(ticks, register, volume, fade)
      elseif command < 0xD0 then
        local note = bit.rshift(command, 4)
        local ticks = self:durationTicksGen2(bit.band(command, 0x0F))
        if note == 0 then return self:silenceEvent(ticks) end
        if self.noise and self.noiseSampling then
          -- ReadNoiseSample (bank $3a, 3.2.3): an instrument that starts
          -- with sound_ret writes nothing, so the drum before keeps
          -- ringing.  ChipSynth models it since gen1recomp v0.4.7 as a rest
          -- that keeps the drum's tail (phase 37, PR 1).
          if #self.engine:drumInstrumentGen2(self.noiseKit or 0, note) == 0 then
            local event = self:silenceEvent(ticks)
            event.dropDrumRows = true
            return event
          end
          return self:drumEvent(ticks, note)
        end
        if self.noise then return self:silenceEvent(ticks) end
        if self.pendingSlide then
          -- The slide's registers are worked out on the note that follows
          -- Music_SlidePitchTo, as ChipSynth's Crystal decoder does since
          -- gen1recomp v0.4.7 (phase 37, PR 1).
          self.pendingSlide.registers = self.pitchSlideRegisters(
            self:noteFrequencyGen2(note), self.pendingSlide.target,
            ticks / self.FRAME_TICKS, self.pendingSlide.length)
        end
        return self:tone(ticks, self:frequencyGen2(note))
      elseif command <= 0xD7 then -- Music_Octave8..1
        self.octave = bit.band(command, 7)
      elseif command <= 0xDB then -- Music_DutyCycle0..3: the duty is in the opcode
        self.duty = command - 0xD8
      elseif command == 0xDC then -- Music_NoteType (one byte on CHAN4/CHAN8)
        self.noteLength = self:byte()
        if not self.noise then self:intensity(self:byte()) end
      elseif command == 0xDD then -- Music_ForceOctave
        self.transposition = self:byte()
      elseif command == 0xDE then -- Music_Tempo: one byte, TEMPO_OFFSET (50) below
        local tempo = self:byte() + 50
        if not self.engine.tempoLocked then self.engine.tempo = tempo end
        self.durationModifier = 0
      elseif command == 0xDF then -- Music_Intensity
        self:intensity(self:byte())
      elseif command == 0xE0 then -- Music_SoundStatus (pitch sweep)
        local packed = self:byte()
        self.sweep = { pace = bit.band(bit.rshift(packed, 4), 7),
          subtract = bit.band(packed, 8) ~= 0, shift = bit.band(packed, 7) }
      elseif command == 0xE1 then -- Music_SoundDuty
        local packed = self:byte()
        self.duty = { bit.band(bit.rshift(packed, 6), 3), bit.band(bit.rshift(packed, 4), 3),
          bit.band(bit.rshift(packed, 2), 3), bit.band(packed, 3) }
      elseif command == 0xE2 then -- Music_ToggleSFX
        self.executeMusic = not self.executeMusic
      elseif command == 0xE3 then -- Music_SlidePitchTo: duration, octave|pitch
        local length, packed = self:byte(), self:byte()
        -- GetFrequency ($3a:4981) adds the transposition, not the pitch
        -- offset: the target has none (the offset rides on the slide).
        self.pendingSlide = { length = length,
          target = self:noteFrequencyGen2(bit.band(packed, 0x0F), bit.rshift(packed, 4)) }
      elseif command == 0xE4 then -- Music_Vibrato
        local delay, packed = self:byte(), self:byte()
        local depth = bit.rshift(packed, 4)
        -- Music_Vibrato sets SOUND_VIBRATO whatever the depth; a depth of 0
        -- moves no register.  ChipSynth keeps it on since v0.4.7, with its
        -- delay and counter reset (phase 37, PR 1).
        self.vibrato = { delay = delay, above = bit.rshift(depth, 1) + bit.band(depth, 1),
          below = bit.rshift(depth, 1), rate = bit.band(packed, 0x0F) }
        self.vibratoDelayCount = delay
        self.vibratoCounter = self.vibrato.rate
        self.vibratoUp = false
      elseif command == 0xE5 then -- Music_ToggleNoise: off without reading the kit
        if self.noiseSampling then
          self.noiseSampling = false
        else
          self.noiseSampling = true
          self.noiseKit = self:byte()
        end
      elseif command == 0xE6 then -- Music_Volume
        self:byte()
      elseif command == 0xE7 then -- Music_PitchOffset: bit 7 says a low byte follows
        local value = self:byte()
        if value >= 0x80 then value = (value - 0x80) * 0x100 + self:byte() end
        self.pitchOffset = value
      elseif command == 0xE8 then -- Music_TempoRelative
        local adj = self:byte()
        if adj >= 0x80 then adj = adj - 0x100 end
        self.engine.tempo = bit.band(self.engine.tempo + adj, 0xFFFF)
      elseif command == 0xE9 then -- Music_RestartChannel: a pointer to a header
        local header = self:word()
        self.address = self.engine.banks[self.bank]:byte(header + 1 - 0x4000 + 1)
          + self.engine.banks[self.bank]:byte(header + 2 - 0x4000 + 1) * 256
      elseif command == 0xEA then -- Music_NewSong
        self:word()
      elseif command == 0xEB or command == 0xEC then -- sfx priority
        -- nothing for the renderer
      elseif command >= 0xED and command <= 0xEF then -- Music_PanLeft/Right/Center
        local packed = ({ [0xED] = 0xF0, [0xEE] = 0x0F, [0xEF] = 0xFF })[command]
        self:panning(packed)
      elseif command <= 0xF8 then -- DoNothing
        -- no operand
      elseif command == 0xF9 then -- Music_ChangeNoiseSampleSet: kit only
        self.noiseKit = self:byte()
      elseif command == 0xFA then -- Music_SetCondition
        self.condition = self:byte()
      elseif command == 0xFB then -- Music_JumpIf
        local want, target = self:byte(), self:word()
        if self.condition == want then self.address = target end
      elseif command == 0xFC then -- Music_JumpChannel
        self.address = self:word()
      elseif command == 0xFD then -- Music_LoopChannel
        local count = self:byte()
        local target = self.address + 1
        target = target - self:byte() -- a distance back from the next command
        if count == 0 then
          if self.allowLoops then self.address = target else
            self.ended = true
            return nil
          end
        else
          local remaining = self.loopCounts[commandAddress]
          if remaining == nil then remaining = count end
          remaining = remaining - 1
          if remaining > 0 then
            self.loopCounts[commandAddress] = remaining
            self.address = target
          else
            self.loopCounts[commandAddress] = nil
          end
        end
      elseif command == 0xFE then -- Music_CallChannel
        self.callStack[#self.callStack + 1] = self.address + 2
        self.address = self:word()
      else -- $FF: Music_EndChannel in a subroutine, else the end
        local returnAddress = table.remove(self.callStack)
        if returnAddress then self.address = returnAddress else
          self.ended = true
          return nil
        end
      end
    end
    self.ended = true
    return nil
  end

  -- Music_Intensity, as the wave channel reads it (level and instrument)
  function P:intensity(packed)
    if self.wave then
      self.waveLevel = WAVE_LEVEL[bit.band(bit.rshift(packed, 4), 3)]
      self.waveInstrument = bit.band(packed, 0x0F)
    else
      self.volume = bit.rshift(packed, 4)
      self.fade = fadeValue(bit.band(packed, 0x0F))
    end
  end

  -- The same fields ChipSynth's $EF handler sets, with the stereo option on
  -- (the differential test runs with stereo on).
  function P:panning(packed)
    self.stereoPanning = packed
    self.forcePanning = false
    local mask = bit.lshift(1, self.hardware - 1)
    local default = bit.bor(bit.lshift(mask, 4), mask)
    self.tracks = bit.band(packed, default)
  end

  return P
end

-- Polished's GetNoiseSample: kit table and instrument table are one-byte
-- relative pointers (`dr`).  Returns the instrument's rows up to and
-- including $FF, as a string.
function Reference.drumRows(read, drumkits, kit, pitch)
  local entry = drumkits + kit
  local kitAt = entry + read(entry)
  local at = kitAt + pitch
  local instrument = at + read(at)
  local rows = {}
  local address = instrument
  for _ = 1, 64 do
    local b = read(address)
    rows[#rows + 1] = string.char(b)
    if b == 0xFF then break end
    rows[#rows + 1] = string.char(read(address + 1), read(address + 2))
    address = address + 3
  end
  return table.concat(rows)
end

return Reference
