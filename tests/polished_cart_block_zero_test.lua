-- Block 0 in the drawing (cart/runtime/BlockZero.lua): a map's own block 0
-- is drawn as itself, the margin around the map as the border block.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

love = require("tests.love_stub")
local BorderFill = require("src.world.gen2.BorderFill")
local World = require("src.world.gen2.World")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local BORDER, WATER, ROCK = 44, 0x14, 0x20
local function block(tile)
  local out = {}
  for i = 1, 16 do out[i] = tile end
  return out
end

-- A sea of block 0 inside a border of rock, as Cerulean Cape.
local tileset = { tilePalettes = {}, blocks = { block(WATER), [BORDER + 1] = block(ROCK) },
  anim = { frames = { { func = "AnimateWaterTile", tile = WATER } } } }
local def = { id = "CAPE", tileset = "T", borderBlock = BORDER, blocks = { 0 }, width = 1, height = 1 }
local world = setmetatable({ maps = { CAPE = def }, tilesets = { T = tileset }, animTimer = 0,
  animSheets = function() return { water = "sheet" } end }, { __index = World })
local map = { blocks = def.blocks, borderBlock = BORDER, width = 1, height = 1 }

local function marginBlock()
  local _, _, _, id = world:borderCacheKey("CAPE")
  return id
end

eq(world:bgTileAt(map, tileset, 0, 0), ROCK, "the engine alone draws the border's rock")
eq(marginBlock(), BORDER, "the engine alone: the margin is the border block")

require("cart.runtime.BlockZero").apply(BorderFill, World)

eq(BorderFill.blockFor(0, BORDER), 0, "block 0 is itself")
eq(BorderFill.blockFor(7, BORDER), 7, "any other block too")
eq(BorderFill.blockFor(nil, BORDER), BORDER, "no block: the border's")
eq(world:bgTileAt(map, tileset, 0, 0), WATER, "the sea is drawn as water")
eq(marginBlock(), BORDER, "the margin is still the border block")
eq(world:borderWaterFrame(def, tileset), nil, "a border of rock does not move")
eq(BorderFill.blockFor(0, BORDER), 0, "the margin's rule ends with it")

-- The other way round: rock drawn with block 0, a border of water.
tileset.blocks[1], tileset.blocks[BORDER + 1] = block(ROCK), block(WATER)
world._borderWater = nil
eq((world:borderWaterFrame(def, tileset) or {}).tile, WATER, "a border of water moves")

print(("polished_cart_block_zero_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
