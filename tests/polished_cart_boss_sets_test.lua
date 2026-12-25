-- The bosses' own teams on Hard and Ultra (cart/runtime/battle/challenge/
-- BossSets.lua and bosssets/, docs/dev/boss-sets-plan.md).  Without a
-- cache: the build on synthetic parties and the shape of every team.  With
-- POKEPORT_POLISHED_CACHE: every team against the ROM (the trainer, its
-- size and levels, legal moves and abilities, the early limits, the items,
-- the icons, the leaders' types).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local BossSets = require("cart.runtime.battle.challenge.BossSets")
local Bosses = require("cart.runtime.battle.challenge.Bosses")
local Challenge = require("cart.runtime.battle.challenge.Challenge")
local Items = require("cart.runtime.battle.challenge.Items")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local NATURES = {}
for _, n in ipairs({ "HARDY", "LONELY", "BRAVE", "ADAMANT", "NAUGHTY", "BOLD", "DOCILE", "RELAXED", "IMPISH", "LAX",
  "TIMID", "HASTY", "SERIOUS", "JOLLY", "NAIVE", "MODEST", "MILD", "QUIET", "BASHFUL", "RASH", "CALM", "GENTLE",
  "SASSY", "CAREFUL", "QUIRKY" }) do NATURES[n] = true end

-- ------------------------------------------------------------ the build
do
  local saved = BossSets.TEAMS.TEST1
  BossSets.TEAMS.TEST1 = {
    badges = 3, plan = "a test",
    { "NATU", item = "ORAN_BERRY", ability = "MAGIC_BOUNCE", nature = "TIMID", moves = { "PECK", "LEER" } },
    { "MURKROW", add = 1, item = "BLACKGLASSES", ability = "PRANKSTER", nature = "NAUGHTY", moves = { "PURSUIT" } },
    { "XATU", item = "WISE_GLASSES", ability = "SYNCHRONIZE", nature = "MODEST", moves = { "PSYCHIC_M" },
      was = "HOOTHOOT", why = "a test" },
    { "GLIGAR", add = 2, item = "ORAN_BERRY", nature = "IMPISH", moves = { "BULLDOZE" } },
    { "PIDGEOTTO", item = "SHARP_BEAK", ability = "BIG_PECKS", nature = "JOLLY", moves = { "AERIAL_ACE" } },
  }
  local abilities = { NATU = { "SYNCHRONIZE", "EARLY_BIRD", "MAGIC_BOUNCE" }, XATU = { "SYNCHRONIZE", "EARLY_BIRD",
    "MAGIC_BOUNCE" }, MURKROW = { "INSOMNIA", "SUPER_LUCK", "PRANKSTER" }, PIDGEOTTO = { "KEEN_EYE", "TANGLED_FEET",
    "BIG_PECKS" }, PIDGEOT = { "KEEN_EYE", "TANGLED_FEET", "BIG_PECKS" } }
  local data = { moves = { PECK = { pp = 35 }, LEER = { pp = 30 }, PURSUIT = { pp = 20 }, PSYCHIC_M = { pp = 10 },
    BULLDOZE = { pp = 20 }, AERIAL_ACE = { pp = 20 } }, pokemon = {} }
  local function party(levels)
    local out = {}
    for i, sp in ipairs({ "NATU", "HOOTHOOT", "PIDGEOTTO" }) do
      out[i] = { species = sp, level = levels and levels[i] or (9 + i), dvs = { nature = "HARDY", abilitySlot = 1 },
        moves = { { id = "TACKLE" } }, cartRow = i }
    end
    return out
  end
  local built = {}
  local function env(difficulty, extra)
    local e = { difficulty = difficulty, johtoBadges = 3, badges = 3, data = data,
      newMon = function(species, level) return { species = species, level = level, dvs = {}, moves = {} } end,
      rebuild = function(mon, species) built[#built + 1] = mon.species .. ">" .. species mon.species = species end,
      abilitiesOf = function(mon) return abilities[mon.species] end,
      restat = function(mon) mon.restated = true end }
    for k, v in pairs(extra or {}) do e[k] = v end
    return e
  end
  local entry = { class = { id = "FALKNER", index = 5 }, member = 9, trainer = { id = "TEST1" } }
  local p = party()
  eq(BossSets.build(entry, p, env("hard")), 5, "Hard at three badges: the ROM's three and both added")
  local names = {}
  for _, m in ipairs(p) do names[#names + 1] = m.species .. ":" .. m.level end
  eq(table.concat(names, " "), "NATU:10 MURKROW:10 XATU:11 GLIGAR:11 PIDGEOTTO:12", "battle order, the added at"
    .. " the team's levels")
  eq(p[3].moves[1].id, "PSYCHIC_M", "a row's moves")
  eq(p[3].moves[1].pp, 10, "with their PP")
  eq(#p[1].moves, 2, "only the row's moves")
  eq(p[3].item, "WISE_GLASSES", "the row's item")
  eq(p[1].dvs.nature, "TIMID", "the row's nature")
  eq(p[1].dvs.abilitySlot, 3, "the row's ability, by its slot")
  eq(p[5].dvs.abilitySlot, 3, "Big Pecks is Pidgeotto's third")
  eq(p[3].cartRow, 2, "a ROM row keeps its row")
  check(p[2].cartBossExtra and not p[3].cartBossExtra, "the added ones marked")
  check(p[1].restated and p[2].restated, "stats again")
  eq(built[1], "HOOTHOOT>XATU", "a changed species rebuilt")
  check(p[3].cartScaledEvolved == nil, "a written species is not an evolution")

  p = party()
  BossSets.build(entry, p, env("hard", { johtoBadges = 1 }))
  eq(#p, 4, "Hard at one Johto badge: one added")
  eq(p[2].species, "MURKROW", "the first added one")
  p = party()
  BossSets.build(entry, p, env("ultra", { johtoBadges = 0 }))
  eq(#p, 5, "Ultra: every added slot (six at most)")
  p = party()
  eq(BossSets.build(entry, p, env("hard", { johtoBadges = 0 })), 3, "Hard, no badge: the ROM's size")

  -- `order`: ours fight in another order than the ROM's; each takes the
  -- level of the row it names, and the last of ours is the ace.
  BossSets.TEAMS.TEST1.order = { 2, 3, 1 }
  p = party({ 14, 10, 11 })
  BossSets.build(entry, p, env("hard", { johtoBadges = 1 }))
  names = {}
  for _, m in ipairs(p) do names[#names + 1] = m.species .. ":" .. m.level end
  eq(table.concat(names, " "), "NATU:10 MURKROW:10 XATU:11 PIDGEOTTO:14", "order: the ROM rows 2, 3 and 1")
  BossSets.TEAMS.TEST1.order = nil

  -- LEVEL SCALING: a written species is final, but 8 levels or more over
  -- its own level and past an evolution it evolves.
  local evolveCalls = 0
  local function evolve(species, level)
    evolveCalls = evolveCalls + 1
    if species == "PIDGEOTTO" and level >= 36 then return "PIDGEOT" end
    return species
  end
  p = party({ 20, 21, 22 })
  for i, m in ipairs(p) do m.cartRaisedFrom = 9 + i end
  BossSets.build(entry, p, env("hard", { johtoBadges = 0, evolve = evolve }))
  eq(p[3].species, "PIDGEOTTO", "raised 10 but not past 36: still a Pidgeotto")
  eq(p[3].moves[1].id, "AERIAL_ACE", "with its row's moves")
  p = party({ 40, 41, 43 })
  for i, m in ipairs(p) do m.cartRaisedFrom = 9 + i end
  data.pokemon.PIDGEOT = { types = { "NORMAL", "FLYING" }, baseStats = { hp = 83, attack = 80, defense = 75,
    speed = 101, specialAttack = 70, specialDefense = 70 }, levelMoves = { { level = 1, move = "AERIAL_ACE" } } }
  BossSets.build(entry, p, env("hard", { johtoBadges = 0, evolve = evolve }))
  eq(p[3].species, "PIDGEOT", "raised 31 and past 36: Pidgeot")
  eq(p[3].cartScaledEvolved, "PIDGEOTTO", "marked as evolved")
  eq(p[3].dvs.abilitySlot, 3, "the same ability")
  p = party({ 15, 16, 17 })
  for i, m in ipairs(p) do m.cartRaisedFrom = 9 + i end
  evolveCalls = 0
  BossSets.build(entry, p, env("hard", { johtoBadges = 0, evolve = evolve }))
  eq(evolveCalls, 0, "raised 5: no evolution asked")

  -- A signature form never evolves (gpicart's playtest, 2026-12-03: Yellow's
  -- Chuchu raised with her team came out a Raichu).
  do
    local Scaling = require("cart.runtime.battle.Scaling")
    local pk = { PIKACHU = { evolutions = { { method = "EVOLVE_ITEM", item = "THUNDERSTONE", into = "RAICHU" } } },
      RAICHU = {} }
    local forms = {}
    local function scaled(species, level, form)
      forms[#forms + 1] = tostring(form)
      return Scaling.evolve(pk, species, level, level, { trainer = true, form = form })
    end
    local savedT2 = BossSets.TEAMS.TEST2
    BossSets.TEAMS.TEST2 = { badges = 4, plan = "a test",
      { "PIKACHU", form = "PIKACHU_YELLOW_FORM", item = "LIGHT_BALL", moves = { "SURF" } },
      { "PIKACHU", moves = { "SURF" } } }
    data.moves.SURF = { pp = 15 }
    local set = {}
    local function pparty()
      return { { species = "PIKACHU", level = 50, cartRaisedFrom = 28, dvs = {}, moves = {} },
        { species = "PIKACHU", level = 50, cartRaisedFrom = 28, dvs = { form = "PIKACHU_SURF_FORM" }, moves = {} } }
    end
    local q = pparty()
    BossSets.build({ class = { id = "YELLOW" }, trainer = { id = "TEST2" } }, q, env("normal",
      { evolve = scaled, setForm = function(mon, form) set[#set + 1] = form mon.form = form end }))
    eq(table.concat(forms, " "), "PIKACHU_YELLOW_FORM PIKACHU_SURF_FORM", "the row's form, else the mon's, asked")
    eq(q[1].species .. " " .. q[2].species, "PIKACHU PIKACHU", "raised 22: both stay Pikachu")
    eq(q[1].form, "PIKACHU_YELLOW_FORM", "the row's form set")
    check(q[1].cartScaledEvolved == nil, "  not marked evolved")
    forms = {}
    q = pparty()
    q[2].dvs.form = nil
    BossSets.build({ class = { id = "YELLOW" }, trainer = { id = "TEST2" } }, q, env("normal", { evolve = scaled }))
    eq(q[2].species, "RAICHU", "a plain Pikachu raised past 30 evolves")
    BossSets.TEAMS.TEST2 = savedT2
  end
  -- The signature Pikachu of the written teams carry their form.
  for id, form in pairs({ RED1 = "PIKACHU_RED_FORM", YELLOW1 = "PIKACHU_YELLOW_FORM", YELLOW2 = "PIKACHU_YELLOW_FORM",
      SPARK_T1 = "PIKACHU_SPARK_FORM", VICTOR1 = "PIKACHU_SURF_FORM" }) do
    local found
    for _, row in ipairs(BossSets.TEAMS[id] or {}) do if row[1] == "PIKACHU" then found = row.form end end
    eq(found, form, id .. "'s Pikachu: its form")
  end

  -- Red's six (gpicart, 2026-12-04): the three Kanto starters, written on
  -- Hard and Ultra as on every DIFFICULTY's rows (battle/BossEdits.lua).
  do
    local species = {}
    for i, row in ipairs(BossSets.TEAMS.RED1 or {}) do species[i] = row[1] end
    eq(table.concat(species, " "), "PIKACHU ESPEON SNORLAX VENUSAUR BLASTOISE CHARIZARD", "RED1: Red's six")
  end

  -- Not ours to write.
  BossSets.TEAMS.TEST1.strict = true
  p = party()
  p[1].species = "MEOWTH"
  eq(BossSets.build(entry, p, env("hard")), nil, "strict: rows other than the team's (EXTRAS Off): left alone")
  eq(p[1].species, "MEOWTH", "untouched")
  p = party()
  eq(BossSets.build(entry, p, env("hard")), 5, "strict: the rows it expects (`was` too) are written")
  BossSets.TEAMS.TEST1.strict = nil
  p = party()
  p[2].cartRandomized = true
  eq(BossSets.build(entry, p, env("hard")), nil, "a randomized team: left alone")
  eq(p[2].species, "HOOTHOOT", "untouched")
  p = party()
  p[3] = nil
  eq(BossSets.build(entry, p, env("hard")), nil, "the ROM's rows not as the table expects: left alone")
  eq(BossSets.build({ trainer = { id = "YOUNGSTER1" } }, party(), env("hard")), nil, "no team, nothing")

  -- Through Challenge: Hard writes it, Normal never.
  p = party()
  eq(Challenge.trainerParty(entry, p, { settings = { difficulty = "hard" }, badges = 3, johtoBadges = 3, data = data,
    newMon = function(species, level) return { species = species, level = level, dvs = {}, moves = {} } end,
    rebuild = function(mon, species) mon.species = species end,
    abilitiesOf = function(mon) return abilities[mon.species] end }), "boss", "Challenge: the boss step")
  eq(#p, 5, "Challenge: the written team")
  eq(p[1].item, "ORAN_BERRY", "Challenge: our item, not a table's")
  p = party()
  Challenge.trainerParty(entry, p, { settings = { difficulty = "normal" }, badges = 3, data = data })
  eq(p[2].species, "HOOTHOOT", "Normal: Polished's team")
  BossSets.TEAMS.TEST1 = saved
end

-- The early cap reads the effective badges: the team's, the player's, the
-- ace's level's; `up` swaps a move for the strongest that fits.
do
  eq(BossSets.powerCap(0), 60, "cap: 60 before Whitney")
  eq(BossSets.powerCap(1), 60, "cap: 60 at Bugsy")
  eq(BossSets.powerCap(2), 65, "cap: 65 at Whitney")
  eq(BossSets.powerCap(3), 80, "cap: 80 at Morty")
  eq(BossSets.powerCap(4), nil, "cap: none from Chuck")
  eq(BossSets.effectiveBadges({ badges = 1 }, 1, 19), 1, "Bugsy at his level: one badge")
  eq(BossSets.effectiveBadges({ badges = 1 }, 1, 27), 3, "Bugsy at Morty's level: three")
  eq(BossSets.effectiveBadges({ badges = 0 }, 4, 15), 4, "the player's own badges count")
  eq(BossSets.badgeLevel(3), 26, "Morty's level")
  local data = { moves = { A = { power = 40 }, B = { power = 65 }, C = { power = 90 } } }
  local row = { moves = { "A", "X" }, up = { A = { "B", "C" } } }
  eq(table.concat(BossSets.movesUnder(row, 60, data), ","), "A,X", "under 60: no swap")
  eq(table.concat(BossSets.movesUnder(row, 65, data), ","), "B,X", "under 65: the first")
  eq(table.concat(BossSets.movesUnder(row, nil, data), ","), "C,X", "no cap: the strongest")
end

-- ------------------------------------------------------------ the shape
local teams = 0
for id, team in pairs(BossSets.TEAMS) do
  teams = teams + 1
  check(type(team.plan) == "string" and #team.plan > 20, id .. ": a game plan")
  check(type(team.badges) == "number", id .. ": its badges")
  check(#team <= Bosses.MAX + 0 and #team >= 1, id .. ": one to six rows (" .. #team .. ")")
  local adds, used, evasion = {}, {}, 0
  for i, row in ipairs(team) do
    local where = ("%s %d %s"):format(id, i, tostring(row[1]))
    check(type(row[1]) == "string", where .. ": a species")
    check(type(row.moves) == "table" and (#row.moves == 4 or row[1] == "DITTO"), where .. ": four moves"
      .. " (Ditto: Transform)")
    local seen, evades = {}, false
    for _, m in ipairs(row.moves or {}) do
      check(not seen[m], where .. ": no move twice (" .. m .. ")")
      seen[m] = true
      check(not (BossSets.OUT_MOVES[m] and not BossSets.EVASION_MOVES[m]), where .. ": " .. m .. " is out")
      if BossSets.EVASION_MOVES[m] then evades = true end
    end
    if evades then evasion = evasion + 1 end
    check(NATURES[row.nature or ""] == true, where .. ": a nature (" .. tostring(row.nature) .. ")")
    check(type(row.ability) == "string", where .. ": an ability")
    check(type(row.item) == "string", where .. ": an item")
    check(not BossSets.OUT_ITEMS[row.item or ""], where .. ": " .. tostring(row.item) .. " is out")
    if row.item and not Items.free(row.item) then
      check(not used[row.item], where .. ": " .. row.item .. " twice in the team")
      used[row.item] = true
    end
    if row.add then adds[#adds + 1] = row.add end
    if row.was then check(type(row.why) == "string" and #row.why > 10, where .. ": a changed species says why") end
  end
  table.sort(adds)
  for k, n in ipairs(adds) do eq(n, k, id .. ": the added slots are 1.." .. #adds) end
  -- Koga and Janine keep evasion on one Pokemon each (BossSets.EVASION_KEPT).
  local kept = BossSets.EVASION_KEPT[id:gsub("%d+$", "")] or 0
  check(evasion <= kept, ("%s: evasion on %d Pokemon, %d allowed"):format(id, evasion, kept))
end
check(teams >= 12, "the pilot's teams: 8 Johto leaders and Elm's 4 (" .. teams .. ")")
for _, id in ipairs({ "FALKNER1", "BUGSY1", "WHITNEY1", "MORTY1", "CHUCK1", "JASMINE1", "PRYCE1", "CLAIR1",
  "PROF_ELM1", "PROF_ELM2", "PROF_ELM3", "PROF_ELM4" }) do
  check(BossSets.TEAMS[id] ~= nil, id .. " is written")
end
-- The tables the written teams replace are gone.
check(Bosses.TABLES == nil, "no Bosses tables left")
for id in pairs(BossSets.TEAMS) do
  check(Bosses.EXTRA[id] == nil, id .. ": no Bosses.EXTRA left")
end
for class, list in pairs(BossSets.ICONS) do
  check(type(list) == "table" and #list >= 1, class .. ": its icons")
end

-- ------------------------------------------------------------ the cache
local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/pokemon.lua")
if f then
  f:close()
  local function load(name)
    local h = assert(io.open(root .. "/data/generated/" .. name .. ".lua", "rb"))
    local t = assert(loadstring(h:read("*a")))()
    h:close()
    return t
  end
  local P, M, T, I, E = load("pokemon"), load("moves"), load("trainers"), load("items"), load("encounters")
  P = P.pokemon or P
  I = I.items or I
  M = M.moves or M
  -- The moves the cart adds (Liquidation, Foul Play...) are moves of the game.
  require("cart.runtime.NewMoves").extend(M)
  -- The Rocket teams of #651 are the rows a battle meets (EXTRAS On).
  require("cart.runtime.RocketTeams").prepare(T)
  require("cart.runtime.battle.BossEdits").prepare(T)
  local Scaling = require("cart.runtime.battle.Scaling")
  local served = ""
  for _, name in ipairs({ "HeldItems", "HeldItems2", "Berries", "Rules", "Abilities", "Damage" }) do
    local h = assert(io.open("cart/runtime/battle/" .. name .. ".lua", "rb"))
    served = served .. h:read("*a")
    h:close()
  end
  local preOf = {}
  for k, d in pairs(P) do
    if type(d) == "table" then
      for _, e in ipairs(d.evolutions or {}) do preOf[e.into] = preOf[e.into] or k end
    end
  end
  local function base(sp) while preOf[sp] do sp = preOf[sp] end return sp end
  local function has(list, x) for _, v in ipairs(list or {}) do if v == x then return true end end return false end
  -- Decision 6: level moves of the line at the level, TMs and HMs, tutors,
  -- egg moves of the line's first stage (a boss bred its team); the lists
  -- the game has under MOVESETS GLEAMING, a regional form its own
  -- (docs/dev/boss-sets-touchup-plan.md, decision 2).
  local Legal = require("tools.boss_legal").new(P, M)
  local function legal(sp, move, level, form) return Legal.how(sp, move, level, form) ~= nil end
  local function isType(sp, t) local d = P[sp] return d and (d.types[1] == t or d.types[2] == t) end
  local function attack(m) return m and tostring(m.category):upper() ~= "STATUS" end
  -- The level of a ROM row at the team's fewest badges.
  local baseLevels = E.badgeBaseLevels or {}
  local function romLevel(row, badges)
    local lv = row.level or 1
    if lv > 100 then lv = (baseLevels[math.min(badges, 16)] or 0) + lv - (E.levelFromBadges or 178) end
    return math.max(2, math.min(99, lv))
  end
  local tiers = Items.TIERS
  local function aheadTier(badges)
    local current = 1
    for _, t in ipairs(tiers) do if math.max(badges, 1) >= t then current = t end end
    for _, t in ipairs(tiers) do if t > current then return t end end
    return math.huge
  end
  local byId = {}
  for cid, class in pairs(T.classes) do
    for _, tr in pairs(class.trainers or {}) do byId[tr.id] = { class = class, classId = cid, trainer = tr } end
  end

  -- Every boss of the game fights with a team of ours on Hard and Ultra
  -- (the plan's decision 3): none is left with Polished's rows.
  local bosses, missing = 0, {}
  for id, found in pairs(byId) do
    if Scaling.isBoss({ id = found.classId, index = found.class.index }) then
      bosses = bosses + 1
      if not BossSets.TEAMS[id] then missing[#missing + 1] = id end
    end
  end
  table.sort(missing)
  check(#missing == 0, "every boss has a written team (" .. bosses .. " bosses; missing: "
    .. table.concat(missing, " ") .. ")")

  for id, team in pairs(BossSets.TEAMS) do
    local found = byId[id]
    check(found ~= nil, id .. " is a trainer of the ROM")
    if found then
      check(Scaling.isBoss({ id = found.classId, index = found.class.index }), id .. " is a boss")
      local rows = BossSets.ordered(team, found.trainer.party)
      local romRows, added = BossSets.split(team)
      eq(#romRows, #found.trainer.party, id .. ": a row for every ROM Pokemon")
      eq(#rows, #found.trainer.party, id .. ": its order names every ROM row")
      local badges = team.badges or 0
      local low, ace = math.huge, romLevel(rows[#rows] or {}, badges)
      for _, r in ipairs(rows) do low = math.min(low, romLevel(r, badges)) end
      local changes, offType, romOff = 0, 0, 0
      local leaderType = BossSets.LEADER_TYPES[found.classId]
      local sun = false
      for _, row in ipairs(team) do
        for _, m in ipairs(row.moves) do if BossSets.SUN[m] then sun = true end end
        if BossSets.SUN_ABILITIES[row.ability] then sun = true end
      end
      local k = 0
      for i, row in ipairs(team) do
        local sp = row[1]
        local where = ("%s %d %s"):format(id, i, sp)
        local def = P[sp]
        check(def ~= nil, where .. ": a species of the ROM")
        local romRow, level
        if row.add then
          level = Bosses.extraLevel(row.add, #added, low, ace)
        else
          k = k + 1
          romRow = rows[k] or {}
          level = romLevel(romRow, badges)
          if romRow.species ~= sp then
            if not row.kept then changes = changes + 1 end
            eq(row.was, romRow.species, where .. ": `was` names the ROM's species")
          else
            check(row.was == nil, where .. ": not a change")
          end
          if leaderType and not isType(romRow.species, leaderType) then romOff = romOff + 1 end
        end
        if leaderType and not isType(sp, leaderType) then
          offType = offType + 1
          check(not row.add, where .. ": an added slot is of the leader's type")
        end
        if def then
          -- A regional form of the ROM's row (Rocket teams) has its own three.
          -- (A form of its own types: a trainer's cosmetic form learns as the species.)
          -- A row's own form wins, as in the build.
          local wears = row.form or (romRow and romRow.species == sp and romRow.form) or nil
          local formName = wears and def.forms and def.forms[wears] and #(def.forms[wears].types or {}) > 0 and wears
          local form = formName and def.forms[formName]
          local abilities = form and form.abilities or def.abilities
          check(has(abilities, row.ability), where .. ": " .. tostring(row.ability) .. " is one of its abilities")
          local attacks = 0
          for _, m in ipairs(row.moves) do
            local md = M[m]
            check(md ~= nil, where .. ": " .. m .. " is a move of the ROM")
            local romHad = romRow and romRow.species == sp and has(romRow.moves, m)
            check(legal(sp, m, level, formName) or romHad, ("%s: %s learns %s by %d"):format(where, sp, m, level))
            if attack(md) then attacks = attacks + 1 end
            -- The early limits: nothing over the cap but a STAB the ROM's
            -- row already had.
            local cap = BossSets.powerCap(badges)
            if cap and md and BossSets.power(m, md) > cap then
              check(romHad and isType(sp, md.type), ("%s: %s is over %d before %d badges"):format(where, m, cap,
                badges < 2 and 2 or 5))
            end
            local two = md and BossSets.TWO_TURN[md.effect]
            if two ~= nil then
              check(row.item == "POWER_HERB" or (two == "sun" and sun), where .. ": " .. m
                .. " needs its Power Herb or its sun")
            end
          end
          -- The upgrades: a move of the set, each stronger move legal at the
          -- level its power first fits (BossSets.badgeLevel), over the cap
          -- the set's own badges allow, never an "out" move.
          for from, list in pairs(row.up or {}) do
            check(has(row.moves, from), where .. ": up " .. from .. " is one of its moves")
            for _, up in ipairs(list) do
              local ud = M[up]
              check(ud ~= nil, where .. ": up " .. up .. " is a move of the ROM")
              local p = BossSets.power(up, ud)
              local need = 4
              for b = 0, 3 do
                local c = BossSets.powerCap(b)
                if c and p <= c then need = b break end
              end
              local at = math.max(level, BossSets.badgeLevel(need))
              check(legal(sp, up, at, formName), ("%s: %s learns up %s by %d"):format(where, sp, up, at))
              local own = BossSets.powerCap(badges)
              check(own ~= nil and p > own, where .. ": up " .. up .. " is over the set's own cap")
              check(not BossSets.OUT_MOVES[up], where .. ": up " .. up .. " is out")
              check(not has(row.moves, up), where .. ": up " .. up .. " is not already a move")
            end
          end
          if Items.CHOICE[row.item] or row.item == "ASSAULT_VEST" then
            eq(attacks, 4, where .. ": " .. row.item .. " on four attacks")
          end
          if row.item == "EVIOLITE" then
            check(#(def.evolutions or {}) > 0, where .. ": an Eviolite on a Pokemon that evolves")
          end
        end
        -- The items: the ROM's, served, of the badges' tier (a tier ahead at
        -- most; a species' own item is its own), the early waits.
        local item = I[row.item]
        check(item ~= nil, where .. ": " .. row.item .. " is an item of the ROM")
        local effect = item and item.heldEffect
        -- Mewtwo's Armor Suit is its armored form (Giovanni's), not a battle effect.
        check((effect and effect ~= "HELD_NONE" and served:find('"' .. effect .. '"', 1, true))
          or served:find('"' .. row.item .. '"', 1, true) or (row.item == "ARMOR_SUIT" and sp == "MEWTWO"),
          where .. ": " .. row.item .. " is served by the cart")
        local rep = Items.REPERTOIRE[row.item]
        if rep and Items.SPECIES_ITEM[sp] ~= row.item then
          check(rep[1] <= aheadTier(badges), ("%s: %s is past a tier ahead of %d badges"):format(where, row.item,
            badges))
        end
        local from = BossSets.ITEM_FROM[row.item]
        if from then check(badges >= from, ("%s: %s waits for %d badges"):format(where, row.item, from)) end
      end
      check(changes <= 2, id .. ": two species changes at most (" .. changes .. ")")
      if leaderType then
        check(offType <= math.max(1, romOff), ("%s: off-type Pokemon %d, the ROM's %d"):format(id, offType, romOff))
      end
      -- The icons.
      local icons = BossSets.ICONS[found.classId]
      check(icons ~= nil, id .. ": its class has icons")
      local function lineOf(sp) return base(sp) end
      local function count(list, pred)
        local n = 0
        for _, x in ipairs(list) do if pred(x) then n = n + 1 end end
        return n
      end
      local romSpecies, ourSpecies = {}, {}
      for _, r in ipairs(rows) do romSpecies[#romSpecies + 1] = r.species end
      for _, r in ipairs(team) do ourSpecies[#ourSpecies + 1] = r[1] end
      for _, icon in ipairs(icons or {}) do
        if icon == "*" then
          for _, sp in ipairs(romSpecies) do
            local function same(x) return x == sp end
            check(count(ourSpecies, same) >= count(romSpecies, same), id .. ": every species stays (" .. sp .. ")")
          end
        elseif icon:sub(1, 1) == "~" then
          local line = lineOf(icon:sub(2))
          if count(romSpecies, function(x) return lineOf(x) == line end) > 0 then
            check(count(ourSpecies, function(x) return lineOf(x) == line end) > 0, id .. ": the icon line " .. icon)
          end
        else
          local n = count(romSpecies, function(x) return x == icon end)
          check(count(ourSpecies, function(x) return x == icon end) >= n, id .. ": the icon " .. icon)
        end
      end
    end
  end
  -- Every boss class has its icons, and every icon is a species.
  -- (INVER has no party in the ROM: the cart gives Inver the player's own.)
  for cid, class in pairs(T.classes) do
    if Scaling.isBoss({ id = cid, index = class.index }) and next(class.trainers or {}) then
      check(BossSets.ICONS[cid] ~= nil, cid .. ": a boss class with icons")
    end
  end
  for cid, list in pairs(BossSets.ICONS) do
    check(T.classes[cid] ~= nil, cid .. ": an icon list for a class of the ROM")
    for _, icon in ipairs(list) do
      local sp = icon:gsub("^~", "")
      check(icon == "*" or P[sp] ~= nil, cid .. ": " .. icon .. " is a species")
    end
  end
else
  print("  (no POKEPORT_POLISHED_CACHE: the teams not checked against the ROM)")
end

print(("polished_cart_boss_sets_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
