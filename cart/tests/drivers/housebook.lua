-- Playtest (2026-11-25): the guest book on the house's table, seen in 2D
-- and in 3D (House.BOOK).  The book is on its cell, A on it is the table's
-- (the note, then DECORATE / GUEST BOOK), and a visitor stands behind it.
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/housebook.lua
--
-- Shots in SHOT_DIR (the driver's out folder): housebook-<name>.png.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "housebook")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("housebook")
  L.game = game
  L.U.wait(30)
  local save, world = game.save, game.world
  local House = module("runtime.House", "makeMaps")
  local DailyObjects = module("runtime.DailyObjects", "daily")
  local Options = module("runtime.Options", "extrasOn")
  L.check(House and DailyObjects and Options, "the cart's modules are loaded")
  local Pipelines = require("src.render.Pipelines")
  world.checkTrainerBattle = function() return false end
  save.gleamingHouse = { owned = true, plots = {} }
  Options.set(save, "extras", true)
  local day = DailyObjects.today()
  local function visitor(key)
    DailyObjects.daily(save).visitor = { key = key, day = day }
    save.gleamingHouse.lastVisitor = key and { key = key, day = day } or nil
  end
  local B = House.BOOK or { x = 8, y = 5 }

  local function shot(name, zoom)
    P.settle(game)
    L.U.wait(20)
    for _ = 1, zoom or 0 do game:zoomStep(-1) end
    L.U.wait(120)
    L.U.shot(game, L.out .. "/housebook-" .. name .. ".png")
    for _ = 1, zoom or 0 do game:zoomStep(1) end
  end

  -- 2D, nobody visiting.
  Pipelines.setLevel("voxel", 0)
  visitor(false)
  world:warpToMapId(House.ROOM, 5, 4, "right")
  P.settle(game)
  shot("2d")
  -- A visitor behind the table.
  visitor("mom")
  world:warpToMapId(House.ROOM, 5, 4, "right")
  P.settle(game)
  shot("2d-visitor")

  local function shots3d()
    Pipelines.setLevel("voxel", 1)
    L.check(Pipelines.level("voxel") == 1, "the 3D mode is on")
    visitor(false)
    world:warpToMapId(House.ROOM, 5, 4, "right")
    P.settle(game)
    shot("3d")
    shot("3d-near", 2)
    visitor("mom")
    world:warpToMapId(House.ROOM, 5, 4, "right")
    P.settle(game)
    shot("3d-visitor")
    Pipelines.setLevel("voxel", 0)
  end

  -- 3D, while the cart carries it (docs/dev/voxel-off.md).
  if module("runtime.compat.Voxel", "apply").ENABLED then shots3d() end
  visitor(false)
  world:warpToMapId(House.ROOM, 5, 4, "right")
  P.settle(game)
  local book = P.npcAt(game.world, B.x, B.y)
  L.check(book ~= nil, "an object on the table at (%d,%d)", B.x, B.y)
  local def = book and book.def or {}
  L.check(def.sprite == "SPRITE_BOOK_PAPER_POKEDEX", "Polished's book sprite (%s)", tostring(def.sprite))

  -- A on the book: the table's note and menu (last: the menu stays up).
  local pages = P.talkFacing(game, B.x, B.y, "down", "the book")
  local said = type(pages) == "table" and P.joined(pages) or tostring(pages)
  L.check(said:find("Welcome", 1, true) ~= nil, "the table's note from the book: %s", said:sub(1, 60))

  L.pass("the guest book on the house's table")
end
