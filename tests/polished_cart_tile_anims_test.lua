-- Polished's tile animations on the converted tilesets
-- (docs/dev/tile-anims-plan.md): cart/runtime/TileAnims.lua and the
-- extractor's program decode.  ROM-free: programs in the shape of Polished
-- 3.3.0's (data/tileset_anims.asm), written out by hand.
--   luajit tests/polished_cart_tile_anims_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart tile anims")
local check, eq = S.check, S.eq

local TileAnims = dofile("cart/runtime/TileAnims.lua")

-- A row as the extractor leaves it: the function, the first tile it writes
-- and one strip for each tile, `count` frames long.
local function copies(func, tile, tiles, count, strip)
  local writes = {}
  for i = 0, tiles - 1 do
    writes[i + 1] = { dest = tile + i, strip = strip .. i .. ".png", count = count }
  end
  return { func = func, tile = tile, arg = 0, writes = writes }
end
local function step(func, tile) return { func = func, tile = tile, arg = 0 } end
local function program(...)
  local rows = { ... }
  rows[#rows + 1] = step("DoneTileAnimation")
  return { rows = rows }
end
local function sequence(frames, tile) return table.concat(frames[tile].sequence, ",") end

-- ------- the timer's routines: a program of the outdoor kind

local johto = program(copies("AnimateWaterTile", 0x14, 1, 4, "water"), copies("AnimateRainTiles", 0x1c, 2, 8, "rain"),
  copies("AnimateFlowerTile", 0x03, 1, 2, "flower"), copies("AnimateWhirlpoolTiles", 0x31, 4, 4, "whirl"),
  copies("AnimateWaterfallTiles", 0x35, 2, 4, "fall"), {}, step("StandingTileFrame8"))
eq(TileAnims.period(johto), 8, "a pass is the program's rows, a frame each")
local frames = TileAnims.frames(johto)
eq(sequence(frames, 0x14), "1,1,2,2,3,3,4,4", "water: a frame every two passes")
eq(sequence(frames, 0x1c), "1,2,3,4,5,6,7,8", "rain: a frame a pass")
eq(sequence(frames, 0x1d), "1,2,3,4,5,6,7,8", "on both its tiles")
eq(frames[0x1d].strip, "rain1.png", "each with a strip of its own")
eq(sequence(frames, 0x03), "1,1,2,2,1,1,2,2", "flower: two frames, every two passes")
eq(sequence(frames, 0x34), "1,1,2,2,3,3,4,4", "whirlpool: four frames")
eq(sequence(frames, 0x35), "1,2,3,4,1,2,3,4", "waterfall: copied, a frame a pass")
eq(frames[0x37], nil, "and only the tiles a row writes")

-- The two halves of the lava share their frames, two apart.
frames = TileAnims.frames(program(copies("AnimateLavaBubbleTile2", 0x3c, 1, 4, "lava"),
  copies("AnimateLavaBubbleTile1", 0x3d, 1, 4, "lava"), step("StandingTileFrame8")))
eq(sequence(frames, 0x3c), "1,1,2,2,3,3,4,4", "lava")
eq(sequence(frames, 0x3d), "3,3,4,4,1,1,2,2", "AnimateLavaBubbleTile1: two frames ahead")

-- A timer that moves twice a pass runs twice as fast.
frames = TileAnims.frames(program(copies("AnimateWaterTile", 0x14, 1, 4, "water"),
  step("StandingTileFrame8"), step("StandingTileFrame8")))
eq(sequence(frames, 0x14), "1,2,3,4,1,2,3,4", "two ticks a pass")

-- Sprout Tower: eight frames of four passes each, so the engine's clock
-- ticks once every four.
local tower = program(copies("AnimateTowerPillarTiles1", 0x2d, 4, 5, "pillar"), step("StandingTileFrame"))
eq(TileAnims.period(tower), 3 * 4, "tower: a tick stands for four passes")
eq(sequence(TileAnims.frames(tower), 0x2d), "1,2,3,4,5,4,3,2", "tower: the pillar sways and comes back")
eq(TileAnims.FRAME.AnimateFountainTile(6), 5, "fountain: its fifth frame at 6")

-- ------- the VBlank's routines: they move within a pass

local plant = program({}, copies("AnimateTurbineTiles", 0x40, 4, 2, "turbine"), {},
  {}, copies("AnimateTurbineTiles", 0x40, 4, 2, "turbine"), {}, {})
frames = TileAnims.frames(plant)
eq(frames[0x40].fast, true, "the turbines read the VBlank counter")
eq(sequence(frames, 0x40), "1,2,2,2,1,1,1,1", "so their eight rows are one pass")

-- ------- no program

eq(TileAnims.convert(nil, {}), nil, "a tileset without a program")
eq(TileAnims.convert(program({}), nil), nil, "a program that moves nothing")
eq(TileAnims.layers(program({}), { 0x00 }), nil, "has no layers")

-- ------- the converted ids

-- Tile $35 drawn as two converted ids (two palettes), tile $14 as one.
local ids = TileAnims.idsOf({ 0x00, 0x35, 0x14, 0x135, 0x35 }, 0x35)
eq(#ids, 2, "both converted ids of $35, not bank 1's $35")
eq(ids[1], 1, "first id of $35")
eq(ids[2], 4, "second id of $35")

-- The layers: one per converted id, keyed by pixels, flips apart.
local attrs = { {}, {}, { xFlip = true }, {}, {} }
local layers = TileAnims.layers(johto, { 0x00, 0x14, 0x14, 0x135, 0x03 }, attrs)
eq(#layers, 3, "two ids of the water, one of the flower")
check(layers[1].key ~= layers[2].key, "a flipped id gets its own strip")
local p1 = TileAnims.sheetPath("assets/generated/cart/tilesets/", layers[1].key)
check(p1:match("^assets/generated/cart/tilesets/anim/%x+%.png$") ~= nil, "the strip's path: " .. p1)
eq(p1, TileAnims.sheetPath("assets/generated/cart/tilesets/", layers[1].key), "the same key, the same path")
local anim = TileAnims.convert(johto, layers)
eq(anim and anim.period, 8, "the engine's clock runs for the cart's layers")
eq(anim and #anim.frames, 0, "with no rows of the engine's own")

-- The strip: row p is pass p's frame, flipped.
local function img(w)
  local px = {}
  return { getPixel = function(_, x, y) local v = px[y * w + x] or { 0, 0, 0, 1 }; return v[1], v[2], v[3], v[4] end,
    setPixel = function(_, x, y, r1, g, b, al) px[y * w + x] = { r1, g, b, al } end }
end
local src = img(8, 32)
for f = 0, 3 do src:setPixel(0, f * 8, f / 4, 0, 0, 1) end -- a marker at (0,0) of each frame
local strip = TileAnims.buildStrip({ sequence = { 1, 1, 2, 2, 3, 3, 4, 4 } }, { xFlip = true }, src, img)
eq(strip:getPixel(7, 5 * 8), 0.5, "pass 6 shows frame 3, x-flipped")
eq(strip:getPixel(0, 5 * 8), 0, "the unflipped corner is empty")

-- The 2D layers: the engine's own kept, the cart's added.
local TileAnimLayers = dofile("cart/runtime/compat/TileAnimLayers.lua")
local base = { [7] = { kind = "scroll" } }
local merged = TileAnimLayers.layers(base, { cartAnim = { { tile = 2, sheet = "s.png" } } })
eq(merged[7], base[7], "the engine's scroll stays")
eq(merged[2] and merged[2].sheet, "s.png", "the cart's strip")
eq(merged[2] and merged[2].frames, 8, "eight rows")
eq(TileAnimLayers.layers(base, {}), base, "a tileset without cart layers is untouched")

-- ------- steady scrolls, gates, the border

-- Indigo Plateau's currents: four tiles in a row, one each way, two pixels a
-- pass.
local kanto = program(step("ScrollFourTilesUpDownLeftRight", 0x10), {},
  step("ScrollFourTilesUpDownLeftRight", 0x10), step("StandingTileFrame8"))
local steady = TileAnims.steady(kanto)
eq(steady[0x10] and steady[0x10].dy, -2, "$10 up 2 px a pass")
eq(steady[0x11] and steady[0x11].dy, 2, "$11 down")
eq(steady[0x12] and steady[0x12].dx, -2, "$12 left")
eq(steady[0x13] and steady[0x13].dx, 2, "$13 right")
local kLayers = TileAnims.layers(kanto, { 0x10, 0x13 }, { {}, {} }, "kanto.png")
eq(kLayers and #kLayers, 2, "a layer per current id")
check(kLayers[1].key:find("kanto.png#0", 1, true) ~= nil, "a current's strip is its record's own tile")

-- The strip of a steady scroll: row p is the tile moved p - 1 passes.
local own = img(16, 8)
own:setPixel(8, 0, 1, 1, 1, 1) -- the id at x 8: a marker at its (0,0)
local cur = TileAnims.buildStrip({ shift = { dx = 2, dy = 0 }, sequence = { 1, 2, 3, 4, 5, 6, 7, 8 } }, {}, nil, img,
  { image = own, x = 8, y = 0 })
eq(cur:getPixel(0, 0), 1, "row 1: where it is")
eq(cur:getPixel(2, 8), 1, "row 2: two pixels right")
eq(cur:getPixel(6, 3 * 8), 1, "row 4: six")
eq(cur:getPixel(0, 4 * 8), 1, "row 5: round the tile")

-- The gated ones: a ninth row while the gate is shut.
frames = TileAnims.frames(program(copies("AnimateForestTreeTiles", 0x50, 4, 2, "tree"), step("StandingTileFrame8")))
eq(sequence(frames, 0x50), "1,2,1,2,1,2,1,2", "the trees: a frame a pass")
eq(frames[0x50].gate, "restless", "behind the restless forest")
eq(TileAnims.rows(frames[0x50]), 9, "eight rows and the idle one")
local tree = img(8, 16)
tree:setPixel(3, 8, 0.25, 0, 0, 1) -- frame 2's marker
local still = img(16, 8)
still:setPixel(11, 0, 0.75, 0, 0, 1) -- the record's own tile at x 8
local tStrip = TileAnims.buildStrip(frames[0x50], {}, tree, img, { image = still, x = 8, y = 0 })
eq(tStrip:getPixel(3, 8), 0.25, "row 2: frame 2")
eq(tStrip:getPixel(3, 8 * 8), 0.75, "row 9: the tileset's own tile")
frames = TileAnims.frames(program(copies("AnimateSpinnerTile", 0x50, 1, 2, "spin"), step("StandingTileFrame8")))
eq(sequence(frames, 0x50), "1,1,2,2,1,1,2,2", "the spinner: every two passes")
eq(frames[0x50].idle, 1, "its first frame while still")

local gated = { tile = 4, sheet = "t.png", frames = 9, gate = "restless" }
local merged2 = TileAnimLayers.layers({}, { cartAnim = { gated } })
eq(merged2[4].frames, 9, "a gated layer's nine rows")
local calm = { engineFlag = function() return false end, engineFlagId = function() return 1 end }
local restless = { engineFlag = function() return true end, engineFlagId = function() return 1 end }
eq(TileAnimLayers.row(calm, merged2[4], 3), 9, "a calm forest: the idle row")
eq(TileAnimLayers.row(restless, merged2[4], 3), 3, "a restless one: the engine's row")
eq(TileAnimLayers.row({ cartSpinning = { "up" } }, { kind = TileAnimLayers.KIND, gate = "spinning", frames = 9 }, 5), 5,
  "spinning")
eq(TileAnimLayers.row({}, { kind = TileAnimLayers.KIND, gate = "spinning", frames = 9 }, 5), 9, "still")
local lamp = { kind = TileAnimLayers.KIND, gate = "night", frames = 9 }
eq(TileAnimLayers.row({ daytime = "DAY" }, lamp, 5), 9, "the park's lamps: off by day")
eq(TileAnimLayers.row({ daytime = "EVE" }, lamp, 5), 5, "lit from the evening")
local turning = { animClock = 6, map = { def = { tileset = "T" } }, tilesets = { T = { anim = { period = 12 } } } }
eq(TileAnimLayers.row(turning, { kind = TileAnimLayers.KIND, fast = true, frames = 8 }, 1), 5,
  "a fast layer: the row of the frame the pass is at")
eq(TileAnimLayers.row(calm, { kind = "water" }, 2), 2, "the engine's own layers are left alone")

-- The border: the cart layers its block draws.
local BF = { fillBlock = function() return 7 end, blockFor = function(_, fill) return fill end }
local bts = { blocks = { [8] = { 1, 1, 2, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 } },
  cartAnim = { { tile = 2, sheet = "w.png" }, { tile = 9, sheet = "x.png" } } }
local bl = TileAnimLayers.borderLayers({}, bts, BF)
eq(bl and #bl, 1, "the one layer the border block draws")
eq(bl and bl[1].tile, 2, "its tile")
eq(TileAnimLayers.borderLayers({}, { blocks = bts.blocks }, BF), nil, "no cart layers")
eq(TileAnimLayers.borderLayers({}, bts, { fillBlock = function() return false end }), nil, "a black void")

-- The border's bake token: an open gate gets bakes of its own.
local trees = { { tile = 4, gate = "restless", frames = 9 }, { tile = 5 } }
eq(TileAnimLayers.borderToken(calm, trees, 3), 3, "a calm forest's border: the strip row")
eq(TileAnimLayers.borderToken(restless, trees, 3), 11, "a restless one: past the eight")
eq(TileAnimLayers.borderToken(restless, { { tile = 5 } }, 3), 3, "no gated layer")

-- ------- the extractor's decode, on a planted bank

love = require("tests.love_stub")
local World = require("src.polished.World")
local BANK, PROGRAM, WATER = 0x3f, 0x4018, 0x4500
local ROWS = { { 0x9140, 0x4100 }, { 0x8901, 0x4200 }, { 0, 0x000f }, { 0, 0x4000 } }
local fake = setmetatable({
  symbols = { DoneTileAnimation = { BANK, 0x4000 }, AnimateWaterTile = { BANK, 0x4100 },
    AnimateDoubleStarTile = { BANK, 0x4200 }, ["AnimateWaterTile.WaterTileFrames"] = { BANK, WATER } },
  rom = {
    word = function(_, _, at)
      local row = ROWS[math.floor((at - PROGRAM) / 4) + 1]
      return row and row[(at - PROGRAM) % 4 == 0 and 1 or 2] or 0
    end,
    bytes = function(_, _, at, n)
      local out = {}
      for i = 1, n do out[i] = at - WATER end
      return out
    end,
  },
}, { __index = World })
local saved = {}
function fake.write2bpp(_, bytes, w, h, path) saved[path] = { bytes = bytes, w = w, h = h } end
local sheet = {}
for i = 1, 512 * 16 do sheet[i] = math.floor((i - 1) / 16) % 256 end
local decoded = fake:readTilesetAnim(PROGRAM, { strips = {}, sheet = sheet, tileset = "test" })
eq(decoded and #decoded.rows, 4, "decoded up to DoneTileAnimation")
local first, second = decoded.rows[1], decoded.rows[2]
eq(first.func, "AnimateWaterTile", "row 1's function by address")
eq(first.tile, 0x14, "a vTiles2 address is a tile of bank 0")
eq(#first.writes, 1, "it writes one tile")
eq(first.writes[1].count, 4, "of four frames")
local water = saved["tilesets/anim/polished_3f_4500_0.png"]
eq(water and water.h, 32, "from the ROM, a strip four frames tall")
eq(water and water.bytes[17], 16, "one frame after another")
eq(second.tile, 0x190, "a vTiles1 address with the low bit is one of bank 1's ids past $80")
eq(second.writes[1].strip, "assets/generated/tilesets/anim/test_14d_0.png", "frames kept in the tileset itself")
eq(saved["tilesets/anim/test_14d_0.png"].bytes[17], 0x4e, "are its own still tiles")
eq(decoded.rows[3].func, nil, "an address outside the list has no name")
eq(fake:readTilesetAnim(0), nil, "no program at a zero pointer")

S.finish()
