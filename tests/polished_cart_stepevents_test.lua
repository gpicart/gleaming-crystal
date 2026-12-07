-- Events started by the player's own steps (cart/runtime/StepEvents.lua):
-- the count per map load, the once-a-visit marks kept through a reload of
-- the same map, and the order the events are asked in.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local StepEvents = require("cart.runtime.StepEvents")

local passed, total = 0, 0
local function ok(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end
local function eq(a, b, label)
  ok(a == b, ("%s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
end

StepEvents.reset("ROUTE_30")
eq(StepEvents.observe("ROUTE_30", 5, 5), 0, "the cell the map loads on is no step")
eq(StepEvents.observe("ROUTE_30", 5, 5), 0, "standing still is no step")
eq(StepEvents.observe("ROUTE_30", 5, 6), 1, "a cell left: one step")
eq(StepEvents.observe("ROUTE_30", 5, 7), 2, "and two")
eq(StepEvents.observe("ROUTE_31", 0, 7), 0, "another map: the count starts again")

StepEvents.reset("PLAYERS_HOUSE_ROOM")
ok(StepEvents.once("visitor"), "the first ask on a visit says yes")
ok(not StepEvents.once("visitor"), "the second says no")
ok(StepEvents.fired("visitor"), "and the mark is read")
StepEvents.reset("PLAYERS_HOUSE_ROOM")
ok(StepEvents.fired("visitor"), "the same map loaded again (after a battle): the mark stays")
StepEvents.reset("ROUTE_30")
StepEvents.reset("PLAYERS_HOUSE_ROOM")
ok(not StepEvents.fired("visitor"), "back from another map: the mark is gone")

-- The order, and the world's state.
StepEvents.events = {}
local asked = {}
StepEvents.register("a", function(_, steps) asked[#asked + 1] = "a" .. steps return false end)
StepEvents.register("b", function() asked[#asked + 1] = "b" return true end)
StepEvents.register("c", function() asked[#asked + 1] = "c" return true end)
local world = {
  map = { id = "ROUTE_32" }, player = { cellX = 1, cellY = 1, moving = false }, vm = {},
  busy = function() return false end,
}
StepEvents.reset("ROUTE_32")
ok(not StepEvents.check(world), "no step yet: nothing asked")
eq(#asked, 0, "nobody asked")
world.player.cellY = 2
ok(StepEvents.check(world), "a step: the first that answers starts")
eq(table.concat(asked, ","), "a1,b", "asked in order, c not asked")
world.player.cellY = 3
world.busy = function() return true end
asked = {}
ok(not StepEvents.check(world), "a script running: nothing asked")
StepEvents.register("a", function() asked[#asked + 1] = "A" return false end)
eq(#StepEvents.events, 3, "registering a name again replaces it")

print(("polished_cart_stepevents_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
