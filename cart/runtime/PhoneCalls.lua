-- How often the registered trainers ring at random.
--
-- engine/overworld/time.asm's .ReceiveCallDelays waits 20 real minutes for
-- the first random call, then 10, 5 and 3 while each expiry loses the 50%
-- coin flip of CheckPhoneCall, and starts over at 20 after every call.
-- That is about one call every 25 to 30 minutes of walking, less in the 177
-- maps with no signal, and in playtest it felt like nobody ever called.  The
-- cart halves every delay, so a call comes about every 13 to 15 minutes; the
-- coin flip, the signal check and who may call stay the engine's.
--
-- The engine reads Phone.RECEIVE_CALL_DELAYS by name each time it restarts
-- the countdown (Phone.nextReceiveDelay), so swapping the table is enough.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local PhoneCalls = {}

-- Half of { 20, 10, 5, 3 }, rounded up to whole minutes (the countdown
-- counts whole minutes), indexed by wTimeCyclesSinceLastCall (0..3).
PhoneCalls.DELAYS = { 10, 5, 3, 2 }

function PhoneCalls.apply(Log, Phone)
  if not Phone then
    local _
    _, Phone = Patch.require("src.core.gen2.Phone")
  end
  if Phone.RECEIVE_CALL_DELAYS == PhoneCalls.DELAYS then return false end
  Patch.swap(Phone, "RECEIVE_CALL_DELAYS", PhoneCalls.DELAYS)
  if Log then
    Log.say("phone: random calls after %s minutes (the ROM's 20, 10, 5, 3)",
      table.concat(PhoneCalls.DELAYS, ", "))
  end
  return true
end

return PhoneCalls
