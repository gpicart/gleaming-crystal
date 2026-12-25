-- Yellow at the foot of Walker's stairs (cart/runtime/YellowSpot.lua).
--   luajit tests/polished_cart_yellow_spot_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local PLACE = require("cart.runtime.RomPlaces").keys

local S = require("tests.harness").suite("polished cart yellow spot")
local check, eq = S.check, S.eq

local YellowSpot = require("cart.runtime.YellowSpot")

local function forest()
  return {
    YELLOW_FOREST = {
      objects = {
        { index = 1, sprite = "SPRITE_WALKER", x = 7, y = 24 },
        { index = 3, sprite = "SPRITE_YELLOW", x = 47, y = 6, radius = { x = 2, y = 1 },
          movement = 2, polishedMovement = "SPRITEMOVEDATA_WANDER" },
      },
      callbacks = { { callback = "MAPCALLBACK_TILES", scriptKey = "36:4c92" } },
    },
  }
end

local maps = forest()
local scripts = {
  [PLACE["YellowForestYellowBattleScript"]] = {
    { op = "startbattle" }, { op = "reloadmapafterbattle" },
    { op = "setevent", event = 1488 }, { op = "checkevent", event = 737 },
  },
}
check(YellowSpot.install(maps, scripts), "installed")
local yellow = maps.YELLOW_FOREST.objects[2]
eq(yellow.x, 7, "at the stairs' x")
eq(yellow.y, 28, "at the stairs' foot")
eq(yellow.polishedMovement, "SPRITEMOVEDATA_STANDING_DOWN", "standing, facing down")
eq(yellow.radius.x + yellow.radius.y, 0, "no wander")
eq(maps.YELLOW_FOREST.objects[1].x, 7, "Walker stays")
eq(maps.YELLOW_FOREST.callbacks[2].callback, "MAPCALLBACK_OBJECTS", "an objects callback")
local cb = scripts[YellowSpot.CALLBACK]
eq(cb[1].event, 1488, "the callback reads EVENT_BEAT_YELLOW")
eq(cb[3].op, YellowSpot.PLACE_OP, "and moves her")
eq(scripts[PLACE["YellowForestYellowBattleScript"]][4].object, 4, "the step aside names her object (index 3, id 4)")
eq(scripts[PLACE["YellowForestYellowBattleScript"]][4].op, YellowSpot.OP, "the step aside right after the event")
eq(scripts[PLACE["YellowForestYellowBattleScript"]][5].event, 737, "and the rest of the script follows")
check(not YellowSpot.install(maps, scripts), "once")
eq(#scripts[PLACE["YellowForestYellowBattleScript"]], 5, "no second step")

-- A ROM that moved her is left alone.
local moved = forest()
moved.YELLOW_FOREST.objects[2].x = 40
check(not YellowSpot.install(moved, {}), "moved in the ROM: left alone")
eq(moved.YELLOW_FOREST.objects[2].x, 40, "and kept")
check(not YellowSpot.install(nil, nil), "no maps")

-- The move beside the stairs finds her in the live list.
local moves = {}
local world = { map = { def = { objects = { { index = 1 }, { index = 9 }, yellow } } } }
function world.moveObject(_, id, x, y) moves[#moves + 1] = { id, x, y } end
check(YellowSpot.placeBeside(world), "placed")
eq(moves[1][1], 4, "by her place in the list plus one")
eq(moves[1][2] * 100 + moves[1][3], 828, "beside the stairs")
check(not YellowSpot.placeBeside({ map = { def = { objects = {} } }, moveObject = function() end }), "no Yellow")

-- The step aside: right from below, down from the side.
eq(YellowSpot.asideStep(7, 29), YellowSpot.STEP_RIGHT, "player below: right")
eq(YellowSpot.asideStep(8, 28), YellowSpot.STEP_DOWN, "player at her side: down")

S.finish()
