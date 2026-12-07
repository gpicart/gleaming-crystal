-- Full-screen move effects in 3D battles (docs/dev/voxel-screen-effects-plan.md).
--
-- A Gen 2 move animation moves and recolours the WHOLE Game Boy screen
-- through its background registers: a scroll (`bg.scx`, `bg.scy`: the
-- screen shakes) and a palette byte (`bg.bgp`: the screen flashes).
-- WHIRLPOOL and PSYCHIC also give every scanline of the field its own
-- scroll (a wave over rows $00-$5e or $5f: Water Pulse, Psychic, PR 2).
-- Polished's Dazzling Gleam also loads one custom palette into all eight BG
-- slots (Play.wholeBgTint: the screen turns pink).  In 2D the engine's
-- BattleAnimView.present puts the whole battle panel through them.  In a
-- battle Gmarc's voxel mod stages in 3D, `present` is called once per side
-- with only that side's picture (GoldBattle's sideTexture), so the
-- registers acted inside each Pokemon's card and the field got nothing.
--
-- The cart puts the 3D picture on the window itself while a frame has such
-- an effect: the mod's GoldBattle.render is wrapped to know which battle
-- is being drawn, and its CanvasOrientation.draw to draw the finished 3D
-- canvas through a shader of the cart's (offset, wave bands, flash, tint).  The cards
-- are drawn without the whole-screen part meanwhile (a wrap of the
-- engine's BattleAnimView.present hands them a runner with a filtered
-- `bg`), so a Pokemon never moves twice.  The HUD and the text box are
-- drawn after the 3D picture and stay still.  No change to the mod or the
-- engine; with the mod's functions not as expected, or a shader that does
-- not compile, nothing changes (one log line).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local VoxelScreenFx = {}

-- rBGP at rest: %11100100.
VoxelScreenFx.IDENTITY = 0xe4
-- Decision 2: a full flash of a whole monitor is much harsher than of a
-- 160 by 144 panel; the strongest flash stops at this much.
VoxelScreenFx.FLASH_MAX = 0.7
-- How much of the 3D picture takes the custom palette's colours.
VoxelScreenFx.TINT_MAX = 0.7

local function signed(value)
  value = (value or 0) % 256
  return value < 0x80 and value or value - 256
end

-- The shade an rBGP byte gives colour `index` (0 to 3).
function VoxelScreenFx.shade(byte, index)
  return math.floor(byte / (4 ^ index)) % 4
end

