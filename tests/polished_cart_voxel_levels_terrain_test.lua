-- The mountain floors in 3D (cart/runtime/compat/VoxelLevels.lua): the
-- heights it answers on a listed map, from a small hand-made Route 48.
package.path = "./?.lua;./?/init.lua;" .. package.path

local VoxelLevels = require("cart.runtime.compat.VoxelLevels")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- Cells: '.' rock floor, 'F' face, 'S' stairs, '~' sea, 'T' a tree on a wall.
local CELL = {
  ["."] = { 0x00, 0x3a }, F = { 0x07, 0x4a }, S = { 0x00, 0x2c }, ["~"] = { 0x29, 0x14 },
  T = { 0x07, 0x1e },
}
local rows = {
  "T....",
  "FFSFF",
  "FFSFF",
  ".....",
  "~~~~~",
}
local map = {
  id = "ROUTE_48",
  def = { id = "ROUTE_48", width = 2.5, height = 2.5, connections = {} },
  tileset = { base = "TILESET_JOHTO_OVERCAST" },
  cellCollision = function(_, x, y)
    local r = rows[y + 1]
    return r and CELL[r:sub(x + 1, x + 1)] and CELL[r:sub(x + 1, x + 1)][1]
  end,
  tileAt = function(_, tx, ty)
    local r = rows[math.floor(ty / 2) + 1]
    local ch = r and r:sub(math.floor(tx / 2) + 1, math.floor(tx / 2) + 1)
    return ch and CELL[ch] and CELL[ch][2]
  end,
}

local info = VoxelLevels.forMap(map)
eq(type(info), "table", "Route 48 is listed")
eq(VoxelLevels.forMap({ id = "ROUTE_45", def = {} }), nil, "Route 45 is not")

local k, h = VoxelLevels.heightAt(info, 2, 0)
eq(k .. h, "floor32", "the upper floor: two face cells over the shore floor")
k, h = VoxelLevels.heightAt(info, 2, 6)
eq(k .. h, "floor0", "the shore floor")
k, h = VoxelLevels.heightAt(info, 0, 8)
eq(k .. h, "water0", "the sea")
-- The face's four tile rows from the upper floor down: 32, 24, 16, 8.
for i, want in ipairs({ 32, 24, 16, 8 }) do
  k, h = VoxelLevels.heightAt(info, 2, 1 + i)
  eq(k .. h, "terrain" .. want, "face row " .. i)
end
k, h = VoxelLevels.heightAt(info, 4, 2)
eq(k .. h, "terrain32", "the stairs step down like the face")
k, h = VoxelLevels.heightAt(info, 0, 0)
eq(k .. h, "beside32", "the tree's cell: the floor beside it")
k, h = VoxelLevels.heightAt(info, -3, 0)
eq(k .. h, "beside32", "off the map: the edge cell's answer")

