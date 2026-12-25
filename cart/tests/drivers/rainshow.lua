-- Playtest (2026-11-25): "it rains in a town and the rain is not seen".
-- The overworld rain was drawn, but its pool of drops counted every person
-- on the map, so Azalea (a dozen people and Slowpokes) had four drops over
-- the whole view.  This checks the rain is dense on a rainy Azalea, in 2D
-- and in the voxel mod's 3D (when the mod is installed), that it follows a
-- day change on the map itself, and that a save continued in the rain
-- rains.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/rainshow.lua
--
-- Then the thunderstorm of Route 10 while Zapdos is there.
--
-- Stand-ins, logged: the Slowpokes are back, the day is set by hand and the
-- power is back in Kanto.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

-- Enough drops to read as rain: the Game Boy's screen with a few people
-- on it holds about thirty.
local DENSE = 15

return function(game)
  L.open("rainshow")
  L.game = game
  L.U.wait(30)
  local World = require("src.world.gen2.World")
  local Overcast = cartModule(game, "Overcast")
  local Weather = cartModule(game, "Weather")
  local okV, Voxel = pcall(cartModule, game, "compat.Voxel")
  local sim = World.cartWeatherState

  local function drops()
    local n = 0
    for _ in pairs(sim.slots) do n = n + 1 end
    return n
  end
  -- The most drops on screen over `frames` frames.
  local function most(frames)
    local best = 0
    for _ = 1, frames do
      L.U.wait(1)
      best = math.max(best, drops())
    end
    return best
  end
  local function rainy() return sim.weather == Weather.RAIN or sim.weather == Weather.THUNDERSTORM end

  local world = game.world
  world.events:set(Overcast.EVENTS.AZALEA_TOWN_SLOWPOKES, false)
  world.clockDay = 2
  L.say("stand-in: the Slowpokes back, Tuesday")
  world:warpToMapId("AZALEA_TOWN", 15, 10, "down")
  L.U.wait(60)
  L.check(Overcast.forWorld(world) == Overcast.AZALEA and rainy(), "Azalea is overcast and it rains")
  local n = most(120)
  L.say("2D: %d people on screen of %d, pool %d, view %dx%d", Weather.peopleOnScreen(world), #world.npcs,
    sim.capacity, sim.width, sim.height)
  L.check(n >= DENSE, "2D: the rain is dense (%d drops at most)", n)
  L.U.shot(game, L.out .. "/rainshow-2d.png")

  local Pipelines = require("src.render.Pipelines")
  if okV and Voxel.state.api and Pipelines.get("voxel") then
    Pipelines.setLevel("voxel", 1)
    local before = Voxel.state.overlayFrames or 0
    n = most(120)
    L.check((Voxel.state.overlayFrames or 0) > before, "3D: the rain is drawn over the 3D frame")
    L.check(n >= DENSE, "3D: the rain is dense (%d drops at most)", n)
    L.check(Voxel.state.rainError == nil, "3D: no error (%s)", tostring(Voxel.state.rainError))
    L.U.shot(game, L.out .. "/rainshow-3d.png")
    Pipelines.setLevel("voxel", 0)
  else
    L.say("no voxel mod: the 3D checks are skipped")
  end

  world.clockDay = 1
  L.U.wait(150)
  L.check(Overcast.forWorld(world) == Overcast.NOT and not rainy(), "Monday on the same map: the rain stops")
  world.clockDay = 2
  L.U.wait(150)
  L.check(rainy(), "Tuesday again on the same map: it rains")

  L.saveCheckpoint(game, "rainshow")
  world:warpToMapId("AZALEA_POKECENTER_1F", 3, 7, "up")
  L.U.wait(30)
  L.check(not rainy(), "no rain in the Pokemon Center")
  L.loadCheckpoint(game, "rainshow")
  L.say("stand-in: Tuesday again (a save comes back on the computer's day)")
  game.world.clockDay = 2
  L.U.wait(150)
  L.check(game.world.map.id == "AZALEA_TOWN" and rainy(), "a save continued in Azalea: it rains (%s)",
    tostring(game.world.map.id))
  n = most(120)
  L.check(n >= DENSE, "and densely (%d drops at most)", n)
  L.say("stand-in: the power back in Kanto, Zapdos not met")
  -- EVENT_RESTORED_POWER_TO_KANTO and EVENT_ZAPDOS_GONE: what the map's own
  -- callback shows Zapdos by.
  game.world.events:set(318, true)
  game.world.events:set(2047, false)
  world = game.world
  world:warpToMapId("ROUTE_10_NORTH", 13, 46, "up")
  L.U.wait(120)
  L.check(sim.weather == Weather.THUNDERSTORM, "Route 10 with Zapdos on it: a thunderstorm")
  L.U.shot(game, L.out .. "/rainshow-route10.png")
  world.events:set(Overcast.EVENTS.ROUTE_10_ZAPDOS, true)
  L.U.wait(150)
  L.check(not rainy(), "Zapdos gone: the storm ends")

  return L.pass("the rain is seen on a rainy town, the storm on Zapdos's route")
end
