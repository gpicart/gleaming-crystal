-- Polished's spin tiles: COLL_STOP_SPIN $80 and
-- COLL_SPIN_UP/DOWN/LEFT/RIGHT $81 to $84 (constants/collision_constants.asm),
-- Viridian's gym floor.
--
-- data/collision/collision_permissions.asm makes all five LAND_TILE; the
-- engine's table is Crystal's, where $80 to $84 are walls, so Blue's gym
-- could not be crossed.  engine/overworld/player_movement.asm:
--
--   * CheckSpinning (.CheckForced, before each step): on COLL_STOP_SPIN
--     wSpinning is cleared; on a spin tile it is the arrow's direction + 1;
--     on any other tile it is kept.  While it is set the step's direction
--     is forced to it (the d-pad is ignored), as on ice.
--   * .bump clears wSpinning: a slide ends against a wall or a person.
--   * The step is STEP_SPIN with SFX_SQUEAK: .spin plays the squeak and
--     steps turn_in_<dir>, a TurningStep, so the sprite turns under
--     OBJECT_ACTION_SPIN for the length of the step.  The cart moves the
--     player with the engine's forced step (the currents' arm of
--     .CheckTile) and adds both on each step taken while sliding
--    , with the engine's own spin action
--     (Player:scriptSpin, the one scripted turning steps use).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local SpinTiles = {}

SpinTiles.STOP = 0x80
SpinTiles.ARROWS = { [0x81] = "up", [0x82] = "down", [0x83] = "left", [0x84] = "right" }

-- wSpinning after a step onto `coll`, from `spinning` (a direction or nil).
function SpinTiles.next(spinning, coll)
  if coll == SpinTiles.STOP then return nil end
  return SpinTiles.ARROWS[coll] or spinning
end

function SpinTiles.isSpin(coll)
  return coll == SpinTiles.STOP or SpinTiles.ARROWS[coll] ~= nil
end

-- .spin: SFX_SQUEAK, then the turning step's spin for the step's length.
function SpinTiles.spinStep(world)
  local p = world.player
  if not (p and p.moving) then return false end
  if world.playSfxNamed then world:playSfxNamed("Sfx_Squeak") end
  if p.scriptSpin then p:scriptSpin(p.stepFrames or 16) end
  world.cartSpinSteps = (world.cartSpinSteps or 0) + 1
  return true
end

function SpinTiles.apply(Log)
  local CollPermissions = require("src.core.CollPermissions")
  local of = Patch.original(CollPermissions, "of")
  Patch.wrap(CollPermissions, "of", function(coll)
    if SpinTiles.isSpin(coll) then return CollPermissions.LAND end
    return of(coll)
  end)

  local Permissions = require("src.world.gen2.Permissions")
  local World = require("src.world.gen2.World")
  -- World:stepBody reads the forced direction from
  -- Permissions.currentDirection for the tile underfoot, with the player
  -- standing; the world being stepped is the one stepBody set.
  local stepping
  local stepBody = Patch.original(World, "stepBody")
  Patch.wrap(World, "stepBody", function(self, ...)
    stepping = self
    local a, b, c = stepBody(self, ...)
    stepping = nil
    return a, b, c
  end)
  local currentDirection = Patch.original(Permissions, "currentDirection")
  Patch.wrap(Permissions, "currentDirection", function(coll)
    local w = stepping
    if w then
      w.cartSpinning = SpinTiles.next(w.cartSpinning, coll)
      if w.cartSpinning then return w.cartSpinning end
    end
    return currentDirection(coll)
  end)
  -- .bump: a refused step ends the slide; a new map starts without one.
  local movePlayer = Patch.original(World, "movePlayer")
  Patch.wrap(World, "movePlayer", function(self, dir, ...)
    local result = movePlayer(self, dir, ...)
    if result == "blocked" or result == "edge" then
      self.cartSpinning = nil
    elseif self.cartSpinning and stepping == self then
      SpinTiles.spinStep(self)
    end
    return result
  end)
  local setMap = Patch.original(World, "setMap")
  Patch.wrap(World, "setMap", function(self, ...)
    self.cartSpinning = nil
    return setMap(self, ...)
  end)
  if Log then Log.say("spin tiles: Polished's $80-$84, walkable, the slide forced") end
  return true
end

return SpinTiles
