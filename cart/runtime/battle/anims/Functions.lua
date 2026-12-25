-- Polished's versions of the object functions whose engine version moves an
-- object differently from Polished's ROM (Polished's anims plan:
-- docs/dev/polished-anims-plan.md, "PR 1 results").
--
-- tools/anim_compare.lua found six of the 80 functions both games have that
-- differ (Water Gun since 3.3.0); each is ported here from Polished's
-- engine/battle_anims/functions.asm under the engine's name for it.  The
-- runner that plays a Polished animation (Runner.polish) looks a function up
-- here first and in the engine's AnimObjects.FUNCTIONS after, so Crystal's
-- animations keep the engine's versions.
--
-- Love-free.  Each function takes (pool, struct) as the engine's do.
local AnimObjects = require("src.battle.gen2.AnimObjects")

local Functions = {}

-- PR 3 adds the 21 functions Polished has and Crystal does not, below the
-- ports of the shared ones.

local u8, sra, swap = AnimObjects.u8, AnimObjects.sra, AnimObjects.swap
local sine, cosine = AnimObjects.sine, AnimObjects.cosine

local function incJt(st) st.jt = u8(st.jt + 1) end
local function deinit(st) st.index = 0 end
local function reinit(st, framesetId)
  st.framesetId = u8(framesetId)
  st.duration = 0
  st.frame = 0xff
end

-- A 16-bit accumulator over two byte fields: the high byte the pixel, the
-- low byte the fraction.
local function add16(high, low, delta)
  local value = (u8(high) * 256 + u8(low) + delta) % 0x10000
  return math.floor(value / 256), value % 256
end

-- BattleAnim_StepToTarget.
local function stepToTarget(st, speed)
  local e = bit.band(speed, 0xf)
  st.x = u8(st.x + e)
  local steps = bit.rshift(e, 1)
  st.y = u8(st.y - (steps == 0 and 256 or steps))
end

-- BattleAnim_StepCircle: a circle a quarter as tall as it is wide.
local function stepCircle(st, angle, radius)
  st.yOffset = sra(sra(sine(angle, radius)))
  st.xOffset = cosine(angle, radius)
end

-- BattleAnim_ScatterHorizontal: the sideways speed by PARAM.  Bit 7 is
-- the direction; only the leftward branch masks PARAM to its radius before
-- picking the speed band.
local function scatterHorizontal(st)
  local param = st.param
  local negative = bit.band(param, 0x80) ~= 0
  if negative then param = bit.band(param, 0x3f) end
  local step
  if param >= 0x20 then step = 0x100 elseif param >= 0x18 then step = 0x180 else step = 0x200 end
  return negative and -step or step
end

-- `add a; swap a`: the eight directions of a PARAM angle, into VAR3, which
-- picks the flip and tile of a dynamic frameset (Runner.polish).
local function direction(param)
  return swap(u8(param * 2))
end

