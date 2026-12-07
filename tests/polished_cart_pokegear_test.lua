-- Polished's Pokegear (cart/runtime/ui/Pokegear.lua) without the ROM: the
-- region and cursor rules, the clock's line, the flypoints, and the screen's
-- tilemap for each card.  The real run is cart/tests/drivers/pokegear.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local PG = require("cart.runtime.ui.Pokegear")
local Dex = require("src.polished.Dex")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- constants/landmark_constants.asm, the ids the rules use.
local marks = { NEW_BARK_TOWN = 1, SILVER_CAVE = 64, PALLET_TOWN = 68, ROUTE_27 = 121, ROUTE_28 = 128,
  SHAMOUTI_ISLAND = 130, NAVEL_ROCK = 143, FARAWAY_ISLAND = 144 }
local never = function() return false end

-- PokegearMap_CheckRegion.
eq(PG.region(1, marks), "johto", "New Bark is Johto")
eq(PG.region(65, marks), "johto", "the Fast Ship is Johto")
eq(PG.region(68, marks), "kanto", "Pallet is Kanto")
eq(PG.region(130, marks), "orange", "Shamouti is Orange")

-- The limits and the d-pad.
local d, e = PG.limits("kanto", marks, false)
eq(d, 128, "Kanto ends at Route 28")
eq(e, 121, "and starts at Route 27 before the Hall of Fame")
d, e = PG.limits("kanto", marks, true)
eq(e, 68, "at Pallet after it")
eq(PG.step(1, 1, "johto", marks, false, never), 2, "up from New Bark")
eq(PG.step(64, 1, "johto", marks, false, never), 1, "up from Silver Cave wraps")
eq(PG.step(1, -1, "johto", marks, false, never), 64, "down from New Bark wraps")
eq(PG.step(142, 1, "orange", marks, false, never), 130, "past Valencia: Navel Rock and Faraway hidden")
eq(PG.step(142, 1, "orange", marks, false, function(n) return n == "NAVEL_ROCK" end), 143, "Navel Rock once visited")
eq(PG.step(130, -1, "orange", marks, false, never), 142, "down from Shamouti skips both")

-- PrintHoursMins.
eq(PG.hoursMins(10, 46), "10:46", "10:46")
eq(PG.hoursMins(0, 5), " 0:05", "midnight is 0, a space before one digit")
eq(PG.hoursMins(15, 7), "15:07", "24-hour")

-- The plate's line break.
local rom = { bytes = { 0x8d, 0xa4, 0xb6, 0x7f, 0x81, 0xa0, 0xb1, 0xaa, 0x5e, 0x93, 0xae, 0xb6, 0xad, 0x53 } }
function rom:byte(_, at) return self.bytes[at + 1] end
eq(Dex.plateName("New Bark Town", rom, 0, 0), "New Bark\nTown", "¯ is the plate's break")
rom.bytes = { 0x91, 0xae, 0xb4, 0x53 }
eq(Dex.plateName("Rou", rom, 0, 0), nil, "no ¯, no plate")

