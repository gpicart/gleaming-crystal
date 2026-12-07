-- Phase 19, PR 7: the achievements (Records.lua) on synthetic saves,
-- without LOVE.  The card that shows them is tested in
-- polished_cart_trainer_card_test.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Records = require("cart.runtime.Records")
local Randomizer = require("cart.runtime.Randomizer")
Randomizer.state.options = require("cart.runtime.Options")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- The list.
eq(#Records.LIST, 17, "seventeen achievements")
-- Each name fits its column of the card (CardView.marks: six a column,
-- 52 px apart, the name 7 px after the mark; the last column ends at 160).
local SmallFont = require("cart.runtime.ui.SmallFont")
local keys, long = {}, {}
for i, e in ipairs(Records.LIST) do
  keys[e[1]] = true
  local col = math.floor((i - 1) / 6)
  local room = col < 2 and 52 - 7 - 2 or 160 - (6 + col * 52 + 7) - 2
  if SmallFont.width(e[2]) > room then long[#long + 1] = e[2] end
end
eq(table.concat(long, ", "), "", "every name fits its column")

-- Nothing met on an empty save.
local function met(m)
  local n = 0
  for _, e in ipairs(Records.LIST) do if m[e[1]] then n = n + 1 end end
  return n
end
local none = Records.compute({}, {})
eq(met(none), 0, "an empty save: none")
for k in pairs(none) do check(keys[k], "a key of the list: " .. k) end

-- Each predicate.
local function one(save, env, key)
  local m = Records.compute(save, env)
  check(m[key] == true, key .. " met")
  eq(met(m), 1, key .. " alone")
end
one({}, { hofEntered = true }, "champion")
local eight = {}
for i = 1, 8 do eight["B" .. i] = true end
one({ player = { badges = eight, kantoBadges = eight } }, {}, "badges")
local m20 = Records.compute({ player = { badges = eight, kantoBadges = eight } }, { orangeBadges = 4 })
check(m20.badges and m20.orange and m20.badges20, "twenty badges: 16 Badges, Orange and 20 Badges")
eq(met(m20), 3, "twenty badges: those three alone")
check(not Records.compute({ player = { badges = eight, kantoBadges = eight } }, { orangeBadges = 3 }).badges20,
  "nineteen badges: not twenty")
check(not Records.compute({ player = { badges = eight } }, { orangeBadges = 4 }).badges20,
  "Orange without Kanto: not twenty")
check(not Records.compute({ player = { badges = eight } }, {}).badges, "eight badges: not sixteen")
one({}, { orangeBadges = 4 }, "orange")
check(not Records.compute({}, { orangeBadges = 3 }).orange, "three Orange badges: not yet")
one({ gleamingRedBeaten = true }, {}, "red")
one({}, { event = function(n) return n == Records.EVENT_BEAT_ELITE_FOUR_AGAIN end }, "leagueAgain")
one({}, { caught = 251, species = 251 }, "dex")
check(not Records.compute({}, { caught = 250, species = 251 }).dex, "one short: no")
one({ gleamingRecords = { shinies = 1 } }, {}, "shiny")
one({ cartTowerStreaks = { towerTop = 21 } }, {}, "tower")
check(not Records.compute({ cartTowerStreaks = { towerTop = 20 } }, {}).tower, "a streak of 20: no")
one({ cartTowerStreaks = { factoryTop = 30 } }, {}, "factory")
one({}, { brain = function(k) return k == "argenta" end }, "hall")
one({}, { brain = function(k) return k == "dahlia" end }, "arcade")
one({ gleamingRogue = { wins = 1 } }, {}, "trial")
one({}, { rivalsRetired = true }, "rivals")
one({ gleamingRecords = { hardHallOfFame = true } }, {}, "hard")
one({ gleamingNuzlocke = { completed = 3 } }, {}, "nuzlocke")
check(not Records.compute({ gleamingNuzlocke = { ended = 3 } }, {}).nuzlocke, "a run ended: no")
one({}, { swept = true }, "gyms")

-- The counters.
local save = {}
Records.noteCaught(save, { shiny = false })
eq(save.gleamingRecords, nil, "a plain catch: nothing")
Records.noteCaught(save, { dvs = { shiny = true } })
Records.noteCaught(save, { shiny = true })
eq(save.gleamingRecords.shinies, 2, "two shinies")
local hof = {}
Records.noteHallOfFame(hof, 2, "hard")
check(not hof.gleamingRecords.hardHallOfFame, "the first look only remembers")
Records.noteHallOfFame(hof, 2, "hard")
check(not hof.gleamingRecords.hardHallOfFame, "no new team: no")
Records.noteHallOfFame(hof, 3, "normal")
check(not hof.gleamingRecords.hardHallOfFame, "a new team on Normal: no")
Records.noteHallOfFame(hof, 4, "ultra")
check(hof.gleamingRecords.hardHallOfFame, "a new team on Ultra: yes")

-- The memorial, newest first.
eq(Records.memorial({}), nil, "no run: no memorial")
local fallen = { { name = "A", level = 5 }, { name = "B", level = 9 }, { name = "C", level = 12 },
  { name = "D", level = 14 }, { name = "E", level = 20 } }
local ns = { gleamingNuzlocke = { fallen = fallen } }
local mem = Records.memorial(ns)
eq(mem[1].name, "E", "newest first")
eq(mem[5].name, "A", "oldest last")

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
