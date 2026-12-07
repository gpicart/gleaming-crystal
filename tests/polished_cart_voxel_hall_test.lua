-- The way into the Hall of Fame in 3D (cart/runtime/compat/VoxelHall.lua):
-- Lance's back wall and its gate stand tall, the door's tiles stand in the
-- gate (shut or open, as the room's block says), the dragons by the door
-- are half columns and the hall's statues are round columns on a plinth.
--   luajit tests/polished_cart_voxel_hall_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local R = require("cart.runtime.compat.VoxelRooms")
local H = R.Hall
local hall = R.specs.LANCES_ROOM.hall

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- Lance's room (28x48 tiles): the tileset's numbers are the source tiles
-- plus 1000.  The door's block is shut, or open with `open`.
local function lance(open)
  local sources = {}
  for s = 0, 0x12f do sources[1000 + s + 1] = s end
  local d = hall.door
  return {
    id = "LANCES_ROOM", def = { id = "LANCES_ROOM", width = 7, height = 12 },
    tileset = { sources = sources, tilesPerRow = 16, imageWidth = 128, imageHeight = 2048 },
    tileAt = function(_, tx, ty)
      if tx >= d.x0 and tx <= d.x1 and ty >= d.y0 and ty <= d.y1 then
        if open then return 1000 + ((ty == d.y0 + 1 and tx > d.x0 and tx < d.x1) and d.passage or 0x10a) end
        return 1000 + d.closed[ty - d.y0 + 1][tx - d.x0 + 1]
      end
      return 1000 + 0x10
    end,
  }
end

local FLOOR = { class = "ground", h = 0 }
local WALL = { class = "wall", h = 48 }
local map = lance(false)

-- Heights.
eq(R.shape(map, WALL, 5, 1).h, 24 + 40, "the back wall stands 40 px over the dais")
eq(R.shape(map, WALL, 5, 1).flat, true, "the back wall is one flat-topped block")
eq(R.shape(map, WALL, 13, 2).h, 24 + 56, "the gate stands 56 px over the dais")
eq(R.shape(map, WALL, 10, 0).h, 24 + 56, "the gate takes the dragons' columns in")
eq(R.shape(map, WALL, 10, 4).h, 24, "a dragon's foot is the dais's floor")
eq(R.shape(map, WALL, 10, 4).flat, true, "a dragon's foot is no box")
eq(R.shape(map, FLOOR, 12, 4).h, 24, "the dais in front of the door is the dais")
eq(R.shape(map, WALL, 8, 12).h, 0, "a statue's tiles are floor")
eq(R.shape(map, WALL, 19, 39).h, 0, "the last statue's last row too")
eq(R.shape(map, FLOOR, 8, 16), FLOOR, "the floor between two statues is the mod's")
eq(R.shape(map, WALL, 3, 1), WALL, "the side walls are the mod's")
eq(H.heightAt(hall, 12, 20), nil, "the carpet: nothing to say")
eq(H.statueAt(hall, 9, 23), true, "a statue's tile")
eq(H.statueAt(hall, 9, 24), false, "the floor under a statue")

-- The quads, shut.
local function parts(quads)
  local n, by = {}, {}
  for _, q in ipairs(quads) do
    n[q.cartHall] = (n[q.cartHall] or 0) + 1
    by[q.cartHall] = by[q.cartHall] or q
  end
  return n, by
end
local function maxY(quads, part)
  local m = -math.huge
  for _, q in ipairs(quads) do
    if q.cartHall == part then for i = 1, 4 do m = math.max(m, q[i][2]) end end
  end
  return m
end
local shut = H.quads(map, hall)
local n, first = parts(shut)
eq(H.isOpen(map, hall), false, "the door is shut")
eq(n.door, 12, "shut: the door's twelve tiles")
eq(n.leaf, nil, "shut: no leaves swung out")
eq(maxY(shut, "door"), 24 + 36, "the door stands 36 px on the dais")
eq(first.door.shade, 1, "shut: the door is lit")
eq(n.wall, 12 * 5, "the wall: its four art rows and a plain one, a column")
eq(maxY(shut, "wall"), 24 + 40, "the wall's art reaches its top")
eq(n.top, 20 * 4, "the wall's top is covered")
eq(maxY(shut, "column"), 24 + 64, "the dragons stand over the gate")
eq(n.column, 2 * (8 * 5 + 8), "two half columns: eight faces of five rows and a cap")
eq(n.statue, 8 * (16 * 4 + 8), "eight round statues: sixteen faces of four rows and a cap")
eq(n.plinth, 8 * 18, "eight plinths")
eq(maxY(shut, "statue"), 6 + 48, "a statue stands 48 px on its plinth")
for _, q in ipairs(shut) do
  if q.cartHall == "column" then
    for i = 1, 4 do
      if q[i][3] < 32 - 1e-6 then eq(q[i][3], ">= 32", "a half column stays out of the wall") end
      if q[i][3] > 40 + 1e-6 then eq(q[i][3], "<= 40", "a half column stays off the walkable cell") end
    end
  end
  if not q.own then eq(q.own, true, "every quad is the hall's own") end
end
total = total + 1; passed = passed + 1

-- Open: the passage dark, the leaves against the dragons.
local openMap = lance(true)
local open = H.quads(openMap, hall)
local no = parts(open)
eq(H.isOpen(openMap, hall), true, "the swapped block opens the door")
eq(no.door, 12, "open: the door's tiles still stand")
eq(no.leaf, 8, "open: two leaves of two tiles by two rows")
local dark = 0
for _, q in ipairs(open) do if q.cartHall == "door" and q.shade == 0 then dark = dark + 1 end end
eq(dark, 2, "open: the passage's tiles are dark")

-- A room with no hall adds nothing.
eq(H.add({ objectQuads = {} }, map, hall).cartHall, true, "the scene is marked once the hall is in")
local S = { objectQuads = {} }
H.add(S, map, hall); local once = #S.objectQuads
H.add(S, map, hall)
eq(#S.objectQuads, once, "the hall is added once a scene")
eq(R.specs.WILLS_ROOM.hall, nil, "the Elite Four's rooms have no hall")

print(("%d/%d passed"):format(passed, total))
os.exit(passed == total and 0 or 1)
