-- Polished's colour variation by DVs (cart/runtime/ui/VaryColors.lua): the
-- channel rule, and whole palettes against VaryColorsByDVs run on the ROM
-- (tools/rom/vary_colors.py: RGB555 in, the three DV bytes, RGB555 out).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local V = dofile("cart/runtime/ui/VaryColors.lua")

local checks = require("tests.polished_harness").new()
local eq = checks.eq

-- GetColorChannelVariedByDV.
eq(V.channel(10, 0), 10, "DV 0: no change")
eq(V.channel(10, 3), 13, "DV %0011: +3")
eq(V.channel(10, 12), 7, "DV %1100: -3")
eq(V.channel(10, 2), 14, "DV %0010: +4")
eq(V.channel(10, 8), 6, "DV %1000: -4")
eq(V.channel(30, 3), 28, "over 31: -5")
eq(V.channel(1, 12), 3, "under 0: +5")
eq(V.channel(30, 2), 29, "+4 over 31: -5")
eq(V.channel(2, 8), 3, "-4 under 0: +5")

-- The ROM's cases.
local function s5(v) return math.floor(v * 255 / 31 + 0.5) end
local function rgb(w) return { s5(w % 32), s5(math.floor(w / 32) % 32), s5(math.floor(w / 1024) % 32) } end
local function word(c) return V.to5(c[1]) + V.to5(c[2]) * 32 + V.to5(c[3]) * 1024 end
local ROM = {
  { 0x2973, 0x7953, 0x2665a6, 0x2d97, 0x7d53 },
  { 0x062e, 0x0945, 0xd28918, 0x0aac, 0x0d64 },
  { 0x2ece, 0x4a98, 0x0ee881, 0x2aae, 0x4e14 },
  { 0x1b7b, 0x04cc, 0x166f6b, 0x1f9c, 0x08ec },
  { 0x08f1, 0x1ece, 0x178d6c, 0x0d32, 0x12ec },
  { 0x0790, 0x69d6, 0x901ff2, 0x0b8f, 0x79d6 },
  { 0x1c93, 0x50b8, 0xa095f2, 0x1893, 0x60b8 },
  { 0x07eb, 0x49de, 0x95650c, 0x0bea, 0x3dde },
  { 0x7cf5, 0x1c4c, 0x0b8edb, 0x6d15, 0x200b },
  { 0x110b, 0x2511, 0x6b248a, 0x212c, 0x2490 },
  { 0x0f13, 0x4913, 0x4e8fd0, 0x12f2, 0x48d3 },
  { 0x574b, 0x1722, 0x1a9492, 0x534c, 0x2701 },
  { 0x51c7, 0x180c, 0x5f188c, 0x55c7, 0x0c28 },
}
for _, case in ipairs(ROM) do
  local c1, c2, d, o1, o2 = case[1], case[2], case[3], case[4], case[5]
  local b0, b1, b2 = math.floor(d / 65536), math.floor(d / 256) % 256, d % 256
  local dvs = { hp = math.floor(b0 / 16), attack = b0 % 16, defense = math.floor(b1 / 16), speed = b1 % 16,
    specialAttack = math.floor(b2 / 16), specialDefense = b2 % 16 }
  local out = V.vary({ { 255, 255, 255 }, rgb(c1), rgb(c2), { 0, 0, 0 } }, dvs, "PIDGEY")
  eq(("%04x %04x"):format(word(out[2]), word(out[3])), ("%04x %04x"):format(o1, o2),
    ("%04x %04x with DVs %06x"):format(c1, c2, d))
end

-- Smeargle: the dark colour is a paint, by Attack & 3 and Defense & 3, then varied.
local paint = { normal = {}, shiny = {} }
for i = 1, 16 do paint.normal[i] = { 0, 0, 0 } paint.shiny[i] = { 0, 0, 0 } end
paint.normal[2 * 4 + 2 + 1] = rgb(0x0421)
paint.shiny[2 * 4 + 2 + 1] = rgb(0x7bde)
local dvs = { hp = 5, attack = 10, defense = 10, speed = 0, specialAttack = 0, specialDefense = 0 }
local out = V.vary({ { 255, 255, 255 }, rgb(0x1234), rgb(0x4321), { 0, 0, 0 } }, dvs, "SMEARGLE", paint)
eq(word(out[2]), 0x1234, "Smeargle's light colour is left alone")
eq(word(out[3]), 0x0421, "its dark colour is the paint (DVs 0 vary nothing)")
dvs.shiny = true
eq(word(V.vary({ { 255, 255, 255 }, rgb(0x1234), rgb(0x4321), { 0, 0, 0 } }, dvs, "SMEARGLE", paint)[3]), 0x7bde,
  "a shiny Smeargle's paint is the shiny table's")
eq(V.vary(nil, dvs), nil, "no palette, nothing")
local plain = { 1, 2, 3, 4 }
eq(V.vary(plain, nil), plain, "no DVs, the palette as it was")

print(("polished cart colour variation: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
