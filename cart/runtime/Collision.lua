-- Polished's collision permissions (data/collision/collision_permissions.asm,
-- CollisionPermissionTable).
--
-- The engine's CollPermissions table is Crystal's.  Polished changed some
-- rows, and three of those bytes are on its maps: $d0, the leaves of the
-- cherry trees (a wall since 3.3.0), $d1, the elevator panel of both
-- Department Stores and the Rocket Hideout (a wall in Polished, floor in
-- Crystal, so the player walked onto the buttons), and $01, the bottom row of
-- the PokéCom Center office, under its exit.  The spin tiles ($80-$84) are
-- another (SpinTiles.lua).  The cart answers every byte from Polished's table, read
-- from the ROM and written here as the engine writes its own: 0 land,
-- 1 water, 15 wall.
--
-- Facing a tile: Polished's TileCollisionStdScripts
-- (data/collision/collision_std_scripts.asm) gives eight more collisions a
-- std script than Crystal's, which the engine's table transcribes: the
-- fridge, sink, stove, trash can, vending machine, the Pokemon Center and
-- Mart signs, and the elevator button.  Polished's maps have no bg event on
-- them, so the A press found nothing.  The cart runs Polished's script for
-- those (Collision.STD_SCRIPTS), after the facing cell's bg event, as
-- CheckAPressOW does (tools/coverage.lua's `collision` section checks the
-- two tables together cover every row Polished has).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local Collision = {}

Collision.TABLE = {
   0, 15,  0,  0,  0,  0,  0, 15,  0,  0,  0,  0,  0,  0,  0,  0,
   0,  0,  0,  0,  0, 15,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,
   1,  1,  1,  0,  1,  1,  1, 15,  1,  1,  1,  1,  1,  1,  1,  1,
   1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,
   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,
   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,
   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,
   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,
   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,
  15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15,
   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,
   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,
   0,  0,  0,  0,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,
  15, 15,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,
   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,
   0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0, 15,
}

-- LAND, WATER or WALL for collision byte `coll`, as Polished's table says.
function Collision.of(coll)
  if type(coll) ~= "number" or coll < 0 then return 15 end
  return Collision.TABLE[(coll % 256) + 1] or 15
end

-- The rows of Polished's TileCollisionStdScripts the engine's table lacks.
Collision.STD_SCRIPTS = {
  [0x92] = "TrashCanScript",        -- COLL_TRASH_CAN
  [0x98] = "PokeCenterSignScript",  -- COLL_POKECENTER_SIGN
  [0x99] = "MartSignScript",        -- COLL_MART_SIGN
  [0x9a] = "VendingMachineScript",  -- COLL_VENDING_MACHINE
  [0x9b] = "RefrigeratorScript",    -- COLL_FRIDGE
  [0x9c] = "SinkScript",            -- COLL_SINK
  [0x9e] = "StoveScript",           -- COLL_STOVE
  [0xd1] = "ElevatorButtonScript",  -- COLL_ELEVATOR_BUTTON
}

-- The std script's key for the facing cell's collision, or nil.
function Collision.stdScriptKey(world, fx, fy)
  local map = world.map
  if not (map and world.cellCollisionAcross) then return nil end
  local label = Collision.STD_SCRIPTS[world:cellCollisionAcross(map, fx, fy)]
  local std = label and world.stdScripts and world.stdScripts.scripts
  local entry = std and std[label]
  return entry and entry.key or nil
end

-- World:interactTile runs the cell's bg event first and then the tile's
-- events; a cell with a bg event (a hidden item already taken falls through)
-- keeps the engine's order and gets the script only when nothing answered.
function Collision.patchStdScripts(World)
  local interactTile = Patch.original(World, "interactTile")
  local function run(self, key)
    self.talkNpc = nil
    return self.vm:start(key)
  end
  Patch.wrap(World, "interactTile", function(self, fx, fy, ...)
    local key = Collision.stdScriptKey(self, fx, fy)
    if not key then return interactTile(self, fx, fy, ...) end
    if self.bgEventAt and self:bgEventAt(fx, fy) then
      local claimed = interactTile(self, fx, fy, ...)
      if claimed then return claimed end
    end
    return run(self, key)
  end)
end

