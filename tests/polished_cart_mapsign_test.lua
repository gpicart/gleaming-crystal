-- Polished's map sign rules (cart/runtime/MapSign.lua): which entries show
-- the map's name.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local MapSign = dofile("cart/runtime/MapSign.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

eq(MapSign.shows("ROUTE_32", "VIOLET_CITY"), true, "a new landmark shows its sign")
eq(MapSign.shows("ROUTE_32", "ROUTE_32"), false, "none within the same landmark")
eq(MapSign.shows("SPECIAL_MAP", "ROUTE_32"), false, "none on a SPECIAL_MAP (a grotto)")
eq(MapSign.shows("ROUTE_32", "SPECIAL_MAP"), false, "none on leaving one")
eq(MapSign.shows("RADIO_TOWER", "GOLDENROD_CITY"), false, "none in the Radio Tower")
eq(MapSign.shows(false, "ROUTE_35"), false, "none at -1")
eq(MapSign.landmark("ROUTE_35_NATIONAL_PARK_GATE", "INDOOR", "NATIONAL_PARK"), false, "the park gates are excluded")
eq(MapSign.landmark("ROUTE_32_RUINS_OF_ALPH_GATE", "GATE", "ROUTE_32"), false, "a gate is -1")
eq(MapSign.landmark("ROUTE_32", "ROUTE", "ROUTE_32"), "ROUTE_32", "a route keeps its landmark")

print(("polished cart map sign: %d/%d checks passed"):format(passed, total))
if passed ~= total then os.exit(1) end
