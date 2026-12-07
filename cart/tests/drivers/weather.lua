-- Phase 21, PR 4: the daily weather and the map's day icons in the running
-- game (docs/dev/phase21-plan.md, cart/runtime/DailyWeather.lua,
-- cart/runtime/ui/DayIcons.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/weather.lua
--
--   1. The day's draw: three routes, none of Polished's overcast maps.
--   2. A rainy route: the overcast index, the overworld rain, the sign's
--      "Raining" line, a wild battle that starts in the rain.
--   3. A sunny route and a hailing route: the battle's sun and hail, the
--      sign's lines; a route without weather: a battle without.
--   4. The AGENDA's "Weather:" rows (and its scroll when the rows do not
--      fit) and the map card's icons (the drop,
--      the sun, the snowflake, the outbreak's "!", the contest's net).
--
-- Stand-ins, all logged: the day's weather is set by hand on three routes
-- (Route 29 rain, Route 30 sun, Route 45 hail) after the real draw is
-- checked; the warps, the party, the wild battles, the outbreak told.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local function battleScreen(game, previous)
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle and top ~= previous then screen = top return true end
  end, 600)
  return screen
end

local function finish(game, screen)
  for _ = 1, 4000 do
    if game.stack:top() ~= screen then break end
    if screen.battle and screen.battle.enemy then screen.battle.enemy.hp = math.min(screen.battle.enemy.hp or 1, 1) end
    if screen.phase == "menu" then
      L.U.tap(game, "a"); L.U.wait(4)
      if screen.phase == "moves" then screen.moveIndex = 1 L.U.tap(game, "a") end
    elseif screen.phase == "learn" or screen.phase == "ask-forget" or screen.phase == "choose-forget" then
      L.U.tap(game, "b")
    else
      L.U.tap(game, "a")
    end
    L.U.wait(2)
  end
  L.check(game.stack:top() ~= screen, "the battle ended")
  L.U.wait(30)
end

-- A wild Pidgey battle; answers the battle's weather once the send-outs are
-- done.
local function wildWeather(game, label)
  local wild = Mon.new(game.data, "PIDGEY", 3, { wild = true })
  wild.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  wild.item = nil
  wild.hp = wild.maxHp
  L.check(game.world:startBattle({ wild = wild }), "a wild Pidgey battle starts (%s)", label)
  local screen = battleScreen(game, nil)
  L.U.wait(30)
  local b = screen and screen.battle
  local weather, turns = b and b.weather, b and b.weatherTurns
  L.U.shot(game, L.out .. "/weather-battle-" .. label .. ".png")
  finish(game, screen)
  return weather, turns
end

