-- Phase 21, PR 2: the song banner and the map sign's second line
-- (cart/runtime/ui/SongBanner.lua), without LOVE.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local SongBanner = require("cart.runtime.ui.SongBanner")
local Playlists = require("cart.runtime.radio.Playlists")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

eq(SongBanner.songText("Route 29"), "♪ Route 29", "the song's banner")
for _, list in ipairs({ Playlists.CHILL, Playlists.BATTLE }) do
  for _, row in ipairs(list) do
    check(SongBanner.length(SongBanner.songText(row[2])) <= SongBanner.WIDTH, "fits the sign: " .. row[2])
  end
end
eq(SongBanner.outbreakText("Yanma"), "Yanma outbreak", "the outbreak's line")
eq(SongBanner.outbreakText("Butterfree"), "Butterfree swarm", "a long name's line")
check(SongBanner.length(SongBanner.outbreakText("Charmander")) <= 18, "a ten-letter name fits")

local q = {}
SongBanner.push(q, "♪ A", "song")
SongBanner.push(q, "Yanma outbreak", "line")
SongBanner.push(q, "♪ B", "song")
eq(#q, 2, "a song replaces the song waiting")
eq(SongBanner.take(q).text, "Yanma outbreak", "the map's line first")
eq(SongBanner.take(q).text, "♪ B", "then the latest song")
eq(SongBanner.take(q), nil, "then nothing")
SongBanner.push(q, "Raining", "line")
SongBanner.push(q, "♪ C", "song")
SongBanner.dropLines(q)
eq(#q, 1, "a new map drops the old map's lines")
eq(q[1].text, "♪ C", "and keeps the song")

-- The outbreak's line reads the day's outbreak on its route, once told.
do
  local Outbreaks = { KEY = "o", today = function() return { map = "ROUTE_35", met = "YANMA", day = 3 } end }
  local game = { save = { o = { told = 3 } }, data = { pokemon = { YANMA = { name = "Yanma" } } } }
  eq(SongBanner.outbreakLine({ map = { id = "ROUTE_35" } }, game, Outbreaks), "Yanma outbreak", "on its route, told")
  eq(SongBanner.outbreakLine({ map = { id = "ROUTE_36" } }, game, Outbreaks), nil, "not on another route")
  game.save.o.told = 2
  eq(SongBanner.outbreakLine({ map = { id = "ROUTE_35" } }, game, Outbreaks), nil, "not before Oak tells it")
end

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
