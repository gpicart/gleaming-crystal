-- Azalea's Spinarak carts: half steps and the follow in step
-- (HalfSteps.lua), on the engine's own Player, Npc and World.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local HalfSteps = require("cart.runtime.HalfSteps")
local RAM = require("cart.runtime.Addresses").ram
local Movement = require("src.script.gen2.Movement")
local Player = require("src.world.gen2.Player")
local NPC = require("src.world.gen2.Npc")
local World = require("src.world.gen2.World")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

HalfSteps.apply()
eq(Movement.decodeByte(0x69).dir, "half_up", "$69 is half_step_up")
eq(Movement.decodeByte(0x0d).dir, "up", "a plain step is the engine's")

local function mover(Class, extra)
  local ent = { cellX = 4, cellY = 10, px = 64, py = 160, facing = "down", moving = false, progress = 0,
    animClock = 0, turnTimer = 0, spriteYOffset = 0, timer = 100, kind = "stand" }
  for k, v in pairs(extra or {}) do ent[k] = v end
  return setmetatable(ent, { __index = Class })
end
local player = mover(Player, { fixedFacing = true })
local cart = mover(NPC)
local squeaks = 0
local world = setmetatable({ vm = { mem = { [RAM.wFollowInSync] = 1 } },
  followState = { leader = player, follower = cart },
  playSfxNamed = function() squeaks = squeaks + 1 end,
  objectEntity = function() return player end }, { __index = World })

-- One step of the stream, frame by frame; returns the frames it took.
local function ride(byte)
  world.moveState = { objectId = 0, bytes = { byte }, i = 1, sleep = 0 }
  world:updateMovement()
  local frames, arrived = 0, false
  while player.moving and frames < 99 do
    arrived = player:update() or arrived
    cart:update()
    frames = frames + 1
  end
  return frames, arrived
end
local function at(ent) return ("%d,%d %+d"):format(ent.cellX, ent.cellY, ent.spriteYOffset) end

local frames, arrived = ride(0x69)
eq(frames, 8, "the first half takes 8 frames")
check(not arrived, "and arrives nowhere")
eq(at(player), "4,10 -8", "same cell, drawn 8 pixels up")
eq(at(cart), "4,10 -8", "the cart with it")
eq(squeaks, 0, "with no squeak")
eq(player.facing, "down", "fix_facing holds")

frames, arrived = ride(0x0f)
eq(frames, 16, "a step across takes 16")
check(arrived, "and arrives")
eq(at(player), "5,10 -8", "still half a cell up")
eq(at(cart), "5,10 -8", "the cart beside the player's feet")
eq(squeaks, 1, "one squeak a step")
eq(player:walkPhase(), 0, "the rider stands")

ride(0x69)
eq(at(player), "5,9 +0", "the second half ends on the next cell")
eq(at(cart), "5,9 +0", "the cart too")
ride(0x68)
eq(at(player), "5,9 +8", "down: 8 pixels the other way")
ride(0x68)
eq(at(player), "5,10 +0", "and a whole cell down after the pair")

-- Halfway through a second half: 8 of 16 pixels up, 4 of the 8 back.
ride(0x69)
world.moveState = { objectId = 0, bytes = { 0x69 }, i = 1, sleep = 0 }
world:updateMovement()
for _ = 1, 8 do player:update() end
eq(player.py + player.spriteYOffset, 160 - 8 - 4, "the drawing moves at half the speed of the cell")

-- Off the carts everything is the engine's.
world:stopFollow()
eq(player.cartRiding, nil, "stopfollow lets the player walk")
world.vm.mem[RAM.wFollowInSync] = 0
local leader, follower = mover(Player), mover(NPC, { cellY = 11 })
world.followState = { leader = leader, follower = follower }
leader:scriptStep("up")
world:followStep(leader, 4, 10)
eq(follower.targetY, 10, "a plain follow takes the cell the leader left")

-- The cart is drawn under the rider: sorted higher, drawn where it was.
local Objects = require("cart.runtime.Objects")
local pad = { px = 0, py = 160, spriteYOffset = 0, def = { polishedMovement = "SPRITEMOVEDATA_SPINARAK_CART" } }
local person = { px = 0, py = 160, spriteYOffset = 0, def = { polishedMovement = "SPRITEMOVEDATA_STANDING_DOWN" } }
local seen
local Stage = { drawPeople = function() seen = { pad.py, pad.py + pad.spriteYOffset, person.py } end }
Objects.patchUnderfoot(Stage)
Stage.drawPeople({ npcs = { pad, person } })
check(seen[1] < seen[3] and seen[2] == 160, "the cart sorts under and stays in place")
check(pad.py == 160 and pad.spriteYOffset == 0, "and is put back after the drawing")

print(("polished_cart_halfsteps_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
