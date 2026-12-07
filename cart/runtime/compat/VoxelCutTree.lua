-- Cut's split tree in 3D (CutTreeAnim.lua, PR #405).  The 2D game draws it
-- through World:drawFlyAnim, but the mod's 3D frame never calls that: its
-- Gen2.worldCtx hands the pipeline a drawFx that only draws the emote
-- bubble.  The cart wraps Gen2.worldCtx at run time so drawFx also draws the
-- split, standing on the tree's cell (the foot the mod gives a character's
-- card: the cell's centre, at its ground height), scaled by the
-- perspective there like the emote bubble.  Drawn over the scene, as the
-- mod's own field effects are.
local runtime = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".")

local VoxelCutTree = {}

-- The world point under the split: x, z (the map's plane) and height.
function VoxelCutTree.foot(anim, groundAt, map)
  local px, py = anim.px or 0, anim.py or 0
  local height = 0
  if groundAt and map then
    local ok, h = pcall(groundAt, map, math.floor((px + 8) / 16), math.floor((py + 8) / 16))
    if ok and type(h) == "number" then height = h end
  end
  return px + 8, py + 8, height
end

-- A billboard for CutTreeAnim.draw at scale 1: its (fx, fy) foot, in world
-- pixels off the camera, lands on the projected point.
function VoxelCutTree.billboard(sx, sy, size)
  return function(fx, fy, body)
    local G = love.graphics
    G.push()
    G.translate(sx, sy)
    G.scale(size, size)
    G.translate(-fx, -fy)
    body()
    G.pop()
  end
end

-- Draws the split through `project(wx, wz, height)` (drawFx's projector).
function VoxelCutTree.draw(world, project, scale, Anim, groundAt)
  local anim = world and world.cartCutTree
  if not (anim and project) then return false end
  local wx, wz, height = VoxelCutTree.foot(anim, groundAt, world.map)
  local sx, sy, perspective = project(wx, wz, height)
  if not sx then return false end
  local size = (scale or 1) * math.max(0.1, math.min(4, perspective or 1))
  Anim.draw(world, 1, VoxelCutTree.billboard(sx, sy, size))
  return true
end

-- Wraps the mod's Gen2.worldCtx (V: the mod's exported lib).
function VoxelCutTree.install(V)
  local ok, Gen2 = pcall(V.require, "Gen2")
  if not (ok and type(Gen2) == "table" and type(Gen2.worldCtx) == "function") then return false end
  if Gen2.cartCutTreeWrapped then return true end
  local okScene, Scene = pcall(V.require, "VoxelScene")
  local groundAt = okScene and type(Scene) == "table" and Scene.groundAt or nil
  local Anim = require(runtime .. ".CutTreeAnim")
  local original = Gen2.worldCtx
  Gen2.worldCtx = function(world, ...)
    local ctx = original(world, ...)
    if type(ctx) == "table" and type(ctx.drawFx) == "function" then
      local drawFx = ctx.drawFx
      ctx.drawFx = function(project, scale)
        drawFx(project, scale)
        if world and world.cartCutTree then
          pcall(VoxelCutTree.draw, world, project, scale, Anim, groundAt)
        end
      end
    end
    return ctx
  end
  Gen2.cartCutTreeWrapped = true
  return true
end

return VoxelCutTree
