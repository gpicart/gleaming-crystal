-- Class themes and the team tactic on DIFFICULTY Hard and Ultra
-- (cart/runtime/battle/challenge/Themes.lua, trainer-sets plan, PR 3), on
-- synthetic learnsets.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Sets = require("cart.runtime.battle.challenge.Sets")
local Themes = require("cart.runtime.battle.challenge.Themes")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- Moves: id = { power, type, category, effect, accuracy }
local M = {
  WATER_GUN = { 40, "WATER", "special" }, SURF = { 90, "WATER", "special" },
  BITE = { 60, "DARK", "physical" }, TACKLE = { 40, "NORMAL", "physical" },
  ROCK_SLIDE = { 75, "ROCK", "physical", nil, 90 }, BULLDOZE = { 60, "GROUND", "physical" },
  THUNDER = { 110, "ELECTRIC", "special", "EFFECT_THUNDER", 70 },
  THUNDERBOLT = { 90, "ELECTRIC", "special" },
  SOLAR_BEAM = { 120, "GRASS", "special", "EFFECT_SOLAR_BEAM" }, GIGA_DRAIN = { 75, "GRASS", "special" },
  RAIN_DANCE = { 0, "WATER", "status", "EFFECT_RAIN_DANCE" },
  SUNNY_DAY = { 0, "FIRE", "status", "EFFECT_SUNNY_DAY" },
  SANDSTORM = { 0, "ROCK", "status", "EFFECT_SANDSTORM" },
  REFLECT = { 0, "PSYCHIC", "status", "EFFECT_REFLECT" },
  TOXIC = { 0, "POISON", "status", "EFFECT_TOXIC" }, HYPNOSIS = { 0, "PSYCHIC", "status", "EFFECT_SLEEP", 60 },
  THUNDER_WAVE = { 0, "ELECTRIC", "status", "EFFECT_PARALYZE" },
  CONFUSE_RAY = { 0, "GHOST", "status", "EFFECT_CONFUSE" }, PSYBEAM = { 65, "PSYCHIC", "special" },
}
local moves = {}
for id, m in pairs(M) do
  moves[id] = { id = id, power = m[1], type = m[2], category = m[3], effect = m[4] or "EFFECT_NORMAL_HIT",
    accuracy = m[5] or 100, pp = 10, priority = 0 }