return function(game)
  L.open("weather")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local Screens = require("src.ui.Screens")
  local DailyWeather = cartModule(game, "DailyWeather")
  local Overcast = cartModule(game, "Overcast")
  local SongBanner = cartModule(game, "ui.SongBanner")
  local Outbreaks = cartModule(game, "Outbreaks")

  local party = Mon.new(data, "TOTODILE", 50, {})
  party.moves = { { id = "SCRATCH", pp = 35, maxPp = 35 } }
  party.item = nil
  save.party = { party }
  save.pokegearFlags = { map = true, phone = true, radio = true }
  L.say("stand-in: a Totodile at 50, every Pokegear card")

  -- ------------------------------------------------ 1: the draw
  local map, order = DailyWeather.today(save)
  L.check(#order == 3, "three routes today (%d)", #order)
  for _, m in ipairs(order) do
    L.check(not Overcast.MAPS[m], "%s is not an overcast map", m)
    L.check(map[m] == "rain" or map[m] == "sun" or (map[m] == "hail" and DailyWeather.HAIL_MAPS[m]),
      "%s: %s", m, tostring(map[m]))
    L.say("today: %s %s", m, map[m])
  end
  local memo = DailyWeather.state.memo
  memo.map = { ROUTE_29 = "rain", ROUTE_30 = "sun", ROUTE_45 = "hail" }
  memo.order = { "ROUTE_29", "ROUTE_30", "ROUTE_45" }
  L.say("stand-in: today's weather set to Route 29 rain, Route 30 sun, Route 45 hail")

  local function banner(text, frames)
    local seen = false
    L.waitFor("the banner " .. text, function()
      local sgn = world.cartMapSign
      if sgn and sgn.current and sgn.current.name == text and sgn.wy and sgn.wy < 144 then seen = true end
      return seen
    end, frames or 600)
    return seen
  end

  -- ------------------------------------------------ 2: rain
  world:warpToMapId("ROUTE_29", 50, 8, "left")
  L.U.wait(10)
  L.check(world.map.id == "ROUTE_29", "on Route 29")
  L.check(Overcast.forWorld(world) == Overcast.AZALEA, "Route 29 is overcast today")
  L.check(banner("Raining"), "the sign's line: Raining")
  local sim = require("src.world.gen2.World").cartWeatherState
  L.check(sim and sim.weather ~= 0, "it rains on the overworld (weather %s)", tostring(sim and sim.weather))
  L.U.wait(60)
  L.U.shot(game, L.out .. "/weather-1-rain.png")
  local w, turns = wildWeather(game, "rain")
  L.check(w == "rain" and turns == 255, "the battle starts in the rain (%s, %s)", tostring(w), tostring(turns))

  -- ------------------------------------------------ 3: sun, hail, none
  world:warpToMapId("ROUTE_30", 10, 10, "down")
  L.U.wait(10)
  L.check(Overcast.forWorld(world) == Overcast.NOT, "Route 30 is not overcast")
  L.check(banner("Harsh sunlight"), "the sign's line: Harsh sunlight")
  w = wildWeather(game, "sun")
  L.check(w == "sun", "the battle starts in harsh sunlight (%s)", tostring(w))

  world:warpToMapId("ROUTE_45", 10, 10, "down")
  L.U.wait(10)
  L.check(banner("Hailing"), "the sign's line: Hailing")
  w = wildWeather(game, "hail")
  L.check(w == "hail", "the battle starts in the hail (%s)", tostring(w))

  world:warpToMapId("ROUTE_31", 10, 10, "down")
  L.U.wait(120)
  w = wildWeather(game, "none")
  L.check(w == nil or w == "none" or w == false, "no weather on Route 31 (%s)", tostring(w))

  -- ------------------------------------------------ 4: the AGENDA and the map
  local o = Outbreaks.today(save)
  if o then
    Outbreaks.record(save).told = o.day
    L.say("stand-in: Oak told today's outbreak (%s on %s)", tostring(o.met), tostring(o.map))
  end
  save.gleamingRedBeaten = true
  save.dayCare = type(save.dayCare) == "table" and save.dayCare or {}
  save.dayCare.hasEgg = true
  L.say("stand-in: Red beaten (the leaders' rematches open) and an egg at the Day-Care, for two more AGENDA rows")
  -- Phase 22: the AGENDA has two pages; the market's rows (WORLD) make the
  -- first one longer than the box.
  local Market = cartModule(game, "UndergroundMarket")
  world.events:set(Market.EVENT_CLEARED_RADIO_TOWER, true)
  L.say("stand-in: the Radio Tower cleared (the market's rows on the WORLD page)")
  local Visited = cartModule(game, "Visited")
  for _, m in ipairs({ "ROUTE_29", "ROUTE_30", "ROUTE_31", "ROUTE_32", "ROUTE_33", "ROUTE_34", "ROUTE_35", "ROUTE_36" }) do
    Visited.note(save, m)
  end
  save.player.badges = save.player.badges or {}
  save.player.badges.ZEPHYR, save.player.badges.HIVE = true, true
  L.say("stand-in: Routes 29 to 36 visited and two badges (the alpha's and the wanderer's rows)")
  world:warpToMapId("ROUTE_29", 50, 8, "left")
  L.U.wait(60)
  local gear = Screens.push(game, "Gen2Pokegear", {
    onClose = function() game.stack:pop() end,
    currentLandmark = world:currentLandmarkId(),
  })
  L.U.wait(20)
  L.check(L.agendaPage(game, gear, "today"), "the AGENDA's Today page")
  L.U.wait(10)
  gear:drawPanel()
  local rows = table.concat(gear.polishedView.agenda or {}, "|")
  L.say("agenda: %s", rows)
  L.check(rows:find("Rain: [^|]*Route 29") and rows:find("Sun: [^|]*Route 30") and rows:find("Hail: [^|]*Route 45"),
    "the AGENDA lists the weather, a row a kind")
  L.U.shot(game, L.out .. "/weather-2-agenda.png")
  -- 2026-11-17: a cursor over five rows in view; the list scrolls under it.
  local count = #(gear.polishedView.agenda or {})
  for _ = 1, count + 1 do L.U.tap(game, "down"); L.U.wait(4) end
  gear:drawPanel()
  L.say("the Today page: %d rows (five in view)", count)
  L.check(gear.agendaCursor == count - 1 and gear.agendaScroll == math.max(0, count - 5),
    "down to the last row, the list under it (cursor %s, scroll %s)", tostring(gear.agendaCursor), tostring(gear.agendaScroll))
  L.U.shot(game, L.out .. "/weather-2b-agenda-down.png")
  for _ = 1, count + 1 do L.U.tap(game, "up"); L.U.wait(4) end
  gear:drawPanel()
  L.check(gear.agendaCursor == 0 and gear.agendaScroll == 0, "up back to the top")
  L.check(gear:switchCard("map"), "the map card")
  L.U.wait(10)
  gear:drawPanel()
  local icons = gear.polishedView.icons or {}
  local kinds = {}
  for _, icon in ipairs(icons) do kinds[icon.icon] = (kinds[icon.icon] or 0) + 1 end
  L.say("icons: %d (rain %d, sun %d, hail %d, outbreak %d, contest %d, gym %d)",
    #icons, kinds.rain or 0, kinds.sun or 0,
    kinds.hail or 0, kinds.outbreak or 0, kinds.contest or 0, kinds.gym or 0)
  L.check(kinds.rain == 1 and kinds.sun == 1 and kinds.hail == 1, "a drop, a sun and a snowflake on Johto's map")
  L.check(kinds.gym == 8, "a badge at each Johto gym (%d)", kinds.gym or 0)
  if o and o.map and not o.map:match("^ROUTE_[0-9]$") then
    local rd = gear:radioData()
    local mark = rd.mapLandmark[o.map]
    local entry = mark and rd.landmarks[mark]
    if entry then L.check((kinds.outbreak or 0) == 1, "the outbreak's \"!\" on %s", o.map) end
  end
  local contest = require("src.core.gen2.BugContest").isContestDay()
  L.check((kinds.contest or 0) == (contest and 1 or 0), "the net on a contest day only (%s)", tostring(contest))
  L.U.shot(game, L.out .. "/weather-3-map.png")
  L.gearClose(game, gear, 20)

  L.pass("the daily weather: the draw, rain, sun, hail and none on the map and in battle, the sign's lines, the AGENDA and the map's icons")
end
