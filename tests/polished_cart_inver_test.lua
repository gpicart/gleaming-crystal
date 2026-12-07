-- Phase 13, PR 5c: Psychic Inver (cart/runtime/Inver.lua): his party, the
-- inverse chart and the score.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Inver = require("cart.runtime.Inver")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- data/trainers/psychic_inver.asm: seven mons (NUM_INVER_MONS), level 65.
eq(#Inver.MONS, 7, "seven mons in the group")

-- ShuffleRange is a permutation; the party takes slots 6 down to 1.
for seed = 1, 20 do
  math.randomseed(seed)
  local order = Inver.shuffle(7, function(n) return math.random(0, n - 1) end)
  local seen, ok = {}, #order == 7
  for _, i in ipairs(order) do
    if seen[i] or i < 0 or i > 6 then ok = false end
    seen[i] = true
  end
  check(ok, "shuffle " .. seed .. " is a permutation of 0..6")
  local party = Inver.party(function(n) return math.random(0, n - 1) end, function(id) return "E:" .. id end)
  local species = {}
  for _, mon in ipairs(party) do
    check(not species[mon.species], "no mon twice (" .. mon.species .. ")")
    species[mon.species] = true
    check(mon.level == 65 and #mon.moves == 4, "level 65 and four moves")
  end
  eq(#party, 6, "six in the party")
end
-- With no swaps (RandomRange answering the top), index 0 is never used:
-- Exeggutor stays out.
local party = Inver.party(function(n) return n - 1 end)
local names = {}
for _, mon in ipairs(party) do names[mon.species] = true end
check(not names.EXEGGUTOR and names.ALAKAZAM, "slot 0 is left out")
eq(party[1].species, "ALAKAZAM", "the lead is wInverIndexes[6]")

-- The inverse chart.
local rows = Inver.inverseRows({
  { attacker = "FIRE", defender = "GRASS", multiplier = 20 },
  { attacker = "FIRE", defender = "WATER", multiplier = 5 },
  { attacker = "ELECTRIC", defender = "GROUND", multiplier = 0 },
}, { { attacker = "NORMAL", defender = "GHOST", multiplier = 0 }, { attacker = "FIRE", defender = "GRASS", multiplier = 20 } })
local function find(a, d)
  for _, r in ipairs(rows) do if r.attacker == a and r.defender == d then return r.multiplier end end
end
eq(find("FIRE", "GRASS"), 5, "super effective turns not very")
eq(find("FIRE", "WATER"), 20, "not very turns super")
eq(find("ELECTRIC", "GROUND"), 20, "no effect turns super")
eq(find("NORMAL", "GHOST"), 20, "Foresight's rows are in, super effective")
eq(find("GROUND", "FLYING"), 20, "Ground on Flying is super effective")
eq(#rows, 5, "each row once")

-- The score.
eq(Inver.scored(0, 20), 1, "+1 a super effective hit")
eq(Inver.scored(0, 40), 1, "+1 an extremely effective one")
eq(Inver.scored(0, 5), -2, "-2 a not very effective one")
eq(Inver.scored(3, 10), 3, "nothing for a neutral hit")
eq(Inver.scored(127, 20), 127, "capped at 127")
eq(Inver.scored(-127, 5), -128, "and at -128")

-- PickPsychicInverParty writes his party into the live class and into
-- Identity's index of trainers, so the trainer.party hook dresses and scales
-- it (gpicart's playtest, 2026-12-03: the cache has no party for INVER, so
-- the hook found no entry and his team stayed at 65 with LEVEL SCALING on).
do
  local Specials = require("cart.runtime.Specials")
  local Identity = require("cart.runtime.battle.Identity")
  local Scaling = require("cart.runtime.battle.Scaling")
  local class = { id = "INVER", index = 122, trainers = {} }
  local mod = {
    hooks = { wrap = function() end },
    events = { on = function() end },
    game = { data = { trainers = { classes = { INVER = class } } } },
  }
  local ok, err = pcall(Inver.apply, mod, { data = function() return nil end }, nil)
  check(ok, "Inver applies on stubs" .. (ok and "" or (": " .. tostring(err))))
  Identity.state.trainers = { INVER = {} }
  check(Specials.HANDLERS.PickPsychicInverParty ~= nil, "the special has a handler")
  if Specials.HANDLERS.PickPsychicInverParty then
    Specials.HANDLERS.PickPsychicInverParty()
    eq(#class.trainers[1].party, 6, "six in the live class")
    local entry = Identity.state.trainers.INVER.INVER1
    check(entry ~= nil, "Identity has his entry (the trainer.party hook reads it)")
    check(entry and entry.trainer == class.trainers[1] and entry.class == class and entry.member == 1,
      "the entry is the party written")
    check(entry and Scaling.isBoss(entry.class), "Inver is a boss (LEVEL SCALING Bosses, DIFFICULTY)")
  end
end

print(("polished_cart_inver_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
