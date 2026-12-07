-- Playtest (2026-11-24): the doors in a gate's back wall in 3D
-- (compat/VoxelDoors.lua).  Walks Route 43 Gate's north door both ways with
-- Gmarc's mod on: up from the gate into the door, and down from Route 43
-- into the gate (the arrival stands on the door before stepping out), and
-- checks the player stands at floor level on the door cell.  A 3D shot of
-- each step, doors-<way>-<n>.png.
--
--   POLISHED_ROM=<rom> CRYSTAL_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxeldoors.lua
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

-- Walks `dir` from map `id` at (x, y), a shot every 3 frames; returns the
-- ground heights the player stood at on GATE's door cells.
local function walk(game, VoxelScene, Pipelines, way, id, x, y, dir)
  local world = game.world
  world:warpToMapId(id, x, y, dir)
  settle(game)
  Pipelines.setLevel("voxel", 1); L.U.wait(60)
  local onDoor = {}
  for i = 1, 12 do
    L.U.hold(game, dir, 3)
    local w = game.world
    local p = w.player
    local ok, h = pcall(VoxelScene.groundAt, w.map, p.cellX, p.cellY)
    L.say("%s %d: %s (%d,%d) ground %s", way, i, tostring(w.map and w.map.id), p.cellX, p.cellY, tostring(ok and h))
    if w.map and w.map.id == "ROUTE_43_GATE" and p.cellY == 0 then onDoor[#onDoor + 1] = ok and h or "error" end
    L.U.shot(game, ("%s/doors-%s-%02d.png"):format(L.out, way, i))
  end
  Pipelines.setLevel("voxel", 0); L.U.wait(5)
  return onDoor
end

return function(game)
  L.open("voxeldoors")
  L.game = game
  L.U.wait(30)
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then return L.pass("no voxel mod (%s): nothing to check", tostring(Voxel.state.reason)) end
  local Pipelines = require("src.render.Pipelines")
  local VoxelScene = Voxel.state.exports.lib.require("VoxelScene")
  for _, case in ipairs({
    { "out", "ROUTE_43_GATE", 4, 2, "up" },
    { "in", "ROUTE_43", 17, 29, "down" },
  }) do
    local onDoor = walk(game, VoxelScene, Pipelines, case[1], case[2], case[3], case[4], case[5])
    L.check(#onDoor > 0, "%s: the player stood on the door", case[1])
    for _, h in ipairs(onDoor) do L.check(h == 0, "%s: on the door at floor level (%s)", case[1], tostring(h)) end
  end
  L.pass("Route 43 Gate's door at floor level both ways")
end
