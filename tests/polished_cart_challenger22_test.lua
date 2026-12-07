-- Phase 22, PR 5: the Champion's challenger (cart/runtime/Challenger.lua).
-- Without LOVE, on synthetic saves.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Challenger = require("cart.runtime.Challenger")
local DailyObjects = require("cart.runtime.DailyObjects")
local Wanderer = require("cart.runtime.Wanderer")
local Options = require("cart.runtime.Options")
local Counters = require("cart.runtime.Counters")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- The tiers, the level, the points.
eq(Challenger.tier(0), 0, "tier 0")
eq(Challenger.tier(4), 0, "tier 0 at 4")
eq(Challenger.tier(5), 5, "tier 5")
eq(Challenger.tier(9), 5, "tier 5 at 9")
eq(Challenger.tier(10), 10, "tier 10")
eq(Challenger.tier(19), 10, "tier 10 at 19")
eq(Challenger.tier(20), 20, "tier 20")
eq(Challenger.tier(99), 20, "tier 20 at 99")
eq(Challenger.level(50, 0), 70, "never below 70")
eq(Challenger.level(80, 0), 80, "the party's top")
eq(Challenger.level(80, 7), 87, "plus one per defense")
eq(Challenger.level(95, 30), 100, "up to 100")
eq(Challenger.points(1), 3, "3 BP")
eq(Challenger.points(5), 4, "plus one at five")
eq(Challenger.points(12), 5, "plus two at ten")
eq(Challenger.points(60), 10, "up to 10")

-- The streak.
local save = { player = { id = 4242 } }
eq(Challenger.recordsValue(save), "0/0", "no record yet")
local s, p = Challenger.noteWin(save)
eq(s, 1, "one defense")
eq(p, 3, "3 BP")
Challenger.noteWin(save)
Challenger.noteWin(save)
eq(Challenger.record(save).best, 3, "the best")
Challenger.noteLoss(save)
eq(Challenger.record(save).streak, 0, "a loss ends the streak")
eq(Challenger.record(save).best, 3, "the best stays")
eq(Challenger.recordsValue(save), "0/3", "RECORDS 2's value")
eq(Counters.value(save, "challenger"), "0/3", "through Counters")

-- Open after Red, with EXTRAS.
check(not Challenger.open(save), "not before Red")
eq(#Challenger.agendaRows(save), 0, "no AGENDA row before Red")
save.gleamingRedBeaten = true
check(Challenger.open(save), "open after Red")
local c = Challenger.today(save)
check(c and c.class and c.sprite and c.name, "a challenger today")
eq(Challenger.today(save), c, "kept for the day")
local found = false
for _, row in ipairs(Wanderer.CLASSES) do if row[1] == c.class and row[2] == c.sprite then found = true end end
check(found, "a class of the pool")
local AgendaText = require("cart.runtime.ui.Agenda").text
eq(AgendaText(Challenger.agendaRows(save)[1]), "Challenger: Waiting", "the AGENDA: waiting")
c.done = true
eq(AgendaText(Challenger.agendaRows(save)[1]), "Challenger: Done ★", "the AGENDA: done")
Challenger.noteWin(save)
eq(AgendaText(Challenger.agendaRows(save)[1]), "Challenger: Done - 1 defense ★", "the AGENDA: the streak in the row")
check(Challenger.object({ game = { save = save } }, Challenger.MAP) == nil, "no object once fought")
save.gleamingDaily = nil
local real = DailyObjects.today
local classes = {}
for day = 0, 100 do
  DailyObjects.today = function() return day end
  save.gleamingDaily = nil
  classes[Challenger.today(save).class] = true
end
DailyObjects.today = real
local n = 0
for _ in pairs(classes) do n = n + 1 end
check(n >= 8, "the class varies with the day: " .. n)
save.gleamingDaily = nil
Options.set(save, "extras", false)
check(Challenger.today(save) == nil, "EXTRAS Off: none")
Options.set(save, "extras", true)

-- The lines fit.
for _, t in ipairs({ Challenger.GREETING, Challenger.WIN, Challenger.LOSS, Challenger.WON:format(99, 10),
    Challenger.LOST }) do
  for line in (t .. "\n"):gsub("\v", "\n"):gmatch("([^\n]*)\n") do check(#line <= 18, "line fits: " .. line) end
end
for _, r in ipairs({ "Challenger waiting", "Challenger: done", "Title defenses: 99" }) do
  check(#r <= 18, "AGENDA row fits: " .. r)
end

print(("%d/%d passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
