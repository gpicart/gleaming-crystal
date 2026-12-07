-- Polished's Bug-Catching Contest (cart/runtime/BugContest.lua) on stand-in
-- data: ContestScore, the rivals' rows and names, and the tables put into
-- the engine's module.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local BugContest = dofile("cart/runtime/BugContest.lua")
local Engine = require("src.core.gen2.BugContest")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- ContestScore by hand: 4 * 45 + 30 + 31 + 32 + 33 + 34 = 340; DVs under
-- 8: hp 0, attack 7, speed 3 = 3 * 6 = 18; HP 40 / 8 = 5.
local mon = { species = "SCYTHER", maxHp = 45, hp = 40,
  stats = { hp = 45, attack = 30, defense = 31, speed = 32, specialAttack = 33, specialDefense = 34 },
  dvs = { hp = 0, attack = 7, defense = 8, speed = 3, specialAttack = 15, specialDefense = 12 } }
eq(BugContest.score(mon), 340 + 18 + 5, "the score")
mon.item = "SILVERPOWDER"
eq(BugContest.score(mon), 364, "a held item adds 1")
mon.shiny = true
eq(BugContest.score(mon), 514, "a shiny adds 150")
mon.maxHp, mon.stats.hp = 300, 300
eq(BugContest.score(mon), 514 - 180 + 4 * 44, "only the low byte of a stat counts (300 is 44)")
eq(BugContest.score(nil), 0, "no mon, no score")
local all15 = { species = "PINSIR", maxHp = 40, hp = 0, stats = {},
  dvs = { hp = 15, attack = 15, defense = 15, speed = 15, specialAttack = 15, specialDefense = 15 } }
eq(BugContest.score(all15), 160, "every DV 8 or more: no DV points (the code, not the comment)")

-- The rivals.
local trainers = {
  BUG_CATCHER = { name = "Bug Catcher", trainers = { [3] = { name = "Ed" } } },
  SCHOOLBOY = { name = "Schoolboy", trainers = { [4] = { name = "Johnny" } } },
}
local rows = BugContest.contestants({
  { class = "BUG_CATCHER", trainer = 3, mons = { { species = "YANMA", score = 286 } } },
  { class = "SCHOOLBOY", trainer = 4, mons = { { species = "WEEDLE", score = 270 } } },
}, trainers)
eq(rows[1].mons[1].species, "YANMA", "Ed's first mon")
eq(BugContest.name(rows, 2, "Chris"), "Bug Catcher Ed", "rival id 2 is slot 1")
eq(BugContest.name(rows, 3, "Chris"), "Schoolboy Johnny", "slot 2")
eq(BugContest.name(rows, 1, "Chris"), "Chris", "id 1 is the player")

-- The prize.
eq(BugContest.prize(1, "MORN"), "SHINY_STONE", "first in the morning: a Shiny Stone")
eq(BugContest.prize(1, "NITE"), "MOON_STONE", "first at night: a Moon Stone")
eq(BugContest.prize(2, "DAY"), "EVERSTONE", "second: an Everstone")
eq(BugContest.prize(3, "DAY"), "SITRUS_BERRY", "third: a Sitrus Berry")
eq(BugContest.prize(0, "DAY"), "SHED_SHELL", "the rest: a Shed Shell")

-- Into the engine.
local function list(n, v) local t = {} for i = 1, n do t[i] = v(i) end return t end
local cache = { data = function(_, name)
  if name == "encounters" then
    return { bugContest = { { chance = 100, species = "YANMA", min = 13, max = 14, form = 1 } },
      bugContestants = list(10, function(i) return { class = "BUG_CATCHER", trainer = 3,
        mons = { { species = "YANMA", score = 286 + i }, { species = "YANMA", score = 1 }, { species = "YANMA", score = 2 } } } end) }
  elseif name == "trainers" then return { classes = trainers }
  elseif name == "constants" then return { bugContestFlags = list(10, function(i) return 1773 + i end) }
  end
end }
local game = { data = {} }
BugContest.apply({ game = game }, cache, nil)
eq(Engine.contestMons(game.data)[1].species, "YANMA", "the wild rows are Polished's")
eq(Engine.chooseWild(game.data, function() return 0 end).species, "YANMA", "and the engine rolls them")
eq(Engine.CONTESTANTS[10].mons[1].score, 296, "the rivals are Polished's")
eq(Engine.contestantFlags(game.data.gen2EventTables)[1], 1774, "the flags are Polished's (v0.4.7: the event tables)")
eq(Engine.score(mon), 514 - 180 + 4 * 44, "the engine's score is Polished's")
eq(Engine.contestantName(nil, 2, "Chris"), "Bug Catcher Ed", "and its names")
local save = { party = { mon } }
Engine.start(save)
Engine.state(save).caught = mon
local place = Engine.runJudging(save, function() return 0 end)
eq(place, 1, "514 beats every rival")
eq(Engine.state(save).cartPrize, "SUN_STONE", "and the prize is kept for the script (by day without a world)")

print(("polished cart contest: %d/%d checks passed"):format(passed, total))
if passed ~= total then os.exit(1) end
