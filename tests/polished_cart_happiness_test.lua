-- Polished's happiness (cart/runtime/Happiness.lua) over the engine's, and
-- the Ecruteak shrine's blessing and the move tutor (cart/runtime/Specials.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local H = dofile("cart/runtime/Happiness.lua")
H.install()
local Engine = require("src.core.gen2.Happiness")
local Evolution = require("src.core.gen2.Evolution")
local Effects = require("src.battle.gen2.Effects")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

eq(#H.ORDER, 23, "twenty-three events")
eq(#H.CHANGES, 23, "and a row for each")
eq(Engine.eventIndex("BLESSING"), 22, "HAPPINESS_BLESSING is $15")
eq(Engine.eventIndex("HAPPINESS_STEP"), 23, "HAPPINESS_STEP is $16")
eq(Engine.eventIndex("USEDITEM"), Engine.eventIndex("USEDVITAMIN"), "the engine's vitamin name")

local mon = { species = "PIDGEY", happiness = 70 }
eq(Engine.change(mon, "GAINLEVEL"), 73, "a level under 100: +3 (Crystal +5)")
mon.happiness = 120
eq(Engine.change(mon, "GAINLEVEL"), 122, "under 160: +2")
mon.happiness = 160
eq(Engine.change(mon, "GAINLEVEL"), 160, "at 160: +0 (Crystal's tier ends at 200)")
mon.happiness = 70
eq(Engine.change(mon, "YOUNGCUT3"), 102, "the third haircut: +32")
mon.happiness = 50
eq(Engine.change(mon, "BLESSING"), 55, "a blessing under 100: +5")
mon.happiness = 3
eq(Engine.change(mon, "POISONFAINT"), 0, "a loss clamps at 0")

local belled = { species = "PIDGEY", happiness = 160, item = "SOOTHE_BELL", caught = { ball = "LUXURY_BALL" } }
eq(Engine.change(belled, "GAINLEVEL"), 162, "a +0 row still gets the Soothe Bell and the Luxury Ball")
belled.happiness = 254
eq(Engine.change(belled, "BLESSING"), 255, "an overflow is 255, with no extra")
belled.happiness = 100
eq(Engine.change(belled, "FAINTED"), 99, "a loss gets no extra")
eq(Engine.change({ species = "TOGEPI", isEgg = true, happiness = 5 }, "GAINLEVEL"), nil, "an egg is skipped")

local save = { party = { { species = "PIDGEY", happiness = 70 }, { species = "RATTATA", happiness = 150 } } }
eq(Engine.stepCycle(save), false, "the first cycle pays nothing")
eq(Engine.stepCycle(save), true, "the second does")
eq(save.party[1].happiness, 72, "the step row under 100: +2")
eq(save.party[2].happiness, 151, "under 160: +1")

eq(Evolution.HAPPINESS_TO_EVOLVE, 160, "evolution at 160 (Crystal 220)")
eq(Effects.happinessPower(160), 102, "Return at 160 is 102")
eq(Effects.happinessPower(255), 102, "and no more")
eq(Effects.happinessPower(70), 44, "70 * 102 / 160")

-- The shrine and the tutor.
local Specials = dofile("cart/runtime/Specials.lua")
local blessed = { species = "PIDGEY", happiness = 70 }
local picks = { blessed }
require("src.script.gen2.Specials").shared.selectMon = function() return 1, table.remove(picks, 1) end
local vm = { scriptVar = 9, setStringBuffer = function(self, s) self.buffer = s end, specials = {} }
Specials.HANDLERS.ReiBlessing(vm)
eq(vm.scriptVar, 2, "Rei blesses: 2")
eq(blessed.happiness, 75, "and the mon is happier")
Specials.HANDLERS.ReiBlessing(vm)
eq(vm.scriptVar, 0, "no mon picked: 0")
picks = { { species = "TOGEPI", isEgg = true } }
Specials.HANDLERS.ReiBlessing(vm)
eq(vm.scriptVar, 1, "an egg: 1")

Specials.state.moveOrder = { "ACROBATICS", "KARATE_CHOP" }
vm.scriptVar = 0
Specials.HANDLERS.MoveTutor(vm)
eq(vm.scriptVar, 255, "the move reminder (0) is not here yet: cancel")

print(("polished_cart_happiness_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
