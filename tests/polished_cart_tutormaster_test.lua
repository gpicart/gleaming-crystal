-- The Tutor Master (docs/dev/tutor-master-plan.md, PR 1;
-- cart/runtime/TutorMaster.lua): the 31 rows against the ROM's tutor
-- moves, the open list by badges, what he offers a Pokemon, his menu, and
-- the Egg moves at ¥0 (EggTutor.talk's price).  The person in the running
-- game is the services driver's.
--   luajit tests/polished_cart_tutormaster_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart tutor master")
local check, eq = S.check, S.eq

local Json = require("src.link.Json")
local M = require("cart.runtime.TutorMaster")
local Rematches = require("cart.runtime.LeaderRematches")
local Rivals = require("cart.runtime.Rivals")

-- ---------------------------------------------------------------- the rows

local file = assert(io.open("tools/rom_manifest_polishedcrystal_3_3_0.json", "r"))
local manifest = assert(Json.decode(file:read("*a")))
file:close()
local romTutor = {}
local nRom = 0
for _, id in ipairs(manifest.constants.items.tmhmOrder) do
  local move = id:match("^MT_(.+)$")
  if move then romTutor[move] = true nRom = nRom + 1 end
end
eq(nRom, 31, "the ROM has 31 tutor moves")
-- The ROM's 31, then the cart's new tutor moves (teachables/New.lua).
local Teachables = require("cart.runtime.Teachables")
local NEW = #Teachables.tutors()
eq(#M.MOVES, 31 + NEW, "31 rows and the cart's new ones")
local cartRows = {}
for _, t in ipairs(Teachables.tutors()) do cartRows[t.move] = true end
check(cartRows.SIGNAL_BEAM, "Signal Beam is one of the cart's (PR 1's pilot)")
eq(M.MOVES[32] and M.MOVES[32].move, "SIGNAL_BEAM", "after the ROM's 31")
eq(M.MOVES[32] and M.MOVES[32].leader, "BUGSY", "Bugsy's badge opens Signal Beam")
local seen = {}
for _, row in ipairs(M.MOVES) do
  check(romTutor[row.move] or (row.cart and cartRows[row.move]),
    row.move .. " is one of the ROM's tutor moves or the cart's")
  check(not seen[row.move], row.move .. ": one row")
  seen[row.move] = true
  check(row.leader == M.HOF or Rematches.BADGES[row.leader] ~= nil,
    row.move .. ": a leader with a badge (" .. tostring(row.leader) .. ")")
end
for move in pairs(romTutor) do check(seen[move], move .. " has a row") end

-- ---------------------------------------------------------------- the open list

local JOHTO = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER", "RISING" }
local KANTO = { "BOULDER", "CASCADE", "THUNDER", "RAINBOW", "SOUL", "MARSH", "VOLCANO", "EARTH" }
local function saveWith(n, names)
  local s = { player = { badges = {}, kantoBadges = {} } }
  for i = 1, math.min(n, 8) do s.player.badges[(names or JOHTO)[i]] = true end
  for i = 9, n do s.player.kantoBadges[KANTO[i - 8]] = true end
  return s
end
local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

eq(count(M.open(saveWith(0), false)), 0, "no badges: nothing open")
eq(count(M.open({}, false)), 0, "no player at all: nothing open")
local four = M.open(saveWith(4), false)
eq(count(four), 12, "four badges (the house's): Falkner 1, Bugsy 2 (Signal Beam), Whitney 7, Morty 2")
check(four.SLEEP_TALK and four.HEADBUTT and four.FIRE_PUNCH and four.EARTH_POWER,
  "Sleep Talk, Headbutt, the punches, Earth Power")
check(not four.KNOCK_OFF and not four.ROLLOUT, "not Jasmine's or Clair's yet")
local onlyJasmine = { player = { badges = { MINERAL = true } } }
local oj = M.open(onlyJasmine, false)
check(oj.KNOCK_OFF and oj.TRICK and oj.ICY_WIND and count(oj) == 3, "a badge opens its own rows, whatever the order")
local johto = M.open(saveWith(8), false)
check(johto.ROLLOUT and johto.SKILL_SWAP and johto.AGILITY and johto.SEED_BOMB, "eight: Clair's, Pryce's, Chuck's")
check(johto.DUAL_CHOP and johto.DRACO_METEOR and johto.VACUUM_WAVE, "eight: the cart's Clair's and Chuck's (PR 2)")
eq(count(johto), 22, "eight Johto badges: 19 and the cart's 3")
eq(count(M.open(saveWith(16), false)), 29 + NEW, "sixteen: all but the Hall of Fame's")
local all = M.open(saveWith(16), true)
eq(count(all), 31 + NEW, "sixteen and the Hall of Fame: all of them")
check(M.open(saveWith(0), true).BODY_SLAM and M.open(saveWith(0), true).ENDURE,
  "the Hall of Fame opens Body Slam and Endure")
check(not M.open(saveWith(16, JOHTO), false).BODY_SLAM, "no Hall of Fame, no Body Slam")
-- Surge opens nothing; Blaine only the cart's Lava Plume (PR 2).
local sb = { player = { badges = {}, kantoBadges = { THUNDER = true, VOLCANO = true } } }
local sbOpen = M.open(sb, false)
check(count(sbOpen) == 1 and sbOpen.LAVA_PLUME, "Lt. Surge's badge opens nothing, Blaine's Lava Plume")

-- ---------------------------------------------------------------- what he offers

local data = {
  pokemon = {
    MACHOP = { name = "Machop", tutorMoves = { "COUNTER", "FIRE_PUNCH", "ICE_PUNCH", "THUNDERPUNCH", "SEISMIC_TOSS",
      "SLEEP_TALK" } },
    MAGIKARP = { name = "Magikarp", tutorMoves = {} },
    MEOWTH = { name = "Meowth", tutorMoves = { "PAY_DAY", "HYPER_VOICE" },
      forms = { ALOLAN = { name = "Meowth", tutorMoves = { "KNOCK_OFF", "PAY_DAY" } } } },
  },
}
package.loaded["cart.runtime.Forms"] = {
  defFor = function(d, mon)
    local base = d.pokemon[mon.species]
    return mon.form and base.forms and base.forms[mon.form] or base
  end,
}
local s4 = saveWith(4)
local list, why = M.movesFor(data, s4, { species = "MACHOP", moves = { { id = "SLEEP_TALK" } } }, false)
eq(table.concat(list, ","), "FIRE_PUNCH,ICE_PUNCH,THUNDERPUNCH", "Machop at four badges: the punches, Sleep Talk known")
eq(why, nil, "a list")
list = M.movesFor(data, saveWith(16), { species = "MACHOP", moves = {} }, false)
eq(#list, 6, "Machop at sixteen: all six")
list, why = M.movesFor(data, s4, { species = "MAGIKARP", moves = {} }, false)
check(#list == 0 and why == "none", "Magikarp: none")
list, why = M.movesFor(data, s4, { species = "EGG", isEgg = true }, false)
check(#list == 0 and why == "egg", "an Egg: refused")
list, why = M.movesFor(data, s4, { species = "MACHOP", moves = { "FIRE_PUNCH", "ICE_PUNCH", "THUNDERPUNCH",
  "SLEEP_TALK" } }, false)
check(#list == 0 and why == "later", "knows the open ones, more later: later")
list, why = M.movesFor(data, saveWith(16), { species = "MACHOP",
  moves = { "COUNTER", "FIRE_PUNCH", "ICE_PUNCH", "THUNDERPUNCH", "SEISMIC_TOSS", "SLEEP_TALK" } }, false)
check(#list == 0 and why == "all", "knows every one: all")
list = M.movesFor(data, s4, { species = "MEOWTH", moves = {} }, false)
eq(table.concat(list, ","), "PAY_DAY,HYPER_VOICE", "Meowth: the species' list")
list, why = M.movesFor(data, s4, { species = "MEOWTH", form = "ALOLAN", moves = {} }, false)
eq(table.concat(list, ","), "PAY_DAY", "Alolan Meowth: the form's list (Knock Off still closed)")
list = M.movesFor(data, saveWith(6), { species = "MEOWTH", form = "ALOLAN", moves = {} }, false)
eq(table.concat(list, ","), "KNOCK_OFF,PAY_DAY", "with Jasmine's badge: Knock Off too")

-- ---------------------------------------------------------------- the talks

local function vmStub()
  local shown = {}
  local vm = { stringBuffer = "" }
  function vm:showRaw(body) shown[#shown + 1] = (body:gsub("{STRBUF}", self.stringBuffer)) end
  function vm:setStringBuffer(v) self.stringBuffer = v end
  return vm, shown
end

-- The menu: TUTOR MOVE, EGG MOVE, QUIT.
do
  local vm, shown = vmStub()
  local picks, menus, calls = { 1, 2, 3 }, {}, {}
  local last = M.talk(vm, function(_, labels)
    menus[#menus + 1] = table.concat(labels, ",")
    return table.remove(picks, 1)
  end, {
    tutorMove = function() calls[#calls + 1] = "tutor" return "taught" end,
    eggMove = function() calls[#calls + 1] = "egg" return "taught" end,
  })
  eq(menus[1], "TUTOR MOVE,EGG MOVE,QUIT", "his menu")
  eq(table.concat(calls, ","), "tutor,egg", "each row calls its service")
  eq(last, "eggmove:taught", "the last answer")
  eq(shown[#shown], M.TEXT.bye, "QUIT: his goodbye")
  vm, shown = vmStub()
  last = M.talk(vm, function() return 0 end, {})
  eq(last, "quit", "B: quit")
end

-- TUTOR MOVE: free, the reminder's screen with the open moves.
-- `mon`: one pick, or { picks = {...} }; the party answers B after them.
local function tutor(mon, learn, save)
  local vm, shown = vmStub()
  local picks = (type(mon) == "table" and mon.picks) or { mon }
  local learns = type(learn) == "table" and learn or { learn }
  local selects = 0
  local offered, sfx = nil, nil
  local env = {
    data = function() return data end,
    save = function() return save or s4 end,
    name = function(m) return data.pokemon[m.species] and data.pokemon[m.species].name or m.species end,
    teach = function(_, moves, done) offered = moves done(table.remove(learns, 1)) end,
    sfx = function(n) sfx = n end,
  }
  package.loaded["cart.runtime.DailyObjects"] = { hofEntered = function() return false end }
  local co = coroutine.create(M.tutorMove)
  local ok, out = coroutine.resume(co, vm, env, function()
    selects = selects + 1
    return table.remove(picks, 1)
  end)
  if not ok then print("tutor error: " .. tostring(out)) end
  -- The last line before the party's B (which is "Which Pokémon?").
  local said = shown[#shown] or ""
  if said == M.TEXT.which and #shown > 1 then said = shown[#shown - 1] end
  return out, said, offered, sfx, selects
end
local out, said, offered, sfx = tutor({ species = "MACHOP", moves = {} }, true)
eq(out, "taught", "taught")
eq(#offered, 4, "the four open moves offered")
check(said:find("Machop", 1, true) and sfx == "Sfx_Transaction", "his line names it: " .. said)
out = tutor({ species = "MACHOP", moves = {} }, false)
eq(out, "declined", "B on the list, then B on the party: declined")
local selects
out, said, offered, sfx, selects = tutor({ picks = { { species = "MACHOP", moves = {} },
  { species = "MACHOP", moves = {} } } }, { false, true })
check(out == "taught" and selects == 2, "B on the list is back to the party; the second pick learns")
out, said, offered, sfx, selects = tutor({ picks = { { species = "MAGIKARP", moves = {} },
  { species = "MACHOP", moves = {} } } }, true)
check(out == "taught" and selects == 2, "a Pokemon he can't help is back to the party too")
out = tutor({ species = "MAGIKARP", moves = {} })
eq(out, "none", "Magikarp: none")
out = tutor({ species = "EGG", isEgg = true })
eq(out, "egg", "an Egg")
out, said = tutor({ species = "MACHOP", moves = { "FIRE_PUNCH", "ICE_PUNCH", "THUNDERPUNCH", "SLEEP_TALK" } })
check(out == "later" and said:find("badges", 1, true), "more with more badges: " .. said)
out = tutor(nil)
eq(out, "cancel", "B on the party")

-- EGG MOVE: EggTutor's service, ¥0 from him, ¥3,000 from the daughter.
local E = require("cart.runtime.EggTutor")
package.loaded["src.core.gen2.Breeding"] = { baseForm = function(_, s) return s end }
data.pokemon.TOTODILE = { name = "Totodile", eggMoves = { "CRUNCH", "AQUA_JET" } }
local function egg(price, lines, money)
  local vm, shown = vmStub()
  vm.specials = { selectPartyMon = function(_, done) done(1, { species = "TOTODILE", moves = {} }) end }
  local paid = 0
  local env = {
    data = function() return data end,
    money = function() return money or 10000 end,
    pay = function(n) paid = paid + n end,
    name = function(m) return data.pokemon[m.species].name end,
    teach = function(_, _, done) done(true) end,
  }
  local co = coroutine.create(E.talk)
  local ok, _, outcome = coroutine.resume(co, vm, env, lines, price)
  while ok and coroutine.status(co) == "suspended" do
    ok, _, outcome = coroutine.resume(co, true)
  end
  if not ok then print("egg error: " .. tostring(_)) end
  return outcome, paid, shown
end
local outcome, paid = egg(0, { hello = M.TEXT.eggHello, bye = M.TEXT.bye }, 0)
check(outcome == "taught" and paid == 0, "the Master: an Egg move for ¥0, even with an empty wallet")
outcome, paid = egg(nil)
check(outcome == "taught" and paid == 3000, "the daughter: ¥3,000 (" .. tostring(paid) .. ")")
outcome, paid = egg(nil, nil, 100)
check(outcome == "money" and paid == 0, "the daughter: short of ¥3,000")

-- ---------------------------------------------------------------- the lines

for what, line in pairs(M.TEXT) do
  local errs = Rivals.lineErrors((line:gsub("{STRBUF}", "FERALIGATR")))
  eq(#errs, 0, "the Master's " .. what .. ": 18 glyphs a line (" .. table.concat(errs, " | ") .. ")")
end
for _, label in ipairs(M.MENU) do check(#label <= 12, label .. ": fits the menu") end

-- ---------------------------------------------------------------- the ROM

local cache = os.getenv("POKEPORT_POLISHED_CACHE")
if cache then
  local okP, pokemon = pcall(dofile, cache .. "/data/generated/pokemon.lua")
  if okP and type(pokemon) == "table" then
    local listed = pokemon.tutorMoves or {}
    eq(#listed, 31, "the cache's 31 tutor moves")
    for _, move in ipairs(listed) do check(seen[move], move .. " (the cache's) has a row") end
    local n = 0
    for _, def in pairs(pokemon) do
      if type(def) == "table" and type(def.tutorMoves) == "table" and #def.tutorMoves > 0 then n = n + 1 end
    end
    check(n > 100, ("species with tutor moves in the cache: %d"):format(n))
    print(("tutor moves: %d species can learn one"):format(n))
  end
else
  print("(no cache: the cache's tutor lists skipped)")
end

S.finish()
