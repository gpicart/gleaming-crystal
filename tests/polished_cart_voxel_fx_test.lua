-- The move effects in 3D (cart/runtime/compat/VoxelBattle.lua, fxPull and
-- installFx): the effects billboard is pulled toward the eye past the
-- nearer Pokemon's card, and only that billboard's draw gets the pull.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local VoxelBattle = dofile("cart/runtime/compat/VoxelBattle.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end
local function near(a, b, label) eq(math.abs(a - b) < 1e-6, true, label .. (" (%s ~ %s)"):format(a, b)) end

local M = VoxelBattle.FX_MARGIN
-- The player 20 nearer the eye than the enemy, all on one line.
local eye = { 0, 8, 0 }
local arena = { player = { 0, 40 }, enemy = { 0, 80 } }
-- Along the ray to the player's feet: t = sqrt(40^2 + 8^2), billboard at
-- 60/40 of that, so the gap is t / 2.
local low = math.sqrt(40 * 40 + 8 * 8) / 2
near(VoxelBattle.fxPull(eye, arena, 0, 0, 8), low + M, "pulled past the nearer card, plus the margin")
near(VoxelBattle.fxPull(eye, arena, 0, 1.5, 8), low + 1.5 + M, "on top of the mod's own pull")
near(VoxelBattle.fxPull(eye, { player = { 0, 80 }, enemy = { 0, 40 } }, 0, 0, 8), low + M,
  "whichever Pokemon is nearer")
-- Raised camera (Tri Attack, 2026-11-18): the steeper the ray, the longer
-- the gap; the pull grows with it instead of staying at 20.
local high = math.sqrt(40 * 40 + 100 * 100) / 2
near(VoxelBattle.fxPull({ 0, 100, 0 }, arena, 0, 0, 8), high + M, "a raised camera pulls further")
eq(VoxelBattle.fxPull({ 0, 100, 0 }, arena, 0, 0, 8) > VoxelBattle.fxPull(eye, arena, 0, 0, 8), true,
  "more than from the low seat")
-- The ground's height counts: the same eye over ground at 8 is a low seat.
near(VoxelBattle.fxPull({ 0, 16, 0 }, arena, 8, 0, 8), low + M, "measured from the ground the cells stand on")
-- Every ray over the feet: billboard minus pull never behind the card.
for _, e in ipairs({ eye, { 0, 100, 0 }, { 20, 60, -10 } }) do
  local pull = VoxelBattle.fxPull(e, arena, 0, 0, 8)
  for _, y in ipairs({ 0, 4, 8, 16 }) do
    -- the ray to the player's card point at height y, straight on
    local dx, dy, dz = 0 - e[1], y - e[2], 40 - e[3]
    local t = math.sqrt(dx * dx + dy * dy + dz * dz)
    local hx, hz = 0 - e[1], 60 - e[3]
    local h = math.sqrt(hx * hx + hz * hz)
    local nx, nz = hx / h, hz / h
    local dP = (0 - e[1]) * nx + (40 - e[3]) * nz
    local dMid = (0 - e[1]) * nx + (60 - e[3]) * nz
    eq(t * dMid / dP - pull < t, true, ("the billboard in front of the card at height %d"):format(y))
  end
end
near(VoxelBattle.fxPull(eye, { player = { -30, 60 }, enemy = { 30, 60 } }, 0, 0, 8) >= M and 1 or 0, 1,
  "side by side: never less than the margin")
eq(VoxelBattle.fxPull(nil, arena, 0, 1.5), 1.5, "no eye: the mod's pull")
eq(VoxelBattle.fxPull(eye, {}, 0, 1.5), 1.5, "no arena: the mod's pull")

-- installFx: the fxCard matrix's draw gets the extra pull, others don't.
local pulls = {}
local Scene = { fxCard = function() return { "fx" } end }
local Voxel3D = { eye = eye, draw = function(_, _, model, pull) pulls[#pulls + 1] = { model, pull } end }
local Billboard = { FULL_W = 16 }
local mods = { BattleScene = Scene, Voxel3D = Voxel3D, BattleBillboard = Billboard }
local V = { require = function(name) return mods[name] end }
eq(VoxelBattle.installFx(V), true, "installs")
eq(VoxelBattle.installFx(V), false, "only once")
local card = { "mon" }
Voxel3D.draw("mesh", "tex", card, 0)
local fx = Scene.fxCard(arena, 0, {})
Voxel3D.draw("mesh", "tex", fx, 1.5)
eq(pulls[1][2], 0, "a Pokemon card keeps its pull")
near(pulls[2][2], low + 1.5 + M, "the effects get pulled")
eq(VoxelBattle.fxPulls, 1, "counted")
eq(VoxelBattle.installFx({ require = function() return {} end }), false, "missing functions: nothing installed")

-- Without cast shadows (2026-11-18, Tri Attack's dark flames): with the
-- mod's drawAmbient there, the effects go through it, still pulled; a
-- Pokemon card does not.
VoxelBattle.fxPulls = 0
local Scene2 = { fxCard = function() return { "fx2" } end }
local calls, ambients = {}, 0
local V3 = { eye = eye }
V3.draw = function(_, _, model, pull) calls[#calls + 1] = { model, pull } end
V3.drawAmbient = function(mesh, tex, model) ambients = ambients + 1; return V3.draw(mesh, tex, model) end
local mods2 = { BattleScene = Scene2, Voxel3D = V3, BattleBillboard = Billboard }
eq(VoxelBattle.installFx({ require = function(name) return mods2[name] end }), true, "installs on a second mod")
V3.draw("mesh", "tex", card, 1.5)
local fx2 = Scene2.fxCard(arena, 0, {})
V3.draw("mesh", "tex", fx2, 1.5)
eq(ambients, 1, "the effects drawn without shadows")
eq(#calls, 2, "drawn once each")
eq(calls[1][2], 1.5, "a Pokemon card as before")
near(calls[2][2], low + 1.5 + M, "the effects keep their pull")
eq(VoxelBattle.fxPulls, 1, "counted once")
VoxelBattle.FX_UNSHADED = false
V3.draw("mesh", "tex", fx2, 1.5)
eq(ambients, 1, "switched off: the shadowed draw")
VoxelBattle.FX_UNSHADED = true

print(("polished_cart_voxel_fx_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
