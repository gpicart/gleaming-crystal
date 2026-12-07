-- Mt. Silver's summit in the open air, for Gmarc's Gen 2 Voxel Mod
-- (docs/dev/mt-silver-epic-plan.md, PR 2).
--
-- Red's room is a cave map: the mod drew it under no sky, its void a black
-- plane at the floor's height.  Here, in 3D only:
--
--   * the sky: the mod asks Map.isOutdoor(def) for the sky, the hour's light
--     and the shadows.  The map record is not marked outdoor (the engine
--     reads the record for its own rules); the answer is given for these
--     maps alone, to whoever asks.  No engine code asks Gold's
--     Map.isOutdoor (it decides with Map.isOutside), only the mod does.
--   * the sea of clouds: the void's cells (block 0) are not drawn, and under
--     the frame, where the sky is not, a plane far below the summit is
--     painted with the clouds' own field (compat/VoxelClouds.lua), so the
--     sea drifts with the sky's clouds.
--   * snow, falling over the frame.
--
-- The CLOUDS option off keeps the sky but gives a plain haze for the sea
-- and no snow.  2D is untouched: Polished's room and its colours.
local VoxelSummit = {}

local top = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".")
local Patch = require(top .. ".Patch")

-- Map id -> { sea = px under height 0 to the cloud sea, snow = flakes per
-- 10,000 screen pixels }.
VoxelSummit.MAPS = {
  SILVER_CAVE_ROOM_3 = { sea = 260, snow = 3 },
  -- the battlefield of Red's, Cap's and Laser's battles (GymFieldData)
  CART_GYM_FIELD_SILVER = { sea = 260, snow = 3 },
}
VoxelSummit.SEA_SCALE = 2.2     -- the sea's clouds, this much bigger than the sky's
VoxelSummit.SEA_COVER = 0.9     -- 0..1: how much of the sea is cloud
VoxelSummit.force = {}          -- drivers: off (true)

local state = { current = nil, Options = nil }

function VoxelSummit.of(id) return type(id) == "string" and VoxelSummit.MAPS[id] or nil end

-- The summit the frame being drawn shows (its map id), or nil.
function VoxelSummit.current() return state.current end

local function idOf(map)
  return map and (map.id or (map.def and map.def.id)) or nil
end

-- The CLOUDS option: the sea's clouds and the snow.
function VoxelSummit.weather()
  if VoxelSummit.force.off then return false end
  local Options = state.Options
  return not (Options and Options.current and Options.current("clouds") == false)
end

-- Whether the cell under tile (tx, ty) of `map` is the summit's void (or
-- past its edge).
function VoxelSummit.isVoid(map, tx, ty)
  local def = map and map.def
  if not (def and def.blocks and VoxelSummit.of(idOf(map))) then return false end
  local w, h = def.width or 0, def.height or 0
  local bx, by = math.floor(tx / 4), math.floor(ty / 4)
  -- past the map's edge: the border's void, open air too
  if bx < 0 or by < 0 or bx >= w or by >= h then return true end
  return def.blocks[by * w + bx + 1] == 0
end

-- The flakes: deterministic per index, in 0..1 of the frame, drifting.
-- Returns x, y (0..1) and a size (1 or 2 world pixels) for flake i at time t.
function VoxelSummit.flake(i, t)
  local function r(k) local v = math.sin(i * 12.9898 + k * 78.233) * 43758.5453; return v - math.floor(v) end
  local speed = 0.05 + r(1) * 0.07          -- frames per second, falling
  local x = r(2) + 0.015 * math.sin(t * (0.6 + r(3)) + r(4) * 6.283) - t * 0.012
  local y = r(5) + t * speed
  return x - math.floor(x), y - math.floor(y), (r(6) < 0.25) and 2 or 1
end

