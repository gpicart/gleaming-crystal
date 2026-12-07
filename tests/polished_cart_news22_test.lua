-- Phase 22, PR 6: the news station and the map's completion marks
-- (cart/runtime/radio/News.lua, MapMarks.lua).  Without LOVE, on synthetic
-- tables and, with POKEPORT_POLISHED_CACHE set, on the cache's maps.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local News = require("cart.runtime.radio.News")
local MapMarks = require("cart.runtime.MapMarks")
local Stations = require("cart.runtime.radio.Stations")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the station

eq(News.ROW.knob, 68, "the knob")
eq(News.ROW.frequency, "17.5", "the frequency")
eq(("%04.1f"):format((News.ROW.knob + 2) / 4), "17.5", "the knob's frequency")
for _, row in ipairs(Stations.ROWS) do check(row.knob ~= News.ROW.knob, "not a playlist's knob") end
for _, k in ipairs({ 16, 28, 32, 40, 52, 64, 72, 78, 80 }) do check(News.ROW.knob ~= k, "not the ROM's knob " .. k) end
check(News.ROW.knob % 2 == 0 and News.ROW.knob <= 80, "a knob the dial reaches")

-- The pages.
local full = News.pages({
  weekday = 3, period = "MORN",
  outbreak = { name = "Yanma", place = "Route 35" },
  weather = { { weather = "rain", place = "Route 29" }, { weather = "sun", place = "Route 47" } },
  market = { "Exp. Candy M", "Big Pearl" },
  alpha = "Route 32", wanderer = "Route 36", challenger = true,
})
eq(#full, 9, "every piece")
eq(full[1][1], "GLEAMING NEWS!", "the title")
eq(full[1][2], "Tuesday morning.", "the day and the period")
eq(full[2][1] .. " " .. full[2][2], "Yanma swarm on Route 35!", "the outbreak")
eq(full[3][1] .. " " .. full[3][2], "Rain today on Route 29.", "the weather")
eq(full[5][2], "Exp. Candy M.", "the market")
eq(full[7][2], "on Route 32!", "the alpha")
eq(full[8][2], "Route 36.", "the wanderer")
eq(full[9][2], "at Indigo Plateau.", "the challenger")
for _, p in ipairs(full) do
  check(#p[1] <= 18 and #p[2] <= 18, "a page fits: " .. p[1] .. " / " .. p[2])
end
local bare = News.pages({ weekday = 1, period = "NITE", weather = {} })
eq(#bare, 1, "an event that does not exist is left out")
eq(bare[1][2], "Sunday night.", "the night")

-- The ticker.
News.state.on, News.state.pages, News.state.page, News.state.timer = true, full, 1, 0
for _ = 1, News.FRAMES do News.tick() end
eq(News.state.page, 2, "the next page after its frames")
News.state.page = #full
for _ = 1, News.FRAMES do News.tick() end
eq(News.state.page, 1, "and round again")
local top, bottom = News.lines()
eq(top, "GLEAMING NEWS!", "the box's top row")
eq(bottom, "Tuesday morning.", "the box's bottom row")
News.state.on = false

-- ------------------------------------------------------------ the marks

local maps = {
  ROUTE_30 = { landmark = 5, objects = {
    { type = "OBJECTTYPE_TRAINER", trainer = { eventFlag = 763 } },
    { type = "OBJECTTYPE_GENERICTRAINER", trainer = { eventFlag = 764 } },
    { type = "OBJECTTYPE_ITEMBALL", eventFlag = 2157 },
    { type = "OBJECTTYPE_COMMAND", eventFlag = 2230 },
    { type = "OBJECTTYPE_SCRIPT" },
  } },
  ROUTE_30_BERRY_HOUSE = { landmark = 5, objects = { { type = "OBJECTTYPE_ITEMBALL", eventFlag = 2158 } } },
  CAVE_1F = { landmark = 9, objects = { { type = "OBJECTTYPE_TRAINER", trainer = { eventFlag = 900 } } } },
  CAVE_B1F = { landmark = 9, objects = { { type = "OBJECTTYPE_TRAINER", trainer = { eventFlag = 900 } } } },
  TOWN = { landmark = 1, objects = { { type = "OBJECTTYPE_SCRIPT" } } },
}
local totals = MapMarks.build(maps)
eq(#totals[5].trainers, 2, "two trainers on the landmark")
eq(#totals[5].items, 2, "two balls, the house's too")
eq(#totals[9].trainers, 1, "a trainer on two floors counts once")
eq(#totals[5].maps, 2, "the landmark's maps")
local visited = { ROUTE_30 = true, CAVE_B1F = true, TOWN = true }
local flags = { [763] = true, [2157] = true, [2158] = true }
local function v(m) return visited[m] == true end
local function f(x) return flags[x] == true end
local rows = MapMarks.rows(totals[5], v, f)
eq(rows[1], "TRAINERS 1/2", "the trainers' row")
eq(rows[2], "ITEMS 2/2★", "a complete part has its star")
eq(MapMarks.rows(totals[9], v, f)[1], "TRAINERS 0/1", "a floor visited is enough")
eq(MapMarks.rows(totals[9], v, f)[2], nil, "no items, no row")
check(MapMarks.rows(totals[1], v, f) == nil, "neither: nothing")
visited.CAVE_B1F = nil
check(MapMarks.rows(totals[9], v, f) == nil, "not visited: nothing")
for _, r in ipairs(rows) do check(#r:gsub("★", "*") <= 15, "fits the box: " .. r) end

local root = os.getenv("POKEPORT_POLISHED_CACHE")
if root then
  local cm = dofile(root .. "/data/generated/maps.lua")
  cm = cm.maps or cm
  local t = MapMarks.build(cm)
  local landmarks, trainers, items, widest = 0, 0, 0, 0
  for _, e in pairs(t) do
    landmarks = landmarks + 1
    trainers = trainers + #e.trainers
    items = items + #e.items
    -- In glyphs: the star is one.
    widest = math.max(widest, #("TRAINERS %d/%d*"):format(#e.trainers, #e.trainers))
  end
  print(("cache: %d landmarks, %d trainers, %d item balls"):format(landmarks, trainers, items))
  check(trainers > 300 and items > 150, "the cache's totals")
  check(widest <= 15, "every row fits the box")
  local r30 = t[cm.ROUTE_30.landmark]
  check(r30 and #r30.trainers >= 3 and #r30.items >= 1, "Route 30's trainers and balls")
else
  print("(no cache: the cache's checks skipped)")
end

print(("%d/%d passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
