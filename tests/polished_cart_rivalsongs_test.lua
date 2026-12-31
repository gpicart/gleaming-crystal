-- Cap's and Laser's own songs: the assembler (cart/runtime/audio/
-- CrystalSong.lua), the six songs (CapSongs.lua, LaserSongs.lua) and their
-- registration (RivalSongs.lua).  ROM-free.
--   luajit tests/polished_cart_rivalsongs_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart rival songs")
local check, eq = S.check, S.eq

local CrystalSong = require("cart.runtime.audio.CrystalSong")
local RivalSongs = require("cart.runtime.audio.RivalSongs")

local function hex(s)
  return (s:gsub(".", function(c) return ("%02X "):format(c:byte()) end):gsub(" $", ""))
end

-- A blob's Adler-32, to hold the songs to the ones gpicart picked.
local function adler(s)
  local a, b = 1, 0
  for i = 1, #s do
    a = (a + s:byte(i)) % 65521
    b = (b + a) % 65521
  end
  return ("%04X%04X"):format(b, a)
end

-- ------------------------------------------------------------ the assembler
do
  local def = CrystalSong.build({ "tempo:100 duty:2 nt:12:B2 o3 e4 c#2 r18 x3:1" })
  eq(hex(def.chip.blob), "DA 00 64 DB 02 D8 0C B2 D5 53 21 0F 01 30 FF", "commands, notes, rests, a drum, the end")
  eq(def.chip.channels[1].address, 0x4000, "channel 1 at the blob's start")
end
do
  local def, length = CrystalSong.build({ "o4 c1 L [ d1 ]3 e1 J", "o2 r1 L r4 J" })
  eq(hex(def.chip.blob:sub(1, 13)), "D4 10 D4 30 FD 03 02 40 50 FD 00 02 40", "a counted loop and the endless one")
  eq(def.chip.channels[2].address, 0x4000 + 13, "channel 2 after channel 1")
  eq(length.intro .. "/" .. length.loop, "1/4", "the loop's length counts the repeats")
end
check(not pcall(CrystalSong.build, { "o4 c4 L d4 J", "o4 c4 L d2 J" }), "channels that drift apart are refused")
check(not pcall(CrystalSong.build, { "o4 c4 |" }), "an incomplete bar is refused")
check(not pcall(CrystalSong.build, { "o4 h4" }), "an unknown token is refused")
eq(CrystalSong.line("E5:3 R:2 Bb3:1"), "o4 e3 r2 o2 a#1", "pulse octaves")
eq(CrystalSong.line("E2:2", true), "o2 e2", "the wave channel's")

-- ------------------------------------------------------------ the songs
local WANT = {
  Music_GleamingCapEncounter = { 4, "63948C74" },
  Music_GleamingCapBattle = { 4, "A87BEBF7" },
  Music_GleamingCapChampion = { 4, "A417B7B8" },
  Music_GleamingLaserEncounter = { 3, "85C6919F" },
  Music_GleamingLaserBattle = { 3, "2AD099E9" },
  Music_GleamingLaserChampion = { 3, "4BE7333B" },
}
local waves = { {} }
local defs = RivalSongs.defs(waves)
local count = 0
for label, def in pairs(defs) do
  count = count + 1
  local want = WANT[label] or {}
  eq(#def.chip.channels, want[1], label .. ": its channels")
  eq(adler(def.chip.blob), want[2], label .. ": the song gpicart picked, byte for byte")
  check(def.chip.waves == waves, label .. ": Polished's waves")
end
eq(count, 6, "three songs each")

-- ------------------------------------------------------------ their places
do
  local polished = { "Music_Nothing", "Music_TitleScreen" }
  local order = RivalSongs.order(polished)
  eq(#polished, 2, "Polished's own list is left alone")
  eq(#order, 8, "the six go after Polished's")
  eq(order[2], "Music_TitleScreen", "whose ids do not move")
  for i = 3, 8 do check(defs[order[i]] ~= nil, "a registered song at id " .. i - 1) end
end

S.finish()
