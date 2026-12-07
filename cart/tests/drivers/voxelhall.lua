-- The way into the Hall of Fame in 3D (gpicart's playtest, 2026-12-04):
-- Lance's back wall stands tall with its art upright and the door in it,
-- the dragons by the door are columns and the hall's statues are round
-- (cart/runtime/compat/VoxelHall.lua).
--
--   tools/voxel_mod.sh            (for the 3D half; without it, 2D only)
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelhall.lua
--
-- Lance's room entered by warp; the hall's heights asked of the mod's
-- TileShape.at and its quads built on the live map, with the door shut
-- and then open (the script's `changeblock 6, 0, $b`); shots of the hall,
-- the gate shut and the gate open.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Pipelines = require("src.render.Pipelines")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("voxelhall")
  L.U.wait(30)
  local Voxel = cartModule(game, "compat.Voxel")
  local Rooms = cartModule(game, "compat.VoxelRooms")
  local Hall = Rooms.Hall
  local hall = Rooms.specs.LANCES_ROOM.hall
  local in3d = Voxel.state.api ~= nil
  L.say(in3d and "3D on (Gmarc's mod)" or ("no voxel mod (%s): 2D only"):format(tostring(Voxel.state.reason)))
  Pipelines.setLevel("voxel", 0)
  local w = game.world

  local function count(quads)
    local n = {}
    for _, q in ipairs(quads) do n[q.cartHall] = (n[q.cartHall] or 0) + 1 end
    return n
  end
  local function shot(name)
    if not in3d then return end
    Pipelines.setLevel("voxel", 4)
    L.U.wait(10)
    -- the FULL rung turns the blur on: off, so the shot shows the geometry
    Pipelines.setLevel("tiltshift", 0)
    L.U.wait(10)
    L.U.shot(game, L.out .. "/voxelhall-" .. name .. ".png")
    Pipelines.setLevel("voxel", 0)
  end

  w:warpToMapId("LANCES_ROOM", 6, 9, "up")
  L.U.wait(20)
  local map = w.map
  L.check(map.id == "LANCES_ROOM", "in Lance's room (%s)", tostring(map.id))
  L.check(not map:isWalkableCell(4, 6) and not map:isWalkableCell(4, 7), "a statue blocks its two cells")
  L.check(map:isWalkableCell(5, 2), "the cell in front of the gate's dragon is walkable")
  L.check(not Hall.isOpen(map, hall), "the door starts shut")
  local shut = count(Hall.quads(map, hall))
  L.check(shut.door == 12 and shut.leaf == nil, "shut: the door's twelve tiles, no leaves (%s)", tostring(shut.door))
  L.check((shut.statue or 0) > 0 and (shut.column or 0) > 0 and shut.plinth == 8 * 18,
    "the dragons' columns and the eight statues on their plinths (%s plinth quads)", tostring(shut.plinth))
  if in3d then
    local TS = Voxel.state.exports.lib.require("TileShape")
    local okS, shapes = pcall(TS.forMap, map)
    local function h(tx, ty)
      if not (okS and type(shapes) == "table") then return nil end
      local ok, s = pcall(TS.at, map, shapes, map:tileAt(tx, ty), tx, ty)
      return ok and type(s) == "table" and s.h or nil
    end
    local wallH, gateH, statueH = h(5, 1), h(13, 1), h(8, 13)
    L.say("3D heights: wall %s, gate %s, statue tile %s", tostring(wallH), tostring(gateH), tostring(statueH))
    if wallH then
      L.check(wallH == hall.base + hall.wall.h, "3D: the back wall stands %d px over the dais", hall.wall.h)
      L.check(gateH == hall.base + hall.gate.h, "3D: the gate stands %d px over the dais", hall.gate.h)
      L.check(statueH == 0, "3D: a statue's tiles are floor under its plinth")
    end
  end
  shot("hall")
  w:warpToMapId("LANCES_ROOM", 6, 5, "up")
  L.U.wait(20)
  shot("gate-shut")

  w:changeBlock(3, 0, 0x0b)
  L.U.wait(30)
  L.check(Hall.isOpen(w.map, hall), "the script's block opens the door")
  local open = count(Hall.quads(w.map, hall))
  L.check(open.door == 12 and open.leaf == 8, "open: the passage in the door's tiles and two leaves (%s)",
    tostring(open.leaf))
  shot("gate-open")
  L.pass("the way into the Hall of Fame in %s", in3d and "2D and 3D" or "2D")
end
