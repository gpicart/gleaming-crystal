-- The Pokegear's AGENDA card.
--
-- Not Polished's.  A fifth card after RADIO, owned with the Pokegear, that
-- reads what is on today.  Since 2026-11-17 (docs/dev/pokegear-agenda-plan.md)
-- it is a list like the phone's (ui/AgendaList.lua): a head with the
-- weekday, the clock, the period and one more fact, then rows of an icon
-- (ui/AgendaIcons.lua), a title and a detail in the small font, with a
-- tick, a count or a progress bar at the right.  Two pages:
--
--   Today   the head's fact is the Lucky Number; the Bug Contest, the
--           outbreak (once Oak told it), the weather (one row a kind), the
--           Underground market, then the sources' rows (the alpha, the
--           wanderer, the Rockets, the Cup)
--   You     the head's fact is how many rows are left to do; the Dojo (its
--           objects callback, FightingDojo.asm, walked with today's weekday,
--           the period and the save's events), the phone's rematches and
--           gifts (ENGINE_*_READY_FOR_REMATCH, ENGINE_*_HAS_*; PhoneBook.lua),
--           the gym rematches left after Red, the sources' rows (the garden,
--           the honey tree, the house, the challenger, the visitors, Elm's
--           prizes, the summit), the daily missions one row each, the
--           Mystery Gift, the Day-Care
--
-- Up and down move the cursor, A on a row with a place opens the map card
-- there, SELECT switches ALL and TO DO (Agenda.filter).  Left goes back to
-- the RADIO (or the card before it) from Today, B leaves; right on the
-- RADIO, and on any card whose right finds nothing after it, comes here.
-- The strip's icon is the cart's, a calendar of the strip's style, made at
-- load in four greys and loaded at BG $45 (free between TownMapGFX and
-- PokegearGFX).
--
-- Mechanisms: Pokegear.visibleCards, Pokegear.switchCard and the cart's
-- update and drawPanel patches (ui/Pokegear.lua).
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.Agenda"):gsub("ui%.Agenda$", "")

local Agenda = {}

Agenda.ICON_TILE = 0x45
Agenda.WEATHER = { rain = "Rain", sun = "Sun", hail = "Hail" }
Agenda.CARD = { id = "agenda", label = "Agenda", cartAgenda = true }

