-- Cap's own songs, first written for the Gleaming Rivals mod
-- (picked by gpicart, 2026-12-14) and brought here: note for note the same,
-- in Crystal's music format (CrystalSong.lua).  RivalSongs.lua registers
-- them.
--   CapSongs.battle()     until his full team: E minor, the hook over a
--                         driving bass, soft hats
--   CapSongs.champion()   with the full team (Route 26 on): the same hook,
--                         bigger (runs, long high notes, crashes)
--   CapSongs.encounter()  as he walks up: a sting on the hook's first
--                         notes, then a laid-back strut
-- Each answers a `music` registry def, { chip = { blob, channels } }.
local here = (...):match("^(.-)[^%.]+$")
local CrystalSong = require(here .. "CrystalSong")
local line, rep, up = CrystalSong.line, CrystalSong.rep, CrystalSong.up

local CapSongs = {}

-- The chords: the two tones the harmony goes between, and the bass's root.
local PAIRS = {
  Em = { "E4", "B4" }, C = { "E4", "C5" }, D = { "F#4", "D5" }, B = { "D#4", "B4" },
  Am = { "C4", "A4" }, B7 = { "D#4", "A4" }, G = { "D4", "B4" }, F = { "F4", "C5" },
}
local ROOT = { Em = "E2", C = "C2", D = "D2", B = "B1", Am = "A1", B7 = "B1", G = "G1", F = "F2" }

-- The parts of the two battle songs, 8 bars each; a pair is half a bar each.
local A1 = { "Em", "C", "D", "B", "Em", "C", { "Am", "B7" }, "Em" }
local A2 = { "Em", "C", "D", "B", "Em", "C", "D", "D" }
local B_BATTLE = { "Am", "Em", "Am", "B", "C", "D", "B", "B" }
local B_CHAMPION = { "C", "D", "Em", "Em", "C", "D", "B", "B" }
local C_PART = { "Em", "F", "Em", "F", "G", "F", "Em", "B" }

-- ------------------------------------------------------------ the scores

local BATTLE_LEAD = [[
tempo:100 vol:77 duty:2 vib:16:23 nt:12:B2
E4:2 R:2 E4:2 R:2 E4:1 R:1 E4:1 R:1 D4:2 D#4:2 |
E4:2 R:2 G4:2 R:2 F#4:4 B4:1 C5:1 D5:1 D#5:1 |
E5:2 R:2 E5:2 R:2 E5:1 R:1 E5:1 R:1 D5:2 D#5:2 |
E5:2 R:2 G5:2 R:2 env:B4 F#5:4 D#5:4 |
L
env:B2 E5:3 F#5:1 G5:4 F#5:2 E5:2 D5:2 B4:2 |
E5:6 D5:2 C5:4 B4:2 C5:2 |
D5:3 E5:1 F#5:4 A5:4 F#5:2 D5:2 |
env:B5 D#5:8 env:B2 B4:2 D#5:2 F#5:2 A5:2 |
G5:3 F#5:1 E5:4 B5:4 G5:2 E5:2 |
G5:4 E5:2 C5:2 G5:2 A5:2 B5:4 |
A5:4 G5:2 E5:2 D#5:4 F#5:2 A5:2 |
G5:2 F#5:2 env:B5 E5:8 env:B2 R:1 B4:1 C5:1 D5:1 |
E5:3 F#5:1 G5:4 F#5:2 E5:2 D5:2 B4:2 |
E5:6 D5:2 C5:4 B4:2 C5:2 |
D5:3 E5:1 F#5:4 A5:4 F#5:2 D5:2 |
env:B5 D#5:8 env:B2 B4:2 D#5:2 F#5:2 A5:2 |
B5:3 A5:1 G5:4 E5:4 G5:2 B5:2 |
A5:6 G5:2 E5:4 G5:4 |
A5:4 F#5:2 D5:2 F#5:4 A5:4 |
G5:2 A5:2 B5:4 A5:2 G5:2 F#5:2 D5:2 |
env:B2 A4:3 C5:1 E5:4 D5:2 C5:2 B4:2 A4:2 |
B4:3 E5:1 G5:4 F#5:2 E5:2 D5:2 B4:2 |
C5:3 E5:1 A5:4 G5:2 E5:2 C5:2 A4:2 |
env:B4 B4:4 D#5:4 F#5:4 D#5:4 |
env:B2 E5:3 G5:1 E5:4 C5:4 E5:2 G5:2 |
F#5:3 A5:1 F#5:4 D5:4 F#5:2 A5:2 |
A5:4 F#5:2 D#5:2 F#5:4 B4:4 |
D#5:2 E5:2 F#5:2 A5:2 G5:2 F#5:2 E5:2 D#5:2 |
env:B1 E5:1 E5:1 B4:1 E5:1 G5:2 E5:2 F#5:1 E5:1 D5:2 E5:4 |
F5:1 F5:1 C5:1 F5:1 A5:2 F5:2 G5:1 F5:1 E5:2 F5:4 |
E5:1 E5:1 B4:1 E5:1 G5:2 E5:2 F#5:1 E5:1 D5:2 E5:4 |
F5:1 F5:1 C5:1 F5:1 A5:2 G5:2 F5:1 E5:1 D5:2 F5:4 |
env:B3 G5:4 D5:2 G5:2 B5:4 G5:4 |
A5:4 F5:2 C5:2 F5:4 A5:4 |
G5:2 F#5:2 E5:2 D5:2 E5:2 G5:2 B5:4 |
B5:4 A5:2 F#5:2 D#5:4 B4:4 |
J
]]

