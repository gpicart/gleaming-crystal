-- Full-screen move effects in 3D (cart/runtime/compat/VoxelScreenFx.lua,
-- docs/dev/voxel-screen-effects-plan.md): what a frame's registers do to
-- the whole picture, the filtered runner the cards get, the uniforms, and
-- the wraps of the mod's draw with their fall back.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Fx = dofile("cart/runtime/compat/VoxelScreenFx.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end
local function near(a, b, label) eq(math.abs(a - b) < 1e-6, true, label .. (" (%s ~ %s)"):format(a, b)) end

-- dc(c3, c2, c1, c0) as BgEffects builds it.
local function dc(a, b, c, d) return a * 64 + b * 16 + c * 4 + d end
local function bg(t)
  local r = { scx = 0, scy = 0, bgp = 0xe4, lyStart = 0, lyEnd = 0, lyBackup = {} }
  for k, v in pairs(t or {}) do r[k] = v end
  return r
end
local M = Fx.FLASH_MAX

-- flash
eq(dc(3, 2, 1, 0), Fx.IDENTITY, "dc builds the identity")
eq(Fx.flash(0xe4), nil, "rBGP at rest: nothing")
eq(Fx.flash(nil), nil, "no byte: nothing")
local f = Fx.flash(dc(0, 1, 2, 3))
eq(f.kind, "invert", "FLASH_INVERTED's byte inverts")
near(f.strength, M, "a full inversion at the softened maximum")
f = Fx.flash(dc(0, 0, 0, 0))
eq(f.kind, "white", "FLASH_WHITE's $00 goes white")
near(f.strength, M, "all the way (softened)")
f = Fx.flash(0xff)
eq(f.kind, "black", "$ff goes black")
f = Fx.flash(dc(3, 2, 0, 0))
eq(f.kind, "white", "WHITE_HUES' first step lightens")
near(f.strength, M / 6, "by a sixth")
f = Fx.flash(dc(3, 3, 2, 0))
eq(f.kind, "black", "BLACK_HUES' step darkens")
for _, byte in ipairs({ dc(1, 2, 0, 3), dc(2, 0, 1, 3) }) do
  eq(Fx.flash(byte).kind, "invert", ("CYCLE_BGPALS_INVERTED's %02x inverts"):format(byte))
end

-- read
eq(Fx.read(nil), nil, "no runner")
eq(Fx.read({}), nil, "a runner without bg")
eq(Fx.read({ bg = bg() }), nil, "a plain frame: nothing (most frames of most moves)")
local r = Fx.read({ bg = bg({ scx = 2 }) })
eq(r.dx, -2, "SCX 2 moves the picture 2 left")
eq(r.dy, 0, "and not up or down")
r = Fx.read({ bg = bg({ scy = 0xfe }) })
eq(r.dy, 2, "SCY -2 moves it 2 down")
r = Fx.read({ bg = bg({ bgp = dc(0, 1, 2, 3) }) })
eq(r.flash.kind, "invert", "a flash frame")
eq(r.dx, 0, "with no shake")
local pink = { { 255, 240, 248 }, { 248, 160, 208 }, { 200, 64, 152 }, { 64, 0, 40 } }
r = Fx.read({ bg = bg() }, function() return pink end)
eq(r.tint, pink, "the whole-background palette")
eq(Fx.read({ bg = bg() }, function() return nil end), nil, "no palette, nothing")
-- A one-battler effect (Withdraw's window over the player's rows) leaves
-- the whole screen alone.
eq(Fx.read({ bg = bg({ lcdc = "SCY", lyStart = 0x2f, lyEnd = 0x5e, lyBackup = { [0x30] = 4 } }) }), nil,
  "a one-battler window: nil")

-- cardRunner
local real = { bg = bg({ scx = 3, scy = 1, bgp = 0, lcdc = "SCY", lyStart = 0x2f, lyEnd = 0x5e }),
  cartPolished = true, bgPals = { [0] = "PINK" } }
local fx = Fx.read(real)
local card = Fx.cardRunner(real, fx)
eq(card.bg.scx, 0, "the card: no scroll")
eq(card.bg.scy, 0, "the card: no vertical scroll")
eq(card.bg.bgp, 0xe4, "the card: rBGP at rest")
eq(card.bg.lcdc, "SCY", "the card keeps the one-battler window")
eq(card.bg.lyStart, 0x2f, "and its rows")
eq(card.cartPolished, true, "the rest is the runner's")
eq(card.bgPals[0], "PINK", "the palettes stay without a tint")
eq(real.bg.scx, 3, "the runner itself untouched")
eq(real.bg.bgp, 0, "its rBGP untouched")
card = Fx.cardRunner(real, { dx = 0, dy = 0, tint = pink })
eq(card.bgPals, false, "with the tint on the picture, the card drops the whole-background palette")
eq(Fx.cardRunner(real, nil), real, "no fx: the runner itself")

