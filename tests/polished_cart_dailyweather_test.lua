-- Phase 21, PR 4: the daily weather (cart/runtime/DailyWeather.lua) and the
-- map's day icons (cart/runtime/ui/DayIcons.lua), without LOVE.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local DailyWeather = require("cart.runtime.DailyWeather")
local DayIcons = require("cart.runtime.ui.DayIcons")
local Overcast = require("cart.runtime.Overcast")
local Agenda = require("cart.runtime.ui.Agenda")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the candidates

local pools = {
  routes = {
    johto = { "ROUTE_29", "ROUTE_30", "ROUTE_32", "ROUTE_33", "ROUTE_38", "ROUTE_43", "ROUTE_44", "ROUTE_45" },
    kanto = { "ROUTE_1", "ROUTE_3", "ROUTE_9", "ROUTE_28" },
  },
}
local johto = DailyWeather.candidates(pools, false, Overcast.MAPS)
eq(#johto, 6, "Johto less Route 33 and Route 43")
for _, m in ipairs(johto) do
  check(not Overcast.MAPS[m], "no overcast map: " .. m)
  check(not m:match("^ROUTE_1$") and m ~= "ROUTE_28", "no Kanto before the Hall of Fame: " .. m)
  check(m ~= "SILVER_CAVE_OUTSIDE", "no Mt. Silver before the Hall of Fame")
end
local all = DailyWeather.candidates(pools, true, Overcast.MAPS)
eq(#all, 9, "Kanto less Routes 3 and 9, and Mt. Silver's outside, after the Hall of Fame")
local hasSilver = false
for _, m in ipairs(all) do if m == "SILVER_CAVE_OUTSIDE" then hasSilver = true end end
check(hasSilver, "Mt. Silver's outside is there")

-- ------------------------------------------------------------ the draw

local a, order = DailyWeather.draw(johto, 1234, 54321)
local b = DailyWeather.draw(johto, 1234, 54321)
eq(#order, 3, "three routes")
local n = 0
for m, w in pairs(a) do
  n = n + 1
  eq(b[m], w, "the same day draws the same: " .. m)
end
eq(n, 3, "three distinct routes")
local short = DailyWeather.draw({ "ROUTE_29", "ROUTE_30" }, 5, 6)
local ns = 0
for _ in pairs(short) do ns = ns + 1 end
eq(ns, 2, "a short list gives what it has")
eq(next((DailyWeather.draw({}, 5, 6))), nil, "an empty list gives nothing")

local seen = { rain = 0, sun = 0, hail = 0 }
local differs = false
for day = 1, 600 do
  local map = DailyWeather.draw(all, day, 777)
  for m, w in pairs(map) do
    seen[w] = seen[w] + 1
    if w == "hail" then check(DailyWeather.HAIL_MAPS[m], "hail only where it may: " .. m) end
  end
  local other = DailyWeather.draw(all, day, 778)
  for m, w in pairs(map) do if other[m] ~= w then differs = true end end
end
check(seen.rain > 0 and seen.sun > 0 and seen.hail > 0,
  ("every weather happens (%d/%d/%d)"):format(seen.rain, seen.sun, seen.hail))
check(seen.hail < seen.rain, "hail is the rarest")
check(differs, "two trainers get different weather")

eq(DailyWeather.line("rain"), "Raining", "the rain's line")
eq(DailyWeather.line("sun"), "Harsh sunlight", "the sun's line")
eq(DailyWeather.line("hail"), "Hailing", "the hail's line")
eq(DailyWeather.line(nil), nil, "no weather, no line")
for _, w in pairs(DailyWeather.LINES) do check(#w <= 18, "the line fits the sign: " .. w) end

-- ------------------------------------------------------------ the battle

local function battle()
  local b2 = { events = {} }
  function b2:emit(e) self.events[#self.events + 1] = e end
  function b2:romText(key) return "rom:" .. key end
  return b2
end
for weather, key in pairs(DailyWeather.TEXTS) do
  local bt = battle()
  check(DailyWeather.battleWeather(bt, weather), "the battle starts with " .. weather)
  eq(bt.weather, weather, "the battle's weather")
  eq(bt.weatherTurns, 255, "for 255 turns")
  eq(bt.events[1] and bt.events[1].text, "rom:" .. key, "with the ROM's text")
end
check(not DailyWeather.battleWeather(battle(), "fog"), "no other weather")
local plain = battle()
plain.romText = nil
DailyWeather.battleWeather(plain, "sun")
eq(plain.events[1].text, DailyWeather.FALLBACK.sun, "the fallback text")

-- today() with a save, memoized by the day.
DailyWeather.state.pools = pools
local save = { player = { id = 54321 } }
local map1 = DailyWeather.today(save, 1234)
check(next((DailyWeather.today({ player = { id = 54321 }, gleamingOptions = { extras = false } }, 1234))) == nil,
  "EXTRAS off: no weather (phase 38)")
local map2 = DailyWeather.today(save, 1234)
check(map1 == map2, "the day's table is kept")
local rows = DailyWeather.agenda(save)
check(type(rows) == "table", "the AGENDA's rows")

-- ------------------------------------------------------------ the AGENDA

local out = Agenda.rows({ weekday = "MONDAY", weather = {
  { weather = "rain", place = "Route 32" }, { weather = "sun", place = "Route 38" },
  { weather = "hail", place = "Route 44" } } })
local text = {}
for i, r in ipairs(out) do text[i] = Agenda.text(r) end
text = table.concat(text, "|")
eq(text, "Rain: Route 32|Sun: Route 38|Hail: Route 44", "the AGENDA's weather rows, one a kind")
eq(out[3].icon, "hail", "with the map's icon")
eq(Agenda.placeName({ mapLandmark = { ROUTE_32 = 9 }, landmarks = { [9] = { name = "Route\n32" } } }, "ROUTE_32"),
  "Route 32", "the landmark's name")
eq(Agenda.placeName(nil, "ROUTE_32"), "ROUTE_32", "the id without the tables")

-- ------------------------------------------------------------ the icons

for _, name in ipairs(DayIcons.ORDER) do
  local art = DayIcons.ART[name]
  eq(#art, 8, name .. ": eight rows")
  for y, row in ipairs(art) do eq(#row, 8, name .. " row " .. y) end
  check(DayIcons.PAL[name] and DayIcons.PALETTES[DayIcons.PAL[name]], name .. " has a palette")
end
eq(DayIcons.TILE[DayIcons.ORDER[#DayIcons.ORDER]] - DayIcons.TILE.outbreak + 1, #DayIcons.ORDER, "the tiles in a row")

local list = DayIcons.collect({ outbreak = "ROUTE_35",
  weather = { { map = "ROUTE_35", weather = "rain" }, { map = "ROUTE_44", weather = "hail" } },
  contest = true, gyms = { "VIOLET_GYM", "PEWTER_GYM" }, facility = true,
  facilityMaps = { "BATTLE_TOWER_OUTSIDE" } })
eq(#list, 7, "every icon")
eq(list[1].icon, "outbreak", "the outbreak first")
eq(list[4].map, "NATIONAL_PARK", "the contest's park")
local none = DayIcons.collect({})
eq(#none, 0, "nothing on an empty day")

local mapLandmark = { ROUTE_35 = 20, ROUTE_44 = 50, NATIONAL_PARK = 28, VIOLET_GYM = 7,
  PEWTER_GYM = 73, BATTLE_TOWER_OUTSIDE = 42 }
local landmarks = { [20] = { x = 50, y = 50 }, [50] = { x = 130, y = 40 }, [28] = { x = 52, y = 60 },
  [7] = { x = 40, y = 44 }, [73] = { x = 30, y = 30 }, [42] = { x = 28, y = 52 } }
local function regionOf(i) return i >= 70 and "kanto" or "johto" end
local sprites = DayIcons.place(list, mapLandmark, landmarks, regionOf, "johto")
eq(#sprites, 6, "Pewter is not on Johto's map")
eq(sprites[1].x, 54, "the first icon right of the landmark")
eq(sprites[1].y, 36, "and above it")
eq(sprites[2].x, 54, "the second at the same landmark: right, under the first")
eq(sprites[2].y, 46, "level with the landmark")
eq(sprites[2].tile, DayIcons.TILE.rain, "the drop")
eq(sprites[2].pal, 5, "in blue")
local kanto = DayIcons.place(list, mapLandmark, landmarks, regionOf, "kanto")
eq(#kanto, 1, "Kanto's map shows Pewter")
eq(kanto[1].icon, "gym", "the badge")
local twice = DayIcons.place({ { map = "ROUTE_35", icon = "rain" }, { map = "ROUTE_35", icon = "rain" },
  { map = "ROUTE_35", icon = "sun" }, { map = "ROUTE_35", icon = "outbreak" } }, mapLandmark, landmarks, regionOf,
    "johto")
eq(#twice, 2, "one of a kind and two at most per landmark")
eq(#DayIcons.place(list, nil, nil, regionOf, "johto"), 0, "no tables, no icons")
-- 2026-11-27: a spot over another landmark's square is skipped (the alpha
-- of Route 32's coast drew over Cherrygrove's dot).
local lm2 = { [1] = { x = 92, y = 112 }, [2] = { x = 100, y = 100 }, [3] = { x = 92, y = 100 }, [4] = { x = 10, y = 10 } }
local ml2 = { COAST = 1, TOWN = 2, BAY = 3, FAR = 4 }
local function johto2() return "johto" end
local s2 = DayIcons.place({ { map = "COAST", icon = "alpha" } }, ml2, lm2, johto2, "johto")
eq(s2[1].x, 96, "the crown off Cherrygrove: right of its landmark")
eq(s2[1].y, 108, "level with it")
local s3 = DayIcons.place({ { map = "FAR", icon = "alpha" }, { map = "FAR", icon = "rain" } }, ml2, lm2, johto2,
  "johto")
eq(s3[1].x .. "," .. s3[1].y, "14,-4", "room around: above-right")
eq(s3[2].x .. "," .. s3[2].y, "14,6", "the second right of the landmark")
lm2[2].name = "Route\n29"
eq(DayIcons.place({ { map = "COAST", icon = "alpha" } }, ml2, lm2, johto2, "johto")[1].x, 96,
  "a route's landmark is only a point on its road: no block")
lm2[2].name = "Cherrygrove\nCity"
eq(DayIcons.place({ { map = "COAST", icon = "alpha" } }, ml2, lm2, johto2, "johto")[1].y, 108, "a town's dot blocks")
local s4 = DayIcons.place({ { map = "COAST", icon = "alpha" } }, ml2, lm2, function(i) return i == 2 and "kanto" or "johto" end, "johto")
eq(s4[1].x .. "," .. s4[1].y, "96,98", "another region's landmark does not count")
local r = DayIcons.place({ { map = "ROUTE_35", icon = "rain" }, { map = "ROUTE_35", icon = "rocket" } },
  mapLandmark, landmarks, regionOf, "johto")
eq(#r, 2, "the R beside another icon")
eq(r[2].x, 46, "the R centred on its landmark")
eq(r[2].y, 39, "just above it")
eq(r[1].x, 54, "the other icon keeps its place")

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
