-- Polished's dual map connections (cart/runtime/DualConnections.lua): north
-- off Route 35 Coast South goes to Olivine City west of column 30 and to
-- Route 35 Coast North from it on, never to the seam map the header names.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local DualConnections = dofile("cart/runtime/DualConnections.lua")
local Map = require("src.world.gen2.Map")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- the cache's headers (constants/map_constants.asm sizes)
local maps = {
  OLIVINE_CITY = { id = "OLIVINE_CITY", width = 22, height = 16, map = 13, group = 1 },
  ROUTE_35_COAST_NORTH = { id = "ROUTE_35_COAST_NORTH", width = 11, height = 13, map = 14, group = 1 },
  ROUTE_35_COAST_SOUTH = { id = "ROUTE_35_COAST_SOUTH", width = 26, height = 14, map = 15, group = 1 },
}

local c = DualConnections.resolve(maps, "ROUTE_35_COAST_SOUTH", "north", 29, 0)
eq(c and c.mapId, "OLIVINE_CITY", "column 29: Olivine City")
eq(c and c.offset, -7, "Olivine's offset")
eq(c and c.yOffset, 31, "landing on Olivine's last row")
local x, y = Map.connectionLanding(maps.OLIVINE_CITY, c, "up", 29, 0)
eq(x, 43, "column 29 lands on Olivine's column 43 (its south edge strip)")
eq(y, 31, "on its bottom row")

c = DualConnections.resolve(maps, "ROUTE_35_COAST_SOUTH", "north", 30, 0)
eq(c and c.mapId, "ROUTE_35_COAST_NORTH", "column 30: Route 35 Coast North")
eq(c and c.xOffset, -30, "Coast North's xOffset")
x, y = Map.connectionLanding(maps.ROUTE_35_COAST_NORTH, c, "up", 37, 0)
eq(x, 7, "column 37 lands on Coast North's column 7")
eq(y, 25, "on its bottom row")

eq(DualConnections.resolve(maps, "ROUTE_35_COAST_SOUTH", "south", 30, 27), nil, "the south edge is plain")
eq(DualConnections.resolve(maps, "OLIVINE_CITY", "north", 3, 0), nil, "other maps are plain")

print(("polished_cart_dual_connections_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
