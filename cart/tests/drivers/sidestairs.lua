-- Olivine's sideways stairs (cart/runtime/SideStairs.lua): from the city to
-- the lighthouse's yard and back on foot.  The walk to the door itself, past
-- Silver, is olivine.lua's.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/sidestairs.lua
--
-- Stand-in: the player put in the city.  Pictures: sidestairs-<n>.png.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)

local function shot(game, n) L.U.shot(game, ("%s/sidestairs-%s.png"):format(L.out, n)) end

return function(game)
  L.open("sidestairs")
  L.U.wait(30)
  L.start(game, "sidestairs", { party = 1 })
  game.save.repelSteps = 99999
  local world = game.world
  world:setMap("OLIVINE_CITY", 28, 23, "right")
  W.settle(world)
  W.goTo(game, 29, 23)
  shot(game, "1-foot")
  L.check(W.step(game, "right"), "the stairs take the step")
  W.at(world, "OLIVINE_CITY", 31, 22, "up in the yard")
  shot(game, "2-top")
  L.check(W.step(game, "left"), "and the step back")
  W.at(world, "OLIVINE_CITY", 29, 23, "down in the city")
  L.check(W.route(world, 33, 22) ~= nil, "a way to the lighthouse's door from the city")
  world:setMap("OLIVINE_CITY", 33, 22, "down")
  W.settle(world)
  L.check(W.route(world, 10, 8) ~= nil, "and back to the Gym from the yard")
  L.pass("Olivine's stairs to the lighthouse, both ways")
end
