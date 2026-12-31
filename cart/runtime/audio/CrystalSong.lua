-- Assembles a song written in a small text notation into the Crystal
-- (Gen 2) music command set that the engine's ChipSynth reads on a Gen 2
-- game (Channel:nextEventGen2), and returns a music registry def:
-- { chip = { blob, channels } }.  The blob is mounted as bank 0 at $4000;
-- waves and drum kits come from the ROM, so the song uses Crystal's own
-- instruments; Polished's waves and drum kits are the same ones, byte for
-- byte.  (The engine's ChipAsm writes Red's command set, which a Gen 2 game
-- does not read.)
--
-- Tokens, separated by spaces (one channel per string):
--   o3            octave (pokecrystal's `octave 3`); > and < step it
--   e4 f#2 bb1    note + length in note_type units (1-16)
--   r4            rest (any length; split into 16s)
--   x4:2          drum instrument 4, length 2 (noise channel)
--   nt:12:B2      note_type 12, $B2      ds:12   drum_speed 12
--   env:B7        volume_envelope $B7    duty:3  duty_cycle 3
--   vib:8:24      vibrato 8, $24         tempo:100
--   vol:77        volume $77             pan:F0  stereo_panning $F0
--   pof:2         pitch_offset 2         noise:3 toggle_noise 3
--   [ ... ]3      play the block 3 times (sound_loop 3)
--   L ... J       the song's loop: J jumps back to L for ever
--   |             bar line: checks the bar is complete (16 units)
local CrystalSong = {}

local BASE = 0x4000
local PITCH = { c = 1, d = 3, e = 5, f = 6, g = 8, a = 10, b = 12 }

local function hex(s) return tonumber(s, 16) end

-- One channel being assembled: its bytes (a reference to an offset takes
-- two slots, the second false), the octave asked for and the one last
-- written, the open [ blocks, and the length so far in note_type units.
local Channel = {}
Channel.__index = Channel

local function newChannel(name)
  return setmetatable({
    name = name, out = {}, stack = {}, units = 0, barStart = 0,
  }, Channel)
end

function Channel:fail(tok, msg)
  error(("%s: token %q: %s"):format(self.name, tok, msg), 0)
end

function Channel:byte(...)
  for _, b in ipairs({ ... }) do self.out[#self.out + 1] = b end
end

function Channel:ref(offset)
  self.out[#self.out + 1] = { ref = offset }
  self.out[#self.out + 1] = false
end

function Channel:note(tok, letter, acc, len)
  if not self.octave then self:fail(tok, "no octave yet") end
  len = tonumber(len)
  if len < 1 or len > 16 then self:fail(tok, "length 1-16") end
  local pitch = PITCH[letter] + (acc == "#" and 1 or acc == "b" and -1 or 0)
  if pitch < 1 or pitch > 12 then self:fail(tok, "accidental leaves the octave") end
  if self.octave ~= self.emitted then
    self:byte(0xD8 - self.octave)
    self.emitted = self.octave
  end
  self:byte(pitch * 16 + len - 1)
  self.units = self.units + len
end

function Channel:rest(len)
  len = tonumber(len)
  self.units = self.units + len
  while len > 0 do
    local step = math.min(16, len)
    self:byte(step - 1)
    len = len - step
  end
end

function Channel:drum(tok, inst, len)
  inst, len = tonumber(inst), tonumber(len)
  if inst < 1 or inst > 12 or len < 1 or len > 16 then self:fail(tok, "drum 1-12, length 1-16") end
  self:byte(inst * 16 + len - 1)
  self.units = self.units + len
end

function Channel:open()
  self.stack[#self.stack + 1] = { at = #self.out, units = self.units }
  self.emitted = nil
end

function Channel:close(tok, count)
  local block = table.remove(self.stack) or self:fail(tok, "no [")
  count = tonumber(count)
  self:byte(0xFD, count)
  self:ref(block.at)
  self.units = self.units + (self.units - block.units) * (count - 1)
end

function Channel:loopStart()
  self.loopLabel, self.intro, self.emitted = #self.out, self.units, nil
end

function Channel:loopEnd(tok)
  if not self.loopLabel then self:fail(tok, "no L") end
  self:byte(0xFD, 0)
  self:ref(self.loopLabel)
  self.loop = self.units - self.intro
end

function Channel:bar(tok)
  if (self.units - self.barStart) % 16 ~= 0 then
    self:fail(tok, ("bar ends at %d units (bar of %d)"):format(self.units, self.units - self.barStart))
  end
  self.barStart = self.units
end

local function word(v) return math.floor(v / 256), v % 256 end

-- { pattern, handler(channel, tok, captures...) }, tried in order
local TOKENS = {
  { "^([a-g])([#b]?)(%d+)$", function(c, tok, l, a, n) c:note(tok, l, a, n) end },
  { "^r(%d+)$", function(c, _, n) c:rest(n) end },
  { "^x(%d+):(%d+)$", function(c, tok, i, n) c:drum(tok, i, n) end },
  { "^o(%d)$", function(c, _, o) c.octave = tonumber(o) end },
  { "^>$", function(c) c.octave = c.octave + 1 end },
  { "^<$", function(c) c.octave = c.octave - 1 end },
  { "^nt:(%d+):(%x%x)$", function(c, _, l, v) c:byte(0xD8, tonumber(l), hex(v)) end },
  { "^ds:(%d+)$", function(c, _, l) c:byte(0xD8, tonumber(l)) end },
  { "^env:(%x%x)$", function(c, _, v) c:byte(0xDC, hex(v)) end },
  { "^duty:(%d)$", function(c, _, d) c:byte(0xDB, tonumber(d)) end },
  { "^vib:(%d+):(%x%x)$", function(c, _, d, v) c:byte(0xE1, tonumber(d), hex(v)) end },
  { "^tempo:(%d+)$", function(c, _, t) c:byte(0xDA, word(tonumber(t))) end },
  { "^vol:(%x%x)$", function(c, _, v) c:byte(0xE5, hex(v)) end },
  { "^pan:(%x%x)$", function(c, _, v) c:byte(0xEF, hex(v)) end },
  { "^pof:(%d+)$", function(c, _, v) c:byte(0xE6, word(tonumber(v))) end },
  { "^noise:(%d)$", function(c, _, k) c:byte(0xE3, tonumber(k)) end },
  { "^%[$", function(c) c:open() end },
  { "^%](%d+)$", function(c, tok, n) c:close(tok, n) end },
  { "^L$", function(c) c:loopStart() end },
  { "^J$", function(c, tok) c:loopEnd(tok) end },
  { "^|$", function(c, tok) c:bar(tok) end },
}

local function assembleChannel(text, name)
  local c = newChannel(name)
  for tok in text:gmatch("%S+") do
    local done = false
    for _, t in ipairs(TOKENS) do
      local caps = { tok:match(t[1]) }
      if caps[1] ~= nil then
        t[2](c, tok, unpack(caps))
        done = true
        break
      end
    end
    if not done then c:fail(tok, "unknown token") end
  end
  if #c.stack > 0 then error(name .. ": unclosed [", 0) end
  if not c.loopLabel then c:byte(0xFF) end
  return { out = c.out, intro = c.intro or c.units, loop = c.loop or 0 }
end

-- channels: { [1] = text, [2] = text, [3] = text, [4] = text } (any subset)
function CrystalSong.build(channels)
  local built, size = {}, 0
  for number = 1, 4 do
    if channels[number] then
      local ch = assembleChannel(channels[number], "channel " .. number)
      ch.number, ch.base = number, size
      size = size + #ch.out
      built[#built + 1] = ch
    end
  end
  local intro, loop = built[1].intro, built[1].loop
  for _, ch in ipairs(built) do
    if ch.intro ~= intro or ch.loop ~= loop then
      error(("channel %d: intro %d loop %d, channel %d has intro %d loop %d")
        :format(ch.number, ch.intro, ch.loop, built[1].number, intro, loop), 0)
    end
  end
  local bytes, layout = {}, {}
  for _, ch in ipairs(built) do
    layout[#layout + 1] = { number = ch.number, address = BASE + ch.base }
    for i = 1, #ch.out do
      local b = ch.out[i]
      if type(b) == "table" then
        local address = BASE + ch.base + b.ref
        bytes[#bytes + 1] = string.char(address % 256, math.floor(address / 256))
      elseif b then
        bytes[#bytes + 1] = string.char(b)
      end
    end
  end
  return { chip = { blob = table.concat(bytes), channels = layout } },
    { intro = intro, loop = loop }
end

-- ------- note helpers for song files
-- Pitches as scientific names ("E5", "F#4", "Bb3"); line() turns
-- "E5:3 R:1 ..." into the tokens above.  Pulse `octave n` plays C(n+1);
-- the wave channel plays an octave lower, so it takes `octave n` for C(n).
local NAMES = { "c", "c#", "d", "d#", "e", "f", "f#", "g", "g#", "a", "a#", "b" }
local INDEX = { C = 0, D = 2, E = 4, F = 5, G = 7, A = 9, B = 11 }

function CrystalSong.midi(name)
  local letter, acc, oct = name:match("^([A-G])([#b]?)(%d)$")
  assert(letter, "bad pitch " .. tostring(name))
  return INDEX[letter] + (acc == "#" and 1 or acc == "b" and -1 or 0) + 12 * (tonumber(oct) + 1)
end

-- the pitch name n semitones from p
function CrystalSong.up(p, n)
  local m = CrystalSong.midi(p) + n
  return NAMES[m % 12 + 1]:upper() .. (math.floor(m / 12) - 1)
end

function CrystalSong.line(text, wave)
  local out = {}
  for tok in text:gmatch("%S+") do
    local pitch, len = tok:match("^([A-G][#b]?%d):(%d+)$")
    if pitch then
      local m = CrystalSong.midi(pitch)
      local oct = math.floor(m / 12) - 1
      out[#out + 1] = ("o%d %s%s"):format(wave and oct or oct - 1, NAMES[m % 12 + 1], len)
    elseif tok:match("^R:%d+$") then
      out[#out + 1] = "r" .. tok:sub(3)
    else
      out[#out + 1] = tok
    end
  end
  return table.concat(out, " ")
end

function CrystalSong.rep(s, n) return (s .. " "):rep(n) end

return CrystalSong
