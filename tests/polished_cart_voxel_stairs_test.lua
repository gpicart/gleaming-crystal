-- Stairs and furniture in 3D: compat/VoxelStairs.lua answers floor level on
-- a stair class (Gmarc's ground height lifted the player by the class's
-- height), and compat/VoxelProps.lua's cabinet stands a Mart shelf up.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local VoxelStairs = dofile("cart/runtime/compat/VoxelStairs.lua")
local VoxelProps = dofile("cart/runtime/compat/VoxelProps.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- isStair: by art, or by the base class's name
eq(VoxelStairs.isStair({ art = "stair", h = 16 }), true, "art stair")
eq(VoxelStairs.isStair({ class = "stair_down_e", h = 16 }), true, "class stair_down_e")
eq(VoxelStairs.isStair({ class = "gleaming_x" }, function() return "stair_n" end), true, "base class stair_n")
eq(VoxelStairs.isStair({ class = "counter", art = "top", h = 12 }), false, "a counter is not")
eq(VoxelStairs.isStair(nil), false, "no shape")

-- install: a stair cell answers 0, anything else what the mod answers
local shapesAt = { [0] = { art = "stair", h = 16 }, [1] = { class = "counter", h = 12 } }
local Gen2 = { groundHeightAt = function(_, _, cx) return shapesAt[cx] and shapesAt[cx].h or 0 end }
local TileShape = { at = function(_, _, tile) return shapesAt[tile] end, baseClass = function(s) return s.class end }
local V = { require = function(name) return name == "Gen2" and Gen2 or TileShape end }
eq(VoxelStairs.install(V), true, "installed")
eq(VoxelStairs.install(V), true, "installed once")
local map = { tileAt = function(_, tx) return tx / 2 end }
eq(Gen2.groundHeightAt(map, {}, 0, 0), 0, "a stair: floor level")
eq(Gen2.groundHeightAt(map, {}, 1, 0), 12, "a counter keeps its height")
eq(Gen2.groundHeightAt(map, {}, 2, 0), 0, "floor stays floor")

-- a cave's flight (Mt. Mortar): the ends' heights differ, so halfway
eq(VoxelStairs.axis("stair_n"), "ns", "stair_n runs north-south")
eq(VoxelStairs.axis("stair_down_w"), "ew", "stair_down_w runs east-west")
eq(VoxelStairs.axis("counter"), nil, "a counter has no axis")
eq(VoxelStairs.between(16, 0), 8, "halfway between 16 and 0")
eq(VoxelStairs.between(0, 0), 0, "same ends: floor level")
eq(VoxelStairs.between(nil, 16), 0, "an end that is not floor: floor level")
do
  local cave = { [5] = { class = "stair_n", h = 16 } }
  local heights = { [4] = 24, [5] = 16, [6] = 0 }
  local coll = { [4] = 0x00, [5] = 0x00, [6] = 0x00 }
  local G = { groundHeightAt = function(_, _, _, cy) return heights[cy] or 0 end }
  local T = { at = function(_, _, tile) return cave[tile] end, baseClass = function(s) return s.class end }
  VoxelStairs.install({ require = function(name) return name == "Gen2" and G or T end })
  local m = { tileAt = function(_, _, ty) return ty / 2 end, cellCollision = function(_, _, cy) return coll[cy] end }
  eq(G.groundHeightAt(m, {}, 0, 5), 12, "the cave stair: halfway up")
  eq(G.groundHeightAt(m, {}, 0, 4), 24, "the upper floor keeps its height")
  coll[4] = 0x07
  eq(G.groundHeightAt(m, {}, 0, 5), 0, "a wall at the top: floor level")
end

-- the cabinet: a 2x4 tile shelf, top row on top, front 1:1
local m = VoxelProps.model({ id = "shelf", kind = "cabinet", depth = 20,
  tiles = { { 1, VoxelProps.MIRRORED + 1 }, { 2, 3 }, { 2, 3 }, { 4, 5 } } }, function(t) return t end)
eq(m and m.id, "gleaming_prop_shelf", "the model")
local maxY, minZ, maxZ, frontTop = 0, 99, 0, nil
for _, c in ipairs(m and m.voxelEdits or {}) do
  maxY = math.max(maxY, c.y); minZ = math.min(minZ, c.z); maxZ = math.max(maxZ, c.z)
  if c.z == 31 and c.y == 0 and c.x == 0 then frontTop = c.i end
end
eq(maxY, 23, "as tall as its three front rows")
eq(minZ, 12, "20 voxels deep")
eq(maxZ, 31, "at the front of its cells")
eq(frontTop, 31 * 16, "the front's bottom row is the drawing's last")
eq(m and m.tiles[1][2], 1, "the X-flipped top tile")

-- The house's stairwells: dressed in the stairs up while the mod builds
-- them, on the cart's house maps only, then relit.
do
  local sources = { [1] = 0x01, [2] = 0x2e, [3] = 0x2f, [4] = 0x3e, [5] = 0x3f,
    [6] = 0x2c, [7] = 0x2d, [8] = 0x3c, [9] = 0x3d, [10] = 0x2e }
  local attrs = { [10] = { xFlip = true } }
  local record = { id = "GLEAMING_JOHTO_HOUSE", sources = sources, tileAttrs = attrs,
    tilesPerRow = 16, imageWidth = 128, imageHeight = 16 }
  local room = { id = "CART_HOUSE_1F", tileset = record }
  local well = VoxelStairs.wellOf(room)
  eq(well and well.swaps[1], 5, "$2e reads as $2c")
  eq(well and well.swaps[4], 8, "$3f reads as $3d")
  eq(well and well.swaps[0], nil, "the floor stays")
  eq(well and well.swaps[9], nil, "a flipped copy is not taken")
  eq(well and well.light[1], 5, "the light pixel is on the stairs up")
  eq(VoxelStairs.wellOf({ id = "PLAYERS_HOUSE_2F", tileset = record }), nil, "Polished's bedroom: none")
  eq(VoxelStairs.wellOf({ id = "CART_HOUSE_1F", tileset = { id = "GLEAMING_LAB", sources = sources } }), nil,
    "another tileset: none")
  eq(VoxelStairs.wellOf({ id = "CART_HOUSE_1F", tileset = { id = "GLEAMING_JOHTO_HOUSE", sources = { 0x2e } } }),
    nil, "no stairs up: none")
  local uv = VoxelStairs.pixelUV(record, 5, 3, 1)
  eq(uv[1], (5 * 8 + 3.5) / 128, "the light pixel's u")
  eq(uv[2], 1.5 / 16, "the light pixel's v")

  eq(VoxelStairs.wellShade(0.8, 4), 0.8, "above the floor: as given")
  eq(VoxelStairs.wellShade(1, -16), 0.55, "16 px deep: 55%")
  eq(VoxelStairs.wellShade(1, -40), 0.55, "deeper: still 55%")

  local function key(tx, ty) return (ty + 64) * 4096 + (tx + 64) end
  local seen = {}
  local function quad(y, shade) return { { 0, y, 0 }, { 1, y, 0 }, { 1, 0, 0 }, { 0, 0, 0 }, shade = shade,
    uv = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } } } end
  local Structures = { buildStairs = function(S)
    seen[1], seen[2] = S.tileAt[key(2, 0)], S.tileAt[key(0, 0)]
    S.objectQuads[#S.objectQuads + 1] = quad(-8, 0.15)
    S.objectQuads[#S.objectQuads + 1] = quad(-8, 0.8)
    S.objectQuads[#S.objectQuads + 1] = quad(4, 0.9)
    return "built"
  end }
  local V2 = { require = function(name) return name == "Structures" and Structures or nil end }
  eq(VoxelStairs.installWells(V2), true, "wells installed")
  local old = quad(-8, 0.15)
  local S = { tileAt = { [key(2, 0)] = 1, [key(0, 0)] = 0 }, objectQuads = { old } }
  eq(Structures.buildStairs(S, room, 0, 3, 0, 1), "built", "the mod's answer kept")
  eq(seen[1], 5, "the stairs down drawn as the stairs up")
  eq(seen[2], 0, "the floor drawn as itself")
  eq(S.tileAt[key(2, 0)], 1, "the tile given back")
  eq(old.shade, 0.15, "an earlier quad untouched")
  local q1, q2, q3 = S.objectQuads[2], S.objectQuads[3], S.objectQuads[4]
  eq(type(q1.shade), "table", "the far end: per corner")
  eq(q1.shade[3], 0.62, "the far end relit at the floor")
  eq(q1.uv[1][1], uv[1], "the far end wears the light pixel")
  eq(q2.uv[2][1], 1, "a tread keeps its drawing")
  eq(q2.shade[1] < 0.8 and q2.shade[1] > 0.8 * 0.55, true, "a tread darker with depth")
  eq(q3.shade, 0.9, "a quad above the floor untouched")
  local S2 = { tileAt = { [key(2, 0)] = 1 }, objectQuads = {} }
  Structures.buildStairs(S2, { id = "PLAYERS_HOUSE_2F", tileset = record }, 0, 3, 0, 1)
  eq(seen[1], 1, "Polished's bedroom keeps his drawing")
  eq(S2.objectQuads[1].shade, 0.15, "and his shades")
end

-- The house's back door: its panel set back in a flush frame, a knob out.
do
  local _, cells = VoxelProps.door(4, 2, { inset = 3, frame = 2, knob = { 11, 8, 2, 2 }, knobTexel = { 0, 4 } },
    function(sx, sy) return sy * 32 + sx end)
  local at = {}
  for _, c in ipairs(cells) do at[c.x .. "," .. c.y .. "," .. c.z] = c.i end
  -- (pixel (sx, sy) stands at x = sx, y = 15 - sy; the front is z = 15)
  eq(at["4,10,15"], 5 * 32 + 4, "the plain wall's front wears its drawing")
  eq(at["16,10,15"], 5 * 32 + 16, "the frame is flush with the wall")
  eq(at["22,10,15"], nil, "the panel is not at the front")
  eq(at["22,10,12"], 5 * 32 + 22, "the panel stands 3 voxels back")
  eq(at["27,6,13"], 4 * 32 + 16, "the knob stands out of the panel")
  eq(at["22,10,13"], nil, "nothing else in front of the panel")
end

-- (2026-11-30) The house's back door by its own tiles, the plain wall of
-- its block on its right: a picture hung on its left no longer unmakes it.
do
  local _, cells = VoxelProps.door(4, 2, { wallRight = true, inset = 3, frame = 2, knob = { 11, 8, 2, 2 },
    knobTexel = { 0, 4 } }, function(sx, sy) return sy * 32 + sx end)
  local at = {}
  for _, c in ipairs(cells) do at[c.x .. "," .. c.y .. "," .. c.z] = c.i end
  eq(at["0,10,15"], 5 * 32 + 0, "the frame is flush on the left")
  eq(at["6,10,15"], nil, "the panel is not at the front")
  eq(at["6,10,12"], 5 * 32 + 6, "the panel stands 3 voxels back")
  eq(at["6,10,5"], 5 * 32 + 22, "behind the panel, the plain wall on its right")
  eq(at["11,6,13"], 4 * 32 + 0, "the knob stands out of the panel")
  eq(at["20,10,15"], 5 * 32 + 20, "the plain wall's front wears its drawing")
  eq(at["5,15,5"], 0 * 32 + 21, "the frame's top wears the plain wall")
end
local Props = dofile("cart/runtime/voxel/props.lua")
for _, p in ipairs(Props.TILESET_JOHTO_HOUSE) do
  if p.id == "house_back_door" then
    eq(p.tiles[1][1], "door:1:1", "the back door is known by its own named tiles")
    eq(p.wallRight, true, "with the wall of its own block")
  end
end

-- The League gate's doors (2026-11-30): two leaves in one drawing, each in
-- its own frame, in a wall standing 32 px over a 16 px drawing.
do
  local _, cells = VoxelProps.door(6, 2, { wallCols = 2, inset = 2, frame = 1, height = 32,
    panels = { { 0, 16 }, { 16, 32 } }, topTexel = { 0, 2 },
    knobs = { { 1, 10, 2, 1, texel = { 1, 10 } }, { 17, 10, 2, 1, texel = { 17, 10 } } } },
    function(sx, sy) return sy * 48 + sx end)
  local at = {}
  for _, c in ipairs(cells) do at[c.x .. "," .. c.y .. "," .. c.z] = c.i end
  eq(at["24,10,15"], nil, "the first leaf is set back")
  eq(at["24,10,13"], 5 * 48 + 24, "the first leaf stands 2 voxels back")
  eq(at["32,10,15"], 5 * 48 + 32, "the frame between the leaves is flush")
  eq(at["40,10,13"], 5 * 48 + 40, "the second leaf stands back too")
  eq(at["33,5,14"], 10 * 48 + 33, "the second leaf's knob stands out")
  -- above the drawing: the plain wall's bottom row, band by band
  eq(at["24,16,15"], 15 * 48 + 8, "over the door, the plain wall (bottom row)")
  eq(at["24,23,15"], 8 * 48 + 8, "a band is the plain wall's whole bottom tile")
  eq(at["24,31,5"], 2 * 48 + 0, "the top wears the top texel")
  eq(at["24,32,5"], nil, "32 voxels tall")
end

print(("polished_cart_voxel_stairs_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
