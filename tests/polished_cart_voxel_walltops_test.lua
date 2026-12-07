-- Windows and pictures on the walls' front only in 3D
-- (cart/runtime/compat/VoxelWallTops.lua): a decorated column of a back
-- wall gets lids wearing the plain wall's tops; plain columns, low
-- furniture and deep structures get none.
--   luajit tests/polished_cart_voxel_walltops_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local W = dofile("cart/runtime/compat/VoxelWallTops.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local keyOf = W.keyOf
local WALL = { class = "wall", art = "upright", authored = true, h = 16 }
local LOW = { class = "wall", art = "upright", authored = true, h = 8 }
local function baseClass(s) return s.class end

-- A room 4 cells (8 tiles) wide: a two-row back wall of plain wall
-- (tiles 2 / 12) with a window (8 / 18) in columns 2-3, a wall run three
-- deep in column 6, and a low wall box (a cupboard) in column 7.
local function room(env)
  local grid = {}
  local S = { shapeAt = {}, tileAt = {}, runs = {}, skip = {}, objectQuads = {} }
  for tx = 0, 7 do
    for ty = 0, 7 do grid[ty * 8 + tx] = 1 end
  end
  for tx = 0, 5 do
    local window = tx == 2 or tx == 3
    for ty = 0, 1 do
      local tile = window and (ty == 0 and 8 or 18) or (ty == 0 and 2 or 12)
      grid[ty * 8 + tx] = tile
      S.shapeAt[keyOf(tx, ty)] = WALL
      S.tileAt[keyOf(tx, ty)] = tile
    end
  end
  local run = { north = 0, extent = 3, front = 2, h = 24 }
  for ty = 0, 2 do
    grid[ty * 8 + 6] = 40 + ty
    S.shapeAt[keyOf(6, ty)] = WALL
    S.tileAt[keyOf(6, ty)] = 40 + ty
    S.runs[keyOf(6, ty)] = run
  end
  for ty = 0, 1 do
    grid[ty * 8 + 7] = 50 + ty
    S.shapeAt[keyOf(7, ty)] = LOW
    S.tileAt[keyOf(7, ty)] = 50 + ty
  end
  local map = {
    def = { width = 2, height = 2, environment = env or "INDOOR" },
    tileset = { tilesPerRow = 16, imageWidth = 128, imageHeight = 128 },
    tileAt = function(_, tx, ty) return grid[ty * 8 + tx] end,
  }
  return S, map
end

-- topOf: a pinned two-row wall tops both cells with its north row
local S, map = room()
local top, h = W.topOf(S, map, 2, 1)
eq(top, 8, "the window's lower cell is topped with the window's upper row")
eq(h, 16, "the wall's height")
eq((W.topOf(S, map, 6, 2)), 40, "a run's cell tops with its run's top rows")

-- plan: lids on the window columns only, wearing the plain wall's top
local lids = W.plan(S, map, baseClass)
eq(#lids, 4, "two lids for each of the window's two columns")
local at = {}
for _, lid in ipairs(lids) do at[lid.tx .. "," .. lid.ty] = lid end
eq(at["2,0"] and at["2,0"].tile, 2, "the window's upper cell wears the plain wall's top")
eq(at["3,1"] and at["3,1"].tile, 2, "so does its lower cell")
eq(at["3,1"] and at["3,1"].h, 16, "at the wall's height")
eq(at["0,0"], nil, "a plain column gets none")
eq(at["6,0"], nil, "a run three deep is a structure, left alone")
eq(at["7,0"], nil, "a low box is furniture, left alone")

-- a tie in a wall: a lone curtain beside a lone plain column (the plain
-- wall's tiles are the ones the room wears most, here in the one-row wall)
do
  local S4, map4 = room()
  for tx = 0, 5 do
    for ty = 0, 1 do S4.shapeAt[keyOf(tx, ty)] = nil end
  end
  local function put(tx, ty, tile)
    S4.shapeAt[keyOf(tx, ty)] = WALL
    S4.tileAt[keyOf(tx, ty)] = tile
  end
  put(0, 0, 3) put(0, 1, 13)
  put(1, 0, 2) put(1, 1, 12)
  put(3, 0, 2) put(4, 0, 2) put(5, 0, 2)
  local tie = W.plan(S4, map4, baseClass)
  local lid = {}
  for _, l in ipairs(tie) do lid[l.tx .. "," .. l.ty] = l end
  eq(lid["0,0"] and lid["0,0"].tile, 2, "the curtain gets the plain wall's top")
  eq(lid["1,0"], nil, "the plain column keeps its own")
end

-- apply: quads a hair over the top, once per scene, indoors only
eq(W.apply(S, map, baseClass), 4, "four lids added")
eq(#S.objectQuads, 4, "as object quads")
local q = S.objectQuads[1]
eq(q[1][2], 16 + W.RAISE, "raised over the box's top")
eq(q.cartWallTop, true, "marked as the cart's")
eq(W.apply(S, map, baseClass), 0, "a scene gets its lids once")
eq(#S.objectQuads, 4, "no second set")
local S2, map2 = room("TOWN")
eq(W.apply(S2, map2, baseClass), 0, "an outdoor map gets none")

-- install: wraps Structures.forMap once
local built = 0
local Structures = { forMap = function(m)
  built = built + 1
  local s = room(m.def.environment)
  return s
end }
local V = { require = function(name)
  if name == "Structures" then return Structures end
  if name == "TileShape" then return { baseClass = baseClass } end
  error("no " .. name)
end }
eq(W.install(V), true, "installs")
eq(W.install(V), true, "installs twice")
local _, m3 = room()
local S3 = Structures.forMap(m3)
eq(#S3.objectQuads, 4, "the wrapped forMap adds the lids")
eq(built, 1, "one build per call")

print(("polished_cart_voxel_walltops_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
