-- Phase 35: Crystal's engine flag names on Polished's table
-- (cart/runtime/EngineFlagAliases.lua, battle/AfterBattleGate.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local EngineFlags = require("src.core.gen2.EngineFlags")
EngineFlags.bind({ "ENGINE_RADIO_CARD", "ENGINE_FISH_SWARM", "ENGINE_UNLOCKED_UNOWNS_A_TO_J",
  "ENGINE_UNLOCKED_UNOWNS_K_TO_Q", "ENGINE_UNLOCKED_UNOWNS_R_TO_W", "ENGINE_UNLOCKED_UNOWNS_X_TO_QUESTION" })
local A = require("cart.runtime.EngineFlagAliases")
eq(A.apply(nil), true, "applied")
eq(A.apply(nil), false, "once")
eq(EngineFlags.id("ENGINE_QWILFISH_SWARM"), 1, "the fishing swarm is Polished's ENGINE_FISH_SWARM")
eq(EngineFlags.has("ENGINE_QWILFISH_SWARM"), true, "and has() says so")
eq(EngineFlags.id("ENGINE_UNLOCKED_UNOWNS_X_TO_Z"), 5, "the last Unown set")
eq(EngineFlags.id("ENGINE_RADIO_CARD"), 0, "a shared name is untouched")
eq(EngineFlags.id("ENGINE_WILTON_THURSDAY_MORNING") > 1000, true, "an absent flag gets an id of its own")
eq(EngineFlags.has("ENGINE_WILTON_THURSDAY_MORNING"), false, "but has() says no")
eq(pcall(EngineFlags.id, "ENGINE_NOT_A_FLAG"), false, "an unknown name still stops")

-- Playtest 2026-11-27: a load that stopped partway (Patch.rollback puts
-- `id` back) and then loaded again kept a mark on the module and skipped
-- the wrapper, so the first daily reset stopped on Wilton's flag.
local Patch = require("cart.runtime.Patch")
EngineFlags.__cartAliases = true  -- the old mark, as an older load left it
Patch.rollback()
eq(pcall(EngineFlags.id, "ENGINE_WILTON_THURSDAY_MORNING"), false, "rolled back: the engine's own id again")
eq(A.on(EngineFlags), false, "and the wrapper is off")
eq(A.apply(nil), true, "the next load puts the wrapper back")
eq(pcall(EngineFlags.id, "ENGINE_WILTON_THURSDAY_MORNING"), true, "Wilton's flag has an id again")
eq(EngineFlags.id("ENGINE_QWILFISH_SWARM"), 1, "and the swarm its alias")
eq(A.on(EngineFlags), true, "on")
eq(A.apply(nil), false, "still once")
-- The reset clears its flags by name: each must be in Polished's own table
-- (the manifest's), under its name or an alias, or be listed as absent.
local Apricorns = require("src.core.gen2.Apricorns")
local order = {}
for line in io.lines("tools/rom_manifest_polishedcrystal_3_3_0.json") do
  order[#order + 1] = line:match('^%s*"(ENGINE_[%w_]+)",?$')
end
eq(#order > 150, true, "the manifest lists Polished's engine flags")
EngineFlags.bind(order)
eq(EngineFlags.has("ENGINE_WILTON_THURSDAY_MORNING"), false, "Polished's table has no Wilton")
eq(EngineFlags.has("ENGINE_TIFFANY_HAS_PINK_BOW"), true, "Tiffany's item goes by its 3.3.0 name")
local save = { version = "crystal", engineFlags = {}, events = {} }
eq(pcall(Apricorns.dailyReset, save), true, "the engine's daily reset runs through Wilton's flag")

-- The after-battle rolls without the Goldenrod gate.
require("cart.runtime.battle.AfterBattleGate").apply(nil)
local BerryJuice = require("src.battle.gen2.BerryJuice")
local party = { { species = "SHUCKLE", item = "BERRY" } }
eq(BerryJuice.convertAfterBattle({ engineFlags = {} }, party, { random = function() return 0 end }), 1,
  "Shuckle's Berry turns without having reached Goldenrod")
eq(party[1].item, "BERRY_JUICE", "into Berry Juice")

print(("polished_cart_engine_flags_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
