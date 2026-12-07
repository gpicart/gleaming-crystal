-- Playtest (2026-11-16): where the current map's people stand, kept in the
-- save.
--
-- Crystal's save keeps the object structs of the map the player saved on
-- (wObjectStructs and wMapObjects are in the saved player data), and
-- CONTINUE (MAPSETUP_CONTINUE) puts them back as they were.  The engine's
-- SAVE keeps the player's cell, the flags, the scenes and the object masks,
-- but every person goes back to the cell the map data gives.  Polished's
-- lab shows why that matters: after the starter Lyra waits at (5,5), in the
-- way, and the scene-6 step at (4,6) starts her battle; saved and loaded
-- there, she stood at the door (5,11), the way past the table was free and
-- the battle never came.
--
-- The cart keeps, beside the save, each person of the current map who is
-- not on the cell the map data gives (by object index: cell and facing),
-- and after CONTINUE moves them back with the engine's own `moveobject`
-- (World:moveObject, which also restores the map data's cell when the
-- player leaves the map).  Only for the map the save is on, and only
-- objects that are on the map at load.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local ObjectCells = {}

ObjectCells.KEY = "gleamingObjectCells"

-- The cell the map data gives object `obj` (the original one when a script
-- already moved it: World.objectSpawns).
local function spawnOf(world, mapId, obj)
  local spawns = world.objectSpawns and world.objectSpawns[mapId]
  local s = spawns and spawns[obj.index]
  if s then return s[1], s[2] end
  return obj.x, obj.y
end

-- { map, cells = { [index] = { x, y, facing } } } for the world, or nil.
function ObjectCells.capture(world)
  local map = world and world.map
  if not (map and map.id and type(world.npcs) == "table") then return nil end
  local cells, n = {}, 0
  for _, npc in ipairs(world.npcs) do
    local obj = npc.def
    if npc ~= world.player and type(obj) == "table" and obj.index and npc.cellX and npc.cellY
        and map.def and map.def.objects and map.def.objects[obj.index] == obj then
      local x, y = spawnOf(world, map.id, obj)
      if npc.cellX ~= x or npc.cellY ~= y then
        cells[obj.index] = { npc.cellX, npc.cellY, npc.facing }
        n = n + 1
      end
    end
  end
  if n == 0 then return nil end
  return { map = map.id, cells = cells }
end

-- Moves the saved people back.  Returns how many moved.
function ObjectCells.restore(world, state)
  if type(state) ~= "table" or type(state.cells) ~= "table" then return 0 end
  if not (world and world.map and world.map.id == state.map and world.moveObject) then return 0 end
  local moved = 0
  for index, cell in pairs(state.cells) do
    index = tonumber(index)
    if index and type(cell) == "table" and tonumber(cell[1]) and tonumber(cell[2]) then
      local npc = world.objectEntity and world:objectEntity(index + 1)
      if npc and npc ~= world.player then
        world:moveObject(index + 1, tonumber(cell[1]), tonumber(cell[2]))
        if cell[3] then
          if npc.scriptFace then npc:scriptFace(cell[3]) else npc.facing = cell[3] end
        end
        moved = moved + 1
      end
    end
  end
  return moved
end

function ObjectCells.apply(Game2, Log)
  if type(Game2) ~= "table" or Game2.cartObjectCells then return false end
  Game2.cartObjectCells = true
  local snapshotSave = Patch.original(Game2, "snapshotSave")
  Patch.wrap(Game2, "snapshotSave", function(self, ...)
    local save = snapshotSave(self, ...)
    local target = save or self.save
    if type(target) == "table" then
      local ok, state = pcall(ObjectCells.capture, self.world)
      target[ObjectCells.KEY] = ok and state or nil
    end
    return save
  end)
  local continueGame = Patch.original(Game2, "continueGame")
  Patch.wrap(Game2, "continueGame", function(self, save, ...)
    local r = { continueGame(self, save, ...) }
    local state = type(save) == "table" and save[ObjectCells.KEY] or nil
    if state then
      local ok, moved = pcall(ObjectCells.restore, self.world, state)
      if ok and moved > 0 and Log then Log.say("object cells: %d %s back where the save left them", moved, moved == 1 and "person" or "people") end
    end
    return unpack(r)
  end)
  if Log then Log.say("object cells: the current map's people keep their cells in the save") end
  return true
end

return ObjectCells
