-- Team Rocket's teams before and after the rewrite (docs/dev/rocket-teams-plan.md):
-- each species line's share of the Rocket Pokemon, ROM's rows against
-- RocketTeams.TEAMS.  The count is the plan's: every Rocket row but
-- Giovanni's and Jessie & James's.
--
--   luajit tools/rocket_report.lua CACHE
--
-- CACHE is the cart's Polished cache (mod_cache/gleaming_crystal/
-- polished-vN, or its data/generated).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local RocketTeams = require("cart.runtime.RocketTeams")

local root = arg[1]
if not root then
  io.stderr:write("usage: luajit tools/rocket_report.lua CACHE\n")
  os.exit(2)
end
local function load(name)
  for _, dir in ipairs({ root .. "/data/generated", root }) do
    local f = io.open(dir .. "/" .. name .. ".lua", "r")
    if f then f:close() return dofile(dir .. "/" .. name .. ".lua") end
  end
  io.stderr:write("no " .. name .. ".lua under " .. root .. "\n")
  os.exit(2)
end
local pokemon, trainers = load("pokemon"), load("trainers")
pokemon = pokemon.pokemon or pokemon

-- A species' line: its first stage (the species no row evolves from).
local from = {}
for name, def in pairs(pokemon) do
  for _, row in ipairs(type(def) == "table" and def.evolutions or {}) do
    if row.into and row.into ~= name and not from[row.into] then from[row.into] = name end
  end
  for _, f in pairs(type(def) == "table" and def.forms or {}) do
    for _, row in ipairs(type(f) == "table" and f.evolutions or {}) do
      if row.into and row.into ~= name and not from[row.into] then from[row.into] = name end
    end
  end
end
local function line(species)
  local s, n = species, 0
  while from[s] and n < 4 do s, n = from[s], n + 1 end
  return s
end

local CLASSES = { "GRUNTM", "GRUNTF", "ROCKET_SCIENTIST", "PROTON", "PETREL", "ARCHER", "ARIANA" }
local function count()
  local by, total, teams = {}, 0, 0
  for _, c in ipairs(CLASSES) do
    for _, tr in pairs(trainers.classes[c].trainers) do
      if #(tr.party or {}) > 0 then teams = teams + 1 end
      for _, row in ipairs(tr.party or {}) do
        local l = line(row.species)
        by[l] = (by[l] or 0) + 1
        total = total + 1
      end
    end
  end
  return by, total, teams
end

local beforeBy, beforeTotal, teams = count()
RocketTeams.prepare(trainers)
local afterBy, afterTotal = count()

local lines = {}
for l in pairs(beforeBy) do lines[l] = true end
for l in pairs(afterBy) do lines[l] = true end
local list = {}
for l in pairs(lines) do list[#list + 1] = l end
table.sort(list, function(a, b)
  local x, y = afterBy[a] or 0, afterBy[b] or 0
  if x ~= y then return x > y end
  if (beforeBy[a] or 0) ~= (beforeBy[b] or 0) then return (beforeBy[a] or 0) > (beforeBy[b] or 0) end
  return a < b
end)
print(("%d teams, %d Pokemon (before %d)"):format(teams, afterTotal, beforeTotal))
print(("%-12s %8s %8s"):format("line", "before", "after"))
for _, l in ipairs(list) do
  print(("%-12s %8d %8d"):format(l, beforeBy[l] or 0, afterBy[l] or 0))
end
local four = { RATTATA = true, ZUBAT = true, KOFFING = true, GRIMER = true }
local b, a = 0, 0
for l in pairs(four) do b, a = b + (beforeBy[l] or 0), a + (afterBy[l] or 0) end
print(("Rattata, Zubat, Koffing and Grimer: %d (%.0f%%) before, %d (%.0f%%) after; %d lines before, %d after"):format(
  b, 100 * b / beforeTotal, a, 100 * a / afterTotal, (function() local n = 0 for _ in pairs(beforeBy) do n = n + 1 end return n end)(),
  (function() local n = 0 for _ in pairs(afterBy) do n = n + 1 end return n end)()))
for _, e in ipairs(RocketTeams.state.errors or {}) do print("refused: " .. e) end