-- What a palette byte does to the whole picture: nil at rest, else
-- { kind = "invert" | "white" | "black", strength = 0..FLASH_MAX }.
-- A byte that puts colour 0 darker than colour 3 is an inversion (FLASH_INVERTED's
-- %00011011, CYCLE_BGPALS_INVERTED's three), by how far apart the two ends
-- land; any other byte darkens or lightens by its mean shade against the
-- identity (the engine's BattleAnimView.palVeil: FLASH_WHITE's $00 is
-- full white, BLACK_HUES' steps darken, WHITE_HUES' lighten).
function VoxelScreenFx.flash(byte)
  if byte == nil or byte == VoxelScreenFx.IDENTITY then return nil end
  local s0, s3 = VoxelScreenFx.shade(byte, 0), VoxelScreenFx.shade(byte, 3)
  if s0 > s3 then
    return { kind = "invert", strength = (s0 - s3) / 3 * VoxelScreenFx.FLASH_MAX }
  end
  local sum = 0
  for index = 0, 3 do sum = sum + VoxelScreenFx.shade(byte, index) end
  local veil = (sum - 6) / 6
  if veil == 0 then return nil end
  return { kind = veil > 0 and "black" or "white", strength = math.abs(veil) * VoxelScreenFx.FLASH_MAX }
end

-- What the animation `runner` does to the whole screen this frame, or nil
-- (most frames of most moves).  Love-free.  `tintOf(runner)` answers the
-- whole-background custom palette (Play.wholeBgTint), four { r, g, b }
-- from colour 0 (lightest) to 3.  The answer:
--   dx, dy  where the picture moves, in GB pixels (-SCX, -SCY: the
--           engine's present draws the panel that way)
--   flash   VoxelScreenFx.flash of rBGP
--   tint    the custom palette
--   rows    a whole-screen wave (PR 2): [0..143] = { dx, dy } per GB
--           scanline, on top of dx and dy, from `scanlines` (the engine's
--           BattleAnimView.scanlines, which a test may replace)
--   cycling "rotate" or "rest" while CYCLE_BGPALS_INVERTED runs
--           (VoxelScreenFx.cycling): the picture takes no flash; the cards
--           keep the real rBGP for a move in VoxelScreenFx.ROTATE, else rBGP
--           at rest
function VoxelScreenFx.read(runner, tintOf, scanlines)
  local bg = type(runner) == "table" and runner.bg
  if type(bg) ~= "table" then return nil end
  local dx, dy = -signed(bg.scx), -signed(bg.scy)
  local cycling = VoxelScreenFx.cycling(bg)
  local flash = not cycling and VoxelScreenFx.flash(bg.bgp) or nil
  local tint = tintOf and tintOf(runner) or nil
  local rows = scanlines and VoxelScreenFx.rows(bg, scanlines) or nil
  if dx == 0 and dy == 0 and not flash and not tint and not rows and not cycling then return nil end
  if cycling then cycling = VoxelScreenFx.ROTATE[tostring(runner.animId)] and "rotate" or "rest" end
  return { dx = dx, dy = dy, flash = flash, tint = tint, rows = rows, cycling = cycling or nil }
end

-- CYCLE_BGPALS_INVERTED (Confuse Ray, Psybeam, Psystrike, Outrage,
-- Moonblast, Flare Blitz, Brave Bird) rotates rBGP through three bytes that
-- all put colour 0 at black: on the Game Boy the white field turns black
-- and stays so while the Pokemon's colours rotate.  Read as flashes, the
-- three gave the whole 3D picture a strobe of full, two-thirds and
-- one-third inversions, cards and the effects' billboard included (the
-- yellow lights came out navy; gpicart's playtest, 2026-11-25).  In 3D the
-- field stays as it is.  Without the Game Boy's black field, the Pokemon's
-- rotating colours hid the white and pink hits drawn over them (Moonblast's
-- glimmers on a white Quilava, gpicart's playtest, 2026-11-25), so the
-- cards keep their colours at rest, except for the moves in ROTATE, where
-- the rotation is the effect itself and nothing lands on the pic.
VoxelScreenFx.CYCLING = "BATTLE_BG_EFFECT_CYCLE_BGPALS_INVERTED"
VoxelScreenFx.ROTATE = { CONFUSE_RAY = true }
function VoxelScreenFx.cycling(bg)
  local effects = type(bg) == "table" and bg.effects
  if type(effects) ~= "table" then return false end
  for _, st in pairs(effects) do
    if type(st) == "table" and st.func == VoxelScreenFx.CYCLING then return true end
  end
  return false
end

-- The scanline window covers the whole battle field (WHIRLPOOL's $00-$5e,
-- PSYCHIC's $00-$5f, SURF's when it is aimed at the whole screen), not one
-- battler's rows (setLCDStatCustoms1/2: $2f-$5e or $00-$36).
VoxelScreenFx.WHOLE_END = 0x5e
function VoxelScreenFx.wholeWindow(bg)
  return (bg.lcdc == "SCX" or bg.lcdc == "SCY") and (bg.lyStart or 0) == 0
    and (bg.lyEnd or 0) >= VoxelScreenFx.WHOLE_END
end

-- Each scanline's own move, without the whole-screen scroll (dx, dy carry
-- that), or nil when no row moves.  A row the window blanks ($90) keeps
-- its place.
function VoxelScreenFx.rows(bg, scanlines)
  if not VoxelScreenFx.wholeWindow(bg) then return nil end
  local scy = signed(bg.scy)
  local rows, any = {}, false
  for row = 0, 143 do rows[row] = { 0, 0 } end
  for _, line in ipairs(scanlines(bg)) do
    local rdx, rdy = line.dx or 0, -((line.src or line.dest) - line.dest - scy)
    if line.dest >= 0 and line.dest <= 143 then
      rows[line.dest] = { rdx, rdy }
      if rdx ~= 0 or rdy ~= 0 then any = true end
    end
  end
  return any and rows or nil
end

-- The runner the cards are drawn with while the 3D picture takes `fx`:
-- the same runner seen through a `bg` with no scroll and rBGP at rest (the
-- real one while CYCLE_BGPALS_INVERTED runs for a move in ROTATE), and
-- no whole-background palette when the picture takes the tint.  The
-- runner itself is untouched (the animation's logic and the 2D path read
-- the real registers).
function VoxelScreenFx.cardRunner(runner, fx)
  if not fx or type(runner) ~= "table" or type(runner.bg) ~= "table" then return runner end
  local bgp = fx.cycling == "rotate" and runner.bg.bgp or VoxelScreenFx.IDENTITY
  local bg = setmetatable({ scx = 0, scy = 0, bgp = bgp }, { __index = runner.bg })
  -- A whole-screen wave is the picture's; the cards drop the window.
  if fx.rows then bg.lcdc = false end
  local view = { bg = bg }
  if fx.tint then view.bgPals = false end
  return setmetatable(view, { __index = runner })
end

-- The uniforms for `fx`, in the units the shader takes.  `scale` is one
-- GB pixel in window pixels (Chrome.fitScale), `winW`/`winH` the window;
-- `mirrored` is the mod's CanvasOrientation.mirrors() (the canvas is drawn
-- upside down, so a move down is a move up in texture space).
-- `panelY` is the top of the GB panel in the window (Chrome.fitOrigin):
-- scanline r is the band panelY + r * scale.
function VoxelScreenFx.uniforms(fx, scale, winW, winH, mirrored, panelY)
  local u = { offset = { 0, 0 }, invert = 0, veil = 0, tintAmount = 0,
    ramp = { { 1, 1, 1 }, { 1, 1, 1 }, { 1, 1, 1 }, { 1, 1, 1 } },
    waves = 0, panel = { 0, 1 }, rowScale = { 0, 0 }, mirrored = mirrored and 1 or 0 }
  if winW and winW > 0 and winH and winH > 0 then
    local oy = fx.dy * scale / winH
    u.offset = { fx.dx * scale / winW, mirrored and -oy or oy }
    if fx.rows then
      u.waves = 1
      u.panel = { (panelY or 0) / winH, 144 * scale / winH }
      u.rowScale = { scale / winW, (mirrored and -scale or scale) / winH }
    end
  end
  local f = fx.flash
  if f and f.kind == "invert" then u.invert = f.strength
  elseif f and f.kind == "white" then u.veil = -f.strength
  elseif f and f.kind == "black" then u.veil = f.strength end
  if fx.tint then
    u.tintAmount = VoxelScreenFx.TINT_MAX
    for i = 1, 4 do
      local c = fx.tint[i] or fx.tint[#fx.tint] or { 255, 255, 255 }
      u.ramp[i] = { (c[1] or 0) / 255, (c[2] or 0) / 255, (c[3] or 0) / 255 }
    end
  end
  return u
end

-- With a wave, each GB scanline's band of the picture moves by its row's
-- own offset too (decision 4: bands, not a smooth sine), read from a 144
-- by 1 texture (red = dx + 128, green = dy + 128).
-- The picture's texel `offset` away (clamped: a shake repeats the border
-- pixel rather than showing a bar, decision 6), then the inversion, the
-- fade (veil > 0 towards black, < 0 towards white) and the custom palette
-- as a gradient map from colour 0 (light) to 3.  The canvas holds
-- premultiplied colour.
VoxelScreenFx.SHADER = [[
extern vec2 offset;
extern float invert;
extern float veil;
extern float tintAmount;
extern vec3 ramp[4];
extern float waves;
extern Image rows;
extern vec2 panel;
extern vec2 rowScale;
extern float mirrored;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
  vec2 off = offset;
  if (waves > 0.0) {
    float y = mirrored > 0.0 ? 1.0 - tc.y : tc.y;
    float v = (y - panel.x) / panel.y;
    if (v >= 0.0 && v < 1.0) {
      vec4 r = Texel(rows, vec2((floor(v * 144.0) + 0.5) / 144.0, 0.5));
      off += vec2(floor(r.r * 255.0 + 0.5) - 128.0, floor(r.g * 255.0 + 0.5) - 128.0) * rowScale;
    }
  }
  vec4 c = Texel(tex, clamp(tc - off, vec2(0.0), vec2(1.0)));
  vec3 rgb = c.rgb;
  rgb = mix(rgb, vec3(c.a) - rgb, invert);
  if (veil > 0.0) { rgb = rgb * (1.0 - veil); }
  else { rgb = mix(rgb, vec3(c.a), -veil); }
  if (tintAmount > 0.0) {
    vec3 plain = c.a > 0.0 ? rgb / c.a : rgb;
    float lum = dot(plain, vec3(0.299, 0.587, 0.114));
    float t = clamp((1.0 - lum) * 3.0, 0.0, 3.0);
    vec3 g;
    if (t < 1.0) { g = mix(ramp[0], ramp[1], t); }
    else if (t < 2.0) { g = mix(ramp[1], ramp[2], t - 1.0); }
    else { g = mix(ramp[2], ramp[3], t - 2.0); }
    rgb = mix(rgb, g * c.a, tintAmount);
  }
  return vec4(rgb, c.a) * color;
}
]]

