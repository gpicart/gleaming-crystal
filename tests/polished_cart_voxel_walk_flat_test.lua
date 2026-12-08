-- A wall-top tile drawn as a shadow on a walkable floor lies flat in 3D:
-- compat/VoxelWalkFlat.lua (Celadon Mansion's roof, playtest 2026-12-02).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local VoxelWalkFlat = dofile("cart/runtime/compat/VoxelWalkFlat.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local ROOF = { class = "gleaming_mansion_roof", base = "wall", h = 24 }
local WALL = { class = "wall", base = "wall", h = 16 }
local GROUND = { class = "ground", base = "ground", h = 0 }
local shapes = { classes = { ground = GROUND } }

-- A 4x3-cell map; cell 1,1 is blocked.
local function map(id)
  local m = { id = id, widthCells = 4, heightCells = 3 }
  function m:isWalkableCell(cx, cy) return not (cx == 1 and cy == 1) end
  return m
end

do
  local m = map("CELADON_MANSION_ROOF")
  eq(VoxelWalkFlat.shape(m, shapes, ROOF, 4, 2), GROUND, "the shadow on a walkable cell lies flat")
  eq(VoxelWalkFlat.shape(m, shapes, ROOF, 5, 3), GROUND, "every tile of the walkable cell")
  eq(VoxelWalkFlat.shape(m, shapes, ROOF, 2, 2), ROOF, "the same tile on a blocked cell keeps its height")
  eq(VoxelWalkFlat.shape(m, shapes, ROOF, 3, 3), ROOF, "all of the blocked cell")
  eq(VoxelWalkFlat.shape(m, shapes, WALL, 4, 2), WALL, "another class is left alone")
  eq(VoxelWalkFlat.shape(m, shapes, ROOF, -1, 0), ROOF, "past the edge is left alone")
  eq(VoxelWalkFlat.shape(m, { classes = {} }, ROOF, 4, 2), VoxelWalkFlat.FLAT, "no ground class: a flat floor")
  eq(VoxelWalkFlat.shape(m, shapes, nil, 4, 2), nil, "no shape stays none")
end

do
  local m = map("CELADON_MANSION_1F")
  eq(VoxelWalkFlat.shape(m, shapes, ROOF, 4, 2), ROOF, "another map keeps the class's height")
end

do
  local TileShape = { at = function(_, _, tile) return tile == 1 and ROOF or GROUND end }
  local V = { require = function() return TileShape end }
  eq(VoxelWalkFlat.install(V), true, "installed")
  eq(VoxelWalkFlat.install(V), true, "installed once")
  local m = map("CELADON_MANSION_ROOF")
  eq(TileShape.at(m, shapes, 1, 4, 2), GROUND, "through the wrap: flat where walkable")
  eq(TileShape.at(m, shapes, 1, 2, 2), ROOF, "through the wrap: raised where blocked")
end

-- Playtest (2026-12-08): Elm's lab's starter table, its front row drawn
-- over the walkable cell in front of it; the model there held the player
-- up a step (Structures.authoredSupportAt).
do
  local m = map("ELMS_LAB")
  eq(VoxelWalkFlat.support(m, 7, 4, 2), nil, "a model on a walkable cell holds nobody up")
  eq(VoxelWalkFlat.support(m, 7, 2, 2), 7, "on a blocked cell it does")
  eq(VoxelWalkFlat.support(m, nil, 4, 2), nil, "no model stays none")
  eq(VoxelWalkFlat.support(map("BATTLE_TOWER_1F"), 8, 4, 2), 8, "another map keeps its supports (cushions)")
  local TileShape = { at = function() return GROUND end }
  local Structures = { authoredSupportAt = function() return 7 end }
  local V = { require = function(name) return name == "Structures" and Structures or TileShape end }
  eq(VoxelWalkFlat.install(V), true, "installed with the structures")
  eq(Structures.authoredSupportAt(m, 4, 2), nil, "through the wrap: the floor where walkable")
  eq(Structures.authoredSupportAt(m, 2, 2), 7, "through the wrap: the model where blocked")
end

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
