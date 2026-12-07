-- Super Fly (docs/dev/super-fly-plan.md, PR 1): START on the Fly screen
-- goes to the next region with a visited flypoint, and the flight lands
-- across regions.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/superfly.lua
--
-- 1. Without Super Fly, START does nothing and the title has no hint.
-- 2. With it: Johto to Kanto (Celadon), Kanto to the Orange Islands
--    (Shamouti), the Orange Islands back to Johto (Goldenrod), each flight
--    landing on its map, in its region, with its music.  Shots of the
--    three Fly screens and the three landings.
--
-- Stand-ins, all logged: the flypoint marks (Johto, Kanto, the Orange
-- Islands but Navel Rock), the Hall of Fame, a Pidgeot with Fly, the Storm
-- Badge, the Super Fly mark.  Not Vermilion: its flypoint is set by
-- Lawrence's scene on the first arrival, which the marks alone leave
-- unplayed.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local FieldMoves = require("src.world.gen2.FieldMoves")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end
local function shot(game, label) L.U.still(game, L.out .. "/superfly-" .. label .. ".png") end

return function(game)
  L.open("superfly")
  L.U.wait(30)
  local save = game.save
  local world = game.world
  local PG = cartModule(game, "ui.Pokegear")
  local Region = cartModule(game, "Region")

  for _, row in ipairs(FieldMoves.FLYPOINTS) do
    if row.spawn ~= "SPAWN_NAVEL" then save.engineFlags[row.flag] = true end
  end
  -- The Hall of Fame as the game records it (save.hallOfFame), not a
  -- save.flags entry nothing in the game writes (gpicart, 2026-12-02).
  save.hallOfFame = { count = 1, entered = true, teams = {} }
  L.check(PG.hofEntered(save), "the Hall of Fame counts from the engine's record")
  local mon = Mon.new(game.data, "PIDGEOT", 60)
  mon.moves = { { id = "FLY", pp = 15, maxPp = 15 } }
  save.party = { mon }
  save.player.badges.STORM = true
  L.say("stand-in: every flypoint visited but Navel Rock, the Hall of Fame, a Pidgeot with Fly, the Storm Badge")
  world:warpToMapId("ROUTE_29", 50, 8, "down")
  L.U.wait(120)

  local function openFly()
    L.check(world:openFlyMap(mon), "the Fly screen opens")
    L.U.wait(30)
    return game.stack:top()
  end
  local function titleOf(gear)
    local view = PG.view(PG.state, gear)
    return view.title or {}
  end

  -- 1. Without Super Fly.
  save[PG.SUPER_FLY] = nil
  local gear = openFly()
  L.check(gear.flyRegion == "johto", "the Fly screen opens on Johto (%s)", tostring(gear.flyRegion))
  L.check(titleOf(gear).nextName == nil, "no Super Fly: no START hint")
  L.U.tap(game, "start"); L.U.wait(10)
  L.check(gear.flyRegion == "johto", "no Super Fly: START does nothing")
  L.U.tap(game, "b"); L.U.wait(60)

  -- 2. With it.
  save[PG.SUPER_FLY] = true
  L.say("stand-in: Super Fly")
  local function flyTo(fromRegion, toRegion, landmark, mapId, label)
    gear = openFly()
    L.check(gear.flyRegion == fromRegion, "opens on %s (%s)", fromRegion, tostring(gear.flyRegion))
    L.check(titleOf(gear).nextName ~= nil, "the START hint: %s", tostring(titleOf(gear).nextName))
    local guard = 0
    while gear.flyRegion ~= toRegion and guard < 3 do
      L.U.tap(game, "start"); L.U.wait(10)
      guard = guard + 1
    end
    L.check(gear.flyRegion == toRegion, "START reaches %s", toRegion)
    L.check(#(gear.fly or {}) > 0, "%s offers %d flypoints", toRegion, #(gear.fly or {}))
    L.check(L.cursorTo(gear, landmark), "the cursor on %s", landmark)
    L.U.wait(10)
    shot(game, label .. "-screen")
    L.check(gear:flyRow() ~= nil, "a ring under the cursor")
    game.driverSpeed = 1
    L.U.tap(game, "a")
    L.waitFor("the flight lands on " .. mapId, function()
      local w = game.world
      return w.map and w.map.id == mapId and not w.flyAnim and not w.mapSetup
    end, 1500)
    game.driverSpeed = nil
    L.U.wait(30)
    local landed = game.world:currentLandmarkId()
    local entry = landed and game.world.landmarks.landmarks[landed]
    local region = entry and Region.of(entry.index)
    L.check(region == toRegion, "landed in %s (%s, %s)", toRegion, tostring(landed), tostring(region))
    local def = game.world.map and game.world.map.def
    L.say("the map's music on landing: %s", tostring(def and def.music))
    shot(game, label .. "-landed")
  end
  flyTo("johto", "kanto", "CELADON_CITY", "CELADON_CITY", "1-kanto")
  flyTo("kanto", "orange", "SHAMOUTI_ISLAND", "SHAMOUTI_ISLAND", "2-orange")
  flyTo("orange", "johto", "GOLDENROD_CITY", "GOLDENROD_CITY", "3-johto")
  L.pass("Super Fly: START between regions, flights land across them")
end
