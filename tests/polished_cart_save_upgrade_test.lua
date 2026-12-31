-- A 1.0 save brought into 1.2 (cart/runtime/SaveUpgrade.lua,
-- docs/dev/old-saves-plan.md): the sixteen saves of tests/fixtures/old_saves
-- go through it whole and as Pokemon only, and small made-up saves check
-- each rule.  With POKEPORT_POLISHED_CACHE the names are looked up in
-- 3.3.0's data too.  No LOVE, no ROM.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
if not rawget(_G, "love") then
  local ok = pcall(require, "tests.love_stub")
  if not ok then rawset(_G, "love", { filesystem = {}, math = { random = math.random } }) end
end
local SaveSerializer = require("src.core.SaveSerializer")
local Save = require("src.core.gen2.Save")
dofile("cart/runtime/Boot.lua").apply({ game = {}, hooks = { wrap = function() end } })
local U = require("cart.runtime.SaveUpgrade")
local Data = require("cart.runtime.SaveUpgradeData")
local checks = require("tests.polished_harness").new()
local check = checks.check

local E, F = Data.EVENT, Data.ENGINE
local get, set = U.getEvent, U.setEvent

local function same(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

local function old(fields)
  local save = { player = { name = "A" }, gleamingCart = { v = 1 }, events = {}, engineFlags = {}, mapScenes = {} }
  for k, v in pairs(fields or {}) do save[k] = v end
  return save
end

local function withEvents(...)
  local save = old()
  for _, flag in ipairs({ ... }) do set(save, flag, true) end
  return save
end

-- ------------------------------------------------------------ who may come

local function testRefusals()
  check(U.whole(nil) == nil and U.whole({}) == nil, "nothing, or no player, is refused")
  check(U.whole(old({ gleamingCart = { v = 2 } })) == nil, "a 1.2 save is refused")
  check(U.whole(old({ gleamingCart = { foreign = true } })) == nil, "a save that is not Gleaming's is refused")
  check(U.whole(old({ gleamingCart = {} })) ~= nil, "a stamp from before the number comes in")
  local new = U.whole(old())
  check(same(new.gleamingCart, { v = 2, from = 1 }), "the new save is stamped as 1.2's, from 1.0")
end

-- ------------------------------------------------------------ flags

local function testEvents()
  local all = old()
  for flag = 0, 4200 do set(all, flag, true) end
  local new = U.whole(all)
  for _, flag in ipairs({ 606, 619, 1729, 1730, 1860, 1866, 2024, 2184, 2187, 2217, 2218, 2239, 2260, 2303 }) do
    check(not get(new, flag), "retired or new flag cleared: " .. flag)
  end
  for _, flag in ipairs({ 0, 605, 621, 1728, 1731, 1859, 1867, 2023, 2025, 2183, 2188, 2216, 2219, 2238, 2240, 2258,
    2304, 4095, 4120, 4200 }) do
    check(get(new, flag), "flag beside a retired one kept: " .. flag)
  end
  local none = U.whole(old())
  check(get(none, E.BETA_IN_NAVEL_ROCK) and get(none, E.CINNABAR_LAB_BETA) and get(none, E.FIREBREATHER_ASHES),
    "3.3.0's hidden people start hidden")
  check(not get(none, E.EMERGENCY_DOOR) and get(U.whole(withEvents(609)), 620), "the emergency switch keeps its door")
  check(not get(none, 2265) and get(U.whole(withEvents(745)), 2265), "Chuck beaten: his boulders are out of the way")
end

-- { what, events, engine flags (3.2.3's ids), left, met, farewell, house hidden, tower hidden }
local EUSINE = {
  { "before Suicune", {}, {}, false, false, false, true, true },
  { "Suicune met", { 717 }, {}, false, false, false, false, true },
  { "Suicune met, wing in hand, he had gone", { 717, 718, 2156 }, {}, true, false, false, true, true },
  { "Suicune met, he had gone, no wing", { 717, 2156 }, {}, false, false, false, false, true },
  { "the League and the three beasts", { 717, 2156, 73 }, { 237, 238, 239 }, true, false, false, true, true },
  { "Ho-Oh fought", { 717, 671 }, {}, true, true, false, true, false },
  { "Ho-Oh caught", { 717 }, { 235 }, true, true, false, true, false },
  { "his goodbye", { 717, 589 }, {}, true, true, true, true, true },
}

local function testEusine()
  for _, row in ipairs(EUSINE) do
    local save = withEvents(unpack(row[2]))
    for _, id in ipairs(row[3]) do save.engineFlags[id] = true end
    local new = U.whole(save)
    for i, flag in ipairs({ E.EUSINE_LEFT, E.EUSINE_ENCOUNTER, E.EUSINE_FAREWELL, E.HOUSE_EUSINE_HIDDEN,
      E.TOWER_EUSINE_HIDDEN }) do
      check(get(new, flag) == row[i + 3], ("Eusine, %s: flag %d is %s"):format(row[1], flag, tostring(row[i + 3])))
    end
  end
end

local function testEngineFlags()
  local new = U.whole(old({ engineFlags = { [0] = true, [70] = true, [72] = true, [100] = false } }))
  check(same(new.engineFlags, { [0] = true, [70] = true, [73] = true, [101] = false }), "ids from 72 on move up one")
  local function league(fields) return U.whole(old(fields)).engineFlags[F.FLY_LEAGUE] == true end
  check(not league({}), "the League's Fly point is closed at the start")
  check(league({ engineFlags = { [71] = true } }), "open after Indigo Plateau")
  check(league({ mapScenes = { POKEMON_LEAGUE_GATE = 1 } }), "open after the gate")
  check(league({ mapScenes = { ROUTE_23 = 3 } }), "open on Route 23")
  check(not league({ mapScenes = { ROUTE_23 = 0 } }), "closed before the first badge check")
end

-- ------------------------------------------------------------ names

local function testMaps()
  local new = U.whole(old({
    mapScenes = { ROUTE_23 = 4, BURNED_TOWER_1F = 1, OLIVINE_CITY = 1, ROUTE_16_SOUTH = 2, VIOLET_CITY = 1 },
    gleamingVisited = { ROUTE_13_EAST = true, FARAWAY_ISLAND = true, VIOLET_CITY = true },
    someTable = { { map = "ROUTE_17" }, { map = "VIOLET_CITY" } },
    options = { map = "ROUTE_17" }, modData = { other = { map = "ROUTE_17" } },
  }))
  check(same(new.mapScenes, { ROUTE_23_SOUTH = 4, BURNED_TOWER_1F = 2, OLIVINE_CITY = 2, ROUTE_17_NORTH = 2,
    VIOLET_CITY = 1 }), "scenes follow their maps")
  check(U.whole(old({ mapScenes = { BURNED_TOWER_1F = 2 } })).mapScenes.BURNED_TOWER_1F == 3,
    "Burned Tower, last scene")
  check(same(new.gleamingVisited, { ROUTE_13 = true, FARAWAY_ISLAND_SOUTH = true, FARAWAY_ISLAND_NORTH = true,
    VIOLET_CITY = true }), "visited places follow their maps")
  check(new.someTable[1].map == "ROUTE_17_SOUTH" and new.someTable[2].map == "VIOLET_CITY", "a map kept as a value")
  check(new.options.map == "ROUTE_17" and new.modData.other.map == "ROUTE_17", "options and other mods' data stay")
end

local function testItems()
  local new = U.whole(old({
    inventory = { PINK_BOW = 2, FAIRYFEATHER = 1 }, pcItems = { PINK_BOW = 3 }, bagOrder = { "POTION", "PINK_BOW" },
    party = { { species = "CLEFAIRY", item = "PINK_BOW" } },
  }))
  check(same(new.inventory, { FAIRYFEATHER = 3 }) and same(new.pcItems, { FAIRYFEATHER = 3 }), "Pink Bows add up")
  check(new.bagOrder[2] == "FAIRYFEATHER" and new.party[1].item == "FAIRYFEATHER", "in the bag's order, and held")
end

local function testRest()
  local new = U.whole(old({
    gleamingDexFormsSeen = { ARBOK = { ["1"] = true, ["3"] = "a", ["5"] = "c" } },
    variableSprites = { [1] = 0xef, [2] = 0x30 }, playerState = "surf", swarmMaps = { "ROUTE_35" },
    backupWarp = { map = "ROUTE_17" }, gleamingDaily = {}, blackoutMap = "AZALEA_TOWN",
  }))
  check(same(new.gleamingDexFormsSeen.ARBOK, { ["1"] = true, ["4"] = "a", ["6"] = "c" }), "Arbok's forms move up one")
  check(new.variableSprites[1] == 0xee and new.variableSprites[2] == 0x30, "the Pokemon icon")
  check(new.playerState == "normal" and #new.swarmMaps == 0 and not new.backupWarp and not new.gleamingDaily,
    "on foot, and what belongs to the day is drawn again")
  check(new.position.map == "AZALEA_POKECENTER_1F" and new.position.y == 6, "starts in the last Center")
  check(U.whole(old()).position.map == "PLAYERS_HOUSE_2F", "or in the bedroom")
  check(U.whole(old({ blackoutMap = "ROUTE_23" })).position.map == "INDIGO_PLATEAU_POKECENTER_1F", "Route 23: Indigo")
end

-- ------------------------------------------------------------ only Pokemon

local function mon(species, more)
  local m = { species = species, level = 5 }
  for k, v in pairs(more or {}) do m[k] = v end
  return m
end

local function testOnlyPokemon()
  local save = old({
    party = { mon("A", { item = "FLOWER_MAIL" }), mon("B", { item = "PINK_BOW" }) },
    boxes = { [2] = { mon("C", { boxSlot = 7 }) } }, mail = { party = { [1] = { message = "HI" } }, box = {} },
    dayCare = { man = { mon = mon("D") }, hasEgg = true, egg = mon("E", { isEgg = true }) },
    gleamingHouseDayCare = { lady = { mon = mon("F") }, hasEgg = false },
  })
  local before = SaveSerializer.encode(save)
  local new = { boxes = {} }
  check(U.givePokemon(save, new) == 6, "team, boxes, both Day Cares and the egg")
  local names = {}
  for _, m in ipairs(new.boxes[1]) do names[#names + 1] = m.species end
  check(table.concat(names) == "ABCDEF", "in order, from the first box")
  check(new.boxes[1][1].item == nil and new.mail.box[1].message == "HI", "a letter waits in the mailbox")
  check(new.boxes[1][2].item == "FAIRYFEATHER" and new.boxes[1][3].boxSlot == nil, "item renamed, cell let go")
  check(SaveSerializer.encode(save) == before, "the old save is not written")
end

local function testRoom()
  local save = old({ party = { mon("X") }, boxes = {} })
  for box = 1, 20 do
    save.boxes[box] = {}
    for _ = 1, 20 do table.insert(save.boxes[box], mon("Y")) end
  end
  local new = { boxes = {} }
  local n, why = U.givePokemon(save, new)
  check(n == nil and why == "full" and #new.boxes == 0, "401 do not fit: refused, nothing written")
  save.party = {}
  check(U.givePokemon(save, new) == 400 and #new.boxes[20] == 20, "400 fit")
end

-- ------------------------------------------------------------ the old saves

local function touched()
  local out = {}
  for _, range in ipairs(Data.CLEARED_EVENTS) do for flag = range[1], range[2] do out[flag] = true end end
  out[E.HOUSE_EUSINE_HIDDEN], out[E.TOWER_EUSINE_HIDDEN] = true, true
  return out
end

local function sameEvents(a, b)
  local skip = touched()
  for flag = 0, 5000 do
    if not skip[flag] and get(a, flag) ~= get(b, flag) then return false, flag end
  end
  return true
end

local function monCount(save)
  local n = #(save.party or {})
  for _, box in pairs(save.boxes or {}) do n = n + #box end
  return n
end

-- 3.3.0's names, and the maps the mod adds, when a cache is given.
local function known()
  local cache = os.getenv("POKEPORT_POLISHED_CACHE")
  local f = cache and cache ~= "" and io.open(cache .. "/data/generated/maps.lua")
  if not f then return nil end
  f:close()
  local t = dofile(cache .. "/data/generated/maps.lua")
  return setmetatable(t.maps or t, { __index = function(_, map)
    return map:find("^CART_") ~= nil or map == "SHAMOUTI_GYM" or map == "VALENCIA_GYM"
  end })
end

local function checkMaps(name, save, maps)
  for map in pairs(save.mapScenes) do check(maps[map], name .. ": 3.3.0 has " .. map) end
  for map in pairs(save.gleamingVisited or {}) do check(maps[map], name .. ": 3.3.0 has visited " .. map) end
  check(maps[save.position.map], name .. ": 3.3.0 has " .. save.position.map)
end

local function testFixture(name, save, maps)
  Save.migrate(save)
  Save.normalize(save)
  local before = SaveSerializer.encode(save)
  local new, why = U.whole(save)
  check(new, name .. ": comes in (" .. tostring(why) .. ")")
  if not new then return end
  check(SaveSerializer.encode(save) == before, name .. ": the old one is not written")
  local ok, flag = sameEvents(save, new)
  check(ok, name .. ": every other event as it was (" .. tostring(flag) .. ")")
  check(monCount(new) == monCount(save) and same(new.player, save.player), name .. ": Pokemon and player as they were")
  Save.normalize(new)
  local report = Save.validate(new)
  for key, rows in pairs(report or {}) do
    check(type(rows) ~= "table" or #rows == 0, name .. ": nothing quarantined in " .. key)
  end
  local text = SaveSerializer.encode(new)
  for map in pairs(Data.MAPS) do check(not text:find('"' .. map .. '"', 1, true), name .. ": no " .. map .. " left") end
  if maps then checkMaps(name, new, maps) end
  local fresh = { boxes = {} }
  local n = U.givePokemon(save, fresh)
  check(n and n >= monCount(save) and monCount(fresh) == n, name .. ": its Pokemon fit in a new game")
end

local function testFixtures()
  local maps, count = known(), 0
  if maps then
    for _, names in pairs(Data.MAPS) do for _, map in ipairs(names) do check(maps[map], "3.3.0 has " .. map) end end
    for map in pairs(Data.MAPS) do check(not maps[map], "3.3.0 does not have " .. map) end
    for _, place in pairs(Data.CENTERS) do check(maps[place.map], "3.3.0 has " .. place.map) end
  end
  for path in io.popen('ls tests/fixtures/old_saves/*.save'):lines() do
    local f = assert(io.open(path))
    local save = SaveSerializer.decode(f:read("*a"))
    f:close()
    count = count + 1
    testFixture(path:match("([^/]+)%.save$"), save, maps)
  end
  check(count >= 16, "the sixteen old saves (" .. count .. ")")
end

testRefusals()
testEvents()
testEusine()
testEngineFlags()
testMaps()
testItems()
testRest()
testOnlyPokemon()
testRoom()
testFixtures()

print(("save upgrade: %d/%d"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
