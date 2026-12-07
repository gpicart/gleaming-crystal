-- Phase 28, PR 4: the weekly cup (cart/runtime/Cup.lua).
--   luajit tests/polished_cart_cup_test.lua
-- With POKEPORT_POLISHED_CACHE set, LITTLE and the foe teams are also
-- checked on Polished's species.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart cup")
local check, eq = S.check, S.eq

local Cup = require("cart.runtime.Cup")

-- ------------------------------------------------------------ the week
eq(Cup.rule(0), "LITTLE", "week 0: LITTLE")
eq(Cup.rule(6), "LITTLE", "the same seven")
eq(Cup.rule(7), "MONOTYPE", "week 1: MONOTYPE")
eq(Cup.rule(14), "INVERSE", "week 2: INVERSE")
eq(Cup.rule(21), "NO_ITEMS", "week 3: NO ITEMS (phase 29)")
eq(Cup.rule(28), "RENTAL", "week 4: RENTAL")
eq(Cup.rule(35), "LITTLE", "and round again")
-- 140 is 20 weeks, so the fold keeps the turn of five rules whole.
for d = 0, 139 do
  check(Cup.rule(d) ~= Cup.rule((d + 7) % 140) or Cup.weekOf(d) == 19, "the rule changes the next week (" .. d .. ")")
end

local rec = Cup.record({})
check(not Cup.entered(rec, 10), "no entry yet")
rec.day = 8
check(Cup.entered(rec, 8), "entered today")
check(Cup.entered(rec, 13), "and the rest of the week")
check(not Cup.entered(rec, 14), "a new week: a new entry")
check(not Cup.entered(rec, 8 + 140), "a week 140 days on is not this one")
rec.day = 139
check(not Cup.entered(rec, 0), "across the fold: another week")

eq(Cup.points(0), 0, "no fight won: no BP")
eq(Cup.points(2), 4, "two fights: 4 BP")
eq(Cup.points(3), 8, "the cup: 8 BP")

-- ------------------------------------------------------------ the rules
local P = {
  BABY = { types = { "NORMAL" }, evolutions = { { method = "EVOLVE_HAPPINESS", into = "MID" } } },
  MID = { types = { "NORMAL", "FLYING" }, evolutions = { { method = "EVOLVE_LEVEL", level = 30, into = "TOP" } } },
  TOP = { types = { "NORMAL", "FLYING" }, evolutions = {} },
  SEED = { types = { "GRASS", "POISON" }, evolutions = { { method = "EVOLVE_LEVEL", level = 16, into = "BUD" } } },
  BUD = { types = { "GRASS", "POISON" }, evolutions = {} },
  ROCK = { types = { "ROCK", "GROUND" }, evolutions = {} },
  PEBBLE = { types = { "ROCK" }, evolutions = { { method = "EVOLVE_LEVEL", level = 25, into = "BOULDER" } } },
  BOULDER = { types = { "ROCK" }, evolutions = {} },
  FIN = { types = { "WATER" }, evolutions = { { method = "EVOLVE_LEVEL", level = 20, into = "FINS" } } },
  FINS = { types = { "WATER" }, evolutions = {} },
  DROP = { types = { "WATER", "ICE" }, evolutions = { { method = "EVOLVE_LEVEL", level = 30, into = "SPLASH" } } },
  SPLASH = { types = { "WATER", "ICE" }, evolutions = {} },
  EEL = { types = { "WATER", "ELECTRIC" }, evolutions = {} },
}
check(Cup.little(P, "BABY"), "a baby is LITTLE")
check(not Cup.little(P, "MID"), "its evolution is not, even from a baby")
check(Cup.little(P, "SEED"), "a first stage that evolves")
check(not Cup.little(P, "ROCK"), "one that cannot evolve is not")
local function mons(...)
  local out = {}
  for i, id in ipairs({ ... }) do out[i] = { species = id } end
  return out
