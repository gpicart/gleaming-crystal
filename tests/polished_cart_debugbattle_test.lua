-- The debug menu's battles, PR 3 (docs/dev/debug-menu-plan.md, decision
-- 7; cart/debug/BattleTest.lua).
--
-- 1. The lists: every row of every class once, bosses apart (Scaling.isBoss),
--    in class order; the rows' names and team texts.
-- 2. The species for the wild battle, in Pokedex order.
-- 3. The battle leaves the world as it was: the money and Mom's, the event
--    flags, the counters and the phone's counts, the options it turns off,
--    and (Party after: As before) the party's own tables and the bag; a
--    caught Pokemon stays.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local BattleTest = require("cart.debug.BattleTest")

-- ------------------------------------------------------------ 1. the lists

local data = { classes = {
  WHITNEY = { index = 6, name = "Leader", trainers = {
    { name = "Whitney", id = "WHITNEY1", party = { { level = 19 }, { level = 21 } } },
    { name = "Whitney", id = "WHITNEY2", party = { { level = 75 } } },
  } },
  YOUNGSTER = { index = 32, name = "Youngster", trainers = {
    { name = "Joey", id = "JOEY1", party = { { level = 4 } } },
    { name = "Mikey", id = "MIKEY", party = { { level = 2 }, { level = 4 } } },
  } },
  RIVAL1 = { index = 28, name = "Rival", trainers = { { name = "{RIVAL}", id = "RIVAL1_1", party = { { level = 5 } } } } },
  SOLDIER = { index = 94, name = "Soldier", trainers = {} },
  TOWERTYCOON = { index = 115, name = "TowerTycoon", trainers = { { name = "Palmer", id = "TT1", party = {} } } },
  CAP = { index = 232, name = "Rival", boss = true, trainers = { { name = "Cap", id = "CAP_1", party = { { level = 8 } } } } },
} }

local groups = BattleTest.classes(data)
eq(BattleTest.count(groups), 7, "every row with a class of rows, once")
local order = {}
for _, c in ipairs(groups.bosses) do order[#order + 1] = c.id end
eq(table.concat(order, " "), "WHITNEY RIVAL1 CAP", "the bosses (Scaling.isBoss), in class order")
order = {}
for _, c in ipairs(groups.trainers) do order[#order + 1] = c.id end
eq(table.concat(order, " "), "YOUNGSTER TOWERTYCOON", "the others; a class with no rows is left out")
local whitney = groups.bosses[1]
eq(#whitney.rows, 2, "Whitney's two battles")
eq(whitney.rows[1].count, 2, "her first team's size")
eq(whitney.rows[1].top, 21, "her first team's top level")
eq(BattleTest.teamText(whitney.rows[1]), "Lv 21, 2 mons", "the team's text")
eq(BattleTest.teamText({ count = 1, top = 4 }), "Lv 4, 1 mon", "one mon")
eq(BattleTest.teamText(groups.trainers[2].rows[1]), "No team", "a team the cache builds elsewhere")
eq(BattleTest.trainerName("{RIVAL}", { rival = { name = "Kamon" } }), "Kamon", "the rival's own name")
eq(BattleTest.trainerName("{RIVAL}", {}), "Silver", "the rival before he is named")
eq(BattleTest.trainerName("Joey", {}), "Joey", "an ordinary name")
local custom = BattleTest.classes(data, function(class) return class.id == "YOUNGSTER" end)
eq(#custom.bosses, 1, "a boss test of one's own")

-- ------------------------------------------------------------ 2. the species

local species = BattleTest.species({
  PIKACHU = { name = "Pikachu", dex = 25 },
  BULBASAUR = { name = "Bulbasaur", dex = 1 },
  PIKACHU_SURF = { name = "Pikachu", dex = 25 },
  EGG = { name = "Egg" },
  MEW = { name = "Mew", dex = 151 },
})
local names = {}
for _, s in ipairs(species) do names[#names + 1] = s.name end
eq(table.concat(names, ","), "Bulbasaur,Pikachu,Pikachu Surf,Mew", "Pokedex order, forms named, no egg")

-- ------------------------------------------------------------ 3. the world as it was

local function fakeEvents(flags)
  local e = { flags = flags }
  function e:serialize()
    local out = {}
    for k, v in pairs(self.flags) do out[k] = v end
    return out
  end
  function e:restore(bytes)
    self.flags = {}
    for k, v in pairs(bytes) do self.flags[k] = v end
  end
  return e
end

local mon = { species = "MEWTWO", hp = 150, experience = 1000, moves = { { id = "PSYCHIC", pp = 10 } } }
local save = {
  player = { money = 5000 }, mom = { savedMoney = 300 },
  party = { mon },
  inventory = { POTION = 3 },
  gleamingCounters = { trainerWins = 4 },
  gleamingOptions = { nuzlocke = true },
}
local world = { events = fakeEvents({ [10] = 1 }) }
local snap = BattleTest.snapshot(save, world, true)
BattleTest.optionsOff(save)
eq(save.gleamingOptions.nuzlocke, false, "NUZLOCKE off for the battle")
eq(save.gleamingOptions.retryBosses, false, "RETRY BOSSES off for the battle")
-- What a battle does.
save.player.money = 7000
save.mom.savedMoney = 900
world.events.flags[10] = 3
world.events.flags[42] = 1
save.gleamingCounters.trainerWins = 5
save.gleamingPhoneBattles = { WHITNEY1 = 1 }
mon.hp, mon.experience, mon.moves[1].pp = 3, 2000, 2
save.inventory.POTION = 1
local caught = { species = "HERACROSS" }
save.party[2] = caught
BattleTest.restore(save, world, snap)
eq(save.player.money, 5000, "the money as before")
eq(save.mom.savedMoney, 300, "Mom's money as before")
check(world.events.flags[10] == 1 and world.events.flags[42] == nil, "the event flags as before")
eq(save.gleamingCounters.trainerWins, 4, "the counters as before")
eq(save.gleamingPhoneBattles, nil, "the phone's counts as before")
eq(save.gleamingOptions.nuzlocke, true, "NUZLOCKE back on")
eq(save.gleamingOptions.retryBosses, nil, "RETRY BOSSES as it was (unset)")
check(save.party[1] == mon, "the party's own table")
check(mon.hp == 150 and mon.experience == 1000 and mon.moves[1].pp == 10, "the party as before")
eq(save.inventory.POTION, 3, "the bag as before")
check(save.party[2] == caught, "a caught Pokemon stays")

-- Keeps changes: the party and the bag as the battle left them, the rest
-- as before.
snap = BattleTest.snapshot(save, world, false)
mon.hp = 7
save.inventory.POTION = 0
save.player.money = 1
BattleTest.restore(save, world, snap)
eq(mon.hp, 7, "Keeps changes: the party as the battle left it")
eq(save.inventory.POTION, 0, "Keeps changes: the bag too")
eq(save.player.money, 5000, "Keeps changes: the money still as before")

print(("polished cart debugbattle: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