local CHAMPION_LEAD = [[
tempo:100 vol:77 duty:2 vib:16:23 nt:12:B2
E5:1 B4:1 G4:1 E4:1 F#5:1 C5:1 A4:1 F#4:1 G5:1 D5:1 B4:1 G4:1 A5:1 E5:1 C5:1 A4:1 |
env:B7 B5:8 env:B2 R:4 B4:1 C5:1 D5:1 D#5:1 |
E5:2 R:2 E5:2 R:2 E5:1 R:1 E5:1 R:1 D5:2 D#5:2 |
E5:2 R:2 G5:2 R:2 env:B4 F#5:4 D#5:4 |
L
env:B2 E5:3 F#5:1 G5:4 F#5:2 E5:2 D5:2 B4:2 |
E5:6 D5:2 C5:4 B4:2 C5:2 |
D5:3 E5:1 F#5:4 A5:4 F#5:2 D5:2 |
env:B5 D#5:8 env:B2 B4:2 D#5:2 F#5:2 A5:2 |
G5:3 F#5:1 E5:4 B5:4 G5:2 E5:2 |
G5:4 E5:2 C5:2 G5:2 A5:2 B5:4 |
A5:4 G5:2 E5:2 D#5:4 F#5:2 A5:2 |
G5:2 F#5:2 env:B5 E5:8 env:B2 R:1 B4:1 C5:1 D5:1 |
E5:3 F#5:1 G5:4 F#5:2 E5:2 D5:2 B4:2 |
E5:6 D5:2 C5:4 B4:2 C5:2 |
D5:3 E5:1 F#5:4 A5:4 F#5:2 D5:2 |
env:B5 D#5:8 env:B2 B4:2 D#5:2 F#5:2 A5:2 |
B5:3 A5:1 G5:4 E5:4 G5:2 B5:2 |
C6:6 B5:2 A5:4 G5:4 |
A5:4 F#5:2 D5:2 F#5:4 A5:4 |
G5:2 A5:2 B5:4 A5:2 G5:2 F#5:2 D5:2 |
env:B7 E5:12 G5:4 |
F#5:12 A5:4 |
B5:8 A5:4 G5:4 |
F#5:4 G5:4 E5:8 |
E5:12 G5:4 |
A5:8 B5:4 C6:4 |
B5:12 A5:2 F#5:2 |
env:B3 D#5:4 F#5:2 A5:2 B5:2 A5:2 F#5:2 D#5:2 |
env:B1 E5:1 E5:1 B4:1 E5:1 G5:2 E5:2 F#5:1 E5:1 D5:2 E5:4 |
F5:1 F5:1 C5:1 F5:1 A5:2 F5:2 G5:1 F5:1 E5:2 F5:4 |
E5:1 E5:1 B4:1 E5:1 G5:2 E5:2 F#5:1 E5:1 D5:2 E5:4 |
F5:1 F5:1 C5:1 F5:1 A5:2 C6:2 B5:1 A5:1 G5:2 F5:4 |
env:B3 G5:4 D5:2 G5:2 B5:4 G5:4 |
A5:4 F5:2 C5:2 F5:4 A5:4 |
G5:2 F#5:2 E5:2 D5:2 E5:2 G5:2 B5:4 |
B5:4 A5:2 F#5:2 D#5:4 B4:4 |
J
]]

