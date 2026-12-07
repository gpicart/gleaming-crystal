-- Clouds in the 3D sky and water (cart/runtime/compat/VoxelClouds.lua,
-- docs/dev/clouds-plan.md): the water shader's patch, the 4x4 inverse,
-- the colours and cover, the wind.
--   luajit tests/polished_cart_voxel_clouds_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local VoxelClouds = dofile("cart/runtime/compat/VoxelClouds.lua")

local passed, total = 0, 0
local function ok(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end
local function count(s, needle)
  local n, at = 0, 1
  while true do
    local a = s:find(needle, at, true)
    if not a then return n end
    n, at = n + 1, a + 1
  end
end

-- The patch on a shader shaped like the mod's.
local fake = table.concat({
  "uniform float bodyOn;",
  VoxelClouds.WATER_MARK,
  "vec4 march(vec3 p, vec3 r) { return vec4(0.0); }",
  "vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {",
  "  vec3 refl = base;",
  "  " .. VoxelClouds.WATER_CALL,
  "  " .. VoxelClouds.WATER_MIX,
  "  return vec4(rgb, 1.0);",
  "}",
}, "\n")
local out = VoxelClouds.patchWater(fake)
ok(out ~= nil, "a shader with the three places is patched")
ok(out and count(out, "float cloudField(") == 1, "the helpers go in once")
ok(out and out:find("float cloudField(", 1, true) < out:find("vec4 effect", 1, true), "before effect()")
ok(out and out:find("cloudCol = cloudOver(", 1, true) > out:find(VoxelClouds.WATER_CALL, 1, true),
  "the cloud is read after the reflected sky")
ok(out and out:find("rgb = mix(rgb, cloudCol", 1, true) > out:find(VoxelClouds.WATER_MIX, 1, true),
  "and mixed in after the water's own mix")
ok(out and count(out, VoxelClouds.WATER_CALL) == 1 and count(out, VoxelClouds.WATER_MIX) == 1,
  "the mod's lines are kept, once each")

ok(VoxelClouds.patchWater(fake:gsub("refl = bodyAt", "refl = bodyAt2")) == nil, "no reflected sky line: nil")
ok(VoxelClouds.patchWater(fake:gsub("vec3 rgb = mix", "vec3 rgb2 = mix")) == nil, "no final mix line: nil")
ok(VoxelClouds.patchWater(fake:gsub("// %-%-%-%-%-%-%- the screen%-space march", "")) == nil, "no marker: nil")
ok(VoxelClouds.patchWater(fake .. "\n" .. VoxelClouds.WATER_CALL) == nil, "a line there twice: nil")

-- The pinned mod's own source (only after tools/voxel_mod.sh; not in CI).
local f = io.open(".upstream/mods/gmarcs_gen2_voxel_mod/lib/Water.lua", "rb")
if f then
  local src = f:read("*a")
  f:close()
  local p = VoxelClouds.patchWater(src)
  ok(p ~= nil, "the pinned mod's water shader has the three places, once each")
  ok(src:find("Water.WAVE_SLOPE = ", 1, true) ~= nil, "and its WAVE_SLOPE field")
else
  print("(the voxel mod is not installed: its source is not checked)")
end

-- The inverse.
local function mul(a, b)
  local c = {}
  for i = 0, 3 do for j = 0, 3 do
    local s = 0
    for k = 0, 3 do s = s + a[i * 4 + k + 1] * b[k * 4 + j + 1] end
    c[i * 4 + j + 1] = s
  end end
  return c
end
local m = { 1.2, 0, 0.3, 4, 0, 0.9, -0.2, 2, 0.1, 0.4, -1.1, 7, 0, 0, -1, 9 }
local inv = VoxelClouds.invert(m)
ok(inv ~= nil, "an invertible matrix has an inverse")
local id = inv and mul(m, inv) or {}
local maxErr = 0
for i = 1, 16 do
  local want = (i == 1 or i == 6 or i == 11 or i == 16) and 1 or 0
  maxErr = math.max(maxErr, math.abs((id[i] or 99) - want))
end
ok(maxErr < 1e-9, "m * inverse(m) is the identity")
ok(VoxelClouds.invert({ 1, 2, 3, 4, 2, 4, 6, 8, 0, 0, 1, 0, 0, 0, 0, 1 }) == nil, "a singular matrix: nil")

-- Colours and cover.
local function lum(c) return 0.299 * c[1] + 0.587 * c[2] + 0.114 * c[3] end
local DAY = { haze = { 0.75, 0.85, 1.0 }, top = { 0.2, 0.35, 0.8 } }
local function with(t)
  local out2 = {}
  for k, v in pairs(DAY) do out2[k] = v end
  for k, v in pairs(t) do out2[k] = v end
  return out2
end
local dl, dd, dc = VoxelClouds.look(DAY)
ok(lum(dl) > 0.85, "a day cloud is near white")
ok(lum(dd) < lum(dl), "its underside darker")
ok(dc == VoxelClouds.COVER, "fair-weather cover")

local nl, nd = VoxelClouds.look(with({ night = 1 }))
ok(lum(nl) < 0.45 and lum(nd) < lum(nl), "night: grey-blue, darker below")
ok(nl[3] > nl[1], "with blue in it")
local hl = VoxelClouds.look(with({ night = 0.5 }))
ok(lum(hl) < lum(dl) and lum(hl) > lum(nl), "half into the night: in between")

local GLOW = { 248 / 255, 160 / 255, 96 / 255 }
local gl, gd = VoxelClouds.look(with({ glow = 1, glowColor = GLOW, top = { 0.3, 0.2, 0.4 } }))
ok(gl[1] > gl[3] + 0.1, "dusk: the lit side goes warm")
ok(gd[3] < dd[3], "and the underside toward the top of the sky")
local zl = VoxelClouds.look(with({ glow = 0, glowColor = GLOW }))
ok(zl[1] == dl[1] and zl[3] == dl[3], "no glow, no warmth")

local rl, rd, rc = VoxelClouds.look(with({ rain = 1 }))
ok(rc == VoxelClouds.COVER_RAIN and rc > dc, "rain: more cover")
ok(lum(rl) < lum(dl) and lum(rd) < lum(dd), "and greyer")
local ml, _, mc = VoxelClouds.look(with({ rain = 0.5 }))
ok(mc > dc and mc < rc and lum(ml) < lum(dl) and lum(ml) > lum(rl), "half-way: in between")
local rgl = VoxelClouds.look(with({ rain = 1, glow = 1, glowColor = GLOW }))
ok(rgl[1] - rgl[3] < gl[1] - gl[3], "rain takes the dusk's colour out")
ok(lum(VoxelClouds.look({})) > 0.6, "no sky at all: still a day cloud")

-- The rain's cover eases.
ok(VoxelClouds.ease(0, 1, VoxelClouds.EASE / 2) == 0.5, "half the time, half the way")
ok(VoxelClouds.ease(0.9, 1, VoxelClouds.EASE) == 1, "and stops at the target")
ok(VoxelClouds.ease(1, 0, VoxelClouds.EASE / 4) == 0.75, "back down as well")
ok(VoxelClouds.ease(0.2, 0, 99) == 0, "never past it")

-- The ray fan's angles (the skybox's cell size).
local fan = { base = { -1, 1, 1 }, du = { 2, 0, 0 }, dv = { 0, -2, 0 } }
ok(math.abs(VoxelClouds.rayAngle(fan, 0.5, 0, 0.5, 1) - math.pi / 2) < 1e-9, "top to bottom of a 90-degree fan")
ok(math.abs(VoxelClouds.rayAngle(fan, 0.5, 0.5, 0.5, 0.5)) < 1e-6, "a point with itself")

-- The wind wraps to the noise's period.
local per = VoxelClouds.PERIOD * VoxelClouds.SCALE
local w0, w1 = VoxelClouds.wind(0), VoxelClouds.wind(1)
ok(w0[1] == 0 and w0[2] == 0, "no time, no drift")
ok(math.abs(w1[1] - VoxelClouds.WIND[1]) < 1e-9, "a second's drift")
local far = VoxelClouds.wind(1e7)
ok(far[1] >= 0 and far[1] < per and far[2] >= 0 and far[2] < per, "a long session stays inside the period")

print(("%d/%d checks passed"):format(passed, total))
if passed ~= total then os.exit(1) end
