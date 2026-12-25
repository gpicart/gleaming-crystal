-- Polished's abilities out of battle (cart/runtime/battle/FieldAbilities.lua,
-- phase 4, PR 5b).  The expected numbers are worked out here from Polished
-- 3.3.0's wildmons.asm, abilities.asm, breeding.asm and poisonstep.asm, not
-- by calling the module's own helpers for the answer.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local F = require("cart.runtime.battle.FieldAbilities")
local Identity = require("cart.runtime.battle.Identity")
local Encounter = require("src.battle.gen2.Encounter")
local Breeding = require("src.core.gen2.Breeding")
local StepEvents = require("src.world.gen2.StepEvents")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- One species per ability, in slot 1.
local ABILITIES = {
  "ARENA_TRAP", "ILLUMINATE", "NO_GUARD", "INFILTRATOR", "QUICK_FEET", "STENCH", "WHITE_SMOKE",
  "INTIMIDATE", "KEEN_EYE", "HUSTLE", "PRESSURE", "VITAL_SPIRIT", "FLASH_FIRE", "HARVEST",
  "MAGNET_PULL", "LIGHTNING_ROD", "STATIC", "SUCTION_CUPS", "STICKY_HOLD", "NATURAL_CURE",
  "PICKUP", "HONEY_GATHER", "FLAME_BODY", "MAGMA_ARMOR", "IMMUNITY", "PASTEL_VEIL",
  "POISON_HEAL", "MAGIC_GUARD", "RUN_AWAY",
}
for _, a in ipairs(ABILITIES) do Identity.state.species[a] = { abilities = { a, a, a } } end
local function mon(ability, level, extra)
  local m = { species = ability, level = level or 20, hp = 30, dvs = { abilitySlot = 1 } }
  for k, v in pairs(extra or {}) do m[k] = v end
  return m
end
local function seq(values)
  local i = 0
  return function()
    i = i + 1
    return values[i] or 0
  end
end

-- ---------------------------------------------------------------------------
-- The rate (`.double_encounter_rate`, `.halve_encounter_rate`).
eq(F.rate(25, "ARENA_TRAP"), 50, "Arena Trap doubles")
eq(F.rate(200, "ILLUMINATE"), 255, "Illuminate's double stops at $ff")
eq(F.rate(25, "NO_GUARD"), 50, "No Guard doubles")
eq(F.rate(25, "STENCH"), 12, "Stench halves, rounded down")
eq(F.rate(1, "WHITE_SMOKE"), 1, "a halved 1 stays 1")
eq(F.rate(0, "QUICK_FEET"), 0, "a halved 0 stays 0")
eq(F.rate(25, "INFILTRATOR"), 12, "Infiltrator halves")
for _, a in ipairs({ "HUSTLE", "PRESSURE", "VITAL_SPIRIT", "INTIMIDATE", "RUN_AWAY" }) do
  eq(F.rate(25, a), 25, a .. " leaves the rate alone")
end

-- Encounter.triggers, patched, on a step.  A fake World carries the save.
local World = { tryWildEncounter = function(self) return Encounter.triggers(self.rate, nil) end,
  rollFishing = function(self) return Encounter.triggers(self.rate, nil) end,
  poisonFaintScript = function() return "engine" end }
local B, SE = { doEggStep = Breeding.doEggStep }, { poisonStep = StepEvents.poisonStep }
F.patch(World, Encounter, B, SE)
local rolls = {}
F.random = function(_n)
  local v = table.remove(rolls, 1)
  return v or 0
end
local function step(lead, rate, byte, party)
  rolls = { byte }
  local w = setmetatable({ rate = rate, game = { save = { party = party or { lead } } } }, { __index = World })
  return World.tryWildEncounter(w)
end
-- love.math is not there, so the engine's own roll is math.random: pin it
-- to a byte of 0.
local mrandom = math.random
math.random = function() return 1 end
check(step(mon("STENCH"), 0, 0) == false, "Stench's halved 0 never passes")
check(step(mon("RUN_AWAY"), 0, 0) == false, "no ability: a rate of 0 never passes")
math.random = mrandom
do
  -- Intimidate: the step goes through on the full rate and keeps the byte.
  local step0 = { ability = "INTIMIDATE", battler = 30 }
  F.state.step = step0
  rolls = { 30 }
  local passedRate = Encounter.triggers(40, nil)
  check(passedRate and step0.byte == 30 and step0.rate == 40, "Intimidate passes on the full rate and keeps the byte")
  -- A wild mon at 20 (20 + 5 < 30): the byte must be under 40/2 = 20.
  check(F.levelRefuses(step0, 20) == true, "byte 30 against a halved 20: refused")
  check(F.levelRefuses(step0, 25) == true, "a mon at 25 is 5 below: refused too")
  check(F.levelRefuses(step0, 26) == false, "a mon at 26 is not 5+ below: kept")
  step0.byte = 19
  check(F.levelRefuses(step0, 20) == false, "byte 19 is under the halved 20: kept")
  F.state.step = nil
