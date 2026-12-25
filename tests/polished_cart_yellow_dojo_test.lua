-- Yellow's first Dojo rematch any day (cart/runtime/YellowDojo.lua).
--   luajit tests/polished_cart_yellow_dojo_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local PLACE = require("cart.runtime.RomPlaces").keys

local S = require("tests.harness").suite("polished cart yellow dojo")
local check, eq = S.check, S.eq

local YD = require("cart.runtime.YellowDojo")

-- Polished's own Yellow: Friday afternoon only.
check(YD.romYellowThere(5, "DAY"), "Friday, day: Polished's Yellow")
check(not YD.romYellowThere(5, "MORN"), "Friday morning: Lt. Surge")
check(not YD.romYellowThere(5, "NITE") and not YD.romYellowThere(5, "EVE"), "Friday night: Clair")
check(not YD.romYellowThere(1, "DAY"), "Monday: not her")

-- The cart's Yellow.
local base = { beatYellow = true, dojoOpen = true, weekday = 1, period = "DAY" }
check(YD.shows(base), "beaten in the forest, the Dojo open: there on a Monday")
for _, wd in ipairs({ 0, 2, 3, 4, 6 }) do
  check(YD.shows({ beatYellow = true, dojoOpen = true, weekday = wd, period = "NITE" }), "there on day " .. wd)
end
check(YD.shows({ beatYellow = true, dojoOpen = true, weekday = 5, period = "MORN" }), "Friday morning too")
check(not YD.shows({ beatYellow = true, dojoOpen = true, weekday = 5, period = "DAY" }),
  "Friday afternoon: Polished's stands, not a second one")
check(not YD.shows({ dojoOpen = true, weekday = 1, period = "DAY" }), "not beaten in the forest: away")
check(not YD.shows({ beatYellow = true, weekday = 1, period = "DAY" }), "the Dojo not open: away")
check(not YD.shows({ beatYellow = true, dojoOpen = true, won = true, weekday = 1, period = "DAY" }),
  "beaten in the Dojo once: only Polished's Fridays")
check(not YD.shows(nil), "nothing known: away")

-- The install.
local maps = { FIGHTING_DOJO = { objects = { { index = 1, sprite = "SPRITE_BIG_DOLL" } } } }
local scripts = {}
check(YD.install(maps, scripts, {}), "installed")
local o = maps.FIGHTING_DOJO.objects[2]
eq(o.sprite, "SPRITE_YELLOW", "a Yellow")
eq(o.index, 2, "after the Dojo's objects")
eq(o.x * 100 + o.y, 805, "at (8,5)")
check(o.cartYellowDojo, "tagged")
local talk = scripts[YD.SCRIPT]
local ops = {}
for _, r in ipairs(talk) do ops[#ops + 1] = r.op end
local joined = table.concat(ops, ",")
check(joined:find("loadtrainer,startbattle,reloadmapafterbattle,setflag," .. YD.WON_OP, 1, true) ~= nil,
  "the battle, the daily flag, the win recorded (" .. joined .. ")")
eq(talk[4].text, PLACE["YellowText_Done"], "beaten today: Polished's line")
check(not YD.install(maps, scripts, {}), "once")
eq(#maps.FIGHTING_DOJO.objects, 2, "one Yellow")
check(not YD.install({}, scripts, {}), "no Dojo")

-- A load: taken off when she does not stand, by her live id.
local gone = {}
local game = {
  save = {},
  world = {
    map = { id = "FIGHTING_DOJO", def = { objects = { { index = 1 }, o } } },
    events = { get = function(_, n) return n == 760 end },
    weekday = function() return 1 end,
    disappearObject = function(_, id) gone[#gone + 1] = id end,
  },
}
eq(YD.check(game, { env = { period = function() return "DAY" end } }), false, "not beaten in the forest: off")
eq(gone[1], 3, "her place plus one")
game.world.events.get = function() return true end
eq(YD.check(game, { env = { period = function() return "DAY" end } }), true, "beaten: she stands")
eq(#gone, 1, "and stays")
game.world.map.id = "SAFFRON_CITY"
eq(YD.check(game, nil), nil, "another map: nothing")

S.finish()
