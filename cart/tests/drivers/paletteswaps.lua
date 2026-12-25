-- Colours by place on the map, new in Polished 3.3.0 (PaletteSwaps.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/paletteswaps.lua
--
-- Stands by the buildings of six maps in a wide window; each map was baked
-- with a palette for every rectangle.  Pictures to look at: paletteswaps-<n>-<map>.png.
--
-- Stand-ins: the warps, the hour.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)

local PLACES = {
  { "GOLDENROD_CITY", 24, 14, 12 },  -- the grey Magnet Train station, the purple Game Corner
  { "CELADON_CITY", 33, 10, 12 },    -- the red Pokemon Center, the purple Game Corner
  { "SAFFRON_CITY", 24, 24, 22 },
  { "GOLDENROD_HARBOR", 18, 16, 18 },
  { "CERULEAN_CITY", 21, 2, 12 },    -- Route 24's golden bridge, a neighbour's
  { "VERMILION_CITY", 28, 30, 12 },  -- the teal port over animated water
}

-- A scene the arrival started (the captain's on Vermilion's pier) is cut.
local function cut(world)
  local vm = world.vm
  if vm then vm.busy, vm.co, vm.pending, vm.waitLeft = false, nil, nil, nil end
  world.textbox, world.choicebox, world.moveState = nil, nil, nil
end

return function(game)
  L.open("paletteswaps")
  L.U.wait(30)
  L.start(game, "paletteswaps", { party = 1 })
  love.window.setMode(1280, 720, { resizable = true })
  game.save.repelSteps = 99999
  local world = game.world
  for n, place in ipairs(PLACES) do
    world.clockHour = place[4]
    cut(world)
    world:setMap(place[1], place[2], place[3], "down")
    W.settle(world)
    L.U.wait(60)
    local swaps = world.map.def.cartSwaps
    local set = world.bgSets[world:mapCacheKey(world.map.id)]
    L.check(swaps and set and #set == 8 + #swaps, "%s: %d rectangles with their colours", place[1], #swaps)
    L.U.shot(game, ("%s/paletteswaps-%d-%s.png"):format(L.out, n, place[1]))
  end
  L.pass("the colours by place")
end
