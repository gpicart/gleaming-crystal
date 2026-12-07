-- The house's music, the model (docs/dev/record-player-plan.md, PR 1;
-- cart/runtime/HouseMusic.lua).
--   luajit tests/polished_cart_housemusic_test.lua
-- With POKEPORT_POLISHED_CACHE (a v34 cache): the ROM's 193 titles.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart house music")
local check, eq = S.check, S.eq

local HouseMusic = require("cart.runtime.HouseMusic")
local House = require("cart.runtime.House")

-- The titles: the music player's two lines of 20 made one.
eq(HouseMusic.clean("Opening"), "Opening", "a short title")
eq(HouseMusic.clean("Bug-Catching ContestRanking"), "Bug-Catching Contest Ranking", "a full first line")
eq(HouseMusic.clean("Prof.Oak's Pokémon   Talk"), "Prof.Oak's Pokémon Talk", "padding, the accented e is one character")
eq(HouseMusic.clean("Radio Tower Occu-   pied!"), "Radio Tower Occupied!", "a broken word joined")
eq(HouseMusic.clean("Vs.World Champion-  ship Finals"), "Vs.World Championship Finals", "another")
eq(HouseMusic.clean("Bug-Catching"), "Bug-Catching", "a hyphen inside a line stays")
check(HouseMusic.clean(nil) == nil, "no title")

-- The list.
local order = { "Music_Nothing", "Music_A", "Music_B", "Music_C" }
local titles = { Music_A = "Alpha", Music_B = "Beta", Music_C = "" }
local list = HouseMusic.list(titles, order)
eq(#list, 3, "Normal, then the two titled songs")
eq(list[1].title, HouseMusic.NORMAL, "Normal first")
check(list[1].label == nil, "Normal has no label")
eq(list[2].label, "Music_A", "the ROM's order")
eq(#HouseMusic.list(titles, order, { Music_B = {} }), 2, "a song not registered is left out")

-- The choice, kept in the save.
local save = { gleamingHouse = { owned = true, plots = {} } }
check(HouseMusic.song(save) == nil, "nothing chosen: Normal")
check(HouseMusic.choose(save, "Music_A"), "chosen")
eq(HouseMusic.song(save), "Music_A", "kept")
check(not HouseMusic.choose({}, "Music_A"), "no house, no choice")

-- The maps' songs: the house's own until the record player plays (PR 2).
local audio = { songs = { Music_A = {}, Music_CherrygroveCity = {} }, mapSongs = {
  [House.ROOM] = "Music_CherrygroveCity", [House.BASEMENT] = "Music_CherrygroveCity",
  [House.DAYCARE] = "Music_CherrygroveCity" } }
eq(HouseMusic.apply(audio, save), "Music_CherrygroveCity", "no record player: Normal")
local playing = HouseMusic.playing
HouseMusic.playing = function() return true end
eq(HouseMusic.apply(audio, save), "Music_A", "the record player plays the choice")
for _, id in ipairs({ House.ROOM, House.BASEMENT, House.DAYCARE }) do
  eq(audio.mapSongs[id], "Music_A", id .. " plays it")
end
HouseMusic.choose(save, "Music_Gone")
eq(HouseMusic.apply(audio, save), "Music_CherrygroveCity", "a song not there: Normal")
HouseMusic.choose(save, nil)
eq(HouseMusic.apply(audio, save), "Music_CherrygroveCity", "Normal chosen: the house's own")
HouseMusic.playing = playing
HouseMusic.normal = nil

-- With a cache: the ROM's titles.
local root = os.getenv("POKEPORT_POLISHED_CACHE")
local okA, a = pcall(dofile, (root or "") .. "/data/generated/audio.lua")
if root and okA and type(a) == "table" and a.songTitles then
  local full = HouseMusic.list(a.songTitles, a.musicOrder)
  eq(#full, 194, "Normal and the 193 songs")
  for _, row in ipairs(full) do
    check(row.title ~= "" and not row.title:find("  ", 1, true), "a clean title: " .. row.title)
    if row.label then check(a.songs[row.label] ~= nil, row.label .. " is a song") end
  end
  eq(a.songTitles.Music_CherrygroveCity, "Cherrygrove City", "Cherrygrove's title")
else
  print("(no v34 cache: the ROM's titles skipped)")
end

S.finish()
