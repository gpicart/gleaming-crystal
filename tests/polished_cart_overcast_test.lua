-- Polished's overcast maps (cart/runtime/Overcast.lua, Weather.lua and the
-- overcast arm of MapPalettes.lua), without the ROM.  The real run is
-- cart/tests/drivers/azalea.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Overcast = dofile("cart/runtime/Overcast.lua")
local Weather = dofile("cart/runtime/Weather.lua")
local MapPalettes = dofile("cart/runtime/MapPalettes.lua")

local checks = require("tests.polished_harness").new()
local check = checks.check

-- GetOvercastIndex.
local E = Overcast.EVENTS
local function flags(set) return function(n) return set[n] or false end end
local none = flags({})
local SUN, MON, TUE, WED, THU, FRI, SAT = 0, 1, 2, 3, 4, 5, 6
local slowpokesAway = flags({ [E.AZALEA_TOWN_SLOWPOKES] = true, [E.GOLDENROD_CITY_ROCKET_TAKEOVER] = true })
check(Overcast.index("AZALEA_TOWN", slowpokesAway, SUN) == 0, "Azalea before the well: not overcast")
local after = flags({ [E.GOLDENROD_CITY_ROCKET_TAKEOVER] = true })
for _, day in ipairs({ SUN, TUE, THU, SAT }) do
  check(Overcast.index("AZALEA_TOWN", after, day) == Overcast.AZALEA,
    "Azalea after the well, day " .. day .. ": overcast")
end
for _, day in ipairs({ MON, WED, FRI }) do
  check(Overcast.index("ROUTE_33", after, day) == 0, "Route 33 on day " .. day .. ": clear")
end
check(Overcast.index("ROUTE_33", after, TUE) == Overcast.AZALEA, "Route 33 shares Azalea's index")
check(Overcast.index("ROUTE_32", none, TUE) == 0, "Route 32 is never overcast")
check(Overcast.index("GOLDENROD_CITY", after, TUE) == 0,
  "Goldenrod: clear once the takeover flag is set (from the start)")
check(Overcast.index("GOLDENROD_CITY", none, TUE) == Overcast.STORMY_BEACH, "Goldenrod under the Rockets: overcast")
check(Overcast.index("STORMY_BEACH", after, MON) == Overcast.STORMY_BEACH, "Stormy Beach: always")
check(Overcast.index("LAKE_OF_RAGE", none, SUN) == 0, "the Lake on a Sunday once the civilians are back: clear")
check(Overcast.index("LAKE_OF_RAGE", flags({ [E.LAKE_OF_RAGE_CIVILIANS] = true }), SUN) == Overcast.LAKE_OF_RAGE,
  "the Lake while the civilians are hidden: always")
check(Overcast.index("ROUTE_43", none, WED) == Overcast.LAKE_OF_RAGE, "Route 43 on Wednesday")

-- v3.3.0: nowhere before the well is cleared, and Zapdos's storm.
for _, id in ipairs({ "LAKE_OF_RAGE", "STORMY_BEACH", "ROUTE_9" }) do
  check(Overcast.index(id, flags({ [E.AZALEA_TOWN_SLOWPOKES] = true }), WED) == 0, id .. " before the well: clear")
end
check(Overcast.index("ROUTE_10_NORTH", none, MON) == Overcast.ROUTE_10, "Route 10 with Zapdos: overcast")
check(Overcast.index("ROUTE_9", flags({ [E.ROUTE_10_ZAPDOS] = true }), MON) == 0, "Route 9 without it: clear")
check(Overcast.storm("ROUTE_10_NORTH") == true and Overcast.storm("ROUTE_9") == false, "a storm on 10, rain on 9")
check(Overcast.storm("AZALEA_TOWN") == false and Overcast.storm("LAKE_OF_RAGE") == true, "and rain in Azalea")
check(Overcast.storm("ROUTE_29") == nil, "the daily weather's maps roll for it")

-- A world.
local world = { map = { def = { id = "AZALEA_TOWN" } },
  events = { get = function(_, n) return n == E.GOLDENROD_CITY_ROCKET_TAKEOVER end },
  weekday = function() return TUE end }
