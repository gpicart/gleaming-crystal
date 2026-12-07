-- Playtest (2026-11-16): the current map's people keep their cells in the
-- save (cart/runtime/ObjectCells.lua).  ROM-free stand-ins.
--   luajit tests/polished_cart_objectcells_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart object cells")
local check, eq = S.check, S.eq

local ObjectCells = dofile("cart/runtime/ObjectCells.lua")

-- A world with the lab's Elm (on his cell) and Lyra (moved to (5,5)).
local function world()
  local objects = {
    { index = 1, sprite = "SPRITE_ELM", x = 5, y = 2 },
    { index = 2, sprite = "SPRITE_LYRA", x = 5, y = 11 },
  }
  local w = { map = { id = "ELMS_LAB", def = { objects = objects } } }
  w.player = { cellX = 5, cellY = 3 }
  w.npcs = {
    { def = objects[1], cellX = 5, cellY = 2, facing = "down" },
    { def = objects[2], cellX = 5, cellY = 5, facing = "up" },
  }
  function w:objectEntity(id)
    for _, npc in ipairs(self.npcs) do if npc.def.index == id - 1 then return npc end end
  end
  function w:moveObject(id, x, y)
    local npc = self:objectEntity(id)
    npc.def.x, npc.def.y = x, y
    npc.cellX, npc.cellY = x, y
  end
  return w
end

do
  local w = world()
  local state = ObjectCells.capture(w)
  check(state ~= nil, "a moved person is kept")
  eq(state.map, "ELMS_LAB", "on the current map")
  check(state.cells[1] == nil, "Elm on his own cell is left out")
  eq(state.cells[2][1], 5, "Lyra's x")
  eq(state.cells[2][2], 5, "Lyra's y")
  eq(state.cells[2][3], "up", "Lyra's facing")

  -- A fresh load puts everyone back on the map data's cells.
  local fresh = world()
  fresh.npcs[2].cellX, fresh.npcs[2].cellY, fresh.npcs[2].facing = 5, 11, "down"
  eq(ObjectCells.restore(fresh, state), 1, "one person moved back")
  eq(fresh.npcs[2].cellY, 5, "Lyra waits at (5,5) again")
  eq(fresh.npcs[2].facing, "up", "facing up")

  -- Another map: nothing moves.
  local other = world()
  other.map.id = "NEW_BARK_TOWN"
  other.npcs[2].cellY = 11
  eq(ObjectCells.restore(other, state), 0, "a save on another map moves nobody")
  eq(other.npcs[2].cellY, 11, "Lyra stays")
end

do
  -- A script already moved the object (World.objectSpawns keeps the map
  -- data's cell): the person is compared with the original cell.
  local w = world()
  w.objectSpawns = { ELMS_LAB = { [2] = { 5, 11 } } }
  w.map.def.objects[2].x, w.map.def.objects[2].y = 5, 5
  local state = ObjectCells.capture(w)
  check(state and state.cells[2], "a person moved by a script is kept")
  check(ObjectCells.capture({ map = { id = "X", def = { objects = {} } }, npcs = {} }) == nil,
    "nobody moved: nothing kept")
  eq(ObjectCells.restore(world(), nil), 0, "no state: nothing")
end

do
  -- The wraps: the snapshot carries the cells, CONTINUE puts them back.
  local w = world()
  local Game2 = {}
  function Game2:snapshotSave() return self.save end
  function Game2:continueGame(save) self.save = save self.world = self.next end
  check(ObjectCells.apply(Game2), "installed")
  check(not ObjectCells.apply(Game2), "once")
  local game = setmetatable({ save = {}, world = w }, { __index = Game2 })
  local save = game:snapshotSave()
  check(save[ObjectCells.KEY] ~= nil, "the snapshot keeps the cells")
  local fresh = world()
  fresh.npcs[2].cellY = 11
  game.next = fresh
  game:continueGame(save)
  eq(fresh.npcs[2].cellY, 5, "CONTINUE puts Lyra back")
end

S.finish()
