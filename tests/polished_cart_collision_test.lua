-- Polished's collision permissions (cart/runtime/Collision.lua): the
-- elevator panel $d1 is a wall, the spin tiles are floor, the rest is as the
-- engine's Crystal table where Polished kept it.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Collision = dofile("cart/runtime/Collision.lua")
local Map = require("src.world.gen2.Map")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

eq(#Collision.TABLE, 256, "a byte per collision")
eq(Collision.of(0xd0), 15, "$d0 cherry leaves: wall")
eq(Collision.of(0xd1), 15, "$d1 elevator panel: wall")
eq(Collision.of(0x01), 15, "$01: wall")
eq(Collision.of(0x00), 0, "$00 floor: land")
eq(Collision.of(0x07), 15, "$07 wall: wall")
eq(Collision.of(0x7a), 0, "$7a staircase: land")
eq(Collision.of(0x70), 0, "$70 warp: land")
eq(Collision.of(0x80), 0, "$80 stop spin: land")
eq(Collision.of(0x84), 0, "$84 spin right: land")
eq(Collision.of(0x29), 1, "$29 water: water")
eq(Collision.of(0x90), 15, "$90 counter: wall")
eq(Collision.of(0xff), 15, "$ff: wall")
eq(Collision.of(nil), 15, "no byte: wall")

-- installed, the engine's predicates read it
local CollPermissions = require("src.core.CollPermissions")
eq(CollPermissions.isWalkable(0xd1), true, "the engine alone walks onto $d1")
Collision.apply()
eq(CollPermissions.isWalkable(0xd1), false, "installed: $d1 is not walkable")
eq(CollPermissions.isWalkable(0x00), true, "installed: floor still walkable")
eq(CollPermissions.isWater(0x29), true, "installed: water still water")

-- 3.3.0's new bytes: the lit cave mouth is a carpet, the stone warp a hole
-- for boulders only
local Permissions = require("src.world.gen2.Permissions")
eq(Permissions.carpetDirection(0x74), "down", "$74 cave mouth: pressed down")
eq(Permissions.carpetDirection(0x76), "left", "the engine's carpets stay")
eq(Permissions.isImmediateWarp(0x74), false, "$74 is not taken by stepping on it")
eq(Permissions.isImmediateWarp(0x7b), true, "a cave door still is")
eq(Permissions.warpFacesDown(0x74), false, "nobody is turned round on $74")
eq(Permissions.isWarpCollision(0x61), false, "the player does not fall through $61")
local CmdQueue = require("src.world.gen2.CmdQueue")
local function boulderOn(coll)
  local entry = { rows = { { warp = 1, object = 4, script = "k" } } }
  local fell = CmdQueue.stoneFall(entry, { warps = { { x = 12, y = 4 } }, collisionAt = function() return coll end,
    objects = { { id = 4, cellX = 12, cellY = 4, movement = CmdQueue.BOULDER_MOVEDATA } } })
  return fell and fell.script
end
eq(boulderOn(0x61), "k", "a boulder on $61 runs its script")
eq(boulderOn(0x60), "k", "and over a hole too")
eq(boulderOn(0x00), nil, "not on plain floor")

-- the elevator's top row: three walls, then the panel
local map = setmetatable({ widthCells = 4, heightCells = 4 }, { __index = Map })
map.inBounds = function(_, cx, cy) return cx >= 0 and cy >= 0 and cx < 4 and cy < 4 end
local row = { [0] = 0x07, 0x07, 0x07, 0xd1 }
map.cellCollision = function(_, cx, cy) return cy == 0 and row[cx] or 0x00 end
eq(map:isWalkableCell(3, 0), false, "elevator panel cell blocks")
eq(map:isWalkableCell(3, 1), true, "the cell below is floor")

-- facing a fridge runs Polished's std script; a bg event answers first
local FakeWorld = {}
function FakeWorld:interactTile(fx, fy)
  self.engineCalls = (self.engineCalls or 0) + 1
  local sign = self.signs[fy * 16 + fx]
  if sign then return sign() end
  return false
end
function FakeWorld:bgEventAt(fx, fy) return self.signs[fy * 16 + fx] end
function FakeWorld:cellCollisionAcross(_, fx, fy) return self.cells[fy * 16 + fx] or 0x00 end
Collision.patchStdScripts(FakeWorld)
local started = {}
local w = setmetatable({ map = {}, signs = {}, cells = { [1] = 0x9b, [2] = 0x9c, [3] = 0x93 },
  stdScripts = { scripts = { RefrigeratorScript = { key = "2f:4186" } } },
  vm = { start = function(_, key) started[#started + 1] = key; return true end } }, { __index = FakeWorld })
eq(w:interactTile(1, 0), true, "fridge: the press is taken")
eq(started[1], "2f:4186", "fridge: RefrigeratorScript runs")
eq(w.engineCalls, nil, "fridge without a bg event: the engine's arm is not asked")
eq(w:interactTile(2, 0), false, "sink without its script in the cache: the engine's answer")
eq(w:interactTile(3, 0), false, "the PC: the engine's own table, untouched")
w.signs[1] = function() return "sign" end
eq(w:interactTile(1, 0), "sign", "a bg event on the fridge answers first")
w.signs[1] = function() return false end
eq(w:interactTile(1, 0), true, "a taken hidden item falls through to the fridge")
eq(started[2], "2f:4186", "and the fridge's script runs")
eq(Collision.STD_SCRIPTS[0x9b], "RefrigeratorScript", "$9b fridge")
eq(Collision.STD_SCRIPTS[0x93], nil, "$93 PC is the engine's")

-- the awning: walked up off on arrival, not turned down
eq(Permissions.doorForcedDirection(0x73), "up", "awning: walk up off it")
eq(Permissions.warpFacesDown(0x73), false, "awning: arrival keeps its facing")
eq(Permissions.doorForcedDirection(0x71), "down", "door: still down")
eq(Permissions.warpFacesDown(0x71), true, "door: still faces down")

-- block 0: open water in 3.3.0's Kanto, the void of a cave elsewhere
local WATER, WALL, VOID = { 0x29, 0x29, 0x29, 0x29 }, { 7, 7, 7, 7 }, { 0, 0, 0, 0 }
local function sea(first)
  local def = { id = "SEA", width = 2, height = 1, blocks = { 0, 1 }, borderBlock = 0 }
  return def, { collision = { first, WALL } }
end
local def, tileset = sea(WATER)
local coast = Map.new(def, tileset)
eq(coast:cellCollision(0, 0), 0x29, "block 0 is water where the tileset says so")
eq(coast:cellCollision(2, 0), 7, "block 1 is as before")
eq(coast:cellCollision(-1, 0), 0x29, "and past the edge, the border block")
eq(Map.defIsWaterCell(def, tileset, 1, 1), true, "the raw map says the same")
eq(Map.defCellTile(def, tileset, 0, -1), 0x29, "past its edge too")
eq(Map.defCellTile(def, tileset, 3, 0), 7, "and block 1 is as before")
def, tileset = sea(VOID)
eq(Map.new(def, tileset):cellCollision(0, 0), 0xff, "a cave's void stays shut")
eq(Map.defIsWalkableCell(def, tileset, 0, 0), false, "on the raw map too")

print(("polished_cart_collision_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
