-- One prefix for every line the cart prints, so a driver or a player's log
-- can be grepped for it.
local Log = {}

Log.PREFIX = "[polished] "

function Log.say(fmt, ...)
  print(Log.PREFIX .. fmt:format(...))
end

return Log
