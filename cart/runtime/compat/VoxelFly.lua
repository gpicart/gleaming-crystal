-- Fly's bird and leaves in 3D (FlyFromAnim / FlyToAnim).  The 2D game draws
-- them through World:drawFlyAnim, but the mod's 3D frame never calls that:
-- its Gen2.worldCtx hands the pipeline a drawFx that only draws the emote
-- bubble, while its scene hides the player for as long as world.flyAnim is
-- up.  So in 3D the player vanished and nothing flew (gpicart's playtest,
-- 2026-11-18).  The cart wraps Gen2.worldCtx at run time so drawFx also
-- draws the flight: the engine's own drawing, on the Game Boy screen's
-- coordinates, moved so the bird's start (over the player) lands on the
-- player's cell projected, and scaled by the perspective there like the
-- emote bubble.  Drawn over the scene, as the mod's own field effects are.
local VoxelFly = {}

-- Where FlyFromAnim's bird starts on the Game Boy screen: its 16x16 icon at
-- (64, 60) (World.birdScreenPos with no offset), its feet at (72, 76), which
-- is where the player stands.
VoxelFly.ANCHOR_X, VoxelFly.ANCHOR_Y = 72, 76

-- The world point under the player: x, z (the map's plane) and height.
function VoxelFly.foot(player, groundAt, map)
  local px, py = player.px or 0, player.py or 0
  local height = 0
  if groundAt and map then
    local ok, h = pcall(groundAt, map, math.floor((px + 8) / 16), math.floor((py + 8) / 16))
    if ok and type(h) == "number" then height = h end
  end
  return px + 8, py + 8, height
end

-- The translation and scale that put the Game Boy screen point (ax, ay)
-- (the anchor plus the screen's origin) on (sx, sy) at `size`.
function VoxelFly.transform(sx, sy, size, ox, oy)
  local ax, ay = (ox or 0) + VoxelFly.ANCHOR_X, (oy or 0) + VoxelFly.ANCHOR_Y
  return sx - ax * size, sy - ay * size, size
end

-- Draws the flight through `project(wx, wz, height)` (drawFx's projector).
function VoxelFly.draw(world, project, scale, groundAt)
  if not (world and world.flyAnim and world.player and project) then return false end
  local wx, wz, height = VoxelFly.foot(world.player, groundAt, world.map)
  local sx, sy, perspective = project(wx, wz, height)
  if not sx then return false end
  local size = (scale or 1) * math.max(0.1, math.min(4, perspective or 1))
  local ox, oy = 0, 0
  if world.gbScreenOrigin then ox, oy = world:gbScreenOrigin() end
  local tx, ty, s = VoxelFly.transform(sx, sy, size, ox, oy)
  local G = love.graphics
  G.push()
  G.translate(tx, ty)
  G.scale(s, s)
  local ok = pcall(world.drawFlyAnim, world, 1, nil)
  G.pop()
  G.setColor(1, 1, 1, 1)
  return ok
end

-- Wraps the mod's Gen2.worldCtx (V: the mod's exported lib).
function VoxelFly.install(V)
  local ok, Gen2 = pcall(V.require, "Gen2")
  if not (ok and type(Gen2) == "table" and type(Gen2.worldCtx) == "function") then return false end
  if Gen2.cartFlyWrapped then return true end
  local okScene, Scene = pcall(V.require, "VoxelScene")
  local groundAt = okScene and type(Scene) == "table" and Scene.groundAt or nil
  local original = Gen2.worldCtx
  Gen2.worldCtx = function(world, ...)
    local ctx = original(world, ...)
    if type(ctx) == "table" and type(ctx.drawFx) == "function" then
      local drawFx = ctx.drawFx
      ctx.drawFx = function(project, scale)
        drawFx(project, scale)
        if world and world.flyAnim then
          pcall(VoxelFly.draw, world, project, scale, groundAt)
        end
      end
    end
    return ctx
  end
  Gen2.cartFlyWrapped = true
  return true
end

return VoxelFly
