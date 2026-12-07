-- The house's basements, decorated (cart/runtime/HouseBasementDecor.lua):
-- nothing stands in the way of the stairs or the people.
--   luajit tests/polished_cart_housebasementdecor_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart house basement decor")
local check, eq = S.check, S.eq

local Decor = require("cart.runtime.HouseBasementDecor")
local House = require("cart.runtime.House")
local HDC = require("cart.runtime.HouseDayCare")

-- The solid cells of each block the basements use ({ dx, dy } in the
-- block), as the blocks' collision reads (HouseFurniture's masks).  The
-- posters and the rug are walked past / on; the wall's own row (y 0) is
-- solid anyway.
local SOLID = {
  [0x71] = { { 1, 0 } },
  [require("cart.runtime.HouseBlocks").blockFor(0x71, "v")] = { { 1, 1 } },
  [require("cart.runtime.HouseBlocks").blockFor(0x71, "hv")] = { { 0, 1 } },
  [0x68] = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } },
  [0x77] = { { 0, 0 }, { 0, 1 } },
  [Decor.CRIB_TOP] = { { 1, 1 } },
  [Decor.CRIB_BOTTOM] = { { 1, 0 } },
  [0x75] = {}, [0xa1] = {}, [0xa2] = {}, [0xa3] = {}, [0xa5] = {},
}

local W, H = House.BASEMENT_W * 2, House.BASEMENT_H * 2
local function key(x, y) return y * 100 + x end

-- The way from the stairs: every cell reached from the cell under them.
local function reach(blocked)
  local seen, todo = { [key(0, 1)] = true }, { { 0, 1 } }
  while #todo > 0 do
    local c = table.remove(todo)
    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
      local x, y = c[1] + d[1], c[2] + d[2]
      if x >= 0 and y >= 1 and x < W and y < H and not blocked[key(x, y)] and not seen[key(x, y)] then
        seen[key(x, y)] = true
        todo[#todo + 1] = { x, y }
      end
    end
  end
  return seen
end

local function blockedOf(mapId, people)
  local blocked = {}
  for _, b in ipairs(Decor.BLOCKS[mapId]) do
    local mask = SOLID[b[3]]
    check(mask ~= nil, ("%s: block $%02x has a known mask"):format(mapId, b[3]))
    check(b[1] >= 0 and b[1] < House.BASEMENT_W and b[2] >= 0 and b[2] < House.BASEMENT_H,
      ("%s: block (%d, %d) in the map"):format(mapId, b[1], b[2]))
    for _, c in ipairs(mask or {}) do blocked[key(b[1] * 2 + c[1], b[2] * 2 + c[2])] = true end
  end
  for _, d in ipairs(Decor.DOLLS[mapId]) do
    if not d[4] then blocked[key(d[1], d[2])] = true end
  end
  for _, p in ipairs(people) do blocked[key(p[1], p[2])] = true end
  return blocked
end

-- A person is reached when a cell beside them is.
local function talkable(seen, p)
  for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
    if seen[key(p[1] + d[1], p[2] + d[2])] then return true end
  end
  return false
end

-- The sellers' basement.
do
  local people = {}
  for name, p in pairs(House.SERVICE_PLACES) do people[#people + 1] = { p.x, p.y, name } end
  local blocked = blockedOf(House.BASEMENT, people)
  local seen = reach(blocked)
  for _, p in ipairs(people) do check(talkable(seen, p), "B1F: the " .. p[3] .. " is reached") end
  -- The way down to the Day Care: its stairs from the cell under them.
  local down = House.BASEMENT_DOWN
  check(seen[key(down[1], down[2] + 1)], "B1F: the stairs down are reached")
  -- The plants in the south corners, out of the way (playtest 2026-11-26).
  check(blocked[key(0, H - 1)] and blocked[key(W - 1, H - 1)], "B1F: the plants in the south corners")
  for y = 1, H - 1 do
    for x = 0, W - 1 do
      if not blocked[key(x, y)] then check(seen[key(x, y)], ("B1F: (%d, %d) reached"):format(x, y)) end
    end
  end
  -- The stairs' block is House.onBasement's, never a piece's.
  local sb = House.BASEMENT_DOWN_BLOCK
  for _, b in ipairs(Decor.BLOCKS[House.BASEMENT]) do
    check(not (b[1] == sb[1] and b[2] == sb[2]), "B1F: nothing on the stairs' block")
  end
end

-- The Day Care's basement: the lady and her two Pokemon.
do
  local people = { { HDC.CELL[1], HDC.CELL[2], "lady" } }
  for i, c in ipairs(HDC.MON_CELLS) do people[#people + 1] = { c[1], c[2], "Pokemon " .. i } end
  local blocked = blockedOf(House.DAYCARE, people)
  local seen = reach(blocked)
  for _, p in ipairs(people) do check(talkable(seen, p), "B2F: the " .. p[3] .. " is reached") end
  -- The crib in the north-east corner, against the wall (playtest 2026-11-26).
  check(blocked[key(W - 1, 1)] and blocked[key(W - 1, 2)] and not blocked[key(W - 1, 3)],
    "B2F: the crib on (7, 1) and (7, 2)")
  -- No floor walled in (playtest 2026-11-26: the crib shut the cells
  -- before the TV off).
  for y = 1, H - 1 do
    for x = 0, W - 1 do
      if not blocked[key(x, y)] then check(seen[key(x, y)], ("B2F: (%d, %d) reached"):format(x, y)) end
    end
  end
end

-- The dolls on the table stand on the table's cells.
for _, d in ipairs(Decor.DOLLS[House.DAYCARE]) do
  if d[4] then
    check(d[1] >= 0 and d[1] <= 1 and d[2] >= 4 and d[2] <= 5, d[3] .. " on the table")
  end
end

-- The maps take the blocks (the stairs' block left alone).
local maps = {
  [House.BASEMENT] = { width = House.BASEMENT_W, blocks = { unpack(House.BASEMENT_BLOCKS) } },
  [House.DAYCARE] = { width = House.BASEMENT_W, blocks = { unpack(House.DAYCARE_BLOCKS) } },
}
eq(Decor.paint(maps), #Decor.BLOCKS[House.BASEMENT] + #Decor.BLOCKS[House.DAYCARE], "every block set")
eq(maps[House.BASEMENT].blocks[2], 0xa1, "B1F: the Pikachu poster on (1, 0)")
eq(maps[House.BASEMENT].blocks[4], House.BASEMENT_BLOCKS[4], "B1F: (3, 0) left to the stairs")
eq(Decor.dollName("VOLTORB"), "VOLTORB DOLL", "a doll's name")

S.finish()
