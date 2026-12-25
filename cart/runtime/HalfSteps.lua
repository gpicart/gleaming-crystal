-- Polished 3.3.0's half steps and its follow in step: the Spinarak carts of
-- Azalea's gym.
--
-- half_step_down ($68) and half_step_up ($69), HalfStep in
-- engine/overworld/movement.asm.  They come in pairs, with other steps
-- between.  The first moves only the drawing, 8 pixels in 8 frames; the
-- object stays on its cell.  The second is a whole step during which the
-- drawing gives those 8 pixels back.  So the ride runs half a cell off the
-- grid in between.
--
-- wFollowInSync: `follow` with the two on the same cell.  The follower takes
-- the leader's own step at the same time, instead of the cell the leader
-- left, and each step squeaks (DoStepSideEffect).
-- The rider is drawn over the cart (Objects.patchUnderfoot).
--
-- The other two half steps, left and right, are not in any list
-- (ScriptLink.STEPS walks them).
local PREFIX = ((...) or "cart.runtime."):match("^(.-runtime%.)")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local RAM = require(PREFIX .. "Addresses").ram
local HalfSteps = {}

HalfSteps.BYTES = { [0x68] = "half_down", [0x69] = "half_up" }
HalfSteps.DIRECTION = { half_down = "down", half_up = "up" }
HalfSteps.PIXELS = { half_down = 8, half_up = -8 }
HalfSteps.FRAMES = 8

-- The first of the pair: a step of 8 frames onto the object's own cell.
local function startFirst(ent, dir)
  local facing = HalfSteps.DIRECTION[dir]
  if not ent.fixedFacing and not ent.sliding then ent.facing = facing end
  ent.targetX, ent.targetY = ent.cellX, ent.cellY
  ent.moving, ent.progress = true, 0
  ent.cartHalf = { from = 0, to = HalfSteps.PIXELS[dir], first = true, stepFrames = ent.stepFrames }
  ent.stepFrames = HalfSteps.FRAMES
  return true
end

-- An object's scriptStep with the two half directions; `step` is the
-- engine's.
function HalfSteps.step(step, ent, dir)
  if ent.moving then return false end
  ent.cartStepDir = dir
  local whole = HalfSteps.DIRECTION[dir]
  if not whole then return step(ent, dir) end
  local offset = ent.cartHalfY or 0
  if offset == 0 then return startFirst(ent, dir) end
  if not step(ent, whole) then return false end
  ent.cartHalf = { from = offset, to = 0 }
  return true
end

-- The drawing's offset partway through a half step.
function HalfSteps.offsetAt(half, progress, frames)
  local moved = (half.to - half.from) * math.min(progress / frames, 1)
  return half.from + (moved < 0 and math.ceil(moved) or math.floor(moved))
end

-- After the engine's own update.  Returns true when a first half just
-- ended: the object has not arrived anywhere.
function HalfSteps.settle(ent)
  local half = ent.cartHalf
  if half and ent.moving then
    ent.spriteYOffset = HalfSteps.offsetAt(half, ent.progress, ent.stepFrames or 16)
    return false
  end
  if half then
    ent.cartHalf = nil
    ent.cartHalfY = half.to ~= 0 and half.to or nil
    if half.first then ent.stepFrames = half.stepFrames end
  end
  if half or ent.cartHalfY then ent.spriteYOffset = ent.cartHalfY or 0 end
  return half ~= nil and half.first == true
end

function HalfSteps.inSync(world)
  local mem = world.vm and world.vm.mem
  return mem ~= nil and (mem[RAM.wFollowInSync] or 0) ~= 0
end

-- The leader has just started a step: the follower takes the same one.
function HalfSteps.followInSync(world, leader)
  local state = world.followState
  if not (state and state.leader == leader) then return end
  leader.cartRiding = true
  if not (leader.cartHalf and leader.cartHalf.first) then world:playSfxNamed("Sfx_Squeak") end
  local follower = state.follower
  if not (follower and follower.scriptStep) or follower.moving then return end
  follower.fixedFacing, follower.sliding = true, true
  follower:scriptStep(leader.cartStepDir)
end

local function patchMover(Class)
  local step = Patch.original(Class, "scriptStep")
  Patch.wrap(Class, "scriptStep", function(self, dir) return HalfSteps.step(step, self, dir) end)
  local update = Patch.original(Class, "update")
  Patch.wrap(Class, "update", function(self, ...)
    local arrived = update(self, ...)
    if (self.cartHalf or self.cartHalfY) and HalfSteps.settle(self) then return false end
    return arrived
  end)
end

-- The player has no SLIDING_F in the engine: a rider holds the standing
-- frame.
local function patchRider(Player)
  local phase = Patch.original(Player, "walkPhase")
  Patch.wrap(Player, "walkPhase", function(self, ...)
    if self.cartRiding then return 0 end
    return phase(self, ...)
  end)
end

local function patchFollow(World)
  local follow = Patch.original(World, "followStep")
  Patch.wrap(World, "followStep", function(self, leader, ...)
    if HalfSteps.inSync(self) then return HalfSteps.followInSync(self, leader) end
    return follow(self, leader, ...)
  end)
  local stop = Patch.original(World, "stopFollow")
  Patch.wrap(World, "stopFollow", function(self, ...)
    local leader = self.followState and self.followState.leader
    if leader then leader.cartRiding = nil end
    return stop(self, ...)
  end)
end

function HalfSteps.apply()
  local Movement = require("src.script.gen2.Movement")
  local decode = Patch.original(Movement, "decodeByte")
  Patch.wrap(Movement, "decodeByte", function(byte)
    local dir = HalfSteps.BYTES[byte]
    if dir then return { kind = "step", dir = dir } end
    return decode(byte)
  end)
  local Player = require("src.world.gen2.Player")
  patchMover(Player)
  patchMover(require("src.world.gen2.Npc"))
  patchRider(Player)
  patchFollow(require("src.world.gen2.World"))
end

return HalfSteps