-- BattleAnim_StepToTarget.  The caller has VAR2 in a when it jumps
-- here and `dec [hl]` does not reload it, so the sine is of VAR2 before the
-- decrement (the engine's version takes it after).
local function stepThrownToTarget(st)
  local angle = st.var2
  st.var2 = u8(st.var2 - 1)
  st.yOffset = sine(angle, 0x20)
  st.fixY = u8(st.fixY + 2)
  local step = bit.rshift(bit.band(st.param, 0xf0), 4) * 256 + swap(bit.band(st.param, 0xf))
  st.x, st.var1 = add16(st.x, st.var1, step)
  if bit.band(st.var2, 1) ~= 0 then return end
  st.y = u8(st.y - 1)
end

local F = {}

-- BattleAnimFunction_Bubble.  When the rise ends, `.next` falls through
-- into `.two` on the same frame (the engine's version waits a frame).
F.BATTLE_ANIM_FUNC_BUBBLE = function(self, st)
  local jt = st.jt
  if jt == 0 then
    incJt(st)
    st.var1 = 0xc
    jt = 1
  end
  if jt == 1 then
    if st.var1 ~= 0 then
      st.var1 = st.var1 - 1
      stepToTarget(st, st.param)
      return
    end
    incJt(st)
    st.var1 = 0
    reinit(st, self:framesetId("BATTLEANIMFRAMESET_22"))
    jt = 2
  end
  if jt ~= 2 then return end
  if st.x < 0x98 then
    st.x, st.var1 = add16(st.x, st.var1, 0x60)
  end
  if st.y < 0x20 then return end
  st.y, st.var2 = add16(st.y, st.var2, bit.band(st.param, 0xf0) - 0x100)
end

-- BattleAnimFunction_WaterGun.  3.3.0 lands the stream four pixels higher
-- than Crystal; the rest is the same.
local WATER_GUN_LAND_Y = 0x2c
F.BATTLE_ANIM_FUNC_WATER_GUN = function(self, st)
  if st.jt == 0 then incJt(st) end
  if st.jt == 1 then
    if st.y >= WATER_GUN_LAND_Y then
      stepToTarget(st, 2)
      local angle = st.var1
      st.var1 = u8(st.var1 - 1)
      st.yOffset = sine(angle, 8)
      return
    end
    incJt(st)
    reinit(st, self:framesetId("BATTLEANIMFRAMESET_28"))
    st.yOffset = 0
    st.y = WATER_GUN_LAND_Y
    st.oamFlags = bit.band(st.oamFlags, 1)
  end
  if st.jt ~= 2 then return end
  if st.yOffset >= 0x18 then
    incJt(st)
    reinit(st, self:framesetId("BATTLEANIMFRAMESET_29"))
    return
  end
  st.yOffset = u8(st.yOffset + 1)
end

-- BattleAnimFunction_LeechSeed.
F.BATTLE_ANIM_FUNC_LEECH_SEED = function(self, st)
  local jt = st.jt
  if jt == 0 then
    incJt(st)
    st.var2 = 0x40
  elseif jt == 1 then
    if st.var2 >= 0x20 then
      stepThrownToTarget(st)
      return
    end
    st.var2 = 0x40
    reinit(st, self:framesetId("BATTLEANIMFRAMESET_57"))
    incJt(st)
  elseif jt == 2 then
    if st.var2 ~= 0 then
      st.var2 = st.var2 - 1
      return
    end
    incJt(st)
    reinit(st, self:framesetId("BATTLEANIMFRAMESET_58"))
  end
end

-- BattleAnimFunction_Spikes.
F.BATTLE_ANIM_FUNC_SPIKES = function(_, st)
  local jt = st.jt
  if jt == 0 then
    incJt(st)
    st.var2 = 0x40
  elseif jt == 1 then
    if st.var2 < 0x20 then
      incJt(st)
      return
    end
    stepThrownToTarget(st)
  end
end

-- BattleAnimFunction_PetalDance: its own spiral, wider and faster than
-- Crystal's (VAR2 grows by 2 every 4 frames up to $30).
F.BATTLE_ANIM_FUNC_PETAL_DANCE = function(_, st)
  local angle = st.var1
  st.yOffset = u8(sra(sra(sra(sine(angle, 0x18)))) + st.var2)
  st.xOffset = cosine(angle, 0x18)
  st.var1 = u8(st.var1 + 1)
  if bit.band(st.var1, 3) ~= 0 then return end
  if st.var2 >= 0x30 then
    deinit(st)
    return
  end
  st.var2 = u8(st.var2 + 2)
end

-- BattleAnimFunction_Surf.  The wave's top is `add [hl]` then `sub $10`
-- on one byte: the add wraps without a check and only the subtraction's
-- borrow stops the climb (the engine's version adds signed numbers, so a
-- wave below a negative offset stops on other frames).
F.BATTLE_ANIM_FUNC_SURF = function(self, st)
  local hram = self.hram
  local jt = st.jt
  if jt == 0 then
    incJt(st)
    if hram then hram.lcdc, hram.lyStart, hram.lyEnd = "SCY", 0x58, 0x5e end
    return
  end
  if jt == 1 then
    if st.y < st.param then
      incJt(st)
      if hram then hram.lyStart = 0 end
      return
    end
    st.y = u8(st.y - 1)
    st.yOffset = sine(st.var1, 0x10)
    local sum = u8(st.yOffset + st.y)
    if sum < 0x10 then return end
    if hram then hram.lyStart = sum - 0x10 end
    st.xOffset = bit.band(st.xOffset + 1, 7)
    st.var1 = u8(st.var1 + 2)
    return
  end
  if jt == 3 then
    if st.y >= 0x70 then
      if hram then hram.lcdc, hram.lyStart, hram.lyEnd = nil, 0, 0 end
      deinit(st)
      return
    end
    st.y = u8(st.y + 2)
    if st.y < 0x10 then return end
    if hram then hram.lyStart = st.y - 0x10 end
    return
  end
  if jt == 4 then deinit(st) end
end

-- BattleAnimFunction_BetaPursuit (Pursuit on a switch-out, param 1).  The
-- first frame falls through into the move it starts (`.zero` into `.one`,
-- `.move_up` into `.two`); the engine's version waits a frame.
F.BATTLE_ANIM_FUNC_BETA_PURSUIT = function(_, st)
  local jt = st.jt
  if jt == 0 then
    if st.param ~= 0 then
      incJt(st)
      incJt(st)
      jt = 2
    else
      incJt(st)
      st.yOffset = 0xec
      jt = 1
    end
  end
  if jt == 1 then
    if st.yOffset == 4 then
      deinit(st)
      return
    end
    st.yOffset = u8(st.yOffset + 4)
  elseif jt == 2 then
    if st.yOffset == 0xd8 then return end
    st.yOffset = u8(st.yOffset - 4)
  elseif jt == 3 then
    deinit(st)
  end
end

-- ---------------------------------------------------------------- PR 3

-- BattleAnimFunction_HiddenPower_Fast: Hidden Power's ring, turning twice
-- as fast.
F.BATTLE_ANIM_FUNC_HIDDEN_POWER_FAST = function(_, st)
  local function expand()
    if st.var1 >= 0x80 then
      deinit(st)
      return
    end
    local radius = st.var1
    st.var1 = u8(st.var1 + 8)
    stepCircle(st, st.param, radius)
  end
  local jt = st.jt
  if jt == 0 then
    local angle = st.param
    st.param = u8(st.param + 2)
    stepCircle(st, angle, 0x18)
  elseif jt == 1 then
    incJt(st)
    st.var1 = 0x18
    expand()
  elseif jt == 2 then
    expand()
  end
end

-- BattleAnimFunction_PauseThenRush and _AirCutter (the same code): PARAM's
-- high nybble is the starting step; .two bobs up on the sine's negative
-- half, then both rush to the target until off the screen.
local function pauseThenRush(_, st)
  local jt = st.jt
  if jt == 0 then
    st.jt = bit.rshift(bit.band(st.param, 0xf0), 4)
    return
  end
  if jt == 2 then
    local value = sine(st.var1, 0x10)
    if bit.band(value, 0x80) ~= 0 then st.yOffset = value end
    st.var1 = u8(st.var1 - 4)
    jt = 1
  end
  if jt == 1 then
    if st.x >= 0xe4 then
      deinit(st)
      return
    end
    stepToTarget(st, st.param)
  end
end
F.BATTLE_ANIM_FUNC_PAUSE_THEN_RUSH = pauseThenRush
F.BATTLE_ANIM_FUNC_AIR_CUTTER = pauseThenRush

-- BattleAnimFunction_RockTomb: the rock falls on a sine, VAR1 the angle and
-- VAR2 the height, for $10 frames.
F.BATTLE_ANIM_FUNC_ROCK_TOMB = function(_, st)
  local jt = st.jt
  if jt == 0 then
    incJt(st)
    st.var1, st.var2 = 0x30, 0x48
    jt = 1
  end
  if jt ~= 1 then return end
  st.yOffset = sine(st.var1, st.var2)
  st.var1 = u8(st.var1 + 1)
  if bit.band(st.var1, 0x3f) == 0 then incJt(st) end
end

-- BattleAnimFunction_PowerGem.
F.BATTLE_ANIM_FUNC_POWER_GEM = function(_, st)
  local jt = st.jt
  if jt == 0 then
    if st.yOffset == 0xff then
      incJt(st)
      st.var1 = 2
      return
    end
    -- `ld hl, hPushOAM; add hl, de`: hPushOAM is $ff80, so YOFFSET:VAR1
    -- falls by $80 (half a pixel) a frame.
    st.yOffset, st.var1 = add16(st.yOffset, st.var1, 0xff80)
  elseif jt == 1 then
    if st.var2 ~= 0 then
      st.var2 = st.var2 - 1
      return
    end
    st.var2 = 4
    st.var1 = u8(-st.var1)
    st.yOffset = u8(st.yOffset + st.var1)
  elseif jt == 2 then
    if st.x >= 0xc0 then return end
    stepToTarget(st, 8)
  end
end

-- BattleAnimFunction_BubbleSplash: Rock Smash's arc without its frameset
-- pick.
F.BATTLE_ANIM_FUNC_BUBBLE_SPLASH = function(_, st)
  if st.jt == 0 then
    incJt(st)
    st.var1 = 0x40
  end
  if st.var1 < 0x30 then
    deinit(st)
    return
  end
  local angle = st.var1
  st.var1 = u8(st.var1 - 1)
  st.yOffset = sine(angle, bit.band(st.param, 0x3f))
  st.x, st.var2 = add16(st.x, st.var2, scatterHorizontal(st))
end

-- BattleAnimFunc_DoRadialMoveOut: the object leaves the centre along PARAM's
-- angle, VAR1:VAR2 the radius growing by speed/2 pixels a frame, until it
-- reaches `final`.
local function radialMoveOut(speed, final)
  return function(_, st)
    if st.jt == 0 then
      st.var3 = direction(st.param)
      st.var2, st.var1 = 0, 0
      incJt(st)
    end
    local radius = st.var1
    st.var1, st.var2 = add16(st.var1, st.var2, speed * 0x80)
    if st.var1 >= final then
      deinit(st)
      return
    end
    st.yOffset = sine(st.param, radius)
    st.xOffset = cosine(st.param, radius)
  end
end
F.BATTLE_ANIM_FUNC_RADIAL_MOVE_OUT = radialMoveOut(12, 80)
F.BATTLE_ANIM_FUNC_RADIAL_MOVE_OUT_SLOW = radialMoveOut(3, 80)
F.BATTLE_ANIM_FUNC_RADIAL_MOVE_OUT_VERY_SLOW = radialMoveOut(1, 120)
F.BATTLE_ANIM_FUNC_RADIAL_MOVE_OUT_FAST = radialMoveOut(20, 160)
F.BATTLE_ANIM_FUNC_RADIAL_MOVE_OUT_SPORE = radialMoveOut(3, 40)
F.BATTLE_ANIM_FUNC_RADIAL_MOVE_OUT_STATS = radialMoveOut(6, 80)

-- BattleAnimFunction_PowerUp and _RadialMoveIn: the object comes in along
-- PARAM's angle from radius 40, 4.5 pixels a frame.  RadialMoveIn also turns
-- its sprite to the angle (VAR3).
local function moveIn(setDirection)
  return function(_, st)
    if st.jt == 0 then
      incJt(st)
      if setDirection then st.var3 = direction(st.param) end
      st.var1, st.var2 = 40, 0
    end
    st.yOffset = sine(st.param, st.var1)
    st.xOffset = cosine(st.param, st.var1)
    -- `ld hl, -4.5; add hl, de; jmp nc`: no carry is a radius under 4.5.
    local value = st.var1 * 256 + st.var2
    if value < 0x480 then
      deinit(st)
      return
    end
    value = value - 0x480
    st.var1, st.var2 = math.floor(value / 256), value % 256
  end
end
F.BATTLE_ANIM_FUNC_POWER_UP = moveIn(false)
F.BATTLE_ANIM_FUNC_RADIAL_MOVE_IN = moveIn(true)

-- BattleAnimFunction_Roost: a feather circling down, a circle an eighth as
-- tall as it is wide.
F.BATTLE_ANIM_FUNC_ROOST = function(_, st)
  local angle = st.param
  st.yOffset = u8(sra(sra(sra(sine(angle, 0x18)))) + st.var2)
  st.param = u8(st.param + 1)
  st.xOffset = cosine(angle, 0x18)
  st.var1 = u8(st.var1 + 1)
  if bit.band(st.var1, 7) ~= 0 then return end
  if st.var2 >= 0x1e then
    deinit(st)
    return
  end
  st.var2 = u8(st.var2 + 2)
end

-- BattleAnimFunction_LastResort: a turning ring that grows for $40 frames
-- and then shrinks to nothing.
F.BATTLE_ANIM_FUNC_LAST_RESORT = function(_, st)
  local angle = st.param
  st.param = u8(st.param + 1)
  st.yOffset = sine(angle, st.var1)
  st.xOffset = cosine(angle, st.var1)
  local frames = st.var2
  st.var2 = u8(st.var2 + 3)
  if frames < 0x40 then
    st.var1 = u8(st.var1 + 3)
    return
  end
  local radius = st.var1
  st.var1 = u8(st.var1 - 3)
  if radius == 0 then deinit(st) end
end

-- BattleAnimFunction_DarkPulse: a ring growing a pixel a frame (VAR1 by
-- 2) from PARAM's angle, its sprite turned to the angle; the upper ones
-- sit behind the mon.
F.BATTLE_ANIM_FUNC_DARK_PULSE = function(_, st)
  local radius = st.var1
  if radius >= 0x80 then
    deinit(st)
    return
  end
  st.var1 = u8(radius + 2)
  local angle = st.param
  -- Dark Pulse W ends early.
  if angle == 0x20 and u8(angle * 2) == radius then
    deinit(st)
    return
  end
  st.var3 = bit.bxor(direction(angle), 4)
  if angle >= 0x28 and not (angle == 0x38 and radius >= 0x40) then
    st.var3 = bit.bor(st.var3, 8)
  end
  stepCircle(st, angle, radius)
end

-- BattleAnimFunction_SpiralDescent_Fast.
F.BATTLE_ANIM_FUNC_SPIRAL_DESCENT_FAST = function(_, st)
  local angle = st.var1
  st.yOffset = u8(sra(sra(sra(sine(angle, 0x18)))) + st.var2)
  st.xOffset = cosine(angle, 0x18)
  st.var1 = u8(st.var1 + 3)
  if bit.band(st.var1, 7) ~= 0 then return end
  if st.var2 >= 0x18 then
    deinit(st)
    return
  end
  st.var2 = u8(st.var2 + 5)
end

-- BattleAnimFunction_NightSlash: no motion, only the slash's direction.
F.BATTLE_ANIM_FUNC_NIGHT_SLASH = function(_, st)
  st.var3 = direction(st.param)
end

-- The ball throw (PR 5).  Polished's BattleAnimFunction_PokeBall is
-- Crystal's with four more rows for the critical capture's shake (12 to
-- 15); its ball palette is always PAL_BATTLE_OB_RED (GetBallAnimPal), the
-- colours of the thrown ball being loaded into that palette instead (the
-- runner's env.ballPalette is RED for a Polished throw, Play.ballThrow).
local enginePokeBall = AnimObjects.FUNCTIONS.BATTLE_ANIM_FUNC_POKEBALL

local function pokeBallCritical(self, st)
  local jt = st.jt
  if jt == 12 then
    -- .twelve: the critical shake starts.
    reinit(st, self:framesetId("BATTLEANIMFRAMESET_0C"))
    st.var3 = 0x10
    incJt(st)
  elseif jt == 14 then
    -- .fourteen: the ball rocks sideways on a sine for $10 frames.
    local count = st.var3
    if count == 0 then
      reinit(st, self:framesetId("BATTLEANIMFRAMESET_09"))
      incJt(st)
      return
    end
    st.var3 = count - 1
    st.xOffset = sine(u8(u8(0x10 - count) * 4), 2)
  end
end

F.BATTLE_ANIM_FUNC_POKEBALL = function(self, st)
  if st.jt >= 12 then return pokeBallCritical(self, st) end
  return enginePokeBall(self, st)
end

-- BattleAnimFunction_PokeBall_BG: the ball's white half, the same rows with
-- PAL_BATTLE_OB_GREEN to start (GetBallAnimBGPal).  Row 7 is the ball's
-- own .seven, which loads RED, as in the ROM.
F.BATTLE_ANIM_FUNC_POKE_BALL_BG = function(self, st)
  if st.jt == 0 then
    st.palette = "PAL_BATTLE_OB_GREEN"
    incJt(st)
    return
  end
  return F.BATTLE_ANIM_FUNC_POKEBALL(self, st)
end

-- BattleAnimFunction_Moon is BattleAnimFunction_StrengthSeismicToss's code.
F.BATTLE_ANIM_FUNC_MOON = AnimObjects.FUNCTIONS.BATTLE_ANIM_FUNC_STRENGTH_SEISMIC_TOSS

-- The critical capture's stars (Gleaming, Play.criticalStars): the Master
-- Ball sparkle's object flying OUT of the ball instead of circling in.
-- `param` is one of eight directions (the sine's angle is 64 to a turn:
-- param * 8 + 4, between the axes); the star moves out one pixel a frame,
-- turning a step every fourth, and is gone at a radius of 24.
F.CART_FUNC_STAR_BURST = function(_, st)
  if st.jt == 0 then
    incJt(st)
    st.var1 = (st.param % 8) * 8 + 4
    st.var2 = 0
  end
  if st.var2 >= 24 then
    deinit(st)
    return
  end
  st.var2 = st.var2 + 1
  if st.var2 % 4 == 0 then st.var1 = u8(st.var1 + 1) end
  st.yOffset = sine(st.var1, st.var2)
  st.xOffset = cosine(st.var1, st.var2)
end

Functions.FUNCTIONS = F

-- The function a Polished object runs: the port, else the engine's.
function Functions.lookup(name)
  return F[name] or AnimObjects.FUNCTIONS[name]
end

return Functions
