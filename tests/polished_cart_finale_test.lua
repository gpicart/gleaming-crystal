-- Phase 28, PR 3: Cap and Laser's finale (cart/runtime/RivalsFinale.lua).
--   luajit tests/polished_cart_finale_test.lua
-- With POKEPORT_POLISHED_CACHE set, the summit's and Lavender's cells are
-- also checked on Polished's collision.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart finale")
local check, eq = S.check, S.eq

local Finale = require("cart.runtime.RivalsFinale")
local Rivals = require("cart.runtime.Rivals")
local Scenes = require("cart.runtime.rivals.Scenes")

-- The calendar (gpicart, 2026-12-04): the day after, both have beaten Red.
local save = {}
local rec = Finale.update(save, 10, 2, false)
eq(Finale.stage(rec), "none", "not ready: nothing starts")
rec = Finale.update(save, 10, 2, true)
eq(rec.start, 10, "ready: the start is today")
eq(Finale.stage(rec), "climbing", "the same day: nobody up yet")
check(not Finale.climbed({ gleamingFinale = { start = 10 } }, 10, 2), "not climbed without the readiness")
Finale.update(save, 11, 2, true)
eq(Finale.stage(rec), "beaten", "the day after: both have beaten Red")
eq(rec.beat, 11, "the mark keeps its day")
Finale.update(save, 30, 3, true)
eq(rec.beat, 11, "a later update moves nothing")
-- Across the counter's fold, and a whole fold later.
local s2 = {}
Finale.update(s2, 139, 2, true)
Finale.update(s2, 0, 2, true)
eq(Finale.stage(Finale.record(s2)), "beaten", "the day counts across the fold (139 to 0)")
Finale.update(s2, 139, 2, true)
eq(Finale.stage(Finale.record(s2)), "beaten", "and stays a fold later")
-- A record of the six-day calendar: the invitation waits at once.
local old = { gleamingFinale = { start = 5, first = { who = "cap", day = 8 } } }
eq(Finale.stage(Finale.update(old, 8, 2, true)), "beaten", "an old record with a mark: both have")
local old2 = { gleamingFinale = { start = 5 } }
eq(Finale.stage(Finale.update(old2, 7, 2, true)), "beaten", "an old record two days in: both have")