end
check(Cup.check("LITTLE", mons("BABY", "SEED", "FIN"), P), "LITTLE: three first stages")
local ok, why = Cup.check("LITTLE", mons("BABY", "BUD", "FIN"), P)
check(not ok and why == Cup.TEXT.refuseLittle, "LITTLE refuses an evolved one")
ok, why = Cup.check("LITTLE", { { species = "BABY" }, { species = "SEED", isEgg = true }, { species = "FIN" } }, P)
check(not ok and why == Cup.TEXT.refuseEgg, "an egg is refused")
local shared
ok, why, shared = Cup.check("MONOTYPE", mons("FIN", "DROP", "EEL"), P)
check(ok and #shared == 1 and shared[1] == "WATER", "MONOTYPE: three Water")
ok, why = Cup.check("MONOTYPE", mons("FIN", "ROCK", "EEL"), P)
check(not ok and why == Cup.TEXT.refuseMono, "MONOTYPE refuses three with no shared type")
ok, why, shared = Cup.check("MONOTYPE", mons("MID", "TOP", "TOP"), P)
eq(table.concat(shared, ","), "FLYING,NORMAL", "two shared types, both kept")
check(Cup.check("INVERSE", mons("TOP", "BUD", "EEL"), P), "INVERSE: anything")

-- ------------------------------------------------------------ the foes
local pool = { "BABY", "SEED", "ROCK", "PEBBLE", "FIN", "DROP", "EEL" }
local team = Cup.foeTeam("LITTLE", { pokemon = P, pool = pool, seed = 5 })
eq(#team, 3, "LITTLE: three foes")
for _, m in ipairs(team) do
  check(Cup.little(P, m.species), "LITTLE's foe " .. m.species .. " is little")
  eq(m.level, 50, "at level 50")
end
local env = { pokemon = P, pool = pool, seed = 9, avoid = { "NORMAL" } }
team = Cup.foeTeam("MONOTYPE", env)
eq(#team, 3, "MONOTYPE: three foes")
eq(env.type, "WATER", "of the only type with three, not the player's")
for _, m in ipairs(team) do
  local has = false
  for _, t in ipairs(Cup.typesOf(P, m.species)) do if t == env.type then has = true end end
  check(has, m.species .. " is " .. env.type)
end
env = { pokemon = P, pool = pool, seed = 9, avoid = { "WATER" } }
team = Cup.foeTeam("MONOTYPE", env)
check(env.type ~= "WATER", "never the player's type")
team = Cup.foeTeam("INVERSE", { pokemon = P, pool = pool, seed = 3 })
eq(#team, 3, "INVERSE: three foes")
for _, m in ipairs(team) do check(m.species ~= "FIN" and m.species ~= "PEBBLE", "evolved by 50: " .. m.species) end
local again = Cup.foeTeam("INVERSE", { pokemon = P, pool = pool, seed = 3 })
eq(again[1].species .. again[2].species, team[1].species .. team[2].species, "the same seed, the same team")

-- ------------------------------------------------------------ the scene
local function scene(day, opts)
  opts = opts or {}
  local said, fights = {}, 0
  local save = opts.save or { party = { { species = "BABY" }, { species = "SEED" }, { species = "FIN" },
    { species = "TOP" } }, playerName = "GOLD" }
  local vm = { showRaw = function(_, t) said[#said + 1] = t end }
  local given = {}
  local result, wins = Cup.scene({
    save = save, day = day, vm = vm, run = function() end, pokemon = P, pool = pool,
    yesNo = function() return opts.no ~= true end,
    pick = function() return opts.slots or { 1, 2, 3 } end,
    entrant = function(m) return m end,
    dress = function(t) return t end,
    trainer = function(n) return { n = n } end,
    fight = function(_, _, tr)
      fights = fights + 1
      if opts.inverse ~= nil then opts.inverse[#opts.inverse + 1] = Cup.state.inverse end
      return (opts.lose and tr.n == opts.lose) and "lose" or "win"
    end,
    giveItem = function(item) given[#given + 1] = item; return "BOTTLE CAP" end,
  })
  return result, wins, save, said, fights, given
end

local r, wins, save, said, fights, given = scene(0, { no = true })
eq(r, "later", "NO: come back later")
check(not Cup.entered(Cup.record(save), 0), "and the week's entry is not spent")
r, wins, save, said = scene(0, { slots = { 1, 2, 4 } })
eq(r, "refused", "LITTLE refuses TOP")
check(said[#said] == Cup.TEXT.refuseLittle, "and says why")
check(not Cup.entered(Cup.record(save), 0), "a refusal spends nothing")
r, wins, save, said, fights, given = scene(0)
eq(r, "won", "three wins: the cup")
eq(fights, 3, "three fights")
eq(save.cartBattlePoints, 8, "8 BP")
eq(Cup.record(save).wins, 1, "a cup won")
eq(#given, 1, "the first LITTLE cup: a Gold Bottle Cap")
eq(given[1], "GOLD_BOTTLE_CAP", "the prize (phase 30)")
r = Cup.scene({ save = save, day = 3, vm = { showRaw = function() end }, run = function() end })
eq(r, "done", "the same week: done")
-- The next LITTLE cup: every cup won gives one (phase 30).
local s2 = save
r, wins, save, said, fights, given = scene(35, { save = s2 })
eq(r, "won", "LITTLE again five weeks on")
eq(#given, 1, "a gold cap again for the same rule")
eq(Cup.recordsValue(save), "2", "CUPS: 2")
eq(save.cartBattlePoints, 16, "8 BP more")
-- A loss in the second fight.
r, wins, save, said, fights, given = scene(0, { lose = 2 })
eq(r, "lost", "a loss")
eq(wins, 1, "one fight won")
eq(fights, 2, "no third fight")
eq(save.cartBattlePoints, 2, "2 BP for the one")
eq(Cup.record(save).wins, 0, "no cup")
check(Cup.entered(Cup.record(save), 0), "the week spent")
-- INVERSE turns the chart on for its fights only.
local flags = {}
save = { party = { { species = "TOP" }, { species = "ROCK" }, { species = "EEL" } } }
r = scene(14, { save = save, inverse = flags })
eq(r, "won", "INVERSE won")
eq(table.concat({ tostring(flags[1]), tostring(flags[2]), tostring(flags[3]) }, ","), "true,true,true",
  "the chart inverse in each fight")
check(not Cup.state.inverse, "and off after")

-- ------------------------------------------------------------ phase 29

-- The turn across the update: a save with a cup record keeps its week.
do
  local old = { gleamingCup = { wins = 3, first = { LITTLE = true, INVERSE = true } } }
  eq(Cup.ruleFor(old, 22), "LITTLE", "an old save's week 3 stays LITTLE (phase 28's turn)")
  eq(Cup.ruleFor(old, 27), "LITTLE", "the whole week")
  eq(Cup.ruleFor(old, 28), "RENTAL", "the week after: the five-rule turn")
  eq(Cup.ruleFor(old, 22 + 140), "NO_ITEMS", "twenty weeks on, the five-rule turn too")
  local rec2 = Cup.record(old)
  eq(rec2.byRule.LITTLE, 1, "the old cups: one under LITTLE")
  eq(rec2.byRule.INVERSE, 1, "one under INVERSE")
  eq(rec2.earlier, 1, "and the one it cannot tell, earlier")
  local new = {}
  eq(Cup.ruleFor(new, 22), "NO_ITEMS", "a save with no record starts on the five-rule turn")
  eq(#Cup.TEXT.agenda:format(Cup.NAMES.NO_ITEMS) <= 18 and 1 or 0, 1, "the AGENDA row fits")
end

-- NO ITEMS: nobody holds anything, said once.
do
  local saw = {}
  local save5 = { party = { { species = "TOP", item = "LEFTOVERS" }, { species = "ROCK" }, { species = "EEL" } } }
  local said4 = {}
  local r6 = Cup.scene({
    save = save5, day = 21, vm = { showRaw = function(_, t) said4[#said4 + 1] = t end }, run = function() end,
    pokemon = P, pool = pool, yesNo = function() return true end, pick = function() return { 1, 2, 3 } end,
    entrant = function(m) local c = {} for k, v in pairs(m) do c[k] = v end return c end,
    dress = function(t) for _, m in ipairs(t) do m.item = "SITRUS_BERRY" end return t end,
    trainer = function(n) return { n = n } end,
    fight = function(mine, foes)
      for _, m in ipairs(mine) do saw[#saw + 1] = m.item or "-" end
      for _, m in ipairs(foes) do saw[#saw + 1] = m.item or "-" end
      return "win"
    end,
    giveItem = function() return "BOTTLE CAP" end,
  })
  eq(r6, "won", "NO ITEMS won")
  eq(table.concat(saw, ""):gsub("%-", ""), "", "no item on either side in any fight")
  eq(save5.party[1].item, "LEFTOVERS", "the party keeps its item")
  local told = false
  for _, t in ipairs(said4) do if t == Cup.TEXT.stripped then told = true end end
  check(told, "the steward says so")
  eq(Cup.record(save5).byRule.NO_ITEMS, 1, "a NO ITEMS cup counted")
end

-- RENTAL: six offered, three picked, the party unused.
do
  local six = Cup.rentalTeam({ pokemon = P, pool = pool, seed = 4 })
  eq(#six, 6, "six rentals")
  local seen = {}
  for _, m in ipairs(six) do
    check(not seen[m.species], "no two the same: " .. m.species)
    seen[m.species] = true
    eq(m.level, 50, "at level 50")
  end
  local offered, used = nil, {}
  local save4 = { party = { { species = "BABY" } } }
  local r5 = Cup.scene({
    save = save4, day = 28, vm = { showRaw = function() end }, run = function() end,
    pokemon = P, pool = pool, yesNo = function() return true end,
    pick = function() error("the party is not picked from") end,
    pickFrom = function(list) offered = list return { 2, 4, 6 } end,
    entrant = function(m) return m end, dress = function(t) return t end,
    trainer = function(n) return { n = n } end,
    fight = function(mine) used = mine return "win" end,
    giveItem = function() return "BOTTLE CAP" end,
  })
  eq(r5, "won", "RENTAL won")
  eq(#offered, 6, "six offered")
  eq(used[1].species .. used[2].species .. used[3].species,
    offered[2].species .. offered[4].species .. offered[6].species, "the three picked fight")
  local back = Cup.scene({
    save = { party = {} }, day = 28, vm = { showRaw = function() end }, run = function() end,
    pokemon = P, pool = pool, yesNo = function() return true end, pickFrom = function() return nil end,
    dress = function(t) return t end,
  })
  eq(back, "later", "B on the rentals: come back later, nothing spent")
end

-- RESULTS from the menu, and the rivals' final.
do
  local Rivals = require("cart.runtime.Rivals")
  local function rivalEntry(key)
    local r4 = Rivals.byKey(key)
    local own = {}
    for _, m in ipairs(r4.battles[#r4.battles].party) do own[#own + 1] = m.species end
    return { own = { "FIN", "DROP", "EEL" }, name = r4.trainerName, before = Cup.RIVAL_LINES[key].before,
      trainer = { cupRival = key } }
  end
  local function run(save3, day, opts)
    opts = opts or {}
    local trainers, said3 = {}, {}
    local r3 = Cup.scene({
      save = save3, day = day, vm = { showRaw = function(_, t) said3[#said3 + 1] = t end }, run = function() end,
      pokemon = P, pool = pool, menu = function() return opts.choice or 1 end,
      pick = function() return { 1, 2, 3 } end, pickFrom = function() return { 1, 2, 3 } end,
      entrant = function(m) return m end, dress = function(t) return t end,
      trainer = function(n) return { n = n } end, rival = rivalEntry,
      fight = function(_, foes, tr) trainers[#trainers + 1] = { tr = tr, foes = foes }
        return (opts.lose and #trainers == opts.lose) and "lose" or "win" end,
      giveItem = function() return "BOTTLE CAP" end,
    })
    return r3, trainers, said3
  end
  local function party() return { party = { { species = "TOP" }, { species = "ROCK" }, { species = "EEL" } } } end
  local save2 = party()
  local r2, tr = run(save2, 14)
  eq(r2, "won", "an even week")
  check(tr[3].tr.cupRival == nil, "no rival before both last battles")
  save2 = party()
  for _, key in ipairs({ "cap", "laser" }) do
    local rv = Rivals.byKey(key)
    Rivals.setWon(save2, rv, #rv.battles)
  end
  r2, tr = run(save2, 14)
  check(tr[3].tr.cupRival == nil, "both won, an even week: no rival")
  r2, tr = run(save2, 21 + 70)
  eq(r2, "won", "a rival week won")
  eq(tr[3].tr.cupRival, "cap", "Cap waits in the final first")
  check(tr[1].tr.cupRival == nil and tr[2].tr.cupRival == nil, "only in the final")
  eq(Cup.record(save2).rivalWins.cap, 1, "a final won against Cap")
  eq(Cup.record(save2).rivalNext, "laser", "Laser's turn next")
  r2, tr = run(save2, 119, { lose = 3 })
  eq(r2, "lost", "lost to him")
  eq(tr[3].tr.cupRival, "laser", "Laser in the next rival final")
  eq(Cup.record(save2).rivalNext, "cap", "Cap's turn again, won or lost")
  local said2
  r2, tr, said2 = run(save2, 120, { choice = 2 })
  eq(r2, "done", "the week is done")
  r2, tr, said2 = run(save2, 126, { choice = 2 })
  eq(r2, "results", "RESULTS")
  local text = said2[#said2]
  check(text:find("NO ITEMS 1", 1, true), "a line per rule: " .. text)
  check(text:find("VS Cap: 1", 1, true), "the final won against Cap")
  check(not text:find("Laser", 1, true), "none against Laser yet")
  eq(Cup.resultLines(Cup.record({}), {})[1], Cup.TEXT.noResults, "a new save: no cups yet")
  -- The rival's team obeys the week's rule.
  local env2 = { pokemon = P, pool = pool, seed = 3, own = { "TOP", "BUD", "SPLASH" }, avoid = { "WATER" } }
  local t = Cup.rivalTeam("LITTLE", env2)
  eq(#t, 3, "LITTLE: three")
  for _, m in ipairs(t) do check(Cup.little(P, m.species), "LITTLE: " .. m.species) end
  check(t[1].species == "BABY" and t[2].species == "SEED", "his own first stages first")
  env2 = { pokemon = P, pool = pool, seed = 3, own = { "TOP", "FINS", "EEL" }, avoid = { "NORMAL" } }
  t = Cup.rivalTeam("MONOTYPE", env2)
  eq(#t, 3, "MONOTYPE: three")
  check(#Cup.shared(P, { t[1].species, t[2].species, t[3].species }) > 0, "sharing a type")
  eq(env2.type, "WATER", "the type most of his share, not the player's")
  check(t[1].species == "FINS" and t[2].species == "EEL", "his own of that type first")
  t = Cup.rivalTeam("NO_ITEMS", { pokemon = P, pool = pool, seed = 3, own = { "TOP", "BUD", "SPLASH" } })
  eq(t[1].species .. t[2].species .. t[3].species, "TOPBUDSPLASH", "elsewhere his own three")
end

-- Every line the steward and the rivals say fits.
do
  local Rivals = require("cart.runtime.Rivals")
  for k, text in pairs(Cup.TEXT) do
    local errs = Rivals.lineErrors((text:gsub("%%[sd]", "12")))
    eq(#errs, 0, "the steward's " .. k .. " fits (" .. tostring(errs[1]) .. ")")
  end
  for key, set in pairs(Cup.RIVAL_LINES) do
    for which, text in pairs(set) do
      eq(#Rivals.lineErrors(text), 0, key .. "'s " .. which .. " fits")
    end
  end
end

-- The AGENDA: the week's rule until entered.
local DailyObjects = require("cart.runtime.DailyObjects")
local hof = DailyObjects.hofEntered
DailyObjects.hofEntered = function() return true end
eq(require("cart.runtime.ui.Agenda").text(Cup.agendaRows({}, 7)[1]), "Weekly Cup: Monotype rules", "the AGENDA names the rule")
eq(#Cup.agendaRows({ gleamingCup = { day = 7 } }, 8), 0, "and drops it once entered")
eq(#Cup.agendaRows({ gleamingOptions = { extras = false } }, 7), 0, "nothing with EXTRAS Off")
check(not Cup.open({ gleamingOptions = { extras = false } }), "no cup with EXTRAS Off")
DailyObjects.hofEntered = function() return false end
eq(#Cup.agendaRows({}, 7), 0, "nothing before the Hall of Fame")
DailyObjects.hofEntered = hof
for _, rule in ipairs(Cup.RULES) do
  check(#Cup.TEXT.agenda:format(Cup.NAMES[rule]) <= 18, "the AGENDA row fits: " .. rule)
end

-- RECORDS 2's CUPS.
local Counters = require("cart.runtime.Counters")
eq(Counters.value({ gleamingCup = { wins = 4 } }, "cups"), "4", "CUPS on RECORDS 2")
eq(Counters.value({}, "cups"), "0", "0 on a new save")

-- On Polished's species.
local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/pokemon.lua")
if f then
  f:close()
  local PP = dofile(root .. "/data/generated/pokemon.lua")
  check(Cup.little(PP, "PICHU"), "Pichu is LITTLE")
  check(not Cup.little(PP, "PIKACHU"), "Pikachu is not (it evolved from Pichu)")
  check(Cup.little(PP, "BULBASAUR"), "Bulbasaur is")
  check(not Cup.little(PP, "IVYSAUR"), "Ivysaur is not")
  check(not Cup.little(PP, "TAUROS"), "Tauros is not (it cannot evolve)")
  local base = {}
  for id, def in pairs(PP) do
    if type(def) == "table" and def.evolutions then base[#base + 1] = id end
  end
  table.sort(base)
  local Rivals = require("cart.runtime.Rivals")
  for _, key in ipairs({ "cap", "laser" }) do
    local rv = Rivals.byKey(key)
    local own = {}
    for _, m in ipairs(rv.battles[#rv.battles].party) do own[#own + 1] = m.species end
    for _, rule in ipairs(Cup.RULES) do
      for seed = 1, 10 do
        local e = { pokemon = PP, pool = base, seed = seed, own = own, avoid = { "WATER" } }
        local t = Cup.rivalTeam(rule, e)
        check(#t == 3, ("%s under %s: three (seed %d)"):format(key, rule, seed))
        local mons2 = {}
        for i, m in ipairs(t) do mons2[i] = { species = m.species } end
        if rule == "LITTLE" or rule == "MONOTYPE" then
          check(Cup.check(rule, mons2, PP), ("%s under %s: a legal team (seed %d)"):format(key, rule, seed))
        end
        if rule == "MONOTYPE" then check(e.type ~= "WATER", key .. ": not the player's type") end
      end
    end
  end
  for seed = 1, 10 do
    local six = Cup.rentalTeam({ pokemon = PP, pool = base, seed = seed })
    check(#six == 6, "six rentals on Polished's species (seed " .. seed .. ")")
  end
  for _, rule in ipairs(Cup.RULES) do
    for seed = 1, 20 do
      local e = { pokemon = PP, pool = base, seed = seed, avoid = { "WATER" } }
      local t = Cup.foeTeam(rule, e)
      check(#t == 3, rule .. " has three foes (seed " .. seed .. ")")
      if rule == "MONOTYPE" then check(e.type and e.type ~= "WATER", "a type, not the player's") end
    end
  end
end

S.finish()
