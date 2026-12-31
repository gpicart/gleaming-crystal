-- Phase 20, PR 5: the daily outbreaks (cart/runtime/Outbreaks.lua).  Without
-- LOVE, on synthetic tables and, with POKEPORT_POLISHED_CACHE set, on the
-- cache's encounters.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Outbreaks = require("cart.runtime.Outbreaks")
local Randomizer = require("cart.runtime.Randomizer")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the pools
local function slots(list)
  local out = {}
  for i, s in ipairs(list) do out[i] = { species = s, level = i + 1 } end
  return out
end
local function grassRow(list)
  return { rates = { MORN = 10, DAY = 10, NITE = 10 },
    slots = { MORN = slots(list), DAY = slots(list), NITE = slots(list) } }
end
local encounters = {
  regions = { ROUTE_29 = "JOHTO", ROUTE_30 = "JOHTO", ROUTE_1 = "KANTO", ROUTE_49 = "ORANGE",
    DARK_CAVE = "JOHTO" },
  grass = {
    ROUTE_29 = grassRow({ "PIDGEY", "SENTRET", "PIDGEY", "SENTRET", "RATTATA", "HOPPIP", "HOPPIP" }),
    ROUTE_30 = grassRow({ "PIDGEY", "CATERPIE", "LEDYBA", "SPINARAK", "POLIWAG", "HOPPIP", "HOPPIP" }),
    ROUTE_1 = grassRow({ "PIDGEY", "RATTATA", "PIDGEY", "RATTATA", "SENTRET", "SENTRET", "SENTRET" }),
    ROUTE_49 = grassRow({ "EXEGGCUTE", "PIDGEY", "PIDGEY", "PIDGEY", "PIDGEY", "PIDGEY", "PIDGEY" }),
    DARK_CAVE = grassRow({ "ZUBAT", "GEODUDE", "ZUBAT", "ZUBAT", "ZUBAT", "ZUBAT", "ZUBAT" }),
  },
  water = { ROUTE_30 = { rate = 5, slots = { { species = "POLIWAG", level = 10 } } },
    ROUTE_29 = { rate = 5, slots = { { species = "MEOWTH", level = 5, form = "GALARIAN_FORM" } } } },
  treeSets = { SET = { common = { { species = "AIPOM", level = 5 } }, rare = { { species = "LUGIA", level = 5 } } } },
}
local pokemon = {}
for _, id in ipairs({ "PIDGEY", "SENTRET", "RATTATA", "HOPPIP", "CATERPIE", "LEDYBA", "SPINARAK", "POLIWAG",
  "EXEGGCUTE", "ZUBAT", "GEODUDE", "AIPOM", "MEOWTH" }) do
  pokemon[id] = { eggGroups = { "EGG_GROUND" } }
end
pokemon.LUGIA = { eggGroups = { "EGG_NONE", "EGG_NONE" } }
local pools = Outbreaks.build(encounters, pokemon)
eq(table.concat(pools.routes.johto, " "), "ROUTE_29 ROUTE_30", "Johto's routes with grass (no cave)")
eq(table.concat(pools.routes.kanto, " "), "ROUTE_1", "Kanto's")
check(pools.routes.orange == nil, "no Orange Islands")
local inPool = {}
for _, s in ipairs(pools.species) do inPool[s] = true end
check(inPool.ZUBAT and inPool.AIPOM and inPool.EXEGGCUTE, "the caves, the trees and the islands feed the pool")
check(not inPool.LUGIA, "no legendaries (the no-eggs group)")
check(not inPool.MEOWTH, "a variant-only species is out")
check(pools.onRoute.ROUTE_30.POLIWAG and pools.onRoute.ROUTE_29.SENTRET, "the route's own species, water too")

-- ------------------------------------------------------------ the pick
local seenMaps, sameDay = {}, true
for day = 0, 139 do
  local o = Outbreaks.pick(pools, day, 12345, false)
  check(o and pools.onRoute[o.map] and not pools.onRoute[o.map][o.species], "day " .. day .. ": a new species")
  if o then seenMaps[o.map] = true end
  local again = Outbreaks.pick(pools, day, 12345, false)
  if not (again and again.map == o.map and again.species == o.species) then sameDay = false end
