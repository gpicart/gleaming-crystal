-- The 3D height audit's checks (cart/tests/drivers/heights_lib.lua) on small
-- hand-made maps.
package.path = "./?.lua;./?/init.lua;" .. package.path
local Heights = dofile("cart/tests/drivers/heights_lib.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- A map from rows of cells: each char is a cell; `cells[ch]` = { coll,
-- source tile, height }.
local function mapOf(rows, cells, opts)
  opts = opts or {}
  local function cell(x, y)
    local r = rows[y + 1]
    local ch = r and r:sub(x + 1, x + 1)
    return ch and ch ~= "" and cells[ch] or nil
  end
  return {
    id = "TEST", tileset = opts.tileset or "TILESET_JOHTO_OVERCAST", W = #rows[1], H = #rows,
    coll = function(x, y) local c = cell(x, y); return c and c[1] end,
    walkable = function(x, y)
      local c = cell(x, y)
      return c ~= nil and (c[1] == 0x00 or (c[1] >= 0xa0 and c[1] <= 0xb7))
    end,
    tile = function(tx, ty) local c = cell(math.floor(tx / 2), math.floor(ty / 2)); return c and c[2] end,
    h = function(tx, ty) local c = cell(math.floor(tx / 2), math.floor(ty / 2)); return c and c[3] end,
    stamps = opts.stamps,
    data = opts.data,
  }
end
local function count(cases, check)
  local n = 0
  for _, c in ipairs(cases) do if c.check == check then n = n + 1 end end
  return n
end

-- step: rock at 16 beside sand at 0, both walkable (the Rugged Road's pits)
local cells = { R = { 0x00, 0x3a, 16 }, s = { 0x00, 0x14f, 0 }, ["#"] = { 0x07, 0x4a, 16 },
  w = { 0xb2, 0x14b, 0 } }
local found = Heights.forMap(mapOf({ "RRss" }, cells))
eq(count(found, "step"), 1, "rock beside sand at another height is a step")
found = Heights.forMap(mapOf({ "RR", "ww" }, cells))
eq(count(found, "step"), 0, "a wall edge between them is no step")

-- face: two face cells (four tile rows, 32 px) between floors 16 px apart
local data = { face = { [0x4a] = true }, stair = {} }
local fcells = { u = { 0x00, 0x3a, 16 }, F = { 0x07, 0x4a, 8 }, d = { 0x00, 0x3a, 0 }, U = { 0x00, 0x3a, 32 } }
found = Heights.forMap(mapOf({ "u", "F", "F", "d" }, fcells, { data = data }))
eq(count(found, "face"), 2, "a 32 px face over a 16 px drop (each of its two tile columns)")
found = Heights.forMap(mapOf({ "U", "F", "F", "d" }, fcells, { data = data }))
eq(count(found, "face"), 0, "a 32 px face over a 32 px drop")

-- rim: 0x39 draws a drop to the west; the plateau east of it must stand higher
local rcells = { l = { 0x00, 0x3a, 0 }, r = { 0x07, 0x39, 16 }, p = { 0x00, 0x3a, 0 }, P = { 0x00, 0x3a, 16 } }
found = Heights.forMap(mapOf({ "lrp" }, rcells))
eq(count(found, "rim"), 1, "a flat plateau behind its rim (Snowtop)")
found = Heights.forMap(mapOf({ "lrP" }, rcells))
eq(count(found, "rim"), 0, "a raised one")

-- ledge: jumping south (0xa3) must not land higher
local lcells = { a = { 0x00, 0x3a, 0 }, L = { 0xa3, 0x3a, 0 }, b = { 0x00, 0x3a, 16 }, c = { 0x00, 0x3a, -8 } }
eq(count(Heights.forMap(mapOf({ "a", "L", "b" }, lcells)), "ledge"), 1, "a ledge landing higher")
eq(count(Heights.forMap(mapOf({ "a", "L", "c" }, lcells)), "ledge"), 0, "a ledge landing lower")

-- sunk: a tree (one cell) whose base is under the floors around it
local tcells = { g = { 0x00, 0x01, 16 }, T = { 0x07, 0x1e, 16 } }
local stamps = { { 16, 16, 32, 32, 0, what = "tree" } }
found = Heights.forMap(mapOf({ "ggg", "gTg", "ggg" }, tcells, { stamps = stamps }))
eq(count(found, "sunk"), 1, "a tree at 0 among 16 px floors")
stamps[1][5] = 16
found = Heights.forMap(mapOf({ "ggg", "gTg", "ggg" }, tcells, { stamps = stamps }))
eq(count(found, "sunk"), 0, "standing on them")

-- zones: cases near each other make one
local zones = Heights.zones({
  { map = "A", check = "step", cx = 1, cy = 1 }, { map = "A", check = "rim", cx = 3, cy = 2 },
  { map = "A", check = "step", cx = 20, cy = 20 }, { map = "B", check = "step", cx = 1, cy = 1 },
})
eq(#zones, 3, "three zones")
eq(Heights.checkList(zones[1]), "step=1 rim=1", "the first zone's checks")

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