VoxelScreenFx.state = { frames = 0, cardFrames = 0 }

local shader
local function getShader(Log)
  if shader ~= nil then return shader or nil end
  local ok, made = pcall(love.graphics.newShader, VoxelScreenFx.SHADER)
  if ok then shader = made
  else
    shader = false
    if Log then Log.say("voxel: full-screen move effects off (the shader: %s)", tostring(made)) end
  end
  return shader or nil
end

-- The 144 by 1 row texture, refilled on frames with a wave.
local rowData, rowImage
local function rowsImage(rows)
  local G = love.graphics
  if not rowData then
    rowData = love.image.newImageData(144, 1, "rgba8")
  end
  for row = 0, 143 do
    local r = rows and rows[row] or { 0, 0 }
    local function byte(v) return math.max(0, math.min(255, (v or 0) + 128)) / 255 end
    rowData:setPixel(row, 0, byte(r[1]), byte(r[2]), 0, 1)
  end
  if rowImage then rowImage:replacePixels(rowData)
  else
    rowImage = G.newImage(rowData)
    rowImage:setFilter("nearest", "nearest")
  end
  return rowImage
end
VoxelScreenFx.rowsImage = rowsImage

local function send(s, u, rows)
  s:send("waves", u.waves)
  if u.waves > 0 then
    s:send("rows", rowsImage(rows))
    s:send("panel", u.panel)
    s:send("rowScale", u.rowScale)
    s:send("mirrored", u.mirrored)
  end
  s:send("offset", u.offset)
  s:send("invert", u.invert)
  s:send("veil", u.veil)
  s:send("tintAmount", u.tintAmount)
  s:send("ramp", u.ramp[1], u.ramp[2], u.ramp[3], u.ramp[4])
