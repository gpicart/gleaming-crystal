-- Polished's tile animations on the converted tilesets
-- (docs/dev/tile-anims-plan.md): cart/runtime/TileAnims.lua and the
-- extractor's program decode.  ROM-free: the programs are Polished 3.2.3's
-- (engine/tilesets/tileset_anims.asm) written out by hand.
--   luajit tests/polished_cart_tile_anims_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart tile anims")
local check, eq = S.check, S.eq

local TileAnims = dofile("cart/runtime/TileAnims.lua")

local BUF = 0xce1d -- wTileAnimBuffer: not a vTiles2 tile
local function r(func, tile) return { func = func, tile = tile, arg = tile and (0x9000 + tile * 16) or BUF } end
local function nothing() return { func = "DoNothing", arg = 0 } end

-- ------- TilesetJohto1Anim

local johto = { rows = {
  r("AnimateWaterTile", 0x14), r("AnimateRainPuddleTile", 0x1c), r("AnimateRainWaterTile", 0x1d), nothing(),
  { func = "AnimateFlowerTile", arg = 0 },
  { func = "AnimateWhirlpoolTile", arg = 0x4ea8 }, { func = "AnimateWhirlpoolTile", arg = 0x4eac },
  { func = "AnimateWhirlpoolTile", arg = 0x4eb0 }, { func = "AnimateWhirlpoolTile", arg = 0x4eb4 },
  r("AnimateRainPuddleTile", 0x1c), r("AnimateRainWaterTile", 0x1d), { func = "StandingTileFrame8", arg = 0 },
  r("WriteTileToBuffer", 0x35), nothing(), { func = "ScrollTileDown", arg = BUF }, nothing(),
  { func = "ScrollTileDown", arg = BUF }, nothing(), { func = "ScrollTileDown", arg = BUF }, nothing(),
  r("ReadTileFromBuffer", 0x35), { func = "DoneTileAnimation", arg = 0 },
} }

eq(TileAnims.period(johto), 22, "Johto: a pass is the program's 22 rows")
local s = TileAnims.scrolls(johto)
check(s[0x35] and s[0x35].v == 3 and s[0x35].h == 0, "Johto: the waterfall $35 scrolls down 3 px a pass")
check(next(s, next(s)) == nil, "Johto: the waterfall is the only buffer scroll")

