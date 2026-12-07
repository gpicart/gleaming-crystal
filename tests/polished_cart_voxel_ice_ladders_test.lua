-- Ice Path's ladders up in 3D (cart/runtime/compat/VoxelIceLadders.lua).
package.path = "./?.lua;./?/init.lua;" .. package.path

local VoxelIceLadders = require("cart.runtime.compat.VoxelIceLadders")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- Record tile n draws source tile sources[n + 1]: 2 = the ladder up ($06),
-- 7 = the ladder down ($08), 0x4d = the snow floor ($3c).
local sources = {}
for i = 0, 0xff do sources[i + 1] = 0xff end
sources[0x02 + 1], sources[0x07 + 1], sources[0x4d + 1] = 0x06, 0x08, 0x3c
local cells = { ["1,1"] = { 0x72, 0x02 }, ["3,1"] = { 0x72, 0x07 }, ["5,1"] = { 0x00, 0x02 } }
local function map(base)
  return {
    def = { warps = { { x = 1, y = 1 }, { x = 3, y = 1 }, { x = 5, y = 1 } } },
    tileset = { base = base, sources = sources, tilesPerRow = 16, imageWidth = 128, imageHeight = 96 },
    cellCollision = function(_, x, y) local c = cells[x .. "," .. y]; return c and c[1] end,
    tileAt = function(_, tx, ty)
      local c = cells[math.floor(tx / 2) .. "," .. math.floor(ty / 2)]
      return c and c[2] or 0x4d
    end,
  }
end

local ice = map("TILESET_ICE_PATH")
local ups = VoxelIceLadders.ups(ice)
eq(#ups, 1, "one ladder up: the ladder down and a plain warp are not")
eq(ups[1] and (ups[1][1] .. "," .. ups[1][2]), "1,1", "at its warp cell")
eq(#VoxelIceLadders.downs(ice), 1, "and one ladder down (Seafoam's holes)")
eq(#VoxelIceLadders.ups(map("TILESET_FOREST")), 0, "other tilesets are the mod's")

local key = function(tx, ty) return (ty + 64) * 4096 + (tx + 64) end
local S = { skip = {}, ground = { [key(2, 2)] = 0x02 }, objectQuads = {} }
eq(VoxelIceLadders.build(S, ice, key), 2, "both built")
eq(S.skip[key(2, 2)] and S.skip[key(3, 3)], true, "the cell's four tiles are skipped")
eq(S.ground[key(2, 2)], nil, "and no longer claimed ground")
local lean = VoxelIceLadders.BASES.TILESET_ICE_PATH.lean
local top, floors, footZ, topZ = 0, 0, math.huge, math.huge
for _, q in ipairs(S.objectQuads) do
  local flat = q[1][2] == q[2][2] and q[2][2] == q[3][2] and q[3][2] == q[4][2]
  for i = 1, 4 do
    if q[i][1] < 32 and not flat then
      top = math.max(top, q[i][2])
      if q[i][2] == 0 then footZ = math.min(footZ, q[i][3]) end
      if q[i][2] == lean.h then topZ = math.min(topZ, q[i][3]) end
    end
  end
  if q[1][2] == 0 and q[3][2] == 0 and q[1][1] < 32 then floors = floors + 1 end
end
-- Playtest (2026-12-03): the ice caves' ladder up leans back as the 2D
-- art draws it, shorter than the caves' free-standing one.
eq(top, lean.h, "the rails rise to the leaning ladder's height")
eq(footZ - topZ, lean.back, "its top leans back")
eq(floors >= 4, true, "a snow floor under it")

-- Playtest (2026-11-30): the caves' ladders (Polished's sheet: up $06 /
-- $08, down $0a / $0c) lay flat too.  Record 2 = $06, 3 = $0a, 4 = $13.
local csrc = {}
for i = 0, 0xff do csrc[i + 1] = 0xff end
csrc[0x02 + 1], csrc[0x03 + 1], csrc[0x04 + 1] = 0x06, 0x0a, 0x13
local ccells = { ["1,1"] = { 0x72, 0x02 }, ["3,1"] = { 0x72, 0x03 } }
local cave = {
  def = { warps = { { x = 1, y = 1 }, { x = 3, y = 1 } } },
  tileset = { base = "TILESET_CAVE", sources = csrc, tilesPerRow = 16, imageWidth = 128, imageHeight = 256 },
  cellCollision = function(_, x, y) local c = ccells[x .. "," .. y]; return c and c[1] or 0x00 end,
  tileAt = function(_, tx, ty)
    local c = ccells[math.floor(tx / 2) .. "," .. math.floor(ty / 2)]
    return c and c[2] or 0x04
  end,
}
eq(#VoxelIceLadders.ups(cave), 1, "a cave's ladder up")
eq(#VoxelIceLadders.downs(cave), 1, "and its ladder down")
-- the floors around stand 16 px up (the mod's raised cave floor)
local shapes = setmetatable({}, { __index = function() return { h = 16, art = "flat" } end })
local C = { skip = {}, ground = {}, objectQuads = {}, shapeAt = shapes }
eq(VoxelIceLadders.build(C, cave, key), 2, "both built")
local hi, lo = -math.huge, math.huge
local downLo = math.huge
for _, q in ipairs(C.objectQuads) do
  for i = 1, 4 do
    hi, lo = math.max(hi, q[i][2]), math.min(lo, q[i][2])
    if q[i][1] >= 48 then downLo = math.min(downLo, q[i][2]) end
  end
end
eq(hi, 16 + VoxelIceLadders.HEIGHT, "the ladder up rises from the raised floor")
eq(downLo, 16 - VoxelIceLadders.SHAFT, "the ladder down's shaft sinks into it")
eq(C.skip[key(6, 2)], true, "the ladder down's tiles are skipped")

print(("polished_cart_voxel_ice_ladders_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
