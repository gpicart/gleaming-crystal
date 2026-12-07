-- Phase 32, PR 10: one save's row for tools/longrun.sh --pack's table.
--
--   luajit tools/save_row.lua FILE.save
--
-- Prints the save's Johto and Kanto badges, its party (species and level),
-- money and map, separated by tabs.  No LOVE, no ROM; run from the
-- repository's root.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
if not rawget(_G, "love") then
  local ok = pcall(require, "tests.love_stub")
  if not ok then rawset(_G, "love", { filesystem = {}, math = { random = math.random } }) end
end
local SaveSerializer = require("src.core.SaveSerializer")

local f = assert(io.open(assert(arg[1], "a save file"), "r"))
local save = SaveSerializer.decode(f:read("*a"))
f:close()

local function count(t)
  local n = 0
  for _, v in pairs(t or {}) do if v then n = n + 1 end end
  return n
end
local player = save.player or {}
local party = {}
for _, mon in ipairs(save.party or {}) do
  party[#party + 1] = (mon.isEgg or mon.egg) and "Egg" or (tostring(mon.species) .. " L" .. tostring(mon.level))
end
print(table.concat({
  ("%d + %d"):format(count(player.badges), count(player.kantoBadges)),
  table.concat(party, ", "),
  tostring(tonumber(player.money) or 0),
  tostring((save.position or {}).map),
}, "\t"))