end
local saved = Encounter.triggers

-- Fishing: Suction Cups and Sticky Hold try twice.
do
  local calls = 0
  local fake = function(_rate, _random) calls = calls + 1 return calls == 2 end
  local real = saved
  -- Rebuild the patch over a counting triggers.
  local W2 = { tryWildEncounter = function() end, rollFishing = function(self) return Encounter.triggers(10, nil) end,
    poisonFaintScript = function() end }
  local E2 = { triggers = fake, grassSlot = Encounter.grassSlot }
  F.patch(W2, E2, { doEggStep = function() end }, { poisonStep = function() end })
  Encounter.triggers = E2.triggers
  local sc = setmetatable({ game = { save = { party = { mon("SUCTION_CUPS") } } } }, { __index = W2 })
  check(W2.rollFishing(sc) == true and calls == 2, "Suction Cups: the second try bites")
  calls = 0
  local plain = setmetatable({ game = { save = { party = { mon("RUN_AWAY") } } } }, { __index = W2 })
  check(W2.rollFishing(plain) == false and calls == 1, "no ability: one try")
  calls = 0
  local egg = setmetatable({ game = { save = { party = { mon("STICKY_HOLD", 5, { isEgg = true }) } } } },
    { __index = W2 })
  check(W2.rollFishing(egg) == false and calls == 1, "an egg in front: no lead ability")
  Encounter.triggers = real
end

-- ---------------------------------------------------------------------------
-- Type forcing (`.force_wildtype`).
local data = { pokemon = {
  PIDGEY = { types = { "NORMAL", "FLYING" } },
  MAREEP = { types = { "ELECTRIC", "ELECTRIC" } },
  MAGNEMITE = { types = { "ELECTRIC", "STEEL" } },
  RATTATA = { types = { "NORMAL", "NORMAL" } },
} }
local tables = { grass = { M = { slots = { DAY = {
  { species = "PIDGEY", level = 3 }, { species = "RATTATA", level = 3 }, { species = "MAREEP", level = 4 },
} } } } }
local picks = { "PIDGEY", "RATTATA", "PIDGEY", "MAREEP" }
local function vanilla()
  local sp = table.remove(picks, 1)
  return sp and { species = sp, level = 3 }
end
local ctx = { kind = "wild", mapId = "M", terrain = "grass", daytime = "DAY", data = data }
F.state.mod = { game = { save = { party = { mon("STATIC") } } } }
rolls = { 0 }
local enc = F.roll(function(t, c) return vanilla(t, c) end, tables, ctx)
eq(enc and enc.species, "MAREEP", "Static, the coin says force: rolls on to the Electric slot")
picks = { "PIDGEY", "RATTATA" }
rolls = { 1 }
enc = F.roll(function(t, c) return vanilla(t, c) end, tables, ctx)
eq(enc and enc.species, "PIDGEY", "Static, the coin says no: the first roll")
picks = { "PIDGEY", "RATTATA" }
F.state.mod = { game = { save = { party = { mon("FLASH_FIRE") } } } }
rolls = { 0 }
enc = F.roll(function(t, c) return vanilla(t, c) end, tables, ctx)
eq(enc and enc.species, "RATTATA", "Flash Fire with no Fire slot: an ordinary roll (the second one)")
picks = { "PIDGEY", "MAREEP" }
F.state.mod = { game = { save = { party = { mon("LIGHTNING_ROD") } } } }
rolls = { 0 }
enc = F.roll(function(t, c) return vanilla(t, c) end, tables, { kind = "contest", mapId = "M", data = data })
eq(enc and enc.species, "PIDGEY", "the Bug Contest is not touched")
picks = { "PIDGEY", "MAREEP" }
rolls = { 0 }
enc = F.roll(function(t, c) return vanilla(t, c) end, tables,
  { kind = "sweet_scent", mapId = "M", terrain = "grass", daytime = "DAY", data = data })
eq(enc and enc.species, "MAREEP", "Sweet Scent forces too (sweet_honey.asm calls the routine)")
-- Intimidate in the roll hook.
F.state.mod = { game = { save = { party = { mon("INTIMIDATE", 30) } } } }
F.state.step = { ability = "INTIMIDATE", battler = 30, byte = 25, rate = 40 }
picks = { "PIDGEY" }
enc = F.roll(function(t, c) return vanilla(t, c) end, tables, ctx)
check(enc == nil, "Intimidate refuses a level 3 Pidgey on byte 25 of a halved 20")
F.state.step = nil