-- The C part's harmony: the lead's riff an octave below, then its answer.
local C_HARMONY = [[
env:A1
E4:1 E4:1 B3:1 E4:1 G4:2 E4:2 F#4:1 E4:1 D4:2 E4:4 |
F4:1 F4:1 C4:1 F4:1 A4:2 F4:2 G4:1 F4:1 E4:2 F4:4 |
E4:1 E4:1 B3:1 E4:1 G4:2 E4:2 F#4:1 E4:1 D4:2 E4:4 |
F4:1 F4:1 C4:1 F4:1 A4:2 C5:2 B4:1 A4:1 G4:2 F4:4 |
env:A3 B4:4 G4:2 B4:2 D5:4 B4:4 |
C5:4 A4:2 F4:2 A4:4 C5:4 |
B4:2 A4:2 G4:2 F#4:2 G4:2 B4:2 E5:4 |
D#5:4 F#4:2 A4:2 B4:4 D#4:4 |
]]

-- The last two bars of both intros: stabs under the lead's.
local INTRO_STABS = [[
B4:2 R:2 B4:2 R:2 B4:1 R:1 B4:1 R:1 B4:2 B4:2 |
B4:2 R:2 B4:2 R:2 env:94 A4:4 F#4:4 |
]]

-- The bass under each battle song's intro.
local BATTLE_BASS_INTRO = [[
E2:2 R:2 E2:2 R:2 E2:1 R:1 E2:1 R:1 D2:2 D#2:2 |
E2:2 R:2 G2:2 R:2 F#2:4 B1:4 |
E2:2 R:2 E2:2 R:2 E2:1 R:1 E2:1 R:1 D2:2 D#2:2 |
E2:2 R:2 E2:2 R:2 B1:4 B1:4 |
]]
local CHAMPION_BASS_INTRO = [[
E2:2 E3:2 F#2:2 F#3:2 G2:2 G3:2 A2:2 A3:2 |
B1:8 R:4 B2:1 C3:1 D3:1 D#3:1 |
E2:2 R:2 E2:2 R:2 E2:1 R:1 E2:1 R:1 D2:2 D#2:2 |
E2:2 R:2 E2:2 R:2 B1:4 B1:4 |
]]

local STRUT_HOOK = "R:2 E5:1 F#5:1 G5:2 R:2 F#5:1 E5:1 R:2 D5:2 B4:2 |\n"
local ENCOUNTER_LEAD = [[
tempo:132 vol:77 duty:2 vib:16:23 nt:12:B2
E5:1 F#5:1 G5:1 env:B6 B5:9 env:B2 R:4 |
R:16 |
L env:B2
]] .. STRUT_HOOK .. [[
E5:4 R:4 B4:1 R:1 D5:1 R:1 E5:2 R:2 |
R:2 C5:1 E5:1 G5:2 R:2 F#5:1 G5:1 R:2 E5:4 |
env:B4 D#5:4 env:B2 R:2 F#5:2 B4:4 R:4 |
]] .. STRUT_HOOK .. [[
G5:4 R:2 F#5:1 E5:1 D5:2 E5:2 R:4 |
R:2 C5:1 E5:1 G5:2 R:2 A5:2 G5:2 E5:2 R:2 |
F#5:2 R:2 D#5:2 R:2 B4:2 R:6 |
J
]]

-- ------------------------------------------------------------ the figures

