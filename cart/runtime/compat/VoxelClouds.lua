-- Clouds in the 3D sky and in the water's reflection
-- (docs/dev/clouds-plan.md).
--
-- Gmarc's voxel mod paints its sky as flat bands with no clouds, and its
-- water reflects that sky tilted by the waves' slope, which draws bright
-- diagonal streaks along the crests.  Here: one cloud field, pixel-edged
-- with a dithered rim and a darker underside, drifting with the wind, drawn
-- over the painted sky (orbit cameras) and into the water's reflected sky,
-- never over the sun or the moon.  The waves no longer tilt the reflection
-- (Water.WAVE_SLOPE 0).  The CLOUDS option off gives back the mod's own
-- sky and water, streaks included.
--
-- No change to the mod's files: the water shader's source is extended
-- before it is compiled (Water._source, two known lines; the mod's own
-- shader when either is missing), and the sky gets a second pass after
-- Sky.paint, each pixel's direction taken from the inverse of the camera
-- matrix (Voxel3D.vp) so the sky's clouds and the water's are one field.
local VoxelClouds = {}

VoxelClouds.SCALE = 50          -- world pixels per noise cell
VoxelClouds.WATER_H = 25        -- the reflected layer's height over the water
VoxelClouds.WATER_STRENGTH = 0.6
VoxelClouds.SKY_H = 45          -- the painted sky's layer, over the eye
VoxelClouds.WIND = { 6, 2.5 }   -- world pixels per second
VoxelClouds.COVER = 0.35        -- fair weather, 0..1
VoxelClouds.COVER_RAIN = 0.6
VoxelClouds.PERIOD = 289        -- the noise's period, in cells (cHash)
VoxelClouds.NIGHT_LIGHT = { 0.38, 0.40, 0.48 }
VoxelClouds.NIGHT_DARK = { 0.26, 0.27, 0.34 }
VoxelClouds.EASE = 4            -- seconds for the rain cover to come or go
VoxelClouds.force = {}          -- drivers: rain (true/false), night

