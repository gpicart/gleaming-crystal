-- The back wall behind furniture in 3D (cart/runtime/compat/VoxelWallBacks.lua):
-- a one-row wall run over furniture stands as tall as the rest of the
-- wall, and a furniture column of the wall line gets a plane of plain wall
-- behind it; walkable cells (a doorway) and outdoor maps get nothing.
--   luajit tests/polished_cart_voxel_wallbacks_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local B = dofile("cart/runtime/compat/VoxelWallBacks.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local keyOf = B.keyOf
local WALL = { class = "wall", art = "upright" }
local COUNTER = { class = "counter", art = "upright" }
local FLOOR = { class = "ground", flat = true }
local function baseClass(s) return s.class end

-- A Center's back wall, 10 tiles wide: a two-row wall (3 over 13, its
-- mirror 4 over 13 in odd columns) in columns 0-1 and 6-9; columns 2-3 the
-- wall's upper row over the counter's arm (a one-row run, 8 px); columns
-- 4-5 a model (the healing machine) over both rows; column 9's lower cell
-- row (cells 4 and on) is a doorway, walkable.
local function room(env)
  local grid = {}
  local S = { shapeAt = {}, tileAt = {}, runs = {}, skip = {}, objectQuads = {} }
  for tx = 0, 9 do
    for ty = 0, 5 do
      grid[ty * 10 + tx] = 1
      S.shapeAt[keyOf(tx, ty)] = FLOOR
    end
  end
  local function wall(tx, rows)
    local run = { north = 0, extent = rows, front = rows - 1, h = rows * 8 }
    for ty = 0, rows - 1 do
      grid[ty * 10 + tx] = ty == 0 and (3 + tx % 2) or 13
      S.shapeAt[keyOf(tx, ty)] = WALL
      S.runs[keyOf(tx, ty)] = run
    end
    return run
  end
  for _, tx in ipairs({ 0, 1, 6, 7, 8, 9 }) do wall(tx, 2) end
  local short = { wall(2, 1), wall(3, 1) }
  for tx = 2, 3 do
    grid[10 + tx] = 60
    S.shapeAt[keyOf(tx, 1)] = COUNTER
  end
  for tx = 4, 5 do
    for ty = 0, 1 do
      grid[ty * 10 + tx] = 20 + ty
      S.skip[keyOf(tx, ty)] = true
    end
  end
  local map = {
    def = { width = 3, height = 2, environment = env or "INDOOR" },
    tileset = { tilesPerRow = 16, imageWidth = 128, imageHeight = 128 },
    tileAt = function(_, tx, ty)
      if tx < 0 or ty < 0 or tx > 9 or ty > 5 then return nil end
      return grid[ty * 10 + tx]
    end,
  }
  return S, map, short
end
local function walkable() return false end

-- lines: the wall line on row 0, 16 px, its plain wall per parity
local S, map, short = room()
local lines = B.lines(S, map, baseClass)
eq(lines[0] and lines[0].h, 16, "the line's height is its two-row runs'")
eq(lines[0] and lines[0].plain[0], "3,13", "the plain wall of even columns")
eq(lines[0] and lines[0].plain[1], "4,13", "and of odd ones (the mirror)")

-- raises: the counter arm's one-row runs
local raises = B.raises(S, map, baseClass, lines)
eq(#raises, 2, "both columns over the counter")
eq(raises[1] and raises[1].tx, 2, "the first one")
eq(raises[1] and raises[1].h, 16, "raised to the wall's height")

-- backings: behind the short columns and the model, not the full wall
local planes = B.backings(S, map, lines, walkable)
local at = {}
for _, p in ipairs(planes) do at[p.tx] = p end
eq(#planes, 4, "columns 2-5")
eq(at[4] and at[4].top, 3, "the plain wall's upper row, even column")
eq(at[5] and at[5].top, 4, "odd column: the mirror")
eq(at[5] and at[5].bottom, 13, "its lower row")
eq(at[0], nil, "a full wall column gets none")
eq(#B.backings(S, map, lines, function(cx) return cx == 2 end), 2, "a walkable cell (a doorway) gets none")

-- apply: raised runs and the planes' quads, once
local nr, np = B.apply(S, map, baseClass, walkable)
eq(nr, 2, "two runs raised")
eq(np, 4, "four planes")
eq(short[1].h, 16, "the run stands 16 px now")
eq(short[1].peak, 16, "its peak too")
eq(#S.objectQuads, 8, "two 8 px bands per plane")
local q = S.objectQuads[1]
eq(q.cartWallBack, true, "marked as the cart's")
eq(q[1][3], B.INSET, "at the line's north edge, a hair inside")
eq(q[3][2], 0, "the bottom band from the floor")
eq(B.apply(S, map, baseClass, walkable), 0, "a scene gets them once")
eq(#S.objectQuads, 8, "no second set")
local S2, map2, short2 = room("TOWN")
eq(B.apply(S2, map2, baseClass, walkable), 0, "an outdoor map gets none")
eq(short2[1].h, 8, "and keeps its runs")

-- walkableOf: a map without collision is all solid
eq(B.walkableOf({})(0, 0), false, "no collision: nothing walkable")

print(("polished_cart_voxel_wallbacks_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
