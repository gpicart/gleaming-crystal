-- Phase 19, PR 4: the leaders' gym rematches (LeaderRematches.lua) and the
-- egg-move tutor (EggTutor.lua), without LOVE: synthetic maps, scripts, a
-- recorded `run` and a fake VM.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local R = require("cart.runtime.LeaderRematches")
local E = require("cart.runtime.EggTutor")
local Rivals = require("cart.runtime.Rivals")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the install
eq(#R.LEADERS, 16, "sixteen leaders")
local maps, scripts, text = {}, {}, {}
for i, row in ipairs(R.LEADERS) do
  maps[row[2]] = { objects = { { sprite = "SPRITE_GYM_GUY", scriptKey = "guide" .. i },
    { sprite = row[3], scriptKey = "orig" .. i } } }
  scripts["orig" .. i] = { { op = "faceplayer" }, { op = "end" } }
end
eq(R.install(maps, scripts, text), 16, "all sixteen wired")
local falkner = maps.VIOLET_GYM.objects[2]
eq(falkner.scriptKey, "cart:leader:FALKNER", "Falkner's object runs the cart's key")
eq(maps.VIOLET_GYM.objects[1].scriptKey, "guide1", "the gym guide is left alone")
local rows = scripts["cart:leader:FALKNER"]
eq(rows[1].op, R.OP, "the cart's command first")
eq(rows[1].leader, "FALKNER", "naming the leader")
eq(rows[2].op, "faceplayer", "then Polished's rows")
eq(#rows, 3, "all of them")
eq(R.install(maps, scripts, text), 16, "a second install does not wrap twice")
eq(#scripts["cart:leader:FALKNER"], 3, "still three rows")
check(text["cart:leader:BLUE:rematch"]:find("{DONE}$") ~= nil, "the lines end the text")
check(text["cart:leader:tomorrow"] ~= nil, "the tomorrow line")
for class, lines in pairs(R.LINES) do
  for _, line in ipairs(lines) do
    eq(#Rivals.lineErrors(line), 0, class .. ": 18 glyphs a line (" .. line:gsub("\n", "/") .. ")")
  end
end
eq(#Rivals.lineErrors(R.TOMORROW), 0, "tomorrow fits")

-- ------------------------------------------------------------ the scene
local function scene(save, aborted)
  local ops = {}
  local function run(op, row) ops[#ops + 1] = op .. (row.text and (":" .. row.text) or "")
    if op == "loadtrainer" then ops[#ops] = ("loadtrainer:%d:%d"):format(row.class, row.member) end
  end
  local result = R.scene("FALKNER", run, {
    save = save,
    classIndex = function(id) return id == "FALKNER" and 4 or nil end,
    aborted = function() return aborted end,
  })
  return result, table.concat(ops, " ")
end
local save = { player = {} }
eq((scene(save)), "pass", "before Red: Polished's script")
save.gleamingRedBeaten = true
local result, ops = scene(save)
eq(result, "rematch", "after Red: the rematch")
check(ops:find("loadtrainer:4:2", 1, true), "the second roster (" .. ops .. ")")
check(ops:find("showtext:cart:leader:FALKNER:rematch", 1, true), "the rematch line")
check(ops:find("cart:leader:tomorrow", 1, true), "tomorrow after")
check(R.foughtToday(save, "FALKNER"), "fought today")
eq(save.gleamingGymRematches.FALKNER, true, "counted")
result, ops = scene(save)
eq(result, "tomorrow", "the same day: tomorrow")
check(not ops:find("loadtrainer", 1, true), "no battle")
save.gleamingDaily = nil
local lost = { gleamingRedBeaten = true }
eq((scene(lost, true)), "aborted", "lost: aborted")
check(not R.foughtToday(lost, "FALKNER"), "a loss is not the day's rematch")
eq((R.swept(save)), 1, "one of sixteen swept")
local all = { gleamingGymRematches = {} }
for _, row in ipairs(R.LEADERS) do all.gleamingGymRematches[row[1]] = true end
local n, done = R.swept(all)
check(n == 16 and done, "all sixteen: swept")

-- ------------------------------------------------------------ the tutor
local data = {
  pokemon = {
    TOTODILE = { name = "Totodile", eggMoves = { "CRUNCH", "AQUA_JET", "CRUNCH" } },
    FERALIGATR = { name = "Feraligatr", eggMoves = {} },
    DITTO = { name = "Ditto", eggMoves = {} },
  },
}
-- The base form when the species has none.
package.loaded["src.core.gen2.Breeding"] = { baseForm = function(_, s) return s == "FERALIGATR" and "TOTODILE" or s end }
package.loaded["cart.runtime.Forms"] = { defFor = function() return nil end }
local toto = { species = "TOTODILE", moves = { { id = "CRUNCH" } } }
local list, any = E.offer(data, toto)
eq(#list, 1, "the known one left out, repeats dropped")
eq(list[1], "AQUA_JET", "Aqua Jet")
check(any, "the species has some")
list = E.offer(data, { species = "FERALIGATR", moves = {} })
eq(#list, 2, "an evolved form with none: its base form's")
list, any = E.offer(data, { species = "DITTO", moves = {} })
check(#list == 0 and not any, "Ditto: none")
check(#E.offer(data, { species = "EGG", isEgg = true }) == 0, "an egg: none")
eq(E.PRICE, 3000, "¥3,000 a move")

-- The badges cap an attack's power; a status move is always there.
data.moves = { CRUNCH = { power = 80 }, AQUA_JET = { power = 40 }, DRAGON_DANCE = { power = 0 },
  OUTRAGE = { power = 120 }, TRIPLE_AXEL = { power = 20 } }
data.pokemon.DRATINI = { name = "Dratini", eggMoves = { "OUTRAGE", "TRIPLE_AXEL", "AQUA_JET", "DRAGON_DANCE" } }
local function badges(count)
  local set = {}
  for i = 1, count do set[i] = true end
  return { player = { badges = set } }
end
eq(E.cap(badges(4)), 60, "four badges: 60")
eq(E.cap(badges(5)), 80, "five: 80")
eq(E.cap(badges(8)), math.huge, "eight: anything")
local strong, _
list, _, strong = E.offer(data, { species = "DRATINI", moves = {} }, 60)
eq(table.concat(list, " "), "AQUA_JET DRAGON_DANCE", "below five badges")
eq(strong, 2, "Outrage and Triple Axel (three kicks) left out")
eq(#E.offer(data, { species = "DRATINI", moves = {} }, math.huge), 4, "with eight, all")

local function talk(opts)
  local shown = {}
  -- The party answers opts.pick once (or each of opts.picks), then B.
  local picks = opts.picks or { opts.pick }
  local selects = 0
  local vm = { stringBuffer = "",
    specials = { selectPartyMon = function(_, done3)
      selects = selects + 1
      local mon = table.remove(picks, 1)
      done3(mon and 1 or nil, mon)
    end } }
  function vm:showRaw(body) shown[#shown + 1] = (body:gsub("{STRBUF}", self.stringBuffer)) end
  function vm:setStringBuffer(v) self.stringBuffer = v end
  local paid, offered = 0, nil
  local env = {
    data = function() return data end,
    money = function() return opts.money or 10000 end,
    save = opts.badges and function() return badges(opts.badges) end or nil,
    pay = function(n2) paid = paid + n2 end,
    name = function(m) return data.pokemon[m.species] and data.pokemon[m.species].name or m.species end,
    teach = function(_, moves, done2)
      offered = moves
      local learn = opts.learn
      if type(learn) == "table" then learn = table.remove(learn, 1) end
      done2(learn)
    end,
  }
  local co = coroutine.create(E.talk)
  local answers, k = opts.answers or { true }, 0
  local ok, a, b = coroutine.resume(co, vm, env)
  local outcome = b
  while ok and coroutine.status(co) == "suspended" do
    k = k + 1
    ok, a, b = coroutine.resume(co, answers[k])
    outcome = b
  end
  if not ok then print("talk error: " .. tostring(a)) end
  return shown[#shown] or "", paid, outcome, offered, shown, selects
end
local T = E.TEXT
do
  local _, _, answer, few = talk({ pick = { species = "DRATINI", moves = {} }, learn = true, badges = 0 })
  eq(answer, "taught", "taught with no badges")
  eq(#few, 2, "only what the badges allow")
  local mon = { species = "DRATINI", moves = { { id = "AQUA_JET" }, { id = "DRAGON_DANCE" } } }
  local line, cost, refused, none, said = talk({ pick = mon, badges = 0 })
  eq(refused, "strong", "the rest need more badges")
  eq(cost, 0, "nothing paid")
  eq(none, nil, "no list")
  check(table.concat(said, " "):find("more Badges", 1, true) and line == T.bye, "she says so")
  for _, key in ipairs({ "hello", "strong" }) do
    local filled = T[key]:gsub("{STRBUF}", "FERALIGATR"):gsub("{PRICE}", "3,000")
    eq(#Rivals.lineErrors(filled), 0, key .. ": 18 glyphs a line")
  end
end
local last, paid, outcome, offered = talk({ pick = { species = "TOTODILE", moves = {} }, learn = true })
eq(outcome, "taught", "taught")
eq(paid, 3000, "¥3,000 taken")
eq(#offered, 2, "both egg moves offered")
check(last:find("Totodile", 1, true), "her line names it")
last, paid, outcome = talk({ pick = { species = "TOTODILE", moves = {} }, learn = false })
check(outcome == "declined" and paid == 0, "declined: nothing taken")
check(last == T.bye, "B on the list, then B on the party: goodbye")
local shownAll, selects
last, paid, outcome, offered, shownAll, selects = talk({ picks = { { species = "TOTODILE", moves = {} },
  { species = "TOTODILE", moves = {} } }, learn = { false, true } })
check(outcome == "taught" and paid == 3000 and selects == 2,
  "B on the list is back to the party; the second pick learns")
local whiches = 0
for _, line in ipairs(shownAll) do if line == T.which then whiches = whiches + 1 end end
eq(whiches, 2, "she asks which Pokemon again")
last, paid, outcome, offered, shownAll, selects = talk({ picks = { { species = "DITTO", moves = {} },
  { species = "TOTODILE", moves = {} } }, learn = true })
check(outcome == "taught" and selects == 2, "a Pokemon she can't help is back to the party too")
last, paid, outcome, offered, shownAll = talk({ pick = { species = "DITTO", moves = {} } })
check(outcome == "none" and paid == 0 and shownAll[#shownAll - 2] == (T.none:gsub("{STRBUF}", "Ditto")),
  "Ditto: none, nothing taken")
last, paid, outcome = talk({ pick = { species = "TOTODILE", moves = { { id = "CRUNCH" }, { id = "AQUA_JET" } } } })
check(outcome == "all" and paid == 0, "knows them all")
last, paid, outcome = talk({ pick = { species = "EGG", isEgg = true } })
check(outcome == "egg" and paid == 0, "an egg")
last, paid, outcome = talk({ pick = { species = "TOTODILE", moves = {} }, money = 2999 })
check(outcome == "money" and paid == 0, "not enough money")
last, paid, outcome = talk({ answers = { false } })
check(outcome == "no" and last == T.bye, "no: goodbye")
last, paid, outcome = talk({})
check(outcome == "cancel", "B on the party: goodbye")
for what, line in pairs(T) do
  eq(#Rivals.lineErrors(line:gsub("{STRBUF}", "FERALIGATR")), 0, "tutor " .. what .. ": 18 glyphs a line")
end

-- The object on the map.
local dmaps, dscripts = { DAYCARE = { objects = { {}, {}, {} } } }, {}
package.loaded["cart.runtime.Objects"] = package.loaded["cart.runtime.Objects"] or require("cart.runtime.Objects")
eq(E.install(dmaps, dscripts, {}), 1, "the daughter added")
eq(E.install(dmaps, dscripts, {}), 0, "once")
local obj = dmaps.DAYCARE.objects[4]
check(obj and obj.x == E.NPC.x and obj.y == E.NPC.y and obj.scriptKey == E.SCRIPT, "at her cell, with her script")
eq(dscripts[E.SCRIPT][3].op, E.OP, "the script's command")

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
