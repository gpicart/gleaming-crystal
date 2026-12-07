-- The Pokegear map card's bar (docs/dev/pokegear-map-radio-plan.md, PR
-- 1): ui/MapBar.lua's layout, the day icons' words and their marks by
-- landmark (ui/DayIcons.lua), MapMarks.counts.  Without LOVE; the real run
-- is cart/tests/drivers/mapmarks.lua and pokegear.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local MapBar = require("cart.runtime.ui.MapBar")
local DayIcons = require("cart.runtime.ui.DayIcons")
local AgendaIcons = require("cart.runtime.ui.AgendaIcons")
local MapMarks = require("cart.runtime.MapMarks")
local SmallFont = require("cart.runtime.ui.SmallFont")
local BagIcons = require("cart.runtime.ui.BagIcons")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the words
local list = DayIcons.collect({ outbreak = "ROUTE_35", outbreakName = "Yanma",
  weather = { { map = "ROUTE_30", weather = "sun" }, { map = "ROUTE_44", weather = "hail" } },
  contest = true, gyms = { "GOLDENROD_GYM" }, leaders = { GOLDENROD_GYM = "Whitney" },
  alpha = "ROUTE_30", rocket = "ROUTE_43" })
local words = {}
for _, r in ipairs(list) do words[#words + 1] = r.icon .. "=" .. r.word end
eq(table.concat(words, " "), "outbreak=Yanma sun=Sunny hail=Hail contest=Contest gym=Whitney alpha=Alpha"
  .. " rocket=Rockets", "a word for every icon")
eq(DayIcons.collect({ outbreak = "ROUTE_35" })[1].word, "Outbreak", "no species: the icon's word")
eq(DayIcons.nameOf("SPRITE_LT_SURGE"), "Lt Surge", "a leader's name from the sprite")
for icon, word in pairs(DayIcons.WORDS) do
  check(DayIcons.TILE[icon] ~= nil and SmallFont.width(word) > 0, icon .. ": a word")
end

-- ------------------------------------------------------------ marks by landmark
local mapLandmark = { ROUTE_35 = 20, ROUTE_30 = 5, ROUTE_44 = 50, NATIONAL_PARK = 28, GOLDENROD_GYM = 15,
  ROUTE_43 = 49 }
local landmarks = { [20] = { x = 60, y = 40 }, [5] = { x = 30, y = 90 }, [50] = { x = 120, y = 30 },
  [28] = { x = 70, y = 50 }, [15] = { x = 80, y = 70 }, [49] = { x = 100, y = 30 } }
local function johto() return "johto" end
local marks = DayIcons.marks(list, mapLandmark, landmarks, johto, "johto")
eq(#marks, 7, "every mark of the region")
eq(marks[2].landmark, 5, "with its landmark")
local at = DayIcons.at(marks, 5)
eq(#at, 2, "two at Route 30")
eq(at[1].word .. "," .. at[2].word, "Sunny,Alpha", "in the list's order")
eq(#DayIcons.at(marks, 99), 0, "none elsewhere")
eq(#DayIcons.marks(list, mapLandmark, landmarks, function() return "kanto" end, "johto"), 0,
  "another region's marks left out")

-- ------------------------------------------------------------ MapMarks.counts
local entry = { maps = { "ROUTE_30" }, trainers = { 1, 2, 3 }, items = { 9 } }
local beaten = { [1] = true }
local function flag(f) return beaten[f] == true end
local function yes() return true end
eq(MapMarks.counts(entry, function() return false end, flag), nil, "not visited: nothing")
local c = MapMarks.counts(entry, yes, flag)
eq(c.trainers[1] .. "/" .. c.trainers[2] .. " " .. c.items[1] .. "/" .. c.items[2], "1/3 0/1", "the counts")
eq(MapMarks.counts({ maps = { "X" }, trainers = {}, items = {} }, yes, flag), nil, "neither: nothing")
c = MapMarks.counts({ maps = { "X" }, trainers = { 1 }, items = {} }, yes, flag)
eq(c.items, nil, "no items: no part")
local rows = MapMarks.rows(entry, yes, flag)
eq(rows[1] .. "|" .. rows[2], "TRAINERS 1/3|ITEMS 0/1", "the rows still read the same")
beaten = { [1] = true, [2] = true, [3] = true }
eq(MapMarks.rows(entry, yes, flag)[1], "TRAINERS 3/3★", "and the star")

-- ------------------------------------------------------------ the bar
local v = MapBar.view("Route\n30", {}, nil, false)
eq(v.name, "Route 30", "the name on one line")
eq(#v.events + #v.counts, 0, "nothing else")
check(not v.star and not v.fly, "no star, no wing")

v = MapBar.view("Route 30", { { icon = "sun", word = "Sunny" }, { icon = "alpha", word = "Alpha" } },
  { trainers = { 1, 3 }, items = { 0, 1 } }, true)
eq(#v.events, 2, "two events")
eq(v.events[1].iconX, MapBar.LEFT, "the first from the left")
eq(v.events[1].x, MapBar.LEFT + MapBar.ICON_W + MapBar.ICON_GAP, "its word after the icon")
eq(v.more, 0, "no +n")
eq(#v.counts, 2, "both counts")
eq(v.counts[1].text .. " " .. v.counts[2].text, "1/3 0/1", "their text")
eq(v.counts[1].icon .. " " .. v.counts[2].icon, "cap ball", "their icons")
eq(v.counts[2].x + SmallFont.width("0/1"), MapBar.RIGHT, "the items end at the right")
check(v.counts[1].x + SmallFont.width("1/3") < v.counts[2].iconX, "the trainers before them")
check(v.events[2].x + SmallFont.width("Alpha") < v.counts[1].iconX, "the events clear of the counts")
check(v.fly and not v.star, "the wing, no star")

v = MapBar.view("Route 30", {}, { trainers = { 3, 3 }, items = { 1, 1 } }, false)
check(v.star and v.counts[1].done and v.counts[2].done, "complete: green and the star")
v = MapBar.view("Route 30", {}, { trainers = { 3, 3 } }, false)
eq(#v.counts, 1, "one part")
check(v.star, "the star with the one part complete")

local many = {}
for _, w in ipairs({ "Whitney", "Contest", "Wanderer", "Rockets", "Sunny" }) do
  many[#many + 1] = { icon = "gym", word = w }
end
v = MapBar.view("Goldenrod City", many, { trainers = { 0, 9 }, items = { 2, 5 } }, false)
check(#v.events < 5 and v.more == 5 - #v.events, ("the rest as +%d"):format(v.more))
local last = v.events[#v.events]
check(v.moreX >= last.x + SmallFont.width(last.word), "+n after the last word")
check(v.moreX + SmallFont.width("+" .. v.more) < v.counts[1].iconX, "+n clear of the counts")

-- The longest name with the star and the wing.
check(MapBar.NAME_X + 8 * 16 <= MapBar.STAR_X and MapBar.STAR_X + 8 <= MapBar.WING_X, "16 letters, the star, the wing")

-- ------------------------------------------------------------ the icons
for _, name in ipairs({ "cap", "ball", "wing" }) do
  check(AgendaIcons.known(name), name .. ": drawn")
  local art = AgendaIcons.ART[name]
  eq(#art, 8, name .. ": eight rows")
  for y, row in ipairs(art) do eq(#row, 8, name .. " row " .. y) end
  check(AgendaIcons.PAL[name] ~= nil, name .. ": a palette")
end

-- ------------------------------------------------------------ "Today" (PR 3)
local MapToday = require("cart.runtime.ui.MapToday")
local places = { [20] = "Route 35", [5] = "Route 30", [50] = "Route 44", [28] = "National Park",
  [15] = "Goldenrod City", [49] = "Route 43" }
local trows = MapToday.rows(marks, function(i) return places[i] end)
local order = {}
for _, r in ipairs(trows) do order[#order + 1] = r.title end
eq(table.concat(order, ","), "Rockets,Hail,Yanma,Contest,Whitney,Sunny,Alpha", "north to south, then west to east")
eq(trows[1].place, "Route 43", "the place's name")
local t = MapToday.open(trows, 5)
eq(t.cursor, 5, "opens on the cursor's landmark (Sunny on Route 30)")
eq(t.back, 5, "and keeps it to restore")
eq(MapToday.move(t, -1), 15, "up: Goldenrod's leader")
eq(MapToday.move(t, 1), 5, "down: back")
eq(MapToday.move(t, 1), 5, "Alpha, also Route 30")
eq(MapToday.move(t, 1), 5, "the last: stops")
eq(t.cursor, 6, "on the last row")
check(t.scroll == 2, "scrolled to keep it in view (" .. t.scroll .. ")")
local tv = MapToday.view(t)
eq(#tv.rows, MapToday.ROWS, "five rows in view")
check(tv.up and not tv.down, "more above")
check(tv.rows[5].picked, "the pick in view")
eq(tv.count, 7, "the count")
eq(MapToday.countText(1) .. "|" .. MapToday.countText(7), "1 mark|7 marks", "the count's words")
t = MapToday.open(trows, 99)
eq(t.cursor, 0, "no mark on the cursor: the first row")
eq(MapToday.left(t), MapToday.SIDES.left, "Route 43 (x 100) is on the right: the panel goes left")
t.cursor = 6
eq(MapToday.left(t), MapToday.SIDES.right, "Route 30 (x 30): the panel on the right")
local empty = MapToday.open({}, 5)
eq(MapToday.move(empty, 1), nil, "no rows: nothing to pick")
eq(#MapToday.view(empty).rows, 0, "the empty panel")
local x0, y0, x1, y1 = MapToday.box(MapToday.view(t))
check(x0 >= 0 and x1 <= 159 and y0 >= 16 and y1 < MapBar.Y, "the panel inside the map")
for _, r in ipairs(MapToday.view(MapToday.open(MapToday.rows({ { icon = "gym", word = "Clair", landmark = 1,
    x = 1, y = 1 } }, function() return "Blackthorn City Gym and more" end), 1)).rows) do
  check(SmallFont.width(r.place) <= MapToday.W - MapToday.TEXT_DX - 6, "a long place fits")
end

-- ------------------------------------------------------------ Fly (last-screens-plan.md)
do
  -- docs/dev/pokegear-free-cursor-plan.md, PR 2: the free cursor, no count.
  local title = MapBar.title("johto")
  check(title.count == nil, "Fly: no count")
  eq(title.region, "Johto", "Fly: the region")
  check(title.regionX + SmallFont.width(title.region) == MapBar.RIGHT, "Fly: the region at the right edge")
  check(title.lineFrom > title.tileX and title.lineFrom < title.regionX, "Fly: the frame's line starts after the tile")
  local flyRows = { { landmark = "A" }, { landmark = "B" }, { landmark = "NONE" } }
  local lm = { A = { x = 40, y = 50 }, B = { x = 90, y = 70 } }
  local rings = MapBar.rings(flyRows, lm, 2, -8)
  eq(#rings, 2, "Fly: a ring for every place with coordinates")
  eq(rings[1].y, 42, "Fly: the ring takes the card's shift")
  check(rings[2].here and not rings[1].here, "Fly: the ring under the cursor")
  local none = MapBar.rings(flyRows, lm, nil, -8)
  check(not none[1].here and not none[2].here, "Fly: no ring under the cursor, none brighter")
  check(BagIcons.valid(BagIcons.lookup("FLY").rows), "Fly: the tile's drawing")
end

print(("polished_cart_mapbar_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