-- Hustle's family: half the time, an eighth more.
eq(F.raisedLevel(3), 4, "level 3: at least one more")
eq(F.raisedLevel(20), 23, "level 20: (5 + 1) / 2 = 3 more")
eq(F.raisedLevel(99), 100, "never past 100")
for _, a in ipairs({ "HUSTLE", "PRESSURE", "VITAL_SPIRIT" }) do
  F.state.mod = { game = { save = { party = { mon(a) } } } }
  picks = { "PIDGEY", "PIDGEY" }
  rolls = { 127 }
  eq(F.roll(function(t, c) return vanilla(t, c) end, tables, ctx).level, 4, a .. " raises the wild mon's level")
  rolls = { 128 }
  eq(F.roll(function(t, c) return vanilla(t, c) end, tables, ctx).level, 3, a .. ": the other half does not")
end
-- Long grass: the slot roll starts at 20.
do
  local real = F.random
  local asked
  F.random = function(n) asked = n return n - 1 end
  eq(F.longGrassRoll(100), 99, "long grass: up to 99")
  eq(asked, 80, "over 80 sides")
  F.random = function() return 0 end
  eq(F.longGrassRoll(100), 20, "and from 20")
  F.random = real
  local tile = F.LONG_GRASS
  local world = { player = { cellX = 1, cellY = 1 }, map = { cellCollision = function() return tile end } }
  check(F.inLongGrass(world), "the player's own tile says so")
  tile = 0x18
  check(not F.inLongGrass(world) and not F.inLongGrass(nil), "not on ordinary grass")
end

-- ---------------------------------------------------------------------------
-- Pickup (GetScaledItemReward) and Honey Gather.
local function r(values) return seq(values) end
eq(F.pickupItem(1, r({ 99 })), "POTION", "level 1, roll 99: the first item")
eq(F.pickupItem(1, r({ 5 })), "ULTRA_BALL", "level 1, roll 5: under all eight steps, index 8")
eq(F.pickupItem(1, r({ 65 })), "ANTIDOTE", "level 1, roll 65: under 70 only")
eq(F.pickupItem(100, r({ 99 })), "REVIVE", "level 100, roll 99: index 9")
eq(F.pickupItem(100, r({ 2 })), "MAX_ELIXIR", "level 100, roll 2: index 17, the last")
eq(F.pickupItem(11, r({ 0, 200 })), "NUGGET", "level 11, rare, no bump: rare index 1")
eq(F.pickupItem(11, r({ 1, 127 })), "KINGS_ROCK", "level 11, rare, bump (< 128): rare index 2")
eq(F.pickupItem(100, r({ 0, 0 })), "BOTTLE_CAP", "level 100, rare, bump: the last rare item")
check(F.honey(1, r({ 0 })) == false, "Honey Gather, level 1, r = 1: 10 / 1 = 10, no honey")
check(F.honey(2, r({ 0 })) == true, "Honey Gather, level 2, r = 1: 11, honey")
check(F.honey(100, r({ 9 })) == false, "Honey Gather, level 100, r = 10: 10, no honey")
check(F.honey(100, r({ 8 })) == true, "Honey Gather, level 100, r = 9: 12, honey")

