-- The new game's screens (docs/dev/last-screens-plan.md, PR 3), without
-- LOVE: the clock card (ui/ClockCard.lua), the photo's licences
-- (ui/PhotoMenu.lua), the speech's stage (NewGame.stageList).  The real run
-- is cart/tests/drivers/newgame.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local ClockCard = require("cart.runtime.ui.ClockCard")
local PhotoMenu = require("cart.runtime.ui.PhotoMenu")
local BagIcons = require("cart.runtime.ui.BagIcons")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- The period by Polished's hours.
eq(ClockCard.period(4).label, "Night", "4 is night")
eq(ClockCard.period(5).label, "Morning", "morning from 5")
eq(ClockCard.period(8).label, "Morning", "8 still morning")
eq(ClockCard.period(9).label, "Day", "day from 9")
local MapPalettes = require("cart.runtime.MapPalettes")
for h = 0, 23 do
  local _, key = ClockCard.period(h)
  eq(key, MapPalettes.clockDaytime(h), "the same period as the map's palettes at " .. h)
end
eq(ClockCard.period(17).label, "Evening", "evening from 17")
eq(ClockCard.period(21).label, "Night", "night from 21")
eq(ClockCard.period(24 + 10).label, "Day", "hours wrap")

-- The cells.
local v = ClockCard.cells({ mode = "clock", phase = "hour", hour = 7, minute = 5 })
eq(table.concat(v.cells), "0705", "24-hour cells")
eq(v.hot, "hour", "the hour lit")
eq(ClockCard.cells({ mode = "clock", phase = "minute", hour = 23, minute = 59 }).hot, "minute", "the minutes lit")
eq(ClockCard.cells({ mode = "clock", phase = "response", hour = 1, minute = 0 }).hot, nil,
  "nothing lit on Elm's answer")
local d = ClockCard.cells({ mode = "day", phase = "day", day = 2 }, "TUESDAY")
check(d.day == "TUESDAY" and d.hot == "day", "Mom's weekday")

-- The yes/no rounds skipped.
eq(ClockCard.next({ phase = "hour" }), "minute", "A on the hour: the minutes")
eq(ClockCard.next({ phase = "minute" }), "response", "A on the minutes: Elm's answer")
eq(ClockCard.next({ phase = "day" }), "finish", "A on the weekday ends it")
eq(ClockCard.next({ phase = "intro" }), nil, "the opening pages are the engine's")
eq(ClockCard.next({ phase = "response" }), nil, "and so is the answer")

-- The lists.
local list = ClockCard.list({ mode = "clock", cells = { "1", "0", "3", "0" }, hot = "hour", hour = 10 })
local found, arrows = {}, 0
for _, e in ipairs(list) do
  if e.small then found[e.small] = true end
  if e.text then found[e.text] = (found[e.text] or 0) end
  if e.glyph then arrows = arrows + 1 end
  check(not e.x or (e.x >= 0 and e.x < 160), "inside the screen")
end
check(found.Day and found.Clock and found["What time is it?"], "the tag, the note, the prompt")
eq(arrows, 2, "an arrow over and under the lit cells")
list = ClockCard.list({ mode = "day", day = "SUNDAY", hot = "day" })
found = {}
for _, e in ipairs(list) do if e.text then found[e.text] = true end end
check(found.SUNDAY, "the weekday's cell")
check(BagIcons.valid(BagIcons.lookup("NEW_GAME").rows), "the bar's tile")

-- The licences.
local cards = PhotoMenu.cards(2, 4)
eq(#cards, 4, "four licences")
check(cards[2].picked and cards[2].y < cards[1].y, "the chosen one raised")
check(cards[1].x >= 0 and cards[4].x + cards[4].w <= 160, "inside the screen")
check(cards[1].y + cards[1].h <= 96, "above the text box")
local photo = PhotoMenu.list(3, { "male", "female", "enby", "beta" }, { "Chris", "Kris", "Crys", "Krys" })
local names, pics = {}, 0
for _, e in ipairs(photo) do
  if e.small then names[e.small] = true end
  if e.call == "pic" then pics = pics + 1 end
end
check(names.Chris and names.Kris and names.Crys and names.Krys and names.Choose, "the default names, the hint")
eq(pics, 4, "a picture on each")

-- The stage.
local NewGame = require("cart.runtime.NewGame")
local stage = NewGame.stageList()
eq(stage[1].h, NewGame.STAGE_BOTTOM, "the field down to the text box")
eq(NewGame.SPEAKER, "Elm", "Elm's tab")

print(("polished_cart_clockcard_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
