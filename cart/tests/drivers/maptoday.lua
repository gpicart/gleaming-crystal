-- The map card's "Today" panel in the running game
-- (docs/dev/pokegear-map-radio-plan.md, PR 3; cart/runtime/ui/MapToday.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/maptoday.lua
--
--   1. SELECT on the map card opens the panel: its rows are the day's
--      marks in Johto (the seeded outbreak, once told, and the weather's
--      routes), north to south.
--   2. Down picks the next row and the map's cursor follows to its place;
--      the bar names it.
--      The free cursor (docs/dev/pokegear-free-cursor-plan.md) lands on
--      the place's own square.
--   3. B closes the panel and puts the cursor back on its square.
--   4. SELECT again, down, A: the panel closes with the cursor there.
--
-- Stand-ins, all logged: the Pokegear's cards, Oak's telling of the
-- outbreak.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function shot(game, label) L.U.still(game, L.out .. "/maptoday-" .. label .. ".png") end
local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("maptoday")
  L.game = game
  L.U.wait(30)
  local save, world = game.save, game.world
  local Screens = require("src.ui.Screens")
  local Outbreaks = cartModule(game, "Outbreaks")
  local DailyWeather = cartModule(game, "DailyWeather")
  -- Johto's landmarks come before Pallet Town's (PokegearMap_CheckRegion).
  local pallet = world.maps.PALLET_TOWN.landmark
  local function inJohto(map)
    local index = world.maps[map] and world.maps[map].landmark
    return index ~= nil and index < pallet
  end
  save.pokegearFlags = { map = true, phone = true, radio = true }
  local o = Outbreaks.today(save)
  if o then
    Outbreaks.record(save).told = o.day
    L.say("stand-in: Oak told today's outbreak (%s on %s)", tostring(o.met), tostring(o.map))
  end
  local function speciesName(id)
    local def = game.data.pokemon and game.data.pokemon[id]
    return def and def.name or id
  end
  local weather = DailyWeather.agenda(save)
  L.say("today's weather: %d routes", #weather)

  local gear = Screens.push(game, "Gen2Pokegear", {
    onClose = function() game.stack:pop() end,
    currentLandmark = world:currentLandmarkId(),
  })
  L.U.wait(20)
  L.gearOpen(game, gear, "map")
  L.check(gear:card().id == "map", "the map card")
  local start = gear:mapCursorIndex()
  local PG = cartModule(game, "ui.Pokegear")
  local startCell = ("%d,%d"):format(gear.mapCell.x, gear.mapCell.y)
  local function onHome()
    local mark = gear:mapLandmark()
    local h = mark and PG.state.cellTable(gear:polishedRegion()).home[mark.id]
    return h ~= nil and h.x == gear.mapCell.x and h.y == gear.mapCell.y
  end

  -- ------------------------------------------------ 1: SELECT
  L.U.tap(game, "select"); L.U.wait(10)
  local t = gear.mapToday
  L.check(t ~= nil, "SELECT opens the panel")
  local rows = t and t.rows or {}
  local titles = {}
  for i, r in ipairs(rows) do titles[i] = r.title .. " (" .. r.place .. ")" end
  L.say("today: %s", table.concat(titles, " | "))
  local expect = #(gear.polishedView.dayMarks or {})
  L.check(#rows == expect and #rows > 0, "a row a mark of the region (%d of %d)", #rows, expect)
  local sorted = true
  for i = 2, #rows do sorted = sorted and rows[i - 1].y <= rows[i].y end
  L.check(sorted, "north to south")
  local words = {}
  for _, r in ipairs(rows) do words[r.title] = true end
  local WORD = { rain = "Rain", sun = "Sunny", hail = "Hail" }
  for _, w in ipairs(weather) do
    if inJohto(w.map) then L.check(words[WORD[w.weather]], "the weather on %s: %s", w.map, WORD[w.weather]) end
  end
  if o and inJohto(o.map) then
    local name = speciesName(o.met)
    L.check(words[name], "the outbreak's species (%s)", name)
  end
  gear:drawPanel()
  L.check(gear.polishedView.today ~= nil, "the panel drawn")
  L.U.wait(4)
  shot(game, "1-open")

  -- ------------------------------------------------ 2: down
  local before = t.cursor
  L.U.tap(game, "down"); L.U.wait(10)
  local picked = rows[t.cursor + 1]
  L.check(#rows < 2 or t.cursor == before + 1, "down: the next row")
  L.check(picked and gear:mapCursorIndex() == picked.landmark, "the cursor on its place (%s)",
    picked and picked.place or "none")
  L.check(onHome(), "on the place's own square (%d,%d)", gear.mapCell.x, gear.mapCell.y)
  gear:drawPanel()
  L.check(gear.polishedView.bar.name == picked.place, "the bar names it (%s)", gear.polishedView.bar.name)
  L.U.wait(4)
  shot(game, "2-down")

  -- ------------------------------------------------ 3: B
  L.U.tap(game, "b"); L.U.wait(10)
  L.check(gear.mapToday == nil and game.stack:top() == gear, "B closes the panel, not the Pokegear")
  L.check(gear:mapCursorIndex() == start, "and the cursor is back")
  L.check(("%d,%d"):format(gear.mapCell.x, gear.mapCell.y) == startCell, "on its square (%s)", startCell)

  -- ------------------------------------------------ 4: A
  L.U.tap(game, "select"); L.U.wait(10)
  L.U.tap(game, "down"); L.U.wait(10)
  local kept = gear:mapCursorIndex()
  L.U.tap(game, "a"); L.U.wait(10)
  L.check(gear.mapToday == nil and gear:mapCursorIndex() == kept, "A closes it with the cursor there")
  L.U.wait(4)
  shot(game, "3-kept")
  L.gearClose(game, gear, 20)
  if game.stack:top() == gear then game.stack:pop() end

  L.pass("the map's Today panel: SELECT, the day's marks north to south, the cursor following, B and A")
end
