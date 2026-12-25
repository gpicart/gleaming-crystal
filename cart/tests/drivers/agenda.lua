-- Phase 20, PR 6: the Pokegear's AGENDA card in the running game
-- (docs/dev/phase20-plan.md, cart/runtime/ui/Agenda.lua); since
-- 2026-11-17 the list with icons (docs/dev/pokegear-agenda-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/agenda.lua
--
--   1. With every card: right from the RADIO opens AGENDA, the fifth icon
--      in the strip; Today's head is the weekday, the clock, the period and
--      the Lucky Number; right: You, its head counts what is left; right:
--      Week on today, left and right walk the days (Monica once met on
--      Monday, the contest on Tuesday, A on it the map on the National
--      Park), right stays on Sunday, left on Monday back to You; left
--      goes back to Today, then to the RADIO.
--   2. What it reads: a phone rematch flag set (Joey), an egg at the
--      Day-Care, Red beaten (the gym rematches left), the outbreak before
--      and after Oak tells it, a mon at the Day-Care with its levels.
--   3. The cursor: down to Joey's rematch row, A: the map card with its
--      cursor on Route 30; back to AGENDA.
--   4. SELECT switches ALL and TO DO (the gift taken and a source's done
--      row hidden, kept in the save).
--   5. With only the phone: right from the PHONE lands on AGENDA; A on a
--      row with a place does nothing without the map card; B leaves.
--
-- Stand-ins, all logged: the Pokegear's cards, the engine flag, the
-- Day-Care's egg, the mark for Red, the outbreak's "told", a source.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function shot(game, label) L.U.still(game, L.out .. "/agenda-" .. label .. ".png") end
local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local function has(rows, pattern)
  for i, r in ipairs(rows or {}) do
    if r:find(pattern) then return r, i end
  end
  return nil
end

return function(game)
  L.open("agenda")
  L.game = game
  L.U.wait(30)
  local save = game.save
  local Screens = require("src.ui.Screens")
  local Outbreaks = cartModule(game, "Outbreaks")
  local world = game.world

  local function open()
    return Screens.push(game, "Gen2Pokegear", {
      onClose = function() game.stack:pop() end,
      currentLandmark = world:currentLandmarkId(),
    })
  end
  local function rows(gear)
    gear:drawPanel()
    return gear.polishedView and gear.polishedView.agenda or {}
  end
  local function head(gear)
    local a = gear.polishedView and gear.polishedView.agendaView
    return a and a.head or {}
  end
  local function still(label)
    local gear = game.stack:top()
    if gear then gear.polishedSig = nil end
    L.U.wait(4)
    shot(game, label)
  end

  -- ------------------------------------------------ 1: the card
  save.pokegearFlags = { map = true, phone = true, radio = true }
  L.say("stand-in: every card")
  local gear = open()
  L.U.wait(20)
  local ids = {}
  for _, c in ipairs(gear.cards) do ids[#ids + 1] = c.id end
  L.check(table.concat(ids, " ") == "clock map phone radio agenda", "five cards (%s)", table.concat(ids, " "))
  L.check(L.gearOpen(game, gear, "radio"), "the home's dock: the radio")
  L.U.tap(game, "right"); L.U.wait(20)
  L.check(gear:card().id == "agenda", "right on the radio: AGENDA")
  local r = rows(gear)
  local h = head(gear)
  L.say("agenda today: %s | head %s %s %s %s", table.concat(r, " / "), tostring(h.weekday), tostring(h.time),
    tostring(h.period), tostring(h.note))
  L.check((gear.agendaPage or 1) == 1, "the Today page first")
  local hour, minute, weekday = gear:clockParts()
  local ui = cartModule(game, "ui.Pokegear").state.ui
  local dayName = ui.days[((weekday - 1) % 7) + 1] .. ui.texts.day
  L.check(h.weekday == dayName, "the head: the weekday (%s)", tostring(h.weekday))
  L.check(h.time == ("%d:%02d"):format(hour, minute), "and the 24-hour clock (%s)", tostring(h.time))
  L.check(h.period and h.period ~= "", "and the period (%s)", tostring(h.period))
  L.check(tostring(h.note):find("^Lucky No%."), "and the Lucky Number (%s)", tostring(h.note))
  L.check(has(r, "^Outbreak: "), "the outbreak's row")
  local view = gear.polishedView.agendaView
  L.check(#view.rows <= 5 and view.rows[1] and view.rows[1].icon, "five rows at most in view, each with an icon")
  still("1-today")
  L.U.tap(game, "right"); L.U.wait(20)
  L.check(gear:card().id == "agenda" and gear.agendaPage == 2, "right: the You page")
  r = rows(gear)
  L.say("agenda you: %s | head %s", table.concat(r, " / "), tostring(head(gear).note))
  L.check(has(r, "^Mystery Gift: "), "the Mystery Gift's row")
  L.check(tostring(head(gear).note):find("to do$") or head(gear).note == "All done",
    "the head counts what is left (%s)",
    tostring(head(gear).note))
  still("1b-you")

  -- ------------------------------------------------ 1c: the Week
  local AgendaWeek = cartModule(game, "AgendaWeek")
  local today = (weekday - 1) % 7
  local monica = AgendaWeek.EVENTS.EVENT_MET_MONICA_OF_MONDAY
  local keptMonica = world.events:get(monica)
  world.events:set(monica, true)
  L.say("stand-in: Monica of Monday met")
  L.U.tap(game, "right"); L.U.wait(20)
  L.check(gear:card().id == "agenda" and gear.agendaPage == 3, "right: the Week page")
  r = rows(gear)
  local wv = gear.polishedView.agendaView
  L.check(wv.week and wv.week.chosen == today and wv.week.when == "Today", "Week opens on today (%s)",
    tostring(wv.week and wv.week.name))
  L.say("week %s: %s", tostring(wv.week and wv.week.name), table.concat(r, " / "))
  still("1c-week")
  for _ = 1, 7 do
    if AgendaWeek.slot(gear.agendaDay) == 1 then break end
    L.U.tap(game, "left"); L.U.wait(6)
  end
  r = rows(gear)
  L.check(gear.agendaPage == 3 and gear.agendaDay == 1, "left walks the days back to Monday")
  L.check(has(r, "^Monica: "), "Monday: Monica, once met (%s)", table.concat(r, " / "))
  L.U.tap(game, "right"); L.U.wait(6)
  r = rows(gear)
  L.check(gear.agendaDay == 2 and has(r, "^Bug Contest"), "Tuesday: the Bug Contest (%s)", table.concat(r, " / "))
  L.check(gear.polishedView.agendaView.week.dots[2] >= 1, "a dot under Tuesday")
  still("1d-tuesday")
  L.U.tap(game, "a"); L.U.wait(20)
  local park = gear.radioData and select(2, pcall(gear.radioData, gear))
  park = type(park) == "table" and park.mapLandmark and park.mapLandmark.NATIONAL_PARK
  local pm = gear:mapLandmark()
  L.check(gear:card().id == "map" and pm and pm.index == park, "A on the contest: the map on the National Park")
  L.check(gear:switchCard("agenda"), "back to AGENDA")
  L.U.wait(10)
  -- A later game's Friday, for the screenshot: Frieda met, Surf, the rival
  -- beaten at Mt. Moon, the Underground seen, the S.S. Ticket.
  local E = AgendaWeek.EVENTS
  local later = { E.EVENT_MET_FRIEDA_OF_FRIDAY, E.EVENT_GOT_HM03_SURF, E.EVENT_BEAT_RIVAL_IN_MT_MOON }
  local keptLater = {}
  for i, ev in ipairs(later) do keptLater[i] = world.events:get(ev) and true or false; world.events:set(ev, true) end
  local Visited = cartModule(game, "Visited")
  local keptSeen = save[Visited.KEY] and save[Visited.KEY].GOLDENROD_UNDERGROUND
  save[Visited.KEY] = save[Visited.KEY] or {}
  save[Visited.KEY].GOLDENROD_UNDERGROUND = true
  save.inventory = save.inventory or {}
  local keptTicket = save.inventory.S_S_TICKET
  save.inventory.S_S_TICKET = 1
  L.say("stand-in: Frieda met, Surf, the rival beaten at Mt. Moon, the Underground seen, the S.S. Ticket")
  for _ = 1, 3 do L.U.tap(game, "right"); L.U.wait(6) end
  r = rows(gear)
  L.say("week Friday: %s", table.concat(r, " / "))
  L.check(gear.agendaDay == 5 and has(r, "^Frieda: ") and has(r, "^Lapras: ") and has(r, "^Barber: Underground")
    and has(r, "^Rival: ") and has(r, "^Ship: "), "Friday: Frieda, Lapras, the barber, the rival, the ship")
  still("1e-friday")
  for i, ev in ipairs(later) do world.events:set(ev, keptLater[i]) end
  save[Visited.KEY].GOLDENROD_UNDERGROUND = keptSeen
  save.inventory.S_S_TICKET = keptTicket
  for _ = 1, 8 do L.U.tap(game, "right"); L.U.wait(6) end
  L.check(gear.agendaPage == 3 and gear.agendaDay == 0, "right walks to Sunday and stays")
  for _ = 1, 6 do L.U.tap(game, "left"); L.U.wait(6) end
  L.check(gear.agendaDay == 1, "and back to Monday")
  L.U.tap(game, "left"); L.U.wait(20)
  L.check(gear:card().id == "agenda" and gear.agendaPage == 2, "left on Monday: back to You")
  world.events:set(monica, keptMonica and true or false)
  L.U.tap(game, "left"); L.U.wait(20)
  L.check(gear:card().id == "agenda" and gear.agendaPage == 1, "left: back to Today")
  L.U.tap(game, "left"); L.U.wait(20)
  L.check(gear:card().id == "radio", "left: back to the radio")
  L.U.tap(game, "right"); L.U.wait(20)
  L.check(gear:card().id == "agenda", "and right again")

  -- ------------------------------------------------ 2: what it reads
  gear.agendaPage = 1
  local o = Outbreaks.today(save)
  Outbreaks.record(save).told = nil
  r = rows(gear)
  L.check(has(r, "^Outbreak: Listen"), "before Oak: listen to Oak")
  Outbreaks.record(save).told = o.day
  r = rows(gear)
  local name = game.data.pokemon[o.met].name
  L.check(has(r, "^Outbreak: " .. name:gsub("%p", "%%%0") .. " %- "), "after Oak: %s (%s)", name, table.concat(r,
    " / "))
  local id = world:engineFlagId("ENGINE_JOEY_READY_FOR_REMATCH")
  save.engineFlags = save.engineFlags or {}
  save.engineFlags[id] = true
  save.dayCare = save.dayCare or {}
  save.dayCare.hasEgg = true
  save.gleamingRedBeaten = true
  save.gleamingDaily = save.gleamingDaily or {}
  save.gleamingDaily["leader:FALKNER"] = true
  -- Phase 22, PR 1: a mon left with the Day-Care man, three levels up.
  local Mon = require("src.battle.gen2.Mon")
  local left = Mon.new(game.data, "EEVEE", 10, {})
  left.experience = Mon.experienceForLevel(Mon.growthFor(game.data, game.data.pokemon.EEVEE.growthRate), 13)
  save.dayCare.man = save.dayCare.man or {}
  local keptMan = save.dayCare.man.mon
  save.dayCare.man.mon = left
  L.say("stand-in: Joey's rematch flag, an egg at the Day-Care, Red beaten, Falkner fought today, Eevee at the Day-Care")
  gear.agendaPage = 2
  r = rows(gear)
  L.say("agenda: %s", table.concat(r, " / "))
  L.check(has(r, "^Rematch: Joey"), "Joey wants a rematch")
  L.check(has(r, "^Day%-Care: An egg!"), "the egg")
  local _, gi = has(r, "^Gym leaders: Rematches left today")
  L.check(gi and gear.agendaRows[gi].count == 15, "fifteen gym rematches left")
  L.check(has(r, "^Day%-Care: Eevee %+3"), "the Day-Care's Eevee, three levels up")
  still("2-full")

  -- ------------------------------------------------ 3: the cursor, A to the map
  local _, at = has(r, "^Rematch: Joey")
  for _ = 1, 30 do
    if (gear.agendaCursor or 0) + 1 >= (at or 1) then break end
    L.U.tap(game, "down"); L.U.wait(4)
  end
  gear:drawPanel()
  L.check((gear.agendaCursor or 0) + 1 == at, "the cursor on Joey's row (%s of %s)", tostring(gear.agendaCursor),
    tostring(at))
  still("3-cursor")
  local route30 = gear.radioData and select(2, pcall(gear.radioData, gear))
  route30 = type(route30) == "table" and route30.mapLandmark and route30.mapLandmark.ROUTE_30
  L.U.tap(game, "a"); L.U.wait(20)
  L.check(gear:card().id == "map", "A: the map card")
  local mark = gear:mapLandmark()
  L.check(route30 and mark and mark.index == route30, "its cursor on Route 30 (%s, want %s)",
    tostring(mark and mark.index), tostring(route30))
  -- On Route 30's own square (docs/dev/pokegear-free-cursor-plan.md).
  local PG = cartModule(game, "ui.Pokegear")
  local home = mark and PG.state.cellTable(gear:polishedRegion()).home[mark.id]
  L.check(home and gear.mapCell and home.x == gear.mapCell.x and home.y == gear.mapCell.y,
    "on Route 30's own square (%s)", gear.mapCell and ("%d,%d"):format(gear.mapCell.x, gear.mapCell.y) or "none")
  still("3b-map")
  L.check(gear:switchCard("agenda"), "back to AGENDA")
  L.U.wait(10)

  -- ------------------------------------------------ 4: SELECT, ALL and TO DO
  local Agenda = cartModule(game, "ui.Agenda")
  local Gift = cartModule(game, "MysteryGift")
  local keptGift, keptFilter = save[Gift.KEY], save[Agenda.KEY]
  local day = require("src.core.gen2.BugContest").now().day
  save[Gift.KEY] = { day = day }
  save[Agenda.KEY] = nil
  local source = function()
    return { today = { { icon = "rocket", title = "Rockets", detail = "Union Cave - 3 days" },
      { icon = "alpha", title = "Alpha", detail = "Gone", done = true } } }
  end
  Agenda.sources[#Agenda.sources + 1] = source
  L.say("stand-in: today's gift taken, a source with a done row (an alpha gone)")
  gear.agendaPage = 2
  r = rows(gear)
  L.check(gear.polishedView.agendaView.filter == "all", "ALL")
  L.check(has(r, "^Mystery Gift: Taken"), "ALL: the gift taken")
  L.U.tap(game, "select"); L.U.wait(10)
  r = rows(gear)
  L.say("to do: %s", table.concat(r, " / "))
  L.check(gear.polishedView.agendaView.filter == "todo", "SELECT: TO DO")
  L.check(Agenda.filter(save) == "todo", "kept in the save")
  L.check(not has(r, "^Mystery Gift: "), "TO DO: the gift taken hidden")
  L.check(has(r, "^Rematch: Joey") and has(r, "^Gym leaders: "), "TO DO: what is left stays")
  still("4-todo")
  gear.agendaPage = 1
  r = rows(gear)
  L.check(has(r, "^Rockets: Union Cave") and not has(r, "^Alpha: Gone"), "TO DO on Today: the done row hidden (%s)",
    table.concat(r, " / "))
  L.U.tap(game, "select"); L.U.wait(10)
  r = rows(gear)
  L.check(Agenda.filter(save) == "all" and has(r, "^Alpha: Gone"), "SELECT again: ALL, the done row back")
  table.remove(Agenda.sources)
  save[Gift.KEY], save[Agenda.KEY] = keptGift, keptFilter
  save.engineFlags[id] = nil
  save.dayCare.hasEgg = false
  save.dayCare.man.mon = keptMan
  gear.agendaPage = 1
  save.gleamingRedBeaten = nil
  save.gleamingDaily["leader:FALKNER"] = nil
  L.gearClose(game, gear, 20)
  L.check(game.stack:top() ~= gear, "B leaves")

  -- ------------------------------------------------ 5: the phone only
  save.pokegearFlags = { phone = true }
  L.say("stand-in: the phone card only")
  gear = open()
  L.U.wait(20)
  L.check(L.gearOpen(game, gear, "phone"), "the home's dock: the phone")
  L.U.tap(game, "right"); L.U.wait(20)
  L.check(gear:card().id == "agenda", "right on the phone with no radio: AGENDA")
  rows(gear)
  local withPlace
  for i, row in ipairs(gear.agendaRows or {}) do if row.map and not withPlace then withPlace = i end end
  if withPlace then
    gear.agendaCursor = withPlace - 1
    L.U.tap(game, "a"); L.U.wait(10)
    L.check(gear:card().id == "agenda", "A with no map card: AGENDA stays")
  end
  L.U.tap(game, "left"); L.U.wait(20)
  L.check(gear:card().id == "phone", "left: the phone")
  L.gearClose(game, gear, 20)
  L.check(game.stack:top() ~= gear, "B leaves")

  L.pass("the AGENDA card: the fifth card, Today and You with their heads, the day's rows, the rematches, the egg, "
    .. "the Day-Care, the gyms, the outbreak, the cursor and A to the map, SELECT for ALL and TO DO, the Week")
end
