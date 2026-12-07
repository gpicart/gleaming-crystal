-- Super Fly (docs/dev/super-fly-plan.md): START on the Fly screen goes to
-- the next region with a visited flypoint, and the title says which.  The
-- real run is cart/tests/drivers/superfly.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local PG = require("cart.runtime.ui.Pokegear")
local MapBar = require("cart.runtime.ui.MapBar")
local SmallFont = require("cart.runtime.ui.SmallFont")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- The mark.
eq(PG.hasSuperFly(nil), false, "no save: no Super Fly")
eq(PG.hasSuperFly({}), false, "a save without the mark")
eq(PG.hasSuperFly({ gleamingSuperFly = true }), true, "the mark")

-- The order, skipping regions without a visited flypoint.
local function has(list)
  local set = {}
  for _, r in ipairs(list) do set[r] = true end
  return function(r) return set[r] == true end
end
local all = has({ "johto", "kanto", "orange" })
eq(PG.nextFlyRegion("johto", all), "kanto", "Johto, then Kanto")
eq(PG.nextFlyRegion("kanto", all), "orange", "Kanto, then the Orange Islands")
eq(PG.nextFlyRegion("orange", all), "johto", "the Orange Islands, then Johto")
local noOrange = has({ "johto", "kanto" })
eq(PG.nextFlyRegion("kanto", noOrange), "johto", "no Orange flypoint: Kanto back to Johto")
eq(PG.nextFlyRegion("johto", has({ "johto", "orange" })), "orange", "no Kanto flypoint: Johto to Orange")
eq(PG.nextFlyRegion("johto", has({ "johto" })), nil, "one region: nothing")
eq(PG.nextFlyRegion("orange", has({ "kanto" })), "kanto", "from a region the list does not hold")

-- The title's hint.
local plain = MapBar.title("johto")
eq(plain.nextName, nil, "no next region: no hint")
local t = MapBar.title("johto", "kanto")
eq(t.region, "Johto", "the region stays")
eq(t.nextKey .. " " .. t.nextName, "START Kanto", "START Kanto")
eq(t.nextX, t.lineFrom + MapBar.NEXT_GAP, "after the Fly tile")
eq(t.nextNameX, t.nextX + SmallFont.width("START "), "the name after START")
eq(t.nextNameX + SmallFont.width(t.nextName) < t.regionX, true, "clear of the region's name")
local o = MapBar.title("kanto", "orange")
eq(o.nextNameX + SmallFont.width(o.nextName) < o.regionX, true, "Orange clear of Kanto")
local j = MapBar.title("orange", "johto")
eq(j.nextNameX + SmallFont.width(j.nextName) < j.regionX, true, "Johto clear of Orange")

-- The map's edges (gpicart, 2026-12-02): Kanto east of Johto, the Orange
-- Islands south of Kanto.
eq(PG.edgeRegion("johto", 1, 0), "kanto", "Johto's right edge: Kanto")
eq(PG.edgeRegion("johto", -1, 0), nil, "Johto's left edge: nothing")
eq(PG.edgeRegion("johto", 0, 1), nil, "Johto's bottom edge: nothing")
eq(PG.edgeRegion("kanto", -1, 0), "johto", "Kanto's left edge: Johto")
eq(PG.edgeRegion("kanto", 0, 1), "orange", "Kanto's bottom edge: the Orange Islands")
eq(PG.edgeRegion("kanto", 0, -1), nil, "Kanto's top edge: nothing")
eq(PG.edgeRegion("orange", 0, -1), "kanto", "the Orange Islands' top edge: Kanto")
eq(PG.edgeRegion("orange", 1, 0), nil, "the Orange Islands' right edge: nothing")
local MapCells = require("cart.runtime.ui.MapCells")
local e = PG.edgeEntry({ x = MapCells.W - 1, y = 5 }, 1, 0)
eq(e.x .. "," .. e.y, "0,5", "pushed right: in from the left, same row")
e = PG.edgeEntry({ x = 0, y = 7 }, -1, 0)
eq(e.x .. "," .. e.y, (MapCells.W - 1) .. ",7", "pushed left: in from the right")
e = PG.edgeEntry({ x = 9, y = MapCells.H - 1 }, 0, 1)
eq(e.x .. "," .. e.y, "9,0", "pushed down: in from the top, same column")
e = PG.edgeEntry({ x = 4, y = 0 }, 0, -1)
eq(e.x .. "," .. e.y, "4," .. (MapCells.H - 1), "pushed up: in from the bottom")

-- The map card's strip: "START Kanto" after the card's name fits before
-- the SELECT hint.
local GearApps = require("cart.runtime.ui.GearApps")
eq(MapBar.NEXT_X >= GearApps.bar("map").nameEnd, true, "START after the card's name")
for _, name in ipairs({ "Johto", "Kanto", "Orange" }) do
  local right = MapBar.NEXT_X + SmallFont.width("START " .. name)
  eq(right + 4 <= MapBar.RIGHT - SmallFont.width("SEL: close"), true, "START " .. name .. " clear of the SELECT hint")
end

print(("polished_cart_superfly_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
