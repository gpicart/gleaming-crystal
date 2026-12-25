-- The cable car between Route 3 and Mount Moon Square (Polished 3.3.0;
-- CableCarRide.lua, ui/CableCarScene.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/cablecar.lua
--
-- In a wide window: up by day as Kris, down at dusk as Krys, up at night
-- skipping the ride with B: each time the receptionist walks the player to
-- the car, the scene plays, and the player walks out at the other station
-- with the receptionist back at their post.
--
-- Stand-ins: the warp into the first station, the clock, the player's row.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)

local BOTTOM, TOP = "ROUTE_3_CABLE_CAR_GATE", "MOUNT_MOON_SQUARE_CABLE_CAR_GATE"
local TRIPS = {
  { from = BOTTOM, to = TOP, hour = 13, gender = "female", name = "day" },
  { from = TOP, to = BOTTOM, hour = 18, gender = "beta", name = "dusk" },
  { from = BOTTOM, to = TOP, hour = 22, gender = "male", name = "night", skip = true },
  { from = TOP, to = BOTTOM, hour = 7, gender = "enby", name = "morning" },
}

local function scene(game)
  local top = game.stack:top()
  return top and top.ride and top or nil
end

local function shot(game, trip, what)
  L.U.shot(game, ("%s/cablecar-%s-%s.png"):format(L.out, trip.name, what))
end

-- Talks to the receptionist and says yes, up to the ride's first frame.
local function board(game, trip)
  local world = game.world
  world:setMap(trip.from, 6, 7, "up")
  W.settle(world)
  shot(game, trip, "station")
  for _ = 1, 600 do
    if scene(game) then break end
    L.U.tap(game, "a")
    L.U.wait(8)
  end
  L.check(scene(game) ~= nil, "%s: the ride starts", trip.name)
end

local function ride(game, trip)
  local screen = scene(game)
  L.waitFor("the fade in", function() return screen.ride.phase == "main" end, 60)
  L.U.wait(150)
  shot(game, trip, "ride1")
  if trip.skip then
    L.U.tap(game, "b")
  else
    L.U.wait(250)
    shot(game, trip, "ride2")
  end
  L.waitFor("the ride to end", function() return scene(game) == nil end, 700)
end

return function(game)
  L.open("cablecar")
  L.U.wait(30)
  love.window.setMode(1280, 720, { resizable = true })
  L.start(game, "cablecar", { party = 1 })
  local world = game.world
  for _, trip in ipairs(TRIPS) do
    world.clockHour, game.save.player.gender = trip.hour, trip.gender
    board(game, trip)
    ride(game, trip)
    L.waitFor("the other station", function() return world.map.id == trip.to end, 600)
    L.waitFor("the walk out", function() return not world:busy() and world.player.cellY == 7 end, 900)
    shot(game, trip, "arrival")
    L.check(world.player.cellX == 6 and world.player.cellY == 7, "%s: out of the car at the other station", trip.name)
    local clerk = world.npcs[1]
    L.check(clerk.cellX == 6 and clerk.cellY == 6, "the receptionist is back (%d,%d)", clerk.cellX, clerk.cellY)
  end
  L.pass("the cable car runs both ways")
end
