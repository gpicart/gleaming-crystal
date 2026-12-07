-- Phase 22, PR 1: RIDE MUSIC's row and the visited maps
-- (cart/runtime/Options.lua, cart/runtime/Visited.lua).  The music itself
-- is checked in the running game (cart/tests/drivers/options.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Options = require("cart.runtime.Options")
local Visited = require("cart.runtime.Visited")

local checks = require("tests.polished_harness").new()
local eq = checks.eq

-- ------------------------------------------------------------ RIDE MUSIC
eq(Options.default("rideMusic"), true, "RIDE MUSIC is on by default (the ROM's)")
eq(Options.get({}, "rideMusic"), true, "a save without it reads On")
local save = {}
Options.step(save, "rideMusic", 1)
eq(Options.get(save, "rideMusic"), false, "a step turns it off")
eq(Options.capsValue("rideMusic", false), "Off", "the page's value")
local after
for i, row in ipairs(Options.rowsFor("page")) do
  if row.key == "autorun" then after = Options.rowsFor("page")[i + 1] end
end
eq(after and after.key, "rideMusic", "after AUTORUN on the GLEAMING page")
eq(require("cart.runtime.Region").OPTIONS, "cart.runtime.Options", "the regions find the options module")

-- ------------------------------------------------------------ visited
local s = {}
eq(Visited.has(s, "ROUTE_29"), false, "nothing visited on a new save")
eq(Visited.note(s, "ROUTE_29"), true, "the first entry is noted")
eq(Visited.note(s, "ROUTE_29"), false, "the second is not new")
eq(Visited.has(s, "ROUTE_29"), true, "the route is visited")
eq(Visited.has(s, "ROUTE_30"), false, "another is not")
eq(type(s.gleamingVisited), "table", "kept on the save")
eq(Visited.note(s, nil), false, "no map, nothing noted")
eq(Visited.has(nil, "ROUTE_29"), false, "no save")


-- The Pokecom Center counts as a Pokemon Center for the spawn point
-- (Polished's .SetSpawn; playtest 2026-11-16).
do
  local Region = require("cart.runtime.Region")
  local seen
  local orig = function(_, def) seen = def.tileset end
  Region.whiteoutSpawn(orig, {}, { tileset = "TILESET_POKECOM_CENTER", environment = "INDOOR" },
    "GOLDENROD_POKECOM_CENTER_1F")
  eq(seen, "TILESET_POKECENTER", "the Pokecom Center is taken as a Pokemon Center")
  Region.whiteoutSpawn(orig, {}, { tileset = "TILESET_MART" }, "X")
  eq(seen, "TILESET_MART", "another tileset is left alone")
end

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
