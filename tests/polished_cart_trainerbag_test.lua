-- A trainer's items follow the team's level (cart/runtime/battle/
-- TrainerBag.lua; AI and difficulty plan, PR 4): the potion tier by the
-- team's highest level, up and down, in every trainer battle; the Elite
-- Four, Lance, Red, Leaf and Blue keep their rows; an Oran Berry from level
-- 30; an Eviolite on a species that no longer evolves; on Hard a boss with
-- an empty bag gets one potion.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local TrainerBag = require("cart.runtime.battle.TrainerBag")

local checks = require("tests.polished_harness").new()
local eq = checks.eq

-- The bands.
eq(TrainerBag.floorFor(8), nil, "level 8: no floor")
eq(TrainerBag.floorFor(19), nil, "level 19: no floor")
eq(TrainerBag.floorFor(20), "SUPER_POTION", "level 20: Super Potion")
eq(TrainerBag.floorFor(39), "SUPER_POTION", "level 39: Super Potion")
eq(TrainerBag.floorFor(40), "HYPER_POTION", "level 40: Hyper Potion")
eq(TrainerBag.floorFor(54), "HYPER_POTION", "level 54: Hyper Potion")
eq(TrainerBag.floorFor(55), "MAX_POTION", "level 55: Max Potion")
eq(TrainerBag.floorFor(60), "FULL_RESTORE", "level 60: Full Restore")
eq(TrainerBag.floorFor(100), "FULL_RESTORE", "level 100: Full Restore")

-- Only up; only potions.
eq(TrainerBag.lift("POTION", "HYPER_POTION"), "HYPER_POTION", "Potion lifted")
eq(TrainerBag.lift("FULL_RESTORE", "SUPER_POTION"), "FULL_RESTORE", "never lowered")
eq(TrainerBag.lift("FULL_HEAL", "FULL_RESTORE"), "FULL_HEAL", "Full Heal stays")
eq(TrainerBag.lift("X_ATTACK", "FULL_RESTORE"), "X_ATTACK", "an X item stays")
eq(TrainerBag.lift("POTION", nil), "POTION", "no floor: kept")

eq(TrainerBag.tierFor(14), "POTION", "level 14: a Potion")
eq(TrainerBag.tierFor(49), "HYPER_POTION", "level 49: a Hyper Potion")
eq(TrainerBag.fit("HYPER_POTION", "POTION"), "POTION", "down too")
eq(TrainerBag.fit("FULL_HEAL", "POTION"), "FULL_HEAL", "Full Heal stays")

local DATA = { pokemon = { SCIZOR = { evolutions = {} }, SCYTHER = { evolutions = { { into = "SCIZOR" } } } } }
local function battle(party, items, o)
  o = o or {}
  return { enemyParty = party, data = DATA, trainer = { items = items, prebuilt = o.prebuilt, classId = o.class,
    memberId = o.member },
    wild = o.wild, inBattleTowerBattle = o.tower }
end

-- A Youngster raised from 4 to 48: Hyper Potions, and the Oran Berry of
-- the mon at 46 a Sitrus Berry.
do
  local party = { { level = 46, cartRaisedFrom = 3, item = "BERRY" }, { level = 48, cartRaisedFrom = 5 } }
  local b = battle(party, { "POTION", "FULL_HEAL" })
  eq(TrainerBag.apply(b), 2, "two items changed")
  eq(b.trainer.items[1], "HYPER_POTION", "Potion to Hyper Potion")
  eq(b.trainer.items[2], "FULL_HEAL", "Full Heal kept")
  eq(party[1].item, "GOLD_BERRY", "Oran Berry to Sitrus Berry")
  eq(TrainerBag.apply(b), 0, "the second battle.started changes nothing")
end