-- CYCLE_BGPALS_INVERTED (Confuse Ray): no flash on the 3D picture, the
-- cards keep the real rBGP; a one-frame FLASH_INVERTED still flashes.
local function cyclingBg(t)
  local b = bg(t)
  b.effects = { { func = nil }, { func = "BATTLE_BG_EFFECT_CYCLE_OBPALS_GRAY_AND_YELLOW" },
    { func = Fx.CYCLING } }
  return b
end
eq(Fx.cycling(cyclingBg()), true, "the cycling effect is seen in the pool")
eq(Fx.cycling(bg()), false, "a pool without effects: not cycling")
for _, byte in ipairs({ dc(0, 1, 2, 3), dc(1, 2, 0, 3), dc(2, 0, 1, 3) }) do
  local cr = Fx.read({ bg = cyclingBg({ bgp = byte }), animId = "CONFUSE_RAY" })
  eq(cr.flash, nil, ("cycling %02x: no flash on the 3D picture"):format(byte))
  eq(cr.dx == 0 and cr.dy == 0 and not cr.rows and not cr.tint, true,
    ("cycling %02x: nothing else either"):format(byte))
end
local cyc = { bg = cyclingBg({ bgp = dc(1, 2, 0, 3), scx = 2 }), animId = "CONFUSE_RAY" }
local cfx = Fx.read(cyc)
eq(cfx.flash, nil, "cycling with a shake: the shake, no flash")
eq(cfx.cycling, "rotate", "Confuse Ray: the cards rotate")
eq(Fx.cardRunner(cyc, cfx).bg.bgp, dc(1, 2, 0, 3), "Confuse Ray: the card keeps the real rBGP")
eq(Fx.cardRunner(cyc, cfx).bg.scx, 0, "cycling: the card still drops the shake")
local moon = { bg = cyclingBg({ bgp = dc(2, 0, 1, 3) }), animId = "MOONBLAST" }
local mfx = Fx.read(moon)
eq(mfx.cycling, "rest", "Moonblast: the cards stay at rest")
eq(mfx.flash, nil, "Moonblast: no flash either")
eq(Fx.cardRunner(moon, mfx).bg.bgp, 0xe4, "Moonblast: the card at rBGP at rest, so the hits show over the pic")
eq(Fx.read({ bg = bg({ bgp = dc(0, 1, 2, 3) }) }).flash.kind, "invert", "FLASH_INVERTED alone still inverts")

-- uniforms
local u = Fx.uniforms({ dx = -2, dy = 1 }, 5, 1280, 720, false)
near(u.offset[1], -10 / 1280, "x offset in texture units")
near(u.offset[2], 5 / 720, "y offset in texture units")
eq(Fx.uniforms({ dx = 0, dy = 1 }, 5, 1280, 720, true).offset[2] < 0, true, "mirrored canvas: y flips")
u = Fx.uniforms({ dx = 0, dy = 0, flash = { kind = "white", strength = 0.5 } }, 5, 1280, 720)
eq(u.veil, -0.5, "white is a negative veil")
u = Fx.uniforms({ dx = 0, dy = 0, flash = { kind = "black", strength = 0.5 } }, 5, 1280, 720)
eq(u.veil, 0.5, "black a positive one")
u = Fx.uniforms({ dx = 0, dy = 0, flash = { kind = "invert", strength = 0.7 } }, 5, 1280, 720)
eq(u.invert, 0.7, "inversion")
u = Fx.uniforms({ dx = 0, dy = 0, tint = pink }, 5, 1280, 720)
eq(u.tintAmount, Fx.TINT_MAX, "the tint's amount")
near(u.ramp[2][1], 248 / 255, "the ramp in 0..1")

-- PR 2: the waves.  The engine's own scanline walk.
local BattleAnimView = require("src.ui.gen2.BattleAnimView")
local scan = BattleAnimView.scanlines
local whirl = bg({ lcdc = "SCY", lyStart = 0, lyEnd = 0x5e, lyBackup = {} })
for row = 0, 0x5d do whirl.lyBackup[row] = (row % 4 == 0) and 2 or ((row % 4 == 2) and 0xfe or 0) end
eq(Fx.wholeWindow(whirl), true, "WHIRLPOOL's window is the whole field")
eq(Fx.wholeWindow(bg({ lcdc = "SCY", lyStart = 0x2f, lyEnd = 0x5e })), false, "the player's rows are not")
eq(Fx.wholeWindow(bg({ lcdc = "SCX", lyStart = 0, lyEnd = 0x36 })), false, "the foe's rows are not")
eq(Fx.wholeWindow(bg({ lcdc = "BGP", lyStart = 0, lyEnd = 0x5f })), false, "a palette window is not a wave")
r = Fx.read({ bg = whirl }, nil, scan)
eq(r ~= nil and r.rows ~= nil, true, "a whole-screen wave answers rows")
-- Row r takes lyBackup[r - 1] (the window is lyStart < row <= lyEnd).
eq(r.rows[1][2], -2, "row 1 shows the row 2 below it: the band moves up 2")
eq(r.rows[3][2], 2, "row 3 shows the row 2 above: down 2")
eq(r.rows[2][2], 0, "row 2 stays")
eq(r.rows[0x60][2], 0, "the text box's rows stay (decision 7)")
eq(r.rows[1][1], 0, "a vertical wave moves no row sideways")
local psy = bg({ lcdc = "SCX", lyStart = 0, lyEnd = 0x5f, lyBackup = { [4] = 3 } })
r = Fx.read({ bg = psy }, nil, scan)
eq(r.rows[5][1], -3, "PSYCHIC: SCX 3 on a row moves its band 3 left")
eq(Fx.read({ bg = bg({ lcdc = "SCY", lyStart = 0, lyEnd = 0x5e }) }, nil, scan), nil, "a whole window at rest: nil")
eq(Fx.read({ bg = bg({ lcdc = "SCY", lyStart = 0x2f, lyEnd = 0x5e, lyBackup = { [0x30] = 4 } }) }, nil, scan), nil,
  "a one-battler wave stays in its card: nil")
