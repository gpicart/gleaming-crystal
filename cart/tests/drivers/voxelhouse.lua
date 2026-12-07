-- Playtest (2026-11-23): the house's room in 3D, for a person to look at.
-- The room's own PC and radio (the bedroom's block $69), and every kind of
-- piece that hangs on the north wall: a poster (the Town Map), the framed
-- picture, the radio, the TV.  Polished's own bedroom (PLAYERS_HOUSE_2F,
-- the same block $69) is shot too, for comparison, and a house whose
-- radio stands on a table (ROUTE_39_FARMHOUSE).
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelhouse.lua
--
-- Shots in SHOT_DIR (the driver's out folder): voxelhouse-<name>.png.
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
  L.open("voxelhouse")
  L.game = game
  L.U.wait(30)
  local save, world = game.save, game.world
  local House = module("runtime.House", "makeMaps")
  local HD = module("runtime.HouseDecor", "fits")
  local Services = module("runtime.HouseServices", "talkAgent")
  local Options = module("runtime.Options", "extrasOn")
  L.check(House and HD and Services and Options, "the cart's modules are loaded")
  local Pipelines = require("src.render.Pipelines")
  Pipelines.setLevel("voxel", 1)
  L.check(Pipelines.level("voxel") == 1, "the 3D mode is on")
  world.checkTrainerBattle = function() return false end

  local upgrades = {}
  for key in pairs(Services.UPGRADES) do upgrades[key] = true end
  save.gleamingHouse = { owned = true, plots = {}, upgrades = upgrades }
  Options.set(save, "extras", true)

  local function shot(name, map, x, y, facing, zoom)
    world:warpToMapId(map, x, y, facing or "up")
    settle(game)
    L.U.wait(20)
    for _ = 1, zoom or 0 do game:zoomStep(-1) end
    L.U.wait(120)
    L.check(world.map.id == map, "%s: in %s (%s)", name, map, tostring(world.map.id))
    L.U.shot(game, L.out .. "/voxelhouse-" .. name .. ".png")
    for _ = 1, zoom or 0 do game:zoomStep(1) end
  end

  -- Polished's bedroom first: the same PC and radio.
  shot("bedroom", "PLAYERS_HOUSE_2F", 3, 3, "up")
  -- A house's radio on its table (the same radio tiles, Gmarc's model).
  shot("farmhouse", "ROUTE_39_FARMHOUSE", 3, 3, "up")

  -- The room with nothing set up: its own PC and radio.
  local layout = House.decor(save)
  HD.clear(layout)
  world:warpToMapId(House.ROOM, 5, 4, "up")
  settle(game)
  shot("room-pc", House.ROOM, 3, 3, "up")

  -- The wall's three slots: the Town Map poster, the framed picture, the
  -- radio.  Then the TV and two more posters.
  local TOWN_MAP = 16
  local sets = {
    { name = "wall-a", pieces = { { TOWN_MAP, 4, 0 }, { "cart_picture", 8, 0 }, { "cart_radio", 10, 0 } } },
    { name = "wall-b", pieces = { { "cart_tv", 4, 0 }, { 17, 8, 0 }, { 18, 10, 0 } } },
  }
  for _, set in ipairs(sets) do
    HD.clear(layout)
    for _, p in ipairs(set.pieces) do
      local ok, why = HD.place(layout, HD.attrOf, p[1], p[2], p[3])
      L.check(ok, "%s: %s at (%d,%d) %s", set.name, tostring(p[1]), p[2], p[3], why or "")
    end
    world:reloadMapBadWarp("voxelhouse")
    settle(game)
    shot(set.name, House.ROOM, 7, 3, "up")
    shot(set.name .. "-near", House.ROOM, 7, 2, "up", 0)
  end
  HD.clear(layout)
  Pipelines.setLevel("voxel", 0)
  L.pass("the house's room drawn in 3D for review")
end
