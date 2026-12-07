-- Mt. Silver's summit in 3D (docs/dev/mt-silver-epic-plan.md, PR 2): the
-- peaks round the summit (cart/runtime/compat/VoxelLevels.lua `peaks`), the
-- void and the snow (compat/VoxelSummit.lua) and the quiet room
-- (runtime/SummitQuiet.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

-- listed before the module reads the groups
local data = require("cart.runtime.voxel.mountain_levels")
table.insert(data.groups, { "CART_TEST_SUMMIT" })
data.maps.CART_TEST_SUMMIT = { pins = {}, scale = 1, floor0 = true, rocksLow = true,
  peaks = { first = 8, step = 22, max = 40, jag = 6, front = 16 } }
local VoxelLevels = require("cart.runtime.compat.VoxelLevels")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- Cells: '.' cave floor ($13), 'R' a rim (wall).  The corridor (row 3, the
-- warp at 0,3) is the only floor a path reaches; the floor north of the
-- rims is rock nobody walks.  Column 5 has a walked floor north of it
-- (row 0), so it stays low.
local CELL = { ["."] = { 0x00, 0x13 }, R = { 0x07, 0x12 } }
local rows = {
  ".....R",
  ".....R",
  "RRRRRR",
  "......",
}
local map = {
  id = "CART_TEST_SUMMIT",
  def = { id = "CART_TEST_SUMMIT", width = 3, height = 2, connections = {},
    warps = { { x = 0, y = 3 } }, objects = {} },
  tileset = { base = "TILESET_CAVE" },
  cellCollision = function(_, x, y)
    local r = rows[y + 1]
    return r and CELL[r:sub(x + 1, x + 1)] and CELL[r:sub(x + 1, x + 1)][1]
  end,
  tileAt = function(_, tx, ty)
    local r = rows[math.floor(ty / 2) + 1]
    local ch = r and r:sub(math.floor(tx / 2) + 1, math.floor(tx / 2) + 1)
    return ch and CELL[ch] and CELL[ch][2]
  end,
}

local info = VoxelLevels.forMap(map)
eq(type(info), "table", "the test summit is listed")
if type(info) == "table" then
  local function peak(x, y) return VoxelLevels.peakAt(info, x * 2, y * 2, map) end
  eq(peak(0, 3), nil, "the corridor is no peak")
  eq(peak(0, 2), 8, "the rim beside the corridor: `first`")
  -- jitter at (0, 1): (0 * 7 + 1 * 13) % 3 = 1, one `jag`
  eq(peak(0, 1), 8 + 22 + 6, "one cell farther: a step more and its jitter")
  local d2 = peak(1, 1)
  eq(d2 >= 30 and d2 <= 42, true, "two cells off: `first` + `step` and the jitter")
  eq(peak(2, 0), 40, "three cells off: capped at `max`")
  -- the jitter is fixed: the same cell, the same height
  VoxelLevels.peakAt(info, 0, 0, map)
  eq(peak(1, 1), d2, "the jitter does not change")
  -- a stair keeps its floor; a peak's rock takes the peak's height
  local s = VoxelLevels.shape(info, { class = "wall", art = "top", h = 16 }, 4, 0, map)
  eq(s.h, peak(2, 0), "the shape of a peak's cell stands at the peak")
end

-- The void and the snow.
local VoxelSummit = require("cart.runtime.compat.VoxelSummit")
eq(VoxelSummit.of("SILVER_CAVE_ROOM_3") ~= nil, true, "Red's room is a summit")
eq(VoxelSummit.of("SILVER_CAVE_ROOM_2"), nil, "the cave below is not")
local room = { id = "SILVER_CAVE_ROOM_3", def = { id = "SILVER_CAVE_ROOM_3", width = 2, height = 1, blocks = { 7, 0 } } }
eq(VoxelSummit.isVoid(room, 0, 0), false, "a rock block is drawn")
eq(VoxelSummit.isVoid(room, 4, 3), true, "block 0 is the void")
eq(VoxelSummit.isVoid(room, -1, 0), true, "past the edge: open air")
local other = { id = "SILVER_CAVE_ROOM_2", def = { id = "SILVER_CAVE_ROOM_2", width = 2, height = 1, blocks = { 7, 0 } } }
eq(VoxelSummit.isVoid(other, 4, 3), false, "another map's block 0 stays as the mod draws it")
local okRange, same = true, true
for i = 1, 200 do
  local x, y, s = VoxelSummit.flake(i, 12.5)
  if x < 0 or x >= 1 or y < 0 or y >= 1 or (s ~= 1 and s ~= 2) then okRange = false end
  local x2, y2 = VoxelSummit.flake(i, 12.5)
  if x2 ~= x or y2 ~= y then same = false end
end
eq(okRange, true, "every flake in the frame, 1 or 2 px")
eq(same, true, "a flake is fixed by its index and the time")
local _, y0 = VoxelSummit.flake(3, 10)
local _, y1 = VoxelSummit.flake(3, 10.5)
eq((y1 - y0) % 1 > 0, true, "the flakes fall")

-- The quiet room: the map music's three ways in are answered with silence.
local calls = {}
local Music = { setMapSong = function(s) calls[#calls + 1] = "song:" .. tostring(s) end,
  fadeOut = function() calls[#calls + 1] = "fade" end, stop = function() calls[#calls + 1] = "stop" end }
local World = {}
function World:setMapMusic(id) calls[#calls + 1] = "map:" .. id end
function World:playMapMusic() calls[#calls + 1] = "play:" .. self.map.id end
function World:restoreMapMusic() calls[#calls + 1] = "restore:" .. self.map.id end
function World:prepareBattleMusic() end
package.loaded["src.world.gen2.World"] = World
package.loaded["src.core.Music"] = Music
local SummitQuiet = require("cart.runtime.SummitQuiet")
SummitQuiet.apply()
local w = setmetatable({ map = { id = "SILVER_CAVE_ROOM_2" } }, { __index = World })
w:setMapMusic("SILVER_CAVE_ROOM_2")
eq(calls[#calls], "map:SILVER_CAVE_ROOM_2", "the cave keeps its music")
calls = {}
w:setMapMusic("SILVER_CAVE_ROOM_3")
eq(table.concat(calls, ","), "song:nil,fade", "Red's room: the music fades out")
calls = {}
w.map.id = "SILVER_CAVE_ROOM_3"
w:restoreMapMusic()
eq(table.concat(calls, ","), "song:nil,stop", "after a battle: quiet again")
calls = {}
w:playMapMusic()
eq(table.concat(calls, ","), "song:nil,stop", "a reload: quiet")

print(("%d/%d checks passed"):format(passed, total))
if passed ~= total then os.exit(1) end