-- COLL_AWNING ($73, Ecruteak Shrine's door): Polished's DoPlayerMovement
-- .warps walks the player UP off it on arrival, and CheckWarpFacingDown
-- leaves it out.  The engine reads $73 as Crystal's unused COLL_STAIRCASE_73:
-- it turned the player down and left them standing on the warp.
function Collision.patchAwning(Permissions)
  local forced = Patch.original(Permissions, "doorForcedDirection")
  Patch.wrap(Permissions, "doorForcedDirection", function(coll, ...)
    if coll == 0x73 then return "up" end
    return forced(coll, ...)
  end)
  local facesDown = Patch.original(Permissions, "warpFacesDown")
  Patch.wrap(Permissions, "warpFacesDown", function(coll, ...)
    if coll == 0x73 then return false end
    return facesDown(coll, ...)
  end)
end

-- COLL_CAVE_MOUTH_GLOW ($74, new in 3.3.0: a cave's way out with the light
-- of the day on it): a carpet, taken by pressing down
-- (CheckDirectionalWarp).  The engine reads $74 as Crystal's unused COLL_CAVE_74, a door
-- taken by stepping on it that turns whoever arrives to face down.
Collision.CAVE_MOUTH_GLOW = 0x74
function Collision.patchCaveMouth(Permissions)
  local GLOW = Collision.CAVE_MOUTH_GLOW
  local carpet = Patch.original(Permissions, "carpetDirection")
  Patch.wrap(Permissions, "carpetDirection", function(coll, ...)
    if coll == GLOW then return "down" end
    return carpet(coll, ...)
  end)
  local immediate = Patch.original(Permissions, "isImmediateWarp")
  Patch.wrap(Permissions, "isImmediateWarp", function(coll, ...)
    if coll == GLOW then return false end
    return immediate(coll, ...)
  end)
  local facesDown = Patch.original(Permissions, "warpFacesDown")
  Patch.wrap(Permissions, "warpFacesDown", function(coll, ...)
    if coll == GLOW then return false end
    return facesDown(coll, ...)
  end)
end

-- COLL_STONE_WARP ($61, new in 3.3.0: Cianwood's gym): a boulder on it runs
-- its stone table's script as over a hole (engine/overworld/stone_table.asm),
-- but the player does not fall.  The engine's queue only knows Crystal's
-- holes, so the boulders never stopped the waterfall and Chuck could not be
-- fought.
Collision.STONE_WARP, Collision.HOLE = 0x61, 0x60
function Collision.patchStoneWarp(CmdQueue)
  local stoneFall = Patch.original(CmdQueue, "stoneFall")
  Patch.wrap(CmdQueue, "stoneFall", function(entry, ctx)
    if not (ctx and ctx.collisionAt) then return stoneFall(entry, ctx) end
    return stoneFall(entry, setmetatable({ collisionAt = function(x, y)
      local coll = ctx.collisionAt(x, y)
      return coll == Collision.STONE_WARP and Collision.HOLE or coll
    end }, { __index = ctx }))
  end)
end

-- Block 0: Crystal's GetCoordTileCollision answers "a wall" for it without
-- looking (`.nope`), and so does the engine.  Polished's reads it as any
-- other block, and since 3.3.0 block 0 of Kanto's tilesets is open water:
-- the whole sea of Routes 19 to 21, and Route 24's river, were a wall.
-- Where block 0 is plain floor (the void around a cave) the engine's wall
-- stays: nothing of Polished's walks there, and the cart's own maps lean on
-- it (Mt. Silver's summit).
function Collision.blockZero(tilesetCollision, cx, cy)
  local quad = tilesetCollision and tilesetCollision[1]
  local coll = quad and quad[(cy % 2) * 2 + (cx % 2) + 1]
  return coll ~= 0 and coll or nil
end

function Collision.patchBlockZero(Map)
  local cellCollision = Patch.original(Map, "cellCollision")
  Patch.wrap(Map, "cellCollision", function(self, cx, cy)
    if self:blockId(math.floor(cx / 2), math.floor(cy / 2)) == 0 then
      return Collision.blockZero(self.collision, cx, cy) or 0xff
    end
    return cellCollision(self, cx, cy)
  end)
  local defCellTile = Patch.original(Map, "defCellTile")
  Patch.wrap(Map, "defCellTile", function(def, tileset, cx, cy)
    local coll = defCellTile(def, tileset, cx, cy)
    if coll ~= 0xff then return coll end
    local bx, by = math.floor(cx / 2), math.floor(cy / 2)
    local inside = bx >= 0 and by >= 0 and bx < def.width and by < def.height
    local id = inside and def.blocks[by * def.width + bx + 1] or not inside and def.borderBlock
    return id == 0 and Collision.blockZero(tileset.collision, cx, cy) or coll
  end)
end

function Collision.apply(Log)
  local CollPermissions = require("src.core.CollPermissions")
  Patch.wrap(CollPermissions, "of", function(coll)
    return Collision.of(coll)
  end)
  Collision.patchStdScripts(require("src.world.gen2.World"))
  Collision.patchAwning(require("src.world.gen2.Permissions"))
  Collision.patchCaveMouth(require("src.world.gen2.Permissions"))
  Collision.patchStoneWarp(require("src.world.gen2.CmdQueue"))
  Collision.patchBlockZero(require("src.world.gen2.Map"))
  local n = 0
  for _ in pairs(Collision.STD_SCRIPTS) do n = n + 1 end
  if Log then Log.say("collision: Polished's permission table (elevator panels are walls), %d more std scripts", n) end
end

return Collision