-- One text per chord, a bar each; `half(chord, eighths)` writes a chord's
-- part of the bar.
local function bars(chords, half)
  local out = {}
  for _, c in ipairs(chords) do
    local text = type(c) == "table" and half(c[1], 4) .. half(c[2], 4) or half(c, 8)
    out[#out + 1] = text .. "|\n"
  end
  return table.concat(out)
end

-- Eighths between a chord's two tones.
local function pulses(chords)
  return bars(chords, function(c, eighths)
    return rep(("%s:2 %s:2"):format(PAIRS[c][1], PAIRS[c][2]), eighths / 2)
  end)
end

-- Eighths between the root and its octave.
local function octaves(chords)
  return bars(chords, function(c, eighths)
    return rep(("%s:2 %s:2"):format(ROOT[c], up(ROOT[c], 12)), eighths / 2)
  end)
end

-- Two sixteenths and an eighth, driving.
local function drive(chords)
  return bars(chords, function(c, eighths)
    return rep(("%s:1 %s:1 %s:2"):format(ROOT[c], ROOT[c], up(ROOT[c], 12)), eighths / 2)
  end)
end

-- Half time, with the fifth.
local function halftime(chords)
  return bars(chords, function(c)
    local r = ROOT[c]
    return ("%s:6 %s:2 %s:4 %s:4 "):format(r, r, up(r, 12), up(r, 7))
  end)
end

local function battleBass(intro, bPart)
  return line("nt:12:19\n" .. intro .. "L\n" .. octaves(A1) .. octaves(A2) .. bPart .. drive(C_PART) .. "J", true)
end

-- An 8-bar part of the drums: its first bar, six of `beat`, the fill.
local function drumPart(first, beat, fill)
  return first .. "\n" .. rep(beat, 6) .. "\n" .. fill .. "\n"
end

-- ------------------------------------------------------------ the songs

local function battleDrums()
  local beat = "x2:2 x2:2 x4:2 x2:2 x2:2 x2:2 x4:2 x2:2 |"
  local fill = "x2:2 x2:2 x4:2 x2:2 x4:1 x4:1 x4:1 x4:1 x11:2 x11:2 |"
  local driving = "x2:1 x2:1 x4:2 x2:1 x2:1 x4:2 x2:1 x2:1 x4:2 x2:1 x2:1 x4:2 |"
  return table.concat({
    "noise:3 ds:12",
    rep("x2:2", 8) .. "|",
    rep("x2:2", 6) .. "x4:1 x4:1 x4:1 x4:1 |",
    "x4:2 r2 x4:2 r2 x4:1 r1 x4:1 r1 x4:2 x4:2 |",
    "x4:2 r2 x4:2 r2 x4:1 x4:1 x4:1 x4:1 x4:2 x4:2 |",
    "L",
    rep(drumPart(beat, beat, fill), 3),
    drumPart(driving, driving, fill),
    "J",
  }, "\n")
end

function CapSongs.battle()
  local harmony = "duty:1 vib:16:12 pof:1 nt:12:92\n"
    .. "R:16 |\nR:12 F#4:1 G4:1 A4:1 B4:1 |\n" .. INTRO_STABS
    .. "L env:91\n" .. pulses(A1) .. pulses(A2) .. "env:91\n" .. pulses(B_BATTLE) .. C_HARMONY .. "J"
  local bass = battleBass(BATTLE_BASS_INTRO, octaves(B_BATTLE))
  return (CrystalSong.build({ line(BATTLE_LEAD), line(harmony), bass, battleDrums() }))
end

local function championDrums()
  local beat = "x3:2 x3:2 x4:2 x3:2 x3:2 x3:2 x4:2 x3:2 |"
  local crash = "x12:2 x3:2 x4:2 x3:2 x3:2 x3:2 x4:2 x3:2 |"
  local fill = "x3:2 x3:2 x4:2 x3:2 x4:1 x4:1 x4:1 x4:1 x11:2 x11:2 |"
  local driving = "x3:1 x3:1 x4:2 x3:1 x3:1 x4:2 x3:1 x3:1 x4:2 x3:1 x3:1 x4:2 |"
  return table.concat({
    "noise:3 ds:12",
    rep("x3:2", 8) .. "|",
    "x12:8 x4:1 x4:1 x4:1 x4:1 x4:4 |",
    "x4:2 r2 x4:2 r2 x4:1 r1 x4:1 r1 x4:2 x4:2 |",
    "x4:2 r2 x4:2 r2 x4:1 x4:1 x4:1 x4:1 x4:2 x4:2 |",
    "L",
    rep(drumPart(crash, beat, fill), 2),
    drumPart("x12:4 x3:4 x4:4 x3:4 |", "x1:4 x3:4 x4:4 x3:4 |", fill),
    drumPart("x12:2 x4:2 x3:1 x3:1 x4:2 x3:1 x3:1 x4:2 x3:1 x3:1 x4:2 |", driving, fill),
    "J",
  }, "\n")
end

function CapSongs.champion()
  local harmony = "duty:1 vib:16:12 pof:1 nt:12:92\n"
    .. "E4:1 B3:1 G3:1 E3:1 F#4:1 C4:1 A3:1 F#3:1 G4:1 D4:1 B3:1 G3:1 A4:1 E4:1 C4:1 A3:1 |\n"
    .. "env:97 D#5:8 env:92 R:4 F#4:1 G4:1 A4:1 B4:1 |\n" .. INTRO_STABS
    .. "L env:91\n" .. pulses(A1) .. pulses(A2)
    .. "env:A7 C5:16 | D5:16 | G5:16 | B4:16 | C5:16 | F#5:16 | D#5:16 | B4:16 |\n" .. C_HARMONY .. "J"
  local bass = battleBass(CHAMPION_BASS_INTRO, halftime(B_CHAMPION))
  return (CrystalSong.build({ line(CHAMPION_LEAD), line(harmony), bass, championDrums() }))
end

-- The strut's bass: a bar per chord, the last one climbing back.
local function strutBass(chords)
  local out = {}
  for i, c in ipairs(chords) do
    local r = ROOT[c]
    local fifth, octave = up(r, 7), up(r, 12)
    local last = i == #chords and "D2:2 D#2:2" or ("%s:2 %s:2"):format(fifth, octave)
    out[i] = ("%s:2 R:1 %s:1 R:2 %s:2 %s:2 R:2 %s |"):format(r, r, octave, fifth, last)
  end
  return table.concat(out, "\n")
end

-- Its harmony: two short stabs off the beat, twice a bar.
local function strutStabs(chords)
  local out = {}
  for i, c in ipairs(chords) do
    local low, high = PAIRS[c][1], PAIRS[c][2]
    out[i] = ("R:4 %s:1 %s:1 R:6 %s:1 %s:1 R:2 |"):format(low, high, low, high)
  end
  return table.concat(out, "\n")
end

function CapSongs.encounter()
  local chords = { "Em", "Em", "C", "B", "Em", "Em", "C", "B" }
  local harmony = "duty:1 vib:16:12 pof:1 nt:12:97\nR:3 D#5:9 R:4 |\nR:16 |\nL env:91\n"
    .. strutStabs(chords) .. "\nJ"
  local bass = "nt:12:19\nE2:1 F#2:1 G2:1 B2:9 R:4 |\nB1:2 R:2 B1:2 R:2 D2:2 R:2 D#2:2 R:2 |\nL\n"
    .. strutBass(chords) .. "\nJ"
  local drums = table.concat({
    "noise:3 ds:12",
    "x4:1 x4:1 x4:1 x4:9 r4 |",
    "x2:2 r2 x2:2 r2 x4:1 x4:1 x4:2 x4:2 x4:2 |",
    "L",
    rep("x2:2 r2 x4:2 r2 x2:2 x2:2 x4:2 r2 |", 7) .. "x2:2 r2 x4:2 r2 x4:1 x4:1 x4:2 x4:2 x4:2 |",
    "J",
  }, "\n")
  return (CrystalSong.build({ line(ENCOUNTER_LEAD), line(harmony), line(bass, true), drums }))
end

return CapSongs
