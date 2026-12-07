-- The batches of the learnset audit (docs/dev/learnset-audit-plan.md, "The
-- PRs"): each evolution line goes in the batch of the place it is first
-- met in the wild.  For tools/learnset_report.lua and the tests; the game
-- does not use it.
--
--   A  Johto, early: met with 0 or 1 badge
--   B  Johto, middle: 2 to 4 badges
--   C  Johto, late: 5 badges to the League
--   D  Kanto and the islands
--   E  legendaries, and every line not met in the wild (fossils, gifts,
--      trades)
local Batches = {}

-- The badges the player has when a place is first reached, by landmark
-- (Polished's landmarks, in its own order).  A hand reading of the game's
-- route, not a measurement: a place reached earlier than the number says
-- only moves a line to an earlier batch.  Kanto is 9, the islands 10;
-- a landmark not listed is 11 (the special places).
Batches.STAGE = {
  NEW_BARK_TOWN = 0, ROUTE_29 = 0, CHERRYGROVE_CITY = 0, ROUTE_30 = 0, ROUTE_31 = 0,
  VIOLET_CITY = 0, SPROUT_TOWER = 0, VIOLET_OUTSKIRTS = 0, RUINS_OF_ALPH = 0, ROUTE_46 = 0, DARK_CAVE = 0,
  ROUTE_32 = 1, UNION_CAVE = 1, ROUTE_33 = 1, AZALEA_TOWN = 1, SLOWPOKE_WELL = 1,
  ILEX_FOREST = 2, ROUTE_34 = 2, GOLDENROD_CITY = 2, GOLDENROD_HARBOR = 2, MAGNET_TUNNEL = 2,
  ROUTE_35 = 2, NATIONAL_PARK = 2,
  ROUTE_36 = 3, ROUTE_37 = 3, ECRUTEAK_CITY = 3, BELLCHIME_TRAIL = 3, BURNED_TOWER = 3,
  ROUTE_38 = 4, ROUTE_39 = 4, OLIVINE_CITY = 4, LIGHTHOUSE = 4, BATTLE_TOWER = 4, RUGGED_ROAD = 4,
  SNOWTOP_MOUNTAIN = 4, CHERRYGROVE_BAY = 4, ROUTE_32_COAST = 4, ROUTE_34_COAST = 4, ROUTE_35_COAST = 4,
  STORMY_BEACH = 4, MURKY_SWAMP = 4, ROUTE_40 = 4, ROUTE_41 = 4, WHIRL_ISLANDS = 4, CIANWOOD_CITY = 4,
  CLIFF_EDGE_GATE = 4, ROUTE_47 = 4, CLIFF_CAVE = 4, ROUTE_48 = 4, YELLOW_FOREST = 4, QUIET_CAVE = 4,
  ROUTE_42 = 6, MT_MORTAR = 6, MAHOGANY_TOWN = 6, ROUTE_43 = 6, LAKE_OF_RAGE = 6,
  ROUTE_44 = 7, ICE_PATH = 7, BLACKTHORN_CITY = 7, DRAGONS_DEN = 7, ROUTE_45 = 7, TIN_TOWER = 7,
  RADIO_TOWER = 7,
  ROUTE_27 = 8, TOHJO_FALLS = 8, ROUTE_26 = 8, VICTORY_ROAD = 8, ROUTE_23 = 8, POKEMON_LEAGUE = 8,
  INDIGO_PLATEAU = 8,
}
-- Maps whose landmark says too early: Dark Cave's Blackthorn side.
Batches.MAP_STAGE = { DARK_CAVE_BLACKTHORN_ENTRANCE = 7 }
-- What a kind of encounter needs: Surf (the fourth badge), the rods (the
-- Old Rod on Route 32, the Good Rod in Olivine, the Super Rod in Kanto),
-- Headbutt (Ilex Forest's tutor) and Rock Smash (Route 36).
Batches.NEEDS = { water = 4, old = 1, good = 4, super = 9, trees = 2, rocks = 3 }

-- Polished's landmark indexes: Kanto from Pallet Town (68) to Cinnabar Lab
-- (129) and the islands after it (130 on).
Batches.KANTO_FROM, Batches.ISLANDS_FROM = 68, 130
Batches.KANTO, Batches.ISLANDS, Batches.SPECIAL = 9, 10, 11

-- The legendary lines: batch E wherever they are met.
Batches.LEGENDARY = {
  ARTICUNO = true, ZAPDOS = true, MOLTRES = true, MEWTWO = true, MEW = true,
  RAIKOU = true, ENTEI = true, SUICUNE = true, LUGIA = true, HO_OH = true, CELEBI = true,
}

-- The batch of a first stage of the game (a number from STAGE), or E.
function Batches.letter(stage)
  if stage == nil then return "E" end
  if stage <= 1 then return "A" end
  if stage <= 4 then return "B" end
  if stage <= 8 then return "C" end
  if stage <= Batches.ISLANDS then return "D" end
  return "E"
end

-- The stage of a landmark record ({ id, index }).
function Batches.stageOf(landmark)
  if not landmark then return Batches.SPECIAL end
  local s = Batches.STAGE[landmark.id]
  if s then return s end
  local i = tonumber(landmark.index) or 0
  if i >= Batches.ISLANDS_FROM then return Batches.ISLANDS end
  if i >= Batches.KANTO_FROM then return Batches.KANTO end
  return Batches.SPECIAL
end

-- The evolution lines of `pokemon` (the cache's species table): each as
-- { root, species = { root, its evolutions, ... }, parent = { [id] = id } }
-- in Polished's species order; a species is in one line (its first
-- ancestor's).
function Batches.lines(pokemon)
  local ids, parent = {}, {}
  for id, mon in pairs(pokemon or {}) do
    if type(mon) == "table" and mon.baseStats and id ~= "EGG" then ids[#ids + 1] = id end
  end
  table.sort(ids, function(a, b) return pokemon[a].index < pokemon[b].index end)
  -- A form's own evolutions count too (Galarian Meowth into Perrserker).
  local function evolutionsOf(mon)
    local out = {}
    for _, evo in ipairs(mon.evolutions or {}) do out[#out + 1] = evo end
    local names = {}
    for name, rec in pairs(mon.forms or {}) do
      if type(rec) == "table" and rec.evolutions then names[#names + 1] = name end
    end
    table.sort(names)
    for _, name in ipairs(names) do
      for _, evo in ipairs(mon.forms[name].evolutions) do out[#out + 1] = evo end
    end
    return out
  end
  for _, id in ipairs(ids) do
    for _, evo in ipairs(evolutionsOf(pokemon[id])) do
      if evo.into and pokemon[evo.into] and not parent[evo.into] and evo.into ~= id then parent[evo.into] = id end
    end
  end
  local function root(id)
    local seen = {}
    while parent[id] and not seen[id] do seen[id] = true id = parent[id] end
    return id
  end
  local byRoot, order = {}, {}
  for _, id in ipairs(ids) do
    local r = root(id)
    if not byRoot[r] then
      byRoot[r] = { root = r, species = {}, parent = {} }
      order[#order + 1] = byRoot[r]
    end
  end
  -- Each line's species: the root, then breadth first.
  for _, line in ipairs(order) do
    local queue, seen = { line.root }, { [line.root] = true }
    local i = 1
    while queue[i] do
      local id = queue[i]
      line.species[#line.species + 1] = id
      for _, evo in ipairs(evolutionsOf(pokemon[id])) do
        local into = evo.into
        if into and pokemon[into] and not seen[into] and parent[into] == id then
          seen[into] = true
          line.parent[into] = id
          queue[#queue + 1] = into
        end
      end
      i = i + 1
    end
  end
  table.sort(order, function(a, b) return pokemon[a.root].index < pokemon[b.root].index end)
  return order
end

-- The species of an encounter table's slots, at any depth (by period,
-- by rod), each handed to `saw`.
local function slotsOf(slots, saw)
  for _, slot in pairs(slots or {}) do
    if type(slot) == "table" then
      if slot.species then saw(slot.species) else slotsOf(slot, saw) end
    end
  end
end

-- Every (species, map, need) of the encounter tables, to `visit`.
local function eachEncounter(e, visit)
  for _, key in ipairs({ "grass", "water", "swarmGrass", "swarmWater" }) do
    local need = key:find("ater") and Batches.NEEDS.water or 0
    for map, rec in pairs(e[key] or {}) do
      slotsOf(rec.slots, function(species) visit(species, rec.map or map, need) end)
    end
  end
  for map, group in pairs(e.fishMaps or {}) do
    for rod, list in pairs((e.fishGroups and e.fishGroups[group]) or {}) do
      if type(list) == "table" and Batches.NEEDS[rod] then
        slotsOf(list, function(species) visit(species, map, Batches.NEEDS[rod]) end)
      end
    end
  end
  for _, key in ipairs({ "trees", "rocks" }) do
    for map, set in pairs(e[key] or {}) do
      local s = e.treeSets and e.treeSets[set]
      if s then slotsOf(s, function(species) visit(species, map, Batches.NEEDS[key]) end) end
    end
  end
  -- The Bug-Catching Contest, in the National Park.
  for _, slot in ipairs(e.bugContest or {}) do visit(slot.species, "NATIONAL_PARK", 0) end
end

-- Where each species is first met in the wild: species -> { stage, map }.
-- `encounters`, `maps` and `landmarks` are the cache's tables.
function Batches.firstSeen(encounters, maps, landmarks)
  local byIndex = {}
  for _, lm in pairs((landmarks and landmarks.landmarks) or landmarks or {}) do
    if type(lm) == "table" and lm.index then byIndex[lm.index] = lm end
  end
  local function stageOfMap(map)
    if Batches.MAP_STAGE[map] then return Batches.MAP_STAGE[map] end
    local rec = maps and maps[map]
    return Batches.stageOf(rec and byIndex[rec.landmark])
  end
  local seen = {}
  eachEncounter(encounters or {}, function(species, map, need)
    if type(species) ~= "string" then return end
    local stage = math.max(stageOfMap(map), need)
    local now = seen[species]
    if not now or stage < now.stage or (stage == now.stage and map < now.map) then
      seen[species] = { stage = stage, map = map }
    end
  end)
  return seen
end

-- Each line with its batch: { root, species, batch, stage, map } in
-- Polished's species order.  A line is met where its earliest species is.
function Batches.assign(lines, seen)
  local out = {}
  for _, line in ipairs(lines) do
    local best
    for _, id in ipairs(line.species) do
      local s = seen[id]
      if s and (not best or s.stage < best.stage) then best = s end
    end
    local legendary = false
    for _, id in ipairs(line.species) do if Batches.LEGENDARY[id] then legendary = true end end
    local batch = legendary and "E" or Batches.letter(best and best.stage)
    out[#out + 1] = { root = line.root, species = line.species, parent = line.parent, batch = batch,
      stage = best and best.stage, map = best and best.map }
  end
  return out
end

return Batches
