-- Playtest (gpicart, 2026-11-25): the house's pieces drawn on one column
-- of their block (HouseBlocks.lua) stand on the cell chosen, and the beds
-- and plants stand on any floor block.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/housecolumns.lua
--   HOUSECOLUMNS_VOXEL=1 (with tools/voxel_mod.sh): the same in the 3D mode
--   (the pink bed's quilt low, no tall column on it).
--
--   1. A layout set by hand: the pink bed where the feathery one starts, a
--      blue bed and a palm on their blocks' right columns, a pot plant in
--      its block's bottom-left cell, the TV on the left column of its wall
--      slot, the bookcase on the right one, the Town Map on the left.
--   2. The room: each piece's block (the ROM's or the swapped copy), its
--      collision where it is drawn and the empty half walkable.
--   3. A beside each bed: "Sleep until…" (the beds found where they stand).
--
-- Stand-ins, all logged: the house owned, the furniture and the pink bed
-- owned, the layout set by hand, the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "housecolumns")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("housecolumns")
  L.game = game
  L.U.wait(30)
  local save = game.save
  local House = module("runtime.House", "makeMaps")
  local HD = module("runtime.HouseDecor", "fits")
  local F = module("runtime.HouseFurniture", "bedAt")
  local HB = module("runtime.HouseBlocks", "VARIANTS")
  local Options = module("runtime.Options", "extrasOn")
  local Bed = module("runtime.Bed", "install")
  L.check(House and HD and F and HB and Options and Bed, "the cart's modules are loaded")
  local voxel = os.getenv("HOUSECOLUMNS_VOXEL") == "1"
  if voxel then
    local Pipelines = require("src.render.Pipelines")
    Pipelines.setLevel("voxel", 1)
    L.check(Pipelines.level("voxel") == 1, "HOUSECOLUMNS_VOXEL: the 3D mode is on")
  end

  local Engine = require("src.core.gen2.Decorations")
  local PINK, TOWN_MAP
  for id = 1, 62 do
    local a = HD.attrOf(id)
    if a and a.action == "SET_UP_BED" and a.sprite == 0x77 then PINK = id end
    if a and a.action == "SET_UP_POSTER" and a.sprite == 0x6c then TOWN_MAP = id end
  end
  L.check(PINK and TOWN_MAP, "the pink bed (%s) and the Town Map (%s)", tostring(PINK), tostring(TOWN_MAP))
  Engine.give(game.world.events, PINK)
  Engine.give(game.world.events, TOWN_MAP)
  local furniture = {}
  for _, p in ipairs(F.PIECES) do furniture[p.id] = true end
  save.gleamingHouse = { owned = true, plots = {}, furniture = furniture,
    decor = { pieces = {
      { id = PINK, x = 0, y = 4 },
      { id = "cart_bed_blue", x = 4, y = 4, swap = "h" },
      { id = "cart_palm", x = 10, y = 6, swap = "h" },
      { id = "cart_pot", x = 4, y = 6, swap = "hv" },
      { id = "cart_tv", x = 8, y = 0, swap = "h" },
      { id = "cart_bookcase", x = 10, y = 0 },
      { id = TOWN_MAP, x = 4, y = 0, swap = "h" },
    } } }
  Options.set(save, "extras", true)
  L.say("stand-in: the house owned, the furniture, the pink bed and the Town Map owned, the layout by hand")

  game.world:warpToMapId(House.ROOM, 6, 4, "up")
  P.settle(game)
  L.U.wait(20)
  local room = game.world.map
  L.check(room.id == House.ROOM, "in the room (%s)", tostring(room.id))
  local function blockAt(bx, by) return room.blocks[by * room.width + bx + 1] end
  local function solid(x, y) return game.world:cellCollisionAcross(room, x, y) ~= 0 end
  L.check(blockAt(0, 2) == 0x77, "the pink bed: the ROM's block (0x%02x)", blockAt(0, 2) or -1)
  L.check(blockAt(2, 2) == HB.VARIANTS[0x7b].h, "the blue bed: its swapped copy (0x%02x)", blockAt(2, 2) or -1)
  L.check(blockAt(5, 3) == HB.VARIANTS[0x02].h, "the palm: its swapped copy")
  L.check(blockAt(2, 3) == HB.VARIANTS[0x90].hv, "the pot: its bottom-left copy")
  L.check(blockAt(4, 0) == HB.VARIANTS[0x9e].h, "the TV: its left-column copy")
  L.check(blockAt(5, 0) == 0x3b, "the bookcase: the ROM's block")
  L.check(blockAt(2, 0) == HB.VARIANTS[0xa4].h, "the Town Map: on the left half")
  -- Solid where drawn, walkable beside.
  L.check(solid(0, 4) and solid(0, 5) and not solid(1, 4) and not solid(1, 5), "the pink bed: its left column")
  L.check(solid(5, 4) and solid(5, 5) and not solid(4, 4) and not solid(4, 5), "the blue bed: its right column")
  L.check(solid(11, 6) and solid(11, 7) and not solid(10, 6) and not solid(10, 7), "the palm: the right column")
  L.check(solid(4, 7) and not solid(5, 6) and not solid(4, 6) and not solid(5, 7), "the pot: one cell, bottom left")
  L.check(solid(8, 1) and not solid(9, 1), "the TV's foot on the left")
  L.check(solid(11, 1) and not solid(10, 1), "the bookcase's on the right")
  -- The decorating mode names them where they are drawn.
  local layout = House.decor(save)
  L.check(HD.at(layout, HD.attrOf, 5, 4) and not HD.at(layout, HD.attrOf, 4, 4), "named on its cells only")
  L.check(HD.at(layout, HD.attrOf, 8, 0) and not HD.at(layout, HD.attrOf, 9, 0), "the TV too")
  P.shot(game, "room")
  game.world:warpToMapId(House.ROOM, 7, 3, "up")
  P.settle(game)
  L.U.wait(10)
  P.shot(game, "wall")
  game.world:warpToMapId(House.ROOM, 3, 4, "left")
  P.settle(game)
  L.U.wait(10)
  P.shot(game, "beds")

  -- A beside each bed.
  local function sleepAt(x, y, facing, label)
    Bed.state.last = nil
    game.world:warpToMapId(House.ROOM, x, y, facing)
    P.settle(game)
    local asked = false
    L.U.tap(game, "a")
    for _ = 1, 600 do
      local top = game.stack:top()
      if top and top.header and top.header.items then
        asked = true
        L.U.wait(6)
        for _ = 1, 4 do L.U.tap(game, "down"); L.U.wait(4) end
        L.U.tap(game, "a")
        break
      end
      if W.waiting(game.world) then L.U.tap(game, "a") end
      L.U.wait(2)
    end
    P.settle(game)
    L.check(asked, "%s: \"Sleep until…\"", label)
  end
  sleepAt(1, 4, "left", "the pink bed")
  sleepAt(4, 5, "right", "the blue bed on its right column")

  L.pass("the house's one-column pieces: on the cell chosen, solid where drawn, the beds slept in")
end
