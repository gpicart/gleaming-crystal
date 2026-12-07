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
-- Every flag the reset clears by name is bound (as Polished's table has
-- them), but for Wilton's.
local Apricorns = require("src.core.gen2.Apricorns")
local order = { "ENGINE_RADIO_CARD", "ENGINE_FISH_SWARM", "ENGINE_GOLDENROD_DEPT_STORE_SALE_IS_ON",
  "ENGINE_DUNSPARCE_SWARM", "ENGINE_YANMA_SWARM", "ENGINE_BUENAS_PASSWORD", "ENGINE_BUENAS_PASSWORD_2" }
local raw = Patch.original(Apricorns, "dailyReset")
for i = 1, 64 do
  local n, v = debug.getupvalue(raw, i)
  if not n then break end
  if n == "CRYSTAL_PHONE_FLAGS" then
    for _, f in ipairs(v) do
      if f ~= "ENGINE_WILTON_THURSDAY_MORNING" then order[#order + 1] = f end
    end
  end
end
EngineFlags.bind(order)
eq(EngineFlags.has("ENGINE_WILTON_THURSDAY_MORNING"), false, "Polished's table has no Wilton")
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
