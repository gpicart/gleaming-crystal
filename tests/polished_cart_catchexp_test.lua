-- Playtest fix: the EXP of a catch is told right after "Gotcha!" and the
-- cleared sprites, before the #DEX (GiveExperiencePointsAfterCatch,
-- engine/items/item_effects.asm).  A stand-in catch site.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Experience = require("cart.runtime.battle.Experience")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local BattleState = {}
BattleState.__index = BattleState
function BattleState:push(item) self.queue[#self.queue + 1] = item end
function BattleState:pushCaught(_enemy)
  self:push({ kind = "message", text = "Gotcha!" })
  self:push({ kind = "clear-sprites" })
  if not self.knew then self:push({ kind = "dex-entry" }) end
  self:push({ kind = "naming" })
  return "done"
end
Experience.catchLines(BattleState)

local function site(events, knew)
  local pending = events
  return setmetatable({ queue = {}, knew = knew, battle = {
    takeEvents = function() local out = pending pending = {} return out end } }, BattleState)
end
local function kinds(s)
  local out = {}
  for _, q in ipairs(s.queue) do out[#out + 1] = q.kind end
  return table.concat(out, ",")
end

local s = site({ { kind = "experience" }, { kind = "level" }, { kind = "learn" } })
eq(s:pushCaught({}), "done", "the site's answer kept")
eq(kinds(s), "message,clear-sprites,experience,level,learn,dex-entry,naming", "EXP after Gotcha, before the dex")
eq(rawget(s, "push"), nil, "the site's push restored")
s = site({}, true)
s:pushCaught({})
eq(kinds(s), "message,clear-sprites,naming", "no EXP: the site as it was")

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