end
check(sameDay, "the same outbreak all day")
check(seenMaps.ROUTE_29 and seenMaps.ROUTE_30 and not seenMaps.ROUTE_1, "Johto only before the Hall of Fame")
local kanto = false
for day = 0, 139 do
  if Outbreaks.pick(pools, day, 12345, true).map == "ROUTE_1" then kanto = true end
end
check(kanto, "Kanto after it")
local differs = false
for day = 0, 20 do
  local a, b = Outbreaks.pick(pools, day, 1, false), Outbreaks.pick(pools, day, 2, false)
  if a.map ~= b.map or a.species ~= b.species then differs = true end
end
check(differs, "another trainer ID, other outbreaks")
check(Outbreaks.hash(1, 2) ~= Outbreaks.hash(2, 1), "the hash depends on the order")
check(Outbreaks.hash(139, 65535) < 2147483648, "the hash stays below 2^31")

-- ------------------------------------------------------------ the levels
do
  local function row(level)
    local list = {}
    for i = 1, 7 do list[i] = { species = "PIDGEY", level = level } end
    return { slots = { MORN = list, DAY = list, NITE = list } }
  end
  local wild = {
    regions = { ROUTE_29 = "JOHTO", CAVE = "JOHTO" }, badgeBaseLevels = { [0] = 5, [8] = 40 },
    grass = { ROUTE_29 = row(3), CAVE = { slots = { DAY = {
      { species = "EKANS", level = 6 }, { species = "ARBOK", level = 6 }, { species = "VILEPLUME", level = 30 },
      { species = "ONIX", level = 178 }, { species = "RATICATE", level = 4 } } } } },
  }
  local function mon(into, method, level)
    local evolutions = into and { { into = into, method = method, level = level } } or {}
    return { eggGroups = { "EGG_GROUND" }, evolutions = evolutions }
  end
  local dex = { PIDGEY = mon(), EKANS = mon("ARBOK", "EVOLVE_LEVEL", 22), ARBOK = mon(), VILEPLUME = mon(),
    ODDISH = mon("GLOOM", "EVOLVE_LEVEL", 21), GLOOM = mon("VILEPLUME", "EVOLVE_ITEM"), ONIX = mon(),
    RATTATA = mon("RATICATE", "EVOLVE_LEVEL", 20), RATICATE = mon() }
  local p = Outbreaks.build(wild, dex)
  eq(p.levels.reach.ARBOK, 22, "Arbok from 22")
  eq(p.levels.reach.VILEPLUME, 21, "a stone keeps the pre-evolution's level")
  local function met(level, badges)
    local list = row(level)
    p.slot.ROUTE_29 = { list.slots.DAY[3].level }
    local seen = {}
    for day = 0, 199 do
      local o = Outbreaks.pick(p, day, 1, false, badges)
      if o then seen[o.species] = true end
    end
    local names = {}
    for s in pairs(seen) do names[#names + 1] = s end
    table.sort(names)
    return table.concat(names, " ")
  end
  eq(met(3, 0), "EKANS ONIX", "level 3: nothing evolved, nothing from the deep caves")
  eq(met(25, 0), "ARBOK EKANS ONIX RATICATE VILEPLUME", "level 25: all of them")
  eq(met(3, 8), "EKANS", "Onix's level follows the badges")
  eq(met(178, 8), "ARBOK EKANS ONIX RATICATE VILEPLUME", "and so does the route's")
end

-- A badge won today counts tomorrow.
do
  local save = { player = { id = 1, badges = { true, true } } }
  eq(Outbreaks.badges(save, 5), 2, "the day's badges")
  save.player.badges[3] = true
  eq(Outbreaks.badges(save, 5), 2, "a badge won today")
  eq(Outbreaks.badges(save, 6), 3, "counts tomorrow")
end

-- ------------------------------------------------------------ the write
local live = { ROUTE_29 = grassRow({ "PIDGEY", "SENTRET", "PIDGEY", "SENTRET", "RATTATA", "HOPPIP", "HOPPIP" }) }
local original = live.ROUTE_29.slots.DAY[3]
Outbreaks.state.forms = { grass = { ROUTE_29 = { DAY = { [3] = "ALOLAN_FORM" } } } }
check(Outbreaks.write(live, { map = "ROUTE_29", species = "YANMA", met = "YANMA" }), "written")
eq(live.ROUTE_29.slots.DAY[3].species, "YANMA", "the third slot, by day")
eq(live.ROUTE_29.slots.NITE[3].species, "YANMA", "and by night")
eq(live.ROUTE_29.slots.DAY[3].level, original.level, "at the slot's level")
eq(live.ROUTE_29.slots.DAY[2].species, "SENTRET", "the other slots kept")
eq(Outbreaks.state.forms.grass.ROUTE_29.DAY[3], nil, "the slot's form dropped")
Outbreaks.write(live, nil)
check(live.ROUTE_29.slots.DAY[3] == original, "the slot back the next day")
eq(Outbreaks.state.forms.grass.ROUTE_29.DAY[3], "ALOLAN_FORM", "and its form")
check(not Outbreaks.write(live, { map = "ROUTE_30", species = "YANMA" }), "no row, no outbreak")
Outbreaks.state.forms = nil

-- ------------------------------------------------------------ the radio
Outbreaks.state.pools = pools
local save = { player = { id = 12345 } }
local o = Outbreaks.today(save, 7)
check(o and o.met == o.species, "today's outbreak (no randomizer)")
eq(Outbreaks.today({ player = { id = 12345 }, gleamingOptions = { extras = false } }, 7), nil,
  "EXTRAS off: no outbreak (phase 38)")
local R = { vars = { species = "HOPPIP", landmark = 1 }, data = { mapLandmark = { [o.map] = 42 } } }
eq(Outbreaks.oakLine(R, "Oak: HOPPIP", "OAKS_POKEMON_TALK_5", save, o), "Oak: " .. o.species, "Oak names it")
eq(R.vars.species, o.species, "the species for Mary's line")
eq(R.vars.landmark, 42, "and the route")
eq(save.gleamingOutbreak.told, 7, "told today")
eq(Outbreaks.oakLine(R, "Oak: HOPPIP", "OAKS_POKEMON_TALK_5", save, o), nil, "once a day")
eq(Outbreaks.oakLine(R, "may be seen around", "OAKS_POKEMON_TALK_6", save, o), nil, "only Oak's first line")
o.day = 8
check(Outbreaks.oakLine(R, "Oak: HOPPIP", "OAKS_POKEMON_TALK_5", save, o) ~= nil, "told again the next day")

-- ------------------------------------------------------------ the randomizer
Randomizer.state.map = { [o.species] = "GLIGAR" }
eq(Outbreaks.today(save, 7).met, "GLIGAR", "mapped like any slot")
Randomizer.state.map = nil

-- ------------------------------------------------------------ the catch
local today7 = Outbreaks.today(save, 7)
local real = Outbreaks.today
Outbreaks.today = function() return today7 end
check(not Outbreaks.onCaught(save, "ROUTE_99", today7.met), "elsewhere, not the outbreak")
check(not save.gleamingOutbreak.caught, "nothing recorded")
check(Outbreaks.onCaught(save, today7.map, today7.met), "the outbreak caught")
check(save.gleamingOutbreak.caught, "RECORDS 2's OUTBREAK")
Outbreaks.today = real
eq(Outbreaks.statusText("Yanma"), "OUTBREAK Yanma", "the status row")
eq(Outbreaks.statusText("Weepinbell"), "OUTBREAK!", "a long name does not overflow")

-- ------------------------------------------------------------ the cache
local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/encounters.lua")
if f then
  f:close()
  local enc = dofile(root .. "/data/generated/encounters.lua")
  local mons = dofile(root .. "/data/generated/pokemon.lua")
  local p = Outbreaks.build(enc, mons.pokemon or mons)
  check(#p.routes.johto >= 15, "the cache's Johto routes (" .. #p.routes.johto .. ")")
  check(#p.routes.kanto >= 20, "the cache's Kanto routes (" .. #p.routes.kanto .. ")")
  check(#p.species >= 100, "the cache's species (" .. #p.species .. ")")
  local bad = {}
  for _, s in ipairs(p.species) do
    if s == "UNOWN" or s == "SUICUNE" or s == "PICHU" then bad[#bad + 1] = s end
  end
  eq(#bad, 0, "no Unown, no beasts, no babies")
  for _, m in ipairs(p.routes.johto) do
    if m == "ROUTE_49" then check(false, "Route 49 is the Orange Islands'") end
  end
else
  print("no POKEPORT_POLISHED_CACHE: the cache's pools skipped")
end

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
