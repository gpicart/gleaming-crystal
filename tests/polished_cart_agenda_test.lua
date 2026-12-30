-- Phase 20, PR 6: the Pokegear's AGENDA card (cart/runtime/ui/Agenda.lua and
-- its card in ui/Pokegear.lua).  Without LOVE: the rows from synthetic info,
-- the Dojo's callback walked on a synthetic copy of Polished's shape and,
-- with POKEPORT_POLISHED_CACHE set, on the cache's own scripts.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Agenda = require("cart.runtime.ui.Agenda")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the rows
-- 2026-11-17 (pokegear-agenda-plan.md, PR 1): rows are records, two pages,
-- Today and You, a head over each.
local function texts(rows)
  local out = {}
  for i, r in ipairs(rows) do out[i] = Agenda.text(r) end
  return table.concat(out, "|")
end
local info = { weekday = "Wednesday", time = "10:05", period = "Morning", lucky = 1234,
  contest = true, dojo = { "Brock", "Misty", "Blue" }, rematch = { "Joey", "Wade", "Liz", "Anthony", "Todd" },
  rematchMap = "ROUTE_30", gymsLeft = 12, gymMap = "VIOLET_GYM",
  outbreak = { name = "Yanma", place = "Route 35", map = "ROUTE_35" }, egg = true,
  market = { "Fire Stone", "Bottle Cap", "Zinc", "PP Up", "Rare Candy" }, gift = "waiting",
  weather = { { weather = "rain", place = "Route 32", map = "ROUTE_32" },
    { weather = "sun", place = "Route 29", map = "ROUTE_29" },
    { weather = "rain", place = "Route 33", map = "ROUTE_33" } },
  dayCare = { { name = "Eevee", grown = 3 }, { name = "Feraligatr", grown = 12 } },
  missions = { { label = "Trainers", p = 2, n = 5 }, { label = "Catch Bug", p = 1, n = 1, done = true, map = nil } } }
local rows = Agenda.rows(info)
eq(texts(rows), "Bug Contest: National Park|Outbreak: Yanma - Route 35|Rain: Route 32, Route 33|Sun: Route 29"
  .. "|Market: Fire Stone, Bottle Cap, Zinc, PP Up, Rare Candy", "Today's rows")
eq(rows[1].icon, "contest", "the contest's icon")
eq(rows[1].map, "NATIONAL_PARK", "and its place")
eq(rows[2].map, "ROUTE_35", "the outbreak's route for the map")
eq(rows[3].icon, "rain", "one weather row a kind")
eq(rows[3].map, "ROUTE_32", "on its first route")
eq(texts(Agenda.rows(info, "world")), texts(rows), "the old page name reads as Today")
local you = Agenda.rows(info, "you")
eq(texts(you), "Dojo: Brock, Misty, Blue|Rematch: Joey, Wade, Liz, Anthony, Todd|Gym leaders: Rematches left today"
  .. "|Trainers: Today's mission 2/5|Catch Bug: Done 1/1 ★|Mystery Gift: Waiting at a PC"
  .. "|Day-Care: Eevee +3|Day-Care: Feraligatr +12|Day-Care: An egg!", "You's rows")
eq(you[2].count, 5, "the rematches counted")
eq(you[2].map, "ROUTE_30", "the first contact's route")
eq(you[3].count, 12, "the gyms left counted")
check(you[4].progress[1] == 2 and you[4].progress[2] == 5, "a mission's progress")
check(you[5].done, "a mission done")
local head = Agenda.head(info, "today", rows)
eq(head.weekday .. "|" .. head.time .. "|" .. head.period .. "|" .. head.note,
  "Wednesday|10:05|Morning|Lucky No. 01234", "Today's head")
