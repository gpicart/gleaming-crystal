-- Super Fly on the Pokegear's map card (gpicart, 2026-12-02): START goes
-- to the next region with a visited flypoint, as on the Fly screen, and a
-- fresh press against the map's edge goes to the region that way (Kanto
-- east of Johto, the Orange Islands south of Kanto), on the map card and
-- on the Fly screen.  A on a ring of another region flies there.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/superflymap.lua
--
-- 1. Without Super Fly: START and the right edge keep their old jobs (the
--    right edge pages to the PHONE), no hint.
-- 2. With it: the strip's "START Kanto"; START Johto -> Kanto -> Orange ->
--    Johto; a stacked square still cycles its places; the right edge to
--    Kanto (in from the left), Kanto's bottom edge to the Orange Islands,
--    their top edge back; SELECT's "Today" back on the player's region.
-- 3. The same edge on the Fly screen.
-- 4. A on Celadon from the map card, shown from Johto, lands there.
--
-- Stand-ins, all logged: the flypoint marks (Johto, Kanto, the Orange
-- Islands but Navel Rock), the Hall of Fame record, a Pidgeot with Fly,
-- the Storm Badge, the Super Fly mark, every Pokegear card.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local FieldMoves = require("src.world.gen2.FieldMoves")
local Screens = require("src.ui.Screens")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end
local function shot(game, label) L.U.still(game, L.out .. "/superflymap-" .. label .. ".png") end

