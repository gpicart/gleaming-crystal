-- Polished's sideways stairs: COLL_STAIRS_RIGHT_DOWN $c0, _LEFT_DOWN $c1,
-- _RIGHT_UP $c2 and _LEFT_UP $c3 (constants/collision_constants.asm), which
-- 3.3.0 puts on its maps for the first time: the steps between Olivine City
-- and the lighthouse's yard, the only way to the lighthouse on foot.
--
-- engine/overworld/player_movement.asm's .TryStairs runs after .TryStep and
-- .TryJump: standing ON such a tile and facing its side, the refused step is
-- a STEP_STAIRS (DiagonalStairsStep, StepFunction_PlayerStairs), two cells
-- across and one down or up.  The engine is Crystal's and has no such step,
-- so the player only bumped against the rail.  The cart takes it at the end
-- of World:tryLedgeJump, which is where the engine's .TryJump gives up.
--
-- The ROM slides the sprite's height while it walks across; here the player
-- goes straight to the landing cell, which draws the same diagonal.  The
-- landing is checked, as the engine does for a ledge.
--
-- In Crystal $c0 to $c7 are a second set of side walls, so a stairs' tile
-- also shut one of its sides.  Polished's HI_NYBBLE_SIDE_WALLS is $b0 alone
-- (home/map.asm, GetMovementPermissions).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local SideStairs = {}

SideStairs.STEPS = {
  [0xc0] = { dir = "right", dx = 2, dy = 1 },
  [0xc1] = { dir = "left", dx = -2, dy = 1 },
  [0xc2] = { dir = "right", dx = 2, dy = -1 },
  [0xc3] = { dir = "left", dx = -2, dy = -1 },
}

-- The cell the stairs under (x, y) lead to when walked towards `dir`, or nil.
function SideStairs.landing(coll, dir, x, y)
  local step = SideStairs.STEPS[coll]
  if not (step and step.dir == dir) then return nil end
  return x + step.dx, y + step.dy
end

local function taken(world, x, y)
  for _, e in ipairs(world.entities or {}) do
    if e ~= world.player and ((e.cellX == x and e.cellY == y)
        or (e.moving and e.targetX == x and e.targetY == y)) then
      return true
    end
  end
  return false
end

-- .TryStairs: true when the player starts up or down the stairs.
function SideStairs.try(world, dir, frames)
  local p, map = world.player, world.map
  local x, y = SideStairs.landing(map:cellCollision(p.cellX, p.cellY), dir, p.cellX, p.cellY)
  if not x or not map:inBounds(x, y) or not map:isWalkable(x, y) or taken(world, x, y) then
    return false
  end
  p.targetX, p.targetY = x, y
  p.moving, p.bumpFrames, p.progress = true, nil, 0
  p.stepFrames = frames * 2
  return true
end

function SideStairs.isStairs(coll)
  return type(coll) == "number" and coll >= 0 and math.floor(coll % 256 / 16) == 0xc
end

function SideStairs.apply(Log)
  local Permissions = require("src.world.gen2.Permissions")
  local isSideWall = Patch.original(Permissions, "isSideWall")
  Patch.wrap(Permissions, "isSideWall", function(coll)
    return not SideStairs.isStairs(coll) and isSideWall(coll)
  end)
  local World = require("src.world.gen2.World")
  local Player = require("src.world.gen2.Player")
  local tryLedgeJump = Patch.original(World, "tryLedgeJump")
  Patch.wrap(World, "tryLedgeJump", function(self, dir, ...)
    return tryLedgeJump(self, dir, ...)
      or SideStairs.try(self, dir, Player.STEP_FRAMES or 16)
  end)
  if Log then Log.say("sideways stairs: Polished's $c0-$c3, two cells across and one up or down") end
  return true
end

return SideStairs
