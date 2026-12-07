-- The low-HP alarm stops after three seconds (cart/runtime/ui/Hud.lua;
-- playtest 2026-11-16).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Hud = require("cart.runtime.ui.Hud")
local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local red = true
local BS = { lowHealthAlarmActive = function() return red end }
Hud.patchAlarm(BS)
local s = {}
local on = 0
for _ = 1, 300 do if BS.lowHealthAlarmActive(s) then on = on + 1 end end
eq(on, Hud.ALARM_FRAMES, "the alarm sounds for three seconds, then stops")
eq(Hud.ALARM_FRAMES, 180, "three seconds")
red = false
check(not BS.lowHealthAlarmActive(s), "out of the red: quiet")
red = true
check(BS.lowHealthAlarmActive(s), "back in the red: it sounds again")

print(("polished cart alarm: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
