-- Shamouti's Alolan Exeggutor (cart/runtime/AlolanExeggutor.lua): the
-- 16x24 frames built after Polished's FacingAlolanExeggutor0-3, the crown
-- in the object's palette, the body in the next one.
--   luajit tests/polished_cart_alolan_exeggutor_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path
local AE = require("cart.runtime.AlolanExeggutor")
local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- A 16x96 sheet where every source tile is filled with its own grey: tile
-- t's pixels read 0.01 * t (all "drawn"), so a frame's pixel says which tile
-- it came from.
local function get(x, y)
  local t = math.floor(y / 8) * 2 + math.floor(x / 8)
  return 0.01 * t
end
local frames = AE.layers(get)
eq(#frames, 4, "four facings")
local function tileAt(f, x, y)
  local v = frames[f].shade[y][x]
  return v and math.floor(v * 100 + 0.5)
end
eq(tileAt(1, 0, 0), 0x0c, "facing 0: the crown's left leaves on top")
eq(tileAt(1, 15, 0), 0x0d, "facing 0: and its right")
eq(tileAt(1, 0, 8), 0x00, "facing 0: the body under the crown")
eq(tileAt(1, 15, 23), 0x03, "facing 0: the body's bottom right")
eq(tileAt(1, 15, 8), 0x01, "facing 0: the body wins over $0e behind it")
eq(tileAt(2, 0, 8), 0x04, "facing 1: the second pose")
eq(tileAt(4, 0, 8), 0x08, "facing 3: the third pose")
eq(tileAt(4, 0, 0), 0x0d, "facing 3: the crown mirrored")
check(frames[1].leaf[0][0] == true and frames[1].leaf[8][0] == nil, "the crown is the leaves' layer, the body is not")

-- $0e shows where the body is clear.
local function getHole(x, y)
  if y < 8 and x >= 8 then return nil end -- source tile $01 clear
  return get(x, y)
end
local holed = AE.layers(getHole)
eq(math.floor(holed[1].shade[8][8] * 100 + 0.5), 0x0e, "$0e behind a clear body tile")
check(holed[1].leaf[8][8] == true, "$0e is a leaf")
eq(math.floor(holed[2].shade[8][8] * 100 + 0.5), 0x05, "facing 1 has no $0e")

-- The bake: crown pixels in the leaves' colours, body pixels in the body's.
local body = { { 255, 255, 255 }, { 200, 100, 0 }, { 120, 60, 0 }, { 40, 20, 0 } }
local leaves = { { 255, 255, 255 }, { 0, 200, 0 }, { 0, 120, 0 }, { 0, 40, 0 } }
local px = {}
AE.bake(frames, body, leaves, function(x, y, r, g, b, a) px[y * 16 + x] = { r, g, b, a } end)
check(px[0][2] > px[0][1], "a crown pixel is green")
check(px[8 * 16][1] > px[8 * 16][2], "a body pixel is brown")
eq(px[(24 + 8) * 16][4], 1, "frame 1 starts 24 rows down")

-- The def handed to the engine.
local def = AE.tallDef({ frames = 6, image = "x.png" }, AE.IMAGE)
eq(def.frameHeight, 24, "def: a tile taller")
eq(def.frames, 4, "def: the four facings")
check(def.gbaArt == true, "def: drawn as baked")

print(("polished cart alolan exeggutor: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