check(Overcast.forWorld(world) == Overcast.AZALEA, "the world's map and clock")
check(Overcast.forWorld(world, { id = "NEW_BARK_TOWN" }) == 0, "another map's def")
check(Overcast.forWorld(nil) == 0, "no world")

-- The blocks `changemapblocks` names.
local FakeWorld = { blockdataAt = function() return nil end }
Overcast.patchBlocks(FakeWorld)
Overcast.registerBlocks({ target = { bank = 124, address = 0x6150 }, blocks = { 7, 8, 9 } })
local got, offset = FakeWorld.blockdataAt({}, 124, 0x6150)
check(got and got[2] == 8 and offset == 0, "the rainy blocks come from the cache")
check(FakeWorld.blockdataAt({}, 1, 0x4000) == nil, "and any other pointer goes to the engine")

-- AutomaticBattleWeather.
local emitted = {}
local b = { emit = function(_, ev) emitted[#emitted + 1] = ev end,
  romText = function(_, label) return label == "DownpourText" and "It started\nto rain!" or "?" end }
check(not Overcast.battleWeather(b, 0) and b.weather == nil, "a clear map: no weather")
check(Overcast.battleWeather(b, Overcast.AZALEA), "an overcast map: rain")
check(b.weather == "rain" and b.weatherTurns == 255, "for 255 turns")
check(emitted[1] and emitted[1].text == "It started\nto rain!", "with DownpourText")

-- The palettes.
local function pal4(v) return { { v, v, v }, { v, v, v }, { v, v, v }, { v, v, v } } end
local overcastSeven = {}
for i = 1, 7 do overcastSeven[i] = pal4(100 + i) end
local bg = {}
for i = 1, 44 do bg[i] = pal4(i) end
local idx = 0
local pal = {
  bg = bg, environments = { TOWN = { DAY = { 1, 2, 3, 4, 5, 6, 7 } } },
  special = { { selector = "overcast", source = "oc", type = "timeOfDay", first = 1, count = 7 } },
  specialSources = { oc = { DAY = overcastSeven } },
  roofEnvironments = { "TOWN" }, roofSlot = 7, roofSkipTilesets = { TILESET_SNOWTOP_MOUNTAIN = true },
  roofs = { [8] = { mornDay = { { 1, 1, 1 }, { 2, 2, 2 } } } },
  overcastRoofs = { [8] = { mornDay = { { 50, 50, 50 }, { 60, 60, 60 } } } },
  objects = { DAY = { pal4(10), pal4(11) } },
  overcastObjects = { DAY = { pal4(20), pal4(21) } },
  overcastIndex = function() return idx end,
}
local mapDef = { id = "AZALEA_TOWN", group = 8, environment = "TOWN", tileset = "TILESET_JOHTO_OVERCAST" }
local set = MapPalettes.bgSet(pal, mapDef, "DAY")
check(set[1][1][1] == 1 and set[7][2][1] == 1, "clear: the environment's colours and the group's roof")
check(MapPalettes.objectSet(pal, "DAY")[1][1][1] == 10, "clear: the time-of-day sprite colours")
idx = Overcast.AZALEA
set = MapPalettes.bgSet(pal, mapDef, "DAY")
check(set[1][1][1] == 101, "overcast: PAL_FOR_OVERCAST's colours")
check(set[7][2][1] == 50 and set[7][3][1] == 60, "overcast: the group's pair of OvercastRoofPals")
check(MapPalettes.objectSet(pal, "DAY")[1][1][1] == 20, "overcast: OvercastOBPalette")
mapDef.environment = "INDOOR"
set = MapPalettes.bgSet(pal, mapDef, "DAY")
check(set[7][2][1] == 107, "no overcast roof on an indoor environment either")

-- The rain.
local seq = 0
local sim = Weather.sim(function(n) seq = seq + 1 return seq % n end, function() return 200 end)
check(Weather.set(sim, true) == Weather.RAIN, "a roll of 200: rain, not a thunderstorm")
for _ = 1, 2 do Weather.step(sim, 0, 0) end
check(#Weather.sprites(sim) == 3, "three drops a weather frame (every other frame)")
local first = sim.slots[1]
local y0, x0 = first.y, first.x
Weather.step(sim, 0, 0)
Weather.step(sim, 0, 0)
check(first.y == y0 + 10 and first.x == x0 - 6,
  "an even slot falls 10 and drifts 6: " .. first.y - y0 .. "," .. x0 - first.x)
local second = sim.slots[2]
check(second, "the second slot")

local sim2 = Weather.sim(function() return 0 end, function() return 0 end)
check(Weather.set(sim2, true) == Weather.THUNDERSTORM, "a roll under 25%: thunderstorm")
sim2.timer = 1
check(Weather.step(sim2, 0, 0) == "lightning" and sim2.flash > 0, "a low roll: lightning")
local sim3 = Weather.sim(nil, function() return 0 end)
check(Weather.set(sim3, true, false) == Weather.RAIN, "a map of rain never storms")
sim3 = Weather.sim(nil, function() return 200 end)
check(Weather.set(sim3, true, true) == Weather.THUNDERSTORM, "a stormy one always")
sim3 = Weather.sim(function() return 0 end, function() return 5 end)
Weather.set(sim3, true)
sim3.timer = 3
Weather.step(sim3, 0, 0)
local splashes = 0
for _, sp in ipairs(Weather.sprites(sim3)) do if sp.tile == Weather.SPLASH then splashes = splashes + 1 end end
check(splashes == 3, "a 5% roll turns the drops into splashes")
sim3.timer = 17 -- RainSplashCleanup: timer & %1110 == 0
Weather.step(sim3, 0, 0)
check(#Weather.sprites(sim3) == 0, "every eighth frame the splashes go (the new ones too)")

-- The cooldown.
local sim4 = Weather.sim(function() return 50 end, function() return 200 end)
Weather.set(sim4, true)
for _ = 1, 4 do Weather.step(sim4, 0, 0) end
Weather.set(sim4, false)
check(sim4.cooldown == Weather.COOLDOWN, "rain to clear: a cooldown")
local before = #Weather.sprites(sim4)
Weather.step(sim4, 0, 0)
Weather.step(sim4, 0, 0)
check(#Weather.sprites(sim4) <= before, "no new drops during the cooldown")
for _ = 1, 64 do Weather.step(sim4, 0, 0) end
check(#Weather.sprites(sim4) == 0 and sim4.cooldown == 0, "and the screen is clear after it")
local sim5 = Weather.sim(nil, function() return 200 end)
Weather.set(sim5, true)
sim5.cooldown = 0
Weather.set(sim5, true)
check(sim5.cooldown == 0, "rain to rain: no cooldown")

-- A capacity.
local sim6 = Weather.sim(function() return 10 end, function() return 200 end)
sim6.capacity = 4
Weather.set(sim6, true)
for _ = 1, 4 do Weather.step(sim6, 0, 0) end
check(#Weather.sprites(sim6) <= 4, "never more drops than free slots")

-- The pool: the OAM slots over the view, less the people on screen.
check(Weather.capacity(160, 144, 0) == 40, "the Game Boy's screen, nobody on it: 40 slots")
check(Weather.capacity(160, 144, 3) == 28, "three people on screen take 12")
check(Weather.capacity(320, 144, 3) == 68, "a view twice as wide: 80 less 12")
check(Weather.capacity(160, 144, 12) == 0, "never fewer than none")
local town = { camera = { x = 0, y = 0 }, viewW = 160, viewH = 144, player = {}, npcs = {} }
for i = 0, 11 do town.npcs[#town.npcs + 1] = { px = i * 64, py = 32 } end
town.npcs[#town.npcs + 1] = { px = 16, py = 16, hiddenByMovement = true }
check(Weather.peopleOnScreen(town) == 4, "only the people in the view count, the player among them: "
  .. Weather.peopleOnScreen(town))
check(Weather.capacity(160, 144, Weather.peopleOnScreen(town)) == 24,
  "a town of twelve people, three of them on screen: 24 drops")

print(("polished_cart_overcast_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
