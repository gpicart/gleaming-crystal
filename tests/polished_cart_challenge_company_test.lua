-- A third Pokemon for a third of the short teams on Hard
-- (cart/runtime/battle/challenge/Company.lua, ai-wild plan PR 5), on
-- synthetic teams: who gets one, the map's table, the type fallback in a
-- gym, no repeats, the stable hash, the level and the position, Ultra's
-- two, and Normal untouched.  With POKEPORT_POLISHED_CACHE, the chosen
-- third is counted against the ROM's rows.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Company = require("cart.runtime.battle.challenge.Company")
local Challenge = require("cart.runtime.battle.challenge.Challenge")
local Scaling = require("cart.runtime.battle.Scaling")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local POKE = {
  PIDGEY = { types = { "NORMAL", "FLYING" }, baseStats = {}, evolutions = { { method = "EVOLVE_LEVEL", level = 18, into = "PIDGEOTTO" } } },
  PIDGEOTTO = { types = { "NORMAL", "FLYING" }, baseStats = {}, evolutions = { { method = "EVOLVE_LEVEL", level = 36, into = "PIDGEOT" } } },
  PIDGEOT = { types = { "NORMAL", "FLYING" }, baseStats = {}, evolutions = {} },
  RATTATA = { types = { "NORMAL" }, baseStats = {}, evolutions = { { method = "EVOLVE_LEVEL", level = 20, into = "RATICATE" } } },
  RATICATE = { types = { "NORMAL" }, baseStats = {}, evolutions = {} },
  ZUBAT = { types = { "POISON", "FLYING" }, baseStats = {}, evolutions = {} },
  GEODUDE = { types = { "ROCK", "GROUND" }, baseStats = {}, evolutions = {} },
  ONIX = { types = { "ROCK", "GROUND" }, baseStats = {}, evolutions = {} },
  MAGIKARP = { types = { "WATER" }, baseStats = {}, evolutions = {} },
  SUICUNE = { types = { "WATER" }, baseStats = {}, evolutions = {}, eggGroups = { "EGG_NONE" } },
}
local ENC = { grass = { ROUTE_32 = { slots = { MORN = { { species = "PIDGEY" } }, DAY = { { species = "RATTATA" } },
  NITE = { { species = "ZUBAT" } } } } }, water = { ROUTE_32 = { slots = { { species = "MAGIKARP" } } } } }

-- Find trainers of class 40 that are, and are not, in the chosen third.
local chosen, skipped
for m = 1, 60 do
  if Company.chosen(40, m) then chosen = chosen or m else skipped = skipped or m end
end
check(chosen and skipped, "class 40 has chosen and skipped trainers")
local n = 0
for m = 1, 300 do if Company.chosen(40, m) then n = n + 1 end end
check(n >= 70 and n <= 130, "about a third of 300 trainers (" .. n .. ")")

local function mon(species, level) return { species = species, level = level } end
local function newMon(species, level) return { species = species, level = level, fresh = true } end
local function env(o)
  o = o or {}
  return { difficulty = o.difficulty or "hard", pokemon = POKE, encounters = ENC, mapId = o.mapId or "ROUTE_32",
    pool = function() return { "GEODUDE", "ONIX", "PIDGEY", "SUICUNE" } end, newMon = newMon,
    randomize = o.randomize }
end
local function entry(member, classIndex) return { class = { index = classIndex or 40 }, member = member } end

