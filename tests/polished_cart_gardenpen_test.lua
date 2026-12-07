-- The garden pen (docs/dev/garden-pen-plan.md, PR 1; cart/runtime/GardenPen.lua):
-- the parts of the day, the arrivals over several days, the oldest
-- replaced, the stages' pools, the honeys (three arrivals, the groups), the DVs, the shiny odds
-- over many draws, the scene and the AGENDA's row.  The pen in the running
-- game is the gardenpen driver's.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Pen = require("cart.runtime.GardenPen")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function owned() return { gleamingHouse = { owned = true, plots = {} } } end
local BASE = Pen.LEVELS[1]

-- ------------------------------------------------------------ the clock
eq(Pen.periodOf(4), "MORN", "4 is morning")
eq(Pen.periodOf(9), "MORN", "9 is morning")
eq(Pen.periodOf(10), "DAY", "10 is day")
eq(Pen.periodOf(17), "DAY", "17 is day")
eq(Pen.periodOf(18), "NITE", "18 is night")
eq(Pen.periodOf(3), "NITE", "3 is night")
eq(Pen.periodIndex(10, 5), 30, "day 10 morning")
eq(Pen.periodIndex(10, 12), 31, "day 10 day")
eq(Pen.periodIndex(10, 20), 32, "day 10 night")
eq(Pen.periodIndex(11, 2), 32, "after midnight: still day 10's night")
eq(Pen.periodIndex(0, 2), Pen.DAY_WRAP * 3 - 1, "the night before day 0 wraps")
eq(Pen.periodName(32), "NITE", "the name back")