local SEA_SRC = [[
uniform mat4 invVP;
uniform vec3 eyePos;
uniform vec2 screenSize;
uniform float cell;
uniform float seaY;
uniform float seaScale;
uniform vec3 haze;

vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
  vec2 cc = (floor(sc / cell) + 0.5) * cell;
  float parity = mod(floor(sc.x / cell) + floor(sc.y / cell), 2.0);
  vec2 ndc = vec2(cc.x / screenSize.x * 2.0 - 1.0, cc.y / screenSize.y * 2.0 - 1.0);
  vec4 a = invVP * vec4(ndc, -1.0, 1.0);
  vec4 b = invVP * vec4(ndc, 1.0, 1.0);
  vec3 d = normalize(b.xyz / b.w - a.xyz / a.w);
  if (d.y > -0.005) discard;
  vec2 p = eyePos.xz + d.xz / (-d.y) * (eyePos.y - seaY);
  float fade = clamp(-d.y / 0.25, 0.0, 1.0);
  if (cloudOn < 0.5) return vec4(haze, 1.0);
  vec3 gap = mix(cloudDark, haze, 0.45);
  vec2 down = normalize(d.xz + vec2(1e-4, 0.0));
  vec3 c = cloudOver(gap, p / seaScale, down, parity, 1.0);
  return vec4(mix(haze, c, 0.35 + 0.65 * fade), 1.0);
}
]]

local seaShader