-- Tile $35 drawn as two converted ids (two palettes), tile $14 as one.
local sources = { 0x00, 0x35, 0x14, 0x135, 0x35 }
local ids = TileAnims.idsOf(sources, 0x35)
eq(#ids, 2, "both converted ids of $35, not bank 1's $35")
eq(ids[1], 1, "first id of $35")
eq(ids[2], 4, "second id of $35")

local anim = TileAnims.convert(johto, sources)
eq(anim.period, 22, "the engine's period")
eq(#anim.frames, 2, "one row per converted id")
for _, f in ipairs(anim.frames) do
  eq(f.func, "WriteTileFromAnimBuffer", "Crystal's buffer row, read by the engine and the voxel mod")
  eq(f.scroll.v, 3, "the row's scroll")
end
eq(TileAnims.convert(johto, { 0x00, 0x14 }), nil, "no anim when no converted id draws a scrolled tile")

-- ------- TilesetTunnelAnim: $26 swings, $30 and $31 only copy

local tunnel = { rows = {
  r("WriteTileToBuffer", 0x26), nothing(), { func = "ScrollTileRightLeft", arg = BUF }, nothing(),
  r("ReadTileFromBuffer", 0x26), nothing(), { func = "AnimateLCDTile", arg = 0 },
  r("WriteTileToBuffer", 0x30), { func = "FlickeringCaveEntrancePalette", arg = 0 }, r("ReadTileFromBuffer", 0x30),
  r("WriteTileToBuffer", 0x31), r("ReadTileFromBuffer", 0x31), { func = "DoneTileAnimation", arg = 0 },
} }
s = TileAnims.scrolls(tunnel)
check(s[0x26] and s[0x26].h == 1 and s[0x26].v == 0, "Tunnel: $26 swings side to side")
check(s[0x30] == nil and s[0x31] == nil, "Tunnel: a run that moves nothing is left out")

-- ------- TilesetCaveAnim: the direct scrolls inside a buffer run do not count

local cave = { rows = {
  r("WriteTileToBuffer", 0x26), { func = "ScrollTileDown", arg = BUF }, { func = "ScrollTileDown", arg = BUF },
  r("ScrollTileUp", 0x4e), r("ScrollTileDown", 0x4f), r("ScrollTileLeft", 0x5e), r("ScrollTileRight", 0x5f),
  { func = "ScrollTileDown", arg = BUF }, r("ReadTileFromBuffer", 0x26), { func = "DoneTileAnimation", arg = 0 },
} }
s = TileAnims.scrolls(cave)
eq(s[0x26] and s[0x26].v, 3, "Cave: the waterfall $26 scrolls 3 px; the VRAM tiles' own scrolls are not the buffer's")

-- ------- no program

eq(TileAnims.convert(nil, sources), nil, "a tileset without a program")
eq(TileAnims.convert({ rows = { { func = "DoneTileAnimation", arg = 0 } } }, sources), nil, "an indoor program")

-- ------- PR 2: the copied tiles

-- The extractor's resolution on Johto's rows (dest, strip, count).
local function copy(row, dest, strip, count) row.dest, row.strip, row.count = dest, strip, count; return row end
local W, R, F, WH = "water.png", "rain.png", "flower.png", "whirl.png"
copy(johto.rows[1], 0x14, W, 4)
copy(johto.rows[2], 0x1c, R, 8); copy(johto.rows[10], 0x1c, R, 8)
copy(johto.rows[5], 0x03, F, 2)
copy(johto.rows[6], 0x31, WH, 4)
local frames = TileAnims.frames(johto)
eq(table.concat(frames[0x14].sequence, ","), "1,1,2,2,3,3,4,4", "Johto water: a frame every two passes")
eq(table.concat(frames[0x1c].sequence, ","), "1,2,3,4,5,6,7,8", "rain puddle: a frame a pass")
eq(table.concat(frames[0x03].sequence, ","), "1,1,2,2,1,1,2,2", "flower: two frames, every two passes")
eq(table.concat(frames[0x31].sequence, ","), "1,2,3,4,1,2,3,4", "whirlpool: four frames")
eq(frames[0x35], nil, "the waterfall is a scroll, not a copy")

-- Cave: the timer moves twice a pass (StandingTileFrame8 and ScrollTileRightLeft).
local caveLava = { rows = {
  copy({ func = "LavaBubbleAnim4", arg = 0 }, 0x3c, "lava.png", 4), nothing(),
  copy({ func = "LavaBubbleAnim3", arg = 0 }, 0x3d, "lava.png", 4),
  { func = "StandingTileFrame8", arg = 0 }, { func = "ScrollTileRightLeft", arg = BUF },
  { func = "DoneTileAnimation", arg = 0 },
} }
frames = TileAnims.frames(caveLava)
eq(table.concat(frames[0x3c].sequence, ","), "1,2,3,4,1,2,3,4", "Cave lava: twice as fast")
eq(table.concat(frames[0x3d].sequence, ","), "3,4,1,2,3,4,1,2", "LavaBubbleAnim3: two frames ahead")

-- Tower pillars and the fountain keep their own orders.
eq(TileAnims.FRAME.AnimateTowerPillarTile(4), 5, "tower: the fifth frame at the middle")
eq(TileAnims.FRAME.AnimateTowerPillarTile(5), 4, "tower: and back")
eq(TileAnims.FRAME.AnimateFountain(6), 5, "fountain: FountainTile5 at 6")

-- The layers: one per converted id, keyed by pixels, flips apart.
local attrs = { {}, {}, { xFlip = true }, {}, {} }
local layers = TileAnims.layers(johto, { 0x00, 0x14, 0x14, 0x135, 0x03 }, attrs)
eq(#layers, 3, "two ids of the water, one of the flower")
check(layers[1].key ~= layers[2].key, "a flipped id gets its own strip")
local p1 = TileAnims.sheetPath("assets/generated/cart/tilesets/", layers[1].key)
check(p1:match("^assets/generated/cart/tilesets/anim/%x+%.png$") ~= nil, "the strip's path: " .. p1)
eq(p1, TileAnims.sheetPath("assets/generated/cart/tilesets/", layers[1].key), "the same key, the same path")

-- The engine's anim of a tileset with only copied tiles still runs the clock.
local portLike = { rows = { copy(r("AnimateWaterTile", 0x14), 0x14, W, 4), { func = "StandingTileFrame8", arg = 0 },
  { func = "DoneTileAnimation", arg = 0 } } }
local onlyCopies = TileAnims.layers(portLike, { 0x14 }, { {} })
local a = TileAnims.convert(portLike, { 0x14 }, onlyCopies)
eq(a and a.period, 3, "a clock for the copied tiles")
eq(a and #a.frames, 0, "no engine rows")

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

-- ------- PR 3: steady scrolls, gates, the border

-- Kanto's currents: two pixels a pass, each its own way; the buffer's own
-- scroll is not one of them.
local kanto = { rows = {
  r("WriteTileToBuffer", 0x40), { func = "ScrollTileDown", arg = BUF }, r("ReadTileFromBuffer", 0x40),
  r("ScrollTileUp", 0x10), r("ScrollTileDown", 0x11), r("ScrollTileLeft", 0x12), r("ScrollTileRight", 0x13),
  r("ScrollTileUp", 0x10), r("ScrollTileDown", 0x11), r("ScrollTileLeft", 0x12), r("ScrollTileRight", 0x13),
  { func = "StandingTileFrame8", arg = 0 }, { func = "DoneTileAnimation", arg = 0 },
} }
local steady = TileAnims.steady(kanto)
eq(steady[0x10] and steady[0x10].dy, -2, "$10 up 2 px a pass")
eq(steady[0x11] and steady[0x11].dy, 2, "$11 down")
eq(steady[0x12] and steady[0x12].dx, -2, "$12 left")
eq(steady[0x13] and steady[0x13].dx, 2, "$13 right")
eq(steady[0x40], nil, "the waterfall stays a buffer scroll")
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
local forest = { rows = {
  copy({ func = "ForestTreeLeftAnimation", arg = 0 }, 0x50, "tree.png", 2),
  copy({ func = "ForestTreeLeftAnimation2", arg = 0 }, 0x50, "tree.png", 2),
  { func = "StandingTileFrame8", arg = 0 }, { func = "DoneTileAnimation", arg = 0 },
} }
frames = TileAnims.frames(forest)
eq(table.concat(frames[0x50].sequence, ","), "2,1,2,1,2,1,2,1", "the trees: the later row's frame a pass")
eq(frames[0x50].gate, "restless", "behind the restless forest")
eq(TileAnims.rows(frames[0x50]), 9, "eight rows and the idle one")
local tree = img(8, 16)
tree:setPixel(3, 8, 0.25, 0, 0, 1) -- frame 2's marker
local still = img(16, 8)
still:setPixel(11, 0, 0.75, 0, 0, 1) -- the record's own tile at x 8
local tStrip = TileAnims.buildStrip(frames[0x50], {}, tree, img, { image = still, x = 8, y = 0 })
eq(tStrip:getPixel(3, 0), 0.25, "row 1: frame 2")
eq(tStrip:getPixel(3, 8 * 8), 0.75, "row 9: the tileset's own tile")
local spin = { rows = { copy({ func = "SpinnerAnimation", arg = 0 }, 0x50, "spin.png", 2),
  { func = "StandingTileFrame8", arg = 0 }, { func = "DoneTileAnimation", arg = 0 } } }
frames = TileAnims.frames(spin)
eq(table.concat(frames[0x50].sequence, ","), "1,1,2,2,1,1,2,2", "the spinner: every two passes")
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
local BANK = 0x3f
local syms = { DoneTileAnimation = { BANK, 0x4404 }, ScrollTileDown = { BANK, 0x4467 },
  WriteTileToBuffer = { BANK, 0x4af3 }, ReadTileFromBuffer = { BANK, 0x4aff } }
local words = { { 0x9350, 0x4af3 }, { BUF, 0x4467 }, { 0, 0x000f }, { 0x9350, 0x4aff }, { 0, 0x4404 } }
local fake = { symbols = syms, rom = { word = function(_, bank, at)
  assert(bank == BANK)
  local i = math.floor((at - 0x4018) / 4) + 1
  local w = words[i]
  return w and w[(at - 0x4018) % 4 == 0 and 1 or 2] or 0
end } }
local program = World.readTilesetAnim(fake, BANK, 0x4018)
eq(program and #program.rows, 5, "decoded up to DoneTileAnimation")
eq(program.rows[1].func, "WriteTileToBuffer", "row 1's function by address")
eq(program.rows[1].tile, 0x35, "row 1's vTiles2 tile")
eq(program.rows[2].tile, nil, "the buffer is no tile")
eq(program.rows[3].func, nil, "an address outside the list has no name")
eq(TileAnims.scrolls(program)[0x35].v, 1, "the decoded run")
eq(World.readTilesetAnim(fake, BANK, 0), nil, "no program at a zero pointer")

S.finish()
