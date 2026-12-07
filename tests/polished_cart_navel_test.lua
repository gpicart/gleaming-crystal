-- Phase 14, PR 4: Polished's daily reset (its flags, no flag of Crystal's
-- number) and Leaf's credits (back home after the roll).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Daily = require("cart.runtime.Daily")
local LeafCredits = require("cart.runtime.LeafCredits")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- A slice of Polished's engine flag order (constants/engine_flags.asm).
local order = {
  "ENGINE_FLYPOINT_MAHOGANY", "ENGINE_LUCKY_NUMBER_SHOW",
  "ENGINE_KURT_MAKING_BALLS", "ENGINE_DAILY_BUG_CONTEST",
  "ENGINE_RED_IN_MOUNT_SILVER", "ENGINE_LEAF_IN_NAVEL_ROCK",
  "ENGINE_MT_MOON_SQUARE_CLEFAIRY", "ENGINE_BUENAS_PASSWORD_2", "ENGINE_GOLDENROD_DEPT_STORE_SALE_IS_ON",
  "ENGINE_HAVE_EXAMINED_GS_BALL",
  "ENGINE_JACK_READY_FOR_REMATCH", "ENGINE_BEVERLY_HAS_NUGGET", "ENGINE_JACK_MONDAY_MORNING",
  "ENGINE_DUNSPARCE_SWARM", "ENGINE_YANMA_SWARM",
  "ENGINE_FALKNER_JOURNAL",
}
local ids = Daily.ids(order)
local cleared = {}
for _, id in ipairs(ids) do cleared[order[id + 1]] = true end
for _, name in ipairs({ "ENGINE_LUCKY_NUMBER_SHOW", "ENGINE_KURT_MAKING_BALLS", "ENGINE_RED_IN_MOUNT_SILVER",
    "ENGINE_LEAF_IN_NAVEL_ROCK", "ENGINE_MT_MOON_SQUARE_CLEFAIRY", "ENGINE_GOLDENROD_DEPT_STORE_SALE_IS_ON",
    "ENGINE_JACK_MONDAY_MORNING", "ENGINE_YANMA_SWARM" }) do
  check(cleared[name], name .. " is daily")
end
-- The phone's offers wait for the player (gpicart, 2026-11-25).
for _, name in ipairs({ "ENGINE_FLYPOINT_MAHOGANY", "ENGINE_HAVE_EXAMINED_GS_BALL", "ENGINE_FALKNER_JOURNAL",
    "ENGINE_JACK_READY_FOR_REMATCH", "ENGINE_BEVERLY_HAS_NUGGET" }) do
  check(not cleared[name], name .. " is not")
end
eq(#ids, 11, "eleven daily flags in the slice")
eq(#Daily.offerIds(order), 2, "two phone offers in the slice")
check(not Daily.isOffer("ENGINE_DAY_CARE_MAN_HAS_EGG"), "the Day-Care's egg is no phone offer")

-- The resolver answers Polished's names only.
local strict = Daily.strict(order)
eq(strict("ENGINE_RED_IN_MOUNT_SILVER"), 4, "a name of Polished's")
eq(strict("ENGINE_TIME_CAPSULE", 83), Daily.NONE, "Crystal's name: no fallback to its number")

-- The engine's reset with the cart's: the fly point stays, the daily flags go.
local Apricorns = require("src.core.gen2.Apricorns")
local cache = { data = function(_, name) if name == "constants" then return { engineFlagOrder = order } end end }
local engine = Apricorns.dailyReset
check(Daily.apply(nil, cache, nil), "Daily applies")
-- gen1recomp v0.4.7's reset reads the bound engine flag order (it no longer
-- takes a resolver), and its Crystal-only half clears phone flags by name
-- that this slice does not carry: the slice is bound, and the save is not
-- Crystal's, so only the shared daily list runs.
require("src.core.gen2.EngineFlags").bind(order)
local save = { engineFlags = { [0] = true, [2] = true, [4] = true, [9] = true } }
Apricorns.dailyReset(save, function(_name, id) return id end)
check(save.engineFlags[0], "the fly point kept")
check(not save.engineFlags[2], "Kurt's balls cleared")
check(not save.engineFlags[4], "Red's day cleared")
check(save.engineFlags[9], "the GS Ball kept")
eq(save.engineFlags[Daily.NONE], nil, "nothing written at the no-flag id")
-- A Crystal-version save, where the engine's half clears the phone's flags
-- by name: the rematch and the kept item stay, the call time goes.  The
-- engine's names Polished has too go at the slice's end, so its by-name
-- clear finds each one.
local phoneNames
for i = 1, 20 do
  local name, value = debug.getupvalue(engine, i)
  if name == nil then break end
  if name == "CRYSTAL_PHONE_FLAGS" then phoneNames = value end
end
check(phoneNames ~= nil, "the engine's Crystal phone flags found")
local have = {}
for _, name in ipairs(order) do have[name] = true end
for _, name in ipairs(phoneNames or {}) do
  if not have[name] then order[#order + 1] = name; have[name] = true end
end
for _, name in ipairs(Apricorns.DAILY_ENGINE_FLAGS) do
  if not have[name] then order[#order + 1] = name; have[name] = true end
end
require("src.core.gen2.EngineFlags").bind(order)
save = { version = "crystal", engineFlags = { [10] = true, [11] = true, [12] = true, [13] = true } }
Apricorns.dailyReset(save, function(_, id) return id end)
check(save.engineFlags[10], "Jack's rematch kept")
check(save.engineFlags[11], "Beverly's Nugget kept")
check(not save.engineFlags[12], "Jack's call time cleared")
check(not save.engineFlags[13], "the swarm cleared")
save = { version = "crystal", engineFlags = {} }
Apricorns.dailyReset(save, function(_, id) return id end)
check(not save.engineFlags[10] and not save.engineFlags[11], "no offer made up")
Apricorns.dailyReset = engine

-- Leaf's credits: SPAWN_LEAF, then SPAWN_HOME.
local HallOfFame = require("src.core.gen2.HallOfFame")
local World = require("src.world.gen2.World")
local engineCredits = World.credits
local seen
World.credits = function()
  local s = {}
  HallOfFame.markRedCredits(s)
  seen = s.spawnAfterChampion
  return true
end
local engineSetMap = World.setMap
World.setMap = function() return true end
check(LeafCredits.apply(nil), "LeafCredits applies")
local w = { playerHidden = true }
World.setMap(w, "PLAYERS_HOUSE_2F", 3, 3)
eq(w.playerHidden, nil, "a map set up shows the player again (Leaf's ending hid them)")
World.credits({})
eq(seen, "SPAWN_LEAF", "the roll marks SPAWN_LEAF")
local after = {}
HallOfFame.markRedCredits(after)
eq(after.spawnAfterChampion, "SPAWN_RED", "the engine's mark put back after the roll")
eq(HallOfFame.consumePostGameSpawn({ spawnAfterChampion = "SPAWN_LEAF" }), "SPAWN_HOME", "SpawnAfterLeaf: home")
World.credits = engineCredits
World.setMap = engineSetMap

print(("polished_cart_navel_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
