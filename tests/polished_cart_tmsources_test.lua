-- Where each TM comes from (cart/runtime/TmSources.lua,
-- docs/dev/tm-finder-plan.md, PR 1): the kinds on hand-made maps and
-- scripts, the order, the names, and (with POKEPORT_POLISHED_CACHE set,
-- scripts/test.sh --caches) every TM of the real cache with a source that
-- is not the house's counter (decision 10).
--   luajit tests/polished_cart_tmsources_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart TM sources")
local check, eq = S.check, S.eq

local TmSources = require("cart.runtime.TmSources")

-- ------------------------------------------------------------ hand-made data
local maps = {
  ROUTE_34 = { landmark = 0x0c, scripts = { bank = 0x10 },
    objects = { { typeId = 1, item = 3, quantity = 0 }, { typeId = 1, item = 7, quantity = 1 } } },
  GOLDENROD_GYM = { landmark = 0x0d, scripts = { bank = 0x1b }, objects = { { scriptKey = "1b:4000" } } },
  ROUTE_35 = { landmark = 0x0e, scripts = { bank = 0x11 }, objects = { { scriptKey = "11:4000" } } },
  GOLDENROD_GAME_CORNER = { landmark = 0x0d, scripts = { bank = 0x12 }, objects = { { scriptKey = "12:4000" } } },
  GOLDENROD_DEPT_STORE_5F = { landmark = 0x0d, objects = { { command = { op = "pokemart", martId = 0 } } } },
  VERMILION_CITY = { landmark = 0x50, scripts = { bank = 0x13 },
    objects = { { typeId = 1, item = 4, quantity = 0 } } },
  CHERRYGROVE_CITY = { landmark = 0x02, scripts = { bank = 0x14 },
    objects = { { typeId = 1, item = 4, quantity = 0 } } },
}
local scripts = {
  -- Whitney: her talk jumps to the TM.
  ["1b:4000"] = { { op = "faceplayer" }, { op = "iftrue", script = "1b:4100" } },
  ["1b:4100"] = { { op = "verbosegivetmhm", args = { 3 } } },
  -- A gift on a route.
  ["11:4000"] = { { op = "verbosegivetmhm", args = { 5 } } },
  -- The vendor: coins checked in the same list.
  ["12:4000"] = { { op = "checkcoins", args = { 160, 15 } }, { op = "givetmhm", args = { 6 } } },
  -- A script no map reaches.
  ["99:4000"] = { { op = "verbosegivetmhm", args = { 7 } } },
}
local machine = { [3] = "TM_ATTRACT", [4] = "TM_ROAR", [5] = "TM_HONE_CLAWS", [6] = "TM_ICE_BEAM",
  [7] = "TM_REST" }
local sources = TmSources.build({
  maps = maps, scripts = scripts, numbering = { machine = machine, regular = {}, key = {} },
  marts = { lists = { { id = "MART_GOLDENROD_5F_TM", items = { { item = "TM_PROTECT", price = 10000 },
    { item = "POTION", price = 300 } } } } },
  machines = { { id = "TM_VOLT_SWITCH", move = "VOLT_SWITCH", number = 72 } },
  orangeGyms = { { island = "FIRE_ISLAND_ROOF", leader = { tm = "VOLT_SWITCH" } } },
  counter = { { id = "TM_ATTRACT", badges = 8, price = 20000 }, { id = "TM_PROTECT", badges = 2, price = 10000 } },
})

local att = TmSources.of(sources, "TM_ATTRACT")
eq(#att, 3, "Attract: a ball, the leader, the counter")
eq(att[1].kind, "Ball", "a ball first")
eq(att[1].place, "Route 34", "on Route 34")
eq(att[2].kind, "Leader", "Whitney's, reached through a jump, is a leader's")
eq(att[2].place, "Goldenrod Gym", "in Goldenrod Gym")
eq(att[3].kind, "Counter", "the counter last")
eq(TmSources.line(att[3]), "Your TM counter - 8 badges", "the counter's line")
eq(TmSources.best(sources, "TM_HONE_CLAWS").kind, "Gift", "a route's gift")
local ice = TmSources.best(sources, "TM_ICE_BEAM")
eq(ice.kind, "Prize", "the vendor's TM is a prize")
eq(ice.coins, 4000, "for 4,000 coins")
eq(TmSources.line(ice), "Goldenrod Game Corner - Prize 4,000 coins", "the prize's line")
local protect = TmSources.best(sources, "TM_PROTECT")
eq(protect.kind, "Shop", "the TM counter of 5F is a shop")
eq(TmSources.line(protect), "Goldenrod Dept. Store 5F - Shop ¥10,000", "the shop's line")
local roar = TmSources.of(sources, "TM_ROAR")
eq(roar[1].place, "Cherrygrove City", "between two balls, the earlier in the story first")
eq(roar[2].region, "kanto", "Vermilion is Kanto")
eq(roar[1].region, "johto", "Cherrygrove is Johto")
local volt = TmSources.best(sources, "TM_VOLT_SWITCH")
eq(volt and volt.place, "Fire Island Gym", "the Orange gyms' leaders, from cart code")
eq(volt and volt.region, "islands", "on the islands")
eq(#TmSources.of(sources, "TM_REST"), 0, "a script no map reaches gives nothing")
eq(TmSources.covered(sources, "TM_PROTECT"), true, "the shop covers Protect")
eq(TmSources.covered({ TM_X = { { kind = "Counter" } } }, "TM_X"), false, "the counter alone covers nothing")

eq(TmSources.region(0x7c), "johto", "the League's road is Johto's")
eq(TmSources.region(0x80), "kanto", "Route 28 is Kanto's")
check(TmSources.storyOrder(0x7b) < TmSources.storyOrder(0x44), "the League's road before Kanto")
eq(TmSources.placeName("DRAGONS_DEN_B1F"), "Dragon's Den B1F", "Dragon's Den")
eq(TmSources.placeName("GOLDENROD_POKECENTER_1F"), "Goldenrod Pokémon Center 1F", "a Center")

-- ------------------------------------------------------------ the real cache
-- Decision 10: every TM has a source other than the counter, or is named
-- here with its reason.  The cart's twelve (TM76 to TM87) since their
-- places (TmPlaces.lua, tutor-sprite-and-places-plan.md PR 2).
TmSources.ALLOWED = {}
local cache = os.getenv("POKEPORT_POLISHED_CACHE")
if cache and cache ~= "" then
  local Report = dofile("tools/tm_sources_report.lua")
  local lines, real, tms = Report.lines(cache .. "/data/generated")
  eq(#tms, 87, "87 TMs: Polished's 75 and the cart's twelve")
  eq(#lines, 87, "a line each")
  for _, m in ipairs(tms) do
    check(TmSources.covered(real, m.id) or TmSources.ALLOWED[m.id] ~= nil,
      m.id .. " has a source besides the counter")
  end
else
  print("tm sources: the real cache's check skipped (no POKEPORT_POLISHED_CACHE)")
end

S.finish()