-- The flypoints: landmark and spawn by index, the flag by its name
-- (tests/polished_cart_fly_test.lua has the Orange Islands' gap).
local landmarks = {
  landmarks = { NEW_BARK_TOWN = { index = 1 }, PALLET_TOWN = { index = 68 }, INDIGO_PLATEAU = { index = 127 },
    SHAMOUTI_ISLAND = { index = 130 } },
  spawns = { SPAWN_HOME = { index = 0 }, SPAWN_PALLET = { index = 1 }, SPAWN_INDIGO = { index = 14 },
    SPAWN_NEW_BARK = { index = 15 }, SPAWN_SHAMOUTI = { index = 31 } },
}
local order = {}
for i = 1, 60 do order[i] = "ENGINE_X" .. i end
order[11] = "ENGINE_FLYPOINT_PLAYERS_HOUSE"
order[26] = "ENGINE_FLYPOINT_NEW_BARK"
order[12], order[25], order[27] = "ENGINE_FLYPOINT_PALLET", "ENGINE_FLYPOINT_INDIGO_PLATEAU", "ENGINE_FLYPOINT_SHAMOUTI"
local ui = { flypoints = { { landmark = 1, spawn = 15 }, { landmark = 68, spawn = 1 },
  { landmark = 127, spawn = 14 }, { landmark = 130, spawn = 31 } } }
local rows = PG.flypoints(ui, landmarks, order)
eq(#rows, 4, "four rows")
eq(rows[1].landmark, "NEW_BARK_TOWN", "the landmark's key")
eq(rows[1].spawn, "SPAWN_NEW_BARK", "the spawn's key")
eq(rows[1].flag, 25, "wVisitedSpawns' bit as an engine flag")
eq(rows[1].name, "ENGINE_FLYPOINT_NEW_BARK", "and its name")
local first, last, shown = PG.flyRange(rows, "johto", marks, false)
eq(first .. "-" .. last .. " " .. shown, "1-1 johto", "Johto's half")
first, last, shown = PG.flyRange(rows, "kanto", marks, true)
eq(first .. "-" .. last .. " " .. shown, "2-3 kanto", "Kanto's half once Indigo was visited")
shown = select(3, PG.flyRange(rows, "kanto", marks, false))
eq(shown, "johto", "Johto's map before that")
first, last, shown = PG.flyRange(rows, "orange", marks, false)
eq(first .. "-" .. last .. " " .. shown, "4-4 orange", "the Orange Islands")

-- The screen.
local cells = {}
for i = 1, 360 do cells[i] = 0x7f end
local map = {}
for i = 1, 360 do map[i] = 0x11 end
map[3 * 20 + 4 + 1] = 0xc3 -- tile 3, both flips
local palMap = {}
for i = 1, 64 do palMap[i] = (i - 1) % 8 end
local function pal() return { { 255, 255, 255 }, { 170, 170, 170 }, { 85, 85, 85 }, { 0, 0, 0 } } end
local gear = {
  maps = { johto = map, kanto = map, orange = map }, cards = { clock = cells, phone = cells, radio = cells },
  palMap = palMap, bgPals = { pal(), pal(), pal(), pal(), pal(), pal(), pal(), pal() },
  interface = { female = { { 1, 2, 3 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } } },
  obPals = { pal(), pal(), pal(), pal() },
  texts = { switch = " Switch▶", where = "Where?", am = "AM", pm = "PM", day = "day" },
  days = { "Sun", "Mon" }, times = { day = "Day" },
}
local charmap = {}
local letters = " ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789:▶▷-"
local code = 0x80
for ch in letters:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
  charmap[#charmap + 1] = { seq = ch, code = ch == " " and 0x7f or code }
  code = code + 1
end
local function at(screen, x, y) return (screen:tile("bg", x, y)) end

local view = { charmap = charmap, gender = "male", cards = { "clock", "map", "phone" }, card = "clock",
  clock = { hour = 10, minute = 46, weekday = 0, daytime = "day" }, boxText = "Press\nexit" }
local s = PG.layout(gear, view)
-- docs/dev/pokegear-app-plan.md: no icon strip, the title bar is
-- drawn in pixels over the first two rows' black.
for x = 0, 19 do
  eq(at(s, x, 0) .. at(s, x, 1), "247247", ("no strip: black at (%d,0) and (%d,1)"):format(x, x))
end
-- The home card (docs/dev/pokegear-clock-plan.md): the phone's box
-- under the strip, no "Switch▶", no day and no text box in the tiles.
eq(at(s, 12, 1), 0xf7, "no ' Switch▶' at (12,1)")
eq(at(s, 0, 3), 0xf8, "the box's corner at (0,3)")
eq(at(s, 19, 17), 0xff, "its last corner at (19,17)")
eq(at(s, 6, 5), 0x7f, "no day in the tiles")
eq(at(s, 1, 14), 0x7f, "no text box's line")
eq(s.oam[0], nil, "no mode arrow over the home")

view.card = "map"
view.region = "johto"
view.cursorName = "New Bark\nTown"
view.cursor = { x = 140, y = 100 }
s = PG.layout(gear, view)
-- docs/dev/pokegear-map-radio-plan.md: the map one tile row higher,
-- no thick frame, the bar's rows white, the name in the bar (pixels).
eq(at(s, 4, 2), 0x03, "the map's low six bits, one row up")
eq(select(2, s:tile("bg", 4, 2)), 3 + 0x60, "TownMapPals and both flips, moved with it")
eq(at(s, 0, 2), 0xf7, "no frame: black at (0,2)")
eq(at(s, 19, 9), 0xf7, "black at (19,9)")
eq(at(s, 5, 15), 0x11, "the map's last row at row 15")
eq(at(s, 5, 16), 0x7f, "the bar's rows white")
eq(at(s, 19, 17), 0x7f, "to the corner")
eq(s.oam[0].y .. "," .. s.oam[0].x, "100,140", "no mode arrow: the cursor first, on the landmark, 8 px up")
-- The AGENDA's icon stays on the map card now (no name plate).
local cards = view.cards
view.cards = { "clock", "map", "phone", "radio", "agenda" }
view.cursorName = "Route 29"
s = PG.layout(gear, view)
eq(at(s, 8, 0), 0xf7, "no AGENDA icon at (8,0) on the map card")
view.flySign = true
s = PG.layout(gear, view)
eq(s.oam[4], nil, "no Fly sign sprite: the bar's wing instead")
view.flySign = nil
view.card, view.cards = "map", cards
local moved = PG.shiftMap(map, -1)
eq(moved[2 * 20 + 4 + 1], 0xc3, "PG.shiftMap: (4,3) to (4,2)")
eq(moved[16 * 20 + 4 + 1], 0, "nothing under the map")
eq(moved[2 * 20 + 0 + 1], 0, "nor in the frame's column")

view.card = "phone"
-- The phone list (docs/dev/pokegear-phone-plan.md): one box under the
-- strip, the bars beside the strip, the rows in pixels (not in the tiles).
view.phone = { rows = { { name = "Mom" }, { name = "Joey" } }, count = 9, scroll = 2, cursor = 1,
  submenu = "callCancel", service = true }
s = PG.layout(gear, view)
eq(at(s, 18, 1), 0x6b, "the fourth bar with service, beside the strip")
eq(at(s, 17, 0), 0x68, "the first bar at (17,0)")
eq(at(s, 0, 3), 0xf8, "the box's corner at (0,3), under the title bar")
eq(at(s, 19, 17), 0xff, "the box's last corner at (19,17)")
eq(at(s, 1, 6), 0x7f, "no tiles for the rows")
eq(at(s, 19, 4) ~= 0xfc, true, "▲ over the box's edge")
eq(at(s, 19, 16) ~= 0xfc, true, "▼ with more below")
eq(at(s, 9, 6), 0xf8, "the submenu's box at (9,6)")
eq(at(s, 10, 8), charmap[#charmap - 2].code, "its ▶ at (10,8)")
eq(at(s, 0, 12), 0xfb, "no call: no text box")
local boxes = PG.phoneOverlays(view.phone)
eq(#boxes, 1, "the menu's box drawn again over the rows")
view.phone.submenu, view.phone.call, view.boxText = nil, true, "Mom: ..."
s = PG.layout(gear, view)
eq(at(s, 0, 12), 0xf8, "a call: the text box at (0,12)")
eq(#PG.phoneOverlays(view.phone), 1, "the call's box drawn again over the rows")
view.phone.scroll, view.phone.count = 0, 2
s = PG.layout(gear, view)
eq(at(s, 19, 4), 0xfc, "no ▲ at the top")
eq(at(s, 19, 16), 0xfc, "no ▼ with nothing below")
view.phone.call, view.boxText = nil, nil

view.fly = true
view.card = "map"
view.cursorName = "Cherrygrove City"
view.gender = "female"
s = PG.layout(gear, view)
eq(at(s, 1, 0), PG.BLACK, "no bubble: the title is drawn in pixels over the black")
eq(at(s, 1, 17), PG.SPACE, "the map card's bar rows on the Fly screen")
eq(at(s, 0, 0) ~= 0x56, true, "no strip on the Fly screen")
eq(s.oam[0], nil, "no arrow, no cursor sprite")
eq(s.bgPals[0][1][3], 3, "the female interface palette")

-- The phone's contacts and team icons and the Fly cursor's mon take the DAY
-- object palettes whatever the clock: the map's NITE/EVE sets made them dull.
eq(PG.MENU_DAYTIME, "DAY", "the Pokegear's sprites take the DAY palettes")
local function source(path)
  local f = assert(io.open(path, "r")); local text = f:read("*a"); f:close(); return text
end
eq(source("cart/runtime/ui/Pokegear.lua"):find("world.daytime", 1, true), nil,
  "no Pokegear sprite reads the world's daytime")
eq(source("cart/runtime/MonIconObjects.lua"):find('MonIconObjects.sprite(def, self.palettes, "DAY", "flymon")', 1, true) ~= nil,
  true, "the Fly cursor's mon takes the DAY palettes")

print(("polished_cart_pokegear_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
