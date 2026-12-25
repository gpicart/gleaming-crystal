-- The Yellow Forest in 3D (playtest 2026-11-24: its jump ledges lay flat):
-- the solved heights around its ledges, and 3D shots of each ledge row and
-- its stairs.  Needs the voxel mod.
--
--   bash ~/bin/gleaming-driver.sh cart/tests/drivers/yellowforest3d.lua
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

-- { name, cell x, cell y, facing }
local SPOTS = {
  { "ledges-row40", 28, 44, "up" },
  { "ledges-col41", 37, 43, "right" },
  { "ledges-row30", 19, 33, "up" },
  { "ledges-row10", 48, 13, "up" },
  { "stairs-west", 7, 29, "up" },
  { "stairs-mid", 19, 31, "up" },
  { "stairs-east", 47, 23, "up" },
  { "rock-49-26", 49, 25, "down" },
  { "rock-32-26", 30, 26, "right" },
  { "rock-25-18", 25, 17, "down" },
  { "rock-50-13", 50, 12, "down" },
}

return function(game)
  L.open("yellowforest3d")
  L.game = game
  L.U.wait(30)
  local world = game.world
  local Pipelines = require("src.render.Pipelines")
  local VL = cartModule(game, "compat.VoxelLevels")
  local voxel = cartModule(game, "compat.Voxel").state
  if not voxel.api then return L.pass("no voxel mod (%s): nothing to draw", tostring(voxel.reason)) end
  local VoxelScene = voxel.exports.lib.require("VoxelScene")
  -- YF_NIGHT=1: the shots at 22:00, as the playtest saw them.
  if os.getenv("YF_NIGHT") == "1" then
    require("src.core.gen2.Clock").setTime(game.save, 22, 0)
  end
  local def = world.maps.YELLOW_FOREST
  for _, o in ipairs(def.objects or def.objectEvents or {}) do
    L.say("object %s %s at %s,%s", tostring(o.sprite or o.spriteName), tostring(o.movement), tostring(o.x),
      tostring(o.y))
  end
  world:warpToMapId("YELLOW_FOREST", 28, 44, "up")
  L.U.wait(30)
  local info = VL.forMap(world.map)
  L.check(info, "the forest's levels are solved")
  local function row(y, x0, x1)
    local out = {}
    for x = x0, x1 do
      local k, h = VL.heightAt(info, x * 2, y * 2)
      local _, h2 = VL.heightAt(info, x * 2, y * 2 + 1)
      out[#out + 1] = ("%s%d/%d"):format(k:sub(1, 1), h, h2)
    end
    L.say("row %d (%d..%d): %s", y, x0, x1, table.concat(out, " "))
  end
  for y = 38, 44 do row(y, 26, 44) end
  local _, up = VL.heightAt(info, 28 * 2, 39 * 2)
  local _, down = VL.heightAt(info, 28 * 2, 42 * 2)
  -- The shapes the mesher gets down one tile column across the ledges.
  local TileShape = cartModule(game, "compat.Voxel").state.exports.lib.require("TileShape")
  local shapes = TileShape.forMap(world.map)
  for _, tx in ipairs({ 56, 82 }) do
    for ty = 77, 86 do
      local t = world.map:tileAt(tx, ty)
      local s = TileShape.at(world.map, shapes, t, tx, ty)
      L.say("shape %d,%d tile %s: class %s h %s art %s flat %s", tx, ty, tostring(t), tostring(s and s.class),
        tostring(s and s.h), tostring(s and s.art), tostring(s and s.flat))
    end
  end
  for _, s in ipairs(SPOTS) do
    world:warpToMapId("YELLOW_FOREST", s[2], s[3], s[4])
    L.U.wait(20)
    Pipelines.setLevel("voxel", 1); L.U.wait(60)
    local p = world.player
    local okG, gh = pcall(VoxelScene.groundAt, world.map, p.cellX, p.cellY)
    L.say("%s: player at %d,%d ground %s", s[1], p.cellX, p.cellY, tostring(okG and gh))
    L.U.shot(game, ("%s/yf-%s.png"):format(L.out, s[1]))
    -- the mod's lowest angle, where a drop reads best
    if s[1]:match("^ledges") then
      Pipelines.setLevel("voxel", 3); L.U.wait(60)
      L.U.shot(game, ("%s/yf-%s-low.png"):format(L.out, s[1]))
    end
    Pipelines.setLevel("voxel", 0); L.U.wait(10)
  end
  L.check(up > down, "the floor above the ledges (%d) stands over the one below (%d)", up, down)
  L.pass("yellow forest shots")
end
