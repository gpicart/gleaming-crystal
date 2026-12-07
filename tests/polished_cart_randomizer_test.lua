-- Phase 19, PR 6: the randomizer (Randomizer.lua) without LOVE: the
-- mapping on a synthetic species table and on the cache's when one is
-- there, the wild slots, the starters' rows, the trainers, the start rows.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local R = require("cart.runtime.Randomizer")
local Options = require("cart.runtime.Options")
R.state.options = Options

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- A synthetic table: 60 species with totals from 200 to 790, two
-- legendaries and Unown.
local pokemon = {}
for i = 1, 60 do
  local t = 190 + i * 10
  pokemon["S" .. i] = { baseStats = { hp = t, attack = 0, defense = 0, speed = 0, specialAttack = 0, specialDefense = 0 } }
end
pokemon.MEW = { baseStats = { hp = 600 } }
pokemon.LUGIA = { baseStats = { hp = 680 } }
pokemon.UNOWN = { baseStats = { hp = 336 } }
pokemon.EGG = { baseStats = { hp = 1 } }

local function permutation(map)
  local seen, n = {}, 0
  for from, to in pairs(map) do
    if seen[to] then return false end
    seen[to] = true
    n = n + 1
    if map[to] == nil then return false end
  end
  return n > 0
end
local map = R.mapping(12345, pokemon)
check(permutation(map), "a permutation of the pool")
eq(map.MEW, nil, "legendaries are out")
eq(map.UNOWN, nil, "Unown is fixed")
eq(map.EGG, nil, "the egg is no species")
eq(R.mapped(map, "UNOWN"), "UNOWN", "Unown maps to itself")
local again = R.mapping(12345, pokemon)
local same = true
for k, v in pairs(map) do if again[k] ~= v then same = false end end
check(same, "one seed, one mapping")
local other = R.mapping(54321, pokemon)
local differs = false
for k, v in pairs(map) do if other[k] ~= v then differs = true end end
check(differs, "another seed, another mapping")
-- The bands: within 20 % of the band's first, none of one.
local bands = R.bands(R.pool(pokemon))
local ok = true
for _, band in ipairs(bands) do
  if #band.members < 2 then ok = false end
end
check(ok, "no band of one")
local far = 0
for from, to in pairs(map) do
  local a, b = R.bst(pokemon[from]), R.bst(pokemon[to])
  if math.max(a, b) > math.min(a, b) * 1.45 then far = far + 1 end
end
eq(far, 0, "every species maps to one of a close total")
-- The generator: 1..n, the same run for a seed.
local g1, g2 = R.generator(7), R.generator(7)
local runSame, inRange = true, true
for _ = 1, 50 do
  local a, b = g1.next(10), g2.next(10)
  if a ~= b then runSame = false end
  if a < 1 or a > 10 then inRange = false end
end
check(runSame and inRange, "the generator: repeatable, in range")

-- The cache's species, when there is a cache.
local okC, cached = pcall(dofile, (os.getenv("HOME") or "") ..
  "/.local/share/love/pokeport-test-caches/mod_cache/gleaming_crystal/polished-v"
  .. require("src.polished.CacheFormat").VERSION .. "/data/generated/pokemon.lua")
if okC and type(cached) == "table" then
  local m = R.mapping(1, cached)
  check(permutation(m), "the cache's species: a permutation")
  eq(m.SUICUNE, nil, "Suicune is out")
end

