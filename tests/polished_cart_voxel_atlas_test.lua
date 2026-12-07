-- The 3D atlas with the tiles' flips (cart/runtime/compat/VoxelAtlas.lua):
-- each cart tile is baked as the 2D map draws it, so a carpet's flipped
-- corners and edges come out right in 3D.
--   luajit tests/polished_cart_voxel_atlas_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local VoxelAtlas = dofile("cart/runtime/compat/VoxelAtlas.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local function at(a, x, y) local sx, sy = VoxelAtlas.sourcePixel(a, x, y) return sx .. "," .. sy end
eq(at(nil, 1, 2), "1,2", "a tile without attributes")
eq(at({ xFlip = true }, 1, 2), "6,2", "X flip mirrors the column")
eq(at({ yFlip = true }, 1, 2), "1,5", "Y flip mirrors the row")
eq(at({ xFlip = true, yFlip = true }, 0, 0), "7,7", "both")

-- bake, with stand-ins for LOVE's ImageData and the engine's colour path:
-- a 16x8 sheet, tile 0 plain and tile 1 the same pixels drawn X+Y-flipped
local function imageData(w, h)
  local px = {}
  return {
    getDimensions = function() return w, h end,
    getPixel = function(_, x, y) local p = px[y * w + x] or { 0, 0, 0, 1 } return p[1], p[2], p[3], p[4] end,
    setPixel = function(_, x, y, r, g, b, a) px[y * w + x] = { r, g, b, a } end,
  }
end
local sheet = imageData(16, 8)
for y = 0, 7 do
  for x = 0, 15 do sheet:setPixel(x, y, (x % 8) / 8, y / 8, 0, 1) end
end
love = {
  image = { newImageData = imageData },
  graphics = { newImage = function(data) return { data = data, setFilter = function() end } end },
}
local deps = {
  Assets = { imageData = function() return sheet end },
  GbcPalette = { mode = "gbc", resolve = function(set) return set end },
  TileRenderer = { recolorSample = function(r, g, b, a) return r, g, b, a end },
}
local tileset = { image = "sheet.png", tilesPerRow = 2, sources = { 5, 5 }, tilePalettes = { 1, 1 },
  tileAttrs = { {}, { xFlip = true, yFlip = true } } }
local bgSet = {}
for i = 1, 8 do bgSet[i] = { { 255, 255, 255 }, { 170, 170, 170 }, { 85, 85, 85 }, { 0, 0, 0 } } end
local image, data = VoxelAtlas.bake({ tileset = tileset }, bgSet, deps)
eq(image ~= nil, true, "bakes")
local r, g = data:getPixel(1, 2)
eq(r .. "," .. g, (1 / 8) .. "," .. (2 / 8), "the plain tile keeps its pixels")
r, g = data:getPixel(8 + 1, 2)
eq(r .. "," .. g, (6 / 8) .. "," .. (5 / 8), "the flipped tile's slot holds its pixels flipped")
local again = VoxelAtlas.bake({ tileset = tileset }, bgSet, deps)
eq(again, image, "one bake per sheet and palettes")
eq(VoxelAtlas.bake({ tileset = { image = "x.png", tilePalettes = {} } }, bgSet, deps), nil,
  "a tileset that is not the cart's is left to the mod")

-- install: the cart's tilesets get the baked atlas, the others the mod's
local calls = 0
local TerrainAtlas = {
  forGoldMap = function() calls = calls + 1 return "mod" end,
  animate = function(_, _, base) return base end,
}
package.loaded["src.render.GbcPalette"] = deps.GbcPalette
package.loaded["src.render.TileRenderer"] = deps.TileRenderer
package.loaded["src.render.Assets"] = deps.Assets
local V = { require = function(name) assert(name == "TerrainAtlas") return TerrainAtlas end }
eq(VoxelAtlas.install(V), true, "installs")
eq(TerrainAtlas.forGoldMap({ tileset = tileset }, bgSet), image, "a cart map samples the flipped atlas")
eq(TerrainAtlas.forGoldMap({ tileset = { image = "crystal.png" } }, bgSet), "mod", "a Crystal map the mod's")
eq(calls, 1, "the mod is asked only for the other")

-- The tile clock: the running world's, through the mod's FlowerAnimation.
local world = { animTimer = 5 }
local Flower = { timer = function() return world.animTimer end }
eq(VoxelAtlas.timer({ require = function(name) return name == "FlowerAnimation" and Flower or nil end }), 5,
  "the timer is the bound world's")
eq(VoxelAtlas.timer({ require = function() error("no such module") end }), 0, "no FlowerAnimation: step 0")

print(("polished_cart_voxel_atlas_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