-- The news, the visit lines.
eq(#Finale.newsRows(rec, 11), 1, "the news on the day")
eq(#Finale.newsRows(rec, 13), 1, "two days on")
eq(#Finale.newsRows(rec, 14), 0, "and none three days on")
eq(#Finale.newsRows({ start = 10 }, 10), 0, "none before")
local row = Finale.newsRows(rec, 11)[1]
eq(row[2], "CAP&LASER beat RED", "the news names both")
check(#row[1] <= 18 and #row[2] <= 18, "the news row fits 18 glyphs")
eq(Finale.askLine(save, "cap"), nil, "before the summit: the visitors' own ask line")
eq(Finale.askLine(save, "silver"), nil, "nobody else's")
for who, line in pairs(Finale.ASK_AFTER) do
  eq(#Rivals.lineErrors(line), 0, who .. "'s line after the finale fits")
end

-- The invitation by phone: a day after the room's, at once with no house.
eq(Finale.callStamp(rec, 11, true), nil, "the first day: they wait at the house, no call")
eq(Finale.callStamp(rec, 12, true), "invite:11", "the day after: Cap calls")
eq(Finale.callStamp(rec, 20, true), "invite:11", "and the stamp stays (one call)")
eq(Finale.callStamp(rec, 11, false), "invite:11", "no house: the call on the first day")
eq(Finale.callStamp({ start = 10 }, 10, false), nil, "not before they have beaten Red")
check(Scenes.invitation[3][2]:find("beat Red", 1, true), "the invitation tells they beat Red")

-- The invitation and the summit's days.
Finale.invite(rec, 17)
eq(Finale.stage(rec), "invited", "invited")
eq(Finale.callStamp(rec, 18, true), nil, "invited: no call")
check(Finale.atSummit(rec, 17), "they wait at the summit")
check(Finale.atSummit(rec, 40), "until the first win")

-- The summit: who goes second, the win, the rematch.
eq(Finale.secondOf(rec), "laser", "Laser second the first time")
check(Finale.won(rec, 41, true), "the first win")
eq(Finale.stage(rec), "won", "won")
check(rec.wonNo, "won after answering NO")
eq(Finale.secondOf(rec), "cap", "Cap second next time")
check(not Finale.atSummit(rec, 41), "gone after the win")
check(not Finale.atSummit(rec, 47), "six days on: not yet")
check(Finale.atSummit(rec, 48), "a week on: the rematch")
check(not Finale.won(rec, 48, false), "a rematch is not the first win")
eq(rec.wonDay, 41, "the first win's day stays")
check(rec.wonNo, "the star stays")
eq(Finale.secondOf(rec), "laser", "and in turn again")
check(Finale.atSummit(rec, 55) and not Finale.atSummit(rec, 54), "the next week from the last win")
eq(Finale.askLine(save, "cap"), Finale.ASK_AFTER.cap, "the visit lines after the finale")

-- The scaling's top.
eq(Finale.top(90, 70), 90, "Red's highest when above the player's")
eq(Finale.top(90, 100), 100, "the player's when above Red's")

-- The lines the summit plays.
for _, who in ipairs({ "cap", "laser" }) do
  for _, m in ipairs({ "first", "win", "second", "yes", "no" }) do
    check(Finale.summitLine(who, m) ~= nil, who .. " has a " .. m .. " line")
  end
  check(Finale.summitLine(who, "second"):find("\f", 1, true), who .. "'s question has its own box")
end
local closing = Finale.closing()
check(#closing >= 4, "the closing lines")
for _, r in ipairs(closing) do check(not r[1]:find(":", 1, true), "a closing line has no moment") end

-- The cells: two actors on distinct cells, Red's and the way's free.
check(Finale.SUMMIT.cap[1] ~= Finale.SUMMIT.laser[1], "two cells at the summit")
for _, c in pairs(Finale.SUMMIT) do
  check(not (c[1] == 8 and c[2] == 6), "nobody on Red's cell")
  check(not (c[1] == 7 and c[2] >= 7 and c[2] <= 9), "nobody on the way in")
  check(not (c[1] == 8 and c[2] == 7), "nobody in front of Red")
end
eq(Finale.ROOM.cap[1] .. "," .. Finale.ROOM.cap[2], "8,4", "Cap on the visitor's cell")
local HouseDecor = require("cart.runtime.HouseDecor")
check(not HouseDecor.isAllowed(Finale.ROOM.laser[1], Finale.ROOM.laser[2]),
  "Laser's room cell is out of the decorating")

-- Lavender: a scene of the scenes kind, once the finale is won.
local lav = Rivals.sceneByKey("lavender")
check(lav ~= nil and lav.map == "LAVENDER_TOWN", "Lavender's scene")
local env = {
  event = function() return false end, won = function() return false end,
  seen = function() return false end,
  cart = function(name) return Rivals.CART[name] and Rivals.CART[name](save) end,
}
Rivals.CART.finaleWon = function(sv) return Finale.record(sv).won and true or false end
check(Rivals.sceneActive(lav, env), "after the summit: Lavender's scene")
check(not Rivals.sceneActive(lav, { cart = function() return false end, seen = function() return false end }),
  "before: none")
eq(#Scenes.lavender, #Rivals.sceneLines(lav), "its lines are Scenes.lavender")

-- RECORDS 2's SUMMIT mark and its star; COMPLETION leaves it out without EXTRAS.
local Records = require("cart.runtime.Records")
check(Records.compute2({ gleamingFinale = { won = true } }).summit, "SUMMIT marked once won")
check(not Records.compute2({}).summit, "not before")
local RecordsCard = require("cart.runtime.ui.TrainerCardScreen")
check(RecordsCard.summitStar({ gleamingFinale = { won = true, wonNo = true } }), "the star for NO")
check(not RecordsCard.summitStar({ gleamingFinale = { won = true } }), "no star for YES")
local Completion = require("cart.runtime.Completion")
check(Completion.EXTRAS_MARKS.summit, "SUMMIT is an extras' mark")

-- The visitors' side.
local Visitors = require("cart.runtime.HouseVisitors")
local penv = {
  owned = true, hof = true, event = function() return true end, scene = function() return 2 end,
  rivalDone = function() return true end, away = function(k) return k == "cap" or k == "laser" end,
}
local pool = table.concat(Visitors.pool(penv), ",")
eq(pool, "mom,elm,oak,lyra,kurt,bill,silver", "waiting at the summit: not in the pool")
-- The invitation takes the room whoever the day's visitor is.
do
  local House = require("cart.runtime.House")
  local hs = { gleamingHouse = { owned = true } }
  if House.owned(hs) and House.on(hs) then
    local inv = true
    local wenv = setmetatable({ invites = function() return inv end }, { __index = penv })
    local daily = require("cart.runtime.DailyObjects").daily(hs)
    daily.visitor = { key = "mom", day = 5 }
    eq((Visitors.waiting(hs, 5, 1, wenv)), "invitation", "Mom's day: the two with the invitation")
    daily.visitor.done = true
    eq((Visitors.waiting(hs, 5, 1, wenv)), "invitation", "a visitor seen already: still the invitation")
    inv = false
    eq((Visitors.waiting(hs, 5, 1, wenv)), nil, "after it: nobody")
  else
    check(false, "the test's house record is owned and on")
  end
end

-- On Polished's collision.
local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/maps.lua")
if f then
  f:close()
  local M = dofile(root .. "/data/generated/maps.lua")
  local T = dofile(root .. "/data/generated/tilesets.lua")
  local Map = require("src.world.gen2.Map")
  local def = M[Finale.MAP]
  local ts = def and T[def.tileset]
  check(def ~= nil, "Red's room is " .. Finale.MAP)
  local red
  for _, o in ipairs(def and def.objects or {}) do if o.sprite == "SPRITE_RED" then red = o end end
  check(red and red.x == 8 and red.y == 6, "Red on (8, 6)")
  local function walk(x, y)
    if x < 0 or y < 0 or x >= def.width * 2 or y >= def.height * 2 then return false end
    local okW, w = pcall(Map.defIsWalkableCell, def, ts, x, y)
    return okW and w and not (red and red.x == x and red.y == y)
  end
  for who, c in pairs(Finale.SUMMIT) do check(walk(c[1], c[2]), who .. " stands on the summit's floor") end
  -- From the door, the cell in front of Red is reached with both standing.
  local warp = def.warps[1]
  local blocked = {}
  for _, c in pairs(Finale.SUMMIT) do blocked[c[1] .. "," .. c[2]] = true end
  local seen, queue, found = { [warp.x .. "," .. warp.y] = true }, { { warp.x, warp.y } }, false
  while #queue > 0 do
    local c = table.remove(queue, 1)
    if c[1] == 8 and c[2] == 7 then found = true end
    for _, d in pairs(Rivals.DELTA) do
      local x, y = c[1] + d[1], c[2] + d[2]
      local k = x .. "," .. y
      if not seen[k] and walk(x, y) and not blocked[k] then seen[k] = true; queue[#queue + 1] = { x, y } end
    end
  end
  check(found, "the way in to Red stays free")
  for who, c in pairs(Finale.SUMMIT) do
    local near = false
    for _, d in pairs(Rivals.DELTA) do
      if seen[(c[1] + d[1]) .. "," .. (c[2] + d[2])] then near = true end
    end
    check(near, who .. " can be talked to from the way")
  end
end

-- The summit's songs: the full team's version of each one's own battle song.
eq(Rivals.byKey("cap").music.summit, "Music_GleamingCapChampion", "Cap battles to his full team's song")
eq(Rivals.byKey("laser").music.summit, "Music_GleamingLaserChampion", "Laser to his")
local Playlists = require("cart.runtime.radio.Playlists")
for _, who in ipairs({ "cap", "laser" }) do
  check(Playlists.title(Rivals.byKey(who).music.summit) ~= nil, who .. "'s summit song is a listed song")
end

S.finish()
