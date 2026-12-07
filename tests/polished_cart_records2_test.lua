-- Phase 20, PR 4: RECORDS 2 (cart/runtime/Counters.lua, Records.compute2;
-- the trainer card's Records and Stats cards since the trainer card plan).  Without LOVE, on synthetic saves and
-- event payloads.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Counters = require("cart.runtime.Counters")
local Records = require("cart.runtime.Records")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the counters
local save = {}
for _, key in ipairs({ "trainerWins", "wildKOs", "caught", "hatched", "shiniesMet", "steps" }) do
  eq(Counters.value(save, key), "0", key .. " starts at 0")
end
local function battle(wild, enemy) local core = { wild = wild, enemy = enemy } return { battle = core }, core end
local screen, core = battle(true, { species = "PIDGEY", dvs = { shiny = true } })
Counters.onStarted(save, { battle = core, kind = "wild" })
eq(Counters.get(save, "shiniesMet"), 0, "the core's emit is not read")
Counters.onStarted(save, { battle = screen, kind = "wild" })
eq(Counters.get(save, "shiniesMet"), 1, "a shiny met")
Counters.onStarted(save, { battle = screen, kind = "wild" })
eq(Counters.get(save, "shiniesMet"), 1, "once a battle")
Counters.onEnded(save, { battle = screen, result = "win" })
eq(Counters.get(save, "wildKOs"), 1, "a wild knock-out")
Counters.onEnded(save, { battle = screen, result = "win" })
eq(Counters.get(save, "wildKOs"), 1, "once a battle")
screen = battle(false)
Counters.onEnded(save, { battle = screen, result = "win" })
eq(Counters.get(save, "trainerWins"), 1, "a trainer battle won")
screen = battle(false)
Counters.onEnded(save, { battle = screen, result = "lose" })
eq(Counters.get(save, "trainerWins"), 1, "a loss counts nothing")
screen = battle(true)
Counters.onEnded(save, { battle = screen, result = "caught" })
eq(Counters.get(save, "wildKOs"), 1, "a catch is not a knock-out")
screen = battle(false)
screen.link = true
Counters.onEnded(save, { battle = screen, result = "win" })
eq(Counters.get(save, "trainerWins"), 1, "a link battle never counts")
Counters.add(save, "steps", 12345)
eq(Counters.value(save, "steps"), "12345", "steps")
save.cartTowerStreaks = { towerTop = 21 }
eq(Counters.value(save, "towerBest"), "21", "the best Tower streak from the save")
save.playTime = { hours = 12, minutes = 5 }
eq(Counters.value(save, "playTime"), "12:05", "the play time from the save")
local SaveSerializer = require("src.core.SaveSerializer")
local back = SaveSerializer.decode(SaveSerializer.encode(save))
eq(Counters.value(back, "steps"), "12345", "the counters survive the serializer")
for _, e in ipairs(Counters.LIST) do check(#e[2] <= 8, "a label of eight glyphs at most: " .. e[2]) end
for _, e in ipairs(Counters.LIST) do check(e[2] ~= e[2]:upper(), "Polished's mixed case: " .. e[2]) end

-- ------------------------------------------------------------ the marks
local m = Records.compute2({})
for _, e in ipairs(Records.LIST2) do check(m[e[1]] == false, e[1] .. " not met on a new save") end
m = Records.compute2({ gleamingChallenge = { completed = { monotype = true, hardcore = true } },
  gleamingDexNav = { best = 50 }, gleamingOutbreak = { caught = true } })
check(m.monotype and m.hardcore and not m.solo and not m.noItems, "the challenges completed")
check(m.chain50, "CHAIN 50 at fifty")
check(not Records.compute2({ gleamingDexNav = { best = 49 } }).chain50, "not at 49")
check(m.outbreak, "OUTBREAK")
for _, e in ipairs(Records.LIST2) do check(#e[2] <= 8, "a name of eight glyphs at most: " .. e[2]) end

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
