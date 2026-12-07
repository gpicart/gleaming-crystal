-- Far maps placed over the current one in 3D (compat/VoxelNeighbors.lua):
-- the Ruins of Alph's Kabuto chamber stood under Violet City's rock.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local VoxelNeighbors = dofile("cart/runtime/compat/VoxelNeighbors.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- A minimal map class: every tile is 7.
local Map = {}
Map.__index = Map
function Map.new(def, tileset) return setmetatable({ def = def, tileset = tileset, id = def.id }, Map) end
function Map.tileAt() return 7 end

local root = { id = "RUINS", width = 11, height = 21 } -- 352 x 672 px

-- The overlap, in the neighbour's own tiles.
do
  -- Violet as the Ruins see it: 20 x 18 blocks at (256, -192).
  local r = VoxelNeighbors.overlap(root, { ox = 256, oy = -192 }, { width = 20, height = 18 })
  eq(r and r[1], 0, "violet: from its first column")
  eq(r and r[2], 24, "violet: from the row at the Ruins' top (192 px)")
  eq(r and r[3], 12, "violet: to the Ruins' right edge (96 px in)")
  eq(r and r[4], 72, "violet: to its own bottom")
  eq(VoxelNeighbors.overlap(root, { ox = 352, oy = 0 }, { width = 10, height = 10 }), nil,
    "east neighbour touching: none")
  eq(VoxelNeighbors.overlap(root, { ox = -64, oy = 672 }, { width = 10, height = 11 }), nil, "south neighbour: none")
  local all = VoxelNeighbors.overlap(root, { ox = 0, oy = 0 }, { width = 11, height = 21 })
  eq(all and (all[3] - all[1]) * (all[4] - all[2]), 44 * 84, "a twin on the same place: all of it")
end

-- apply: only the overlapping neighbour gets a masked map; the entry keeps
-- its id, offsets and image (the 2D view reads them).
do
  VoxelNeighbors.cache = {}
  local tileset = {}
  local violet = Map.new({ id = "VIOLET", width = 20, height = 18, connections = { west = {} } }, tileset)
  local south = Map.new({ id = "SOUTH", width = 10, height = 11 }, tileset)
  local image = {}
  local list = { __gen2maps = true,
    { id = "VIOLET", ox = 256, oy = -192, image = image, map = violet },
    { id = "SOUTH", ox = -64, oy = 672, map = south } }
  local state = { map = { def = root } }
  local out = VoxelNeighbors.apply(state, list, Map)
  eq(out, list, "the same list")
  eq(list[2].map, south, "the touching neighbour keeps its map")
  local m = list[1].map
  eq(m ~= violet, true, "the overlapping one is masked")
  eq(list[1].id, "VIOLET", "id kept")
  eq(list[1].ox, 256, "offset kept")
  eq(list[1].image, image, "image kept")
  eq(m.id, "VIOLET@RUINS", "masked id of its own")
  eq(next(m.def.connections), nil, "no connections")
  eq(violet.def.id, "VIOLET", "the real def untouched")
  eq(m:tileAt(0, 24), nil, "no tile over the Ruins")
  eq(m:tileAt(11, 71), nil, "no tile at the overlap's last corner")
  eq(m:tileAt(12, 24), 7, "its tiles right of the Ruins")
  eq(m:tileAt(0, 23), 7, "its tiles above the Ruins")
  VoxelNeighbors.apply(state, list, Map)
  eq(list[1].map, m, "masked once")
  list[1].map = violet
  VoxelNeighbors.apply(state, list, Map)
  eq(list[1].map, m, "the same masked map for a new list")
end

-- install wraps Gen2.neighborsOf once.
do
  local Gen2 = { neighborsOf = function(state) return state.neighbors end }
  local V = { require = function() return Gen2 end }
  package.loaded["src.world.Map"] = Map
  eq(VoxelNeighbors.install(V), true, "installed")
  eq(VoxelNeighbors.install(V), true, "installed once")
  local list = { { id = "SOUTH", ox = -64, oy = 672, map = Map.new({ id = "SOUTH", width = 10, height = 11 }, {}) } }
  eq(Gen2.neighborsOf({ map = { def = root }, neighbors = list }), list, "the wrapped call answers the list")
end

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
