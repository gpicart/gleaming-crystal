-- The view from Snowtop's summit in 3D (cart/runtime/compat/VoxelVista.lua):
-- the picture of Olivine sinks below the edge, and its sea takes the mod's
-- water class so the reflective pass draws it.
--   luajit tests/polished_cart_voxel_vista_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local VoxelVista = dofile("cart/runtime/compat/VoxelVista.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local map = { id = "SNOWTOP_MOUNTAIN_OUTSIDE", widthCells = 20 }
local ground = { class = "ground", h = 0 }
local water = { class = "water", h = -2 }

local s = VoxelVista.shape(map, ground, 4, 3, 0x20, water)
eq(s and s.class, "ground", "a view tile keeps its class")
eq(s and s.h, -160, "and sinks by the drop")
eq(ground.h, 0, "the mod's shape is not changed")

local w = VoxelVista.shape(map, ground, 4, 3, 0x03, water)
eq(w and w.class, "water", "the view's sea is water")
eq(w and w.h, -160, "sunk level with the view")
eq(w and w.art, "flat", "drawn flat")
eq(VoxelVista.shape(map, ground, 5, 3, 0x3b, water).class, "water", "a shore edge of the sea")
eq(VoxelVista.shape(map, ground, 5, 3, 0x52, water).class, "water", "the other shore edge")
eq(VoxelVista.shape(map, ground, 5, 3, 0x1003, water).class, "water", "a mirrored sea tile")
eq(VoxelVista.shape(map, ground, 4, 3, 0x03, water), w, "one copy per class and drop")
eq(water.h, -2, "the mod's water class is not changed")

eq(VoxelVista.shape(map, ground, 4, 3, 0x03, nil).class, "ground", "no water class: ground as before")
eq(VoxelVista.shape(map, ground, 4, 60, 0x03, water), nil, "below the view: untouched")
eq(VoxelVista.shape({ id = "ROUTE_30" }, ground, 4, 3, 0x03, water), nil, "another map: untouched")
eq(VoxelVista.shape(map, ground, -1, 3, 0x03, water).class, "ground", "past the map's edge: the plain outside")

VoxelVista.towns.SNOWTOP_MOUNTAIN_OUTSIDE = true
eq(VoxelVista.shape(map, ground, 4, 3, 0x20, water).h, -3000, "with the town drawn, the picture sinks out of sight")
VoxelVista.towns.SNOWTOP_MOUNTAIN_OUTSIDE = nil

-- the town under the view (playtest 2026-11-27): the real Olivine's scene
local list = { { id = "ROUTE_39" } }
local town = { id = "OLIVINE_CITY" }
local drawn = VoxelVista.withTown(list, town)
eq(#drawn, 2, "the town joins the neighbours")
eq(drawn[2], town, "after the real ones")
eq(#list, 1, "the engine's own list is left alone")
eq(VoxelVista.withTown(list, town), drawn, "one copy per list")
eq(VoxelVista.withTown(drawn, town), drawn, "never twice")
eq(VoxelVista.withTown(list, nil), list, "no town: the list as it is")

local Mat4 = {
  translate = function(x, y, z) return { 1, 0, 0, x, 0, 1, 0, y, 0, 0, 1, z, 0, 0, 0, 1 } end,
  scale = function(x, y, z) return { x, 0, 0, 0, 0, y, 0, 0, 0, 0, z, 0, 0, 0, 0, 1 } end,
  rotateY = function(a)
    local c, s2 = math.cos(a), math.sin(a)
    return { c, 0, s2, 0, 0, 1, 0, 0, -s2, 0, c, 0, 0, 0, 0, 1 }
  end,
  mul = function(a, b)
    local r = {}
    for i = 0, 3 do for j = 0, 3 do
      local v = 0
      for n = 0, 3 do v = v + a[i * 4 + n + 1] * b[n * 4 + j + 1] end
      r[i * 4 + j + 1] = v
    end end
    return r
  end,
}
local function apply(m, x, y, z)
  return m[1] * x + m[2] * y + m[3] * z + m[4], m[5] * x + m[6] * y + m[7] * z + m[8],
    m[9] * x + m[10] * y + m[11] * z + m[12]
end
local v = VoxelVista.MAPS.SNOWTOP_MOUNTAIN_OUTSIDE
local m = VoxelVista.townMatrix(v, { width = 20, height = 18 }, Mat4)
local function near(a, b) return math.abs(a - b) < 1e-6 end
local x, y, z = apply(m, 0, 0, 0)
eq(near(y, -160), true, "the town stands at the view's depth")
eq(near(z, 448), true, "its north edge on the view's south edge (turned round)")
eq(near(x, 256 + 640 * 0.6 / 2), true, "its west edge to the east (turned round)")
x, y, z = apply(m, 640, 0, 576)
eq(near(z, 448 - 576 * 0.6), true, "its sea far off")
eq(near(x, 256 - 640 * 0.6 / 2), true, "at 60%")

print(("%d/%d checks passed"):format(passed, total))
if passed ~= total then os.exit(1) end
