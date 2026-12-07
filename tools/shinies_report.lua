-- Every trainer with a shiny Pokemon, as cart/runtime/battle/Shinies.lua
-- picks it, read from a Polished cache, so the list can be read before a
-- change is merged (docs/dev/trainer-shinies-plan.md).
--
--   luajit tools/shinies_report.lua CACHE [--summary]
--
-- CACHE is the cart's Polished cache (mod_cache/gleaming_crystal/
-- polished-vN, or its data/generated).  The cart's own classes and parties
-- (Cap and Laser, the Orange Islands) go in as the cart puts them, before
-- the list is read.  One line a battle: why (ROM, BOSS, DRAW), the class,
-- the trainer's id and name, the maps whose objects start it (the ROM's
-- classes only), the slot and its species.  The ROM's rows are read, so
-- the RANDOMIZER, LEVEL SCALING and DIFFICULTY's added slots are not run.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local Shinies = require("cart.runtime.battle.Shinies")
local Scaling = require("cart.runtime.battle.Scaling")

local root, summaryOnly
for _, a in ipairs(arg) do
  if a == "--summary" then summaryOnly = true elseif not root then root = a end
end
if not root then
  io.stderr:write("usage: luajit tools/shinies_report.lua CACHE [--summary]\n")
  os.exit(2)
end
local function load(name, optional)
  for _, dir in ipairs({ root .. "/data/generated", root }) do
    local f = io.open(dir .. "/" .. name .. ".lua", "r")
    if f then f:close() return dofile(dir .. "/" .. name .. ".lua") end
  end
  if optional then return nil end
  io.stderr:write("no " .. name .. ".lua under " .. root .. "\n")
  os.exit(2)
end
local trainers, pokemon = load("trainers"), load("pokemon")
local maps = load("maps", true)
require("cart.runtime.Rivals").prepare(trainers)
require("cart.runtime.OrangeGyms").prepare(trainers)

-- class index:member -> the maps whose trainer objects start it.
local where = {}
for mapId, map in pairs(maps and (maps.maps or maps) or {}) do
  if type(map) == "table" then
    for _, o in ipairs(map.objects or {}) do
      local t = o.trainer
      if type(t) == "table" and t.class and t.id then
        local key = t.class .. ":" .. t.id
        where[key] = where[key] or {}
        where[key][mapId] = true
      end
    end
  end
end
local function mapsOf(class, tr)
  local set = where[tostring(class.index) .. ":" .. tostring(tr.index)]
  if not set then return "-" end
  local out = {}
  for id in pairs(set) do out[#out + 1] = id end
  table.sort(out)
  return table.concat(out, ",")
end

local rootOf = Shinies.roots(pokemon)
local classIds = {}
for id in pairs(trainers.classes) do classIds[#classIds + 1] = id end
table.sort(classIds)
local count = { ROM = 0, BOSS = 0, DRAW = 0, battles = 0 }
local drawn, ordinaryNames = {}, {}
for _, id in ipairs(classIds) do
  local class = trainers.classes[id]
  local list = {}
  for _, tr in pairs(class.trainers or {}) do if type(tr) == "table" then list[#list + 1] = tr end end
  table.sort(list, function(a, b) return (tonumber(a.index) or 0) < (tonumber(b.index) or 0) end)
  for _, tr in ipairs(list) do
    count.battles = count.battles + 1
    local rows = tr.party or {}
    if Shinies.ordinary(class, Scaling.isBoss) then ordinaryNames[id .. ":" .. Shinies.key(class, tr)] = true end
    local why, slot
    for i, row in ipairs(rows) do
      if row.personality and (row.personality.raw or 0) >= 128 then why, slot = "ROM", i break end
    end
    if not why then
      slot = Shinies.slot(class, tr, rootOf, { isBoss = Scaling.isBoss })
      if slot then why = Shinies.BOSSES[id] and "BOSS" or "DRAW" end
    end
    if why then
      count[why] = count[why] + 1
      if why ~= "BOSS" and Shinies.ordinary(class, Scaling.isBoss) then
        drawn[id .. ":" .. Shinies.key(class, tr)] = true
      end
      if not summaryOnly then
        print(("%-4s %-14s %-14s %-12s slot %d %-12s %s"):format(why, id, tostring(tr.id), tostring(tr.name),
          slot, tostring(rows[slot].species), mapsOf(class, tr)))
      end
    end
  end
end
local names, withOne = 0, 0
for _ in pairs(ordinaryNames) do names = names + 1 end
for _ in pairs(drawn) do withOne = withOne + 1 end
print(("battles %d: ROM %d, BOSS %d, DRAW %d; ordinary trainers (by name) %d, with a shiny %d"):format(
  count.battles, count.ROM, count.BOSS, count.DRAW, names, withOne))