-- ------------------------------------------------------------ the stages
local function keys(list)
  local out = {}
  for _, e in ipairs(list) do out[#out + 1] = e.species .. (e.form and ("/" .. e.form) or "") end
  return table.concat(out, ",")
end
local r0 = Pen.reached({})
local pool0 = Pen.rarePool(r0)
eq(#pool0, 9, "from the start: nine babies")
check(not keys(pool0):find("EEVEE"), "no Eevee before four badges")
local r4 = Pen.reached({ johto = 4 })
eq(#Pen.rarePool(r4), 15, "four badges add six")
local rL = Pen.reached({ johto = 8, league = true })
local poolL = Pen.rarePool(rL, "CYNDAQUIL")
check(keys(poolL):find("CHIKORITA") and keys(poolL):find("TOTODILE") and not keys(poolL):find("CYNDAQUIL"),
  "the League: the two Johto starters not chosen")
eq(#Pen.rarePool(rL, nil), 9 + 6 + 6 + 3, "no choice known: the three")
local rAll = Pen.reached({ johto = 8, kanto = 8, league = true, red = true, summit = true })
local all = Pen.rarePool(rAll, "CHIKORITA")
eq(#all, 9 + 6 + 6 + 2 + 3 + 5 + 5 + 5, "every stage")
check(keys(all):find("VULPIX/ALOLAN_FORM", 1, true), "Red's forms")
check(keys(all):find("PICHU/PICHU_SPIKY_EARED_FORM", 1, true), "the summit's spiky-eared Pichu")
local hidden = 0
for _, e in ipairs(all) do if e.hidden then hidden = hidden + 1 end end
eq(hidden, 10, "Red's and the summit's ten have their hidden ability")
check(not Pen.reached({ kanto = 3 }).kanto4, "three Kanto badges are not four")
eq(Pen.chosenStarter(function(n) return n == 29 end), "TOTODILE", "Elm's Totodile ball's event")
eq(Pen.chosenStarter(function() return false end), nil, "no ball taken")
eq(Pen.rareChance(BASE, false), 10, "base: 10%")
eq(Pen.rareChance(BASE, true), 20, "honey doubles it")
eq(Pen.rareChance({ rare = 40 }, true), Pen.RARE_MAX, "never past 60%")

-- ------------------------------------------------------------ the draw
local env = { tid = 4321, odds = BASE, reached = r0, baseLevel = 20 }
local d1, d2 = Pen.draw(31, env), Pen.draw(31, env)
check(d1 and d2 and d1.species == d2.species and d1.level == d2.level, "stable for a part of the day")
local rares, shinies, n = 0, 0, 20000
local nightOk, dayOk = true, true
local nightSet, daySet = {}, {}
for _, id in ipairs(Pen.COMMON.NITE) do nightSet[id] = true end
for _, id in ipairs(Pen.COMMON.DAY) do daySet[id] = true end
local babies = {}
for _, e in ipairs(pool0) do babies[e.species] = true end
local levelsOk = true
for i = 0, n - 1 do
  local d = Pen.draw(i, { tid = 4321 + math.floor(i / 420), odds = BASE, reached = r0, baseLevel = 20 })
  if d.rare then
    rares = rares + 1
    if not babies[d.species] then dayOk = false end
  elseif Pen.periodName(i) == "NITE" then
    if not nightSet[d.species] then nightOk = false end
  elseif not daySet[d.species] then
    dayOk = false
  end
  if d.shiny then shinies = shinies + 1 end
  if d.level < 20 or d.level > 22 then levelsOk = false end
end
check(nightOk, "the night's common ones at night")
check(dayOk, "the day's common ones by day, the rare ones from the pool")
check(levelsOk, "the level: the badges' base + 0..2")
check(rares > n * 0.08 and rares < n * 0.12, ("about 10%% rare (%d of %d)"):format(rares, n))
check(shinies > n / 512 * 0.6 and shinies < n / 512 * 1.4, ("about 1 in 512 shiny (%d of %d)"):format(shinies, n))
local honeyRares = 0
for i = 0, n - 1 do
  if Pen.draw(i, { tid = 7, odds = BASE, reached = r0, baseLevel = 20, honey = true }).rare then
    honeyRares = honeyRares + 1
  end
end
check(honeyRares > n * 0.17 and honeyRares < n * 0.23, ("honey: about 20%% (%d of %d)"):format(honeyRares, n))
-- The SHINY ODDS option rolls on top of the pen's odds (gpicart,
-- 2026-12-02: a non-shiny Togepi with the option on "always").
for i = 1, 200 do
  eq(Pen.draw(i, { tid = 5, odds = BASE, reached = r0, baseLevel = 20, shinyOption = "always" }).shiny, true,
    "SHINY ODDS always: every arrival shiny (" .. i .. ")")
end
local optShinies = 0
for i = 1, n do
  local d = Pen.draw(i, { tid = 4321 + math.floor(i / 420), odds = BASE, reached = r0, baseLevel = 20, shinyOption = 8 })
  if d.shiny then optShinies = optShinies + 1 end
end
check(optShinies > n / 8 * 0.85 and optShinies < n / 8 * 1.2,
  ("SHINY ODDS 1/8: about 1 in 8 (%d of %d)"):format(optShinies, n))
for i = 1, 50 do
  local a = Pen.draw(i, { tid = 5, odds = BASE, reached = r0, baseLevel = 20 })
  local b = Pen.draw(i, { tid = 5, odds = BASE, reached = r0, baseLevel = 20, shinyOption = "default" })
  check(a.shiny == b.shiny and a.species == b.species, "SHINY ODDS default: the pen's own odds only (" .. i .. ")")
end
do
  local sv = owned()
  Pen.update(sv, 40, { tid = 3, odds = BASE, reached = r0, baseLevel = 10 })
  Pen.record(sv).visitors[1].shiny = false
  Pen.update(sv, 40, { tid = 3, odds = BASE, reached = r0, baseLevel = 10, shinyOption = "always" })
  eq(Pen.record(sv).visitors[1].shiny, true, "SHINY ODDS always: the one already in the pen turns shiny")
end
eq(Pen.draw(1, { tid = 1, odds = BASE, reached = r0, known = function() return false end }), nil,
  "no species the game has, no arrival")

-- ------------------------------------------------------------ the arrivals
local s = owned()
local e = { tid = 99, odds = BASE, reached = r0, baseLevel = 10 }
eq(Pen.update(s, 30, e), 1, "the first look: one arrives")
eq(Pen.update(s, 30, e), 0, "the same part of the day: no more")
eq(Pen.update(s, 31, e), 1, "the day: another")
eq(Pen.update(s, 32, e), 1, "the night: a third")
local pen = Pen.record(s)
eq(#pen.visitors, 3, "three in the pen")
local cells = {}
for _, v in ipairs(pen.visitors) do cells[v.cell] = v.id end
check(cells[1] == 1 and cells[2] == 2 and cells[3] == 3, "each in its own cell")
eq(Pen.update(s, 33, e), 1, "the next morning: one more")
eq(#pen.visitors, 3, "still three")
local ids = {}
for _, v in ipairs(pen.visitors) do ids[#ids + 1] = v.id end
table.sort(ids)
eq(table.concat(ids, ","), "2,3,4", "the first one's place taken")
eq(Pen.visitorAt(s, 1).id, 4, "in its cell")
-- A catch frees a cell; the next arrival takes it, nobody pushed out.
Pen.leave(s, 2)
eq(#pen.visitors, 2, "caught: gone")
eq(Pen.update(s, 34, e), 1, "the day's arrival")
eq(Pen.visitorAt(s, 2).id, 5, "in the free cell")
ids = {}
for _, v in ipairs(pen.visitors) do ids[#ids + 1] = v.id end
table.sort(ids)
eq(table.concat(ids, ","), "3,4,5", "the others stay")
-- A week away: only the last three parts of the day count.
eq(Pen.update(s, 34 + 21, e), 3, "a week later: three arrivals")
ids = {}
for _, v in ipairs(pen.visitors) do ids[#ids + 1] = v.id end
table.sort(ids)
eq(table.concat(ids, ","), "6,7,8", "the three newest")
local periods = {}
for _, v in ipairs(pen.visitors) do periods[#periods + 1] = v.period end
table.sort(periods)
eq(table.concat(periods, ","), "53,54,55", "the last three parts of the day")
-- Across the day counter's wrap.
local w = owned()
Pen.update(w, Pen.DAY_WRAP * 3 - 1, e)
eq(Pen.update(w, 0, e), 1, "the counter wraps: one part later")

-- The honey (garden-honey-plan.md): it lasts the next three arrivals.
local h = owned()
Pen.spreadHoney(h, "sweet")
eq(Pen.honey(h).left, 3, "three arrivals")
Pen.update(h, 30, e)
eq(Pen.honey(h).left, 2, "one arrival takes one off")
Pen.update(h, 32, e)
eq(Pen.honey(h), nil, "used up by the third arrival (two came at once)")
eq(Pen.record(h).honey, nil, "and cleared")
-- An old flag or an unknown kind is no honey.
local hb = owned()
Pen.record(hb).honey = true
eq(Pen.honey(hb), nil, "a plain flag is no honey")
check(Pen.spreadHoney(hb, "nope") == nil, "an unknown kind is not spread")
-- A new honey takes the place of the old one.
local hn = owned()
Pen.spreadHoney(hn, "sweet")
Pen.update(hn, 30, e)
Pen.spreadHoney(hn, "baby")
eq(Pen.honey(hn).kind .. Pen.honey(hn).left, "baby3", "replaced, three again")
-- Over many saves the honeyed arrivals are rare about 20% of the time,
-- all three of them.
local hr, n3 = 0, 0
for i = 1, 4000 do
  local hs = owned()
  Pen.spreadHoney(hs, "sweet")
  Pen.update(hs, 32, { tid = i, odds = BASE, reached = r0, baseLevel = 10 })
  for _, v in ipairs(Pen.record(hs).visitors) do
    n3 = n3 + 1
    if v.rare then hr = hr + 1 end
  end
end
eq(n3, 4000, "one arrival each (first visit)")
check(hr > 4000 * 0.16 and hr < 4000 * 0.24, ("the honeyed arrival: about 20%% rare (%d of 4000)"):format(hr))
local hr3, n9 = 0, 0
for i = 1, 2000 do
  local hs = owned()
  Pen.record(hs).last = 29
  Pen.spreadHoney(hs, "sweet")
  Pen.update(hs, 32, { tid = i, odds = BASE, reached = r0, baseLevel = 10 })
  for _, v in ipairs(Pen.record(hs).visitors) do
    n9 = n9 + 1
    if v.rare then hr3 = hr3 + 1 end
  end
end
eq(n9, 6000, "three arrivals each")
check(hr3 > 6000 * 0.17 and hr3 < 6000 * 0.23, ("all three honeyed: about 20%% rare (%d of 6000)"):format(hr3))

-- The group honeys: every rare arrival is of the group, the common ones
-- stay common.
local function groupOf(stages, chosen)
  local set = {}
  for _, st in ipairs(Pen.STAGES) do
    for _, k in ipairs(stages) do
      if st.key == k then
        for _, x in ipairs(Pen.stageList(st, chosen)) do set[x.species .. tostring(x.form)] = true end
      end
    end
  end
  return set
end
for _, honey in ipairs(Pen.HONEYS) do
  if honey.stages then
    local set = groupOf(honey.stages, "CYNDAQUIL")
    local gRares, inGroup = 0, 0
    for i = 1, 3000 do
      local v = Pen.draw(i, { tid = 3, odds = BASE, reached = rAll, chosen = "CYNDAQUIL", baseLevel = 20,
        honey = honey.key })
      if v.rare then
        gRares = gRares + 1
        if set[v.species .. tostring(v.form)] then inGroup = inGroup + 1 end
      end
    end
    eq(inGroup, gRares, honey.key .. ": every rare one of its group")
    check(gRares > 3000 * 0.16 and gRares < 3000 * 0.24, ("%s: rare chance doubled (%d)"):format(honey.key, gRares))
  end
end
-- The Starter Honey: both stages; Kanto's only once reached.
local st = Pen.honeyPool("starter", Pen.reached({ league = true }), "CYNDAQUIL")
local names = {}
for _, x in ipairs(st) do names[#names + 1] = x.species end
eq(table.concat(names, ","), "CHIKORITA,TOTODILE", "the Starter Honey before 4 Kanto badges")
st = Pen.honeyPool("starter", Pen.reached({ league = true, kanto = 4 }), "TOTODILE")
names = {}
for _, x in ipairs(st) do names[#names + 1] = x.species end
eq(table.concat(names, ","), "CHIKORITA,CYNDAQUIL,BULBASAUR,CHARMANDER,SQUIRTLE", "and with them")
-- A group the game lacks: the whole rare pool.
local fall = Pen.draw(1, { tid = 1, odds = { rare = 100, shiny = 512 }, reached = rAll, baseLevel = 20, honey = "baby",
  known = function(id) return id ~= "TOGEPI" and id ~= "PICHU" and id ~= "CLEFFA" and id ~= "IGGLYBUFF"
    and id ~= "SMOOCHUM" and id ~= "ELEKID" and id ~= "MAGBY" and id ~= "TYROGUE" and id ~= "HAPPINY" end })
check(fall and fall.rare, "a group the game lacks: still a rare one, from the whole pool")
-- Offered once the first stage is reached.
check(Pen.honeyOpen(Pen.HONEY_BY_KEY.sweet, {}), "Sweet Honey always")
check(not Pen.honeyOpen(Pen.HONEY_BY_KEY.starter, Pen.reached({ kanto = 4 })), "Starter Honey not before the league")
check(Pen.honeyOpen(Pen.HONEY_BY_KEY.starter, Pen.reached({ league = true })), "Starter Honey with the league")
eq(#Pen.HONEYS, 8, "Sweet Honey and seven group honeys")
-- The sign marks the group's rows.
local signRows = Pen.listRows({ progress = { johto = 8, league = true, kanto = 4 }, honey = "starter" })
local marked = {}
for _, r in ipairs(signRows) do if r.honey then marked[#marked + 1] = r.key end end
eq(table.concat(marked, ","), "league,kanto4", "the sign marks the Starter Honey's rows")
signRows = Pen.listRows({ progress = { johto = 8, league = true }, honey = "starter" })
marked = {}
for _, r in ipairs(signRows) do if r.honey then marked[#marked + 1] = r.key end end
eq(table.concat(marked, ","), "league", "not a stage still locked")

-- ------------------------------------------------------------ the DVs
local function seq(list)
  local i = 0
  return function(nn) i = i + 1 return (list[i] or 0) % nn end
end
local dvs = { hp = 1, attack = 2, defense = 3, speed = 4, specialAttack = 5, specialDefense = 6, abilitySlot = 1,
  shiny = true }
Pen.applyDVs(dvs, { shiny = false }, 3, { "A", "B", "C" }, seq({ 0, 0, 0 }))
eq(dvs.hp * 1 + dvs.attack + dvs.defense, 45, "three perfect DVs (the first three picked)")
eq(dvs.speed, 4, "the others rolled as usual")
eq(dvs.shiny, false, "the shininess is the arrival's")
eq(dvs.abilitySlot, 1, "no hidden ability for a common one")
local perfectCount = 0
local d6 = { hp = 1, attack = 2, defense = 3, speed = 4, specialAttack = 5, specialDefense = 6 }
Pen.applyDVs(d6, { shiny = true, hidden = true }, 6, { "A", "B", "C" })
for _, k in ipairs(Pen.STATS) do if d6[k] == 15 then perfectCount = perfectCount + 1 end end
eq(perfectCount, 6, "six perfect")
eq(d6.shiny, true, "shiny on the map, shiny in battle")
eq(d6.abilitySlot, 3, "Red's and the summit's: the hidden ability")
local dn = {}
Pen.applyDVs(dn, { hidden = true }, 0, { "A", "B" })
eq(dn.abilitySlot, nil, "a species with no hidden ability keeps its own")

-- ------------------------------------------------------------ the scene
local function scene(save, cell, outcome, aborted)
  local ops, shown = {}, {}
  local vm = { showRaw = function(_, t) shown[#shown + 1] = t end }
  local pended
  local out = Pen.scene(vm, function(op)
    ops[#ops + 1] = op
    if op == "startbattle" then vm.battleOutcome = outcome vm.aborted = aborted end
  end, {
    save = save, perfect = 3,
    speciesIndex = function(_id) return 7 end,
    speciesName = function(id) return id end,
    level = function(v) return v.level + 1 end,
    pendForm = function(sp, form) pended = { sp, form } end,
  }, cell)
  return out, table.concat(ops, ","), table.concat(shown, "|"), pended
end
local sc = owned()
Pen.update(sc, 30, e)
local v1 = Pen.visitorAt(sc, 1)
local out, ops, text, pended = scene(sc, 1, "run")
eq(out, "run", "run: it stays")
check(Pen.visitorAt(sc, 1) == v1, "still in the pen")
check(ops:find("cry,closetext,loadwildmon,startbattle,reloadmapafterbattle", 1, true), "the battle's ops: " .. ops)
check(text:find("wants to battle", 1, true), "the line: " .. text)
eq(pended[1], v1.species, "its form named ahead of the battle")
eq(pended[2], v1.form or false, "the plain form when it has none")
out = scene(sc, 1, nil, true)
eq(out, "lost", "a lost battle: it stays")
check(Pen.visitorAt(sc, 1) == v1, "still there")
out, ops = scene(sc, 1, "caught")
eq(out, "caught", "caught")
eq(Pen.visitorAt(sc, 1), nil, "caught: gone")
check(ops:find("disappear", 1, true), "it disappears")
Pen.update(sc, 31, e)
out = scene(sc, 1, "win")
eq(out, "win", "knocked out")
eq(Pen.visitorAt(sc, 1), nil, "knocked out: gone")
out = scene(sc, 3)
eq(out, "gone", "an empty cell")

-- ------------------------------------------------------------ the AGENDA
local Agenda = require("cart.runtime.ui.Agenda")
local ag = owned()
eq(Pen.agendaRow(ag), nil, "nobody in the pen: no row")
Pen.update(ag, 30, e)
Pen.update(ag, 31, e)
eq(Agenda.text(Pen.agendaRow(ag)), "Wild Pokémon: 2 in your garden", "the row")
eq(Pen.agendaRow({}), nil, "no house, no row")

-- ------------------------------------------------------------ the layout
for i, c in ipairs(Pen.CELLS) do
  local IN = Pen.INSIDE
  for x = c[1] - c[3], c[1] + c[3] do
    for y = c[2] - c[4], c[2] + c[4] do
      check(x >= IN.x1 and x <= IN.x2 and y >= IN.y1 and y <= IN.y2, ("home %d's box inside the pen"):format(i))
      check(not (x == 15 and y == 9), ("home %d keeps off the gate's inner cell"):format(i))
      check(not (x == 17 and y == 8), ("home %d keeps off the honey tree's front"):format(i))
    end
  end
end

for key, line in pairs(Pen.TEXT) do
  local filled = line:gsub("%%s", "ABCDEFGHIJ")
  for part in (filled .. "\n"):gmatch("([^\n\v\f]*)[\n\v\f]") do
    check(#part <= 18, ("%s: %q fits"):format(key, part))
  end
end

-- The species are the game's (against the cache when there is one).
local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/pokemon.lua")
if f then
  f:close()
  local P = dofile(root .. "/data/generated/pokemon.lua")
  P = P.pokemon or P
  local function has(id, form)
    local def = P[id]
    if type(def) ~= "table" then return false end
    if not form then return true end
    return type(def.forms) == "table" and def.forms[form] ~= nil
  end
  for _, list in pairs(Pen.COMMON) do
    for _, id in ipairs(list) do check(has(id), id .. " is in Polished 3.2.3") end
  end
  for _, e2 in ipairs(Pen.rarePool(rAll, nil)) do
    check(has(e2.species, e2.form), ("%s %s is in Polished 3.2.3"):format(e2.species, tostring(e2.form or "")))
  end
else
  print("(no cache: the species' checks skipped)")
end

-- ------------------------------------------------------------ the sign (PR 2)
local PenList = require("cart.runtime.ui.PenList")
local seenSet = { SPEAROW = true, TOGEPI = true, ["VULPIX/ALOLAN_FORM"] = true }
local function seenFn(species, form) return seenSet[species .. (form and ("/" .. form) or "")] or false end
local early = Pen.listRows({ progress = { johto = 2 }, chosen = "CYNDAQUIL", seen = seenFn })
eq(#early, 2 + #Pen.STAGES, "the rows: two common ones and one per stage")
eq(early[1].label, "Morning and day", "the first row: morning and day")
eq(early[2].label, "Night", "the second row: night")
eq(#early[1].mons, #Pen.COMMON.MORN, "the morning's common ones")
check(early[1].mons[1].seen and early[1].mons[1].species == "SPEAROW", "Spearow seen")
check(not early[1].mons[2].seen, "Aipom not seen: a silhouette")
check(not early[1].rare and early[3].rare, "the stages are rare, the common ones not")
check(not early[3].locked, "from the start: open")
check(early[3].mons[1].seen, "Togepi seen")
check(early[4].locked and #early[4].mons == 0, "four badges not reached: locked, nobody shown")
local all2 = Pen.listRows({ progress = { johto = 8, kanto = 8, league = true, red = true, summit = true },
  chosen = "CYNDAQUIL", seen = seenFn })
for _, r in ipairs(all2) do check(not r.locked, r.label .. ": open at the end") end
local league
for _, r in ipairs(all2) do if r.key == "league" then league = r end end
eq(#league.mons, 2, "the Elite Four: the two starters not chosen")
check(league.mons[1].species ~= "CYNDAQUIL" and league.mons[2].species ~= "CYNDAQUIL", "not the chosen one")
local red = all2[#all2 - 1]
check(red.hidden and red.mons[1].form == "ALOLAN_FORM" and red.mons[1].seen,
  "Red's: hidden, the Alolan Vulpix seen by its form")
check(not all2[#all2].mons[1].seen, "the summit's Pichu: its form not seen")
eq(Pen.oddsText(owned()), "Rare 10%  Shiny 1/512", "the chances' line")
eq(Pen.oddsText(owned(), { kind = "sweet", left = 3 }), "Rare 20%  Shiny 1/512", "with the honey on the tree")
local sn, tn = PenList.count(early)
eq(sn, 2, "seen: Spearow and Togepi on the open rows")
check(tn > sn, "out of the rows open")
local row, col, off = PenList.step(1, 1, 0, all2, "down")
eq(row, 2, "down a row")
for _ = 1, 6 do row, col, off = PenList.step(row, col, off, all2, "down") end
eq(row, 8, "row 8")
eq(off, 4, "scrolled: rows 5-8 shown")
row, col = PenList.step(row, 9, off, all2, "right")
check(col <= #all2[8].mons, "the column kept within the row")
local out2 = PenList.layout({ rows = early, row = 1, col = 2, offset = 0, names = function(m) return m.species end,
  odds = "Rare 10%  Shiny 1/512" })
local texts, minis, silhouettes = {}, 0, 0
for _, d in ipairs(out2) do
  if d.small then texts[#texts + 1] = d.small end
  if d.call == "mini" then minis = minis + 1; if d.silhouette then silhouettes = silhouettes + 1 end end
end
local joined = table.concat(texts, "|")
check(joined:find("???", 1, true), "the unseen picked one: ???")
check(joined:find("Rare 10%", 1, true), "the chances in the footer")
check(joined:find("4 Johto badges", 1, true) and joined:find("Rare", 1, true), "the locked stage's label, rare")
eq(minis, #early[1].mons + #early[2].mons + #early[3].mons, "a mini per Pokemon on the open rows shown")
check(silhouettes > 0 and silhouettes < minis, "silhouettes for the unseen only")

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
