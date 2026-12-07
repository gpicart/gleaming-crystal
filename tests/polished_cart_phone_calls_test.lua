-- The random calls at half the ROM's wait (cart/runtime/PhoneCalls.lua), on
-- the engine's own Phone module and its countdown, with a fake clock.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Phone = require("src.core.gen2.Phone")
local PhoneCalls = require("cart.runtime.PhoneCalls")
local Patch = require("cart.runtime.Patch")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the table
local engine = Phone.RECEIVE_CALL_DELAYS
eq(table.concat(engine, ","), "20,10,5,3", "the engine's delays are the ROM's .ReceiveCallDelays")
eq(#PhoneCalls.DELAYS, #engine, "one delay for each of the engine's cycles")
for i, mins in ipairs(engine) do
  eq(PhoneCalls.DELAYS[i], math.ceil(mins / 2), ("delay %d is half the ROM's, rounded up"):format(i))
end

local said
local Log = { say = function(fmt, ...) said = fmt:format(...) end }
eq(PhoneCalls.apply(Log, Phone), true, "applied")
eq(Phone.RECEIVE_CALL_DELAYS, PhoneCalls.DELAYS, "the engine reads the cart's delays")
check(said and said:find("10, 5, 3, 2", 1, true), "the log names the delays")
check(Patch.isRecorded(Phone, "RECEIVE_CALL_DELAYS"), "swapped through Patch")
eq(PhoneCalls.apply(Log, Phone), false, "once")

-- ------------------------------------------------- the engine's countdown
local function clock(minute) return { clock = { day = 1, hour = 10, minute = minute } } end
local save = {}
Phone.initReceiveDelay(save, clock(0))
eq(Phone.state(save).delayMins, 10, "after a call or a load: 10 minutes, not 20")
eq(Phone.checkReceiveCallTimer(save, clock(9)), false, "9 minutes on: no call yet")
eq(Phone.checkReceiveCallTimer(save, clock(10)), true, "10 minutes on: the timer runs out")
eq(Phone.state(save).delayMins, 5, "a lost coin flip waits 5 more")
eq(Phone.checkReceiveCallTimer(save, clock(15)), true, "then runs out again")
eq(Phone.state(save).delayMins, 3, "then 3")
eq(Phone.checkReceiveCallTimer(save, clock(18)), true, "and again")
eq(Phone.state(save).delayMins, 2, "then 2")
eq(Phone.checkReceiveCallTimer(save, clock(20)), true, "and again")
eq(Phone.state(save).delayMins, 2, "2 from then on")

-- The expected wait for a call with the engine's 50% coin flip: about half
-- the ROM's (27 minutes before, 13.75 now).
local function expected(delays)
  local total, p = 0, 1
  for i = 1, #delays - 1 do total = total + p * delays[i]; p = p / 2 end
  return total + p * delays[#delays] * 2
end
eq(expected(engine), 27, "the ROM's average wait")
eq(expected(PhoneCalls.DELAYS), 13.75, "the cart's average wait")

-- ------------------------------------------------------------ rollback
Patch.rollback()
eq(Phone.RECEIVE_CALL_DELAYS, engine, "a stopped load puts the engine's table back")

print(("polished cart phone calls: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
