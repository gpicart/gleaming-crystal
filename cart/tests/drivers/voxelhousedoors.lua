-- Playtest (2026-11-25): the house's way out to the yard and its stairs
-- down, in 2D and in 3D, for a person to look at.  The room's back door
-- (block $9d) and staircase (block $6b), the first basement's stairs up
-- (block $40) and down to the Day Care (block $6b again), and Polished's
-- own bedroom and first floor for comparison (the same staircases).
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelhousedoors.lua
--
-- Shots in SHOT_DIR (the driver's out folder): voxelhousedoors-<name>-<2d|3d>.png.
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
  L.open("voxelhousedoors")
  L.game = game
  L.U.wait(30)
  local save, world = game.save, game.world
  local House = module("runtime.House", "makeMaps")
  local HD = module("runtime.HouseDecor", "fits")
  local Services = module("runtime.HouseServices", "talkAgent")
  local Options = module("runtime.Options", "extrasOn")
  L.check(House and HD and Services and Options, "the cart's modules are loaded")
  local Pipelines = require("src.render.Pipelines")
  world.checkTrainerBattle = function() return false end

  -- Every upgrade bought: the Day Care's staircase is drawn.
  local upgrades = {}
  for key in pairs(Services.UPGRADES) do upgrades[key] = true end
  save.gleamingHouse = { owned = true, plots = {}, upgrades = upgrades }
  Options.set(save, "extras", true)
  HD.clear(House.decor(save))

  local function shot(name, map, x, y, facing, zoom)
    for _, level in ipairs({ 0, 1 }) do
      Pipelines.setLevel("voxel", level)
      world:warpToMapId(map, x, y, facing or "up")
      settle(game)
      L.U.wait(level == 1 and 120 or 20)
      L.check(world.map.id == map, "%s: in %s (%s)", name, map, tostring(world.map.id))
      for _ = 1, zoom or 0 do game:zoomStep(-1) end
      if zoom then L.U.wait(60) end
      L.U.shot(game, ("%s/voxelhousedoors-%s-%s.png"):format(L.out, name, level == 1 and "3d" or "2d"))
      for _ = 1, zoom or 0 do game:zoomStep(1) end
    end
  end

  -- The room: the back door's mat, then below the staircase.
  shot("room-door", House.ROOM, House.BACK_DOOR[1], House.BACK_DOOR[2] + 1, "up")
  shot("room-stairs", House.ROOM, House.STAIRS[1] + 1, House.STAIRS[2] + 2, "up")
  -- Closer: the stairs and the door from the middle of the room.
  shot("room-near", House.ROOM, 4, 2, "up", 2)
  shot("basement-near", House.BASEMENT, 5, 2, "up", 2)
  -- The first basement: its stairs up and the Day Care's stairs down.
  shot("basement", House.BASEMENT, 3, 3, "up")
  -- Polished's own house: the bedroom's stairs down, the first floor's up.
  shot("bedroom", "PLAYERS_HOUSE_2F", 3, 3, "up")
  shot("firstfloor", "PLAYERS_HOUSE_1F", 7, 3, "up")
  -- The yard's side of the back door, for the way it reads from outside.
  shot("yard", House.YARD, House.YARD_DOOR[1], House.YARD_DOOR[2] + 2, "up")

  Pipelines.setLevel("voxel", 0)
  L.pass("the house's back door and stairs drawn in 2D and 3D for review")
end
