-- Mountain rock you walk on stays flat (cart/runtime/compat/VoxelWalkRock.lua):
-- the wrapped MountainShape.at keeps a walkable rock cell at its own height,
-- and the rock you cannot walk on rises from it.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local W = dofile("cart/runtime/compat/VoxelWalkRock.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- A stand-in for his MountainShape.at: a mountain cell rises 8 per tile of
-- distance (4-neighbour) from the nearest cell that `raw` says is not rock.
local function his(map, shapes, s, tx, ty, raw)
  local names = {}
  for _, c in ipairs(shapes.mountain.classes) do names[c] = true end
  if not names[s.class] then return s end
  local best = math.huge
  local Wd, Hd = map.def.width * 4, map.def.height * 4
  for y = 0, Hd - 1 do
    for x = 0, Wd - 1 do
      local r = raw(map, shapes, map:tileAt(x, y), x, y)
      if not names[r.class] then best = math.min(best, math.abs(x - tx) + math.abs(y - ty)) end
    end
  end
  if best == math.huge then best = 0 end
  return { class = s.class, h = s.h + 8 * best }
end

-- An 8x1 map (2 blocks): all rock; cells (collision 16 px) in `walk` are
-- land, the rest wall; a warp at cell 0,0.
local ROCK = { class = "rock", h = 16 }
local function map(walk)
  return {
    def = { width = 2, height = 1, warps = { { x = 0, y = 0 } } },
    tileAt = function() return 1 end,
    cellCollision = function(_, cx) return walk[cx] and 0 or 7 end,
  }
end
local shapes = { mountain = { classes = { "rock" } } }
local function raw() return ROCK end
local isWalkable = function(c) return c == 0 and "land" or "wall" end

local wrapped = W.at(his, nil, isWalkable)
local m = map({ [0] = true, [1] = true })
-- tiles 0-3 walkable (cells 0-1), 4-7 wall.
eq(wrapped(m, shapes, ROCK, 0, 0, raw).h, 16, "walkable rock keeps its height")
eq(wrapped(m, shapes, ROCK, 3, 0, raw).h, 16, "walkable rock next to the wall stays flat")
eq(wrapped(m, shapes, ROCK, 4, 0, raw).h, 24, "wall rock rises from the walkable floor")
eq(wrapped(m, shapes, ROCK, 7, 0, raw).h, 48, "and keeps rising away from it")
eq(his(m, shapes, ROCK, 0, 0, raw).h, 16, "his own: no edge at all, flat 16")

-- A map the levels solver owns is left to his.
local calls = 0
local spy = function(...) calls = calls + 1; return his(...) end
local levels = W.at(spy, function() return true end, isWalkable)
eq(levels(m, shapes, ROCK, 0, 0, raw).h, 16, "levels map answers his")
eq(calls, 1, "his called once on a levels map")

-- Not a mountain class: untouched.
local grass = { class = "ground", h = 0 }
eq(wrapped(m, shapes, grass, 0, 0, raw), grass, "other classes pass through")

-- walkable(): a map without collision is never walkable.
eq(W.walkable({}, 0, 0, isWalkable), false, "no collision -> not walkable")
-- Land no path reaches (cell 3, behind the wall at 1-2) is scenery: it rises.
local island = map({ [0] = true, [3] = true })
eq(W.walkable(island, 6, 0, isWalkable), false, "unreached land is not walkable")
eq(wrapped(island, shapes, ROCK, 6, 0, raw).h, 56, "unreached rock keeps rising")
eq(wrapped(island, shapes, ROCK, 0, 0, raw).h, 16, "the reached cell stays flat")
-- A connection reaches its edge: no warps, east connection -> cell 3 reached.
local edge = map({ [0] = true, [3] = true })
edge.def.warps, edge.def.connections = nil, { east = {} }
eq(W.walkable(edge, 7, 1, isWalkable), true, "connection edge seeds the flood")
eq(W.walkable(edge, 0, 0, isWalkable), false, "and the far land stays unreached")
-- Water (Surf) and cut trees carry the flood.
local surf = map({ [0] = true, [3] = true })
surf.cellCollision = function(_, cx) return cx == 0 and 0 or cx == 1 and 0x29 or cx == 2 and 0x12 or 0 end
local perm2 = function(c) return c == 0 and "land" or c == 0x29 and "water" or "wall" end
eq(W.walkable(surf, 6, 0, perm2), true, "land across water and a cut tree is reached")
eq(W.walkable(m, 3, 0, isWalkable), true, "tile 3 sits in cell 1")
eq(W.walkable(m, 4, 0, isWalkable), false, "tile 4 sits in cell 2")

-- Playtest (2026-12-06, Route 22): a one-way wall (COLL_UP_WALL $b2) cannot
-- be stepped down onto, so the rock past it is scenery.  Cells 2x4, a warp at
-- 0,0; row 2 is the up-wall, row 3 land below it.
local function tall(rows)
  return {
    def = { width = 1, height = 2, warps = { { x = 0, y = 0 } } },
    tileAt = function() return 1 end,
    cellCollision = function(_, _, cy) return rows[cy] end,
  }
end
local landish = function(c) return (c == 0 or c == 0xb2) and "land" or "wall" end
if W.stepPermitted then
  local wall = tall({ [0] = 0, [1] = 0, [2] = 0xb2, [3] = 0 })
  eq(W.walkable(wall, 0, 2, landish), true, "row 1 above the one-way wall is reached")
  eq(W.walkable(wall, 0, 4, landish), false, "the one-way wall is not stepped down onto")
  eq(W.walkable(wall, 0, 6, landish), false, "nor the rock past it")
else
  print("note: engine Permissions not loadable, one-way wall checks skipped")
end

-- Playtest (2026-12-07, Route 45): a floor reached only by jumping a ledge
-- (the player stands on it and hops two cells, over a wall) is reached.
-- Cells 2x4, a warp at 0,0; row 1 a ledge hopping down ($a3), row 2 the
-- wall it jumps, row 3 the floor below.
local ledgeLand = function(c) return (c == 0 or c == 0xa3) and "land" or "wall" end
if W.ledgeFacings then
  local hop = tall({ [0] = 0, [1] = 0xa3, [2] = 7, [3] = 0 })
  eq(W.walkable(hop, 0, 2, ledgeLand), true, "the ledge is reached")
  eq(W.walkable(hop, 0, 6, ledgeLand), true, "the floor past the ledge's hop is reached")
  local noHop = tall({ [0] = 0, [1] = 0, [2] = 7, [3] = 0 })
  eq(W.walkable(noHop, 0, 6, ledgeLand), false, "without a ledge the floor past the wall is not")
else
  print("note: engine Permissions not loadable, ledge checks skipped")
end

-- A connection edge is a start only where the next map's cell across it is
-- reached from that map's own warps and objects.
local function strip(walk, warps)
  return {
    width = 2, height = 1, tileset = "T", warps = warps,
    cells = walk,
  }
end
local function make(def)
  return {
    def = def,
    tileAt = function() return 1 end,
    cellCollision = function(_, cx) return def.cells[cx] and 0 or 7 end,
  }
end
-- B: cells 0..3, a warp at cell 3, a wall at 2, so its west cell 0 (and 1) is unreached.
local B = strip({ [0] = true, [1] = true, [3] = true }, { { x = 3, y = 0 } })
-- C: all land, warp at 3: its west cell is reached.
local C = strip({ [0] = true, [1] = true, [2] = true, [3] = true }, { { x = 3, y = 0 } })
W.world = { maps = { B = B, C = C }, tilesets = { T = {} }, make = make }
local A1 = make(strip({ [0] = true, [3] = true }, nil)); A1.def.connections = { east = { mapId = "B" } }
eq(W.walkable(A1, 7, 0, isWalkable), false, "edge across from unreached land is no start")
local A2 = make(strip({ [0] = true, [3] = true }, nil)); A2.def.connections = { east = { mapId = "C" } }
eq(W.walkable(A2, 7, 0, isWalkable), true, "edge across from reached land is a start")
W.world = nil

print(("voxel walk rock: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
