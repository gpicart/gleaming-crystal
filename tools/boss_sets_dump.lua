-- Prints the written boss teams (cart/runtime/battle/challenge/BossSets.lua)
-- as JSON, for tools/boss_report.sh and tools/boss_report.py.  Run with
-- LuaJIT from the repository's root:
--
--   luajit tools/boss_sets_dump.lua [wave,wave...]
--
-- Without waves, every team.  Each team: id, wave, badges, plan, and its
-- rows (species, add, item, ability, nature, moves, was, why, up).
package.path = "./?.lua;./?/init.lua;" .. package.path
local BossSets = require("cart.runtime.battle.challenge.BossSets")

local want
if arg[1] and arg[1] ~= "" then
  want = {}
  for w in arg[1]:gmatch("[^,%s]+") do want[w] = true end
end

local function str(s)
  return '"' .. tostring(s):gsub('[%c"\\]', function(c) return string.format("\\u%04x", c:byte()) end) .. '"'
end
local function list(t, f)
  local out = {}
  for _, x in ipairs(t or {}) do out[#out + 1] = f(x) end
  return "[" .. table.concat(out, ",") .. "]"
end

local ids = {}
for id in pairs(BossSets.TEAMS) do
  if not want or want[BossSets.WAVE_OF[id]] then ids[#ids + 1] = id end
end
table.sort(ids)
local teams = {}
for _, id in ipairs(ids) do
  local team = BossSets.TEAMS[id]
  local rows = list(team, function(r)
    local f = { '"species":' .. str(r[1]), '"item":' .. str(r.item or ""), '"ability":' .. str(r.ability or ""),
      '"nature":' .. str(r.nature or ""), '"moves":' .. list(r.moves, str), '"add":' .. tostring(r.add or 0) }
    if r.was then f[#f + 1] = '"was":' .. str(r.was) end
    if r.why then f[#f + 1] = '"why":' .. str(r.why) end
    if r.up then
      local ups, keys = {}, {}
      for k in pairs(r.up) do keys[#keys + 1] = k end
      table.sort(keys)
      for _, k in ipairs(keys) do ups[#ups + 1] = str(k) .. ":" .. list(r.up[k], str) end
      f[#f + 1] = '"up":{' .. table.concat(ups, ",") .. "}"
    end
    return "{" .. table.concat(f, ",") .. "}"
  end)
  teams[#teams + 1] = ("{\"id\":%s,\"wave\":%s,\"badges\":%d,\"plan\":%s,\"rows\":%s}"):format(str(id),
    str(BossSets.WAVE_OF[id]), team.badges or 0, str(team.plan or ""), rows)
end
print("[" .. table.concat(teams, ",\n") .. "]")
