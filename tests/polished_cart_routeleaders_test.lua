-- The route leaders wait to be spoken to (cart/runtime/RouteLeaders.lua).
--   luajit tests/polished_cart_routeleaders_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart route leaders")
local eq = S.eq

local R = require("cart.runtime.RouteLeaders")

local function trainer(class, scriptKey)
  return { type = "OBJECTTYPE_TRAINER", typeId = 2, sight = 2, scriptKey = "rom",
    trainer = { class = class, member = class, event = 142, scriptKey = scriptKey } }
end
local scripts = {
  leader = { { op = "endifjustbattled" }, { op = "faceplayer" }, { op = "startbattle" } },
  talker = { { op = "endifjustbattled" }, { op = "jumptext" } },
}
local maps = {
  ROUTE_31 = { objects = { trainer(0, "leader"), trainer(34, "leader"), { type = "OBJECTTYPE_SCRIPT" } } },
  ROCKY_BEACH = { objects = { trainer(0, "talker"), trainer(0, nil) } },
  NO_OBJECTS = {},
}
eq(R.install(maps, scripts), 1, "one leader")

local finch = maps.ROUTE_31.objects[1]
eq(finch.type, "OBJECTTYPE_SCRIPT", "a plain person")
eq(finch.typeId, 0, "by number too")
eq(finch.sight, 0, "who sees nobody")
eq(finch.trainer, nil, "with no trainer struct")
eq(finch.scriptKey, "leader", "and his own script")

eq(maps.ROUTE_31.objects[2].sight, 2, "a real trainer still sees")
eq(maps.ROCKY_BEACH.objects[1].sight, 2, "a talking trainer who never battles keeps the scene")
eq(maps.ROCKY_BEACH.objects[2].sight, 2, "so does one with no script")
eq(R.install(maps, scripts), 0, "a second install changes nothing")
eq(R.install(nil, nil), 0, "no tables, nothing")

S.finish()
