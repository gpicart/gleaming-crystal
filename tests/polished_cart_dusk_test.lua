-- The slow change of colours between periods (docs/dev/game-clock-plan.md,
-- PR 3; cart/runtime/Dusk.lua), without LOVE.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Dusk = require("cart.runtime.Dusk")
local MapPalettes = require("cart.runtime.MapPalettes")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- The windows: the last 30 game minutes before 5, 9, 17 and 21.
eq(Dusk.at(16, 29), nil, "16:29: no blend yet")
eq(Dusk.at(16, 30), nil, "16:30: the first step looks the same")
local b = Dusk.at(16, 34)
check(b and b.from == "DAY" and b.to == "EVE" and b.step == 1, "16:34: DAY to EVE, step 1")
b = Dusk.at(16, 59)
check(b and b.step == 7 and b.t == 7 / 8, "16:59: the last step")
eq(Dusk.at(17, 0), nil, "17:00: the evening's own colours")
b = Dusk.at(20, 45)
check(b and b.from == "EVE" and b.to == "NITE" and b.step == 4, "20:45: EVE to NITE, half way")
b = Dusk.at(4, 50)
check(b and b.from == "NITE" and b.to == "MORN", "4:50: NITE to MORN")
b = Dusk.at(8, 40)
check(b and b.from == "MORN" and b.to == "DAY", "8:40: MORN to DAY")
eq(Dusk.at(12, 0), nil, "noon: nothing")
local steps, last = 0, nil
for m = 30, 59 do
  local s = Dusk.at(16, m)
  local k = s and s.step or 0
  if k ~= last then steps = steps + 1 last = k end
end
eq(steps, 8, "eight looks over the half hour (the period's own, then seven steps)")

-- Which maps follow the clock.
check(Dusk.follows({}), "a map without a palette pin follows the clock")
check(Dusk.follows({ palette = "PALETTE_AUTO" }), "PALETTE_AUTO follows")
check(not Dusk.follows({ palette = "PALETTE_DAY" }), "a pinned interior does not")
check(not Dusk.follows({ inDarkness = true }), "a dark cave does not")

-- The mix.
local a = { { { 0, 0, 0 }, { 200, 100, 50 } } }
local z = { { { 255, 255, 255 }, { 100, 100, 150 } } }
local m = Dusk.lerpSet(a, z, 0.5)
eq(table.concat(m[1][1], ","), "128,128,128", "half way, rounded")
eq(table.concat(m[1][2], ","), "150,100,100", "each channel")

-- MapPalettes.bgSet with a blend: the two periods' sets mixed, only for a
-- map that follows the clock and only from the period now.
local calls = {}
local realBgSet = MapPalettes.bgSet
MapPalettes.bgSet = function(_, _, daytime)
  calls[#calls + 1] = daytime
  local v = daytime == "DAY" and 0 or 240
  return { { { v, v, v } } }
end
Dusk.bgSetWrapped = nil
Dusk.wrapBgSet()
Dusk.current = { from = "DAY", to = "EVE", t = 0.25, step = 2 }
local set = MapPalettes.bgSet({}, {}, "DAY")
eq(set[1][1][1], 60, "a quarter of the way to the evening")
eq(calls[#calls], "DAY", "the period's own set is the last one resolved (the objects' rows)")
eq(MapPalettes.bgSet({}, { palette = "PALETTE_DAY" }, "DAY")[1][1][1], 0, "a pinned map keeps its colours")
eq(MapPalettes.bgSet({}, {}, "NITE")[1][1][1], 240, "another period's bake is not blended")
Dusk.current = nil
eq(MapPalettes.bgSet({}, {}, "DAY")[1][1][1], 0, "no blend: the period's own")
MapPalettes.bgSet = realBgSet

-- The world's wraps: a step change answers "changed" and keys the bake.
local World = require("src.world.gen2.World")
check(Dusk.install(World), "installed")
local w = setmetatable({ map = { id = "NEW_BARK_TOWN", def = {} },
  maps = { NEW_BARK_TOWN = {}, ROOM = { palette = "PALETTE_DAY" } }, daytime = "DAY", tod = "DAY", h = 16, m = 0 }, { __index = World })
w.hour = function(self) return self.h end
w.minute = function(self) return self.m end
w.timeOfDay = function() return "DAY" end
w.applySpritePalette = function() end
local function apply() return w:applyPalettes() end
apply()
w.m = 40
check(apply(), "16:40: a new step re-bakes")
check(not apply(), "the same step: nothing")
local key = w:mapCacheKey("NEW_BARK_TOWN")
check(key:find("dusk:DAY>EVE:2", 1, true) ~= nil, "the bake's key carries the step (" .. key .. ")")
check(not w:mapCacheKey("ROOM"):find("dusk", 1, true), "a pinned map's key does not")
w.clockHour = 16
check(apply(), "a driver's pin: the blend goes")
eq(w.cartDuskStep, nil, "no step")

print(("polished cart dusk: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
