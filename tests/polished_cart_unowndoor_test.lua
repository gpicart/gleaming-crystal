-- The Elite Four opens the Unown door (cart/runtime/UnownDoor.lua): the
-- event on arrival, EXTRAS, the scientist's branch.
--   luajit tests/polished_cart_unowndoor_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart unown door")
local check, eq = S.check, S.eq

local Door = require("cart.runtime.UnownDoor")

local function events(set)
  return { get = function(_, n) return set[n] or false end, set = function(_, n, v) set[n] = v end }
end

-- When.
eq(Door.due(events({})), false, "closed before the Elite Four")
eq(Door.due(events({ [73] = true })), true, "opened after them")
eq(Door.due(events({ [73] = true }), false), false, "not with EXTRAS Off")
eq(Door.due(events({ [73] = true, [702] = true })), false, "already open")
eq(Door.due(nil), false, "no world")

-- On arrival.
do
  local set = {}
  local world = { events = events(set) }
  eq(Door.arrive(world, {}), false, "before the League: nothing")
  set[73] = true
  eq(Door.arrive(world, { gleamingOptions = { extras = false } }), false, "EXTRAS Off: Polished's, the Unown only")
  check(not set[702], "the door stays shut")
  eq(Door.arrive(world, {}), true, "the League: open")
  check(set[702], "EVENT_DOOR_OPENED_IN_RUINS_OF_ALPH set")
  eq(Door.arrive(world, {}), false, "once")
end

-- The scientist: with the door open, the doll and no second quake.
do
  local scripts = {
    [Door.SCRIPT] = {
      { op = "writetext", text = "2a:6c4e" }, { op = "promptbutton" },
      { op = "setevent", event = 590 },
      { op = "writetext", text = "2a:6cbe" }, { op = "promptbutton" },
      { op = "writetext", text = Door.CUT_TEXT }, { op = "pause", frames = 30 }, { op = "closetext" },
      { op = "earthquake", param = 60 },
    },
  }
  eq(Door.patchScript(scripts), true, "placed")
  local list = scripts[Door.SCRIPT]
  eq(list[6].op, "checkevent", "the check before the cut line")
  eq(list[6].event, 702, "of the door")
  eq(list[7].op, "iftruefwd", "and the branch")
  eq(list[7].script, Door.OPEN, "to the cart's ending")
  eq(list[8].text, Door.CUT_TEXT, "the quake's way unchanged")
  local open = scripts[Door.OPEN]
  eq(open[1].op, "closetext", "the text closed")
  eq(open[2].op == "setevent" and open[2].event, 2190, "the climax marked done")
  eq(open[3].op, "end", "and the end")
  eq(Door.patchScript(scripts), false, "not twice")
  eq(Door.patchScript({ [Door.SCRIPT] = { { op = "writetext", text = "2a:0000" } } }), false,
    "a moved script is left alone")
  eq(Door.patchScript(nil), false, "no data")
end

S.finish()
