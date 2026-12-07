-- Phase 7, PR 5c: Polished's Pokegear and its Fly screen
-- (docs/dev/phase7-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/pokegear.lua
--
-- 1. On Route 29 with every card: the clock (the home: its view, A
--    leaves), the map (the free cursor of docs/dev/pokegear-free-cursor-plan.md:
--    it starts on the player's square, moves a square a press, keeps a
--    route's name along its squares, empties over land, stops at the edge,
--    repeats when held; START on Ecruteak's stack), the phone, the radio
--    tuned to Oak's talk, B leaves.  Screenshots to compare with the ROM's
--    (PyBoy).
-- 2. A Pidgey with Fly and the Storm Badge: the map card's Fly sign over a
--    visited flypoint, none on the route beside it, and A on it flies there.
-- 3. The Fly screen from the party menu's path (World:openFlyMap): Polished's
--    flypoints (Union Cave is one), the free cursor starting on the
--    player's square, A over a place with no ring does nothing, B leaves.
-- 4. The phone list (docs/dev/pokegear-phone-plan.md): a book of nine
--    numbers with a rematch, an item and news waiting; six rows in view,
--    the marks, the scroll, a call from the seventh row (L.gearCall), the
--    text box only while it is up, Delete, and a book with every contact
--    (no limit).  The home's three counts against the phone's marks, the
--    You page's head and the map's icons.
-- 5. The SELECT page (PR 2): Joey's page with his rematch day, the team
--    his fight count names and its icons; down goes to the next number, B
--    back to the list on that row; Mom's page says what calling her does.
--
-- Stand-ins, all logged: the cards, the party, the badge and the visited
-- flypoints set by hand.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Screens = require("src.ui.Screens")
local Mon = require("src.battle.gen2.Mon")
local FieldMoves = require("src.world.gen2.FieldMoves")

return function(game)
  L.open("pokegear")
  L.U.wait(30)
  local PG
  for name, mod in pairs(package.loaded) do
    if type(name) == "string" and name:find("ui%.Pokegear$") and type(mod) == "table" and mod.layout then PG = mod end
  end
  L.check(PG and PG.state, "the cart's Pokegear is on")
  local save = game.save
  L.check(#FieldMoves.FLYPOINTS == 32, "Polished's 32 flypoints (%d)", #FieldMoves.FLYPOINTS)

  game.world:warpToMapId("ROUTE_29", 50, 8, "down")
  L.U.wait(80)
  local world = game.world
  save.pokegearFlags = { map = true, phone = true, radio = true }
  save.engineFlags = save.engineFlags or {}
  local visited = { SPAWN_NEW_BARK = true, SPAWN_CHERRYGROVE = true, SPAWN_VIOLET = true, SPAWN_UNION_CAVE = true }
  for _, row in ipairs(FieldMoves.FLYPOINTS) do
    if visited[row.spawn] then save.engineFlags[row.flag] = true end
  end
  L.say("stand-in: warped to Route 29, every card, New Bark/Cherrygrove/Violet/Union Cave visited")

  -- 1. The cards.
  local function open()
    return Screens.push(game, "Gen2Pokegear", {
      onClose = function() game.stack:pop() end,
      currentLandmark = world:currentLandmarkId(),
    })
  end
  local gear = open()
  L.U.wait(20)
  L.check(gear:card().id == "clock", "the clock first")
  L.U.shot(game, L.out .. "/pokegear-1-clock.png")
  -- The clock card as the home (docs/dev/pokegear-clock-plan.md).
  local GearHome = PG.state and require("mods.gleaming_crystal.runtime.ui.GearHome")
  local home = gear.polishedView.home
  L.check(home ~= nil, "the home's view")
  if home then
    L.say("home: %s", GearHome.line(home))
    local hour, minute = gear:clockParts()
    L.check(home.time == (GearHome.clockText(hour, minute)), "the clock (%s)", home.time)
    L.check(home.period == GearHome.period(hour), "the period (%s)", home.period)
    L.check(home.next.text:find(" in %d+h %d%dm$") and home.newDay:find("^%d+h %d%dm$"), "the countdowns")
    -- docs/dev/pokegear-app-plan.md: the dock, four buttons with
    -- every card, the cursor on the map the first time.
    L.check(#home.dock == 4, "four buttons with every card (%d)", #home.dock)
    L.check(home.cursor == "map", "the dock's cursor on the map the first time (%s)", tostring(home.cursor))
  end
  L.check(gear.polishedGbc:tile("bg", 0, 3) == PG.FRAME and gear.polishedGbc:tile("bg", 0, 12) ~= PG.FRAME,
    "the phone's box, no text box")
  L.U.tap(game, "left"); L.U.wait(6)
  L.check(gear.polishedDock == "map" and gear:card().id == "clock", "left on the map's button: stays, no wrap")
  L.U.tap(game, "right"); L.U.wait(6); L.U.tap(game, "right"); L.U.wait(6)
  L.check(gear.polishedDock == "radio" and gear:card().id == "clock", "right twice: the cursor on the radio")
  gear:drawPanel()
  L.U.shot(game, L.out .. "/pokegear-1e-home-dock.png")
  L.U.tap(game, "a"); L.U.wait(20)
  L.check(gear:card().id == "radio", "A on the radio's button: the radio card")
  L.U.tap(game, "b"); L.U.wait(20)
  L.check(game.stack:top() == gear and gear:card().id == "clock", "B on a card: back to the home")
  L.check(gear.polishedDock == "radio", "the dock's cursor on the radio (%s)", tostring(gear.polishedDock))
  L.U.tap(game, "left"); L.U.wait(6); L.U.tap(game, "left"); L.U.wait(6)
  L.U.tap(game, "a"); L.U.wait(20)
  L.check(gear:card().id == "map", "A on the map's button: the map card")
  L.U.tap(game, "b"); L.U.wait(20)
  L.check(game.stack:top() == gear and gear:card().id == "clock" and gear.polishedDock == "map",
    "B on the map: back to the home, on the map (%s)", tostring(gear.polishedDock))
  L.U.tap(game, "b"); L.U.wait(20)
  L.check(game.stack:top() ~= gear, "B on the home leaves")
  gear = open()
  L.U.wait(20)
  L.check(gear.polishedDock == "map", "the dock opens on the map again (%s)", tostring(gear.polishedDock))
  L.U.tap(game, "start"); L.U.wait(20)
  L.check(game.stack:top() ~= gear, "START leaves the home")
  gear = open()
  L.U.wait(20)
  -- The sky by the period: a Friday night and a Sunday evening (the
  -- screen's own clock pin, Pokegear:clockParts).
  gear.clock = { hour = 22, minute = 30, weekday = 6 }
  L.U.wait(4)
  gear:drawPanel()
  home = gear.polishedView.home
  L.check(home and home.body == "moon" and home.next.text == "Morning in 6h 30m" and home.newDay == "1h 30m",
    "22:30: the moon, morning in 6h 30m, a new day in 1h 30m")
  L.U.shot(game, L.out .. "/pokegear-1c-home-night.png")
  gear.clock = { hour = 18, minute = 15, weekday = 1 }
  L.U.wait(4)
  gear:drawPanel()
  home = gear.polishedView.home
  L.check(home and home.period == "EVE" and home.weekday == "Sunday", "18:15 on Sunday: the evening")
  L.U.shot(game, L.out .. "/pokegear-1d-home-evening.png")
  gear.clock = nil
  L.U.wait(4)
  L.check(L.gearOpen(game, gear, "map") and gear:mapLandmark().id == "ROUTE_29", "the dock: the map, on Route 29")
  L.U.shot(game, L.out .. "/pokegear-2-map.png")
  -- Phase 21, PR 4: the map card asks for the day's icons (weather.lua
  -- checks them one by one).
  gear:drawPanel()
  local icons = gear.polishedView and gear.polishedView.icons
  L.check(type(icons) == "table", "the map's day icons (%d)", icons and #icons or -1)
  -- docs/dev/pokegear-app-plan.md: no icon strip and no arrow, the
  -- title bar is drawn in pixels over the black; the place's name is in the
  -- bar under the map (pokegear-map-radio-plan.md).
  local screen = gear.polishedGbc
  L.check(screen:tile("bg", 0, 0) == PG.BLACK and screen:tile("bg", 8, 0) == PG.BLACK, "no icon strip on the map card")
  L.check(screen.oam[0] == nil or screen.oam[0].tile ~= 0x00, "no mode arrow on the map card")
  L.check(gear.polishedView.bar.name == "Route 29", "the bar names Route 29 (%s)", gear.polishedView.bar.name)
  -- The free cursor (docs/dev/pokegear-free-cursor-plan.md).
  local cells = PG.state.cellTable("johto")
  local function cellText() return ("%d,%d"):format(gear.mapCell.x, gear.mapCell.y) end
  local function homeText(key) local h = cells.home[key] return h and ("%d,%d"):format(h.x, h.y) or "none" end
  local function barName() gear:drawPanel() return gear.polishedView.bar.name end
  L.check(cellText() == homeText("ROUTE_29"), "the cursor starts on the player's square (%s)", cellText())
  local x0, y0 = gear.mapCell.x, gear.mapCell.y
  L.U.tap(game, "right"); L.U.wait(6)
  L.check(gear.mapCell.x == x0 + 1 and gear.mapCell.y == y0, "right: one square (%s)", cellText())
  L.check(barName() == "Route 29", "Route 29 on its next square too (%s)", barName())
  L.U.tap(game, "left"); L.U.wait(4); L.U.tap(game, "left"); L.U.wait(6)
  L.check(gear.mapCell.x == x0 - 1 and barName() == "Route 29", "and two to the left (%s, %s)", cellText(), barName())
  L.U.tap(game, "up"); L.U.wait(6)
  L.check(gear:mapLandmark() == nil and barName() == "", "up off the road: no place, an empty bar (%s)", barName())
  L.check(gear.polishedView.cursor ~= nil, "the cursor is drawn there all the same")
  L.U.shot(game, L.out .. "/pokegear-3-empty.png")
  -- Held, it repeats: the press, then after 16 frames.
  local before = gear.mapCell.x
  table.insert(game.input.pressQueue, "left")
  game.input.state.left = true
  L.U.wait(18)
  game.input.state.left = false
  L.U.wait(4)
  L.check(gear.mapCell.x == before - 2, "left held 18 frames: two squares (%d to %d)", before, gear.mapCell.x)
  -- The edge stops it.
  L.check(L.cursorTo(gear, "LAKE_OF_RAGE") and gear.mapCell.y == 0, "on the Lake of Rage, the top row (%s)", cellText())
  L.U.tap(game, "up"); L.U.wait(6)
  L.check(gear.mapCell.y == 0 and gear:mapLandmark().id == "LAKE_OF_RAGE", "up at the top: it stays")
  -- START on Ecruteak's stack: the city, then the Burned Tower, then back.
  L.check(L.cursorTo(gear, "ECRUTEAK_CITY"), "the cursor on Ecruteak")
  L.check(barName() == "Ecruteak City" and gear.polishedView.bar.stack and gear.polishedView.bar.stack.text == "1/2",
    "Ecruteak's square: the city, 1/2 (%s)", barName())
  L.U.shot(game, L.out .. "/pokegear-3b-stack.png")
  L.U.tap(game, "start"); L.U.wait(6)
  L.check(barName() == "Burned Tower" and gear.polishedView.bar.stack.text == "2/2",
    "START: the Burned Tower, 2/2 (%s)", barName())
  L.check(game.stack:top() == gear, "START does not close the map")
  L.U.tap(game, "start"); L.U.wait(6)
  L.check(barName() == "Ecruteak City", "START again: back to the city")
  -- The golden trees are the Bell Tower's (TIN_TOWER).
  L.U.tap(game, "up"); L.U.wait(4); L.U.tap(game, "up"); L.U.wait(6)
  L.check(gear:mapLandmark() and gear:mapLandmark().id == "TIN_TOWER", "two up from Ecruteak: the Bell Tower (%s)",
    barName())
  L.check(not gear.polishedView.flySign, "no Fly sign without a mon that flies")
  -- Against the right edge, a press pages to the phone; holding it there
  -- does not (docs/dev/pokegear-free-cursor-plan.md, "Changes while coding").
  gear.mapCell = { x = 16, y = 9, pick = 1 }
  table.insert(game.input.pressQueue, "right")
  game.input.state.right = true
  L.U.wait(30)
  game.input.state.right = false
  L.U.wait(4)
  L.check(gear:card().id == "map" and gear.mapCell.x == 17, "right held to the edge: still the map (%d)",
    gear.mapCell.x)
  L.U.tap(game, "right"); L.U.wait(20)
  L.check(gear:card().id == "phone", "right again at the edge: the phone")
  L.U.shot(game, L.out .. "/pokegear-4-phone.png")
  L.U.tap(game, "right"); L.U.wait(20)
  L.check(gear:card().id == "radio", "right: the radio")
  -- 4.5 is Oak's talk by day and the Pokedex Show in the morning; the
  -- stand-in's game clock follows the host's real hour, so the day is set.
  gear.timeOfDay = 1
  -- docs/dev/pokegear-map-radio-plan.md, PR 2: up and down jump from
  -- station to station; down to the lowest, 4.5.
  local onAir = {}
  for _, row in ipairs(gear:stations()) do
    if row.station then onAir[row.knob] = true end
  end
  local onStations = true
  for _ = 1, 8 do
    L.U.tap(game, "down"); L.U.wait(3)
    onStations = onStations and (onAir[gear.tuningKnob] == true or gear.tuningKnob == 0)
  end
  -- Below the lowest station: OFF (gpicart's playtest, 2026-11-17).
  L.check(gear.tuningKnob == 0 and not gear.radioOn, "down past 4.5: the radio off (knob %d)", gear.tuningKnob)
  L.U.wait(3)
  L.check(gear.polishedView.radio.dial.off and gear.polishedView.radio.dial.block == nil, "the dial says it is off")
  L.U.shot(game, L.out .. "/pokegear-5a-radio-off.png")
  L.U.tap(game, "up"); L.U.wait(3)
  L.check(gear.tuningKnob == 16 and gear.radioOn, "up from OFF: 4.5 (%d)", gear.tuningKnob)
  L.U.tap(game, "up"); L.U.wait(3)
  L.check(onAir[gear.tuningKnob] and gear.tuningKnob > 16, "up: the next station (%d)", gear.tuningKnob)
  L.U.tap(game, "down"); L.U.wait(3)
  L.check(onStations, "down lands on stations only, then OFF")
  L.U.wait(120)
  L.check(gear.polishedView.radio.dial.block ~= nil, "the dial's station block, no \"No signal\" in Johto")
  L.say("radio: knob %d, %s", gear.tuningKnob or -1, tostring(gear.polishedView.radio.name))
  L.check(gear.tuningKnob == 16, "the knob on 16 (4.5)")
  L.check(gear.polishedView.radio.name == PG.state.ui.stations.OAKS_POKEMON_TALK, "Polished's name for Oak's talk")
  L.U.shot(game, L.out .. "/pokegear-5-radio.png")
  -- Phase 8, PR 1b: the program in Polished's words.
  L.U.wait(400)
  local heard = table.concat((gear.radio and gear.radio.log) or {}, " / ")
  L.say("radio: %s", heard:sub(1, 200))
  L.check(heard:find("Mary: Prof.Oak's", 1, true) and heard:find("Pokémon Talk!", 1, true),
    "Oak's talk in Polished's words")
  L.check(not heard:find("PROF.OAK", 1, true), "none of Crystal's")
  local oak = heard:match("Oak: ([^/]+)")
  L.check(oak and oak:find("%l"), "Oak names the mon as Polished does (%s)", tostring(oak))
  L.U.shot(game, L.out .. "/pokegear-5b-radio-talk.png")
  L.gearClose(game, gear, 20)
  L.check(game.stack:top() ~= gear, "B leaves")

  -- 2. Fly from the map card.
  local mon = Mon.new(game.data, "PIDGEY", 20)
  mon.moves = { { id = "FLY", pp = 15, maxPp = 15 } }
  save.party = { mon }
  save.player.badges = save.player.badges or {}
  save.player.badges.STORM = true
  L.say("stand-in: a Pidgey with Fly and the Storm Badge")
  gear = open()
  L.U.wait(10)
  L.gearOpen(game, gear, "map")
  L.cursorTo(gear, "CHERRYGROVE_CITY"); L.U.wait(10)
  L.check(gear.polishedView.flySign == true, "the Fly sign over Cherrygrove")
  L.check(gear.polishedView.bar.fly == true, "the bar's wing over Cherrygrove")
  L.U.shot(game, L.out .. "/pokegear-6-flysign.png")
  L.U.tap(game, "left"); L.U.wait(10)
  L.check(gear:mapLandmark().id == "CHERRYGROVE_BAY" and not gear.polishedView.flySign, "none over Cherrygrove Bay")
  L.check(not gear.polishedView.bar.fly, "no wing there")
  L.U.tap(game, "a"); L.U.wait(10)
  L.check(game.stack:top() == gear, "A there does nothing")
  L.U.tap(game, "right"); L.U.wait(10)
  L.check(gear:mapLandmark().id == "CHERRYGROVE_CITY", "back on Cherrygrove")
  L.U.tap(game, "a")
  -- FlyFromAnim runs (the bird, not a cut to the new map).
  -- The cry plays first, and with a real audio device it takes its real
  -- time while a driver runs frames far faster: give it its seconds.
  local t0 = love.timer.getTime()
  while not (game.world and game.world.flyAnim) and love.timer.getTime() - t0 < 10 do
    love.timer.sleep(0.02); L.U.wait(1)
  end
  L.check(game.world and game.world.flyAnim ~= nil, "the bird takes off")
  L.U.wait(40)
  L.U.shot(game, L.out .. "/pokegear-6b-takeoff.png")
  L.waitFor("the flight lands in Cherrygrove", function()
    return game.world and game.world.map and game.world.map.id == "CHERRYGROVE_CITY" and not game.world.mapSetup
  end, 900)
  L.U.wait(60)
  world = game.world
  L.U.shot(game, L.out .. "/pokegear-7-landed.png")

  -- 3. The Fly screen.
  L.check(world:openFlyMap(mon), "the Fly screen opens")
  L.U.wait(20)
  local fly = game.stack:top()
  L.check(fly.fly and #fly.fly == 4, "the four visited flypoints, no other (%d)", fly.fly and #fly.fly or -1)
  for _, row in ipairs(fly.fly or {}) do
    L.check(visited[row.spawn], "%s was visited", row.spawn)
  end
  -- docs/dev/pokegear-free-cursor-plan.md, PR 2.
  L.check(fly:flyRow() and fly:flyRow().spawn == "SPAWN_CHERRYGROVE", "it opens on the player's Cherrygrove")
  local title = fly.polishedView.title
  L.check(title.count == nil and title.region == "Johto", "the title: Johto, no count")
  L.check(fly.polishedView.bar.flyHint == true, "\"A Fly\" over a ring")
  L.U.shot(game, L.out .. "/pokegear-8-fly.png")
  L.U.tap(game, "up"); L.U.wait(6)
  L.check(fly:mapLandmark().id == "ROUTE_30" and fly:flyRow() == nil, "up: Route 30, no ring (%s)",
    tostring(fly:mapLandmark() and fly:mapLandmark().id))
  fly:drawPanel()
  local bar = fly.polishedView.bar
  L.check(bar.name == "Route 30" and not bar.flyHint, "the bar names it, no \"A Fly\"")
  L.U.shot(game, L.out .. "/pokegear-8b-fly-noring.png")
  local animBefore = game.world and game.world.flyAnim
  L.U.tap(game, "a"); L.U.wait(20)
  L.say("after A: top is the Fly screen %s, flyAnim %s (before %s)", tostring(game.stack:top() == fly),
    tostring(game.world and game.world.flyAnim), tostring(animBefore))
  L.check(game.stack:top() == fly and (game.world and game.world.flyAnim) == animBefore, "A there does not fly")
  L.check(L.cursorTo(fly, "UNION_CAVE") and fly:flyRow() and fly:flyRow().spawn == "SPAWN_UNION_CAVE",
    "Union Cave is a flypoint")
  L.U.shot(game, L.out .. "/pokegear-9-unioncave.png")
  L.U.tap(game, "b"); L.U.wait(30)
  L.check(game.stack:top() ~= fly, "B leaves the Fly screen")
  -- 4. The phone list.
  local Phone = require("src.core.gen2.Phone")
  L.check(Phone.CONTACT_LIST_SIZE >= 37, "the book has a slot for every contact (%d)", Phone.CONTACT_LIST_SIZE)
  save.phone = nil
  save.phoneContacts = nil
  local book = { 1, 4, 5, 15, 16, 17, 7, 26, 36 }
  for _, id in ipairs(book) do L.check(Phone.addContact(save, id), "number %d taken", id) end
  local function setFlag(name)
    local id = world:engineFlagId(name)
    save.engineFlags[id] = true
  end
  setFlag("ENGINE_JOEY_READY_FOR_REMATCH")
  setFlag("ENGINE_BEVERLY_HAS_NUGGET")
  setFlag("ENGINE_FISH_SWARM")
  L.say("stand-in: nine numbers, Joey's rematch, Beverly's Nugget, Ralph's swarm")
  save.pokegearFlags = { map = true, phone = true, radio = true }
  gear = open()
  L.U.wait(10)
  -- The home's counts against their cards: the phone's marked rows (Joey,
  -- Beverly, Ralph), the You page's head, the map's day icons.
  home = gear.polishedView.home
  local counts = home and home.counts or {}
  local bubbles = {}
  for _, d in ipairs(home and home.dock or {}) do bubbles[d.card] = d.bubble or "-" end
  L.check(bubbles.phone == "3" and bubbles.map == "-" and bubbles.radio == "-",
    "home: a bubble of 3 on the phone, none on the map and the radio")
  L.say("home: %s", home and GearHome.line(home) or "none")
  L.check(counts.calls == 3, "home: three calls waiting (%s)", tostring(counts.calls))
  do
    local hour, minute, weekday = gear:clockParts()
    local you = PG.state.agenda(gear, hour, minute, (weekday - 1) % 7, 2)
    local note = you.head and you.head.note or ""
    local left = tonumber(note:match("^(%d+) to do")) or 0
    L.check(counts.todo == left, "home: to do %s as the You page's head (%s)", tostring(counts.todo), note)
    L.check(bubbles.agenda == (left > 0 and tostring(math.min(left, 99)) or "-"), "home: the AGENDA's bubble (%s)",
      tostring(bubbles.agenda))
  end
  L.U.shot(game, L.out .. "/pokegear-1b-home-counts.png")
  L.check(L.gearOpen(game, gear, "phone"), "the dock: the phone card")
  local phone = gear.polishedView.phone
  L.check(#phone.rows == 6 and phone.count == 9, "six rows in view of nine (%d, %d)", #phone.rows, phone.count)
  local byName = {}
  for _, row in ipairs(phone.rows) do byName[row.name] = row end
  local function second(name) return tostring(byName[name] and byName[name].second) end
  L.check(second("Mom") == "New Bark Town", "Mom: New Bark Town (%s)", second("Mom"))
  L.check(second("Joey"):find("Route 30", 1, true), "Joey: on Route 30 (%s)", second("Joey"))
  L.check(byName.Joey and byName.Joey.marks[1] and byName.Joey.marks[1].kind == "rematch", "Joey: the rematch mark")
  L.check(byName.Ralph and byName.Ralph.marks[1] and byName.Ralph.marks[1].kind == "news", "Ralph: the news mark")
  L.check(byName.Wade and #byName.Wade.marks == 0, "Wade: no mark")
  for _, row in ipairs(phone.rows) do
    L.check(row.sprite ~= nil, "%s has a sprite (%s)", row.name, tostring(row.sprite and row.sprite.name))
  end
  L.check(gear.call == nil and gear.polishedGbc:tile("bg", 0, 12) ~= 0xf8, "no text box without a call")
  L.U.shot(game, L.out .. "/pokegear-10-phone-list.png")
  -- At night the contacts keep the DAY palettes (PG.MENU_DAYTIME): the
  -- world's NITE set made them dull on the light list.
  local world2 = game.world
  local savedDaytime = world2 and world2.daytime
  if world2 then world2.daytime = "NITE" end
  gear.polishedPhoneSprites = nil
  L.U.wait(4)
  gear:drawPanel()
  L.U.shot(game, L.out .. "/pokegear-10b-phone-list-night.png")
  local nightKeys = 0
  for key, r in pairs(gear.polishedPhoneSprites or {}) do
    if r then
      nightKeys = nightKeys + 1
      L.check(key:sub(-4) == ":DAY", "a night contact sprite on the DAY palettes (%s)", key)
    end
  end
  L.check(nightKeys > 0, "contact sprites drawn at night (%d)", nightKeys)
  if world2 then world2.daytime = savedDaytime end
  local beverly = L.gearCall(game, gear, "Beverly", true)
  L.check(beverly == 7 and gear.phoneScroll == 1 and gear.phoneCursor == 5, "the seventh row scrolls the list (%d, %d)",
    gear.phoneScroll, gear.phoneCursor)
  gear:drawPanel()
  phone = gear.polishedView.phone
  L.check(phone.rows[6].name == "Beverly" and phone.rows[6].marks[1].kind == "item", "Beverly: the item mark")
  L.U.shot(game, L.out .. "/pokegear-11-phone-scrolled.png")
  L.U.tap(game, "a"); L.U.wait(6)
  L.check(gear.phoneSubmenu == "callDeleteCancel", "A: Call / Delete / Cancel")
  L.U.shot(game, L.out .. "/pokegear-12-phone-menu.png")
  L.U.tap(game, "a")
  L.waitFor("the call to Beverly", function() return gear.call ~= nil or game.stack:top() ~= gear end, 120)
  L.U.wait(30)
  L.U.shot(game, L.out .. "/pokegear-13-phone-call.png")
  -- The call's box in the dialogue box's card (BoxCard), like the pages
  -- over it (gpicart's playtest: the last one was the old white frame).
  L.check(gear.call ~= nil and gear.polishedCallCard == true, "the call's box is the card")
  for _ = 1, 40 do
    if game.stack:top() == gear and gear.call == nil then break end
    L.U.tap(game, "a"); L.U.wait(20)
  end
  L.check(game.stack:top() == gear and gear.call == nil, "the call ends on the card")
  gear:drawPanel()
  L.check(gear.polishedGbc:tile("bg", 0, 12) ~= 0xf8, "and the text box goes")
  -- Delete: Dana goes, the rows close up.
  L.check(L.gearCall(game, gear, "Dana", true) == 26, "the cursor on Dana")
  L.U.tap(game, "a"); L.U.wait(6); L.U.tap(game, "down"); L.U.wait(4); L.U.tap(game, "a"); L.U.wait(10)
  L.check(not Phone.hasContact(save, 26) and #PG.phoneNumbers(gear) == 8, "Delete: eight numbers left")
  L.check(gear:phoneSelection() ~= 0, "the cursor stays on a number")
  -- 5. The SELECT page.
  save.scriptMem = save.scriptMem or {}
  save.scriptMem[0xda45] = 2
  save.gleamingPhoneBattles = { JOEY = 4 }
  L.say("stand-in: Joey's fight count 2 (wJoeyFightCount), 4 battles")
  L.check(L.gearCall(game, gear, "Joey", true) == 15, "the cursor on Joey")
  L.U.tap(game, "select"); L.U.wait(8)
  gear:drawPanel()
  local info = gear.polishedView.phone.info
  L.check(gear.phoneInfo == 15 and info ~= nil, "SELECT: Joey's page")
  if info then
    local rows = {}
    for _, r in ipairs(info.page.rows) do rows[#rows + 1] = r.text end
    L.say("Joey's page: %s / %s", table.concat(rows, " | "), info.page.marks[1] and info.page.marks[1].text or "")
    L.check(table.concat(rows, "|"):find("Rematch: Mon day", 1, true), "the rematch day: Monday day")
    L.check(table.concat(rows, "|"):find("Battles: 4", 1, true), "Joey's battles: 4")
    L.check(info.page.team and info.page.team.id == "JOEY3", "the team of fight count 2 (%s)",
      tostring(info.page.team and info.page.team.id))
    L.check(info.page.marks[1] and info.page.marks[1].kind == "rematch", "the rematch waiting")
    L.check(info.facts.classRow and info.facts.classRow.pic ~= nil, "Youngster's pic")
  end
  L.U.shot(game, L.out .. "/pokegear-15-phone-info.png")
  L.U.tap(game, "down"); L.U.wait(6)
  L.check(gear.phoneInfo ~= 15 and gear.phoneInfo == gear:phoneSelection(), "down: the next number's page")
  L.U.tap(game, "b"); L.U.wait(6)
  L.check(gear.phoneInfo == nil and game.stack:top() == gear and gear:card().id == "phone", "B: back to the list")
  L.check(L.gearCall(game, gear, "Mom", true) == 1, "the cursor on Mom")
  L.U.tap(game, "select"); L.U.wait(8)
  gear:drawPanel()
  info = gear.polishedView.phone.info
  L.check(info and info.page.about and info.page.team == nil, "Mom's page: what calling does (%s)",
    tostring(info and info.page.about))
  L.U.shot(game, L.out .. "/pokegear-16-phone-info-mom.png")
  L.U.tap(game, "select"); L.U.wait(6)
  L.check(gear.phoneInfo == nil, "SELECT again: back to the list")
  -- Every contact at once.
  local all = 0
  for id, c in pairs(Phone.CONTACTS) do
    if id > 0 and (c.class or (c.number and c.number ~= 0)) then
      if Phone.hasContact(save, id) or Phone.addContact(save, id) then all = all + 1 end
    end
  end
  L.check(all >= 30 and #PG.phoneNumbers(gear) == all, "every contact in the book (%d)", all)
  L.check(L.gearCall(game, gear, "Erin", true) == 36, "the last rows reached")
  gear:drawPanel()
  L.U.shot(game, L.out .. "/pokegear-14-phone-full.png")
  -- The biggest team a phone trainer brings (every one on their last
  -- team), then a stand-in party of six on that page to see six fit.
  local PhoneBook = require("mods.gleaming_crystal.runtime.PhoneBook")
  for _, who in ipairs(PhoneBook.FIGHT_COUNT_ORDER) do save.scriptMem[PhoneBook.fightCountAddress(who)] = 9 end
  L.check(L.gearCall(game, gear, "Mom", true) == 1, "back to the top")
  L.U.tap(game, "select"); L.U.wait(8)
  local best, bestId, bestRow = 0, nil, nil
  for _ = 1, all do
    gear:drawPanel()
    local page = gear.polishedView.phone.info
    local team = page and page.page.team
    for _, row in ipairs(page and page.facts.teamRows or {}) do
      if team and row.id == team.id and #(row.party or {}) > best then
        best, bestId, bestRow = #(row.party or {}), gear.phoneInfo, row
      end
    end
    L.U.tap(game, "down"); L.U.wait(6)
  end
  L.say("the biggest team on the phone: %d (%s)", best, tostring(bestRow and bestRow.id))
  L.check(bestRow ~= nil, "a trainer's team on the pages")
  if bestRow then
    local party = bestRow.party
    local six = {}
    for i = 1, 6 do six[i] = party[(i - 1) % #party + 1] end
    bestRow.party = six
    L.say("stand-in: %s's party made six to see the row", bestRow.id)
    for _ = 1, all do
      if gear.phoneInfo == bestId then break end
      L.U.tap(game, "up"); L.U.wait(6)
    end
    gear:drawPanel()
    L.U.shot(game, L.out .. "/pokegear-17-phone-info-six.png")
    bestRow.party = party
  end
  L.U.tap(game, "b"); L.U.wait(6)
  L.gearClose(game, gear, 20)
  L.pass("Polished's Pokegear and its Fly screen")
end