end
local function lm(list)
  local out = {}
  for _, id in ipairs(list) do out[#out + 1] = { level = 1, move = id } end
  return out
end
local pokemon = {
  POLIWAG = { types = { "WATER" }, baseStats = { attack = 50, specialAttack = 60, speed = 90 },
    levelMoves = lm({ "WATER_GUN", "SURF", "BITE" }), tmhm = { "RAIN_DANCE", "THUNDER" } },
  GOLDEEN = { types = { "WATER" }, baseStats = { attack = 70, specialAttack = 40, speed = 60 },
    levelMoves = lm({ "WATER_GUN", "TACKLE" }), tmhm = {} },
  LOTAD = { types = { "GRASS", "WATER" }, abilities = { "SWIFT_SWIM" },
    baseStats = { attack = 30, specialAttack = 40, speed = 30 }, levelMoves = lm({ "GIGA_DRAIN" }), tmhm = {} },
  ODDISH = { types = { "GRASS" }, abilities = { "CHLOROPHYLL" },
    baseStats = { attack = 50, specialAttack = 75, speed = 30 },
    levelMoves = lm({ "GIGA_DRAIN", "SOLAR_BEAM" }), tmhm = { "SUNNY_DAY" } },
  GEODUDE = { types = { "ROCK", "GROUND" }, baseStats = { attack = 80, specialAttack = 30, speed = 20 },
    levelMoves = lm({ "ROCK_SLIDE", "BULLDOZE" }), tmhm = { "SANDSTORM" } },
  NATU = { types = { "PSYCHIC", "FLYING" }, baseStats = { attack = 50, specialAttack = 70, speed = 70 },
    levelMoves = lm({ "PSYBEAM", "CONFUSE_RAY", "HYPNOSIS", "THUNDER_WAVE", "TOXIC" }), tmhm = { "REFLECT" } },
}
local data = { pokemon = pokemon, moves = moves, type_chart = { matchups = {} } }
local function mon(species, level)
  return { species = species, level = level or 30, moves = {}, dvs = { nature = "HARDY", abilitySlot = 1 },
    statExp = { hp = 0, attack = 0, defense = 0, speed = 0, specialAttack = 0, specialDefense = 0 } }
end
local function has(m, id)
  for _, x in ipairs(m.moves or {}) do if x.id == id then return true end end
  return false
end

-- ------------------------------------------------------------- weights
do
  local w = Themes.weights(Themes.of("HIKER"))
  eq(w.wall, Sets.WEIGHTS.wall + Themes.FAVOUR, "a Hiker favours the wall")
  eq(w.sweeper, Sets.WEIGHTS.sweeper, "and leaves the rest as they are")
  local even = Themes.weights(Themes.of("COOLTRAINERM"))
  check(even.sweeper == 1 and even.wall == 1 and even.fast == 1 and even.disruptor == 1, "Cooltrainers: even weights")
  eq(Themes.of("POKEMANIAC"), nil, "a class without a row is plain")
  eq(Themes.weights(nil), nil, "plain: Sets.lua's weights")
end

-- ------------------------------------------------------------- weather
do
  check(Themes.gains("rain", pokemon.POLIWAG), "a Water type gains from rain")
  check(Themes.gains("rain", pokemon.LOTAD, "SWIFT_SWIM"), "Swift Swim gains from rain")
  check(not Themes.gains("rain", pokemon.GEODUDE), "a Rock type does not")
  check(Themes.gains("sandstorm", pokemon.GEODUDE), "a Rock type gains from sand")
  local env = { badges = 4, data = data }
  local swim = Themes.of("SWIMMERM")
  eq(Themes.tactic(swim, { mon("POLIWAG"), mon("GOLDEEN"), mon("GEODUDE") }, env), "rain",
    "a Swimmer with two Water types: rain")
  eq(Themes.tactic(swim, { mon("POLIWAG"), mon("GEODUDE"), mon("NATU") }, env), nil,
    "only one gains: no rain")
  eq(Themes.tactic(swim, { mon("POLIWAG"), mon("GOLDEEN") }, env), nil, "two Pokemon: no tactic")
  eq(Themes.tactic(swim, { mon("POLIWAG"), mon("GOLDEEN"), mon("GEODUDE") }, { badges = 3, data = data }), nil,
    "under four badges: no tactic")
  local aces = Themes.of("COOLTRAINERF")
  eq(Themes.tactic(aces, { mon("GEODUDE"), mon("ODDISH"), mon("ODDISH") }, env), "sun",
    "by the team: two Chlorophyll Oddish bring the sun")
  eq(Themes.tactic(aces, { mon("GEODUDE"), mon("NATU"), mon("ODDISH") }, env), nil,
    "by the team: no weather helps two of them")
  eq(Sets.value(moves.THUNDER, { "WATER" }, false, nil, "rain"), 110, "a rain team's Thunder never misses")
  eq(Sets.value(moves.THUNDER, { "WATER" }, false), 77, "elsewhere it counts its 70%")
end

-- -------------------------------------------------------------- setter
do
  local party = { mon("GOLDEEN"), mon("POLIWAG"), mon("GOLDEEN") }
  local env = { badges = 4, data = data, rows = {}, classIndex = 3, member = 1, archetypes = true,
    classId = "SWIMMERF" }
  local _, _, tactic = Themes.team(party, env)
  eq(tactic, "rain", "the Swimmer's team: rain")
  check(not has(party[1], "RAIN_DANCE"), "Goldeen does not learn Rain Dance")
  check(has(party[2], "RAIN_DANCE"), "Poliwag, the first that learns it, sets the rain")
  eq(party[2].cartTactic, "rain", "and is marked as the setter")
  Sets.clear(party)
  eq(party[2].cartTactic, nil, "Sets.clear drops the setter's mark")
  -- A row with its own moves is never the setter.
  local own = { mon("POLIWAG"), mon("POLIWAG"), mon("GOLDEEN") }
  own[1].moves = { { id = "WATER_GUN" } }
  Themes.team(own, { badges = 4, data = data, rows = { { moves = { "WATER_GUN" } } }, classIndex = 3, member = 2,
    archetypes = true, classId = "SWIMMERF" })
  check(not has(own[1], "RAIN_DANCE") and has(own[2], "RAIN_DANCE"), "the row with moves is skipped")
  -- Nobody learns the move: no tactic.
  local none = { mon("GOLDEEN"), mon("GOLDEEN"), mon("GOLDEEN") }
  local _, _, t2 = Themes.team(none, { badges = 4, data = data, rows = {}, classIndex = 3, member = 3,
    archetypes = true, classId = "SWIMMERF" })
  eq(t2, nil, "no Pokemon learns Rain Dance: no tactic")
  -- The sun lets Solar Beam in.
  local sun = { mon("ODDISH"), mon("ODDISH", 31), mon("GEODUDE") }
  local _, _, t3 = Themes.team(sun, { badges = 8, data = data, rows = {}, classIndex = 9, member = 1,
    archetypes = true, classId = "FIREBREATHER" })
  eq(t3, "sun", "two Chlorophyll Oddish: a Firebreather's sun")
  check(has(sun[1], "SUNNY_DAY"), "the first Oddish sets it")
  check(has(sun[2], "SOLAR_BEAM"), "and the second carries Solar Beam")
  -- Screens.
  local psy = { mon("NATU"), mon("NATU", 31), mon("GEODUDE") }
  local _, _, t4 = Themes.team(psy, { badges = 5, data = data, rows = {}, classIndex = 11, member = 1,
    archetypes = true, classId = "PSYCHIC_T" })
  eq(t4, "screens", "a Psychic's team: the screens")
  check(has(psy[1], "REFLECT"), "Natu sets Reflect")
  -- Likes: a Psychic's disruptor prefers Confuse Ray and Hypnosis.
  local liked = 0
  for member = 1, 12 do
    local p = { mon("NATU") }
    Themes.team(p, { badges = 2, data = data, rows = {}, classIndex = 11, member = member, archetypes = true,
      classId = "PSYCHIC_T" })
    if p[1].cartArchetype == "disruptor" and (has(p[1], "HYPNOSIS") or has(p[1], "CONFUSE_RAY")) then
      liked = liked + 1
    end
    if p[1].cartArchetype == "disruptor" and not (has(p[1], "HYPNOSIS") or has(p[1], "CONFUSE_RAY")) then
      check(false, "a Psychic's disruptor left out every move it likes")
    end
  end
  check(liked > 0, "a Psychic's disruptors carry the moves it likes")
end

print(("polished_cart_challenge_themes_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
