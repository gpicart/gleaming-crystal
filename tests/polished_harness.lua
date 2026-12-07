-- The check/eq pair every Polished suite used to define for itself (phase
-- 38, PR 3; the audit's C4).  Named polished_harness so it never shadows
-- gen1recomp's own tests.harness.
--
--   local checks = require("tests.polished_harness").new()
--   local check, eq = checks.check, checks.eq
--   ...
--   print(("polished cart x: %d/%d checks passed"):format(checks.passed, checks.total))
--   if checks.passed ~= checks.total then os.exit(1) end
local Harness = {}

function Harness.new()
  local H = { passed = 0, total = 0 }
  function H.check(cond, label)
    H.total = H.total + 1
    if cond then H.passed = H.passed + 1 else print("FAIL: " .. label) end
  end
  function H.eq(a, b, label)
    H.check(a == b, label .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")")
  end
  return H
end

return Harness
