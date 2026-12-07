-- Phase 14, PR 6: the Battle Tower's challenge (battle_tower.asm,
-- load_trainer.asm): the rules, the tiers, the opponents, the EVs, the lines
-- and the result of a win.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local BattleTower = require("cart.runtime.BattleTower")
local T = require("cart.runtime.TowerChallenge")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

BattleTower.env = { owned = function() return true end }

-- A random source over a fixed list, then 0.
local function seq(list)
  local i = 0
  return function(n)
    i = i + 1
    local v = list[i] or 0
    return v % n
  end
end
-- A small LCG, the same draws on every run.
local function lcg(seed)
  local x = seed or 1
  return function(n)
    x = (x * 1103515245 + 12345) % 2147483648
    return math.floor(x / 65536) % n
  end
end
local function counter()
  local i = -1
  return function(n) i = i + 1; return i % n end
end

-- The ban and the clauses.
local banned = { { species = "MEWTWO" }, { species = "LUGIA" } }
check(T.banned({ species = "MEWTWO" }, banned), "Mewtwo banned")
check(T.banned({ species = "PIKACHU", isEgg = true }, banned), "an egg banned")
check(not T.banned({ species = "PIKACHU" }, banned), "Pikachu allowed")
eq(T.legality({ { species = "A", item = 1 }, { species = "B", item = 2 }, { species = "C", item = 0 } }), 0, "legal")
eq(T.legality({ { species = "A" }, { species = "A" } }), 1, "the Species Clause")
eq(T.legality({ { species = "A", item = 5 }, { species = "B", item = 5 } }), 2, "the Item Clause")
eq(T.legality({ { species = "A", item = 5 }, { species = "B", item = 5 } }, true), 0, "no Item Clause for rentals")
eq(T.legality({ { species = "A", item = 0 }, { species = "B", item = 0 } }), 0, "no item is no item")

-- The tiers of a byte, low bits first; the shuffle.
eq(table.concat(T.tiersOf(0x39), ","), "1,2,3", "$39: tiers 1, 2, 3")
eq(table.concat(T.shuffle({ 1, 2, 3 }, function() return 0 end), ","), "2,3,1", "Shuffle16 with all zeros")

-- The tier table: the row of the points, one byte of two.
local data = {
  tierTable = { [1] = { 0x00, 0x15 }, [5] = { 0x39, 0x39 }, [8] = { 0x3f, 0x3f } },
  tiers = {},
  trainers = {},
  texts = {
    BTMaleTrainerTexts = { greeting = { "M1", "M2" }, lost = { "ML1", "ML2" }, won = { "MW1", "MW2" } },
    BTFemaleTrainerTexts = { greeting = { "F1" }, lost = { "FL1" }, won = { "FW1" } },
    BTTycoonTexts = { greeting = { "TY" }, lost = { "TYL" }, won = { "TYW" } },
    BFHeadTexts = { greeting = { "HD" }, lost = { "HDL" }, won = { "HDW" } },
  },
  classFemale = { LASS = true },
}
for t = 1, 4 do
  data.tiers[t] = {}
  for i = 1, 20 do data.tiers[t][i] = { species = ("T%dS%d"):format(t, i), item = "I" .. i } end
