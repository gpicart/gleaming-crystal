-- Phase 22, PR 2: the fishing chain (cart/runtime/Fishing.lua and
-- cart/runtime/DexNavChain.lua): the bite favours the chained species, and
-- running from another hooked species keeps the chain.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Fishing = require("cart.runtime.Fishing")
local Chain = require("cart.runtime.DexNavChain")

local checks = require("tests.polished_harness").new()
local eq = checks.eq
local function fixed(v) return function() return v end end

-- ------------------------------------------------------------ the odds
eq(Fishing.chainChance(0), 30, "30% at no count")
eq(Fishing.chainChance(1), 32, "plus 2 per count")
eq(Fishing.chainChance(10), 50, "50% at 10")
eq(Fishing.chainChance(20), 70, "70% at 20")
eq(Fishing.chainChance(99), 70, "never above 70%")

-- ------------------------------------------------------------ the list
local group = {
  old = { { chance = 179, level = 10, species = "MAGIKARP" }, { chance = 255, level = 10, species = "KRABBY" } },
  good = { { chance = 100, level = 20, species = "MAGIKARP" },
    { chance = 255, level = 20, species = 0, day = { species = "CORSOLA", level = 20 },
      nite = { species = "STARYU", level = 20 } } },
}
eq(Fishing.levelOf(group, "old", "DAY", "KRABBY"), 10, "Krabby on the Old Rod's list")
eq(Fishing.levelOf(group, "good", "DAY", "CORSOLA"), 20, "Corsola by day (the time row)")
eq(Fishing.levelOf(group, "good", "NITE", "CORSOLA"), nil, "not at night")
eq(Fishing.levelOf(group, "good", "NITE", "STARYU"), 20, "Staryu at night")
eq(Fishing.levelOf(group, "super", "DAY", "KRABBY"), nil, "no Super Rod list")

local chain = { species = "KRABBY", count = 10 }
local bite = { species = "MAGIKARP", level = 10 }
local roll, on = Fishing.withChain(bite, group, "old", "DAY", chain, fixed(49))
eq(roll.species, "KRABBY", "a roll under 50 becomes the chained species")
eq(roll.level, 10, "at its row's level")
eq(on, true, "the chain's species is on the list")
roll, on = Fishing.withChain(bite, group, "old", "DAY", chain, fixed(50))
eq(roll.species, "MAGIKARP", "a roll of 50 keeps the bite")
eq(on, true, "still on the list")
roll, on = Fishing.withChain(bite, group, "good", "DAY", chain, fixed(0))
eq(roll.species, "MAGIKARP", "Krabby is not on the Good Rod's list: the bite stands")
eq(on, false, "and the chain is not on it")
roll = Fishing.withChain(nil, group, "old", "DAY", chain, fixed(0))
eq(roll, nil, "no bite, nothing to replace")
roll, on = Fishing.withChain(bite, group, "old", "DAY", nil, fixed(0))
eq(roll.species, "MAGIKARP", "no chain, the bite as it is")

-- ------------------------------------------------------------ running
local save = { inventory = { NAV_BOOSTER = 1 } }
Chain.set(save, { species = "KRABBY", count = 4, map = "ROUTE_40" })
local fished = { species = "MAGIKARP", chainOnList = true }
eq(Chain.onBattleEnded(save, "MAGIKARP", "run", "ROUTE_40", fished), 4, "running from a hooked Magikarp keeps it")
eq(Chain.get(save).count, 4, "the count unchanged")
eq(Chain.onBattleEnded(save, "MAGIKARP", "run", "ROUTE_40", { species = "MAGIKARP", chainOnList = false }), nil,
  "not when Krabby is off the rod's list")
Chain.set(save, { species = "KRABBY", count = 4, map = "ROUTE_40" })
eq(Chain.onBattleEnded(save, "MAGIKARP", "run", "ROUTE_40", nil), nil, "running from a mon of the grass ends it")
Chain.set(save, { species = "KRABBY", count = 4, map = "ROUTE_40" })
eq(Chain.onBattleEnded(save, "KRABBY", "run", "ROUTE_40", { species = "KRABBY", chainOnList = true }), nil,
  "running from the chained species ends it")
Chain.set(save, { species = "KRABBY", count = 4, map = "ROUTE_40" })
eq(Chain.onBattleEnded(save, "MAGIKARP", "lose", "ROUTE_40", fished), nil, "a loss still ends it")
Chain.set(save, { species = "KRABBY", count = 4, map = "ROUTE_40" })
eq(Chain.onBattleEnded(save, "MAGIKARP", "win", "ROUTE_40", fished), 1, "knocking it out starts a new chain")
eq(Chain.get(save).species, "MAGIKARP", "of the hooked species")
Chain.set(save, { species = "KRABBY", count = 4, map = "ROUTE_40" })
eq(Chain.onBattleEnded(save, "KRABBY", "caught", "ROUTE_40", { species = "KRABBY", chainOnList = true }), 5,
  "a hooked Krabby caught adds one")

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
