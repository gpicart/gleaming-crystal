-- Two maps with one scene byte (cart/runtime/SharedScenes.lua): Route 23's
-- eight guards count the badges across its south and north halves.
--
--   luajit tests/polished_cart_sharedscenes_test.lua
package.path = "./?.lua;./.upstream/?.lua;" .. package.path

local SharedScenes = require("cart.runtime.SharedScenes")
local passed, failed = 0, 0
local function eq(got, want, label)
  if got == want then passed = passed + 1 return end
  failed = failed + 1
  print(("FAIL %s: got %s, want %s"):format(label, tostring(got), tostring(want)))
end

local scenes = SharedScenes.share({ ROUTE_23_SOUTH = 5, ELMS_LAB = 2 })
eq(scenes.ROUTE_23_NORTH, 5, "the north goes on from the south's count")
scenes.ROUTE_23_NORTH = 6
eq(scenes.ROUTE_23_SOUTH, 6, "the north's guard moves the south's scene too")
eq(rawget(scenes, "ROUTE_23_NORTH"), nil, "one scene is kept (and saved)")
scenes.NEW_BARK_TOWN = 1
eq(scenes.NEW_BARK_TOWN, 1, "another map keeps its own")
eq(scenes.ELMS_LAB, 2, "and one already there")
eq(scenes.ROUTE_24, nil, "a map with no scene has none")

local old = SharedScenes.share({ ROUTE_23_SOUTH = 5, ROUTE_23_NORTH = 0 })
eq(old.ROUTE_23_NORTH, 5, "a save that kept both: the furthest")
eq(SharedScenes.share({ ROUTE_23_NORTH = 8 }).ROUTE_23_SOUTH, 8, "or the only one")

local World = { loadPlayerData = function(self, save) self.mapScenes = { ROUTE_23_SOUTH = save } return "done" end }
SharedScenes.install(World)
local world = {}
eq(World.loadPlayerData(world, 3), "done", "the load answers as before")
eq(world.mapScenes.ROUTE_23_NORTH, 3, "and the world's scenes are shared")

print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
