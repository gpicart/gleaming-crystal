-- The cart's map events (phase 2, PR 4): cart/runtime/MapEvents.lua.
-- ROM-free: bg_events hand-built in the cache's shapes.
--   luajit tests/polished_cart_world_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart world")
local check, eq = S.check, S.eq

local MapEvents = dofile("cart/runtime/MapEvents.lua")

-- ---------------------------------------------------------------- bg events

local map = {
  bgEvents = {
    { x = 8, y = 8, kind = 7, event = "BGEVENT_JUMPTEXT", text = "29:4520" },
    { x = 1, y = 1, kind = 8, event = "BGEVENT_JUMPSTD", scriptKey = "2f:4172" },
    { x = 6, y = 0, kind = 5, event = "BGEVENT_IFSET", eventFlag = 599, scriptKey = "2a:44f3" },
    { x = 3, y = 2, kind = 35, event = "BGEVENT_ITEM", item = 25, eventFlag = 243 },
    { x = 4, y = 4, kind = 9, event = "BGEVENT_GROTTOITEM", eventFlag = 2 },
    { x = 2, y = 5, kind = 2, event = "BGEVENT_DOWN", scriptKey = "29:4c9a" },
    { x = 5, y = 1, kind = 0, event = "BGEVENT_READ", scriptKey = "2d:41ec" },
    { x = 4, y = 23, kind = 8, event = "BGEVENT_JUMPSTD", scriptKey = "2f:4bf1", stdArg = 1 },
  },
}
local scripts = {}
local counts = MapEvents.normalize("TEST_MAP", map, scripts)
local ev = map.bgEvents
eq(ev[1].kind, 0, "JUMPTEXT reads as READ")
eq(ev[1].scriptKey, "cart:bg:TEST_MAP:1", "with a script of its own")
local body = scripts["cart:bg:TEST_MAP:1"] or {}
eq(#body, 1, "one command")
eq(body[1] and body[1].op, "jumptext", "jumptext")
eq(body[1] and body[1].text, "29:4520", "the sign's own text")
eq(ev[2].kind, 0, "JUMPSTD reads as READ")
eq(ev[2].scriptKey, "2f:4172", "on the std script the cache already points at")
eq(ev[3].kind, 5, "IFSET keeps its kind")
eq(ev[3].event, 599, "and its flag goes where the engine reads it")
eq(ev[4].kind, MapEvents.OFF, "hidden items are off until the items come in")
eq(ev[5].kind, MapEvents.IFNOTSET, "the grotto's item runs while its flag is clear")
eq(ev[5].event, 2, "on its flag")
eq(ev[8].kind, 0, "a JUMPSTD with an argument reads as READ")
eq(ev[8].scriptKey, "cart:bg:TEST_MAP:8", "through a script of its own")
local std = scripts["cart:bg:TEST_MAP:8"] or {}
eq(std[1] and std[1].op, "setval", "setval first (Polished's .jumpstd)")
eq(std[1] and std[1].value, 1, "the argument")
eq(std[2] and std[2].op, "sjump", "then the std script")
eq(std[2] and std[2].script, "2f:4bf1", "the one the cache points at")
eq(ev[6].kind, 2, "a facing event is the same number in both games")
eq(ev[7].kind, 0, "and so is READ")
eq(ev[1].polishedKind, 7, "the cache's own kind is kept")
eq(ev[3].polishedEvent, "BGEVENT_IFSET", "and its name")
eq(counts.jumptext, 1, "counted: jumptext")
eq(counts.off, 1, "counted: off")
local again = MapEvents.normalize("TEST_MAP", map, scripts)
eq(again.jumptext + again.jumpstd + again.conditional + again.off, 0, "a second run changes nothing")
eq(ev[1].kind, 0, "still READ")

local total = MapEvents.apply({ A = { bgEvents = { { kind = 7, event = "BGEVENT_JUMPTEXT", text = "1:2" } } },
  B = { bgEvents = {} }, generation = 2 }, scripts)
eq(total.jumptext, 1, "apply walks every map and skips non-tables")

-- The decorations moved to tests/polished_cart_decorations_test.lua
-- (phase 25, PR 1).

S.finish()