end

-- `V` is the mod's library (V.require); `on()` says whether FIELD FX is
-- on; `tintOf` is Play.wholeBgTint; `BattleAnimView`, `Chrome` the
-- engine's (a test gives its own).  Returns true when installed.
function VoxelScreenFx.install(V, on, tintOf, Log, BattleAnimView, Chrome)
  local okB, GoldBattle = pcall(V.require, "GoldBattle")
  local okO, Orientation = pcall(V.require, "CanvasOrientation")
  if not (okB and okO and type(GoldBattle) == "table" and type(Orientation) == "table"
      and type(GoldBattle.render) == "function" and type(Orientation.draw) == "function") then
    if Log then Log.say("voxel: full-screen move effects off (the mod's GoldBattle or CanvasOrientation changed)") end
    return false
  end
  if GoldBattle.cartScreenFx then return false end
  GoldBattle.cartScreenFx = true
  BattleAnimView = BattleAnimView or require("src.ui.gen2.BattleAnimView")
  Chrome = Chrome or require("src.ui.gen2.Chrome")
  local state = VoxelScreenFx.state

  local render = GoldBattle.render
  GoldBattle.render = function(s, winW, winH, ...)
    local fx
    if on() and getShader(Log) then
      local okRead, read = pcall(VoxelScreenFx.read, s and s.anim, tintOf, BattleAnimView.scanlines)
      fx = okRead and read or nil
    end
    local before = state.frame
    state.frame = fx and { fx = fx, winW = winW, winH = winH } or nil
    local ok, a, b = pcall(render, s, winW, winH, ...)
    state.frame = before
    if not ok then error(a, 0) end
    return a, b
  end

  local draw = Orientation.draw
  Orientation.draw = function(canvas, x, y, sx, sy, ...)
    local frame = state.frame
    local G = love.graphics
    local s = frame and getShader(Log)
    if not s then return draw(canvas, x, y, sx, sy, ...) end
    state.frame = nil  -- the 3D picture only: one draw per battle frame
    local mirrored = type(Orientation.mirrors) == "function" and Orientation.mirrors() or false
    local okScale, scale = pcall(Chrome.fitScale, frame.winW, frame.winH)
    scale = okScale and scale or 1
    local okOrigin, _, panelY = pcall(Chrome.fitOrigin, frame.winW, frame.winH, scale)
    local u = VoxelScreenFx.uniforms(frame.fx, scale, frame.winW, frame.winH, mirrored,
      okOrigin and panelY or 0)
    local previous = G.getShader()
    local ok, err = pcall(function()
      send(s, u, frame.fx.rows)
      G.setShader(s)
      draw(canvas, x, y, sx, sy)
    end)
    G.setShader(previous)
    if not ok then error(err, 0) end
    state.frames = state.frames + 1
    state.last = frame.fx
  end

  local present = Patch.original(BattleAnimView, "present")
  Patch.wrap(BattleAnimView, "present", function(self, runner, ...)
    local frame = state.frame
    if frame and runner then
      state.cardFrames = state.cardFrames + 1
      return present(self, VoxelScreenFx.cardRunner(runner, frame.fx), ...)
    end
    return present(self, runner, ...)
  end)
  if Log then Log.say("voxel: full-screen move effects on the 3D picture (FIELD FX)") end
  return true
end

return VoxelScreenFx
