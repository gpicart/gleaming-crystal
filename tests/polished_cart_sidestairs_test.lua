-- Polished's sideways stairs (cart/runtime/SideStairs.lua): Olivine's way to
-- the lighthouse's yard, $c2 at (29,23) and $c1 at (31,22).
--
--   luajit tests/polished_cart_sidestairs_test.lua
package.path = "./?.lua;./.upstream/?.lua;" .. package.path

local SideStairs = require("cart.runtime.SideStairs")
local passed, failed = 0, 0
local function eq(got, want, label)
  if got == want then passed = passed + 1 return end
  failed = failed + 1
  print(("FAIL %s: got %s, want %s"):format(label, tostring(got), tostring(want)))
end

local function at(coll, dir)
  local x, y = SideStairs.landing(coll, dir, 10, 10)
  return x and (x .. "," .. y) or "none"
end
eq(at(0xc0, "right"), "12,11", "right and down")
eq(at(0xc1, "left"), "8,11", "left and down")
eq(at(0xc2, "right"), "12,9", "right and up")
eq(at(0xc3, "left"), "8,9", "left and up")
eq(at(0xc2, "left"), "none", "the other side is not the stairs'")
eq(at(0xc2, "up"), "none", "nor is up")
eq(at(0x00, "right"), "none", "a plain floor has none")

-- A world of Olivine's two cells, with the rail between them.
local function newWorld(x, y, entities)
  local coll = { ["29,23"] = 0xc2, ["31,22"] = 0xc1 }
  return {
    player = { cellX = x, cellY = y, progress = 9, bumpFrames = 1 },
    entities = entities,
    map = {
      cellCollision = function(_, cx, cy) return coll[cx .. "," .. cy] or 0x07 end,
      inBounds = function() return true end,
      isWalkable = function(_, cx, cy) return coll[cx .. "," .. cy] ~= nil end,
    },
  }
end

local world = newWorld(29, 23)
eq(SideStairs.try(world, "right", 16), true, "up to the yard")
local p = world.player
eq(p.targetX .. "," .. p.targetY, "31,22", "lands past the rail")
eq(p.moving, true, "walking")
eq(p.progress, 0, "from the start")
eq(p.stepFrames, 32, "two cells' time")
eq(p.jumping, nil, "it is no hop")

world = newWorld(31, 22)
eq(SideStairs.try(world, "left", 16), true, "and back down")
eq(world.player.targetX .. "," .. world.player.targetY, "29,23", "to the city")
eq(SideStairs.try(newWorld(31, 22), "right", 16), false, "facing away: a bump")
eq(SideStairs.try(newWorld(29, 23, { { cellX = 31, cellY = 22 } }), "right", 16), false, "somebody on the landing")
local walker = { cellX = 32, cellY = 22, moving = true, targetX = 31, targetY = 22 }
eq(SideStairs.try(newWorld(29, 23, { walker }), "right", 16), false, "or walking onto it")

-- The seam: the ledge's hop first, the stairs when there is none.
SideStairs.apply()
local World = require("src.world.gen2.World")
world = newWorld(29, 23)
eq(World.tryLedgeJump(world, "right"), true, "World:tryLedgeJump takes the stairs")
eq(world.player.targetX, 31, "to the landing")
eq(World.tryLedgeJump(newWorld(29, 23), "left"), false, "and refuses what is neither")

-- $c0 to $c7 are side walls in Crystal and none in Polished.
local Permissions = require("src.world.gen2.Permissions")
eq(Permissions.isSideWall(0xc2), false, "the stairs are no side wall")
eq(Permissions.isSideWall(0xb2), true, "$b2 still is")
eq(Permissions.sideBlocks(0xc1), nil, "nothing shuts the way off them")
eq(Permissions.neighborBlocks("down", 0xc2), nil, "nor the way onto them")

print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
