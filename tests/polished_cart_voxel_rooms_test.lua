-- The League rooms' relief in 3D (cart/runtime/compat/VoxelRooms.lua):
-- pits sink under the arena, their brick faces step down to them, the
-- landing up the stairs and Lance's dais stand higher, and the back door
-- stands closed or open with the room's blocks.
--   luajit tests/polished_cart_voxel_rooms_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local R = require("cart.runtime.compat.VoxelRooms")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- A 5x9-block room (20x36 tiles) whose tiles are given by `fill(tx, ty)`;
-- the tileset's numbers are the source tiles plus 1000 (sources[] maps
-- them back).
local function room(id, fill)
  local sources = {}
  for s = 0, 0x7f do sources[1000 + s + 1] = s end
  return {
    id = id, def = { id = id, width = 5, height = 9 },
    tileset = { sources = sources, tilesPerRow = 16, imageWidth = 128, imageHeight = 1024 },
    tileAt = function(_, tx, ty) return 1000 + fill(tx, ty) end,
  }
end

local FLOOR = { class = "ground", h = 0 }
local WATER = { class = "water", h = -2 }
local WALL = { class = "wall", h = 16 }

-- Will's room: water in columns 0-3 from row 16, the brick face rows 12-15
-- above it, the arena elsewhere, the closed door at rows 4-5.
local function will(tx, ty)
  if tx >= 8 and tx <= 11 and ty == 4 then return tx % 2 == 0 and 0x48 or 0x49 end
  if tx <= 3 and ty >= 16 and ty <= 27 then return 0x0e end
  if tx <= 3 and ty >= 12 and ty <= 15 then return ({ 0x13, 0x13, 0x29, 0x24 })[ty - 11] end
  return 0x42
end
local map = room("WILLS_ROOM", will)

eq(R.shape(map, WATER, 1, 20).h, -34, "the pool sinks 32 px under its own recess")
eq(R.shape(map, FLOOR, 1, 12).h, 0, "the face's top row is the arena's edge")
eq(R.shape(map, FLOOR, 1, 13).h, -8, "the face steps down a row")
eq(R.shape(map, FLOOR, 1, 15).h, -24, "the face's last step")
eq(R.shape(map, FLOOR, 6, 20).h, 0, "the arena stays at 0")
eq(R.shape(map, FLOOR, 6, 20), FLOOR, "the arena keeps the mod's own shape")
eq(R.shape(map, FLOOR, -1, 20), FLOOR, "outside the room: the mod's answer")

-- The landing, its face and the stairs.
eq(R.shape(map, FLOOR, 2, 7).h, 16, "the landing stands 16 px")
eq(R.shape(map, WALL, 2, 4).h, 32, "the back wall stands on the landing")
eq(R.shape(map, FLOOR, 2, 8).h, 16, "the landing's face, top row")
eq(R.shape(map, FLOOR, 2, 9).h, 8, "the landing's face, bottom row")
eq(R.shape(map, FLOOR, 2, 10).h, 0, "below the face: the arena")
eq(R.shape(map, FLOOR, 9, 8).h, 16, "the top stair")
eq(R.shape(map, FLOOR, 9, 11).h, 4, "the bottom stair")
eq(R.shape(map, FLOOR, 9, 11).flat, true, "a stair is a flat step")

-- A room not listed keeps the mod's shapes.
local other = room("ELMS_LAB", will)
eq(R.shape(other, WATER, 1, 20), WATER, "an unlisted map is untouched")

-- Karen's void: 16 px under the mod's own 16 (its stars still show).
local karen = room("KARENS_ROOM", function(tx, ty) return (tx <= 3 and ty >= 16 and ty <= 27) and 0x00 or 0x01 end)
eq(R.shape(karen, { class = "gleaming_void", h = -16 }, 1, 20).h, -32, "Karen's void 16 px under the mod's")

-- Lance's dais: frame steps of 8, the floor at 24, a pedestal on top.
local lance = { id = "LANCES_ROOM", def = { id = "LANCES_ROOM", width = 7, height = 12 },
  tileset = { sources = {} }, tileAt = function() return 0x10 end }
eq(R.shape(lance, WALL, 6, 6).h, 8, "the frame's outer column")
eq(R.shape(lance, WALL, 7, 6).h, 16, "the frame's inner column")
eq(R.shape(lance, FLOOR, 12, 11).h, 8, "the stairs' bottom step")
eq(R.shape(lance, FLOOR, 12, 10).h, 16, "the stairs' second step")
eq(R.shape(lance, FLOOR, 12, 6).h, 24, "the dais's floor")
eq(R.shape(lance, { class = "wall", h = 48 }, 8, 8).h, 24, "a pedestal stands on the dais, no box")
eq(R.shape(lance, FLOOR, 12, 14), FLOOR, "the hall in front stays the mod's")

-- The back door: closed, four tile columns of leaves in the opening;
-- open (the block swapped for the landing's floor), a dark passage and two
-- leaves against the sides.
local closed = R.doorQuads(map)
eq(#closed, 8, "closed: two quads a column")
eq(closed[1][1][2], 16 + 28, "closed: the leaves stand 28 px on the landing")
local open = R.doorQuads(room("WILLS_ROOM", function(tx, ty)
  if tx >= 8 and tx <= 11 and ty == 4 then return 0x11 end
  return will(tx, ty)
end))
eq(#open, 2 + 8, "open: the passage, its floor and two leaves")
eq(open[1].shade, 0, "open: the passage is dark")
eq(open[1][1][3] > 32 and open[1][1][3] < 33, true, "open: the passage on the wall behind the opening")
eq(R.doorQuads(lance), nil, "Lance's room: no back door of this kind")

local S = { objectQuads = {} }
R.addDoor(S, map)
R.addDoor(S, map)
eq(#S.objectQuads, 8, "the door is added once a scene")

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