-- The icon, 16x16: ' ' white, '.' light, '+' dark, '#' black (the strip's
-- other icons' frame and shading).
Agenda.ICON = {
  "................",
  ".              .",
  ". ............+.",
  ". ...#....#...+.",
  ". .##########.+.",
  ". .#        #.+.",
  ". .##########.+.",
  ". .#        #.+.",
  ". .# + + + +#.+.",
  ". .#        #.+.",
  ". .# + + ## #.+.",
  ". .#     ## #.+.",
  ". .##########.+.",
  ". ............+.",
  ". +++++++++++++.",
  "................",
}
Agenda.SHADES = { [" "] = 1, ["."] = 170 / 255, ["+"] = 85 / 255, ["#"] = 0 }

-- The width in tiles of a UTF-8 string (é is one tile).
function Agenda.width(text)
  local n = 0
  for i = 1, #text do
    local b = text:byte(i)
    if b < 0x80 or b >= 0xc0 then n = n + 1 end
  end
  return n
end

-- ------------------------------------------------------------ the rows
--
-- 2026-11-17 (docs/dev/pokegear-agenda-plan.md, PR 1): a row is a
-- record, drawn as the phone's list draws a contact:
--
--   { icon = "outbreak",          -- AgendaIcons' name ("note" if unknown)
--     title = "Outbreak",         -- the game's font
--     detail = "Yanma - Route 35",-- the small font, under the title
--     names = { ... },            -- optional: the detail as a list, cut
--                                 -- to the room with "+N" (Agenda.fit)
--     map = "ROUTE_35",           -- optional: A opens the map card there
--     done = false,               -- optional: done for today (a tick)
--     count = 4,                  -- optional: a number at the right
--     progress = { 2, 5 } }       -- optional: "2/5" over a bar
--
-- Agenda.text(row) is the old one-line form for the log the drivers read.

-- Three pages, turned with left and right; WORLD became Today.
Agenda.PAGES = { "today", "you", "week" }
Agenda.PAGE_TITLE = { today = "Today", you = "You", week = "Week" }

function Agenda.row(icon, title, detail, extra)
  local r = { icon = icon, title = title, detail = detail }
  for k, v in pairs(extra or {}) do r[k] = v end
  return r
end

-- A source's string row ("Garden: 2 ripe") as a record: the text before
-- the colon is the title, the rest the detail; a mod's row is not lost.
function Agenda.coerce(row)
  if type(row) == "table" then return row end
  if type(row) ~= "string" or row == "" then return nil end
  local title, detail = row:match("^%s*([^:]-):%s*(.+)$")
  if title and title ~= "" then return Agenda.row("note", title, detail) end
  return Agenda.row("note", (row:gsub("^%s+", "")))
end

-- The detail as one string: the names joined, or the detail.
function Agenda.detail(row)
  if type(row.names) == "table" and #row.names > 0 then return table.concat(row.names, ", ") end
  return row.detail
end

-- The detail that fits: `fits(text)` answers whether a text fits the row;
-- a list drops names from the end into "+N".
function Agenda.fit(row, fits)
  local names = row.names
  if type(names) ~= "table" or #names == 0 then return row.detail end
  for shown = #names, 1, -1 do
    local text = table.concat(names, ", ", 1, shown)
    if shown < #names then text = text .. " +" .. (#names - shown) end
    if fits(text) then return text end
  end
  return "+" .. #names
end

-- The one-line form: "Outbreak: Yanma - Route 35", "Trainers 2/5".
function Agenda.text(row)
  row = Agenda.coerce(row)
  if not row then return "" end
  local out = tostring(row.title or "")
  local detail = Agenda.detail(row)
  if detail and detail ~= "" then out = out .. ": " .. detail end
  if row.progress then out = out .. (" %d/%d"):format(row.progress[1], row.progress[2]) end
  if row.count and not (detail and detail ~= "") then out = out .. " " .. row.count end
  if row.done then out = out .. " " .. Agenda.STAR end
  return out
end

-- SELECT switches ALL and TO DO, kept in the save
-- (save.gleamingAgenda.filter).  TO DO hides the rows marked done.
Agenda.FILTERS = { "all", "todo" }
Agenda.FILTER_TITLE = { all = "All", todo = "To do" }
Agenda.KEY = "gleamingAgenda"
-- The log's mark for a row done today.
Agenda.STAR = "★"

function Agenda.filter(save)
  local rec = type(save) == "table" and type(save[Agenda.KEY]) == "table" and save[Agenda.KEY] or nil
  return rec and rec.filter == "todo" and "todo" or "all"
end

function Agenda.toggle(save)
  if type(save) ~= "table" then return "all" end
  local next_ = Agenda.filter(save) == "todo" and "all" or "todo"
  if type(save[Agenda.KEY]) ~= "table" then save[Agenda.KEY] = {} end
  save[Agenda.KEY].filter = next_
  return next_
end

-- Where a built-in row's A goes.
Agenda.MAPS = { contest = "NATIONAL_PARK", dojo = "FIGHTING_DOJO", market = "GOLDENROD_UNDERGROUND",
  dayCare = "ROUTE_34" }

-- The weather rows: one a kind, the places as the list.
local function weatherRows(list)
  local out, byKind = {}, {}
  for _, w in ipairs(list or {}) do
    local r = byKind[w.weather]
    if not r then
      r = Agenda.row(w.weather, Agenda.WEATHER[w.weather] or tostring(w.weather), nil, { names = {}, map = w.map })
      byKind[w.weather] = r
      out[#out + 1] = r
    end
    r.names[#r.names + 1] = w.place
  end
  return out
end

-- The records for `info` on `page` ("today", the default, or "you").
-- `info` (Agenda.gather):
-- { weekday, time, period, lucky (number or false), contest, dojo = {...},
--   rematch = {...}, gymsLeft (number or nil), outbreak = { name, place,
--   map } or "pending" or nil, egg, missions = { { label, p, n, done,
--   map } }, weather = { { weather, place, map } }, market = {...},
--   gift ("waiting", "taken" or nil), dayCare = { { name, grown } },
--   todayExtra, youExtra (the sources' rows) }
function Agenda.rows(info, page, filter)
  page = page == "world" and "today" or page or "today"
  local out = {}
  local function add(r)
    r = Agenda.coerce(r)
    if r and not (filter == "todo" and r.done) then out[#out + 1] = r end
  end
  if page == "you" then
    if info.dojo and #info.dojo > 0 then
      add(Agenda.row("dojo", "Dojo", nil, { names = info.dojo, map = Agenda.MAPS.dojo }))
    end
    if info.rematch and #info.rematch > 0 then
      add(Agenda.row("swords", "Rematch", nil, { names = info.rematch, count = #info.rematch,
        map = info.rematchMap }))
    end
    if info.gifts and #info.gifts > 0 then
      add(Agenda.row("present", "Gifts", nil, { names = info.gifts, count = #info.gifts, map = info.giftMap }))
    end
    if info.gymsLeft then
      add(Agenda.row("gym", "Gym leaders", info.gymsLeft == 0 and "All fought today"
        or "Rematches left today", { count = info.gymsLeft > 0 and info.gymsLeft or nil,
        done = info.gymsLeft == 0, map = info.gymMap }))
    end
    for _, r in ipairs(info.youExtra or {}) do add(r) end
    for _, m in ipairs(info.missions or {}) do
      add(Agenda.row("star", m.label, m.done and "Done" or "Today's mission",
        { progress = { math.min(m.p or 0, m.n or 0), m.n or 0 }, done = m.done or nil, map = m.map }))
    end
    if info.gift then
      add(Agenda.row("present", "Mystery Gift", info.gift == "taken" and "Taken today" or "Waiting at a PC",
        { done = info.gift == "taken" or nil }))
    end
    for _, mon in ipairs(info.dayCare or {}) do
      add(Agenda.row("daycare", "Day-Care", ("%s +%d"):format(mon.name, mon.grown or 0), { map = Agenda.MAPS.dayCare }))
    end
    if info.egg then add(Agenda.row("egg", "Day-Care", "An egg!", { map = Agenda.MAPS.dayCare })) end
    return out
  end
  if info.contest then add(Agenda.row("contest", "Bug Contest", "National Park", { map = Agenda.MAPS.contest })) end
  if info.outbreak == "pending" then
    add(Agenda.row("outbreak", "Outbreak", "Listen to Oak's show"))
  elseif type(info.outbreak) == "table" then
    add(Agenda.row("outbreak", "Outbreak", info.outbreak.name .. " - " .. info.outbreak.place,
      { map = info.outbreak.map }))
  end
  for _, r in ipairs(weatherRows(info.weather)) do add(r) end
  if info.market and #info.market > 0 then
    add(Agenda.row("market", "Market", nil, { names = info.market, map = Agenda.MAPS.market }))
  end
  for _, r in ipairs(info.todayExtra or {}) do add(r) end
  return out
end

-- The head over the rows: the weekday and the clock in the game's font,
-- the period and one more fact in the small font (the Lucky Number on
-- Today, how many rows are still to do on You).  `rows` are the page's
-- rows with ALL.
function Agenda.head(info, page, rows)
  local note
  if page == "you" then
    local left = 0
    for _, r in ipairs(rows or {}) do if not r.done then left = left + 1 end end
    note = left == 0 and "All done" or ("%d to do"):format(left)
  elseif info.lucky ~= nil then
    note = info.lucky and ("Lucky No. %05d"):format(info.lucky) or "Lucky No. not yet"
  end
  return { weekday = info.weekday, time = info.time, period = info.period, note = note }
end

-- The cursor and the first row shown for `count` rows, `visible` at a
-- time: the cursor inside the rows, the scroll keeping it in view.
function Agenda.bound(count, cursor, scroll, visible)
  if count <= 0 then return 0, 0 end
  cursor = math.max(0, math.min(cursor or 0, count - 1))
  scroll = math.max(0, math.min(scroll or 0, count - visible))
  if cursor < scroll then scroll = cursor end
  if cursor >= scroll + visible then scroll = cursor - visible + 1 end
  return cursor, math.max(0, scroll)
end
-- ------------------------------------------------------------ the Dojo

-- The sprites the Fighting Dojo's objects callback shows: the lists from
-- `key` walked as the VM would with env = { weekday (0 = Sunday), periodBit
-- (MORN 1, DAY 2, NITE 4, EVE 8), event(id) -> bool }.  Returns the sprite
-- indices in order.
function Agenda.dojoSprites(scripts, key, env)
  local out, var = {}, 0
  local steps = 0
  local list, i = scripts[key], 1
  while type(list) == "table" and steps < 500 do
    steps = steps + 1
    local cmd = list[i]
    if not cmd then break end
    local op = cmd.op
    local jump
    if op == "readvar" then
      var = env.weekday or 0
    elseif op == "checkevent" then
      var = env.event(cmd.event) and 1 or 0
    elseif op == "checktime" then
      local mask = cmd.args and cmd.args[1] or cmd.time or 0
      local bit = env.periodBit or 0
      var = (bit ~= 0 and math.floor(mask / bit) % 2 == 1) and 1 or 0
    elseif op == "ifequal" or op == "ifequalfwd" then
      if var == cmd.value then jump = cmd.script end
    elseif op == "ifnotequal" or op == "ifnotequalfwd" then
      if var ~= cmd.value then jump = cmd.script end
    elseif op == "iftrue" or op == "iftruefwd" then
      if var ~= 0 then jump = cmd.script end
    elseif op == "iffalse" or op == "iffalsefwd" then
      if var == 0 then jump = cmd.script end
    elseif op == "sjump" or op == "sjumpfwd" or op == "continue" then
      jump = cmd.script
    elseif op == "variablesprite" then
      out[#out + 1] = cmd.sprite
    elseif op == "endcallback" or op == "end" or op == "return" then
      break
    end
    if jump then
      list, i = scripts[jump], 1
    else
      i = i + 1
    end
  end
  return out
end

-- "SPRITE_LT_SURGE" -> "Lt Surge".
function Agenda.spriteName(name)
  local words = {}
  for w in tostring(name or ""):gsub("^SPRITE_", ""):gmatch("[^_]+") do
    words[#words + 1] = w:sub(1, 1) .. w:sub(2):lower()
  end
  return table.concat(words, " ")
end

-- "ENGINE_JOEY_READY_FOR_REMATCH" -> "Joey".
function Agenda.rematchName(flag)
  local p = require(ROOT .. "PhoneBook").parse(flag)
  return p and p.kind == "rematch" and Agenda.spriteName(p.who) or nil
end

-- "ENGINE_BEVERLY_HAS_NUGGET" -> "Beverly".
function Agenda.giftName(flag)
  local p = require(ROOT .. "PhoneBook").parse(flag)
  return p and p.kind == "item" and Agenda.spriteName(p.who) or nil
end

-- ------------------------------------------------------------ the game

Agenda.state = { dojoKey = nil, spriteNames = nil, rematchFlags = nil, giftFlags = nil, period = nil }

-- The map of the phone contact a flag names ("ENGINE_JOEY_..." -> Joey's
-- route), from the engine's contact table (read each time: the engine
-- builds it anew when the mods load); nil when none.
function Agenda.contactMap(flag, contacts)
  if contacts == nil then
    local ok, Phone = pcall(require, "src.core.gen2.Phone")
    contacts = ok and Phone.CONTACTS or {}
  end
  local PhoneBook = require(ROOT .. "PhoneBook")
  local p = PhoneBook.parse(flag)
  if not p then return nil end
  for _, contact in pairs(contacts or {}) do
    if type(contact) == "table" and PhoneBook.key(contact) == p.who and contact.map then return contact.map end
  end
  return nil
end

local function safe(f, ...)
  local ok, v = pcall(f, ...)
  if ok then return v end
  return nil
end

-- A map's landmark name ("Route 32"), from the radio's tables, or the id.
function Agenda.placeName(rd, mapId)
  local mark = rd and rd.mapLandmark and rd.mapLandmark[mapId]
  local entry = mark ~= nil and rd.landmarks and rd.landmarks[mark]
  if entry and entry.name then return (tostring(entry.name):gsub("\n", " ")) end
  return mapId
end

Agenda.sources = {}

-- The Day-Care's two Pokemon: { { name, grown } }, the man's first (the
-- levels grown since the deposit, as the withdraw price counts them).
function Agenda.dayCare(data, dc)
  local out = {}
  if type(dc) ~= "table" then return out end
  local okB, Breeding = pcall(require, "src.core.gen2.Breeding")
  for _, side in ipairs({ "man", "lady" }) do
    local slot = type(dc[side]) == "table" and dc[side]
    local mon = slot and slot.mon
    if type(mon) == "table" and mon.species then
      local grown = 0
      if okB and Breeding.levelGrowth then
        local ok, _, _, g = pcall(Breeding.levelGrowth, data, slot)
        if ok and g then grown = g end
      end
      local def = data and data.pokemon and data.pokemon[mon.species]
      out[#out + 1] = { name = (def and def.name) or tostring(mon.species), grown = grown }
    end
  end
  return out
end

-- The gather steps, one per card section.  Each reads `k` (gear, save,
-- world, data, day) and fills `info`.
local GATHER = {}

-- The clock, the lucky number and the contest.
function GATHER.today(info, k, view)
  local clock = view and view.clock
  if clock then
    info.weekday = clock.weekdayName
    info.time = clock.time
    info.period = clock.periodName
  end
  local BugContest = require("src.core.gen2.BugContest")
  local save = k.save
  info.lucky = (save.polishedLuckyDay == k.day and save.luckyNumber ~= nil) and tonumber(save.luckyNumber) or false
  info.contest = safe(BugContest.isContestDay) and true or false
end

-- Who trains at the dojo today.
function GATHER.dojo(info, k)
  local s, data, world = Agenda.state, k.data, k.world
  if not (s.dojoKey and data and data.gen2Scripts and world and world.events) then return end
  local BugContest = require("src.core.gen2.BugContest")
  local bits = { MORN = 1, DAY = 2, NITE = 4, EVE = 8 }
  local period = s.period and s.period(world) or "DAY"
  local sprites = Agenda.dojoSprites(data.gen2Scripts, s.dojoKey, {
    weekday = BugContest.weekday(), periodBit = bits[period] or 0,
    event = function(id) return world.events:get(id) and true or false end,
  })
  info.dojo = {}
  for _, idx in ipairs(sprites) do
    local name = s.spriteNames and s.spriteNames[idx]
    if name then info.dojo[#info.dojo + 1] = Agenda.spriteName(name) end
  end
end

-- The rematches waiting, and the gym leaders not fought today.
function GATHER.rematches(info, k)
  local s, save, world = Agenda.state, k.save, k.world
  info.rematch = {}
  if s.rematchFlags and world and world.engineFlagId then
    local flags = save.engineFlags or {}
    for _, flag in ipairs(s.rematchFlags) do
      local id = safe(world.engineFlagId, world, flag)
      if id ~= nil and flags[id] == true then
        info.rematch[#info.rematch + 1] = Agenda.rematchName(flag)
        info.rematchMap = info.rematchMap or Agenda.contactMap(flag)
      end
    end
  end
  info.gifts = {}
  if s.giftFlags and world and world.engineFlagId then
    local flags = save.engineFlags or {}
    for _, flag in ipairs(s.giftFlags) do
      local id = safe(world.engineFlagId, world, flag)
      if id ~= nil and flags[id] == true then
        info.gifts[#info.gifts + 1] = Agenda.giftName(flag)
        info.giftMap = info.giftMap or Agenda.contactMap(flag)
      end
    end
  end
  local Rematches = require(ROOT .. "LeaderRematches")
  if Rematches.open(save) then
    local left = 0
    for _, row in ipairs(Rematches.LEADERS) do
      if not Rematches.foughtToday(save, row[1]) then
        left = left + 1
        info.gymMap = info.gymMap or row[2]
      end
    end
    info.gymsLeft = left
  end
end

-- Today's outbreak, once the radio told it.
function GATHER.outbreak(info, k)
  local Outbreaks = require(ROOT .. "Outbreaks")
  local save, data, gear = k.save, k.data, k.gear
  local o = Outbreaks.today(save)
  if not o then return end
  local rec = type(save[Outbreaks.KEY]) == "table" and save[Outbreaks.KEY] or {}
  if rec.told ~= o.day then
    info.outbreak = "pending"
    return
  end
  local def = data and data.pokemon and data.pokemon[o.met]
  local place = o.map
  local rd = gear.radioData and safe(gear.radioData, gear)
  local mark = rd and rd.mapLandmark and rd.mapLandmark[o.map]
  local entry = mark ~= nil and rd.landmarks and rd.landmarks[mark]
  if entry and entry.name then place = (tostring(entry.name):gsub("\n", " ")) end
  info.outbreak = { name = (def and def.name) or o.met, place = place, map = o.map }
end

-- The weather report and the missions.
function GATHER.weatherMissions(info, k)
  local DailyWeather = require(ROOT .. "DailyWeather")
  local ok, rows = pcall(DailyWeather.agenda, k.save)
  if ok and rows and #rows > 0 then
    local rd = k.gear.radioData and safe(k.gear.radioData, k.gear)
    info.weather = {}
    for _, r in ipairs(rows) do
      info.weather[#info.weather + 1] = { weather = r.weather, place = Agenda.placeName(rd, r.map), map = r.map }
    end
  end
  local Missions = require(ROOT .. "Missions")
  local okM, list = pcall(Missions.agendaList, k.save, k.data)
  if okM and list then info.missions = list end
end

-- The underground market's stock, once the Radio Tower is cleared.
function GATHER.market(info, k)
  local Market = require(ROOT .. "UndergroundMarket")
  local world, data = k.world, k.data
  local open = world and world.events and safe(world.events.get, world.events, Market.EVENT_CLEARED_RADIO_TOWER)
  if not open then return end
  local ok, rows = pcall(Market.rowsFor, k.save, data, k.day)
  if ok and rows then
    info.market = {}
    for _, row in ipairs(rows) do
      local def = data.items and data.items[row.item]
      info.market[#info.market + 1] = (def and def.name) or tostring(row.item)
    end
  end
end

-- Later rows (the alpha, the wanderer, the challenger) through
-- Agenda.sources: function(save, data, gear) -> { today = {...}, you = {...} },
-- records (a string is made one, Agenda.coerce).  `world` is read as
-- `today` and the old `week` too, so an older mod's rows still show.
function GATHER.sources(info, k)
  info.todayExtra, info.youExtra = {}, {}
  local function push(into, list)
    for _, r in ipairs(type(list) == "table" and list or {}) do
      r = Agenda.coerce(r)
      if r then into[#into + 1] = r end
    end
  end
  for _, source in ipairs(Agenda.sources) do
    local ok, rows = pcall(source, k.save, k.data, k.gear)
    if ok and type(rows) == "table" then
      push(info.todayExtra, rows.today)
      push(info.todayExtra, rows.world)
      push(info.todayExtra, rows.week)
      push(info.youExtra, rows.you)
    end
  end
end

-- The info for a Pokegear `gear` (Agenda.rows' argument).
function Agenda.gather(gear, view)
  local game = gear.game
  local save = gear.save or (game and game.save) or {}
  local k = { gear = gear, save = save, world = game and game.world, data = game and game.data,
    day = require(ROOT .. "GameClock").today() }
  local info = {}
  GATHER.today(info, k, view)
  GATHER.dojo(info, k)
  GATHER.rematches(info, k)
  GATHER.outbreak(info, k)
  GATHER.weatherMissions(info, k)
  local dc = type(save.dayCare) == "table" and save.dayCare
  info.egg = dc and dc.hasEgg == true or false
  GATHER.market(info, k)
  -- The Pokemon left at the Day-Care and their levels.
  info.dayCare = Agenda.dayCare(k.data, dc)
  local Gift = require(ROOT .. "MysteryGift")
  local ok, waiting = pcall(Gift.waiting, save, k.day)
  if ok then info.gift = waiting and "waiting" or "taken" end
  GATHER.sources(info, k)
  return info
end

-- ------------------------------------------------------------ the week

-- The Week page's `ctx` (cart/runtime/AgendaWeek.lua) for a Pokegear
-- `gear`: the events, the bag, the places seen, the Hall of Fame, the Cup,
-- the Dojo by weekday (any period) and the landmarks' names.  `contacts`
-- the numbers held with a day of their own (Pokegear's state.weekContacts).
function Agenda.weekContext(gear, contacts)
  local game = gear.game
  local save = gear.save or (game and game.save) or {}
  local world, data = game and game.world, game and game.data
  local rd = gear.radioData and safe(gear.radioData, gear)
  local Items = require(ROOT .. "Items")
  local Visited = require(ROOT .. "Visited")
  local DailyObjects = require(ROOT .. "DailyObjects")
  local Cup = require(ROOT .. "Cup")
  local function event(id)
    return world and world.events and safe(world.events.get, world.events, id) and true or false
  end
  local s = Agenda.state
  return {
    event = event,
    key = function(item)
      local inv = save.inventory or {}
      return (tonumber(inv[Items.engineId(item)]) or tonumber(inv[item]) or 0) > 0
    end,
    visited = function(map) return Visited.has(save, map) end,
    hof = safe(DailyObjects.hofEntered, save) and true or false,
    cupOpen = safe(Cup.open, save) and true or false,
    contacts = contacts or {},
    dojo = function(weekday)
      if not (s.dojoKey and data and data.gen2Scripts) then return nil end
      local out, seen = {}, {}
      for _, bit in ipairs({ 1, 2, 4 }) do
        local ok, sprites = pcall(Agenda.dojoSprites, data.gen2Scripts, s.dojoKey,
          { weekday = weekday, periodBit = bit, event = event })
        for _, idx in ipairs(ok and sprites or {}) do
          local name = s.spriteNames and s.spriteNames[idx]
          if name and not seen[name] then
            seen[name] = true
            out[#out + 1] = Agenda.spriteName(name)
          end
        end
      end
      return out
    end,
    place = function(map) return Agenda.placeName(rd, map) end,
  }
end

-- The Week page: { today, chosen, name, when, dots, lines } for the
-- weekdays `today` and `chosen` (0 Sunday) and a context (weekContext).
function Agenda.week(today, chosen, ctx)
  local AgendaWeek = require(ROOT .. "AgendaWeek")
  chosen = chosen or today
  local lines = AgendaWeek.day(chosen, ctx)
  for _, l in ipairs(lines) do l.detail = AgendaWeek.detail(l) end
  return { today = today, chosen = chosen, name = AgendaWeek.NAMES[chosen], when = AgendaWeek.when(today, chosen),
    dots = AgendaWeek.dots(ctx), lines = lines }
end

-- The icon as a FileData of a 16x16 PNG (LOVE only).
function Agenda.iconFile()
  local data = love.image.newImageData(16, 16)
  for y = 1, 16 do
    local row = Agenda.ICON[y]
    for x = 1, 16 do
      local v = Agenda.SHADES[row:sub(x, x)] or 1
      data:setPixel(x - 1, y - 1, v, v, v, 1)
    end
  end
  return data:encode("png")
end

function Agenda.apply(_mod, cache, Log)
  local okM, maps = pcall(cache.data, cache, "maps")
  maps = okM and type(maps) == "table" and (maps.maps or maps) or {}
  local dojo = maps.FIGHTING_DOJO
  for _, cb in ipairs(dojo and dojo.callbacks or {}) do
    if cb.callback == "MAPCALLBACK_OBJECTS" then Agenda.state.dojoKey = cb.scriptKey end
  end
  local okS, sprites = pcall(cache.data, cache, "sprites")
  Agenda.state.spriteNames = {}
  for name, def in pairs(okS and type(sprites) == "table" and sprites or {}) do
    if type(def) == "table" and def.index then Agenda.state.spriteNames[def.index] = name end
  end
  local okC, constants = pcall(cache.data, cache, "constants")
  local order = okC and type(constants) == "table" and constants.engineFlagOrder or {}
  Agenda.state.rematchFlags = {}
  for _, name in ipairs(order) do
    if Agenda.rematchName(name) then Agenda.state.rematchFlags[#Agenda.state.rematchFlags + 1] = name end
  end
  Agenda.state.giftFlags = {}
  for _, name in ipairs(order) do
    if Agenda.giftName(name) then Agenda.state.giftFlags[#Agenda.state.giftFlags + 1] = name end
  end
  local MapPalettes = require(ROOT .. "MapPalettes")
  Agenda.state.period = function(world)
    return MapPalettes.clockDaytime(world and world.hour and world:hour() or nil)
  end
  if Log then
    Log.say("agenda: the Pokegear's fifth card (Dojo callback %s, %d rematch flags)",
      tostring(Agenda.state.dojoKey), #Agenda.state.rematchFlags)
  end
  return true
end

return Agenda
