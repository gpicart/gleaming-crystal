-- The garden pen's levels in the running game (docs/dev/garden-pen-plan.md,
-- PR 3; GardenPen.dress, Tilesets.PEN_LEVELS).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/gardenlevels.lua
--
-- For the base and PEN LVL 1, 2 and 3: the yard's blocks for the level, the
-- pen still closed but its gate, the tall grass walkable, the fountain in
-- the way; a shot in 2D and, with the voxel mod, in 3D.  Then the sign's
-- list at PEN LVL 3 with its chances.
--
-- Stand-ins, all logged: the house owned, the upgrades bought.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "gardenlevels")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("gardenlevels")
  L.game = game
  L.U.wait(30)
  local save = game.save
  local House = module("runtime.House", "makeMaps")
  local Pen = module("runtime.GardenPen", "periodIndex")
  local Tilesets = module("runtime.Tilesets", "quadBlock")
  L.check(House and Pen and Tilesets, "the cart's modules are loaded")
  save.gleamingHouse = { owned = true, plots = {}, upgrades = {} }
  L.say("stand-in: the house owned")
  local okP, Pipelines = pcall(require, "src.render.Pipelines")
  local voxel = okP and Pipelines.get and Pipelines.get("voxel")
  local keys = { "pen1", "pen2", "pen3" }
  for level = 1, 4 do
    local up = save.gleamingHouse.upgrades
    for i, k in ipairs(keys) do up[k] = (i < level) or nil end
    L.say("stand-in: level %d (%s)", level, Pen.LEVELS[level].label or "base")
    game.world:warpToMapId(House.YARD, 13, 9, "right")
    P.settle(game)
    L.check(Pen.level(save) == level, "the level (%d)", Pen.level(save))
    local map = game.world.map
    for _, b in ipairs(Pen.levelBlocks(level)) do
      local got = map.blocks and map.blocks[b[2] * map.width + b[1] + 1]
      L.check(got == b[3], "block (%d,%d) is $%x (%s)", b[1], b[2], b[3], got and ("$%x"):format(got) or "nil")
    end
    L.check(map:isWalkableCell(Pen.GATE[1], Pen.GATE[2]), "the gate open")
    for y = Pen.INSIDE.y1, Pen.INSIDE.y2 do
      if y ~= Pen.GATE[2] then L.check(not map:isWalkableCell(Pen.GATE[1], y), "the west fence at y %d", y) end
    end
    for x = Pen.INSIDE.x1, Pen.INSIDE.x2 do
      L.check(not map:isWalkableCell(x, Pen.INSIDE.y2 + 1), "the south fence at x %d", x)
    end
    L.check(map:isWalkableCell(16, 8), "the pen's ground walkable (16,8)")
    if level == 4 then
      L.check(not map:isWalkableCell(19, 7) and not map:isWalkableCell(20, 8), "the fountain in the way")
    else
      L.check(map:isWalkableCell(20, 8), "(20,8) walkable")
    end
    L.U.wait(20)
    P.shot(game, ("lv%d"):format(level))
    if voxel then
      Pipelines.setLevel("voxel", 1)
      game.world:warpToMapId(House.YARD, 13, 13, "up")
      P.settle(game)
      for _ = 1, 3 do game:zoomStep(-1) end
      L.U.wait(240)
      P.shot(game, ("lv%d-3d"):format(level))
      for _ = 1, 3 do game:zoomStep(1) end
      Pipelines.setLevel("voxel", 0)
    end
  end
  if not voxel then L.say("no voxel mod: the 3D shots skipped") end

  -- The sign at PEN LVL 3.
  game.world:warpToMapId(House.YARD, 13, 9, "down")
  P.settle(game)
  local odds
  P.input = function(top)
    if top and top.screenId == "GleamingPenList" then
      odds = top.odds
      L.U.wait(10)
      L.U.still(game, L.out .. "/gardenlevels-sign.png")
      return "b"
    end
  end
  P.talkAt(game, Pen.SIGN[1], Pen.SIGN[2], "the sign")
  P.settle(game)
  P.input = nil
  L.check(odds == "PEN LVL 3  Rare 30%  Shiny 1/6", "the sign's chances (%s)", tostring(odds))
  L.pass("the garden pen's four looks and PEN LVL 3's chances")
end
