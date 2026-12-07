-- The BG effects Polished has and Crystal does not (Polished's anims plan:
-- docs/dev/polished-anims-plan.md, PR 3), ported from Polished's
-- engine/battle_anims/bg_effects.asm under the engine's spelling of their
-- names.  The runner that plays a Polished animation (Runner.polish) looks
-- an effect up here first and in the engine's BgEffects.EFFECTS after.
--
-- Love-free.  Each effect takes (pool, struct) as the engine's do; the pool
-- is the engine's BgEffects pool, whose helpers they use.
local BgEffects = require("src.battle.gen2.BgEffects")

local Effects = {}

local function u8(value) return value % 256 end
local function dc(a, b, c, d) return a * 64 + b * 16 + c * 4 + d end
local function incJt(st) st.jt = u8(st.jt + 1) end

-- BattleBGEffect_GetNextDMGPal / GetNthDMGPal over a `dc` list, as the
-- engine's (local) versions: $ff ends, $fe starts the list again; JT counts
-- the frames each entry holds, reloaded from the struct's turn byte.
local function nextPal(st, pals)
  local index = st.param
  st.param = u8(st.param + 1)
  local value = pals[index + 1]
  if value == nil or value == 0xff then return nil end
  if value == 0xfe then
    st.param = 0
    value = pals[1]
  end
  return value
end

local function nthPal(st, pals)
  if st.jt ~= 0 then
    st.jt = st.jt - 1
    local value = pals[st.param + 1]
    if value == nil or value == 0xff then return nil end
    if value == 0xfe then
      st.param = 0
      value = pals[1]
    end
    return value
  end
  st.jt = st.turn
  return nextPal(st, pals)
end
Effects.nthPal = nthPal

local E = {}

-- BattleBGEffect_CycleOBPalsGrayAndYellowFullShift: OBP0 rotated through
-- all four shades.
local FULL_SHIFT = { dc(3, 2, 1, 0), dc(2, 1, 0, 3), dc(1, 0, 3, 2), dc(0, 3, 2, 1), 0xfe }
E.BATTLE_BG_EFFECT_CYCLE_OBPALS_GRAY_AND_YELLOW_FULL_SHIFT = function(self, st)
  local value = nthPal(st, FULL_SHIFT)
  if value then self.obp0 = value end
end

-- The two shakes share their start and their timer: the turn byte's high
-- nybble is the frames between swings, its low nybble the count down.
local function resetDuration(st)
  local high = st.turn - st.turn % 16
  st.turn = high + high / 16
end

local function startShake(self, st, register)
  incJt(st)
  self:clearLYOverrides(0)
  self:setLCDStatCustoms2(register, st)
  self.lyEnd = u8(self.lyEnd + 1)
  resetDuration(st)
end

-- Counts the timer down; answers true when it ran out (and was reset).
local function tick(st)
  st.turn = u8(st.turn - 1)
  if st.turn % 16 ~= 0 then return false end
  resetDuration(st)
  return true
end

-- BattleBGEffect_ShakeMonY: the mon's rows pushed down by PARAM pixels and
-- back, PARAM's bit 7 the "back" half.
E.BATTLE_BG_EFFECT_SHAKE_MON_Y = function(self, st)
  local jt = st.jt
  if jt == 0 then
    startShake(self, st, "SCY")
  elseif jt == 1 then
    if tick(st) then st.param = bit.bxor(st.param, 0x80) end
    local distance = st.param
    if bit.band(distance, 0x80) ~= 0 then distance = 0 end
    self:displaceLY(distance)
  else
    self:resetLCDStatCustom(st)
  end
end

-- BattleBGEffect_ShakeMonX: the mon's rows scrolled PARAM pixels one way,
-- then the other.
E.BATTLE_BG_EFFECT_SHAKE_MON_X = function(self, st)
  local jt = st.jt
  if jt == 0 then
    startShake(self, st, "SCX")
  elseif jt == 1 then
    if tick(st) then st.param = u8(-st.param) end
    self:fillLY(st.param)
  else
    self:resetLCDStatCustom(st)
  end
end

Effects.EFFECTS = E

-- The effect a Polished runner plays: the port, else the engine's.
function Effects.lookup(name)
  return E[name] or BgEffects.EFFECTS[name]
end

return Effects
