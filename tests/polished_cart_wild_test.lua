-- The cart's wild Pokemon and battles (phase 3, PR 3):
-- cart/runtime/Encounters.lua and cart/runtime/MoveSplit.lua.  ROM-free:
-- rows hand-built in the cache's shapes.
--   luajit tests/polished_cart_wild_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart wild")
local check, eq = S.check, S.eq

local Encounters = dofile("cart/runtime/Encounters.lua")
local MoveSplit = dofile("cart/runtime/MoveSplit.lua")

-- ------------------------------------------------------------- levels

local base = { [0] = 4, 8, 12, 16, 20, 24, 28, 32, 36, 40, 43, 46, 49, 52, 55, 58, 61 }
eq(Encounters.level(5, 3, base), 5, "a plain level stays")
eq(Encounters.level(100, 3, base), 100, "MAX_LEVEL is still a plain level")
eq(Encounters.level(178, 0, base), 4, "LEVEL_FROM_BADGES is the base level")
eq(Encounters.level(180, 8, base), 38, "two above it, at eight badges")
eq(Encounters.level(172, 0, base), 2, "an underflow is level 2")
eq(Encounters.level(254, 16, base), 99, "an overflow is level 99")
eq(Encounters.level(178, 20, base), 61, "more than sixteen badges reads the last row")

-- -------------------------------------------------------------- rows

local polished = {
  badgeBaseLevels = base,
  grass = {
    ROUTE_29 = { map = "ROUTE_29", rates = { MORN = 25, DAY = 25, NITE = 25, EVE = 25 },
      slots = { MORN = { { species = "PIDGEY", level = 2 } }, DAY = { { species = "SENTRET", level = 3 } },
        NITE = { { species = "HOOTHOOT", level = 2 }, { species = "NEWMON", level = 2 } },
        EVE = { { species = "PIDGEY", level = 2 } } } },
    BAY = { map = "BAY", rates = { MORN = 10, DAY = 10, NITE = 10 },
      slots = { MORN = { { species = "PIDGEY", level = 180 } }, DAY = {}, NITE = {} } },
  },
  water = { LAKE = { map = "LAKE", rate = 10, slots = { { species = "TENTACOOL", level = 177 } } } },
}
local known = function(id) return id ~= "NEWMON" end
local tables, relative, counts = Encounters.build(polished, known)
eq(tables.grass.ROUTE_29.slots.DAY[1].species, "SENTRET", "a grass slot")
check(tables.grass.ROUTE_29.slots.EVE == nil and tables.grass.ROUTE_29.rates.EVE == nil,
  "an EVE table is left out (the engine's periods are MORN, DAY and NITE)")
eq(#tables.grass.ROUTE_29.slots.NITE, 1, "a species the engine lacks is dropped")
eq(tables.water.LAKE.rate, 10, "a water row")
eq(tables.grass.BAY.slots.MORN[1].level, 6, "a badge-relative slot starts at no badges")
eq(tables.water.LAKE.slots[1].level, 3, "on water too")
eq(counts.relative .. "/" .. counts.dropped .. "/" .. counts.maps, "2/1/3", "counted")
Encounters.relevel(relative, 8, base)
eq(tables.grass.BAY.slots.MORN[1].level, 38, "and is releveled for eight badges")
check(polished.grass.BAY.slots.MORN[1].level == 180, "the cache's rows are not touched")

-- Headbutt and Rock Smash: Polished's sets, the engine's species only, the
-- badge-relative levels at no badges and again once the game is up.
local treePolished = {
  badgeBaseLevels = base,
  trees = { YELLOW_FOREST = "TREEMON_SET_FOREST" }, rocks = { ROUTE_19 = "TREEMON_SET_ROCK" },
  treeSets = {
    TREEMON_SET_FOREST = { common = { { species = "HOOTHOOT", chance = 50, level = 10 },
      { species = "NEWMON", chance = 50, level = 10 } },
      rare = { { species = "PINECO", chance = 100, level = 180 } } },
    TREEMON_SET_ROCK = { common = { { species = "KRABBY", chance = 100, level = 15 } } },
  },
}
local trees = Encounters.treeTables(treePolished, known)
eq(trees.trees.YELLOW_FOREST, "TREEMON_SET_FOREST", "Polished's tree maps")
eq(trees.rocks.ROUTE_19, "TREEMON_SET_ROCK", "Polished's rock maps")
eq(#trees.treeSets.TREEMON_SET_FOREST.common, 1, "a species the engine lacks is dropped")
eq(trees.treeSets.TREEMON_SET_FOREST.rare[1].level, Encounters.level(180, 0, base), "a relative level at no badges")
check(trees.treeSets.TREEMON_SET_ROCK.rare == nil, "the rock set has one list")
local live = Encounters.treeLive(treePolished, trees.treeSets, known, {})
eq(#live, 1, "one badge-relative tree row")
Encounters.relevel(live, 8, base)
eq(trees.treeSets.TREEMON_SET_FOREST.rare[1].level, Encounters.level(180, 8, base), "relevelled after a badge")

-- ------------------------------------------------------------- the split

local categories, n = MoveSplit.categories({
  BITE = { category = "PHYSICAL" }, EMBER = { category = "SPECIAL" }, GROWL = { category = "STATUS" } })
eq(n, 2, "two damaging moves")
eq(categories.BITE, "physical", "Bite is physical")
check(categories.GROWL == nil, "a status move has no category to give")
local stats = { calls = 0, changed = 0 }
local hook = MoveSplit.hook(categories, stats)
local darkType = { category = "special", index = 17 }
local types = { DARK = darkType, FIRE = { category = "special" } }
local screens = {}
local battle = { screenActive = function(_, _target, physical) screens[#screens + 1] = physical return physical end }
local seen
local c = { battle = battle, target = {}, move = { id = "BITE" },
  opts = { moveType = "DARK", types = types, screen = false } }
hook(function(ctx) seen = ctx.opts.types.DARK.category return 42 end, c)
eq(seen, "physical", "the formula sees Bite as physical")
eq(types.DARK.category, "special", "the shared type table is not changed")
eq(c.opts.types.DARK.index, 17, "the copy keeps the type's other fields")
eq(c.opts.screen, true, "the screen is asked again with the move's category")
c = { move = { id = "EMBER" }, opts = { moveType = "FIRE", types = types } }
hook(function(ctx) seen = ctx.opts.types end, c)
check(seen == types, "a move whose category matches its type's is left alone")
eq(stats.calls .. "/" .. stats.changed, "2/1", "counted")

S.finish()