-- The party pass, last to first.
local Bag = require("src.inventory.Bag")
local bagged = {}
local add = Bag.add
Bag.add = function(_save, id) bagged[#bagged + 1] = id return true end
local cure = mon("NATURAL_CURE", 20, { status = "par" })
local pick = mon("PICKUP", 5)
local holder = mon("PICKUP", 5, { item = "BERRY" })
local egg = mon("PICKUP", 5, { isEgg = true })
local save = { party = { pick, holder, egg, cure } }
-- Calls in order: cure (none), egg skipped, holder: 10 -> 0, 100 -> 99;
-- pick: 10 -> 0, 100 -> 99.
local lines = F.postBattle(save, { items = { POTION = { name = "POTION" } } }, r({ 0, 99, 0, 99 }))
check(cure.status == nil, "Natural Cure clears the status after the battle")
eq(pick.item, "POTION", "Pickup fills an empty hand")
eq(holder.item, "BERRY", "a mon already holding keeps its item")
eq(bagged[1], "POTION", "... and the find goes to the bag")
eq(egg.item, nil, "an egg picks nothing up")
eq(#lines, 2, "two lines")
eq(lines[1], "PICKUP picked\nup POTION.", "the holder's line comes first (last to first)")
local none = mon("PICKUP", 5)
lines = F.postBattle({ party = { none } }, nil, r({ 3 }))
check(none.item == nil and #lines == 0, "Pickup's 10%: a 3 finds nothing")
Bag.add = add

-- The battle.ended gate.
local queued
F.state.mod = { game = { save = { party = { mon("NATURAL_CURE", 20, { status = "brn" }) } },
  world = {}, data = {} } }
F.battleEnded({ battle = { battle = { data = {} } }, result = "run" })
check(F.state.mod.game.save.party[1].status == "brn", "running away skips the pass")
F.battleEnded({ battle = { battle = { data = {} } }, result = "lose" })
check(F.state.mod.game.save.party[1].status == "brn", "a loss skips the pass")
F.battleEnded({ battle = { battle = { data = {} }, contest = true }, result = "win" })
check(F.state.mod.game.save.party[1].status == "brn", "the contest skips the pass")
F.battleEnded({ battle = { battle = { data = {} } }, result = "win" })
check(F.state.mod.game.save.party[1].status == nil, "a win runs it")
queued = F.state.mod.game.world.queuedScript
check(queued == nil, "nothing to say: nothing queued")

-- The queue keeps a script already waiting, after the lines.
local wq = { queuedScript = { { op = "end" }, phoneContact = 3 } }
F.queueLines(wq, { "A picked\nup B." })
eq(wq.queuedScript[2].op, "rawtext", "the line goes first")
eq(wq.queuedScript[#wq.queuedScript].op, "end", "the old script follows")
eq(wq.queuedScript.phoneContact, 3, "with its fields")

-- ---------------------------------------------------------------------------
-- Eggs (DoEggStep).
local function eggs(party, inventory) return { party = party, inventory = inventory } end
local e1, e2 = { isEgg = true, eggSteps = 1 }, { isEgg = true, eggSteps = 5 }
check(F.doEggStep(eggs({ mon("RUN_AWAY"), e1, e2 })) == true, "an egg at 0 hatches the step")
check(e1.eggSteps == 0 and e2.eggSteps == 4, "every egg ticks, not just up to the first that hatches")
local e3 = { isEgg = true, eggSteps = 5 }
F.doEggStep(eggs({ mon("FLAME_BODY", 20, { hp = 0 }), e3 }))
eq(e3.eggSteps, 3, "Flame Body: two cycles, even on a fainted mon")
local e4 = { isEgg = true, eggSteps = 5 }
F.doEggStep(eggs({ mon("MAGMA_ARMOR"), e4 }, { OVAL_CHARM = 1 }))
eq(e4.eggSteps, 1, "Magma Armor and the Oval Charm: four cycles")
local e5 = { isEgg = true, eggSteps = 1 }
check(F.doEggStep(eggs({ mon("FLAME_BODY"), e5 })) == true and e5.eggSteps == 0, "a tick past 0 stops at 0 and hatches")
local e6 = { isEgg = true, eggSteps = 5 }
F.doEggStep(eggs({ { species = "FLAME_BODY", isEgg = true, eggSteps = 9, dvs = { abilitySlot = 1 } }, e6 }))
eq(e6.eggSteps, 4, "a Flame Body egg does not count")

-- ---------------------------------------------------------------------------
-- Poison on the field (DoPoisonStep).
local p1 = mon("RUN_AWAY", 20, { status = "psn", hp = 10 })
local p2 = mon("POISON_HEAL", 20, { status = "psn", hp = 10 })
local p3 = mon("MAGIC_GUARD", 20, { status = "psn", hp = 1 })
local ev = F.poisonStep({ p1, p2, p3 })
check(ev and ev.kind == "poisonHurt" and p1.hp == 9, "an ordinary mon loses 1 HP")
check(p2.hp == 10 and p2.status == "psn", "Poison Heal: no damage, still poisoned")
check(p3.hp == 1 and p3.status == "psn", "Magic Guard at 1 HP: nothing at all")
local p4 = mon("RUN_AWAY", 20, { status = "psn", hp = 1 })
local p5 = mon("IMMUNITY", 20, { status = "psn", hp = 20 })
local p6 = mon("RUN_AWAY", 20, { status = "psn", hp = 5 })
ev = F.poisonStep({ p4, p5, p6 })
check(ev and ev.kind == "poisonFaint" and ev.recovered, "a recovery is the %10 flag")
check(p4.hp == 1 and p4.status == nil, "at 1 HP the mon recovers instead of fainting")
check(p5.status == nil and p5.hp == 20, "Immunity cures it")
check(p6.hp == 4, "the others still take their 1 HP")
eq(#ev.fainted, 2, "two recoveries")
local p7 = mon("PASTEL_VEIL", 20, { status = "tox", hp = 9 })
F.poisonStep({ p7 })
check(p7.status == nil, "Pastel Veil cures it")
eq(SE.poisonStep, F.poisonStep, "StepEvents.poisonStep is patched")
eq(World.poisonFaintScript(setmetatable({}, { __index = World }), { fainted = {} }), "engine",
  "a faint the cart did not make goes to the engine's script")

print(string.format("polished_cart_field_abilities_test: %d/%d passed", checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
