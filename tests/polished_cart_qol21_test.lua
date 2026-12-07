-- Phase 21, PR 7: SELECT's item, AUTORUN and the "can evolve" mark
-- (cart/runtime/battle/QuickItem.lua, Options.lua, Evolutions.lua),
-- without LOVE.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local QuickItem = require("cart.runtime.battle.QuickItem")
local Options = require("cart.runtime.Options")
local Evolutions = require("cart.runtime.Evolutions")
local FieldMoveRules = require("cart.runtime.FieldMoveRules")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ SELECT

eq(QuickItem.item({}), nil, "nothing used yet")
eq(QuickItem.item({ gleamingLastItem = "POTION", inventory = { POTION = 2 } }), "POTION", "the last item")
eq(QuickItem.item({ gleamingLastItem = "POTION", inventory = {} }), nil, "none left")
local st = { save = { inventory = { POKE_BALL = 1 } } }
check(QuickItem.records(st, "POKE_BALL"), "a ball from the bag is recorded")
check(not QuickItem.records(st, "PARK_BALL"), "not one the bag lacks")
st.contest = true
check(not QuickItem.records(st, "POKE_BALL"), "not in the contest")
st.contest, st.tutorial = nil, true
check(not QuickItem.records(st, "POKE_BALL"), "not in the tutorial")

-- ------------------------------------------------------------ AUTORUN

eq(Options.get({}, "autorun"), false, "AUTORUN off by default")
check(Options.BY_KEY.autorun.page and not Options.BY_KEY.autorun.start, "on the GLEAMING page only")
local order = {}
for _, row in ipairs(Options.ROWS) do order[#order + 1] = row.key end
local s = table.concat(order, ",")
check(s:find("quickHeal,autorun", 1, true) ~= nil, "after QUICK HEAL")
local S = FieldMoveRules.STEP
eq(FieldMoveRules.step({}, 16, false, true), S.RUN, "AUTORUN: running without B")
eq(FieldMoveRules.step({}, 16, true, true), nil, "B walks")
eq(FieldMoveRules.step({ onBike = true }, 16, false, true), S.BIKE, "the bike is unchanged")

-- ------------------------------------------------------------ can evolve

local data = { pokemon = {
  CHARMANDER = { evolutions = { { method = "EVOLVE_LEVEL", into = "CHARMELEON", level = 16 } } },
  EEVEE = { evolutions = {
    { method = "EVOLVE_ITEM", into = "VAPOREON", item = "WATER_STONE" },
    { method = "EVOLVE_HAPPINESS", into = "ESPEON", time = "MORNDAY" },
  } },
  KADABRA = { evolutions = { { method = "EVOLVE_TRADE", into = "ALAKAZAM", item = "LINKING_CORD" } } },
  ONIX = { evolutions = { { method = "EVOLVE_TRADE", into = "STEELIX", item = "METAL_COAT" } } },
  PIKACHU = {},
} }
local function has(list) return function(id) return list[id] or false end end
local ctx = { data = data, has = has({}), timeOfDay = "DAY" }
eq(Evolutions.canNow({ species = "CHARMANDER", level = 15 }, ctx), nil, "Charmander at 15: no")
check(Evolutions.canNow({ species = "CHARMANDER", level = 16 }, ctx) ~= nil, "at 16: yes")
eq(Evolutions.canNow({ species = "CHARMANDER", level = 30, item = "EVERSTONE" }, ctx), nil, "an Everstone: no")
eq(Evolutions.canNow({ species = "CHARMANDER", level = 30, isEgg = true }, ctx), nil, "an Egg: no")
eq(Evolutions.canNow({ species = "EEVEE", level = 5, happiness = 0 }, ctx), nil, "Eevee with nothing: no")
eq(Evolutions.canNow({ species = "EEVEE", level = 5, happiness = 0 }, { data = data, has = has({ WATER_STONE = true }) }).into,
  "VAPOREON", "a Water Stone in the bag")
eq(Evolutions.canNow({ species = "EEVEE", level = 5, happiness = 200 }, ctx).into, "ESPEON", "happy by day")
eq(Evolutions.canNow({ species = "EEVEE", level = 5, happiness = 200 }, { data = data, has = has({}), timeOfDay = "NITE" }),
  nil, "not at night")
eq(Evolutions.canNow({ species = "KADABRA", level = 36 }, ctx), nil, "Kadabra at 36: no")
check(Evolutions.canNow({ species = "KADABRA", level = 37 }, ctx) ~= nil, "the Linking Cord's 37")
eq(Evolutions.canNow({ species = "ONIX", level = 50 }, ctx), nil, "Onix without a Metal Coat")
check(Evolutions.canNow({ species = "ONIX", level = 50 }, { data = data, has = has({ METAL_COAT = true }) }) ~= nil,
  "with one in the bag")
eq(Evolutions.canNow({ species = "PIKACHU", level = 50 }, ctx), nil, "no rows")
eq(Evolutions.canNow(nil, ctx), nil, "no mon")

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
