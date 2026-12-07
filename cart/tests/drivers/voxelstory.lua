-- Phase 23, PR 4: the story in 3D (docs/dev/phase23-plan.md).
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelstory.lua
--
-- With Gmarc's Gen 2 Voxel Mod installed: cherrygrove.lua's run (the lab,
-- Route 29, Mr. Pokemon, the rival, every battle staged on the map) with the
-- 3D mode on from the bedroom; then, in Cherrygrove, the mod's first-person
-- and over-the-shoulder rungs, one shot each.  Without the mod it passes at
-- once: the battery runs it either way.  It is the battery's only story run
-- in 3D, and the shortest, because the software renderer is slow.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local function rung(Pipelines, label)
  for level = 0, Pipelines.maxLevel("voxel") do
    if Pipelines.levelLabel("voxel", level) == label then return level end
  end
end

return function(game)
  L.open("voxelstory")
  L.game = game
  L.U.wait(10)
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then
    return L.pass("no voxel mod (%s): nothing to play in 3D", tostring(Voxel.state.reason))
  end
  local Pipelines = require("src.render.Pipelines")
  Pipelines.setLevel("voxel", 1)
  L.check(Pipelines.level("voxel") == 1, "the 3D mode is on (%s)", tostring(Pipelines.levelLabel("voxel", 1)))
  local frames = Voxel.state.overlayFrames or 0

  VOXEL_STORY = true
  local log = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/cherrygrove.lua")(game)
  VOXEL_STORY = nil
  L.open("voxelstory")
  L.check(Pipelines.level("voxel") == 1, "still in 3D after the story")
  L.check(type(log) == "table" and #log > 0, "cherrygrove.lua's run, %d battles", type(log) == "table" and #log or 0)
  L.check((Voxel.state.overlayFrames or 0) > frames, "the frames were the mod's (%d with the cart's overlays)",
    (Voxel.state.overlayFrames or 0) - frames)
  L.U.shot(game, L.out .. "/voxelstory-cherrygrove.png")

  -- The mod's first-person rung and the one over the shoulder.
  for _, label in ipairs({ "1ST", "3RD" }) do
    local level = rung(Pipelines, label)
    L.check(level ~= nil, "the mod has a %s rung", label)
    Pipelines.setLevel("voxel", level)
    L.U.wait(60)
    L.check(Pipelines.level("voxel") == level, "on %s (level %d)", label, level)
    L.U.shot(game, L.out .. "/voxelstory-" .. label:lower() .. ".png")
    L.U.hold(game, "up", 32)
    L.U.wait(20)
    L.say("%s: walked to %s,%s on %s", label, tostring(game.world.player.cellX),
      tostring(game.world.player.cellY), tostring(game.world.map.id))
  end
  Pipelines.setLevel("voxel", 0)
  L.pass("the lab to the rival in 3D, the first-person and shoulder views")
end