eq(Agenda.head(info, "you", you).note, "8 to do", "You's head counts the rows not done")
eq(Agenda.head({ lucky = false }, "today", {}).note, "Lucky No. not yet", "no number yet")
eq(Agenda.head({}, "you", {}).note, "All done", "nothing left")
local plain = Agenda.rows({ weekday = "Sunday", outbreak = "pending" })
eq(texts(plain), "Outbreak: Listen to Oak's show", "a day with little on")
eq(#Agenda.rows({}, "you"), 0, "an empty You page")

-- SELECT: ALL and TO DO.
local fsave = {}
eq(Agenda.filter(fsave), "all", "ALL by default")
eq(Agenda.toggle(fsave), "todo", "SELECT: TO DO")
eq(Agenda.filter(fsave), "todo", "kept in the save")
eq(Agenda.toggle(fsave), "all", "SELECT again: ALL")
local busy = { gymsLeft = 0, gift = "taken",
  youExtra = { { icon = "swords", title = "Challenger", detail = "Done", done = true },
    { icon = "visitor", title = "Visitor", detail = "Kurt at home" } },
  missions = { { label = "Steps", p = 1000, n = 1000, done = true }, { label = "Trainers", p = 2, n = 5 } } }
local allYou = Agenda.rows(busy, "you", "all")
eq(#allYou, 6, "ALL shows the done rows: " .. texts(allYou))
eq(texts(Agenda.rows(busy, "you", "todo")), "Visitor: Kurt at home|Trainers: Today's mission 2/5", "TO DO hides them")
local todayInfo = { todayExtra = { { icon = "alpha", title = "Alpha", detail = "Gone", done = true },
  { icon = "wanderer", title = "Wanderer", detail = "Route 30", map = "ROUTE_30" },
  { icon = "rocket", title = "Rockets", detail = "Union Cave - 2 days" } } }
eq(texts(Agenda.rows(todayInfo, "today", "all")), "Alpha: Gone ★|Wanderer: Route 30|Rockets: Union Cave - 2 days",
  "the sources' rows on Today")
eq(texts(Agenda.rows(todayInfo, "today", "todo")), "Wanderer: Route 30|Rockets: Union Cave - 2 days",
  "TO DO: the alpha gone hidden")

-- A source's string row is not lost.
local c = Agenda.coerce("Garden: 2 ripe")
check(c.title == "Garden" and c.detail == "2 ripe" and c.icon == "note", "a string row: title and detail")
eq(Agenda.coerce("Plain words").title, "Plain words", "no colon: the title alone")
eq(Agenda.coerce(""), nil, "an empty string: no row")
-- A list's detail cut to the room with +N.
local list = { names = { "Anthony", "Beverly", "Gaven", "Jose" } }
eq(Agenda.fit(list, function(t) return #t <= 19 end), "Anthony, Beverly +2", "the names that fit, then +N")
eq(Agenda.fit(list, function() return false end), "+4", "none fit")
eq(Agenda.fit({ detail = "x" }, function() return false end), "x", "a plain detail as it is")
-- The cursor and the scroll.
local function b(...) return table.concat({ Agenda.bound(...) }, ",") end
eq(b(0, 3, 2, 5), "0,0", "no rows")
eq(b(5, 4, 0, 5), "4,0", "five rows fit")
eq(b(6, 5, 0, 5), "5,1", "the sixth scrolls one")
eq(b(20, 2, 10, 5), "2,2", "the cursor above the scroll pulls it up")
eq(b(20, 99, 0, 5), "19,15", "the cursor past the end stops at the last")
eq(b(3, 2, 7, 5), "2,0", "a stale scroll comes back")

eq(#Agenda.dayCare({ pokemon = { EEVEE = { name = "Eevee" } } },
  { man = { mon = { species = "EEVEE", level = 5, experience = 0 } }, lady = {} }), 1, "one mon at the Day-Care")
eq(Agenda.width("Pokémon"), 7, "é is one tile")
eq(Agenda.spriteName("SPRITE_LT_SURGE"), "Lt Surge", "a sprite's name")
eq(Agenda.rematchName("ENGINE_JOEY_READY_FOR_REMATCH"), "Joey", "a rematch flag's name")
eq(Agenda.rematchName("ENGINE_YANMA_SWARM"), nil, "not a rematch flag")
-- The phone list's PR 1: a "Gifts:" row from the ENGINE_*_HAS_* flags.
eq(Agenda.giftName("ENGINE_BEVERLY_HAS_NUGGET"), "Beverly", "a gift flag's name")
eq(Agenda.giftName("ENGINE_WADE_HAS_ITEM"), "Wade", "a gift flag with no item named")
eq(Agenda.giftName("ENGINE_DAY_CARE_MAN_HAS_EGG"), nil, "the Day-Care's egg is not a phone gift")
eq(Agenda.giftName("ENGINE_JOEY_READY_FOR_REMATCH"), nil, "a rematch is not a gift")
local gifts = Agenda.rows({ rematch = { "Joey" }, gifts = { "Beverly", "Dana" }, giftMap = "NATIONAL_PARK" }, "you")
eq(texts(gifts), "Rematch: Joey|Gifts: Beverly, Dana", "the gifts under the rematches")
eq(gifts[2].icon, "present", "with the phone's present")
eq(gifts[2].map, "NATIONAL_PARK", "and the first one's place")
eq(Agenda.contactMap("ENGINE_JOEY_READY_FOR_REMATCH", { { member = "JOEY1", map = "ROUTE_30" } }), "ROUTE_30",
  "a flag's contact's map")
eq(Agenda.contactMap("ENGINE_YANMA_SWARM", { { member = "JOEY1", map = "ROUTE_30" } }), nil, "not a contact's flag")
eq(#Agenda.ICON, 16, "a 16x16 icon")
for _, r in ipairs(Agenda.ICON) do check(#r == 16, "an icon row of 16") end

-- ------------------------------------------------------------ the Dojo
local scripts = {
  cb = { { op = "disappear" }, { op = "checkevent", event = 760 }, { op = "iftruefwd", script = "open" },
    { op = "endcallback" } },
  open = { { op = "readvar", var = 9 }, { op = "ifequalfwd", value = 1, script = "mon" },
    { op = "checktime", args = { 12 } }, { op = "iftruefwd", script = "sunNight" },
    { op = "variablesprite", sprite = 16 }, { op = "variablesprite", sprite = 27 }, { op = "endcallback" } },
  sunNight = { { op = "checkevent", event = 1489 }, { op = "iffalsefwd", script = "done" },
    { op = "variablesprite", sprite = 49 }, { op = "continue", script = "done" } },
  done = { { op = "endcallback" } },
  mon = { { op = "variablesprite", sprite = 11 }, { op = "endcallback" } },
}
local events = { [760] = true }
local function walk(weekday, bit)
  return table.concat(Agenda.dojoSprites(scripts, "cb", { weekday = weekday, periodBit = bit,
    event = function(id) return events[id] end }), " ")
end
eq(walk(0, 2), "16 27", "Sunday by day")
eq(walk(1, 2), "11", "Monday")
eq(walk(0, 4), "", "Sunday night without the event")
events[1489] = true
eq(walk(0, 8), "49", "Sunday evening with it")
events[760] = nil
eq(walk(0, 2), "", "closed before the League's rematch")

local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/maps.lua")
if f then
  f:close()
  local maps = dofile(root .. "/data/generated/maps.lua")
  maps = maps.maps or maps
  local real = dofile(root .. "/data/generated/scripts.lua")
  real = real.scripts or real
  local sprites = dofile(root .. "/data/generated/sprites.lua")
  local byIndex = {}
  for name, def in pairs(sprites) do if type(def) == "table" and def.index then byIndex[def.index] = name end end
  local key
  for _, cb in ipairs(maps.FIGHTING_DOJO.callbacks or {}) do
    if cb.callback == "MAPCALLBACK_OBJECTS" then key = cb.scriptKey end
  end
  check(key ~= nil, "the cache's Dojo has its objects callback")
  local seen, total = {}, 0
  for weekday = 0, 6 do
    for _, bit in ipairs({ 1, 2, 4, 8 }) do
      local list2 = Agenda.dojoSprites(real, key, { weekday = weekday, periodBit = bit, event = function() return true end })
      for _, idx in ipairs(list2) do
        local name = byIndex[idx]
        check(name ~= nil, "a sprite the cache names (" .. tostring(idx) .. ")")
        if name and not seen[name] then seen[name] = true total = total + 1 end
      end
    end
  end
  check(total >= 10, "the week's leaders at the Dojo (" .. total .. ")")
  check(seen.SPRITE_BLUE and seen.SPRITE_BROCK, "Brock and Blue among them")
  eq(#Agenda.dojoSprites(real, key, { weekday = 3, periodBit = 2, event = function() return false end }), 0,
    "the cache's Dojo is empty before it opens")
else
  print("no POKEPORT_POLISHED_CACHE: the cache's Dojo skipped")
end


-- ------------------------------------------------------------ the icons and the list
do
  local AgendaIcons = require("cart.runtime.ui.AgendaIcons")
  for name, art in pairs(AgendaIcons.ART) do
    eq(#art, 8, name .. ": eight rows")
    for _, r in ipairs(art) do eq(#r, 8, name .. ": a row of eight") end
    check(AgendaIcons.PAL[name] and AgendaIcons.PALETTES[AgendaIcons.PAL[name]], name .. " has a palette")
  end
  local Src = io.open("cart/runtime/ui/Agenda.lua"):read("*a")
  for _, f2 in ipairs({ "Alpha", "Wanderer", "Heist", "Cup", "CompletionPrizes", "RivalsFinale", "Garden", "GardenPen",
      "HouseDayCare", "Challenger", "HouseVisitors" }) do
    local fh = io.open("cart/runtime/" .. f2 .. ".lua")
    Src = Src .. fh:read("*a")
    fh:close()
  end
  -- Every icon a row names is drawn.
  for name in Src:gmatch('icon = "([%w_]+)"') do check(AgendaIcons.known(name), "an icon for " .. name) end
  for name in Src:gmatch('Agenda%.row%("([%w_]+)"') do check(AgendaIcons.known(name), "an icon for " .. name) end
  check(not AgendaIcons.known("nothing") and AgendaIcons.pixels("nothing")[1] ~= nil, "an unknown icon draws the note")
  local t = AgendaIcons.tilePixels("outbreak")
  check(t[1][1] == false and t[16][16] == false, "the tile's corners clear")
  eq(t[8][1], AgendaIcons.PALETTES.red[3], "the border in the mid colour")
  eq(t[3][3], AgendaIcons.PALETTES.red[2], "the inside in the light colour")
  eq(t[5][7], AgendaIcons.PALETTES.red[4], "the icon in it")

  local AgendaList = require("cart.runtime.ui.AgendaList")
  local laid = AgendaList.rows({
    { icon = "swords", title = "Rematch", count = 7,
      names = { "Anthony", "Beverly", "Gaven", "Jose", "Reena", "Ralph", "Tiffany" } },
    { icon = "star", title = "Trainers", detail = "Today's mission", progress = { 2, 5 } },
    { icon = "contest", title = "Bug Contest", detail = "National Park", done = true },
    { icon = "note", title = "A title far too long for the row" },
    { icon = "egg", title = "Day-Care" }, { icon = "egg", title = "Sixth" } }, 0)
  eq(#laid, AgendaList.ROWS, "five rows in view")
  check(laid[1].detail:find("%+%d+$"), "a long list ends in +N: " .. laid[1].detail)
  local SmallFont = require("cart.runtime.ui.SmallFont")
  for i, r in ipairs(laid) do
    local room = AgendaList.RIGHT + 1 - AgendaList.TEXT_X
    check(SmallFont.width(r.detail) <= room, "row " .. i .. "'s detail fits")
    local used = 8 * Agenda.width(r.title) + (r.mark and r.mark.w + 2 or 0)
    check(used <= room, "row " .. i .. "'s title fits: " .. r.title)
  end
  local whole, isSmall = AgendaList.titleFor("Catch Electric types", 96)
  eq(whole, "Catch Electric types", "a long title is whole")
  check(isSmall, "in the small font")
  eq(select(2, AgendaList.titleFor("Rematch", 96)), false, "a short one in the game's")
  eq(laid[1].mark.kind, "count", "a count at the right")
  eq(laid[2].mark.text, "2/5", "a progress")
  eq(laid[3].mark.kind, "tick", "a tick on a done row")
  check(laid[3].done, "greyed")
  eq(laid[4].mark, nil, "no mark")
  check(AgendaList.rowY(AgendaList.ROWS) + AgendaList.ROW_H <= AgendaList.BOTTOM, "the last row inside the box")
  local pages = AgendaList.pages({ "today", "you" }, 2)
  check(not pages[1].on and pages[2].on, "the open page marked")
  check(pages[#pages].x + pages[#pages].w <= 158, "the names fit the strip")
  local three = AgendaList.pages({ "today", "you", "week" }, 1)
  check(three[3].x + three[3].w <= 158, "three names fit the strip too")
end

-- ------------------------------------------------------------ the week
-- 2026-11-17 (pokegear-agenda-plan.md, PR 2): AgendaWeek's table, behind
-- its checks, and the Week page's layout.
do
  local AgendaWeek = require("cart.runtime.AgendaWeek")
  local function titles(lines)
    local out = {}
    for i, l in ipairs(lines) do out[i] = l.title end
    return table.concat(out, ",")
  end
  -- Nothing open: the contest alone, on its three days.
  for w = 0, 6 do
    local want = (w == 2 or w == 4 or w == 6) and "Bug Contest" or ""
    eq(titles(AgendaWeek.day(w, {})), want, AgendaWeek.NAMES[w] .. " with nothing open")
  end
  eq(titles(AgendaWeek.day(1)), "", "no ctx at all")
  -- Everything open.
  local all = { event = function() return true end, key = function() return true end,
    visited = function() return true end, hof = true, cupOpen = true,
    contacts = { { name = "Joey", map = "ROUTE_30", weekday = 1, period = "day" },
      { name = "Dana", map = "ROUTE_38", weekday = 4, period = "nite", place = "Route 38" } },
    dojo = function(w) return w == 3 and { "Brock", "Misty" } or {} end,
    place = function(map) return map == "ROUTE_40" and "Route 40" or map end }
  local want = {
    [0] = "Sunny,Herbs,Barber,Dept. Store,Ship",
    [1] = "Monica,Clefairy,Sale,Rival,Ship,Joey",
    [2] = "Bug Contest,Tuscany,Barber,Lyra,Rival",
    [3] = "Wesley,Barber,Rival,Ship,Dojo",
    [4] = "Bug Contest,Arthur,Barber,Lyra,Rival,Dana",
    [5] = "Frieda,Lapras,Barber,Rival,Ship",
    [6] = "Bug Contest,Santos,Herbs,Barber,Lyra,Rival,Weekly Cup",
  }
  for w = 0, 6 do eq(titles(AgendaWeek.day(w, all)), want[w], AgendaWeek.NAMES[w] .. " with everything open") end
  local mon = AgendaWeek.day(1, all)
  eq(AgendaWeek.detail(mon[1]), "Route 40", "a place named by ctx.place")
  eq(AgendaWeek.detail(mon[2]), "night", "a raw map id is no place; the period")
  eq(AgendaWeek.detail(mon[#mon]), "day", "a contact's period")
  local thu = AgendaWeek.day(4, all)
  eq(AgendaWeek.detail(thu[#thu]), "Route 38 - night", "a contact's own place")
  eq(AgendaWeek.detail(AgendaWeek.day(3, all)[5]), "Brock, Misty", "the Dojo's names")
  eq(AgendaWeek.detail(AgendaWeek.day(6, all)[7]), "Last day", "the Cup's last day")
  eq(AgendaWeek.day(6, all)[7].map, "INDIGO_PLATEAU_POKECENTER_1F", "the Cup's map")
  -- One check alone opens one thing.
  local only = { event = function(id) return id == AgendaWeek.EVENTS.EVENT_MET_MONICA_OF_MONDAY end }
  eq(titles(AgendaWeek.day(1, only)), "Monica", "Monica once met, alone")
  local mtMoon = AgendaWeek.EVENTS.EVENT_BEAT_RIVAL_IN_MT_MOON
  eq(titles(AgendaWeek.day(2, { event = function(id) return id == mtMoon end })), "Bug Contest",
    "the Den's rival waits for the egg")
  -- The dots.
  local dots = AgendaWeek.dots(all)
  eq(dots[1], AgendaWeek.MAX_DOTS, "the dots stop at four")
  eq(AgendaWeek.dots({})[2], 1, "one dot for the contest")
  eq(AgendaWeek.dots({})[1], 0, "none on an empty day")
  -- The days' names and the distance.
  eq(AgendaWeek.when(3, 3), "Today", "today")
  eq(AgendaWeek.when(6, 0), "Tomorrow", "Saturday to Sunday")
  eq(AgendaWeek.when(4, 1), "In 4 days", "the week ahead")
  eq(AgendaWeek.slot(1), 1, "Monday first")
  eq(AgendaWeek.slot(0), 7, "Sunday last")
  -- Every entry's icon is drawn.
  local AgendaIcons = require("cart.runtime.ui.AgendaIcons")
  for _, e in ipairs(AgendaWeek.ENTRIES) do check(AgendaIcons.known(e.icon), e.id .. "'s icon is drawn") end
  for _, name in ipairs({ "phone", "dojo", "cup" }) do check(AgendaIcons.known(name), name .. " is drawn") end
  -- The page.
  local week = Agenda.week(3, 6, all)
  eq(week.name, "Saturday", "the chosen day's name")
  eq(week.when, "In 3 days", "and how far")
  eq(week.lines[1].detail, "Nat. Park", "the contest's short place")
  eq(week.lines[2].detail, "BLACKTHORN_CITY" == week.lines[2].map and "" or "?", "the raw map id is not shown")
  local AgendaList = require("cart.runtime.ui.AgendaList")
  local cells = AgendaList.cells(week)
  eq(#cells, 7, "seven cells")
  eq(cells[1].text, "Mo", "Monday first")
  check(cells[3].today and cells[6].chosen, "today and the chosen day marked")
  check(cells[7].x + AgendaList.CELL_W <= AgendaList.RIGHT + 1, "the cells inside the box")
  local SmallFont = require("cart.runtime.ui.SmallFont")
  local room = AgendaList.RIGHT - AgendaList.LINE_X + 1
  for _, l in ipairs({ { title = "Bug Contest", detail = "National Park" },
    { title = "Dojo", detail = "Brock, Misty, Blue, Lt Surge" },
    { title = "A very long contact name", detail = "Route 38 - night" } }) do
    local laid = AgendaList.weekLine(l)
    local used = 8 * Agenda.width(laid.title) - 1 + (laid.detail ~= "" and 3 + SmallFont.width(laid.detail) or 0)
    check(used <= room, "a week line fits: " .. laid.title .. " / " .. laid.detail)
  end
  -- Every entry's line whole with its place (the landmark's name, or its
  -- own short one) and period.
  local names = { NATIONAL_PARK = "National Park", ROUTE_40 = "Route 40", ROUTE_29 = "Route 29",
    LAKE_OF_RAGE = "Lake of Rage", ROUTE_36 = "Route 36", ROUTE_32 = "Route 32", BLACKTHORN_CITY = "Blackthorn City",
    ROUTE_37 = "Route 37", UNION_CAVE_B2F = "Union Cave", MOUNT_MOON_SQUARE = "Mt. Moon",
    GOLDENROD_UNDERGROUND = "Goldenrod City", GOLDENROD_DEPT_STORE_5F = "Goldenrod City",
    INDIGO_PLATEAU_POKECENTER_1F = "Indigo Plateau", DRAGONS_DEN_B1F = "Dragon's Den", OLIVINE_PORT = "Olivine City",
    VERMILION_PORT = "Vermilion City" }
  for _, e in ipairs(AgendaWeek.ENTRIES) do
    local line = { title = e.title, detail = AgendaWeek.detail({ place = e.where or names[e.map], period = e.period }) }
    local laid = AgendaList.weekLine(line)
    eq(laid.title .. " / " .. laid.detail, line.title .. " / " .. line.detail, e.id .. "'s line whole")
  end
  eq(#AgendaList.weekLines(AgendaWeek.day(6, all), 0), AgendaList.WEEK_ROWS, "six lines in view")
  check(AgendaList.WEEK_Y + AgendaList.WEEK_ROWS * AgendaList.WEEK_ROW_H <= AgendaList.BOTTOM, "inside the box")
end

-- With the cache: each entry's weekdays are the ones its map's scripts
-- send one way at a `readvar VAR_WEEKDAY`.
if root and io.open(root .. "/data/generated/scripts.lua") then
  local AgendaWeek = require("cart.runtime.AgendaWeek")
  local maps = dofile(root .. "/data/generated/maps.lua")
  maps = maps.maps or maps
  local sc = dofile(root .. "/data/generated/scripts.lua")
  sc = sc.scripts or sc
  local VAR_WEEKDAY = 9
  local function reachable(def)
    local seen, todo = {}, {}
    local function push(k)
      if k and sc[k] and not seen[k] then
        seen[k] = true
        todo[#todo + 1] = k
      end
    end
    for _, cb in ipairs(def.callbacks or {}) do push(cb.scriptKey) end
    for _, objs in ipairs({ def.objects or {}, def.coordEvents or {}, def.bgEvents or {} }) do
      for _, o in ipairs(objs) do push(o.scriptKey) end
    end
    while #todo > 0 do
      for _, cmd in ipairs(sc[table.remove(todo)]) do push(cmd.script) end
    end
    return seen
  end
  -- The weekday groups ("2,4,6") each branch chain after a readvar sends
  -- one way.
  local function groups(def)
    local out = {}
    for k in pairs(reachable(def)) do
      local ops = sc[k]
      for i, cmd in ipairs(ops) do
        if cmd.op == "readvar" and cmd.var == VAR_WEEKDAY then
          local by = {}
          for w = 0, 6 do
            local target = "fall"
            for j = i + 1, #ops do
              local d = ops[j]
              local hit
              if d.op == "ifequal" or d.op == "ifequalfwd" then hit = w == d.value
              elseif d.op == "ifnotequal" or d.op == "ifnotequalfwd" then hit = w ~= d.value
              else break end
              if hit then
                target = tostring(d.script or d.std or "std")
                break
              end
            end
            by[target] = by[target] or {}
            table.insert(by[target], w)
          end
          for _, ws in pairs(by) do out[table.concat(ws, ",")] = true end
        end
      end
    end
    return out
  end
  for _, e in ipairs(AgendaWeek.ENTRIES) do
    local m = e.test or e.map
    check(maps[m] ~= nil, e.id .. "'s map is in the cache (" .. m .. ")")
    local days = {}
    for _, d in ipairs(e.days) do days[#days + 1] = d end
    table.sort(days)
    check(groups(maps[m] or {})[table.concat(days, ",")], e.id .. "'s days are the script's (" .. m .. ")")
  end
else
  print("no POKEPORT_POLISHED_CACHE: the week against the scripts skipped")
end

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
