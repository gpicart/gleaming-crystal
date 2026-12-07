-- Signs in 3D (playtest 2026-12-02: several signs stood as a cube wearing
-- the board's drawing on every face).  Warps below each sign of SIGN_SHOTS
-- ("MAP:x,y MAP:x,y ...", the sign's cell) and takes a 2D and a 3D shot,
-- sign-<map>-<x>-<y>-2d.png / -3d.png.  Run a few signs per process: a
-- driver that warps through many maps runs out of memory.
--
--   tools/voxel_mod.sh
--   SIGN_SHOTS="ROUTE_22:5,9" POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelsigns.lua
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local function settle(game)
  for _ = 1, 600 do
    local w = game.world
    local busy = w and (w.mapSetup or (w.vm and w.vm.running and w.vm:running()) or w.textbox or w.choicebox)
    if w and not busy then return end
    if w and (w.textbox or w.choicebox) then L.U.tap(game, "b") end
    L.U.wait(2)
  end
end

return function(game)
  L.open("voxelsigns")
  L.game = game
  L.U.wait(30)
  local world = game.world
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then return L.pass("no voxel mod (%s)", tostring(Voxel.state.reason)) end
  local V = Voxel.state.exports.lib
  local Mesher = V.require("ChunkMesher")
  local Pipelines = require("src.render.Pipelines")
  world.mapScenes = world.mapScenes or {}
  world.mapScenes.ELMS_LAB, world.mapScenes.PLAYERS_HOUSE_1F, world.mapScenes.NEW_BARK_TOWN = 6, 1, 1
  local taken = 0
  for map, x, y in (os.getenv("SIGN_SHOTS") or ""):gmatch("([%w_]+):(%d+),(%d+)") do
    x, y = tonumber(x), tonumber(y)
    local def = world.maps[map]
    if def then
      local dy = tonumber(os.getenv("SIGN_DY") or "2")
      world:warpToMapId(map, x, math.min(def.height * 2 - 1, y + dy), "up")
      settle(game)
      L.U.wait(10)
      local base = ("%s/sign-%s-%d-%d"):format(L.out, map, x, y)
      Pipelines.setLevel("voxel", 0); L.U.wait(10)
      L.U.shot(game, base .. "-2d.png")
      Pipelines.setLevel("voxel", 1); L.U.wait(30)
      for _ = 1, 300 do
        if Mesher.pending() == 0 then break end
        L.U.wait(5)
      end
      L.U.wait(20)
      L.U.shot(game, base .. "-3d.png")
      Pipelines.setLevel("voxel", 0)
      taken = taken + 1
      collectgarbage("collect")
    else
      L.say("no map %s", map)
    end
  end
  return L.pass("%d signs pictured", taken)
end