card = Fx.cardRunner({ bg = whirl }, Fx.read({ bg = whirl }, nil, scan))
eq(card.bg.lcdc, false, "the card drops a whole-screen wave")
eq(whirl.lcdc, "SCY", "the runner keeps it")
u = Fx.uniforms({ dx = 0, dy = 0, rows = {} }, 5, 1024, 768, false, 24)
eq(u.waves, 1, "waves on")
near(u.panel[1], 24 / 768, "the panel's top")
near(u.panel[2], 720 / 768, "the panel's height")
near(u.rowScale[2], 5 / 768, "a GB pixel in texture units")
eq(Fx.uniforms({ dx = 0, dy = 0 }, 5, 1024, 768, false, 24).waves, 0, "no rows, no waves")

-- install: the wraps and the fall back.
local Log = { lines = {} }
function Log.say(fmt, ...) Log.lines[#Log.lines + 1] = fmt:format(...) end
eq(Fx.install({ require = function() error("no such module") end }, function() return true end, nil, Log,
  { present = function() end }, {}), false, "the mod's modules missing: not installed")
eq(Log.lines[#Log.lines]:find("full%-screen move effects off") ~= nil, true, "one log line says so")

-- A stand-in love.graphics for the draw.
local shaderSet, sent = {}, {}
local fakeShader = { send = function(_, name, ...) sent[name] = { ... } end }
love = { graphics = {
  newShader = function() return fakeShader end,
  getShader = function() return nil end,
  setShader = function(s) shaderSet[#shaderSet + 1] = s or "none" end,
} }
local drawn, presented = {}, {}
local Orientation = { draw = function(canvas) drawn[#drawn + 1] = canvas end, mirrors = function() return false end }
local GoldBattle = {}
local View = {}
View.present = function(_, runner) presented[#presented + 1] = runner end
View.scanlines = scan
GoldBattle.render = function(s)
  View.present(View, s.anim)
  Orientation.draw("canvas", 0, 0, 1, 1)
  return true
end
local mods = { GoldBattle = GoldBattle, CanvasOrientation = Orientation }
local V = { require = function(name) return mods[name] end }
local fieldFx = true
eq(Fx.install(V, function() return fieldFx end, function() return nil end, Log, View,
  { fitScale = function() return 5 end, fitOrigin = function() return 0, 24 end }), true, "installs")
eq(Fx.install(V, function() return fieldFx end, nil, Log, View, {}), false, "only once")

local shaking = { bg = bg({ scx = 2 }) }
GoldBattle.render({ anim = shaking }, 1280, 720)
eq(drawn[#drawn], "canvas", "the 3D picture is drawn")
eq(shaderSet[1], fakeShader, "through the cart's shader")
eq(shaderSet[2], "none", "and the shader is put back")
near(sent.offset[1][1], -10 / 1280, "the shake's offset sent (SCX 2: the picture 2 GB px left)")
eq(presented[#presented].bg.scx, 0, "the card got the filtered runner")
eq(Fx.state.frames, 1, "one frame drawn by the cart")

local rowsSent
love.image = { newImageData = function()
  return { setPixel = function() end }
end }
love.graphics.newImage = function() rowsSent = true; return { setFilter = function() end, replacePixels = function() end } end
GoldBattle.render({ anim = { bg = whirl } }, 1024, 768)
eq(rowsSent, true, "a wave frame sends the row texture")
eq(presented[#presented].bg.lcdc, false, "and its card has no window")

local quiet = { bg = bg() }
GoldBattle.render({ anim = quiet }, 1280, 720)
eq(#shaderSet, 4, "a plain frame: the mod's own draw")
eq(presented[#presented], quiet, "and the card gets the runner itself")

fieldFx = false
GoldBattle.render({ anim = shaking }, 1280, 720)
eq(#shaderSet, 4, "FIELD FX off: the mod's own draw")
eq(presented[#presented], shaking, "and the effect stays in the card")
eq(Fx.state.frame, nil, "nothing left over after the render")

-- Outside a battle render the wraps change nothing.
View.present(View, shaking)
eq(presented[#presented], shaking, "present outside the mod's render: untouched")

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
