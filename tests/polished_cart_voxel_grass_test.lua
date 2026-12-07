-- Dense tall grass as clumps in 3D (cart/runtime/compat/VoxelGrass.lua).
package.path = "./?.lua;./?/init.lua;" .. package.path

local VoxelGrass = require("cart.runtime.compat.VoxelGrass")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- A 16x8 atlas: tile 0 all dark (the islands' bush), tile 1 a few blades on white.
local function pixel(x, y)
  if x < 8 then return 0.3 end
  return ((x == 9 or x == 12) and y > 2) and 0.3 or 1.0
end
local data = { getPixel = function(_, x, y) local v = pixel(x, y); return v, v, v, 1 end }
local tileset = { tilesPerRow = 2, imageWidth = 16, imageHeight = 8 }

eq(VoxelGrass.density(tileset, data, 0), 64, "the bush stands whole")
eq(VoxelGrass.density(tileset, data, 1), 10, "the blades are few")

-- The clumps: no quad above the cut, three depths, tips not one line.
local tpl = VoxelGrass.template(tileset, data, 0, VoxelGrass.PATTERNS[1])
local tops, depths, over = {}, {}, false
for _, q in ipairs(tpl) do
  local xmin, xmax, ymax = 99, -1, 0
  for _, c in ipairs({ q[1], q[2], q[3], q[4] }) do
    xmin, xmax, ymax = math.min(xmin, c[1]), math.max(xmax, c[1]), math.max(ymax, c[2])
  end
  local cut = VoxelGrass.PATTERNS[1].cut
  if xmin == xmax then        -- an end wall: the column on either side
    local a, b = cut[xmin + 1] or 8, cut[xmin] or 8
    if ymax > 8 - math.min(a, b) then over = true end
  else
    for col = xmin, xmax - 1 do
      if ymax > 8 - cut[col + 1] then over = true end
    end
  end
  if q.shade == 1.0 and q[1][2] == q[3][2] then tops[q[1][2]] = true end
  if q[1][3] == q[2][3] and q[1][3] == q[3][3] then depths[q[1][3]] = true end
end
eq(over, false, "nothing stands above a column's tip")
local nTops = 0
for _ in pairs(tops) do nTops = nTops + 1 end
eq(nTops >= 4, true, "the tips stop at several heights")
local nDepths = 0
for _ in pairs(depths) do nDepths = nDepths + 1 end
eq(nDepths, 5, "three clumps at three depths (two share a plane)")

-- The wrap: dense tiles are the cart's, sparse ones go to the mod.
local key = function(tx, ty) return (ty + 64) * 4096 + (tx + 64) end
local grass = { art = "grass" }
local S = { shapeAt = {}, tileAt = {}, grassQuads = {} }
for tx = 0, 3 do
  S.shapeAt[key(tx, 0)] = grass
  S.tileAt[key(tx, 0)] = tx < 2 and 0 or 1
end
local seen = {}
local Structures = {
  buildGrass = function(S2, _, x0, x1, y0, y1)
    for ty = y0, y1 do for tx = x0, x1 do
      local s = S2.shapeAt[key(tx, ty)]
      if s and s.art == "grass" then seen[#seen + 1] = tx end
    end end
  end,
}
local V = { require = function(name) assert(name == "Structures"); return Structures end }
eq(VoxelGrass.install(V), true, "installed")
local map = { tileset = tileset, isGrassCell = function() return true end }
Structures.buildGrass(S, map, 0, 3, 0, 0, data)
eq(#seen, 2, "the mod builds only the sparse tiles")
eq(seen[1], 2, "the first sparse tile")
eq(S.shapeAt[key(0, 0)], grass, "the dense tiles' shapes are given back")
eq(#S.grassQuads > 0, true, "the cart stamped the dense tiles")
eq(VoxelGrass.install(V), true, "installing twice is harmless")

print(("%d/%d passed"):format(passed, total))
os.exit(passed == total and 0 or 1)
