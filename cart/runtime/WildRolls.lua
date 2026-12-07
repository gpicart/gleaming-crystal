-- Two rules of Polished's wild rolls the engine lacks (found
-- while the DexNav was read off the same tables):
--
--   * the evening.  Polished has four periods and three grass lists.
--     GetTimeOfDayNotEve (engine/overworld/wildmons.asm) answers DAY when a
--     random byte is below 60 percent (153) and NITE otherwise, so the
--     evening's grass is the day's list 60 % of the time and the night's the
--     rest; LoadWildMonData copies the night's rate into wEveEncounterRate.
--     The engine falls back to the day's list and rate at EVE.  Here the
--     `encounter.roll` chain's outer link resolves ctx.daytime before every
--     other link (the forms, WILD SCALING and the abilities read the same
--     list), and Encounter.grassRate answers the night's rate at EVE.
--   * the surf's levels.  ChooseWildEncounter raises a mon met on water by
--     0 to 4: below 35 percent +0, 65 +1, 85 +2, 95 +3, else +4.  An inner
--     link adds it to the slot's level, before WILD SCALING.
--
-- Both apply to the step's roll ("wild") and the Sweet Scent's; the contest
-- has its own table and the DexNav its own call.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.WildRolls"):gsub("WildRolls$", "")

local WildRolls = {}

WildRolls.EVE_DAY = 153

-- 0..n-1.  Tests replace it.
function WildRolls.random(n)
  if love and love.math and love.math.random then return love.math.random(0, n - 1) end
  return math.random(0, n - 1)
end

local function rolled(ctx)
  local kind = ctx and ctx.kind
  return kind == "wild" or kind == "sweet_scent"
end

-- The list the evening reads, for one byte.
function WildRolls.eveningList(value)
  return value < WildRolls.EVE_DAY and "DAY" or "NITE"
end

function WildRolls.outer(nextFn, tables, ctx)
  if rolled(ctx) and ctx.terrain ~= "water" and ctx.daytime == "EVE" then
    ctx.daytime = WildRolls.eveningList(WildRolls.random(256))
  end
  return nextFn(tables, ctx)
end

function WildRolls.inner(nextFn, tables, ctx)
  local enc = nextFn(tables, ctx)
  if type(enc) == "table" and rolled(ctx) and ctx.terrain == "water" and tonumber(enc.level) then
    local DexNav = require(ROOT .. "DexNav")
    enc.level = math.min(100, enc.level + DexNav.surfBoost(WildRolls.random(256)))
  end
  return enc
end

function WildRolls.patchRate(Encounter)
  if Encounter.cartEveningRate then return end
  Encounter.cartEveningRate = true
  local grassRate = Patch.original(Encounter, "grassRate")
  Patch.wrap(Encounter, "grassRate", function(encounters, mapId, daytime, ...)
    if daytime == "EVE" then daytime = "NITE" end
    return grassRate(encounters, mapId, daytime, ...)
  end)
end

function WildRolls.apply(mod, Log)
  mod.hooks:wrap("encounter.roll", WildRolls.outer, HookOrder.of("encounter.roll", "WildRolls"))
  mod.hooks:wrap("encounter.roll", WildRolls.inner, HookOrder.of("encounter.roll", "WildRollsSurf"))
  WildRolls.patchRate(require("src.battle.gen2.Encounter"))
  if Log then Log.say("wild rolls: the evening's grass (60/40) and rate, the surf's extra levels") end
end

return WildRolls
