-- Laser's own songs, first written for the Gleaming Rivals mod
-- (picked by gpicart, 2026-12-14) and brought here: note for note the same,
-- in Crystal's music format (CrystalSong.lua).  Three channels (lead,
-- harmony, bass) like Crystal's battle songs: no drums.  RivalSongs.lua
-- registers them.
--   LaserSongs.battle()     until his full team: a trainer-battle drive in
--                           G minor taken to trance (octave 8th bass, a
--                           syncopated riff, 16th arpeggios)
--   LaserSongs.champion()   the same with the full team (Blackthorn on),
--                           faster and bigger
--   LaserSongs.encounter()  as he walks up: eurotrance in A minor
-- Each answers a `music` registry def, { chip = { blob, channels } }.
local here = (...):match("^(.-)[^%.]+$")
local CrystalSong = require(here .. "CrystalSong")
local line, rep, up = CrystalSong.line, CrystalSong.rep, CrystalSong.up

local LaserSongs = {}

-- every pitch in a text moved n semitones
local function transposed(text, n)
  return (text:gsub("([A-G][#b]?%d):", function(p) return up(p, n) .. ":" end))
end

local ORDER = { 1, 2, 3, 2, 4, 2, 3, 2 }
-- a bar of arpeggio per chord from `voicings`, `len` sixteenths a note
local function arpsOf(voicings, chords, len)
  len = len or 1
  local t = {}
  for _, c in ipairs(chords) do
    local bar = {}
    for i = 1, 16 / len do bar[#bar + 1] = voicings[c][ORDER[(i - 1) % 8 + 1]] .. ":" .. len end
    t[#t + 1] = table.concat(bar, " ") .. " |"
  end
  return table.concat(t, "\n") .. "\n"
end
-- the offbeat bass on `roots`
local function offOf(roots, chords)
  local t = {}
  for _, c in ipairs(chords) do t[#t + 1] = rep("R:2 " .. roots[c] .. ":2", 4) .. "|" end
  return table.concat(t, "\n") .. "\n"
end

-- ------------------------------------------------------------ battle
local A = [[
G5:3 A#5:3 D6:2 C6:2 A#5:2 A5:2 G5:2 |
G5:2 A#5:2 R:2 G5:2 D#6:4 D6:2 C6:2 |
A5:3 C6:3 F6:2 D#6:2 D6:2 C6:2 A5:2 |
F#5:6 A5:2 D6:4 C6:2 A5:2 |
G5:3 A#5:3 D6:2 G6:4 F6:2 D6:2 |
D#6:3 D6:3 C6:2 A#5:2 C6:2 D6:2 D#6:2 |
D#6:3 D6:3 C6:2 G5:4 A5:2 A#5:2 |
A5:6 F#5:2 D5:8 |
]]
local B = [[
A#5:2 G5:2 D#5:2 G5:2 A#5:2 D#6:2 D6:2 A#5:2 |
C6:2 A5:2 F5:2 A5:2 C6:2 F6:2 D#6:2 C6:2 |
D6:4 A#5:4 G5:4 A#5:2 C6:2 |
D6:12 C6:2 A#5:2 |
C6:2 D#6:2 G6:2 D#6:2 C6:2 D#6:2 G6:2 D#6:2 |
F#6:4 D6:4 A5:4 F#5:4 |
G5:2 A#5:2 D6:2 G6:2 F6:2 D6:2 A#5:2 G5:2 |
F#5:2 A5:2 D6:2 F#6:2 A6:4 F#6:4 |
]]
local INTRO = [[
R:16 |
R:16 |
G4:2 A#4:2 D5:2 G5:2 A#5:2 D6:2 G6:4 |
F#6:4 D6:4 A5:4 F#5:2 A5:2 |
]]
local CA = { "Gm", "Eb", "F", "D", "Gm", "Eb", "Cm", "D" }
local CB = { "Eb", "F", "Gm", "Gm", "Cm", "D", "Gm", "D" }
local VOICE = {
  Gm = { "G4", "D5", "G5", "A#5" }, Eb = { "G4", "D#5", "G5", "A#5" }, F = { "A4", "C5", "F5", "A5" },
  D = { "F#4", "A4", "D5", "F#5" }, Cm = { "G4", "C5", "D#5", "G5" },
}
local ROOTS = { Gm = "G2", Eb = "D#2", F = "F2", D = "D2", Cm = "C2" }
-- the root and its octave in 8ths
local function octaves(chords)
  local t = {}
  for _, c in ipairs(chords) do
    t[#t + 1] = rep(ROOTS[c] .. ":1 R:1 " .. up(ROOTS[c], 12) .. ":1 R:1", 4) .. "|"
  end
  return table.concat(t, "\n") .. "\n"
end
-- the offbeat bass jumping an octave
local function gallop(chords)
  local t = {}
  for _, c in ipairs(chords) do
    t[#t + 1] = rep("R:2 " .. ROOTS[c] .. ":1 " .. up(ROOTS[c], 12) .. ":1", 4) .. "|"
  end
  return table.concat(t, "\n") .. "\n"
end

-- Until the full team.
function LaserSongs.battle()
  local lead = line("tempo:124 vol:77 duty:2 vib:20:23 nt:12:B4\n" .. INTRO .. "L env:B2\n" .. A
    .. "env:B4\n" .. B .. "J")
  local harmony = line("duty:2 pof:1 nt:12:81\n" .. arpsOf(VOICE, { "Gm", "Eb", "F", "D" }) .. "L env:81\n"
    .. arpsOf(VOICE, CA) .. "env:91\n" .. arpsOf(VOICE, CB) .. "J")
  local bass = line("nt:12:19\nR:16 |\nR:16 |\n" .. octaves({ "F", "D" }) .. "L\n" .. octaves(CA)
    .. offOf(ROOTS, CB) .. "J", true)
  return (CrystalSong.build({ lead, harmony, bass }))
end

-- With the full team: faster, the intro riff over its chords, louder; the
-- A part's return doubled an octave below over a galloping bass.
function LaserSongs.champion()
  local lead = line("tempo:112 vol:77 duty:2 vib:20:33 nt:12:C4\n" .. INTRO .. "L env:C2\n" .. A
    .. "duty:1 env:C4\n" .. B .. "duty:2 env:D3\n" .. A .. "J")
  local harmony = line("duty:2 pof:1 nt:12:91\n" .. arpsOf(VOICE, { "Gm", "Eb", "F", "D" }) .. "L env:91\n"
    .. arpsOf(VOICE, CA) .. "env:A1\n" .. arpsOf(VOICE, CB) .. "duty:1 env:B3\n" .. transposed(A, -12) .. "duty:2 J")
  local bass = line("nt:12:19\n" .. octaves({ "Gm", "Eb", "F", "D" }) .. "L\n" .. octaves(CA)
    .. offOf(ROOTS, CB) .. gallop(CA) .. "J", true)
  return (CrystalSong.build({ lead, harmony, bass }))
end

-- ------------------------------------------------------------ walk-up
local AM = {
  Am = { "A4", "E5", "A5", "C6" }, F = { "F4", "C5", "F5", "A5" }, G = { "G4", "D5", "G5", "B5" },
  Dm = { "A4", "D5", "F5", "A5" }, E = { "G#4", "B4", "E5", "G#5" },
}
local AM_ROOTS = { Am = "A2", F = "F2", G = "G2", Dm = "D3", E = "E2" }
-- As he walks up: the 3-3-2 hit and a long note, then a sparse phrase over
-- 8th arps and the offbeat bass.
function LaserSongs.encounter()
  local lead = line([[
  tempo:138 vol:77 duty:2 vib:24:22 nt:12:B2
  E5:3 E5:3 E5:2 env:B6 A5:8 |
  R:16 |
  L env:B3
  R:4 E5:2 A5:2 R:2 C6:2 B5:2 A5:2 |
  C6:4 R:4 A5:2 R:2 F5:4 |
  R:4 E5:2 A5:2 R:2 E6:2 D6:2 C6:2 |
  B5:6 G5:2 D5:4 R:4 |
  R:4 E5:2 A5:2 R:2 C6:2 B5:2 A5:2 |
  C6:4 R:4 F5:2 A5:2 C6:4 |
  D6:4 R:2 C6:2 A5:4 F5:4 |
  G#5:4 B5:4 E5:4 R:4 |
  J
  ]])
  local chords = { "Am", "F", "Am", "G", "Am", "F", "Dm", "E" }
  local harmony = line("duty:2 pof:1 nt:12:71\n" .. arpsOf(AM, { "Am" }) .. arpsOf(AM, { "E" })
    .. "L env:82\n" .. arpsOf(AM, chords, 2) .. "J")
  local bass = line("nt:12:19\nA2:8 R:8 |\n" .. offOf(AM_ROOTS, { "E" }) .. "L\n" .. offOf(AM_ROOTS, chords)
    .. "J", true)
  return (CrystalSong.build({ lead, harmony, bass }))
end

return LaserSongs