-- The seed and the mode.
local save = {}
eq(R.mode(save), "off", "RANDOMIZER off by default")
R.setSeed(save, 123456)
eq(R.seed(save), 23456, "the seed is five digits")
eq(R.seedText(42), "00042", "printed with its zeros")
check(R.roll(function(n) return n end) == 99999, "a roll is 0..99999")
local function keys(rows)
  local out = {}
  for _, r in ipairs(rows) do out[#out + 1] = r.key end
  return table.concat(out, ",")
end
local start = Options.rowsFor("start")
check(keys(start):find("randomizer", 1, true) and not keys(R.startRows(start, {})):find("seed", 1, true),
  "Off: no SEED row")
local on = { gleamingOptions = { randomizer = "wild" } }
local rows = R.startRows(start, on)
check(keys(rows):find("randomizer,seed", 1, true), "Wild: SEED after RANDOMIZER")
check(R.seed(on) ~= nil, "and a seed rolled")
local pageKeys = keys(Options.rowsFor("page"))
check(not pageKeys:find("randomizer", 1, true), "not a GLEAMING page row")

-- The wild slots.
local enc = {
  grass = { ROUTE_29 = { slots = { DAY = { { species = "S1", level = 3 }, { species = "S2", level = 4 } } } } },
  fishGroups = { { old = { { species = "S3" } } } },
  bugContest = { { species = "S4" } },
  roamMons = { { species = "S5" } },
}
local slots = R.collectSlots(enc, pokemon)
eq(#slots, 3, "grass and fishing collected, the contest and roamers not")
R.applyWild(slots, map)
eq(enc.grass.ROUTE_29.slots.DAY[1].species, map.S1, "a grass slot mapped")
eq(enc.grass.ROUTE_29.slots.DAY[1].level, 3, "its level kept")
eq(enc.bugContest[1].species, "S4", "the contest kept")
R.applyWild(slots, nil)
eq(enc.grass.ROUTE_29.slots.DAY[1].species, "S1", "restored")

-- The starters' rows.
local names = { [152] = "CHIKORITA", [155] = "CYNDAQUIL", [158] = "TOTODILE", [1] = "S1", [2] = "S2", [3] = "S3" }
local numbers = {}
for n, id in pairs(names) do numbers[id] = n end
local toName = function(n) return names[n] end
local toNumber = function(id) return numbers[id] end
local scripts = {
  ball = {
    { op = "pokepic", species = 155, args = { 155 } },
    { op = "cry", species = 155, id = 155 },
    { op = "givepoke", species = 155, level = 5, args = { 155, 5 } },
    { op = "getmonname", species = 152 },
    { op = "writetext" },
  },
  other = { { op = "pokepic", species = 155 } },
}
local srows = R.collectStarters(scripts, toName)
eq(#srows, 4, "the ball's four rows")
local smap = { CYNDAQUIL = "S1", CHIKORITA = "S2", TOTODILE = "S3" }
R.applyStarters(srows, smap, toName, toNumber)
eq(scripts.ball[3].species, 1, "givepoke mapped")
eq(scripts.ball[3].args[1], 1, "and its operand")
eq(scripts.ball[2].id, 1, "the cry")
eq(scripts.ball[4].species, 2, "Lyra's pick's name")
eq(scripts.other[1].species, 155, "a script with no starter's givepoke is left alone")
R.applyStarters(srows, nil, toName, toNumber)
eq(scripts.ball[3].species, 155, "restored")

-- The trainers.
local party = { { species = "S1", level = 7, item = "BERRY", moves = { "X" } }, { species = "UNOWN", level = 9 } }
local rebuilt = {}
local n = R.trainerParty({ trainer = { party = { {}, {} } } }, party, {
  map = map,
  rebuild = function(mon, species, level) rebuilt[#rebuilt + 1] = species .. ":" .. level mon.species = species end,
})
eq(n, 1, "one changed")
eq(rebuilt[1], map.S1 .. ":7", "mapped at its level")
eq(party[1].item, "BERRY", "its item kept")
check(party[1].cartRandomized, "marked for its new moves")
eq(R.trainerParty({ trainer = { party = { { stats = {} } } } }, { { species = "S1" } },
  { map = map, rebuild = function() end }), 0, "a prebuilt team is left alone")
eq(R.trainerParty({ trainer = { party = {} } }, party, { map = nil }), 0, "no map: nothing")

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
