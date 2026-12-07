-- Goldenrod's Radio Tower door in 3D (compat/VoxelHidden.lua): stepping onto
-- the door runs GoldenrodCityPanUpScript, which hides the player and walks
-- it seven steps up to pan the camera before the warp.  The hidden player
-- must not be drawn on the way, and the warp must still land in
-- RADIO_TOWER_1F.  SHOT_DIR gets shot-radio-pan.png, taken mid-pan.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("radiotowerpan")
  L.game = game
  L.U.wait(30)
  local world = game.world
  L.check(world and world.map, "the world is up")
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then return L.pass("no voxel mod (%s): nothing to draw", tostring(Voxel.state.reason)) end
  require("src.render.Pipelines").setLevel("voxel", 1)
  world.checkTrainerBattle = function() return false end
  world:warpToMapId("GOLDENROD_CITY", 9, 16, "up")
  L.waitFor("Goldenrod", function() return world.map.id == "GOLDENROD_CITY" and not world.mapSetup end, 600)
  L.U.wait(30)
  L.U.hold(game, "up", 16)
  L.waitFor("the pan hides the player", function() return world.playerHidden end, 300)
  L.U.wait(40)
  L.U.shot(game, L.out .. "/shot-radio-pan.png")
  local VoxelHidden = cartModule(game, "compat.VoxelHidden")
  local visible = VoxelHidden.visible(world)
  local shown = false
  for _, e in ipairs(visible or world.entities) do shown = shown or e == world.player end
  L.check(not shown, "the hidden player is left out of the 3D frame")
  L.waitFor("the warp into the tower", function() return world.map.id == "RADIO_TOWER_1F" end, 900)
  L.check(not world.playerHidden, "the player is seen again inside")
  require("src.render.Pipelines").setLevel("voxel", 0)
  L.pass("the Radio Tower pan hides the player in 3D and still warps inside")
end