end
local save = {}
local picks = T.tierPicks(save, data, seq({ 1, 0, 0 }))
local tiers = {}
for i, p in ipairs(picks) do tiers[i] = p.tier end
table.sort(tiers)
eq(table.concat(tiers, ","), "1,1,1", "a streak of 0, the first trainer: 1 point, the second byte $15")
BattleTower.streaks(save).towerCur = 70
picks = T.tierPicks(save, data, seq({}))
eq(#picks .. ":" .. picks[1].tier .. picks[2].tier .. picks[3].tier, "3:333", "points past 8 read row 8")
eq(T.tier(data, 7)[1].species, "T4S1", "a tier past the end: the last")

-- The opponents: legal, no repeat of the last three parties, three kept.
save = {}
BattleTower.sram(save).otParties = {}
local all = {}
local rnd = lcg(7)
for _ = 1, 5 do
  local p = T.generateOpponent(save, data, rnd)
  all[#all + 1] = p
end
eq(#BattleTower.sram(save).otParties, 3, "the last three parties kept")
local clash = false
for i = 2, #all do
  for j = math.max(1, i - 3), i - 1 do
    if T.repeats(all[i], all[j]) then clash = true end
  end
end
check(not clash, "no set of the last three parties again")
check(T.repeats({ { tier = 1, index = 2 } }, { { tier = 1, index = 2 } }), "a repeat seen")
check(not T.repeats({ { tier = 1, index = 2 } }, { { tier = 2, index = 2 } }), "another tier is no repeat")

-- BeginChallenge: seven distinct trainers; the Tycoon on a streak of 14.
save = {}
local trainers = T.beginChallenge(save, { 1, 3, 4 }, counter())
eq(#trainers, 7, "seven trainers")
local distinct = {}
for _, t in ipairs(trainers) do distinct[t] = true end
local n = 0
for _ in pairs(distinct) do n = n + 1 end
eq(n, 7, "all distinct")
check(trainers[7] < BattleTower.NUM_TRAINERS, "a streak of 0: no Tycoon")
eq(table.concat(BattleTower.sram(save).selections, ","), "1,3,4", "the selections kept")
BattleTower.streaks(save).towerCur = 14
trainers = T.beginChallenge(save, { 1, 2, 3 }, seq({ 5, 5, 5, 6, 7, 8, 9, 10 }))
eq(trainers[7], BattleTower.TOWERTYCOON, "a streak of 14: the Tycoon seventh")
eq(table.concat(trainers, ",", 1, 6), "5,6,7,8,9,10", "a drawn duplicate drawn again")
BattleTower.streaks(save).towerCur = 35
trainers = T.beginChallenge(save, {}, counter())
eq(trainers[7], BattleTower.TOWERTYCOON, "35 too (35 % 21 == 14)")
local rent = {}
BattleTower.setupRentalMode(rent)
BattleTower.streaks(rent).factoryCur = 14
trainers = T.beginChallenge(rent, { 1, 2, 3 }, counter())
eq(trainers[7], BattleTower.FACTORYHEAD, "rental mode: the Head")
eq(#BattleTower.sram(rent).selections, 0, "rental mode keeps no selections")

-- The EVs.
save = {}
eq(T.evs(save, 0), 0, "a streak of 0, the first: 0")
eq(T.evs(save, 3), 48, "the fourth: 48")
BattleTower.streaks(save).towerCur = 14
eq(T.evs(save, 1), 240, "15: 240")
eq(T.evs(save, 2), 252, "16 or more: 252")
eq(T.evs(rent, 0), 252, "the Factory: 252")

-- The lines.
eq(T.lineLabel(data, "YOUNGSTER", 1, 1), "M2", "a male greeting")
eq(select(2, T.lineLabel(data, "YOUNGSTER", 1, 0)), 2, "two male greetings")
eq(T.lineLabel(data, "LASS", 2, 0), "FL1", "a female's line when the player lost")
eq(T.lineLabel(data, "TOWERTYCOON", 3, 0), "TYW", "the Tycoon's line when the player won")
eq(T.lineLabel(data, "FACTORYHEAD", 1, 0), "HD", "the Head's greeting")

-- After a win: the points, the count, the next number and kind.
save = {}
BattleTower.streaks(save).towerCur = 14
T.beginChallenge(save, { 1, 2, 3 }, counter())
local result, pts, nextNumber = T.afterWin(save)
eq(result, T.NEXT, "the first beaten: NEXT")
eq(pts, 3, "3 points from a streak of 14")
eq(nextNumber, 16, "the next is No. 16")
for _ = 2, 6 do result, pts, nextNumber = T.afterWin(save) end
eq(result, T.FACILITYBRAIN, "six beaten, the Tycoon next")
eq(nextNumber, 21, "the Tycoon is No. 21")
result, pts = T.afterWin(save)
eq(result, T.WON, "seven beaten: WON")
eq(pts, 7, "7 points for the Tycoon")

-- HealParty.
local party = { { hp = 1, maxHp = 90, status = "PSN", moves = { { pp = 0, maxPp = 15 } } } }
T.heal(party)
eq(party[1].hp .. "/" .. tostring(party[1].status) .. "/" .. party[1].moves[1].pp, "90/nil/15", "healed")

-- The Factory (PR 7): the rentals, the lineup, what is told, the swaps.
rent = {}
BattleTower.setupRentalMode(rent)
data.tierTable[2] = { 0x39, 0x24 }
local rentals = T.newRentalTeam(rent, data, lcg(3))
eq(#rentals, 6, "six rentals")
local rTiers = {}
for i, p in ipairs(rentals) do rTiers[i] = p.tier end
table.sort(rTiers)
eq(table.concat(rTiers, ","), "0,1,1,2,2,3", "the sixth trainer's 2 points: both bytes of row 2, $39 and $24")
local species = {}
local dup = false
for _, p in ipairs(rentals) do
  local sp = T.tier(data, p.tier)[p.index + 1].species
  if species[sp] then dup = true end
  species[sp] = true
end
check(not dup, "no two rentals of one species")
BattleTower.streaks(rent).swapCount = 12
BattleTower.streaks(rent).factoryCur = 0
data.tierTable[4] = { 0x3f, 0x3f }
rentals = T.newRentalTeam(rent, data, lcg(3))
eq(rentals[1].tier, 3, "twelve swaps: two rows up (the sixth trainer's 2 points, row 4)")
BattleTower.streaks(rent).swapCount = 0
T.beginChallenge(rent, nil, counter())
eq(#T.rentalLineup(rent, data, lcg(5)), 6, "before the first battle: six new rentals")
local sram = BattleTower.sram(rent)
sram.monParty = { { tier = 0, index = 1 }, { tier = 0, index = 2 }, { tier = 0, index = 3 } }
sram.otParties = { { { tier = 1, index = 1 }, { tier = 1, index = 2 }, { tier = 1, index = 3 } },
  { { tier = 2, index = 4 }, { tier = 2, index = 5 }, { tier = 2, index = 6 } } }
sram.curTrainerAndSwap = 1
local lineup = T.rentalLineup(rent, data)
eq(lineup[1].index .. lineup[3].index .. lineup[4].tier .. lineup[6].index, "1326",
  "after: the three and the last foe's")
local foe = T.generateOpponent(rent, data, lcg(9), lineup)
check(not T.repeats(foe, lineup), "the opponent repeats none of the lineup")

eq(T.revealKind(0), "three", "streak 0: three names")
eq(T.revealKind(7), "two", "7: two names")
eq(T.revealKind(14), "exact", "14: the first mon and its move")
eq(T.revealKind(21), "some", "21: a mon with that move")
eq(T.revealKind(28), "type", "28: the type")
eq(T.revealKind(300), "type", "past 255: the type")
eq(T.favoredType({ { "FIRE", "FIRE" }, { "WATER", "FIRE" }, { "GRASS", "GRASS" } }), "FIRE", "the first type twice")
eq(T.favoredType({ { "FIRE", "FIRE" }, { "WATER", "WATER" }, { "GRASS", "GRASS" } }), nil, "once: no preference")
eq(T.favoredType({ { "FIRE", "FIRE" }, { "WATER", "WATER" }, { "WATER", "GRASS" } }), nil,
  "the ROM counts only the first mon's first type")
check(T.swapError(1, 2) ~= nil, "a swap within the player's team refused")
check(T.swapError(4, 6) ~= nil, "within the foe's refused")
eq(T.swapError(2, 5), nil, "between the teams")

-- Phase 15, PR 6: Palmer's and Thorton's fixed teams.
do
  local function fill(n2) local t = {} for i = 1, n2 do t[i] = { species = "FILLER" .. i,
    item = "NONE" } end return t end
  local bd = { tiers = { fill(10), fill(10), fill(140), fill(100) }, trainers = {
    [1] = { class = "TOWERTYCOON", name = "Palmer" }, [2] = { class = "FACTORYHEAD", name = "Thorton" } } }
  for _, teams in pairs(T.BRAIN_TEAMS) do
    for _, team in pairs(teams) do
      for _, m in ipairs(team) do bd.tiers[m[1] + 1][m[2] + 1] = { species = m[3], item = m[4] } end
    end
  end
  local silver = T.brainTeam(bd, "TOWERTYCOON", 14)
  eq(silver and #silver, 3, "Palmer's silver: three")
  eq(silver and (silver[1].tier .. ":" .. silver[1].index .. "," .. silver[2].tier .. ":" .. silver[2].index),
    "3:9,2:108",
    "Gyarados A 9, Rhyperior B 108")
  local gold = T.brainTeam(bd, "TOWERTYCOON", 35)
  eq(gold and bd.tiers[gold[1].tier + 1][gold[1].index + 1].species, "ALAKAZAM", "Palmer's gold from 35")
  eq(gold and bd.tiers[gold[2].tier + 1][gold[2].index + 1].species, "SNORLAX", "and Snorlax")
  local thorton = T.brainTeam(bd, "FACTORYHEAD", 14)
  eq(thorton and bd.tiers[thorton[3].tier + 1][thorton[3].index + 1].species, "SKARMORY",
    "Thorton's silver: Skarmory B 102")
  eq(T.brainTeam(bd, "COOLTRAINERM", 14), nil, "not a brain: nil")
  -- A number off: the one set of the tier with the species and item.
  local moved = bd.tiers[4][10]
  bd.tiers[4][10] = { species = "FILLER", item = "NONE" }
  bd.tiers[4][50] = moved
  silver = T.brainTeam(bd, "TOWERTYCOON", 14)
  eq(silver and silver[1].index, 49, "Gyarados found at another number")
  bd.tiers[4][51] = { species = "GYARADOS", item = "CHOICE_BAND" }
  eq(T.brainTeam(bd, "TOWERTYCOON", 14), nil, "two such sets: random sets")
  bd.tiers[4][50], bd.tiers[4][51] = { species = "FILLER" }, { species = "FILLER" }
  eq(T.brainTeam(bd, "TOWERTYCOON", 14), nil, "none: random sets")
  bd.tiers[4][10] = moved
  -- generateOpponent: the Tycoon seventh brings his team.
  local bs = {}
  BattleTower.streaks(bs).towerCur = 14
  local bsram = BattleTower.sram(bs)
  bsram.trainers = { 0, 0, 0, 0, 0, 0, 0 }
  bsram.curTrainerAndSwap = 6
  bd.tierTable = { [1] = { 0, 0 }, [8] = { 0x3f, 0x3f } }
  local picks2 = T.generateOpponent(bs, bd, lcg(3))
  eq(picks2[1].tier .. ":" .. picks2[1].index, "3:9", "a trainer row that is the Tycoon: the silver team")
  eq(bsram.otParties[#bsram.otParties], picks2, "kept as the last party")
  -- EXTRAS off (phase 16): the Tycoon draws random sets, as 3.2.3's.
  bs.gleamingOptions = { extras = false }
  bsram.otParties = {}
  picks2 = T.generateOpponent(bs, bd, lcg(3))
  check(picks2[1].tier .. ":" .. picks2[1].index ~= "3:9", "EXTRAS off: not the silver team")
end

-- With the cache: every brain member is where gpicart numbered it.
local cacheDir = os.getenv("POKEPORT_POLISHED_CACHE")
if cacheDir then
  local real = dofile(cacheDir .. "/data/generated/battle_tower.lua")
  for class, teams in pairs(T.BRAIN_TEAMS) do
    for name, team in pairs(teams) do
      for _, m in ipairs(team) do
        local set = T.tier(real, m[1])[m[2] + 1] or {}
        eq(set.species .. "@" .. tostring(set.item), m[3] .. "@" .. m[4], ("%s %s: tier %d #%d"):format(class, name,
          m[1], m[2]))
      end
      check(T.brainTeam(real, class, name == "silver" and 14 or 35) ~= nil, class .. " " .. name .. ": the team")
    end
  end
end

print(("polished_cart_tower_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