-- ------------------------------------------------------------ who
do
  local party = { mon("BELLSPROUT", 12), mon("HOPPIP", 14) }
  eq(Company.team(entry(skipped), party, env()), 0, "a trainer outside the third: nothing")
  eq(#party, 2, "  (the team as it was)")
  party = { mon("BELLSPROUT", 12), mon("HOPPIP", 14) }
  eq(Company.team(entry(chosen), party, env()), 1, "a chosen team of two: one more")
  eq(#party, 3, "  three now")
  check(party[1].fresh and party[1].level == 12, "first, at the team's lowest level (12)")
  eq(party[3].species, "HOPPIP", "the trainer's own last stays last (prize money, ace)")
  local three = { mon("A", 10), mon("B", 10), mon("C", 10) }
  eq(Company.team(entry(chosen), three, env()), 0, "a team of three: nothing")
  local one = { mon("ONIX", 20) }
  eq(Company.team(entry(chosen), one, env()), 1, "Hard, a team of one: one more")
  one = { mon("ONIX", 20) }
  eq(Company.team(entry(chosen), one, env({ difficulty = "ultra" })), 2, "Ultra, a team of one: two more")
  check(one[1].species ~= one[2].species, "two different ones")
  -- Ultra's identity (ai-trainers-difficulty plan, PR 5): every short team,
  -- not the chosen third, up to three.
  local two = { mon("BELLSPROUT", 12), mon("HOPPIP", 14) }
  eq(Company.team(entry(skipped), two, env({ difficulty = "ultra" })), 1,
    "Ultra, a trainer outside the third: one more")
  eq(#two, 3, "  three")
  one = { mon("ONIX", 20) }
  eq(Company.team(entry(skipped), one, env({ difficulty = "ultra" })), 2,
    "Ultra, outside the third, a team of one: two more")
  check(Company.picked(40, skipped, "ultra") and not Company.picked(40, skipped, "hard"),
    "Company.picked: Ultra all, Hard the third")
end

-- ------------------------------------------------------------ exempt classes
-- The Dance Theatre's Kimono Girls keep their one Eevee evolution each
-- (playtest, 2026-11-18): their class is exempt, on Hard and Ultra.
do
  local function kimono(member) return { class = { index = 40, id = "KIMONO_GIRL" }, member = member } end
  for _, difficulty in ipairs({ "hard", "ultra" }) do
    local party = { mon("UMBREON", 38) }
    eq(Company.team(kimono(chosen), party, env({ difficulty = difficulty })), 0,
      difficulty .. ": a Kimono Girl in the chosen third: nothing")
    eq(#party, 1, "  (her one Pokemon)")
  end
  check(Company.exempt({ id = "KIMONO_GIRL" }), "KIMONO_GIRL is exempt")
  check(Company.exempt({ id = "GIOVANNI" }), "GIOVANNI is exempt (his Mewtwo)")
  check(Company.exempt({ id = "VICTOR" }), "VICTOR is exempt (his surfing Pikachu)")
  check(not Company.exempt({ id = "LASS" }), "LASS is not")
  check(not Company.exempt(nil), "no class: not exempt")
  local lass = { mon("HOPPIP", 14) }
  eq(Company.team({ class = { index = 40, id = "LASS" }, member = chosen }, lass, env()), 1,
    "another class in the chosen third still gets one")
end

-- ------------------------------------------------------------ the species
do
  local party = { mon("HOPPIP", 25) }
  Company.team(entry(chosen), party, env())
  local s = party[1].species
  check(s == "PIDGEOTTO" or s == "RATICATE" or s == "ZUBAT" or s == "MAGIKARP",
    "from the map's table, any time of day, at the level's stage (" .. tostring(s) .. ")")
  local again = { mon("HOPPIP", 25) }
  Company.team(entry(chosen), again, env())
  eq(again[1].species, s, "the same trainer: the same one (a rematch)")
  local owns = { mon("PIDGEOTTO", 25), mon("RATICATE", 25) }
  local e = env()
  e.encounters = { grass = { ROUTE_32 = { slots = { DAY = { { species = "PIDGEY" }, { species = "RATTATA" } } } } } }
  eq(Company.team(entry(chosen), owns, e), 0,
    "the table has only the team's own lines, the pool none of its types: nothing")
  local mixed = { mon("PIDGEOTTO", 25) }
  e.encounters.grass.ROUTE_32.slots.DAY[3] = { species = "PIDGEY" }
  Company.team(entry(chosen), mixed, e)
  eq(mixed[1].species, "RATICATE", "never one the team already has (its line either)")
  -- A gym: no table, the pool by type (Rock and Ground for Brock's men).
  local gym = { mon("GEODUDE", 15) }
  Company.team(entry(chosen), gym, env({ mapId = "PEWTER_GYM" }))
  eq(gym[1].species, "ONIX", "a gym: a pool species of the team's type, not the legendary")
  -- RANDOMIZER All maps it.
  local rnd = { mon("HOPPIP", 25) }
  Company.team(entry(chosen), rnd, env({ randomize = function() return "SUICUNE_X" end }))
  eq(rnd[1].species, "SUICUNE_X", "RANDOMIZER All maps it like the rest")
end

-- ------------------------------------------------------------ Challenge's step
do
  local function run(difficulty, badges, classIndex)
    local party = { mon("HOPPIP", 14) }
    Challenge.trainerParty({ class = { index = classIndex or 40 }, member = chosen,
      trainer = { party = { { species = "HOPPIP", moves = { "SPLASH" } } } } }, party,
      { settings = { difficulty = difficulty }, badges = badges, data = { pokemon = {}, moves = {} },
        company = env({ difficulty = difficulty }) })
    return party
  end
  eq(#run("normal", 3), 1, "Normal: the ROM's team")
  eq(#run("hard", 0), 1, "Hard with no badge: the ROM's team")
  eq(#run("hard", 3), 2, "Hard with a badge: two")
  check(Scaling.isBoss({ index = 4 }), "(class 4 is a boss)")
  eq(#run("hard", 3, 4), 1, "a boss: its own tables, no company")
end

-- ------------------------------------------------------------ the ROM's rows
local cacheDir = os.getenv("POKEPORT_POLISHED_CACHE")
if cacheDir then
  local f = assert(io.open(cacheDir .. "/data/generated/trainers.lua", "rb"))
  local trainers = assert(loadstring(f:read("*a")))()
  f:close()
  local short, picked = 0, 0
  for _, class in pairs(trainers.classes or {}) do
    if type(class) == "table" and not Scaling.isBoss({ index = class.index }) then
      for m, tr in pairs(class.trainers or {}) do
        local rows = tr.party or {}
        local prebuilt = false
        for _, row in ipairs(rows) do if row.stats then prebuilt = true end end
        if not prebuilt and (#rows == 1 or #rows == 2) then
          short = short + 1
          if Company.chosen(class.index, m) then picked = picked + 1 end
        end
      end
    end
  end
  -- The type fallback follows the team's main type: Paras (Bug/Grass) and
-- Venonat (Bug/Poison) are Bug, so a Ghost/Poison Gastly never joins
-- (Bugsy's gym, playtest 2026-11-16).
do
  local poke = {
    PARAS = { types = { "BUG", "GRASS" }, baseStats = {}, evolutions = {} },
    VENONAT = { types = { "BUG", "POISON" }, baseStats = {}, evolutions = {} },
    GASTLY = { types = { "GHOST", "POISON" }, baseStats = {}, evolutions = {} },
    SPINARAK = { types = { "BUG", "POISON" }, baseStats = {}, evolutions = {} },
  }
  local main = Company.mainTypes(poke, { mon("PARAS", 12), mon("VENONAT", 12) })
  check(main.BUG and not main.POISON and not main.GRASS, "the main type of Paras and Venonat is Bug alone")
  for member = 1, 12 do
    local id = Company.pick({ pokemon = poke, encounters = {}, mapId = "AZALEA_GYM", classIndex = 21,
      member = member, level = 12, team = { mon("PARAS", 12), mon("VENONAT", 12) },
      pool = function() return { "GASTLY", "SPINARAK" } end }, 1)
    if id ~= "SPINARAK" then check(false, "member " .. member .. " got " .. tostring(id)) end
  end
  check(true, "a Bug gym's trainer only gets a Bug species")
end

-- A tie goes to the primary type: Picnicker Tanya's lone Exeggutor
-- (Grass/Psychic) in Erika's gym gets a Grass Pokemon, never a Slowking
-- (playtest, 2026-12-02).
do
  local poke = {
    EXEGGUTOR = { types = { "GRASS", "PSYCHIC" }, baseStats = {}, evolutions = {} },
    SLOWKING = { types = { "WATER", "PSYCHIC" }, baseStats = {}, evolutions = {} },
    TANGELA = { types = { "GRASS", "GRASS" }, baseStats = {}, evolutions = {} },
  }
  local main = Company.mainTypes(poke, { mon("EXEGGUTOR", 61) })
  check(main.GRASS and not main.PSYCHIC, "a lone Exeggutor's main type is Grass")
  for member = 1, 12 do
    local id = Company.pick({ pokemon = poke, encounters = {}, mapId = "CELADON_GYM", classIndex = 30,
      member = member, level = 61, team = { mon("EXEGGUTOR", 61) },
      pool = function() return { "SLOWKING", "TANGELA" } end }, 1)
    if id ~= "TANGELA" then check(false, "member " .. member .. " got " .. tostring(id)) end
  end
  check(true, "a Grass gym's lone Exeggutor only gets a Grass species")
end

print(("  the ROM's short teams: %d, chosen %d"):format(short, picked))
  check(short > 300, "hundreds of short teams in the ROM")
  check(picked * 3 >= short * 0.8 and picked * 3 <= short * 1.2, "about a third of them chosen")
  -- The exempt classes, on the ROM's own rows: every Kimono Girl,
  -- Giovanni's Mewtwo and Victor's Pikachu stay alone on Ultra.
  local alone = 0
  for id in pairs(Company.EXEMPT) do
    local class = trainers.classes[id]
    check(type(class) == "table", id .. " is a class of the ROM")
    for m, tr in pairs(class and class.trainers or {}) do
      local party = {}
      for _, row in ipairs(tr.party or {}) do party[#party + 1] = mon(row.species, 30) end
      local size = #party
      Company.team({ class = class, member = m }, party, env({ difficulty = "ultra" }))
      if #party ~= size then check(false, id .. " " .. tostring(tr.id) .. " got company") end
      if size == 1 then alone = alone + 1 end
    end
  end
  eq(alone, 10, "the ROM's ten exempt teams of one (eight Kimono Girls, Mewtwo, Pikachu) stay alone")
else
  print("  (no POKEPORT_POLISHED_CACHE: the third not counted against the ROM)")
end

-- A map table that lists an evolved species: the company starts from the
-- first stage, so the level picks the stage (playtest: a Quagsire at 12
-- by Union Cave).
do
  local poke = {
    WOOPER = { types = { "WATER", "GROUND" }, baseStats = {}, evolutions = { { method = "EVOLVE_LEVEL", level = 20, into = "QUAGSIRE", form = 1 } } },
    QUAGSIRE = { types = { "WATER", "GROUND" }, baseStats = {}, evolutions = {} },
    ZUBAT = POKE.ZUBAT,
  }
  local enc = { grass = { UNION_CAVE_1F = { slots = { MORN = { { species = "QUAGSIRE" } } } } } }
  local cenv = { pokemon = poke, encounters = enc, mapId = "UNION_CAVE_1F", classIndex = 40, member = 1,
    level = 12, team = { { species = "ZUBAT", level = 12 } } }
  eq(Company.pick(cenv, 1), "WOOPER", "a listed Quagsire at 12 comes as a Wooper")
  cenv.level = 25
  eq(Company.pick(cenv, 1), "QUAGSIRE", "and as a Quagsire at 25")
end

-- A Rocket's company: the heist's Rocket pool, not the cave's table, and
-- never a Tyranitar (rocket teams plan, PR 2).
do
  local poke = {
    GEODUDE = { types = { "ROCK", "GROUND" }, baseStats = {}, evolutions = {} },
    KOFFING = { types = { "POISON", "POISON" }, baseStats = {}, evolutions = {} },
    LARVITAR = { types = { "ROCK", "GROUND" }, baseStats = {}, evolutions = { { method = "EVOLVE_LEVEL", level = 30, into = "PUPITAR" } } },
    PUPITAR = { types = { "ROCK", "GROUND" }, baseStats = {}, evolutions = { { method = "EVOLVE_LEVEL", level = 55, into = "TYRANITAR" } } },
    TYRANITAR = { types = { "ROCK", "DARK" }, baseStats = {}, evolutions = {} },
    ZUBAT = POKE.ZUBAT,
  }
  local enc = { grass = { UNION_CAVE_1F = { slots = { MORN = { { species = "GEODUDE" } } } } } }
  local renv = { pokemon = poke, encounters = enc, mapId = "UNION_CAVE_1F", classIndex = 66, member = 1,
    level = 20, team = { { species = "ZUBAT", level = 20 } }, rocketPool = function() return { "KOFFING" } end }
  local id, how = Company.pick(renv, 1)
  eq(id, "KOFFING", "a Rocket in a cave: from the Rocket pool")
  eq(how, "rocket", "by the Rocket pool")
  renv.level, renv.rocketPool = 60, function() return { "LARVITAR" } end
  eq(Company.pick(renv, 1), "GEODUDE", "a Rocket's Larvitar at 60 would be a Tyranitar: the map's instead")
  renv.rocketPool = nil
  eq(Company.pick(renv, 1), "GEODUDE", "anyone else: the map's table")
  check(Company.rocket({ id = "GRUNTM" }) and Company.rocket({ id = "PETREL" }) and not Company.rocket({ id = "LASS" }),
    "the Rocket classes")
  local got
  local cenv = { difficulty = "hard", pokemon = poke, encounters = enc, mapId = "UNION_CAVE_1F",
    rocketPool = function() got = true return { "KOFFING" } end, newMon = function(sp, lv) return { species = sp, level = lv } end }
  for m = 1, 30 do
    local party = { { species = "ZUBAT", level = 20 } }
    if Company.team({ class = { index = 66, id = "GRUNTM" }, member = m }, party, cenv) > 0 then
      eq(party[1].species, "KOFFING", "Company.team: a grunt's third from the Rocket pool")
      break
    end
  end
  check(got, "Company.team asks the Rocket pool for a grunt")
end

print(("polished_cart_challenge_company_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
