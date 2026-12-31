-- The levels the daily outbreak goes by (Outbreaks.lua).
--
-- The outbreak takes a grass slot at that slot's level, so a species has to
-- fit it: no Arbok, which Ekans becomes at 22, at level 3 on Route 29.  A
-- species fits a route when
--
--   * levelling up could have made it by the route's level (`reach`, the
--     lowest over morning, day and night), and
--   * it is met somewhere in the wild at most SPAN levels above the route's
--     (`met`, the highest over them): this one leaves out the Pokemon a
--     stone or a trade makes, and the strong ones of the last caves.
--
-- Polished's level bytes above 100 follow the badges (Encounters.level), so
-- the tables keep the bytes and the level is read for a badge count.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.OutbreakLevels"):gsub("OutbreakLevels$", "")

local Levels = {}

Levels.SPAN = 10
Levels.UNKNOWN = 100

local function encounters() return require(ROOT .. "Encounters") end

-- The pre-evolutions of each species: { into -> { { name, level } } }, the
-- level 0 when levelling up is not what evolves it (a stone, friendship).
local function preEvolutions(pokemon)
  local from = {}
  for name, def in pairs(pokemon) do
    for _, row in ipairs(type(def) == "table" and def.evolutions or {}) do
      if row.into and row.into ~= name then
        local byLevel = row.method == "EVOLVE_LEVEL" or row.method == "EVOLVE_STAT"
        from[row.into] = from[row.into] or {}
        table.insert(from[row.into], { name = name, level = byLevel and tonumber(row.level) or 0 })
      end
    end
  end
  return from
end

-- { species -> the lowest level it can have by levelling up from its first
-- stage }, for the species that evolve from another.
function Levels.reach(pokemon)
  local from = preEvolutions(pokemon)
  local function lowest(species, depth)
    local best
    for _, pre in ipairs(depth <= 4 and from[species] or {}) do
      local level = math.max(pre.level, lowest(pre.name, depth + 1))
      if best == nil or level < best then best = level end
    end
    return best or 0
  end
  local out = {}
  for species in pairs(from) do out[species] = lowest(species, 0) end
  return out
end

-- Adds `byte` to a species' or a slot's bytes: { fixed = the lowest plain
-- level, byBadges = the lowest badge byte }.  Badge bytes keep their order
-- at every badge count, so the lowest of each is enough.
local function note(row, byte)
  local key = byte > encounters().MAX_LEVEL and "byBadges" or "fixed"
  if row[key] == nil or byte < row[key] then row[key] = byte end
end

-- { species -> bytes } over the encounter tables of `kinds`, plain forms.
function Levels.met(tables, kinds)
  local out, seen = {}, {}
  local function walk(t)
    if seen[t] then return end
    seen[t] = true
    if type(t.species) == "string" and not t.form then
      out[t.species] = out[t.species] or {}
      note(out[t.species], tonumber(t.level) or Levels.UNKNOWN)
    end
    for _, v in pairs(t) do
      if type(v) == "table" then walk(v) end
    end
  end
  for _, kind in ipairs(kinds) do
    if type(tables[kind]) == "table" then walk(tables[kind]) end
  end
  return out
end

-- The level bytes of a grass row's slot `index`, one per time of day.
function Levels.slotBytes(row, index, tods)
  local out = {}
  for _, tod in ipairs(tods) do
    local slot = row.slots[tod] and row.slots[tod][index]
    if slot and tonumber(slot.level) then out[#out + 1] = tonumber(slot.level) end
  end
  return out
end

-- The lowest and the highest level of `bytes` at `badges` badges.
function Levels.range(bytes, badges, base)
  local low, high
  for _, byte in ipairs(bytes or {}) do
    local level = encounters().level(byte, badges, base)
    low = math.min(low or level, level)
    high = math.max(high or level, level)
  end
  return low or 0, high or 0
end

-- Does `species` fit a route whose slot goes from `low` to `high`?
-- `levels` = { reach, met, base }.
function Levels.fits(levels, species, low, high, badges)
  if (levels.reach[species] or 0) > low then return false end
  local met = levels.met[species] or {}
  local lowest = Levels.range({ met.fixed or met.byBadges, met.fixed and met.byBadges }, badges, levels.base)
  return lowest <= high + Levels.SPAN
end

return Levels
