-- Route 16's pink decoration and its pond redrawn as trees
-- (cart/runtime/TreeBlocks.lua).
--   luajit tests/polished_cart_treeblocks_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart tree blocks")
local check, eq = S.check, S.eq

local TreeBlocks = require("cart.runtime.TreeBlocks")

-- Route 16's block rows 6-10 as Polished draws them.
local ROWS = {
  [6] = "0f 0f 0f 0f 0f 01 01 01 0f 0f 0f 0f 0f 0f",
  [7] = "0f 0f 0f 0f 0f 5e b8 5f 0f 0f 0f 0f 0f 0f",
  [8] = "0f c4 c6 86 86 62 b8 ae 86 86 87 0f 0f 0f",
  [9] = "0f c8 43 43 43 b4 b8 b5 43 43 8b 0f 0f 0f",
  [10] = "c6 cc 43 43 43 62 b8 ae 43 43 8b 0f 0f 0f",
}
local function route()
  local w, h = 14, 11
  local blocks = {}
  for i = 1, w * h do blocks[i] = 0x01 end
  for y, r in pairs(ROWS) do
    local x = 0
    for b in r:gmatch("%S+") do blocks[y * w + x + 1] = tonumber(b, 16) x = x + 1 end
  end
  return { width = w, height = h, blocks = blocks }
end
local function at(def, x, y) return def.blocks[y * def.width + x + 1] end

local maps = { ROUTE_16_NORTHEAST = route(), ROUTE_16_NORTHWEST = route() }
eq(TreeBlocks.paint(maps), 66, "both halves of the route get their 33 blocks")
for id, def in pairs(maps) do
  local others = 0
  for y = 7, 10 do
    for x = 0, 13 do
      if not (x == 0 and y == 10) and at(def, x, y) ~= 0x0f then others = others + 1 end
    end
  end
  eq(others, 0, id .. ": the houses, the pond and the road ends are forest")
  eq(at(def, 0, 10), 0xc6, id .. ": the shore going on into Route 16 West stays")
  eq(at(def, 5, 6), 0x01, id .. ": the path above is untouched")
end
eq(TreeBlocks.paint(maps), 66, "painting again changes nothing")
local other = route()
other.blocks[7 * other.width + 6 + 1] = 0x22
eq(TreeBlocks.paint({ ROUTE_16_NORTHEAST = other }), 32, "a block that is not the decoration is left alone")
eq(at(other, 6, 7), 0x22, "as it was")
eq(TreeBlocks.paint({}), 0, "no maps, nothing")
check(#TreeBlocks.LIST == 66, "the list is the 33 blocks of each half")

S.finish()
