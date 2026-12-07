-- The house's two basements (the sellers' room and the Day Care), every
-- upgrade bought, in 2D and in 3D, for a person to look at: their
-- decorations, and that nothing stands in the way of the people.
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/housebasements.lua
--
-- Shots in SHOT_DIR: housebasements-<map>-<2d|3d>.png.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

local function settle(game)
  for i = 1, 600 do
    local w = game.world
    local busy = w and (w.mapSetup or (w.vm and w.vm.running and w.vm:running()) or w.textbox or w.choicebox)
    if w and not busy then return end
    if w and w.choicebox then L.U.tap(game, (i % 20 == 0) and "a" or "b")
    elseif w and w.textbox then L.U.tap(game, "b") end
    L.U.wait(2)
  end
end

return function(game)
  L.open("housebasements")
  L.game = game
  L.U.wait(30)
  local save, world = game.save, game.world
  local House = module("runtime.House", "makeMaps")
  local Services = module("runtime.HouseServices", "talkAgent")
  local Options = module("runtime.Options", "extrasOn")
  L.check(House and Services and Options, "the cart's modules are loaded")
  local Pipelines = require("src.render.Pipelines")
  world.checkTrainerBattle = function() return false end
  local upgrades = {}
  for key in pairs(Services.UPGRADES) do upgrades[key] = true end
  save.gleamingHouse = { owned = true, plots = {}, upgrades = upgrades }
  Options.set(save, "extras", true)

  local spots = {
    { House.BASEMENT, 4, 3, "up" },
    { House.DAYCARE, 4, 3, "up" },
  }
  local has3d = Pipelines.level and pcall(Pipelines.setLevel, "voxel", 1) and Pipelines.level("voxel") == 1
  for _, mode in ipairs({ "2d", "3d" }) do
    if mode == "3d" and not has3d then break end
    Pipelines.setLevel("voxel", mode == "3d" and 1 or 0)
    for _, s in ipairs(spots) do
      world:warpToMapId(s[1], s[2], s[3], s[4])
      settle(game)
      L.U.wait(mode == "3d" and 120 or 30)
      L.check(world.map.id == s[1], "in %s", s[1])
      L.U.shot(game, L.out .. "/housebasements-" .. s[1] .. "-" .. mode .. ".png")
    end
  end
  Pipelines.setLevel("voxel", 0)
  L.pass("the house's basements shot")
end
