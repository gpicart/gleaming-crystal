-- Every trainer row under LEVEL SCALING All, at a few references: which
-- Pokemon stay unevolved past the level their own rows are due at, with
-- the rules before and after 2026-11-18 (a Beauty's Sunkern raised to 33
-- stayed a Sunkern: every row that is not a level row counted from 34).
--
--   luajit tools/scaling_evolutions_report.lua CACHE [--list]
--
-- CACHE is the cart's Polished cache (mod_cache/gleaming_crystal/
-- polished-vN, or its data/generated).  "Overdue": after the raise, the
-- species still has a row due at or under its level (a level row, the
-- Linking Cord's 37, or Scaling.otherLevel's) and is not holding an
-- Everstone, judged by the new levels for both columns.  Rows the raise does not touch (raise 0) are the ROM's choice
-- and counted apart.  --list prints the overdue ones of the new rules.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local Scaling = require("cart.runtime.battle.Scaling")

local root, list
for _, a in ipairs(arg) do
  if a == "--list" then list = true elseif not root then root = a end
end
if not root then
  io.stderr:write("usage: luajit tools/scaling_evolutions_report.lua CACHE [--list]\n")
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

-- The old rules: every other row from 34, no babies, no gap.
local NEW = { levels = Scaling.OTHER_LEVELS, babies = Scaling.BABIES, gap = Scaling.STAGE_GAP }
local OLD = { levels = {}, babies = {}, gap = -1000 }
local function use(r) Scaling.OTHER_LEVELS, Scaling.BABIES, Scaling.STAGE_GAP = r.levels, r.babies, r.gap end

-- The lowest level a row of `species` is due at, or nil.
local function due(species)
  local best
  for _, row in ipairs(pokemon[species] and pokemon[species].evolutions or {}) do
    local l
    if row.item == "LINKING_CORD" then l = Scaling.CORD_LEVEL
    elseif row.method == "EVOLVE_LEVEL" or row.method == "EVOLVE_STAT" then l = tonumber(row.level)
    else l = Scaling.otherLevel(pokemon, species, row) end
    if l and (not best or l < best) then best = l end
  end
  return best
end

local entries = {}
local classIds = {}
for id in pairs(trainers.classes) do classIds[#classIds + 1] = id end
table.sort(classIds)
for _, id in ipairs(classIds) do
  local class = trainers.classes[id]
  for member, t in ipairs(class.trainers or {}) do
    local prebuilt = false
    for _, row in ipairs(t.party or {}) do if row.stats then prebuilt = true end end
    if not prebuilt and #(t.party or {}) > 0 then
      entries[#entries + 1] = { class = class, classId = id, trainer = t, member = member }
    end
  end
end

local REFERENCES = { 20, 30, 40, 50, 60, 70 }
local function run(rules, reference, out)
  use(rules)
  local count, untouched = 0, 0
  for _, e in ipairs(entries) do
    local party = {}
    for i, row in ipairs(e.trainer.party) do party[i] = { level = tonumber(row.level) or 1 } end
    local raise = Scaling.trainerShift({ levelScaling = "all" }, Scaling.isBoss(e.class), reference, party)
    if Scaling.NO_RAISE[e.trainer.id] then raise = 0 end
    local seed = Scaling.trainerSeed({ class = e.class, member = e.member })
    for _, row in ipairs(e.trainer.party) do
      local from = tonumber(row.level) or 1
      local to = math.min(Scaling.MAX_LEVEL, from + raise)
      local species = row.species
      if raise > 0 then
        species = Scaling.evolve(pokemon, row.species, from, to, { item = row.item, trainer = true, seed = seed })
      end
      use(NEW)
      local d = due(species)
      use(rules)
      if d and to >= d and row.item ~= "EVERSTONE" then
        if raise > 0 then
          count = count + 1
          if out then out[#out + 1] = string.format("%-14s %-14s %-11s %3d -> %3d  %s (due %d)",
            e.classId, e.trainer.id, row.species, from, to, species, d) end
        else
          untouched = untouched + 1
        end
      end
    end
  end
  use(NEW)
  return count, untouched
end

print(string.format("%d trainers (prebuilt teams left out); LEVEL SCALING All", #entries))
print("reference   overdue before   overdue after   ROM rows overdue, not raised")
for _, r in ipairs(REFERENCES) do
  local before = run(OLD, r)
  local after, untouched = run(NEW, r)
  print(string.format("%9d   %14d   %13d   %d", r, before, after, untouched))
end
if list then
  for _, r in ipairs(REFERENCES) do
    local out = {}
    run(NEW, r, out)
    print(string.format("\nreference %d: %d overdue", r, #out))
    for _, line in ipairs(out) do print("  " .. line) end
  end
end

-- Where the two rules give a different species.
local function finals(rules, reference)
  use(rules)
  local out = {}
  for _, e in ipairs(entries) do
    local party = {}
    for i, row in ipairs(e.trainer.party) do party[i] = { level = tonumber(row.level) or 1 } end
    local raise = Scaling.trainerShift({ levelScaling = "all" }, Scaling.isBoss(e.class), reference, party)
    if Scaling.NO_RAISE[e.trainer.id] then raise = 0 end
    local seed = Scaling.trainerSeed({ class = e.class, member = e.member })
    for i, row in ipairs(e.trainer.party) do
      local from = tonumber(row.level) or 1
      local to = math.min(Scaling.MAX_LEVEL, from + raise)
      local species = raise > 0 and Scaling.evolve(pokemon, row.species, from, to,
        { item = row.item, trainer = true, seed = seed }) or row.species
      out[#out + 1] = { key = e.trainer.id .. "#" .. i, row = row.species, from = from, to = to, species = species }
    end
  end
  use(NEW)
  return out
end
print("\nreference   species changed by the new rules (sooner / later)")
local detail = {}
for _, r in ipairs(REFERENCES) do
  local a, b = finals(OLD, r), finals(NEW, r)
  local n, pairs_ = 0, {}
  for i = 1, #a do
    if a[i].species ~= b[i].species then
      n = n + 1
      local k = string.format("%s %s->%s (old %s)", b[i].row, tostring(b[i].to), b[i].species, a[i].species)
      pairs_[k] = (pairs_[k] or 0) + 1
    end
  end
  print(string.format("%9d   %d", r, n))
  detail[#detail + 1] = { r = r, pairs = pairs_ }
end
if list then
  for _, d in ipairs(detail) do
    local keys = {}
    for k in pairs(d.pairs) do keys[#keys + 1] = k end
    table.sort(keys)
    print("\nreference " .. d.r .. ":")
    for _, k in ipairs(keys) do print(string.format("  %3dx %s", d.pairs[k], k)) end
  end
end