local CLOUD_GLSL = [[
uniform float cloudOn;
uniform float cloudCover;
uniform vec2 cloudWind;
uniform vec3 cloudLight;
uniform vec3 cloudDark;
uniform float cloudScale;

float cHash(vec2 p) {
  p = mod(p, 289.0);
  return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float cNoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(cHash(i), cHash(i + vec2(1.0, 0.0)), f.x),
             mix(cHash(i + vec2(0.0, 1.0)), cHash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float cloudField(vec2 p) {
  vec2 q = (p + cloudWind) / cloudScale;
  return 0.55 * cNoise(q) + 0.30 * cNoise(q * 2.1 + 7.3)
       + 0.15 * cNoise(q * 4.3 + 1.7);
}
// `p` is the point on the cloud layer, `down` the layer direction that
// reads as the cloud's underside from here, `fade` 1 overhead, 0 at the
// horizon (thinner there).  vec3(-1) = no cloud.
vec3 cloudOver(vec3 c, vec2 p, vec2 down, float parity, float fade) {
  if (cloudOn < 0.5) return c;
  float t = mix(0.80, 0.40, cloudCover) + (1.0 - fade) * 0.35;
  float n = cloudField(p);
  if (n < t) return c;
  if (n < t + 0.03) return (parity < 0.5) ? cloudLight : c;
  float under = cloudField(p + down * cloudScale * 0.10);
  if (under < t + 0.02) return cloudDark;
  if (under < t + 0.05 && parity < 0.5) return cloudDark;
  return cloudLight;
}
]]
VoxelClouds.GLSL = CLOUD_GLSL

local function luminance(c) return 0.299 * c[1] + 0.587 * c[2] + 0.114 * c[3] end

-- The colours and cover for a frame: light (the cloud's top), dark (its
-- underside), cover (0..1).  `sky` is
--   haze   the sky's palest band (Sky.haze), nil when there is none
--   top    its darkest band (the top of the sky), nil likewise
--   night  0..1, how far into the night the clock is
--   glow   0..1, the twilight glow around a low sun (DayNight.glow)
--   glowColor  that glow's colour, 0..1 channels
--   rain   0..1, how far the clouds have thickened for the rain
-- (decisions 5, 6 and 7).
function VoxelClouds.look(sky)
  sky = sky or {}
  local haze = sky.haze
  local L = haze and luminance(haze) or 0.8
  local k = math.max(0, math.min(1, (L - 0.35) / 0.5))
  local light = { 0.55 + 0.42 * k, 0.56 + 0.42 * k, 0.60 + 0.40 * k }
  if haze then
    for i = 1, 3 do light[i] = light[i] * 0.8 + haze[i] * 0.2 end
  end
  local dark = { light[1] * 0.80, light[2] * 0.82, light[3] * 0.88 }
  -- dusk and dawn: the lit side toward the glow, the underside toward the
  -- top of the sky
  local glow = math.max(0, math.min(1, sky.glow or 0))
  if glow > 0 and sky.glowColor then
    local gc = sky.glowColor
    for i = 1, 3 do light[i] = light[i] + (gc[i] - light[i]) * glow * 0.6 end
    if sky.top then
      for i = 1, 3 do dark[i] = dark[i] + (sky.top[i] - dark[i]) * glow * 0.5 end
    end
  end
  -- night: dark grey-blue
  local night = math.max(0, math.min(1, sky.night or 0))
  local NL, ND = VoxelClouds.NIGHT_LIGHT, VoxelClouds.NIGHT_DARK
  for i = 1, 3 do
    light[i] = light[i] + (NL[i] - light[i]) * night
    dark[i] = dark[i] + (ND[i] - dark[i]) * night
  end
  -- rain: more cover, greyer
  local rain = math.max(0, math.min(1, sky.rain or 0))
  local cover = VoxelClouds.COVER + (VoxelClouds.COVER_RAIN - VoxelClouds.COVER) * rain
  local fl, fd = 1 - 0.28 * rain, 1 - 0.30 * rain
  local grey = 0.6 * rain       -- the rain also takes the colour out
  for i = 1, 3 do
    local gl = (light[1] + light[2] + light[3]) / 3
    local gd = (dark[1] + dark[2] + dark[3]) / 3
    light[i] = (light[i] + (gl - light[i]) * grey) * fl
    dark[i] = (dark[i] + (gd - dark[i]) * grey) * fd
  end
  return light, dark, cover
end

-- `cur` eased toward `target` over VoxelClouds.EASE seconds.
function VoxelClouds.ease(cur, target, dt)
  local step = (dt or 0) / VoxelClouds.EASE
  if cur < target then return math.min(target, cur + step) end
  return math.max(target, cur - step)
end

-- The wind's offset at time `t` (seconds), wrapped to the noise's period
-- so the shader's numbers stay small at mediump.
function VoxelClouds.wind(t)
  local per = VoxelClouds.PERIOD * VoxelClouds.SCALE
  return { (t * VoxelClouds.WIND[1]) % per, (t * VoxelClouds.WIND[2]) % per }
end

-- 4x4 inverse, row-major flat tables (Mat4's layout); nil when singular.
function VoxelClouds.invert(m)
  local inv = {}
  inv[1] = m[6]*m[11]*m[16] - m[6]*m[12]*m[15] - m[10]*m[7]*m[16] + m[10]*m[8]*m[15] + m[14]*m[7]*m[12] - m[14]*m[8]*m[11]
  inv[5] = -m[5]*m[11]*m[16] + m[5]*m[12]*m[15] + m[9]*m[7]*m[16] - m[9]*m[8]*m[15] - m[13]*m[7]*m[12] + m[13]*m[8]*m[11]
  inv[9] = m[5]*m[10]*m[16] - m[5]*m[12]*m[14] - m[9]*m[6]*m[16] + m[9]*m[8]*m[14] + m[13]*m[6]*m[12] - m[13]*m[8]*m[10]
  inv[13] = -m[5]*m[10]*m[15] + m[5]*m[11]*m[14] + m[9]*m[6]*m[15] - m[9]*m[7]*m[14] - m[13]*m[6]*m[11] + m[13]*m[7]*m[10]
  inv[2] = -m[2]*m[11]*m[16] + m[2]*m[12]*m[15] + m[10]*m[3]*m[16] - m[10]*m[4]*m[15] - m[14]*m[3]*m[12] + m[14]*m[4]*m[11]
  inv[6] = m[1]*m[11]*m[16] - m[1]*m[12]*m[15] - m[9]*m[3]*m[16] + m[9]*m[4]*m[15] + m[13]*m[3]*m[12] - m[13]*m[4]*m[11]
  inv[10] = -m[1]*m[10]*m[16] + m[1]*m[12]*m[14] + m[9]*m[2]*m[16] - m[9]*m[4]*m[14] - m[13]*m[2]*m[12] + m[13]*m[4]*m[10]
  inv[14] = m[1]*m[10]*m[15] - m[1]*m[11]*m[14] - m[9]*m[2]*m[15] + m[9]*m[3]*m[14] + m[13]*m[2]*m[11] - m[13]*m[3]*m[10]
  inv[3] = m[2]*m[7]*m[16] - m[2]*m[8]*m[15] - m[6]*m[3]*m[16] + m[6]*m[4]*m[15] + m[14]*m[3]*m[8] - m[14]*m[4]*m[7]
  inv[7] = -m[1]*m[7]*m[16] + m[1]*m[8]*m[15] + m[5]*m[3]*m[16] - m[5]*m[4]*m[15] - m[13]*m[3]*m[8] + m[13]*m[4]*m[7]
  inv[11] = m[1]*m[6]*m[16] - m[1]*m[8]*m[14] - m[5]*m[2]*m[16] + m[5]*m[4]*m[14] + m[13]*m[2]*m[8] - m[13]*m[4]*m[6]
  inv[15] = -m[1]*m[6]*m[15] + m[1]*m[7]*m[14] + m[5]*m[2]*m[15] - m[5]*m[3]*m[14] - m[13]*m[2]*m[7] + m[13]*m[3]*m[6]
  inv[4] = -m[2]*m[7]*m[12] + m[2]*m[8]*m[11] + m[6]*m[3]*m[12] - m[6]*m[4]*m[11] - m[10]*m[3]*m[8] + m[10]*m[4]*m[7]
  inv[8] = m[1]*m[7]*m[12] - m[1]*m[8]*m[11] - m[5]*m[3]*m[12] + m[5]*m[4]*m[11] + m[9]*m[3]*m[8] - m[9]*m[4]*m[7]
  inv[12] = -m[1]*m[6]*m[12] + m[1]*m[8]*m[10] + m[5]*m[2]*m[12] - m[5]*m[4]*m[10] - m[9]*m[2]*m[8] + m[9]*m[4]*m[6]
  inv[16] = m[1]*m[6]*m[11] - m[1]*m[7]*m[10] - m[5]*m[2]*m[11] + m[5]*m[3]*m[10] + m[9]*m[2]*m[7] - m[9]*m[3]*m[6]
  local det = m[1]*inv[1] + m[2]*inv[5] + m[3]*inv[9] + m[4]*inv[13]
  if math.abs(det) < 1e-12 then return nil end
  for i = 1, 16 do inv[i] = inv[i] / det end
  return inv
end

-- ------- the water

-- The two lines of the mod's water shader (v1.0.19, lib/Water.lua) the
-- clouds go in at: the reflected sky, and the final mix of the water's own
-- colour with its reflection.  MARK is where the helpers go (before the
-- march, after the sky's uniforms they read).
VoxelClouds.WATER_CALL = "refl = bodyAt(r, skyAt(r, parity), parity);"
VoxelClouds.WATER_MIX = "vec3 rgb = mix(base, refl, clamp(f, 0.0, 1.0));"
VoxelClouds.WATER_MARK = "// ------- the screen-space march"

-- The water shader's source with the clouds in it, or nil when any of the
-- three places is missing or there twice (a mod update: the caller keeps
-- the mod's own shader).
function VoxelClouds.patchWater(src)
  local CALL, MIX, MARK = VoxelClouds.WATER_CALL, VoxelClouds.WATER_MIX, VoxelClouds.WATER_MARK
  local function once(s, needle)
    local a = s:find(needle, 1, true)
    if not a or s:find(needle, a + 1, true) then return nil end
    return a
  end
  local a, m, b = once(src, CALL), once(src, MIX), once(src, MARK)
  local e = src:find("vec4 effect", 1, true)
  if not (a and m and b and e) or not (b < e and e < a and a < m) then return nil end
  -- the reflected ray `r` lands on the cloud layer over this water column;
  -- the sun's or moon's disc keeps a clear ring around it
  -- (long strings: GLSL, not game text, which the text audit measures)
  local call = CALL .. [[

    cloudCol = cloudOver(vec3(-1.0), surf.xz + r.xz / max(r.y, 0.05) * cloudLayerH,
      normalize(r.xz + vec2(1e-4, 0.0)), parity, clamp(r.y / 0.25, 0.0, 1.0));
    if (bodyOn > 0.0 && acos(clamp(dot(r, bodyDir), -1.0, 1.0)) < bodyAng * 1.6) cloudCol = vec3(-1.0);]]
  local mix = MIX .. [[

  if (cloudCol.x >= 0.0) rgb = mix(rgb, cloudCol, cloudStrength);]]
  local helpers = CLOUD_GLSL .. [[
uniform float cloudLayerH;
uniform float cloudStrength;
vec3 cloudCol = vec3(-1.0);
]]
  return src:sub(1, b - 1) .. helpers .. src:sub(b, a - 1) .. call
    .. src:sub(a + #CALL, m - 1) .. mix .. src:sub(m + #MIX)
end

-- ------- the sky (orbit cameras)

local SKY_SRC = CLOUD_GLSL .. [[
uniform mat4 invVP;
uniform vec3 eyePos;
uniform vec2 screenSize;
uniform float cell;
uniform float edge;
uniform float layerH;
uniform vec3 bodyPos;   // x, y, radius in canvas pixels (radius 0 = none)

vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
  vec2 cc = (floor(sc / cell) + 0.5) * cell;
  if (cc.y > edge) discard;
  if (bodyPos.z > 0.0 && length(cc - bodyPos.xy) < bodyPos.z) discard;
  float parity = mod(floor(sc.x / cell) + floor(sc.y / cell), 2.0);
  vec2 ndc = vec2(cc.x / screenSize.x * 2.0 - 1.0, cc.y / screenSize.y * 2.0 - 1.0);
  vec4 a = invVP * vec4(ndc, -1.0, 1.0);
  vec4 b = invVP * vec4(ndc, 1.0, 1.0);
  vec3 d = normalize(b.xyz / b.w - a.xyz / a.w);
  if (d.y < 0.02) discard;
  vec2 p = eyePos.xz + d.xz / d.y * layerH;
  float fade = clamp(d.y / 0.10, 0.0, 1.0);
  vec2 down = -normalize(d.xz + vec2(1e-4, 0.0));
  vec3 c = cloudOver(vec3(-1.0), p, down, parity, fade);
  if (c.x < 0.0) discard;
  return vec4(c, 1.0);
}
]]

-- The free cameras (first person, over the shoulder): the sky is a
-- skybox painted through the eye's ray fan (Sky.paint's `ray`), its dither
-- cut on an azimuth/elevation grid `cellAng` radians square.  The clouds
-- are answered per cell of that same grid, from the cell's centre
-- direction, so they are glued to the sky and do not shimmer when the head
-- turns (decision 9).
local SKY_RAY_SRC = CLOUD_GLSL .. [[
uniform vec3 rayBase;
uniform vec3 rayDu;
uniform vec3 rayDv;
uniform vec2 invSize;
uniform float cellAng;
uniform vec3 eyePos;
uniform float layerH;
uniform vec4 bodyDirAng;  // the sun's or moon's direction, and the clear
                          // ring around it in radians (0 = none)

vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
  vec3 dir = rayBase + rayDu * (sc.x * invSize.x) + rayDv * (sc.y * invSize.y);
  float elev = atan(dir.y, length(dir.xz));
  float ei = floor(elev / cellAng);
  if (ei < 0.0) discard;
  float ai = floor(atan(dir.x, dir.z) / cellAng);
  float elc = (ei + 0.5) * cellAng;
  float azc = (ai + 0.5) * cellAng;
  vec3 d = vec3(cos(elc) * sin(azc), sin(elc), cos(elc) * cos(azc));
  if (d.y < 0.02) discard;
  if (bodyDirAng.w > 0.0
      && acos(clamp(dot(d, bodyDirAng.xyz), -1.0, 1.0)) < bodyDirAng.w) discard;
  float parity = mod(ai + ei, 2.0);
  vec2 p = eyePos.xz + d.xz / d.y * layerH;
  float fade = clamp(d.y / 0.10, 0.0, 1.0);
  vec2 down = -normalize(d.xz + vec2(1e-4, 0.0));
  vec3 c = cloudOver(vec3(-1.0), p, down, parity, fade);
  if (c.x < 0.0) discard;
  return vec4(c, 1.0);
}
]]

-- The angle between the ray fan's directions at canvas fractions (u0, v0)
-- and (u1, v1), as Sky.paint measures it.
function VoxelClouds.rayAngle(ray, u0, v0, u1, v1)
  local function at(u, v)
    local b, du, dv = ray.base, ray.du, ray.dv
    local x = b[1] + du[1] * u + dv[1] * v
    local y = b[2] + du[2] * u + dv[2] * v
    local z = b[3] + du[3] * u + dv[3] * v
    local l = math.sqrt(x * x + y * y + z * z)
    if l < 1e-9 then return 0, 0, -1 end
    return x / l, y / l, z / l
  end
  local ax, ay, az = at(u0, v0)
  local bx, by, bz = at(u1, v1)
  return math.acos(math.max(-1, math.min(1, ax * bx + ay * by + az * bz)))
end

-- ------- the game

local state = { Options = nil, Log = nil }

-- This file's own package ("....runtime.compat."), for the cart's other
-- modules under the same name the game loaded them by.
local here = ((...) or "cart.runtime.compat.VoxelClouds"):match("^(.-)[^%.]+$")

local function runtimeModule(name)
  local ok, m = pcall(require, (here:gsub("compat%.$", "")) .. name)
  return ok and m or nil
end

-- The CLOUDS option (on unless the player turned it off).
function VoxelClouds.enabled()
  local Options = state.Options
  return not (Options and Options.current and Options.current("clouds") == false)
end

local function say(fmt, ...)
  if state.Log and state.Log.say then state.Log.say(fmt, ...) end
end

-- Whether it rains on this map now (Weather.lua: rain or thunderstorm).
function VoxelClouds.raining()
  if VoxelClouds.force.rain ~= nil then return VoxelClouds.force.rain end
  local Weather = runtimeModule("Weather")
  local w = Weather and Weather.state and Weather.state.weather
  return w ~= nil and w ~= (Weather.NONE or 0)
end

local eased = { rain = nil, at = nil }

local function frameLook(V)
  local Sky = V.require("Sky")
  local DayNight = V.require("DayNight")
  local sky = {}
  local bands = Sky.bands and Sky.bands()
  if bands and bands[1] then sky.haze, sky.top = bands[#bands], bands[1] end
  local mix = DayNight.mix and DayNight.time and DayNight.mix(DayNight.time())
  if mix then
    sky.night = (mix.night or 0) + 0.5 * (mix.violet or 0)
  else
    local body = DayNight.body and DayNight.body()
    sky.night = body and body.moon and 1 or 0
  end
  if VoxelClouds.force.night then sky.night = 1 end
  if DayNight.glow then
    local amt, gc = DayNight.glow()
    if amt and amt > 0 and gc then
      sky.glow, sky.glowColor = amt, { gc[1] / 255, gc[2] / 255, gc[3] / 255 }
    end
  end
  -- the rain's cover eases in and out instead of jumping (decision 6); a
  -- new map starts where its weather is
  local target = VoxelClouds.raining() and 1 or 0
  local now = love.timer and love.timer.getTime and love.timer.getTime() or 0
  if eased.rain == nil or not eased.at or now - eased.at > 1 then
    eased.rain = target
  else
    eased.rain = VoxelClouds.ease(eased.rain, target, now - eased.at)
  end
  eased.at = now
  sky.rain = eased.rain
  return VoxelClouds.look(sky)
end

-- This frame's cloud colours and cover (light, dark, cover), for the
-- summit's sea of clouds (compat/VoxelSummit.lua).
function VoxelClouds.frameLook(V) return frameLook(V) end

local function sendCommon(sh, V)
  local light, dark, cover = frameLook(V)
  local function send(n, ...) pcall(sh.send, sh, n, ...) end
  local t = love.timer and love.timer.getTime and love.timer.getTime() or 0
  send("cloudOn", 1)
  send("cloudCover", cover)
  send("cloudWind", VoxelClouds.wind(t))
  send("cloudLight", light)
  send("cloudDark", dark)
  send("cloudScale", VoxelClouds.SCALE)
end

function VoxelClouds.installWater(V)
  local Water = V.require("Water")
  if not (Water and Water._source and Water.shader and Water.begin) then return false end
  local slope = Water.WAVE_SLOPE
  VoxelClouds.slope = slope
  local shaders = {}      -- grid -> shader; false = the mod's own
  local orig = Water.shader
  Water.shader = function(grid)
    if not VoxelClouds.enabled() then return orig(grid) end
    grid = grid and true or false
    if shaders[grid] == nil then
      shaders[grid] = false
      local src = VoxelClouds.patchWater(Water._source(grid))
      if not src then
        say("voxel clouds: the water shader's source is not the one expected; the mod's own water")
      elseif love.graphics and love.graphics.newShader then
        local ok, sh = pcall(love.graphics.newShader, src)
        if not ok then
          local bare = VoxelClouds.patchWater(Water._source(grid, true))
          if bare then
            local ok2, sh2 = pcall(love.graphics.newShader, bare)
            if ok2 then ok, sh = ok2, sh2 end
          end
        end
        if ok and sh then shaders[grid] = sh
        else say("voxel clouds: the water shader did not compile: %s", tostring(sh)) end
      end
    end
    return shaders[grid] or orig(grid)
  end
  local invalidate = Water.invalidate
  Water.invalidate = function(...)
    for k, sh in pairs(shaders) do
      if sh and sh.release then pcall(sh.release, sh) end
      shaders[k] = nil
    end
    return invalidate(...)
  end
  local begin = Water.begin
  Water.begin = function(ctx, ...)
    local on = VoxelClouds.enabled()
    -- decision 4: no streaks with the clouds; the mod's own slope without
    Water.WAVE_SLOPE = on and 0 or slope
    local ok = begin(ctx, ...)
    if ok and on then
      local sh = love.graphics.getShader()
      if sh then
        sendCommon(sh, V)
        pcall(sh.send, sh, "cloudLayerH", VoxelClouds.WATER_H)
        pcall(sh.send, sh, "cloudStrength", VoxelClouds.WATER_STRENGTH)
        -- indoors and in caves there is no sky to reflect
        if not (ctx and ctx.skyEdge and ctx.skyEdge > 0) then pcall(sh.send, sh, "cloudOn", 0) end
      end
    end
    return ok
  end
  return true
end

local rayShader

-- The clouds over a skybox painted through a ray fan.
function VoxelClouds.paintRay(V, w, h, cell, body, ray)
  local Sky = V.require("Sky")
  local Voxel3D = V.require("Voxel3D")
  local eye = Voxel3D.eye
  if not (eye and ray.base and ray.du and ray.dv) then return end
  if rayShader == nil then
    local ok, sh = pcall(love.graphics.newShader, SKY_RAY_SRC)
    rayShader = ok and sh or false
    if not ok then say("voxel clouds: the skybox shader did not compile: %s", tostring(sh)) end
  end
  if not rayShader then return end
  local g = love.graphics
  local prev = g.getShader()
  local cmp, write = g.getDepthMode()
  g.setDepthMode("always", false)
  local bm, ba = g.getBlendMode()
  g.setBlendMode("alpha")
  cell = math.max(1, math.floor((cell or 1) + 0.5))
  local sh = rayShader
  sendCommon(sh, V)
  local function send(n, ...) pcall(sh.send, sh, n, ...) end
  send("rayBase", ray.base)
  send("rayDu", ray.du)
  send("rayDv", ray.dv)
  send("invSize", { 1 / w, 1 / h })
  local perPx = VoxelClouds.rayAngle(ray, 0.5, 0, 0.5, 1) / h
  send("cellAng", math.max(1e-4, perPx * cell))
  send("eyePos", { eye[1], eye[2], eye[3] })
  send("layerH", VoxelClouds.SKY_H)
  local ring = { 0, 1, 0, 0 }
  if body and body.dx then
    local l = math.sqrt(body.dx ^ 2 + body.dy ^ 2 + body.dz ^ 2)
    local rpx = 0
    if Sky.discRadius then
      local ok, rr = pcall(Sky.discRadius, h, cell, body)
      rpx = ok and rr or 0
    end
    if l > 1e-9 then
      ring = { body.dx / l, body.dy / l, body.dz / l, math.max(rpx * perPx * 1.6, 4 * perPx * cell) }
    end
  end
  send("bodyDirAng", ring)
  g.setShader(sh)
  g.setColor(1, 1, 1, 1)
  g.rectangle("fill", 0, 0, w, h)
  g.setShader(prev)
  g.setBlendMode(bm, ba)
  g.setDepthMode(cmp or "always", write or false)
end

VoxelClouds.sendCommon = function(sh, V) return sendCommon(sh, V) end

function VoxelClouds.installSky(V)
  local Sky = V.require("Sky")
  local Voxel3D = V.require("Voxel3D")
  if not (Sky and Sky.paint and Sky.region and Voxel3D) then return false end
  local shader
  local paint = Sky.paint
  Sky.paint = function(w, h, sky, horizonY, cell, body, top, axis, ray)
    local done = paint(w, h, sky, horizonY, cell, body, top, axis, ray)
    -- a rolled VR eye (axis) keeps its plain sky
    if not done or axis or not VoxelClouds.enabled() then return done end
    if ray then
      VoxelClouds.paintRay(V, w, h, cell, body, ray)
      return done
    end
    local edge = Sky.region(h, horizonY)
    local vp, eye = Voxel3D.vp, Voxel3D.eye
    if not (edge and vp and eye) then return done end
    local inv = VoxelClouds.invert(vp)
    if not inv then return done end
    if shader == nil then
      local ok, sh = pcall(love.graphics.newShader, SKY_SRC)
      shader = ok and sh or false
      if not ok then say("voxel clouds: the sky shader did not compile: %s", tostring(sh)) end
    end
    if not shader then return done end
    local g = love.graphics
    local prev = g.getShader()
    local cmp, write = g.getDepthMode()
    g.setDepthMode("always", false)
    local bm, ba = g.getBlendMode()
    g.setBlendMode("alpha")
    cell = math.max(1, math.floor((cell or 1) + 0.5))
    sendCommon(shader, V)
    local function send(n, ...) pcall(shader.send, shader, n, ...) end
    send("invVP", "row", inv)
    send("eyePos", { eye[1], eye[2], eye[3] })
    send("screenSize", { w, h })
    send("cell", cell)
    send("edge", edge)
    send("layerH", VoxelClouds.SKY_H)
    local r = 0
    if body and body.x and Sky.discRadius then
      local ok, rr = pcall(Sky.discRadius, h, cell, body)
      r = ok and rr and rr * 1.6 or 0
    end
    send("bodyPos", { body and body.x or 0, body and body.y or 0, r })
    g.setShader(shader)
    g.setColor(1, 1, 1, 1)
    g.rectangle("fill", 0, 0, w, math.min(h, math.ceil(edge)))
    g.setShader(prev)
    g.setBlendMode(bm, ba)
    g.setDepthMode(cmp or "always", write or false)
    return done
  end
  local invalidate = Sky.invalidate
  if invalidate then
    Sky.invalidate = function(...)
      if shader and shader.release then pcall(shader.release, shader) end
      if rayShader and rayShader.release then pcall(rayShader.release, rayShader) end
      shader, rayShader = nil, nil
      return invalidate(...)
    end
  end
  return true
end

function VoxelClouds.install(V, Options, Log)
  state.Options, state.Log = Options, Log
  local okW, eW = pcall(VoxelClouds.installWater, V)
  local okS, eS = pcall(VoxelClouds.installSky, V)
  if not (okW and okS) then say("voxel clouds: %s %s", tostring(eW), tostring(eS)) end
end

return VoxelClouds
