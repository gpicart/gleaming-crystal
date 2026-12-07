-- The double faint's guard (phase 34, PR 2; cart/runtime/battle/DoubleFaint.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local DoubleFaint = require("cart.runtime.battle.DoubleFaint")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end
local function kinds(events)
  local t = {}
  for _, e in ipairs(events) do t[#t + 1] = e.kind end
  return table.concat(t, ",")
end
local function turn()
  return { { kind = "move" }, { kind = "faint" }, { kind = "choose-switch" }, { kind = "message" },
    { kind = "faint" }, { kind = "trainer-return" } }
end

local won = { over = true, outcome = "win", pendingSwitch = true }
eq(kinds(DoubleFaint.filter(won, turn())), "move,faint,message,faint,trainer-return", "a won turn loses its list")
eq(won.pendingSwitch, nil, "and the pending switch")
eq(DoubleFaint.state.dropped, 1, "counted")

local on = { over = false, pendingSwitch = true }
eq(kinds(DoubleFaint.filter(on, turn())), "move,faint,choose-switch,message,faint,trainer-return",
  "a turn that goes on keeps it")
eq(on.pendingSwitch, true, "and the pending switch")
local lost = { over = true, outcome = "lose" }
eq(#DoubleFaint.filter(lost, turn()), 6, "a lost one too")
eq(DoubleFaint.filter(won, nil), nil, "no events, nothing")

-- The patch goes around closeTurn once.
local calls = 0
local B = { closeTurn = function(_, events) calls = calls + 1 return events end }
DoubleFaint.patch(B)
DoubleFaint.patch(B)
local out = B.closeTurn({ over = true, outcome = "win" }, turn())
eq(calls, 1, "closeTurn wrapped once")
eq(#out, 5, "through the patch")

print(("polished cart double faint: %d/%d checks passed"):format(passed, total))
if passed ~= total then os.exit(1) end