-- The sea of clouds under the frame (V: the mod's lib).  Called right after
-- the sky is painted, before the scene, with no depth written: the summit's
-- rock covers it wherever it stands.
function VoxelSummit.paintSea(V, w, h, cell)
  local spec = VoxelSummit.of(state.current)
  if not spec then return end
  local Voxel3D = V.require("Voxel3D")
  local Clouds = require(top .. ".compat.VoxelClouds")
  local vp, eye = Voxel3D.vp, Voxel3D.eye
  if not (vp and eye) then return end
  local inv = Clouds.invert(vp)
  if not inv then return end
  if seaShader == nil then
    local ok, sh = pcall(love.graphics.newShader, Clouds.GLSL .. SEA_SRC)
    seaShader = ok and sh or false
    if not ok and state.Log then state.Log.say("voxel summit: the sea shader did not compile: %s", tostring(sh)) end
  end
  if not seaShader then return end
  local g = love.graphics
  local prev = g.getShader()
  local cmp, write = g.getDepthMode()
  g.setDepthMode("always", false)
  local bm, ba = g.getBlendMode()
  g.setBlendMode("alpha")
  local sh = seaShader
  local function send(n, ...) pcall(sh.send, sh, n, ...) end
  Clouds.sendCommon(sh, V)
  if not VoxelSummit.weather() then send("cloudOn", 0) end
  send("cloudCover", VoxelSummit.SEA_COVER)
  local Sky = V.require("Sky")
  local bands = Sky and Sky.bands and Sky.bands()
  local hz = bands and bands[#bands] or { 0.75, 0.82, 0.92 }
  send("haze", { hz[1], hz[2], hz[3] })
  send("invVP", "row", inv)
  send("eyePos", { eye[1], eye[2], eye[3] })
  send("screenSize", { w, h })
  send("cell", math.max(1, math.floor((cell or 1) + 0.5)))
  send("seaY", -spec.sea)
  send("seaScale", VoxelSummit.SEA_SCALE)
  g.setShader(sh)
  g.setColor(1, 1, 1, 1)
  g.rectangle("fill", 0, 0, w, h)
  g.setShader(prev)
  g.setBlendMode(bm, ba)
  g.setDepthMode(cmp or "always", write or false)
end

-- Snow over the finished frame (the scene's canvas still bound).
function VoxelSummit.paintSnow(V)
  local spec = VoxelSummit.of(state.current)
  if not (spec and spec.snow and VoxelSummit.weather()) then return end
  local Voxel3D = V.require("Voxel3D")
  local ok, w, h = pcall(Voxel3D.size)
  if not (ok and w and h) then return end
  -- a flake is a screen pixel of the Game Boy's (h / 144) at most: the
  -- battle's close camera makes a world pixel far bigger than that
  local cell = math.max(1, math.floor(math.min(Voxel3D.cell or 1, h / 144) + 0.5))
  local t = love.timer and love.timer.getTime and love.timer.getTime() or 0
  if VoxelSummit.force.time then t = VoxelSummit.force.time end
  local Clouds = require(top .. ".compat.VoxelClouds")
  local okL, light = pcall(Clouds.frameLook, V)
  local c = okL and type(light) == "table" and light or { 1, 1, 1 }
  local g = love.graphics
  g.setShader()
  g.setDepthMode()
  g.setBlendMode("alpha")
  g.setColor(math.min(1, c[1] + 0.1), math.min(1, c[2] + 0.1), math.min(1, c[3] + 0.1), 0.95)
  local n = math.floor(w * h / 10000 * spec.snow)
  for i = 1, n do
    local x, y, s = VoxelSummit.flake(i, t)
    local px = math.floor(x * w / cell) * cell
    local py = math.floor(y * h / cell) * cell
    g.rectangle("fill", px, py, cell * s, cell * s)
  end
  g.setColor(1, 1, 1, 1)
end

function VoxelSummit.install(V, Options, Log)
  state.Options, state.Log = Options, Log
  -- the sky's question, answered for the summits
  local GMap = require("src.world.gen2.Map")
  if not state.mapWrapped then
    state.mapWrapped = true
    local isOutdoor = Patch.original(GMap, "isOutdoor")
    Patch.wrap(GMap, "isOutdoor", function(def, ...)
      if type(def) == "table" and VoxelSummit.of(def.id) then return true end
      return isOutdoor(def, ...)
    end)
  end
  -- which map the frame shows: the overworld's and a battle's
  local VoxelScene = V.require("VoxelScene")
  if VoxelScene and type(VoxelScene.render) == "function" and not VoxelScene.cartSummit then
    VoxelScene.cartSummit = true
    local render = VoxelScene.render
    VoxelScene.render = function(st, ...)
      local was = state.current
      state.current = idOf(st and st.map)
      local function done(...) state.current = was; return ... end
      return done(render(st, ...))
    end
  end
  local okB, BattleScene = pcall(V.require, "BattleScene")
  if okB and type(BattleScene) == "table" and type(BattleScene.render) == "function" and not BattleScene.cartSummit then
    BattleScene.cartSummit = true
    local render = BattleScene.render
    BattleScene.render = function(st, arena, ...)
      local was = state.current
      state.current = idOf((arena and arena.map) or (st and st.map))
      local function done(...) state.current = was; return ... end
      return done(render(st, arena, ...))
    end
  end
  -- the void's cells are not drawn
  local TileShape = V.require("TileShape")
  if TileShape and type(TileShape.at) == "function" and not TileShape.cartSummit then
    TileShape.cartSummit = true
    local at = TileShape.at
    TileShape.at = function(map, shapes, tile, tx, ty)
      if VoxelSummit.isVoid(map, tx, ty) then return nil end
      return at(map, shapes, tile, tx, ty)
    end
  end
  -- the sea under the sky, the snow over the scene
  local Sky = V.require("Sky")
  if Sky and type(Sky.paint) == "function" and not Sky.cartSummit then
    Sky.cartSummit = true
    local paint = Sky.paint
    Sky.paint = function(w, h, sky, horizonY, cell, body, top_, axis, ray)
      local done = paint(w, h, sky, horizonY, cell, body, top_, axis, ray)
      if state.current and not axis and not ray then pcall(VoxelSummit.paintSea, V, w, h, cell) end
      return done
    end
  end
  local Voxel3D = V.require("Voxel3D")
  if Voxel3D and type(Voxel3D.endScene) == "function" and not Voxel3D.cartSummit then
    Voxel3D.cartSummit = true
    local endScene = Voxel3D.endScene
    Voxel3D.endScene = function(...)
      if state.current and love.graphics.getCanvas() then pcall(VoxelSummit.paintSnow, V) end
      return endScene(...)
    end
  end
  return true
end

return VoxelSummit
