-- The battle pics' enclosed gaps in 3D (cart/runtime/compat/VoxelBattle.lua,
-- PIC_GAPS): a listed gap is cleared with the white connected to it, and
-- nothing else changes.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local VoxelBattle = dofile("cart/runtime/compat/VoxelBattle.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

eq(VoxelBattle.picKey("/cache/assets/generated/battle/front/espeon.png"), "front/espeon", "a pic's key")
eq(VoxelBattle.picKey("C:\\cache\\battle\\back\\mew.png"), "back/mew", "Windows paths too")
eq(VoxelBattle.picKey(nil), nil, "no path")

-- 7x5: paper around, an outline ring, a 3x1 white gap inside it, and a
-- 1 px white eye elsewhere.
local rows = {
  "ooooooo",
  "o#####o",
  "o#www#o",
  "o##w##o",
  "ooooooo",
}
local W, H = 7, 5
local function pixel(x, y)
  local c = rows[y + 1]:sub(x + 1, x + 1)
  if c == "#" then return 0, 0, 0, 1 end
  return 1, 1, 1, 1
end
local function border()
  local m = {}
  for y = 0, H - 1 do for x = 0, W - 1 do
    if rows[y + 1]:sub(x + 1, x + 1) == "o" then m[y * W + x] = true end
  end end
  return m
end
local function count(m) local n = 0 for _ in pairs(m) do n = n + 1 end return n end

VoxelBattle.PIC_GAPS["front/test"] = { { 2, 2 } }
local m = VoxelBattle.addGaps(border(), W, H, pixel, "front/test")
eq(count(m), count(border()) + 4, "the gap and the white joined to it are cleared")
eq(m[2 * W + 4], true, "the gap's far end")
eq(m[3 * W + 3], true, "the white below it, connected")
eq(count(VoxelBattle.addGaps(border(), W, H, pixel, "front/other")), count(border()),
  "unlisted pics keep their white")
VoxelBattle.PIC_GAPS["front/test"] = { { 1, 1 } }
eq(count(VoxelBattle.addGaps(border(), W, H, pixel, "front/test")), count(border()),
  "a seed on the outline clears nothing")
VoxelBattle.PIC_GAPS["front/test"] = nil

-- every listed seed is a pixel of a pic (56x56 at most)
local ok = true
for key, seeds in pairs(VoxelBattle.PIC_GAPS) do
  if not key:match("^front/") and not key:match("^back/") and not key:match("^trainers/") then ok = false end
  for _, s in ipairs(seeds) do if s[1] < 0 or s[1] > 55 or s[2] < 0 or s[2] > 55 then ok = false end end
end
eq(ok, true, "every gap names a side (or trainers) and a pixel inside the pic")

-- the wrap: image() hands its pic's key to background()
local seen
local Cutout = {}
Cutout.background = function() return {} end
Cutout.image = function(original)
  seen = Cutout.background(1, 1, function() return 1, 1, 1, 1 end)
  return original
end
local V = { require = function() return Cutout end }
VoxelBattle.PIC_GAPS["front/one"] = { { 0, 0 } }
eq(VoxelBattle.installCutout(V), true, "installs")
eq(Cutout.image("img", "/b/front/one.png"), "img", "the image passes through")
eq(seen[0], true, "the listed pic's gap was added")
Cutout.image("img", "/b/front/two.png")
eq(seen[0], nil, "another pic's was not")
VoxelBattle.PIC_GAPS["front/one"] = nil

-- an animated sheet (anim/<pic>, one column of 56-pixel frames): the front
-- seeds in every frame, plus the frame's own (PIC_GAPS_FRAMES)
local red = VoxelBattle.seedsFor("anim/pikachu_red", 56, 56 * 3)
local front = VoxelBattle.PIC_GAPS["front/pikachu_red"]
eq(red and #red, #front * 3 + 3, "pikachu_red: the front seeds in 3 frames and its 3 frame seeds")
eq(red[#front + 1][2], front[1][2] + 56, "frame 1's copy sits one frame down")
eq(VoxelBattle.seedsFor("anim/nothing", 56, 112), nil, "a pic with no seeds gets none")
-- Surfing Pikachu's hand gap ({37, 35}, white in every frame of
-- Polished's strip) is seeded in all five frames
local surf, hand = VoxelBattle.seedsFor("anim/pikachu_surf", 56, 56 * 5), 0
for _, s in ipairs(surf or {}) do
  if s[1] == 37 and s[2] % 56 == 35 then hand = hand + 1 end
end
eq(hand, 5, "pikachu_surf: the hand gap in every frame")
ok = true
for key, frames in pairs(VoxelBattle.PIC_GAPS_FRAMES) do
  if not key:match("^front/") then ok = false end
  for frame, seeds in pairs(frames) do
    if frame < 1 then ok = false end
    for _, s in ipairs(seeds) do if s[1] < 0 or s[1] > 55 or s[2] < 0 or s[2] > 55 then ok = false end end
  end
end
eq(ok, true, "every frame seed names a front pic, a frame past the base and a pixel inside it")

-- Will's ring (the trail of his Poke Ball, playtest 2026-11-30) and Yellow's
-- line: the page inside them is cleared.
eq(VoxelBattle.PIC_GAPS["trainers/will"] ~= nil, true, "Will's ring is a gap")
eq(VoxelBattle.PIC_GAPS["trainers/yellow"] ~= nil, true, "Yellow's line closes a gap")
eq(#(VoxelBattle.PIC_GAPS["trainers/yellow"] or {}), 2,
  "Yellow: the line's gap and the one between her rod and her arm")
eq(#(VoxelBattle.PIC_GAPS["trainers/bruno"] or {}), 2, "Bruno's two gaps under his arms")
do
  -- A ring of light line closed by a dark body on its right, as in Will's
  -- pic: the white inside it is cleared, the white outside stays the
  -- border's (the mask starts empty here) and the body is kept.
  local w, h = 9, 9
  local rows2 = {
    ".........",
    "..:::#...",
    ".:...#...",
    ".:...#...",
    ".:...#...",
    "..:::#...",
    ".....#...",
    ".....#...",
    ".........",
  }
  local function pixel2(x, y)
    local c = rows2[y + 1]:sub(x + 1, x + 1)
    if c == "." then return 1, 1, 1, 1 end
    if c == ":" then return .6, .6, .6, 1 end
    return 0, 0, 0, 1
  end
  local saved = VoxelBattle.PIC_GAPS["trainers/test_ring"]
  VoxelBattle.PIC_GAPS["trainers/test_ring"] = { { 3, 3 } }
  local mask = VoxelBattle.addGaps({}, w, h, pixel2, "trainers/test_ring")
  VoxelBattle.PIC_GAPS["trainers/test_ring"] = saved
  eq(mask[3 * w + 3] == true and mask[2 * w + 2] == true and mask[4 * w + 4] == true, true,
    "the ring's inside is cleared")
  eq(mask[0] == nil and mask[1 * w + 2] == nil and mask[3 * w + 5] == nil, true,
    "the line, the body and the outside stay")
end

-- PIC_TINT: shade 0 of a tinted cutout's palette, in 3D only
local pal = { { 255, 255, 255 }, { 1, 2, 3 }, { 4, 5, 6 }, { 0, 0, 0 } }
local tc = VoxelBattle.tintColors(pal, { 9, 8, 7 })
eq(tc[1][1] == 9 and tc[1][3] == 7 and tc[2] == pal[2] and tc[4] == pal[4], true, "tintColors: shade 0 only")
eq(pal[1][1], 255, "tintColors: the palette itself is untouched")
eq(VoxelBattle.PIC_TINT["trainers/clair"] ~= nil, true, "Clair's pic is tinted")
eq(VoxelBattle.PIC_TINT["trainers/cowgirl"] ~= nil, true, "Cowgirl's pic is tinted")
eq(VoxelBattle.picKey("/c/assets/generated/battle/trainers/clair.png"), "trainers/clair", "a trainer pic's key")
for key, c in pairs(VoxelBattle.PIC_TINT) do
  eq(#c == 3 and c[1] <= 255 and c[2] <= 255 and c[3] <= 255, true, key .. ": a colour 0..255")
end
do
  local Screen = {}
  function Screen.cachedTrainerColors() return pal end
  local cut = {}
  local Cut = { background = function() return {} end, image = function() return cut end }
  VoxelBattle.installCutout({ require = function() return Cut end })
  eq(VoxelBattle.installTint(Screen), true, "installTint")
  Cut.image("orig", "/c/battle/trainers/clair.png")
  local s3d = setmetatable({ enemyTrainerImage = cut, enemyTrainerClass = "CLAIR" }, { __index = Screen })
  eq(s3d:cachedTrainerColors("CLAIR")[1][1], 222, "the 3D card: Clair's shade 0 is cream")
  eq(s3d:cachedTrainerColors("PLAYER")[1][1], 255, "the player's own colours stay")
  local s2d = setmetatable({ enemyTrainerImage = "orig", enemyTrainerClass = "CLAIR" }, { __index = Screen })
  eq(s2d:cachedTrainerColors("CLAIR")[1][1], 255, "the 2D screen keeps white")
end

-- A form's animation sheet (the cart's own, which the engine flags as a
-- replaced sheet): cut as a palette pic, with its seeds (playtest
-- 2026-12-03, Yellow's Pikachu); a true-colour picture elsewhere stays whole.
local own = "mod_cache/gleaming_crystal/polished-v40/assets/generated/battle/anim/pikachu_yellow.png"
eq(VoxelBattle.ownSheet(own), true, "the cart's anim sheet is its own")
eq(VoxelBattle.ownSheet((own:gsub("/", "\\"))), true, "Windows paths too")
eq(VoxelBattle.ownSheet("mod_cache/gleaming_crystal/polished-v40/assets/generated/battle/front/pikachu.png"), false,
  "a still pic is not a sheet")
eq(VoxelBattle.ownSheet("mods/bw_sprites/anim/pikachu.png"), false, "another pack's sheet")
eq(VoxelBattle.ownSheet(nil), false, "no path")
do
  local calls = {}
  local Cut = { background = function() return {} end,
    image = function(original, _path, trueColor) calls[#calls + 1] = trueColor; return original end }
  VoxelBattle.installCutout({ require = function() return Cut end })
  Cut.image("sheet", own, true)
  Cut.image("bw", "mods/bw_sprites/anim/pikachu.png", true)
  eq(calls[1], false, "the cart's sheet goes to the mod's cutout as a palette pic")
  eq(calls[2], true, "a true-colour picture stays whole")
end
local spark = VoxelBattle.seedsFor("anim/pikachu_spark", 56, 56 * 6)
eq(#spark, 6 + 2, "Spark Pikachu: the front seed in each frame, the moved gap in frames 1 and 2")

-- Clair's shoulder band: one region of 30 px, cleared (the gap seeds of a
-- trainers/ pic work as a Pokemon's)
eq(#VoxelBattle.PIC_GAPS["trainers/clair"], 3, "Clair's shoulder band is listed")

print(("polished_cart_voxel_cutout_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
