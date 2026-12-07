-- The boss step of DIFFICULTY Hard and Ultra (cart/runtime/battle/
-- challenge/Bosses.lua and Challenge.lua).  With POKEPORT_POLISHED_CACHE
-- pointing at a cache, every trainer of a boss class is checked to have a
-- written team (BossSets.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Bosses = require("cart.runtime.battle.challenge.Bosses")
local BossSets = require("cart.runtime.battle.challenge.BossSets")
local Challenge = require("cart.runtime.battle.challenge.Challenge")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ---------------------------------------------- no tables any more
-- Every boss fights with a team of ours (BossSets.lua): the hand-picked
-- item tables are gone.  A boss party BossSets leaves alone keeps its
-- items, and a row with no moves of its own gets the chosen ones.
check(Bosses.TABLES == nil and Bosses.table == nil, "no boss item tables left")
do
  local entry = { class = { index = 4 }, member = 1, trainer = { id = "FALKNER_T", party = {
    { species = "NATU", moves = { "PECK" } }, { species = "PIDGEOTTO" } } } }
  local p = { { species = "NATU", level = 10, item = "ORAN_BERRY", moves = { { id = "PECK" } } },
    { species = "PIDGEOTTO", level = 13, moves = { { id = "TACKLE" } } } }
  local data = { moves = { GUST = { pp = 35 } } }
  local Sets = require("cart.runtime.battle.challenge.Sets")
  local saved = Sets.moves
  Sets.moves = function(species) return species == "PIDGEOTTO" and { "GUST" } or nil end
  eq(Challenge.trainerParty(entry, p, { settings = { difficulty = "hard" }, badges = 0, data = data }), "boss",
    "a boss on Hard: the boss step")
  Sets.moves = saved
  eq(p[1].item, "ORAN_BERRY", "a held item stays")
  eq(p[1].moves[1].id, "PECK", "a row with moves keeps them")
  eq(p[2].moves[1].id, "GUST", "a row without moves gets the chosen ones")
  eq(p[2].moves[1].pp, 35, "with their PP")
end

-- ------------------------------- Prof. Elm and the named characters
do
  local function rows(list)
    local out = {}
    for _, sp in ipairs(list) do out[#out + 1] = { species = sp } end
    return out
  end
  local function party(list)
    local out = {}
    for i, sp in ipairs(list) do out[#out + 1] = { species = sp, level = 20 + i, moves = { { id = "TACKLE" } } } end
    return out
  end
  local team = { "HOOTHOOT", "JIGGLYPUFF", "CYNDAQUIL", "CHIKORITA", "TOTODILE" }
  local elm = { class = { id = "PROF_ELM", index = 111 }, member = 1,
    trainer = { id = "PROF_ELM1", party = rows(team) } }
  local p = party(team)
  eq(Challenge.trainerParty(elm, p, { settings = { difficulty = "hard" }, badges = 1, data = {} }), "boss",
    "Elm on Hard: the boss step")
  -- His teams are written (BossSets.lua, bosssets/elm.lua).
  eq(p[1].item, BossSets.TEAMS.PROF_ELM1[1].item, "Elm's Hoothoot: his written team's item")
  eq(p[3].item, BossSets.TEAMS.PROF_ELM1[3].item, "Elm's Cyndaquil: his written team's item")
  for i = 1, 4 do
    check(BossSets.TEAMS["PROF_ELM" .. i] ~= nil, "Elm's team " .. i .. " is written")
  end
  local seen = {}
  for _, row in ipairs(BossSets.TEAMS.PROF_ELM4) do
    if row.item and row.item:match("^CHOICE_") then seen.choice = (seen.choice or 0) + 1 end
  end
  eq(seen.choice, 1, "one Choice item in Elm's last team")
  -- A named character whose party is not its written team's rows (Ivy): the ordinary
  -- trainers' items on the bare slots, a held one kept.
  local ivyTeam = { "BUTTERFREE", "POLITOED" }
  local ivy = { class = { id = "PROF_IVY", index = 112 }, member = 1,
    trainer = { id = "PROF_IVY1", party = rows(ivyTeam) } }
  local q = party(ivyTeam)
  q[2].item = "LEFTOVERS"
  local data = { pokemon = { BUTTERFREE = { types = { "BUG", "FLYING" }, baseStats = {} },
    POLITOED = { types = { "WATER" }, baseStats = {} } }, moves = { TACKLE = { power = 40, type = "NORMAL" } } }
  eq(Challenge.trainerParty(ivy, q, { settings = { difficulty = "hard" }, badges = 16, data = data }), "boss",
    "Ivy on Hard: the boss step")
  check(q[1].item ~= nil, "Ivy's bare Butterfree gets an item")
  eq(q[2].item, "LEFTOVERS", "a held item stays")
  -- A Rocket boss with no written team over its party gets the ordinary items on its bare slots
  -- (Proton's second: nothing before, AI and difficulty plan PR 4).
  local proton = { class = { id = "PROTON", index = 105 }, member = 2,
    trainer = { id = "PROTON2", party = rows({ "ZUBAT" }) } }
  local r = party({ "ZUBAT" })
  Challenge.trainerParty(proton, r, { settings = { difficulty = "hard" }, badges = 4, data = data })
  check(r[1].item ~= nil, "Proton's bare Zubat gets an item")
  -- Normal: Polished's team.
  local n = party(team)
  Challenge.trainerParty(elm, n, { settings = { difficulty = "normal" }, badges = 1, data = {} })
  eq(n[1].item, nil, "Elm on Normal: Polished's")
end

-- ------------------------------------- within the 510 EVs (2026-12-03)
-- Yellow's Butterfree on Hard had 252 EVs in all six stats (Scaling.toughen).
do
  local function six(v) return { hp = v, attack = v, defense = v, speed = v, specialAttack = v, specialDefense = v } end
  local data = {
    pokemon = { BUTTERFREE = { types = { "BUG", "FLYING" },
      baseStats = { hp = 60, attack = 45, defense = 50, speed = 80, specialAttack = 110, specialDefense = 110 } } },
    moves = {
      STUN_SPORE = { category = "STATUS", power = 0, type = "GRASS", effect = "EFFECT_PARALYZE" },
      PSYCHIC_M = { category = "SPECIAL", power = 90, type = "PSYCHIC" },
      GIGA_DRAIN = { category = "SPECIAL", power = 75, type = "GRASS" },
      SIGNAL_BEAM = { category = "SPECIAL", power = 75, type = "BUG" },
    },
  }
  local mon = { species = "BUTTERFREE", level = 78, statExp = six(252),
    moves = { { id = "STUN_SPORE" }, { id = "PSYCHIC_M" }, { id = "GIGA_DRAIN" }, { id = "SIGNAL_BEAM" } } }
  local restats = 0
  eq(Challenge.legalSpreads({ mon }, { data = data, restat = function() restats = restats + 1 end }), 1,
    "the Butterfree's spread changes")
  eq(mon.statExp.specialAttack, 252, "Sp. Atk keeps 252")
  eq(mon.statExp.speed, 252, "Speed keeps 252")
  eq(mon.statExp.hp, 6, "6 to HP")
  eq(mon.statExp.specialDefense, 0, "no Sp. Def")
  eq(restats, 1, "its stats again")
  eq(Challenge.legalSpreads({ mon }, { data = data }), 0, "a legal spread: nothing to do")
end

-- ------------------------------------------- with a cache: the ROM's rows
local cacheDir = os.getenv("POKEPORT_POLISHED_CACHE")
if cacheDir then
  local function load(name)
    local f = assert(io.open(cacheDir .. "/data/generated/" .. name .. ".lua", "rb"))
    local t = assert(loadstring(f:read("*a")))()
    f:close()
    return t
  end
  local trainers = load("trainers")
  -- Every trainer of a boss class has its written team.
  local Scaling = require("cart.runtime.battle.Scaling")
  local bosses = 0
  for cid, class in pairs(trainers.classes or {}) do
    if type(class) == "table" and Scaling.isBoss({ id = cid, index = class.index }) then
      for _, tr in pairs(class.trainers or {}) do
        bosses = bosses + 1
        check(BossSets.TEAMS[tr.id] ~= nil, tr.id .. ": a boss with its written team")
      end
    end
  end
  check(bosses >= 160, "the game's bosses (" .. bosses .. ")")
else
  print("  (no POKEPORT_POLISHED_CACHE: the bosses not checked against the ROM)")
end

print(("polished_cart_challenge_bosses_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
