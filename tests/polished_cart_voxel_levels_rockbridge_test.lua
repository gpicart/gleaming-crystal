-- A bridge over rocks between two raised floors (cart/runtime/compat/
-- VoxelLevels.lua; playtest 2026-11-30, Victory Road's bridge lay on the low
-- floor in 3D): it runs north-south (`ns`), its deck stands at the floors at
-- its two ends, the rocks under it are walls, and on a `rocksLow` map the
-- rocks stand on the lowest floor around them.
package.path = "./?.lua;./?/init.lua;" .. package.path

package.loaded["cart.runtime.voxel.mountain_levels"] = {
  tilesets = { TILESET_CAVE = { face = { 0x22, 0x23, 0x24 }, stair = { 0x34 }, flatLedges = true } },
  groups = { { "VICTORY_ROAD_1F" } },
  maps = { VICTORY_ROAD_1F = { pins = {}, scale = 1, floor0 = true, rocksLow = true,
    bridges = { { 2, 1, 2, 4, ns = true, rock = true } } } },
}
local VoxelLevels = require("cart.runtime.compat.VoxelLevels")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- '.' raised floor ($13), 'F' face ($23), 'B' the bridge ($4b, plain
-- floor), 'r' a rock, ',' the low floor ($01), 'w' a plateau's rim wall.
local CELL = { ["."] = { 0x00, 0x13 }, F = { 0x07, 0x23 }, B = { 0x00, 0x4b }, r = { 0x07, 0xe4 },
  [","] = { 0x00, 0x01 }, w = { 0x07, 0x03 } }
local rows = {
  ".....",
  "FFBFF",
  ",rBr,",
  ",rBr,",
  "w.B.w",
  ".....",
}
local map = {
  id = "VICTORY_ROAD_1F",
  def = { id = "VICTORY_ROAD_1F", width = 2.5, height = 3.5, connections = {} },
  tileset = { base = "TILESET_CAVE", tilesPerRow = 16, imageWidth = 128, imageHeight = 256 },
  cellCollision = function(_, x, y)
    local r = rows[y + 1]
    return r and CELL[r:sub(x + 1, x + 1)] and CELL[r:sub(x + 1, x + 1)][1]
  end,
  tileAt = function(_, tx, ty)
    local r = rows[math.floor(ty / 2) + 1]
    local ch = r and r:sub(math.floor(tx / 2) + 1, math.floor(tx / 2) + 1)
    return ch and CELL[ch] and CELL[ch][2]
  end,
  isWaterCell = function() return false end,
}

local info = VoxelLevels.forMap(map)
eq(type(info), "table", "solved")
local function floor(cx, cy)
  local k, h = VoxelLevels.heightAt(info, cx * 2, cy * 2)
  return k .. h
end
eq(floor(0, 0), "floor16", "the north floor stands over its face")
eq(floor(0, 2), "floor0", "the low floor at 0")
eq(floor(1, 5), "floor16", "the south floor at the north one's level (the bridge joins them)")
for y = 1, 4 do eq(info.deck[y * 5 + 2], 16, "the deck at its ends' level, row " .. y) end
local plain = { class = "ground", art = "flat", h = 0 }
eq(VoxelLevels.shape(info, plain, 4, 6, map).h, 16, "the player walks the deck at its level")
eq(info.beside[3 * 5 + 1], 16, "a rock by both floors: the highest for the shapes")
eq(info.besideLow[3 * 5 + 1], 0, "a rock with the lowest (rocksLow)")

local key = function(tx, ty) return (ty + 64) * 4096 + (tx + 64) end
local rockStamp = { quads = { { { 16, 0, 48 }, { 32, 0, 48 }, { 32, 0, 64 }, { 16, 0, 64 } } } }
local S = { skip = {}, ground = { [key(2, 6)] = 0x55 }, objectQuads = {}, grassQuads = {},
  assetStamps = { rockStamp } }
VoxelLevels.lift(S, map)
eq(rockStamp.my, nil, "the rock beside the south floor stays on the low floor")
eq(S.skip[key(4, 6)], true, "the bridge's own tile is skipped")
eq(S.ground[key(4, 6)], 0x55, "and the rocks' ground laid under it")
local tops, sides = 0, 0
for _, q in ipairs(S.objectQuads) do
  if q.cartDeck then
    if q[1][2] == 16 and q[3][2] == 16 then tops = tops + 1 end
    if q[1][1] == q[2][1] and q[1][1] == q[3][1] then sides = sides + 1 end
  end
end
eq(tops, 16, "a deck top on each tile of its four cells")
eq(sides, 16, "open to the east and the west")

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
