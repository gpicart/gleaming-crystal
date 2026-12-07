-- The Pokegear as an app (cart/runtime/ui/GearApps.lua,
-- docs/dev/pokegear-app-plan.md) without the ROM: the four buttons'
-- drawings, the title bar of every card against the cards' right halves.
-- The real run is cart/tests/drivers/pokegear.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local GearApps = require("cart.runtime.ui.GearApps")
local PhoneIcons = require("cart.runtime.ui.PhoneIcons")
local GearHome = require("cart.runtime.ui.GearHome")
local MapBar = require("cart.runtime.ui.MapBar")
local AgendaList = require("cart.runtime.ui.AgendaList")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then
    passed = passed + 1
  else
    print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
  end
end

-- The drawings: PhoneIcons' format, inside columns and rows 2 to 13 so they
-- sit in the middle of a 20 px and of a 16 px button.
eq(#GearApps.ORDER, 4, "four buttons")
for _, card in ipairs(GearApps.ORDER) do
  local def = GearApps.APPS[card]
  eq(PhoneIcons.valid(def and def.rows), true, card .. ": sixteen strings of sixteen")
  local outside, lit = 0, 0
  for y, row in ipairs(def.rows) do
    for x = 1, 16 do
      if row:sub(x, x) == "#" then
        lit = lit + 1
        if x < 3 or x > 14 or y < 3 or y > 14 then outside = outside + 1 end
      end
    end
  end
  eq(outside, 0, card .. ": nothing outside columns and rows 2 to 13")
  eq(lit > 20, true, card .. ": a drawing")
  local icon = GearApps.icon(card)
  eq(icon.key, "gear:" .. card, card .. ": its own key in PhoneIcons.image's cache")
  eq(#icon.colour, 3, card .. ": a colour")
end
eq(GearApps.icon("clock"), nil, "the home has no button")
eq(GearApps.APPS.pokegear, nil, "no clash with the START phone's keys")

-- The names in tiles.
eq(GearApps.nameTiles("<PO><KE>gear"), 6, "Pokégear: six tiles")
eq(GearApps.nameTiles("AGENDA"), 6, "AGENDA: six tiles")
eq(GearApps.nameTiles("Map"), 3, "Map: three tiles")

-- The bars: the button at (1, 0), the name after it; the home's from x 4;
-- every name ends before the cards' right halves.
local home = GearApps.bar("clock")
eq(home.tile, nil, "the home's bar: no button")
eq(home.nameX .. " " .. home.nameEnd, "4 52", "Pokégear from x 4 to 52")
eq(home.lineFrom, 0, "nothing to keep clear on the home")
for _, card in ipairs(GearApps.ORDER) do
  local b = GearApps.bar(card)
  eq(b.tile and (b.tile.x .. "," .. b.tile.y .. "," .. b.tile.size), "1,0,16", card .. ": the button at (1,0), 16 px")
  eq(b.nameX, 20, card .. ": the name from x 20")
  eq(b.nameEnd <= GearApps.RIGHT_HALF, true, card .. ": the name ends before x 84 (" .. b.nameEnd .. ")")
  eq(b.lineFrom, 17, card .. ": a line under the bar starts after the button")
end
eq(GearApps.bar("agenda").nameEnd, 68, "AGENDA, the longest, ends at x 68")
-- The right halves the bar leaves alone.
for label, x in pairs({ weekday = GearHome.WEEKDAY_X, region = MapBar.STRIP_X, pages = AgendaList.STRIP_X }) do
  eq(x >= GearApps.RIGHT_HALF, true, label .. " starts at or after x 84 (" .. x .. ")")
end

print(("polished_cart_gearapps_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