-- Shapes: terrain takes the level, a standing thing stands on it.
local rock = { class = "gleaming_johto_cliff", base = "wall", art = "flat", flat = true, h = 16 }
local tree = { class = "tree", base = "tree", art = "upright", flat = false, h = 32 }
local water = { class = "water", base = "water", art = "flat", flat = true, h = -2 }
eq(VoxelLevels.shape(info, rock, 2, 0).h, 32, "the rock floor at its level")
eq(rock.h, 16, "the mod's shared shape is untouched")
eq(VoxelLevels.shape(info, rock, 2, 0), VoxelLevels.shape(info, rock, 2, 0), "copies are cached")
eq(VoxelLevels.shape(info, tree, 0, 0).h, 64, "a tree stands 32 px on the 32 px floor")
eq(VoxelLevels.shape(info, water, 0, 8).h, -2, "the sea keeps its recess")
eq(VoxelLevels.shape(info, rock, 2, 3).h, 24, "a face tile")
k, h = VoxelLevels.heightAt(info, 0, 2)
eq(k .. h, "terrain32", "a face under the tree: the floor beside the tree above it")
eq(VoxelLevels.shape(info, nil, 0, 0), nil, "no shape stays no shape")
-- Playtest (2026-12-03): a rock edge by the water that the mod's mountain
-- raised (its terrain edge, 2 px, plus the mountain's rise) is a low lip
-- over the floor beside it, not a wall out of the water.
local shore = { class = "gleaming_johto_shore", base = "ledge", art = "top", h = 50 }
eq(VoxelLevels.shape(info, shore, 0, 0).h, 34, "a raised shore edge: a 2 px lip on the floor beside it")
local lowShore = { class = "gleaming_johto_shore", base = "ledge", art = "top", h = 1 }
eq(VoxelLevels.shape(info, lowShore, 0, 0).h, 33, "a lower lip keeps its own height")
eq(VoxelLevels.shape(info, shore, 2, 6).h, 50, "on a floor: the floor's rule (the floor plus its height)")

-- Things standing on a floor are lifted onto it (Structures.forMap's lists).
local function quadAt(x, z, y) return { { x, y, z }, { x + 2, y, z }, { x + 2, y + 4, z }, { x, y + 4, z } } end
local tpl = { quadAt(-2, -2, 0) }
local key = function(tx, ty) return (ty + 64) * 4096 + (tx + 64) end
local S = {
  grassQuads = { quadAt(18, 2, 1), quadAt(18, 50, 1) },
  flowerQuads = {}, objectQuads = {},
  assetStamps = { { quads = tpl, mx = 20, mz = 4, tree = true }, { quads = tpl, mx = 20, mz = 52, tree = true } },
  roundStamps = { { quads = tpl, mx = 20, mz = 4 } },
  figures = { { wx = 20, wz = 4, y = 3 } },
  skip = { [key(2, 0)] = true, [key(2, 6)] = true },
  ground = { [key(2, 0)] = 0x3a, [key(2, 6)] = 0x3a },
}
local lmap = { id = "ROUTE_48", def = map.def, tileset = { tilesPerRow = 16, imageWidth = 128, imageHeight = 64 } }
eq(VoxelLevels.lift(S, lmap), S, "lift returns the structures")
eq(S.grassQuads[1][1][2], 33, "a grass tuft on the 32 px floor")
eq(S.grassQuads[2][1][2], 1, "a tuft on the shore floor stays")
eq(S.assetStamps[1].my, 32, "a tree stands on the upper floor")
eq(S.assetStamps[1].tree, nil, "and is drawn uninstanced (instances ignore my)")
eq(S.assetStamps[2].my, nil, "a tree on the shore floor is untouched")
eq(S.assetStamps[2].tree, true, "and stays instanced")
eq(S.roundStamps[1].quads[1][1][2], 32, "a round stamp gets a raised copy")
eq(tpl[1][1][2], 0, "the shared template is untouched")
eq(S.figures[1].y, 35, "a figure on the floor")
eq(#S.objectQuads, 1, "one lid: the claimed tile on the raised floor")
eq(S.objectQuads[1][1][2], 32, "the lid at the floor's level")
VoxelLevels.lift(S, lmap)
eq(S.assetStamps[1].my, 32, "lifting twice does nothing")
local other = { grassQuads = { quadAt(18, 2, 1) } }
VoxelLevels.lift(other, { id = "ROUTE_45", def = {} })
eq(other.grassQuads[1][1][2], 1, "an unlisted map is untouched")

-- The battle's clearance is asked over the arena's own floor.
do
  local heights = { [0] = 96, [1] = 96, [2] = 0, [3] = 112 }
  local VS = { groundAt = function(_, x) return heights[x] end }
  local BS = { groundY = function(m, a) return VS.groundAt(m, a.playerCell[1], a.playerCell[2]) end }
  local seen
  local original = function(m) seen = VS.groundAt(m, 1, 0); return true end
  local arena = { playerCell = { 0, 0 }, enemyCell = { 1, 0 } }
  eq(VoxelLevels.clearance(original, VS, BS, lmap, arena), true, "an arena on one raised floor")
  eq(seen, 0, "heights asked over the arena's floor")
  original = function(m) seen = VS.groundAt(m, 3, 0); return true end
  VoxelLevels.clearance(original, VS, BS, lmap, arena)
  eq(seen, 24, "a ridge over the floor counts 8 px taller")
  original = function(m) seen = VS.groundAt(m, 1, 0); return true end
  eq(VS.groundAt(lmap, 1, 0), 96, "and put back after")
  eq(VoxelLevels.clearance(original, VS, BS, lmap, { playerCell = { 0, 0 }, enemyCell = { 2, 0 } }), false,
    "mons on two floors: no arena")
  seen = nil
  VoxelLevels.clearance(original, VS, BS, { id = "ROUTE_45", def = {} }, arena)
  eq(seen, 96, "an unlisted map: the mod's own question")
end

-- Installed: only the listed map's answers change.
local TileShape = { at = function(_, _, tile) return tile == 0x14 and water or rock end }
local Mat4 = {
  mul = function(a, b) return { a = a, b = b } end,
  translate = function(x, y, z) return { t = { x, y, z } } end,
}
local Voxel3D = {}
Voxel3D.viewProjection = function(cx, _, _, _)
  Voxel3D.eye, Voxel3D.focus = { cx, 100, 0 }, { cx, 0, 0 }
  return "vp"
end
local ground = 32
local VoxelScene = {
  groundAt = function() return ground end,
  render = function() return Voxel3D.viewProjection(0, 0, 160, 144), "canvas" end,
}
local built = 0
local Structures = { forMap = function() built = built + 1; return { grassQuads = { quadAt(18, 2, 1) } } end }
local mods = { TileShape = TileShape, Mat4 = Mat4, Voxel3D = Voxel3D, VoxelScene = VoxelScene, Structures = Structures }
local V = { require = function(name) return mods[name] end }
eq(VoxelLevels.install(V), true, "installed")
eq(TileShape.at(map, {}, 0x3a, 2, 0).h, 32, "Route 48's floor through the wrap")
eq(TileShape.at({ id = "ROUTE_45", def = {} }, {}, 0x3a, 2, 0).h, 16, "Route 45 untouched")
eq(VoxelLevels.install(V), true, "a second install does not wrap twice")
eq(TileShape.at(map, {}, 0x3a, 2, 0).h, 32, "still 32")
eq(Structures.forMap(lmap).grassQuads[1][1][2], 33, "Structures.forMap is wrapped")
eq(built, 1, "once")

-- The camera rises with the player's floor on a listed map.
local state = { map = map, player = { cellX = 1, cellY = 0 } }
local m, second = VoxelScene.render(state)
eq(second, "canvas", "render's results pass through")
eq(m.a, "vp", "the orbit's matrix")
eq(m.b.t[2], -32, "the world moved down by the floor")
eq(Voxel3D.focus[2], 32, "the focus on the floor")
eq(Voxel3D.eye[2], 132, "the eye lifted with it")
ground = 64
m = VoxelScene.render(state)
eq(m.b.t[2] < -32 and m.b.t[2] > -64, true, "a higher floor: eased toward it")
for _ = 1, 100 do m = VoxelScene.render(state) end
eq(m.b.t[2], -64, "and settles on it")
eq(VoxelScene.render({ map = { id = "ROUTE_45", def = {} }, player = state.player }), "vp", "Route 45: as it was")
eq(Voxel3D.viewProjection(0, 0, 1, 1), "vp", "outside the scene's render: untouched")
Voxel3D.camera = {}
eq(VoxelScene.render(state), "vp", "a placed camera brings its own eye")


-- A tree mass wider than three cells (the Yellow Forest's): its heart takes
-- the nearest floor too, not 0 (a pit of trees between the floors).
do
  local wide = {
    "TTTTT...",
    "TTTTTFFF",
    "TTTTTFFF",
    "TTTTT...",
  }
  VoxelLevels.reset()
  local wm = {
    id = "ROUTE_48",
    def = { id = "ROUTE_48", width = 4, height = 2, connections = {} },
    tileset = { base = "TILESET_JOHTO_OVERCAST" },
    cellCollision = function(_, x, y)
      local r = wide[y + 1]
      return r and CELL[r:sub(x + 1, x + 1)] and CELL[r:sub(x + 1, x + 1)][1]
    end,
    tileAt = function(_, tx, ty)
      local r = wide[math.floor(ty / 2) + 1]
      local ch = r and r:sub(math.floor(tx / 2) + 1, math.floor(tx / 2) + 1)
      return ch and CELL[ch] and CELL[ch][2]
    end,
  }
  local wi = VoxelLevels.forMap(wm)
  local wk, wh = VoxelLevels.heightAt(wi, 10, 0)
  eq(wk .. wh, "floor32", "wide mass: the upper floor")
  wk, wh = VoxelLevels.heightAt(wi, 0, 0)
  eq(wk .. wh, "beside32", "wide mass: five cells from any floor, the highest of the nearest")
  VoxelLevels.reset()
end

-- Cave walls (Ice Path): a wall box stands its own height over the highest
-- floor beside it; without the flag it is that floor's edge.
do
  local wall = { class = "wall", base = "wall", art = "upright", flat = false, h = 16 }
  local cave = { W = info.W, H = info.H, floor = info.floor, water = info.water, terrain = info.terrain,
    beside = info.beside, deck = info.deck, stairFoot = {}, stairRise = {}, caveWalls = true }
  eq(VoxelLevels.shape(cave, wall, 0, 0).h, 48, "a cave wall: 16 px over the 32 px floor beside it")
  eq(VoxelLevels.shape(info, wall, 0, 0).h, 32, "a mountain's wall: the floor's edge")
  -- Seafoam (rimLip): a rim stands a lip over the floor it rings, a rock
  -- out in the water keeps its own height
  local rim = { W = info.W, H = info.H, floor = info.floor, water = info.water, terrain = info.terrain,
    beside = info.beside, deck = info.deck, stairFoot = {}, stairRise = {}, caveWalls = true, rimLip = 4 }
  eq(VoxelLevels.shape(rim, wall, 0, 0).h, 36, "a rim: 4 px over the 32 px floor beside it")
  local low = setmetatable({}, { __index = function() return 0 end })
  local sea = { W = info.W, H = info.H, floor = {}, water = {}, terrain = {}, beside = low, deck = {},
    stairFoot = {}, stairRise = {}, caveWalls = true, rimLip = 4 }
  eq(VoxelLevels.shape(sea, wall, 0, 0).h, 16, "a rock with no raised floor beside it: its own 16 px")
end

-- floor0: the lowest floor of a group raised to 0.
do
  local saved = VoxelLevels.data.maps.CART_TEST_LOW
  VoxelLevels.data.maps.CART_TEST_LOW = { floor0 = true }
  local result = { areas = { { level = -32 }, { level = 0 }, { level = 16 } } }
  eq(VoxelLevels.raise(result, { { id = "CART_TEST_LOW" } }), 32, "raised by the lowest floor's depth")
  eq(result.areas[1].level .. "/" .. result.areas[3].level, "0/48", "every floor moves with it")
  local other2 = { areas = { { level = -16 } } }
  eq(VoxelLevels.raise(other2, { { id = "ROUTE_48" } }), 0, "a map without the flag keeps its levels")
  VoxelLevels.data.maps.CART_TEST_LOW = saved
end

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