return function(game)
  L.open("superflymap")
  L.U.wait(30)
  local save = game.save
  local world = game.world
  local PG = cartModule(game, "ui.Pokegear")
  local MapCells = cartModule(game, "ui.MapCells")

  for _, row in ipairs(FieldMoves.FLYPOINTS) do
    if row.spawn ~= "SPAWN_NAVEL" then save.engineFlags[row.flag] = true end
  end
  save.hallOfFame = { count = 1, entered = true, teams = {} }
  local mon = Mon.new(game.data, "PIDGEOT", 60)
  mon.moves = { { id = "FLY", pp = 15, maxPp = 15 } }
  save.party = { mon }
  save.player.badges.STORM = true
  save.pokegearFlags = { map = true, phone = true, radio = true }
  L.say("stand-in: every flypoint but Navel Rock, the Hall of Fame, a Pidgeot with Fly, the Storm Badge, every card")
  world:warpToMapId("ROUTE_29", 50, 8, "down")
  L.U.wait(120)

  local function openGear()
    local gear = Screens.push(game, "Gen2Pokegear", {
      onClose = function() game.stack:pop() end,
      currentLandmark = world:currentLandmarkId(),
    })
    L.U.wait(20)
    L.check(L.gearOpen(game, gear, "map"), "the map card")
    L.U.wait(10)
    return gear
  end
  -- The view as drawn now (a driver step may skip the draw).
  local function view(gear)
    if gear.drawPanel then gear:drawPanel() end
    return gear.polishedView or {}
  end
  local function shown(gear) return view(gear).region end
  local function cellAt(gear, x, y)
    gear.mapCell = { x = x, y = y, pick = 1 }
    L.U.wait(4)
  end

  -- 1. Without Super Fly.
  save[PG.SUPER_FLY] = nil
  local gear = openGear()
  L.check(shown(gear) == "johto", "the map opens on Johto (%s)", tostring(shown(gear)))
  L.check(view(gear).mapNext == nil, "no Super Fly: no START hint")
  shot(game, "0-sin-superfly")
  L.U.tap(game, "start"); L.U.wait(10)
  L.check(shown(gear) == "johto", "no Super Fly: START leaves the region")
  cellAt(gear, MapCells.W - 1, 6)
  L.U.tap(game, "right"); L.U.wait(10)
  L.check(gear:card().id ~= "map", "no Super Fly: the right edge pages the gear (%s)", gear:card().id)
  L.gearClose(game, gear)
  L.U.wait(20)

  -- 2. With it.
  save[PG.SUPER_FLY] = true
  L.say("stand-in: Super Fly")
  gear = openGear()
  L.check(shown(gear) == "johto", "opens on Johto, the player's region")
  L.check(view(gear).mapNext == "kanto", "the strip: START Kanto (%s)", tostring(view(gear).mapNext))
  shot(game, "1-johto")
  for i, want in ipairs({ "kanto", "orange", "johto" }) do
    L.U.tap(game, "start"); L.U.wait(10)
    L.check(shown(gear) == want, "START %d: %s (%s)", i, want, tostring(shown(gear)))
    if want ~= "johto" then shot(game, ("%d-start-%s"):format(i + 1, want)) end
  end
  -- A stacked square on Johto keeps START for its places.
  local stacked
  for y = 0, MapCells.H - 1 do
    for x = 0, MapCells.W - 1 do
      gear.mapCell = { x = x, y = y, pick = 1 }
      if not stacked and #PG.state.cellKeys(gear, gear.mapCell) > 1 then stacked = { x = x, y = y } end
    end
  end
  if stacked then
    cellAt(gear, stacked.x, stacked.y)
    L.check(view(gear).mapNext == nil, "a stacked square: no region hint")
    L.U.tap(game, "start"); L.U.wait(10)
    L.check(shown(gear) == "johto" and gear.mapCell.pick == 2, "a stacked square: START picks its next place")
    shot(game, "5-apilado")
  else
    L.say("no stacked square on Johto: skipped")
  end
  -- The edges.
  cellAt(gear, MapCells.W - 1, 6)
  L.U.tap(game, "right"); L.U.wait(10)
  L.check(gear:card().id == "map" and shown(gear) == "kanto", "Johto's right edge: Kanto (%s)", tostring(shown(gear)))
  L.check(gear.mapCell.x == 0 and gear.mapCell.y == 6, "in from Kanto's left edge (%d,%d)",
    gear.mapCell.x, gear.mapCell.y)
  shot(game, "6-borde-kanto")
  cellAt(gear, 9, MapCells.H - 1)
  L.U.tap(game, "down"); L.U.wait(10)
  L.check(shown(gear) == "orange", "Kanto's bottom edge: the Orange Islands (%s)", tostring(shown(gear)))
  L.U.tap(game, "up"); L.U.wait(4)
  cellAt(gear, gear.mapCell.x, 0)
  L.U.tap(game, "up"); L.U.wait(10)
  L.check(shown(gear) == "kanto", "the Orange Islands' top edge: Kanto (%s)", tostring(shown(gear)))
  cellAt(gear, 0, 6)
  L.U.tap(game, "left"); L.U.wait(10)
  L.check(shown(gear) == "johto" and gear:card().id == "map", "Kanto's left edge: Johto")
  cellAt(gear, 0, 6)
  L.U.tap(game, "left"); L.U.wait(10)
  L.check(gear:card().id ~= "map", "Johto's left edge still pages the gear (%s)", gear:card().id)
  L.check(L.gearOpen(game, gear, "map"), "back on the map")
  -- SELECT's "Today" goes back to the player's region.
  L.U.tap(game, "start"); L.U.wait(10)
  L.check(shown(gear) == "kanto", "START: Kanto again")
  L.U.tap(game, "select"); L.U.wait(10)
  L.check(shown(gear) == "johto" and gear.mapToday ~= nil, "SELECT: Today, on Johto")
  L.U.tap(game, "b"); L.U.wait(10)
  L.gearClose(game, gear)
  L.U.wait(20)

  -- 3. The edge on the Fly screen.
  L.check(world:openFlyMap(mon), "the Fly screen opens")
  L.U.wait(30)
  local fly = game.stack:top()
  L.check(fly.flyRegion == "johto", "Fly opens on Johto")
  fly.mapCell = { x = MapCells.W - 1, y = 6, pick = 1 }
  L.U.wait(4)
  L.U.tap(game, "right"); L.U.wait(10)
  L.check(fly.flyRegion == "kanto" and #(fly.fly or {}) > 0, "Fly, Johto's right edge: Kanto (%s)",
    tostring(fly.flyRegion))
  shot(game, "7-vuelo-borde-kanto")
  L.U.tap(game, "b"); L.U.wait(30)

  -- 4. A on Celadon from the map card.
  gear = openGear()
  L.U.tap(game, "start"); L.U.wait(10)
  L.check(shown(gear) == "kanto", "START: Kanto")
  L.check(L.cursorTo(gear, "CELADON_CITY"), "the cursor on Celadon")
  L.U.wait(10)
  L.check(view(gear).flySign, "Celadon offers A Fly")
  shot(game, "8-celadon")
  game.driverSpeed = 1
  L.U.tap(game, "a")
  L.waitFor("the flight lands on Celadon", function()
    local w = game.world
    return w.map and w.map.id == "CELADON_CITY" and not w.flyAnim and not w.mapSetup
  end, 1500)
  game.driverSpeed = nil
  L.U.wait(30)
  shot(game, "9-celadon-aterriza")
  L.pass("Super Fly on the map card: START and the edges between regions")
end
