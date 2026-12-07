-- Map blocks the cart redraws as trees, in 2D and 3D alike.
--
-- Playtest (gpicart, 2026-12-02): Route 16's north-east and north-west
-- halves draw, under the path west of Celadon, four small pink houses
-- stacked in a column ($b8) with a band of roof and wings ($b4 $b5), a
-- pond round them and the ends of a road.  No door leads anywhere and there
-- is nothing to find; in 3D it stood as a pile of half houses whatever
-- model it got.  gpicart: "change it for trees", the water and the rest
-- too.  Every block of those four rows is the route's forest ($0f) but the
-- shore at the west edge, which goes on into Route 16 West's pond.
local TreeBlocks = {}

local FOREST = 0x0f

-- The rows as Polished draws them (block x 0-13), "--" for forest already.
local ROWS = {
  [7] = "-- -- -- -- -- 5e b8 5f -- -- -- -- -- --",
  [8] = "-- c4 c6 86 86 62 b8 ae 86 86 87 -- -- --",
  [9] = "-- c8 43 43 43 b4 b8 b5 43 43 8b -- -- --",
  [10] = "c6 cc 43 43 43 62 b8 ae 43 43 8b -- -- --",
}
local KEEP = { [10] = { [0] = true } }

-- { map, block x, block y, the block drawn there now, the cart's }
TreeBlocks.LIST = {}
for _, map in ipairs({ "ROUTE_16_NORTHEAST", "ROUTE_16_NORTHWEST" }) do
  for y = 7, 10 do
    local x = 0
    for b in ROWS[y]:gmatch("%S+") do
      if b ~= "--" and not (KEEP[y] and KEEP[y][x]) then
        table.insert(TreeBlocks.LIST, { map, x, y, tonumber(b, 16), FOREST })
      end
      x = x + 1
    end
  end
end

-- Into the maps' blocks (once, as the maps are routed): how many.  A block
-- that is neither the old one nor the new one is left alone.
function TreeBlocks.paint(maps)
  local n = 0
  for _, e in ipairs(TreeBlocks.LIST) do
    local def = maps and maps[e[1]]
    if def and def.blocks and def.width then
      local i = e[3] * def.width + e[2] + 1
      if def.blocks[i] == e[4] or def.blocks[i] == e[5] then
        def.blocks[i] = e[5]
        n = n + 1
      end
    end
  end
  return n
end

function TreeBlocks.apply(mod, _link, Log)
  local data = mod.game and mod.game.data
  local n = TreeBlocks.paint(data and data.gen2Maps)
  if Log then Log.say("tree blocks: %d", n) end
  return true
end

return TreeBlocks
