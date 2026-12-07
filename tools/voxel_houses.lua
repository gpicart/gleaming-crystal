-- Runs the cart's house scan (cart/runtime/voxel/HouseScan.lua) over a
-- cache from the command line, to look at the drawings the cart finds at
-- every boot.  What it writes is not committed (the audit's M5: the
-- drawings are the ROM's).
--
--   luajit tools/voxel_houses.lua <cache data/generated> [<out>]
local usage = "usage: luajit tools/voxel_houses.lua <cache data/generated> [<out>]"
local dir = assert(arg[1], usage)
local out = arg[2] or "voxel-houses.lua"
package.path = "./?.lua;" .. package.path
local HouseScan = dofile("cart/runtime/voxel/HouseScan.lua")
HouseScan.log = function(text) io.stderr:write(text) end
HouseScan.debug = os.getenv("HOUSES_DEBUG")
local Shapes = dofile("cart/runtime/compat/VoxelShapes.lua")
local function loader(name) return dofile("cart/runtime/voxel/" .. name:match("([^%.]+)$") .. ".lua") end
local result = HouseScan.build({ tilesets = dofile(dir .. "/tilesets.lua"), maps = dofile(dir .. "/maps.lua") },
  Shapes, loader, dofile("cart/runtime/voxel/big.lua"))
local f = assert(io.open(out, "w"))
f:write(HouseScan.encode(result))
f:close()
for _, l in ipairs(HouseScan.lost) do
  io.stderr:write(("LOST building %s %d,%d %dx%d (%d walkable tiles inside): it lies flat in 3D\n"):format(
    l.map, l.box[1], l.box[2], l.box[3], l.box[4], l.open))
end
for _, o in ipairs(HouseScan.orphans) do
  io.stderr:write(("FACADE %s %s %d,%d %dx%d (%d wall tiles in no house): lies flat in 3D unless allowed\n"):format(
    o.map, o.ts, o.box[1], o.box[2], o.box[3], o.box[4], o.n))
end
for _, d in ipairs(HouseScan.doorless) do
  io.stderr:write(("DOOR %s %d,%d -> %s (%s): no house over it, Gmarc's fallback draws it unless allowed\n"):format(
    d.map, d.x, d.y, d.dest, d.ts))
end
io.stderr:write("wrote " .. out .. "\n")