-- Not raised: the tier all the same (Silver's Super Potion at 49).
do
  local party = { { level = 49, item = "BERRY" } }
  local b = battle(party, { "SUPER_POTION" })
  eq(TrainerBag.apply(b), 2, "unraised: the bag and the berry")
  eq(b.trainer.items[1], "HYPER_POTION", "unraised at 49: a Hyper Potion")
  eq(party[1].item, "GOLD_BERRY", "unraised at 49: a Sitrus Berry")
end

-- Down: Proton's Hyper Potion at 14.
do
  local b = battle({ { level = 12 }, { level = 14 } }, { "HYPER_POTION" }, { class = "PROTON" })
  eq(TrainerBag.apply(b), 1, "Proton at 14: one change")
  eq(b.trainer.items[1], "POTION", "Proton at 14: a Potion")
end

-- Under 30 an Oran Berry stays; a Super Potion at 35 is the tier.
do
  local party = { { level = 28, cartRaisedFrom = 20, item = "BERRY" }, { level = 35, cartRaisedFrom = 27 } }
  local b = battle(party, { "SUPER_POTION" })
  eq(TrainerBag.apply(b), 0, "Super Potion at 35: already the tier; Oran at 28 kept")
end

-- The Elite Four and the champions keep their rows.
do
  local b = battle({ { level = 45 } }, { "MAX_POTION" }, { class = "WILL" })
  eq(TrainerBag.apply(b), 0, "Will at 45: his Max Potion")
  local c = battle({ { level = 45 } }, { "FULL_RESTORE" }, { class = "CHAMPION" })
  eq(TrainerBag.apply(c), 0, "Lance: his Full Restore")
end

-- An Eviolite on a species that no longer evolves: Leftovers from three
-- badges, else a Sitrus Berry; on one that evolves it stays.
do
  local party = { { level = 40, species = "SCIZOR", item = "EVIOLITE" },
    { level = 30, species = "SCYTHER", item = "EVIOLITE" } }
  local b = battle(party, { "HYPER_POTION" })
  eq(TrainerBag.apply(b, { badges = 5 }), 1, "one Eviolite changed")
  eq(party[1].item, "LEFTOVERS", "Scizor: Leftovers at 5 badges")
  eq(party[2].item, "EVIOLITE", "Scyther keeps its Eviolite")
  local early = { { level = 20, species = "SCIZOR", item = "EVIOLITE" } }
  TrainerBag.apply(battle(early, {}), { badges = 2 })
  eq(early[1].item, "GOLD_BERRY", "Scizor at 2 badges: a Sitrus Berry")
end

-- A Choice item or an Assault Vest with a status move.
do
  local data = { pokemon = {}, moves = { EARTHQUAKE = { power = 100 }, TOXIC = { power = 0 } } }
  local party = { { level = 62, item = "CHOICE_BAND", moves = { { id = "EARTHQUAKE" }, { id = "TOXIC" } } },
    { level = 62, item = "ASSAULT_VEST", moves = { { id = "TOXIC" } } },
    { level = 62, item = "CHOICE_BAND", moves = { { id = "EARTHQUAKE" } } } }
  local b = battle(party, {})
  b.data = data
  eq(TrainerBag.apply(b), 2, "two misfits")
  eq(party[1].item, "LIFE_ORB", "Choice Band with Toxic: a Life Orb")
  eq(party[2].item, "LEFTOVERS", "Assault Vest with Toxic: Leftovers")
  eq(party[3].item, "CHOICE_BAND", "Choice Band on attacks: kept")
end

-- A boss with an empty bag: one potion of the tier on Hard, nothing on
-- Normal or for an ordinary trainer.
do
  local b = battle({ { level = 22 } }, {}, { class = "LYRA1" })
  eq(TrainerBag.apply(b, { hard = true, boss = true }), 1, "Lyra on Hard: one potion")
  eq(b.trainer.items[1], "SUPER_POTION", "Lyra at 22: a Super Potion")
  eq(#b.trainer.items, 1, "one")
  eq(TrainerBag.apply(b, { hard = true, boss = true }), 0, "the second battle.started adds nothing")
  local n = battle({ { level = 22 } }, {}, { class = "LYRA1" })
  eq(TrainerBag.apply(n, { hard = false, boss = true }), 0, "Lyra on Normal: nothing")
  local y = battle({ { level = 22 } }, {}, { class = "YOUNGSTER" })
  eq(TrainerBag.apply(y, { hard = true, boss = false }), 0, "a Youngster on Hard: nothing")
end

-- The lab's day battles (gpicart's playtest, 2026-12-08): Lyra's in Elm's
-- lab (any of her three) and Silver's in Cherrygrove carry no bag on any
-- DIFFICULTY; Lyra's next battle gets her Hard potion as before.
do
  for _, id in ipairs({ "LYRA1_1", "LYRA1_2", "LYRA1_3" }) do
    local b = battle({ { level = 5, item = "BERRY" } }, {}, { class = "LYRA1", member = id })
    TrainerBag.apply(b, { hard = true, boss = true })
    eq(#b.trainer.items, 0, id .. " on Hard: no potion")
  end
  local cap = battle({ { level = 8 } }, {}, { class = "CAP", member = "CAP_1" })
  TrainerBag.apply(cap, { hard = true, boss = true })
  eq(#cap.trainer.items, 0, "Cap's first battle on Hard: no potion")
  local r = battle({ { level = 5 } }, { "POTION" }, { class = "RIVAL0", member = "RIVAL01" })
  eq(TrainerBag.apply(r, { hard = true, boss = false }), 1, "Silver in Cherrygrove: the bag emptied")
  eq(#r.trainer.items, 0, "no items")
  local nb = battle({ { level = 5 } }, nil, { class = "RIVAL0", member = "RIVAL02" })
  TrainerBag.apply(nb, { hard = false, boss = false })
  eq(type(nb.trainer.items) == "table" and #nb.trainer.items, 0, "an empty table, not nil")
  local l4 = battle({ { level = 18 } }, {}, { class = "LYRA1", member = "LYRA1_4" })
  TrainerBag.apply(l4, { hard = true, boss = true })
  eq(l4.trainer.items[1], "POTION", "Lyra on Route 34: her Hard potion")
  local rivals = TrainerBag.empty({ classId = "RIVAL0" }) and not TrainerBag.empty({ classId = "RIVAL1" })
  eq(rivals and not TrainerBag.empty(nil), true, "TrainerBag.empty")
end

-- Wild, prebuilt and Battle Tower battles: untouched.
do
  local party = { { level = 60, cartRaisedFrom = 5 } }
  eq(TrainerBag.apply(battle(party, { "POTION" }, { wild = true })), 0, "wild: nothing")
  eq(TrainerBag.apply(battle(party, { "POTION" }, { prebuilt = true })), 0, "prebuilt: nothing")
  eq(TrainerBag.apply(battle(party, { "POTION" }, { tower = true })), 0, "Battle Tower: nothing")
  local b = battle(party, { "POTION", "POTION" })
  eq(TrainerBag.apply(b), 2, "level 60: both")
  eq(b.trainer.items[2], "FULL_RESTORE", "level 60: Full Restore")
end

-- The badges, Johto's and Kanto's.
eq(TrainerBag.badges({ player = { badges = { a = true, b = true }, kantoBadges = { c = true, d = false } } }), 3,
  "three badges")

-- The payload's core: the screen carries it as `.battle`.
do
  local core = { trainer = {} }
  eq(TrainerBag.coreOf({ battle = { battle = core } }), core, "the screen's core")
  eq(TrainerBag.coreOf({ battle = core }), core, "a bare core")
  eq(TrainerBag.coreOf({}), nil, "no battle")
end

print(("polished cart trainerbag: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
