-- Phase 19, PR 5: the Nuzlocke's rules (Nuzlocke.lua) on synthetic saves,
-- without LOVE.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local N = require("cart.runtime.Nuzlocke")
local Options = require("cart.runtime.Options")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

N.state.options = Options
-- The row.
eq(Options.get({}, "nuzlocke"), false, "NUZLOCKE off by default")
local function has(rows, key)
  for _, row in ipairs(rows) do if row.key == key then return true end end
  return false
end
check(has(Options.rowsFor("start"), "nuzlocke"), "a play style row")
check(not has(Options.rowsFor("page"), "nuzlocke"), "not a GLEAMING page row")
check(not N.on({}), "off: no rule")
local save = { gleamingOptions = { nuzlocke = true }, pokedex = { caught = {} }, party = {} }
check(N.on(save), "on")

-- Maps.
eq(N.mapKey("SAFARI_ZONE_EAST"), "SAFARI_ZONE", "the Safari Zone is one map")
eq(N.mapKey("ROUTE_29"), "ROUTE_29", "a route is itself")
check(N.excludedMap("BATTLE_TOWER_1F") and N.excludedMap("CART_TRIAL_ISLE_ROOM"), "the facilities are left out")

-- The first encounter.
eq(N.firstEncounter(save, "ROUTE_29", "SENTRET", false, false), "counts", "the first counts")
eq(N.firstEncounter(save, "ROUTE_29", "PIDGEY", false, false), "taken", "the second: taken")
eq(N.firstEncounter(save, "ROUTE_29", "PIDGEY", true, false), "shiny", "a shiny always")
eq(N.firstEncounter(save, "ROUTE_30", "RATTATA", false, true), "dupe", "a dupe does not count")
eq(N.firstEncounter(save, "ROUTE_30", "CATERPIE", false, false), "counts", "the next one does")
check(N.mayCatch("counts") and N.mayCatch("shiny") and N.mayCatch(nil),
  "may catch: the map's, a shiny, outside the rule")
check(not N.mayCatch("taken") and not N.mayCatch("dupe"), "not the others")
check(N.refusal("taken", "Sentret"):find("Sentret", 1, true), "the refusal names the first")
check(N.refusal("dupe"):find("own", 1, true), "the dupe's refusal")

-- The dupes clause reads the evolution line.
local base = function(_, s) return ({ RATICATE = "RATTATA", FURRET = "SENTRET" })[s] or s end
check(N.owned({ pokedex = { caught = { RATICATE = true } } }, {}, "RATTATA", base),
  "a Raticate caught: Rattata is a dupe")
check(N.owned({ pokedex = { caught = { RATTATA = true } } }, {}, "RATICATE", base), "and the other way")
check(not N.owned({ pokedex = { caught = { FURRET = true } } }, {}, "RATTATA", base), "another line is not")

-- Releases.
local function mon(species, hp, nick) return { species = species, hp = hp, level = 10, nickname = nick } end
save.party = { mon("A", 10), mon("B", 0, "Bee"), mon("EGG", 0), mon("C", 0) }
save.party[3].isEgg = true
local fallen = N.release(save, function(m) return m.nickname or m.species end, 5)
eq(#fallen, 2, "two fainted released")
eq(#save.party, 2, "the healthy one and the egg stay")
eq(fallen[1].name, "Bee", "in party order")
eq(#N.record(save).fallen, 2, "in the memorial")

-- The run's end.
local ctx = { name = function(m) return m.nickname or m.species end, now = 7,
  withdraw = function(s, b, i)
    local m = table.remove(s.boxes[b], i)
    s.party[#s.party + 1] = m
    return true, m
  end }
local s2 = { gleamingOptions = { nuzlocke = true }, party = { mon("A", 0) }, boxes = { { mon("R", 20) } } }
local lines = N.afterBattle(s2, "lose", ctx)
eq(#s2.party, 1, "a loss with a reserve: one in the party")
eq(s2.party[1].species, "R", "the boxed one")
check(lines[1]:find("A is gone", 1, true) and lines[2]:find("R left", 1, true), "the lines: gone, left")
check(N.on(s2), "the run goes on")
local s3 = { gleamingOptions = { nuzlocke = true }, party = { mon("A", 0) }, boxes = { {} } }
lines = N.afterBattle(s3, "lose", ctx)
eq(lines[1], N.ENDED, "no reserve: the run ends")
eq(#s3.party, 1, "the party kept")
check(not N.on(s3), "the row reads Off")
eq(s3.gleamingNuzlocke.ended, 7, "the end recorded")
local s4 = { gleamingOptions = { nuzlocke = true }, party = { mon("A", 3), mon("B", 0) } }
lines = N.afterBattle(s4, "win", ctx)
check(#s4.party == 1 and lines[1]:find("B is gone", 1, true), "a win: the fainted one goes")
-- An egg alone in the boxes is no reserve.
check(N.runOver({ party = { mon("A", 0) }, boxes = { { { species = "EGG", isEgg = true } } } }), "an egg is no reserve")
-- The audit's M2: an egg in the party is no fighter; the held item goes to
-- the bag; the boxes in order; a fainted boxed Pokemon is no reserve.
local egg = mon("EGG", 0); egg.isEgg = true
local held = mon("A", 0); held.item = "LEFTOVERS"
local bagged = {}
local ctx2 = { name = ctx.name, now = 8, withdraw = ctx.withdraw, toBag = function(item) bagged[#bagged + 1] = item end }
local s6 = { gleamingOptions = { nuzlocke = true }, party = { held, egg },
  boxes = { [3] = { mon("LATE", 20) }, [1] = { mon("DOWN", 0), mon("EARLY", 20) } } }
lines = N.afterBattle(s6, "lose", ctx2)
eq(#s6.party, 2, "a loss with an egg left: the egg and a reserve")
eq(s6.party[2].species, "EARLY", "box 1's first healthy one, not box 3's, not the fainted one")
eq(bagged[1], "LEFTOVERS", "the held item went to the bag")
check(lines[1]:find("A is gone", 1, true) and lines[2]:find("EARLY left", 1, true), "the lines: gone, left")
eq(N.reserve({ boxes = { { mon("BOXED") } } }), 1, "a boxed Pokemon with no HP recorded is a reserve")
check(N.runOver({ party = { mon("A", 0) }, boxes = { { mon("DOWN", 0) } } }), "a fainted boxed one is no reserve")

-- The audit's B9: the hatch's question by the ROM's own line.
package.loaded["src.core.gen2.CommonText"] = { get = function(text, label)
  return text.labels[label] and text[text.labels[label]] or error("no label")
end }
local romText = { labels = { _BreedAskNicknameText = 1 }, "Give a nickname to\n{STRBUF}?" }
check(N.isHatchQuestion({ text = romText, lastText = "Give a nickname to\nTOGEPI?" }), "the hatch's question")
check(not N.isHatchQuestion({ text = romText, lastText = "Would you like to\nsave the game?" }), "another question")
check(not N.isHatchQuestion({ text = { labels = {} }, lastText = "Give a nickname to\nTOGEPI?" }),
  "no ROM line: no match (and no error)")
package.loaded["src.core.gen2.CommonText"] = nil

-- Completion.
local s5 = { gleamingOptions = { nuzlocke = true } }
check(not N.checkCompleted(s5, false, 1), "no Hall of Fame: not yet")
check(N.checkCompleted(s5, true, 9), "the Hall of Fame: completed")
check(not N.checkCompleted(s5, true, 10), "once")
eq(s5.gleamingNuzlocke.completed, 9, "the day recorded")
check(not N.checkCompleted({}, true, 1), "off: never")

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
