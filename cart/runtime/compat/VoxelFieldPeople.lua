-- The trainers on the gym battlefield, in 3D (docs/dev/gym-battlefield-v2-plan.md,
-- PR 1).
--
-- Gmarc's Gen 2 Voxel Mod draws nobody in a 3D battle: its
-- `BattleScene.render` draws the map, the two Pokemon as cards facing the
-- camera and the move effects.  On the cart's battlefields
-- (compat/VoxelField.lua) the foe trainer stands behind their Pokemon as
-- their sprite from the 3D map: the same card the mod draws in free roam
-- (`SpriteBillboards.pose`, the sprite's own sheet), facing the camera.
-- They stand still for the whole battle.  The player can stand too.  Both
-- are off (`FOE`, `PLAYER`: see there).
--
-- How, without changing the mod: the cart wraps `BattleScene.render` (to
-- know a battle frame is being drawn on a battlefield, and its arena) and
-- `Voxel3D.draw`.  Right after the first Pokemon card of the frame is drawn
-- (its texture is one of the frame's two pictures), the trainers are drawn
-- with the same draw call, depth test and pull, so walls and Pokemon cover
-- them as they cover each other.  Nothing is drawn on any other map, with
-- GYM FIELD off (the battle is then on the gym's floor), or when the mod's
-- functions are not what this module expects.
local VoxelFieldPeople = {}

-- One cell behind each Pokemon, on the court's axis (decision 1).
VoxelFieldPeople.GAP = 16
-- The sprite's size against the world: 1 is the free roam's.  At 1 a
-- leader stands as tall as a Pokemon's whole picture; three quarters reads
-- as a person behind a Pokemon (PR 1's shots).
VoxelFieldPeople.SCALE = 0.75
-- Whether the foe stands.  gpicart chose nobody on the field (2026-11-18,
-- after PR 2's shots: the trainer stood behind or over their Pokemon), so
-- with both switches off VoxelField does not install the draw at all.
VoxelFieldPeople.FOE = false
-- Whether the player stands too.  The camera sits right behind the
-- player's Pokemon, so the player's card is either huge and cut by the
-- screen's edge and the cards, or out of the frame (PR 1's shots, behind,
-- beside and far): off unless gpicart chooses otherwise.
VoxelFieldPeople.PLAYER = false
-- The player: behind their Pokemon (0), or beside it, a cell to one side
-- of the court's axis (1 or -1: to the right or left of the line from the
-- player's Pokemon to the foe's).
VoxelFieldPeople.PLAYER_SIDE = 0

-- What happened, for drivers: { installed, frames, drawn = { foe, player },
-- error }.
VoxelFieldPeople.state = {}

-- The two places in world pixels, {x, z} each, from the mod's arena
-- (`arena.enemy`, `arena.player`: the Pokemon's cell centres): `gap`
-- further out along the line between the two Pokemon.
function VoxelFieldPeople.places(arena, gap, side)
  if type(arena) ~= "table" or type(arena.enemy) ~= "table" or type(arena.player) ~= "table" then
    return nil
  end
  gap = gap or VoxelFieldPeople.GAP
  local ex, ez = arena.enemy[1], arena.enemy[2]
  local px, pz = arena.player[1], arena.player[2]
  local dx, dz = ex - px, ez - pz
  local len = math.sqrt(dx * dx + dz * dz)
  if len == 0 then return nil end
  dx, dz = dx / len, dz / len
  side = side or VoxelFieldPeople.PLAYER_SIDE
  local player = { px - dx * gap, pz - dz * gap }
  if side ~= 0 then
    -- the right of the direction (dx, dz) on the map (x east, z south)
    player = { px - dz * gap * side, pz + dx * gap * side }
  end
  return { foe = { ex + dx * gap, ez + dz * gap }, player = player }
end

-- The facing that shows the sprite's front (foe) or back (player) to an
-- eye looking from the player's side: the direction from the foe toward
-- the player, as one of the four.
function VoxelFieldPeople.facings(arena)
  local dx = arena.player[1] - arena.enemy[1]
  local dz = arena.player[2] - arena.enemy[2]
  local toPlayer
  if math.abs(dx) > math.abs(dz) then toPlayer = dx > 0 and "right" or "left"
  else toPlayer = dz > 0 and "down" or "up" end
  local back = { down = "up", up = "down", left = "right", right = "left" }
  return toPlayer, back[toPlayer]
end

-- The foe trainer on the world: the person in the cell the player faces
-- (a trainer who spotted the player walks up to them, and the player
-- turns), or else the nearest person within two cells.
local STEP = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }
function VoxelFieldPeople.foeOf(world)
  local p = world and world.player
  if not p then return nil end
  local d = STEP[p.facing]
  if d and world.npcAt then
    local ok, npc = pcall(world.npcAt, world, p.cellX + d[1], p.cellY + d[2])
    if ok and npc then return npc end
  end
  local best, bestD
  for _, e in ipairs(world.entities or {}) do
    if e ~= p and e.cellX and e.cellY then
      local dd = math.abs(e.cellX - p.cellX) + math.abs(e.cellY - p.cellY)
      if dd <= 2 and (not bestD or dd < bestD) then best, bestD = e, dd end
    end
  end
  return best
end

-- The matrix of a standing card: feet on (x, y, z), turned to the eye
-- like the Pokemon cards (`yaw`), mirrored for a right-facing frame, the
-- card's 0..16 width centred.
function VoxelFieldPeople.matrix(Mat4, x, y, z, yaw, mirror, scale)
  local m = Mat4.mul(Mat4.translate(x, y, z), Mat4.rotateY(yaw))
  scale = scale or 1
  if scale ~= 1 then m = Mat4.mul(m, Mat4.scale(scale, scale, scale)) end
  if mirror then m = Mat4.mul(m, Mat4.scale(-1, 1, 1)) end
  return Mat4.mul(m, Mat4.translate(-8, 0, 0))
end

-- `isField(mapId)`: whether a map is one of the cart's battlefields.
function VoxelFieldPeople.install(V, isField, Log)
  local need = { "BattleScene", "Voxel3D", "SpriteBillboards", "BattleBillboard", "Mat4", "Gen2" }
  local M = {}
  for _, name in ipairs(need) do
    local ok, mod = pcall(V.require, name)
    if not (ok and type(mod) == "table") then
      VoxelFieldPeople.state = { reason = "no " .. name }
      if Log then Log.say("voxel: nobody on the battlefield (the mod has no %s)", name) end
      return false
    end
    M[name] = mod
  end
  local Scene, Voxel3D, SB, BB, Mat4, Gen2 = M.BattleScene, M.Voxel3D, M.SpriteBillboards, M.BattleBillboard,
    M.Mat4, M.Gen2
  if type(Scene.render) ~= "function" or type(Voxel3D.draw) ~= "function" or type(SB.pose) ~= "function"
      or type(BB.yawToward) ~= "function" or type(Gen2.poseFor) ~= "function"
      or type(Scene.groundY) ~= "function" then
    VoxelFieldPeople.state = { reason = "the mod's draw is not as read" }
    if Log then Log.say("voxel: nobody on the battlefield (%s)", VoxelFieldPeople.state.reason) end
    return false
  end
  if Scene.cartFieldPeople then return false end
  Scene.cartFieldPeople = true
  VoxelFieldPeople.state = { installed = true, frames = 0, drawn = {} }
  local S = VoxelFieldPeople.state
  local render, draw = Scene.render, Voxel3D.draw
  local frame = nil

  local function person(world, e, isPlayer, at, facing, groundY)
    local pose = Gen2.poseFor(e, world.map, isPlayer)
    local sprite = pose()
    if not (sprite and sprite.def) then return false end
    local mesh, mirror = SB.pose(sprite, facing, 0, false)
    if not mesh then return false end
    local tex = sprite.resolveImage and sprite:resolveImage() or sprite.image
    if not tex then return false end
    local yaw = BB.yawToward(at[1], at[2], Voxel3D.eye)
    draw(mesh, tex, VoxelFieldPeople.matrix(Mat4, at[1], groundY, at[2], yaw, mirror, VoxelFieldPeople.SCALE),
      BB.PULL)
    return true
  end

  local function people(f)
    f.done = true
    local world, arena = f.state, f.arena
    local at = VoxelFieldPeople.places(arena)
    if not at then return end
    local foeFacing, playerFacing = VoxelFieldPeople.facings(arena)
    local gy = Scene.groundY(arena.map, arena)
    local foe = VoxelFieldPeople.foeOf(world)
    S.drawn.foe = VoxelFieldPeople.FOE and foe ~= nil and person(world, foe, false, at.foe, foeFacing, gy) or false
    S.drawn.player = VoxelFieldPeople.PLAYER and world.player ~= nil
      and person(world, world.player, true, at.player, playerFacing, gy) or false
    S.frames = S.frames + 1
  end

  Scene.render = function(state, arena, textures, ...)
    local on = arena and arena.map and arena.map.id and isField(arena.map.id) and textures
    if not on then return render(state, arena, textures, ...) end
    frame = { state = state, arena = arena, textures = textures }
    local results = { pcall(render, state, arena, textures, ...) }
    frame = nil
    if not results[1] then error(results[2], 0) end
    return unpack(results, 2)
  end
  Voxel3D.draw = function(mesh, tex, ...)
    local r = { draw(mesh, tex, ...) }
    local f = frame
    if f and not f.done and tex ~= nil then
      local t = f.textures
      local mon = (t.enemy and t.enemy.canvas == tex) or (t.player and t.player.canvas == tex)
      if mon then
        local ok, err = pcall(people, f)
        if not ok and not S.error then
          S.error = tostring(err)
          if Log then Log.say("voxel: the trainers on the battlefield failed (%s)", S.error) end
        end
      end
    end
    return unpack(r)
  end
  if Log then Log.say("voxel: the trainers stand on the battlefield") end
  return true
end

return VoxelFieldPeople
