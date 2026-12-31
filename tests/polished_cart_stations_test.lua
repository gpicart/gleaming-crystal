-- Phase 21, PR 1: the cart's two radio stations (cart/runtime/radio/).
-- Without LOVE: the playlists, the shuffle, the music.select answers and the
-- player on a stub Music; with POKEPORT_POLISHED_CACHE set, every label
-- against the cache's songs.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Playlists = require("cart.runtime.radio.Playlists")
local Stations = require("cart.runtime.radio.Stations")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the playlists
local function utf8len(s) local _, n = s:gsub("[^\128-\191]", "") return n end
for name, list in pairs({ CHILL = Playlists.CHILL, BATTLE = Playlists.BATTLE }) do
  check(#list >= 40, name .. " has about forty songs")
  local seen = {}
  for _, row in ipairs(list) do
    check(type(row[1]) == "string" and row[1]:match("^Music_"), name .. " label " .. tostring(row[1]))
    check(not seen[row[1]], name .. " no duplicate " .. tostring(row[1]))
    seen[row[1]] = true
    check(type(row[2]) == "string" and row[2] ~= "", name .. " title for " .. tostring(row[1]))
    check(utf8len(row[2] or "") <= Playlists.TITLE_MAX, name .. " title fits: " .. tostring(row[2]))
  end
end
do
  local both = {}
  for _, row in ipairs(Playlists.CHILL) do both[row[1]] = true end
  for _, row in ipairs(Playlists.BATTLE) do check(not both[row[1]], "on one list only: " .. row[1]) end
end
eq(Playlists.title("Music_FinalPokemonBW"), "Final Pokémon", "a title by label")
eq(Playlists.of("chill"), Playlists.CHILL, "the chill list")
eq(Playlists.of("nope"), nil, "no list")

-- ------------------------------------------------------------ the dial
eq(#Stations.ROWS, 2, "two stations")
eq(Stations.ROWS[1].knob, 44, "chill at knob 44")
eq(Stations.ROWS[1].frequency, ("%04.1f"):format((44 + 2) / 4), "chill's frequency is the knob's")
eq(Stations.ROWS[2].frequency, ("%04.1f"):format((56 + 2) / 4), "battle's frequency is the knob's")
for _, knob in ipairs({ 16, 28, 32, 40, 52, 64, 72, 78, 80 }) do
  for _, row in ipairs(Stations.ROWS) do check(row.knob ~= knob, "knob " .. knob .. " is the ROM's") end
end

-- ------------------------------------------------------------ the shuffle
do
  local seed = 7
  local function rand(m) seed = (seed * 1103515245 + 12345) % 2147483648 return 1 + (seed % m) end
  local order = Stations.shuffle(46, rand)
  local seen, count = {}, 0
  for _, i in ipairs(order) do if not seen[i] then count = count + 1 end seen[i] = true end
  eq(count, 46, "a shuffle has every song once")
  for _ = 1, 50 do
    local o = Stations.shuffle(5, rand, 3)
    check(o[1] ~= 3, "a reshuffle does not start with the song that just ended")
  end
  eq(#Stations.shuffle(1, rand, 1), 1, "a list of one")
end

-- ------------------------------------------------------------ music.select
do
  local chill = { id = "chill", song = "Music_Route29" }
  local battle = { id = "battle", song = "Music_RivalBattle" }
  local s, due = Stations.select(chill, "Music_VioletCity", "map", "Music_Route29")
  eq(s, "Music_Route29", "a map cue keeps the chill song")
  eq(due, false, "nothing due while it plays")
  s, due = Stations.select(chill, "Music_Bicycle", "bike", "Music_Route29")
  eq(s, "Music_Route29", "the bike keeps it")
  s, due = Stations.select(chill, "Music_JohtoWildBattle", "battle", "Music_Route29")
  eq(s, "Music_JohtoWildBattle", "the chill station lets the battle play")
  s, due = Stations.select(chill, "Music_VioletCity", "map", "Music_WildPokemonVictory")
  eq(s, nil, "a restore after a jingle is silenced")
  eq(due, true, "and the song is due again")
  s, due = Stations.select(battle, "Music_JohtoWildBattle", "battle", "Music_RivalBattle")
  eq(s, "Music_RivalBattle", "the battle station plays through a battle")
  s, due = Stations.select(battle, "Music_LookYoungster", "trainer_encounter", "Music_RivalBattle")
  eq(s, "Music_RivalBattle", "and through a trainer's encounter theme")
  s, due = Stations.select(battle, "Music_WildPokemonVictory", "victory", "Music_RivalBattle")
  eq(s, "Music_WildPokemonVictory", "the victory jingle still plays")
  s, due = Stations.select(nil, "Music_VioletCity", "map", nil)
  eq(s, "Music_VioletCity", "no station: the cue as asked")
  local top, bottom = Stations.lines("Route 29")
  eq(top, "♪ Route 29", "the card's song line")
  eq(bottom, "A: next song", "the card's A line")
end

-- ------------------------------------------------------------ the player
do
  local played, mapSong = {}, nil
  local current
  package.loaded["src.core.Music"] = {
    play = function(_, song, loop) played[#played + 1] = { song, loop } current = song end,
    setMapSong = function(song) mapSong = song end,
    current = function() return current end,
    fadeLevel = function() return nil end,
  }
  local data = {}
  Stations.state.game = { data = data }
  check(Stations.tune("chill", data), "tuning starts the station")
  eq(#played, 1, "one song started")
  eq(played[1][2], false, "played once, to its loop point")
  eq(mapSong, played[1][1], "and kept as the map's song")
  check(Playlists.title(played[1][1]) ~= nil, "a chill song")
  check(not Stations.tune("chill", data), "tuning it again keeps it")
  eq(#played, 1, "no restart")
  local ended = false
  Stations.ended = function() return ended end
  Stations.tick(data)
  eq(#played, 1, "a song still playing is not skipped")
  ended = true
  Stations.tick(data)
  eq(#played, 2, "a song that ended starts the next")
  ended = false
  check(played[2][1] ~= played[1][1], "the next song is another")
  -- the whole list, then a reshuffle
  Stations.stop(false)
  Stations.tune("chill", data)
  local seen = { [current] = 1 }
  for _ = 2, #Playlists.CHILL * 2 do
    Stations.next(data)
    seen[current] = (seen[current] or 0) + 1
  end
  local all = true
  for _, row in ipairs(Playlists.CHILL) do if seen[row[1]] ~= 2 then all = false end end
  check(all, "two rounds play every song twice")
  -- a pending cue (after a jingle) starts the next one on the tick
  local n = #played
  Stations.state.pending = true
  Stations.tick(data)
  eq(#played, n + 1, "a due station starts its next song")
  -- another station replaces it
  check(Stations.tune("battle", data), "the battle station")
  local first = played[#played][1]
  check(Playlists.title(first) and (function()
    for _, row in ipairs(Playlists.BATTLE) do if row[1] == first then return true end end
  end)(), "a battle song")
  Stations.stop(false)
  eq(Stations.current(), nil, "off")
  n = #played
  Stations.tick(data)
  eq(#played, n, "an off station plays nothing")
  Stations.ended = nil
  package.loaded["src.core.Music"] = nil
end

-- ------------------------------------------------------------ the cache
local own = require("cart.runtime.audio.RivalSongs").defs()
local cacheDir = os.getenv("POKEPORT_POLISHED_CACHE")
if cacheDir then
  local ok, audio = pcall(dofile, cacheDir .. "/data/generated/cart_audio.lua")
  check(ok and type(audio) == "table" and type(audio.songs) == "table", "the cache's songs")
  if ok then
    for _, list in ipairs({ Playlists.CHILL, Playlists.BATTLE }) do
      for _, row in ipairs(list) do
        check(audio.songs[row[1]] ~= nil or own[row[1]] ~= nil, "in the cache or the cart's own: " .. row[1])
      end
    end
  end
else
  print("no POKEPORT_POLISHED_CACHE: the cache's songs skipped")
end

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
