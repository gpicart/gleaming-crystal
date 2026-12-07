-- The counters' achievements (cart/runtime/Achievements.lua,
-- docs/dev/category-prizes-plan.md, PR 2).
--   luajit tests/polished_cart_achievements_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart achievements")
local check, eq = S.check, S.eq

local A = require("cart.runtime.Achievements")
local Counters = require("cart.runtime.Counters")

local function keys(list)
  local out = {}
  for _, o in ipairs(list) do out[#out + 1] = o.key .. o.at end
  return table.concat(out, ",")
end
local said, got = {}, {}
local function env()
  said, got = {}, {}
  return {
    say = function(t) said[#said + 1] = t end,
    giveItem = function(id, n) got[#got + 1] = id .. "x" .. n; return id, true end,
  }
end

-- The table: six counters, the plan's tiers, rising.
eq(#A.ORDER, 6, "six counters pay")
for _, key in ipairs({ "shiniesMet", "towerBest", "challenger", "cups", "playTime" }) do
  check(A.TIERS[key] == nil, key .. ": no achievement")
end
local n = 0
for _, key in ipairs(A.ORDER) do
  local last = 0
  for _, tier in ipairs(A.TIERS[key]) do
    check(tier.at > last and #tier.items > 0, key .. " " .. tier.at .. ": rises, pays")
    last = tier.at
    n = n + 1
  end
  local known = false
  for _, e in ipairs(Counters.LIST) do if e[1] == key then known = true end end
  check(known, key .. " is a counter of the page")
end
eq(n, 28, "twenty-eight boxes in a whole save")

-- Each tier once.
local save = {}
eq(keys(A.owed(save, true)), "", "a new save: nothing")
Counters.add(save, "wildKOs", 9)
eq(keys(A.owed(save, true)), "", "9 KOs: nothing")
Counters.add(save, "wildKOs")
eq(keys(A.owed(save, true)), "wildKOs10", "10 KOs: the first tier")
local paid = A.giveAll(save, true, env())
eq(keys(paid), "wildKOs10", "paid")
eq(table.concat(got, ","), "POKE_BALLx5", "5 Poké Balls")
eq(said[1], A.TEXT.title .. "\f10 wild\nPokémon defeated!", "the boxes")
eq(A.paid(save, "wildKOs"), 1, "the tier remembered")
eq(keys(A.owed(save, true)), "", "never twice")

-- Two tiers crossed at once, and two counters.
Counters.add(save, "wildKOs", 90)
Counters.add(save, "steps", 1000)
eq(keys(A.owed(save, true)), "wildKOs50,wildKOs100,steps1000", "two tiers of one counter and one of another")
paid = A.giveAll(save, true, env())
eq(#paid, 3, "all in one go")
eq(table.concat(got, ","), "GREAT_BALLx5,GREAT_BALLx10,REPELx3", "their items, in order")
eq(said[#said - 1], A.TEXT.title .. "\f1,000 steps\nwalked!", "a thousand with its comma")

-- Singular tiers.
eq(A.lines("hatched", 1), A.TEXT.title .. "\f1 Egg\nhatched!", "one Egg")
eq(A.lines("hatched", 5), A.TEXT.title .. "\f5 Eggs\nhatched!", "five Eggs")

-- EXTRAS Off: remembered, paid once it is on.
save = {}
Counters.add(save, "caught", 30)
eq(keys(A.owed(save, false)), "", "EXTRAS Off: nothing paid")
eq(#A.giveAll(save, false, env()), 0, "and nothing given")
eq(keys(A.owed(save, true)), "caught10,caught25", "EXTRAS on again: both tiers")

-- An old save past many tiers.
local old = { gleamingCounters = { trainerWins = 260, hatched = 6, alphas = 25, steps = 120000 } }
eq(keys(A.owed(old, true)),
  "trainerWins10,trainerWins50,trainerWins100,trainerWins250,hatched1,hatched5,alphas1,alphas5,alphas10,alphas25,"
    .. "steps1000,steps10000,steps50000,steps100000", "an old save: everything passed")

-- A full bag: the PC, said.
save = { gleamingCounters = { alphas = 1 } }
local e = env()
e.giveItem = function(id) return id, false end
A.giveAll(save, true, e)
eq(said[#said], A.TEXT.full, "a full bag: sent to the PC")

-- The Counters page: the next tier while it fits.
save = { gleamingCounters = { wildKOs = 37, steps = 1234, trainerWins = 137 } }
eq(A.pageValue(save, "wildKOs", "37", "Wild KOs", true), "37/50", "37/50")
eq(A.pageValue(save, "steps", "1234", "Steps", true), "1234/10k", "thousands as k")
eq(A.pageValue(save, "trainerWins", "137", "Trainers", true), "137/250", "Trainers fits")
eq(A.pageValue(save, "wildKOs", "37", "Wild KOs", false), "37", "EXTRAS Off: the value alone")
eq(A.pageValue(save, "cups", "4", "Cups", true), "4", "no tiers: the value alone")
save.gleamingCounters.wildKOs = 600
eq(A.pageValue(save, "wildKOs", "600", "Wild KOs", true), "600", "all tiers passed: the value alone")
eq(A.pageValue({ gleamingCounters = { steps = 99999 } }, "steps", "99999", "Steps", true), "99999/100k",
  "the longest steps value fits")
eq(A.pageValue({ gleamingCounters = { steps = 9999 } }, "steps", "9999", "Steps-long-label", true), "9999",
  "a row that would not fit: the value alone")

-- The step listener: never while busy, and only after a few idle frames.
A.state.off, A.state.idle = nil, 0
local Snapshot = require("cart.runtime.Snapshot")
local settled = Snapshot.settled
local started
local game = {
  save = { gleamingCounters = { alphas = 1 } },
  data = { gen2Scripts = {} },
  world = { vm = { start = function(_, key) started = key end } },
}
Snapshot.settled = function() return false end
for _ = 1, 30 do A.step(game) end
check(started == nil, "busy: no box")
Snapshot.settled = function() return true end
package.loaded["cart.runtime.Options"] = package.loaded["cart.runtime.Options"] or require("cart.runtime.Options")
for _ = 1, A.IDLE_FRAMES - 1 do A.step(game) end
check(started == nil, "not yet idle long enough")
A.step(game)
eq(started, A.SCRIPT, "idle: the boxes' script")
started = nil
A.state.off = true
for _ = 1, 30 do A.step(game) end
check(started == nil, "off: nothing")
A.state.off = nil
Snapshot.settled = settled

-- Every line fits.
local Rivals = require("cart.runtime.Rivals")
for _, key in ipairs(A.ORDER) do
  for _, tier in ipairs(A.TIERS[key]) do
    local errs = Rivals.lineErrors(A.lines(key, tier.at))
    eq(#errs, 0, key .. " " .. tier.at .. " fits (" .. tostring(errs[1]) .. ")")
  end
end
for _, k in ipairs({ "item", "items", "full" }) do
  local errs = Rivals.lineErrors((A.TEXT[k]:gsub("%%d", "20"):gsub("%%s", "WWWWWWWWWWWW")))
  eq(#errs, 0, "the line " .. k .. " fits (" .. tostring(errs[1]) .. ")")
end

S.finish()
