-- DIFFICULTY, LEVEL SCALING, WILD SCALING and SCALE FROM
-- (cart/runtime/battle/Scaling.lua), without the ROM: the reference (fewer
-- than three, eggs, the boxes), the shifts and the cap, the evolution rules
-- on synthetic rosters, the wild tables never lowered, Ultra and Hard by
-- badges, Off and Normal unchanged.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Scaling = require("cart.runtime.battle.Scaling")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end
local function mons(...)
  local out = {}
  for _, l in ipairs({ ... }) do out[#out + 1] = { species = "PIDGEY", level = l } end
  return out
end

-- The reference.
eq(Scaling.referenceOf(mons(30, 20, 10, 5)), 20, "the three highest: (30+20+10)/3")
eq(Scaling.referenceOf(mons(31, 30, 30)), 30, "floored")
eq(Scaling.referenceOf(mons(25, 10)), 17, "fewer than three: the mean of those")
eq(Scaling.referenceOf({}), 0, "nothing: 0")
local party = mons(20, 20, 20)
party[4] = { species = "EGG", level = 50, isEgg = true }
eq(Scaling.referenceOf(party), 20, "an egg does not count")
local fainted = mons(40, 20, 20)
fainted[1].hp = 0
eq(Scaling.referenceOf(fainted), 26, "a fainted mon counts")
local save = { party = mons(10, 10, 10), boxes = { mons(50, 50), mons(40) } }
eq(Scaling.reference(save, "party"), 10, "SCALE FROM Party")
eq(Scaling.reference(save, "boxes"), 46, "SCALE FROM Party+Box: 50, 50, 40")

-- Bosses.
eq(Scaling.isBoss({ index = 5 }), true, "Falkner is a boss")
eq(Scaling.isBoss({ index = 32 }), true, "Lyra2 is a boss")
eq(Scaling.isBoss({ index = 28 }), false, "RIVAL0 is not")
eq(Scaling.isBoss({ index = 33 }), false, "a Youngster is not")
eq(Scaling.isBoss({ index = 4 }), true, "Euna is (a named character, 2026-11-27)")
eq(Scaling.isBoss({ id = "PROF_ELM", index = 112 }), true, "Prof. Elm is (playtest 2026-11-27)")
eq(Scaling.isBoss({ index = 63 }), true, "a Kimono Girl is")
eq(Scaling.isBoss({ index = 116 }), false, "the Tower Tycoon is not (prebuilt)")
eq(Scaling.isBoss({ index = 123 }), true, "Inver is (playtest 2026-12-03: his team did not scale)")
eq(Scaling.isBoss({ index = 0 }), false, "no class is not")
-- Team Rocket's executives and Giovanni (gpicart, 2026-11-25).
for id, index in pairs(Scaling.BOSS_CLASSES) do
  eq(Scaling.isBoss({ id = id }), true, id .. " is a boss by id")
  eq(Scaling.isBoss({ index = index }), true, id .. " is a boss by index")
  eq(Scaling.isBoss(index), true, id .. " is a boss by number")
  eq(Scaling.isBoss(id), true, id .. " is a boss by name")
end
eq(Scaling.isBoss({ id = "GRUNTM", index = 40 }), false, "a grunt is not")
do
  local dir = os.getenv("POKEPORT_POLISHED_CACHE")
  if dir then
    local t = dofile(dir .. "/data/generated/trainers.lua")
    for id, index in pairs(Scaling.BOSS_CLASSES) do
      eq(t.classes[id] and t.classes[id].index, index, id .. ": the cache's index")
    end
  end
end

-- The shifts.
eq(Scaling.trainerShift({ levelScaling = "off" }, true, 30, mons(15)), 0, "Off: nothing")
eq(Scaling.trainerShift({ levelScaling = "bosses" }, true, 30, mons(13, 15)), 17, "Bosses: 30 + 2 - 15")
eq(Scaling.trainerShift({ levelScaling = "bosses" }, false, 30, mons(13, 15)), 0, "Bosses: a normal trainer stays")
eq(Scaling.trainerShift({ levelScaling = "all" }, false, 30, mons(13, 15)), 10, "All: 30 - 5 - 15")
eq(Scaling.trainerShift({ levelScaling = "all" }, true, 10, mons(13, 15)), 0, "never down")
-- Ultra's identity (ai-trainers-difficulty plan, PR 5): a boss is always
-- raised to the reference plus two, whatever LEVEL SCALING says.
eq(Scaling.trainerShift({ levelScaling = "off", difficulty = "ultra" }, true, 30, mons(13, 15)), 17,
  "Ultra, Off: a boss still goes to 30 + 2")
eq(Scaling.trainerShift({ levelScaling = "off", difficulty = "ultra" }, false, 30, mons(13, 15)), 0,
  "Ultra, Off: an ordinary trainer stays")
eq(Scaling.trainerShift({ levelScaling = "all", difficulty = "ultra" }, true, 30, mons(13, 15)), 17,
  "Ultra, All: a boss at 30 + 2 as before")
eq(Scaling.trainerShift({ levelScaling = "off", difficulty = "hard" }, true, 30, mons(13, 15)), 0,
  "Hard, Off: a boss keeps its levels")

-- Evolution.
local pokemon = {
  GASTLY = { evolutions = { { method = "EVOLVE_LEVEL", level = 25, into = "HAUNTER" } } },
  HAUNTER = { evolutions = { { method = "EVOLVE_TRADE", item = "LINKING_CORD", into = "GENGAR" } } },
  GENGAR = {},
  ONIX = { evolutions = { { method = "EVOLVE_TRADE", item = "METAL_COAT", into = "STEELIX" },
    { method = "EVOLVE_HOLDING", item = "METAL_COAT", into = "STEELIX" } } },
  STEELIX = {},
  EEVEE = { evolutions = { { method = "EVOLVE_ITEM", item = "THUNDERSTONE", into = "JOLTEON" },
    { method = "EVOLVE_ITEM", item = "WATER_STONE", into = "VAPOREON" } } },
  CHARMANDER = { evolutions = { { method = "EVOLVE_LEVEL", level = 16, into = "CHARMELEON" } } },
  CHARMELEON = { evolutions = { { method = "EVOLVE_LEVEL", level = 36, into = "CHARIZARD" } } },
  CHARIZARD = {},
  PICHU = { evolutions = { { method = "EVOLVE_HAPPINESS", into = "PIKACHU" } } },
  PIKACHU = {},
  GOLBAT = { evolutions = { { method = "EVOLVE_HAPPINESS", into = "CROBAT" } } },
  CROBAT = {},
}
eq(Scaling.evolve(pokemon, "CHARMANDER", 10, 40), "CHARIZARD", "a chain: Charmander to 40")
eq(Scaling.evolve(pokemon, "CHARMANDER", 10, 20), "CHARMELEON", "one step")
eq(Scaling.evolve(pokemon, "GASTLY", 20, 30), "HAUNTER", "Gastly to 30: Haunter")
eq(Scaling.evolve(pokemon, "HAUNTER", 30, 36), "HAUNTER", "Haunter to 36: the Cord row is the cart's 37")
eq(Scaling.evolve(pokemon, "HAUNTER", 30, 37), "GENGAR", "Haunter to 37: Gengar")
eq(Scaling.evolve(pokemon, "HAUNTER", 38, 45), "HAUNTER", "Haunter already at 38: the row's choice")
eq(Scaling.evolve(pokemon, "ONIX", 20, 34), "STEELIX", "Onix: two rows to Steelix are one target, from 34")
eq(Scaling.evolve(pokemon, "ONIX", 20, 33), "ONIX", "Onix below 34 stays")
eq(Scaling.evolve(pokemon, "ONIX", 35, 40), "ONIX", "Onix already past 34: the row's choice")
eq(Scaling.evolve(pokemon, "EEVEE", 20, 50), "EEVEE", "Eevee: several targets, stays")
eq(Scaling.evolve(pokemon, "GOLBAT", 25, 30), "CROBAT", "happiness: from 30")
eq(Scaling.evolve(pokemon, "GOLBAT", 25, 29), "GOLBAT", "happiness: under 30 stays")
eq(Scaling.evolve(pokemon, "CHARMANDER", 10, 40, { item = "EVERSTONE" }), "CHARMANDER", "an Everstone stays")
eq(Scaling.evolve(pokemon, "PICHU", 10, 40, { form = "SPIKY_EARED" }), "PICHU", "the spiky-eared Pichu stays")
eq(Scaling.evolve(pokemon, "PICHU", 10, 40), "PIKACHU", "a plain Pichu evolves (a baby)")

-- The levels of the other rows (gpicart's playtest, 2026-11-18: a Beauty's
-- Sunkern raised to 33 stayed a Sunkern).
do
  local dex = {
    SUNKERN = { evolutions = { { method = "EVOLVE_ITEM", item = "SUN_STONE", into = "SUNFLORA" } } },
    SUNFLORA = {},
    CLEFFA = { evolutions = { { method = "EVOLVE_HAPPINESS", into = "CLEFAIRY" } } },
    CLEFAIRY = { evolutions = { { method = "EVOLVE_ITEM", item = "MOON_STONE", into = "CLEFABLE" } } },
    CLEFABLE = {},
    ZUBAT = { evolutions = { { method = "EVOLVE_LEVEL", level = 22, into = "GOLBAT" } } },
    GOLBAT = { evolutions = { { method = "EVOLVE_HAPPINESS", into = "CROBAT" } } },
    CROBAT = {},
    RHYHORN = { evolutions = { { method = "EVOLVE_LEVEL", level = 42, into = "RHYDON" } } },
    RHYDON = { evolutions = { { method = "EVOLVE_TRADE", item = "PROTECTOR", into = "RHYPERIOR" } } },
    RHYPERIOR = {},
    PORYGON = { evolutions = { { method = "EVOLVE_TRADE", item = "UPGRADE", into = "PORYGON2" } } },
    PORYGON2 = { evolutions = { { method = "EVOLVE_TRADE", item = "DUBIOUS_DISC", into = "PORYGON_Z" } } },
    PORYGON_Z = {},
    SNEASEL = { evolutions = { { method = "EVOLVE_HOLDING", item = "RAZOR_CLAW", into = "WEAVILE" } } },
    WEAVILE = {},
  }
  local T = { trainer = true }
  eq(Scaling.evolve(dex, "SUNKERN", 18, 33, T), "SUNFLORA", "the Beauty's Sunkern 18 to 33: Sunflora")
  eq(Scaling.evolve(dex, "SUNKERN", 18, 29, T), "SUNKERN", "a stone row: under 30 stays")
  eq(Scaling.otherLevel(dex, "SUNKERN", dex.SUNKERN.evolutions[1]), 30, "a stone row: 30")
  eq(Scaling.evolve(dex, "CLEFFA", 5, 20, T), "CLEFAIRY", "a baby from 15")
  eq(Scaling.evolve(dex, "CLEFFA", 5, 14, T), "CLEFFA", "a baby: under 15 stays")
  eq(Scaling.evolve(dex, "CLEFFA", 5, 30, T), "CLEFABLE", "Cleffa to 30: Clefable (reached at 15, the stone at 30)")
  eq(Scaling.reachLevel(dex, "GOLBAT"), 22, "Golbat is reached at 22")
  eq(Scaling.evolve(dex, "GOLBAT", 25, 31, T), "GOLBAT", "Golbat: not before 22 + 10")
  eq(Scaling.evolve(dex, "GOLBAT", 25, 32, T), "CROBAT", "Golbat to 32: Crobat")
  eq(Scaling.evolve(dex, "RHYDON", 42, 50, T), "RHYDON", "Rhydon, reached at 42: not before 52")
  eq(Scaling.evolve(dex, "RHYHORN", 30, 52, T), "RHYPERIOR", "Rhyhorn to 52: Rhyperior")
  eq(Scaling.evolve(dex, "PORYGON", 20, 40, T), "PORYGON2", "a trade row from 37, one stage")
  eq(Scaling.evolve(dex, "PORYGON", 20, 47, T), "PORYGON_Z", "the next trade row 37 + 10")
  eq(Scaling.evolve(dex, "SNEASEL", 20, 33, T), "SNEASEL", "a held item row: under 34 stays")
  eq(Scaling.evolve(dex, "SNEASEL", 20, 34, T), "WEAVILE", "a held item row from 34")
end

-- The trainer rules of 2026-11-15 (catch-up, fixed targets, Tyrogue).
-- Without `trainer` (Rogue's env.evolve) today's rule stays: the cases
-- above.
pokemon.MAREEP = { evolutions = { { method = "EVOLVE_LEVEL", level = 15, into = "FLAAFFY" } } }
pokemon.FLAAFFY = { evolutions = { { method = "EVOLVE_LEVEL", level = 30, into = "AMPHAROS" } } }
pokemon.AMPHAROS = {}
pokemon.GLOOM = { evolutions = { { method = "EVOLVE_ITEM", item = "LEAF_STONE", into = "VILEPLUME" },
  { method = "EVOLVE_ITEM", item = "SUN_STONE", into = "BELLOSSOM" } } }
pokemon.VILEPLUME, pokemon.BELLOSSOM = {}, {}
pokemon.SCYTHER = { evolutions = { { method = "EVOLVE_TRADE", item = "METAL_COAT", into = "SCIZOR" },
  { method = "EVOLVE_HOLDING", item = "HARD_STONE", into = "KLEAVOR" } } }
pokemon.SCIZOR, pokemon.KLEAVOR = {}, {}
pokemon.TYROGUE = { evolutions = {
  { method = "EVOLVE_STAT", level = 20, comparison = "ATK_LT_DEF", into = "HITMONCHAN" },
  { method = "EVOLVE_STAT", level = 20, comparison = "ATK_GT_DEF", into = "HITMONLEE" },
  { method = "EVOLVE_STAT", level = 20, comparison = "ATK_EQ_DEF", into = "HITMONTOP" } } }
pokemon.HITMONCHAN, pokemon.HITMONLEE, pokemon.HITMONTOP = {}, {}, {}
for _, e in ipairs({ "JOLTEON", "VAPOREON", "FLAREON", "ESPEON", "UMBREON", "LEAFEON", "GLACEON", "SYLVEON" }) do
  pokemon[e] = {}
  local rows = pokemon.EEVEE.evolutions
  if e ~= "JOLTEON" and e ~= "VAPOREON" then rows[#rows + 1] = { method = "EVOLVE_ITEM", item = e .. "_STONE", into = e } end
end
local T = { trainer = true }
eq(Scaling.evolve(pokemon, "MAREEP", 15, 48), "MAREEP", "today's rule: Mareep already at 15 stays")
eq(Scaling.evolve(pokemon, "MAREEP", 15, 48, T), "AMPHAROS", "catch-up: Mareep 15 to 48 is Ampharos")
eq(Scaling.evolve(pokemon, "MAREEP", 15, 29, T), "FLAAFFY", "catch-up: to 29, Flaaffy")
eq(Scaling.evolve(pokemon, "HAUNTER", 39, 46, T), "GENGAR", "catch-up: Haunter 39 to 46, Gengar")
eq(Scaling.evolve(pokemon, "ONIX", 35, 40, T), "STEELIX", "catch-up: Onix 35 to 40, Steelix")
eq(Scaling.evolve(pokemon, "HAUNTER", 30, 36, T), "HAUNTER", "catch-up: 36 is still under the Cord's 37")
eq(Scaling.evolve(pokemon, "GLOOM", 25, 29, T), "GLOOM", "fixed target: under 30 stays")
eq(Scaling.evolve(pokemon, "GLOOM", 30, 34, T), "VILEPLUME", "fixed target: Gloom, Vileplume")
eq(Scaling.evolve(pokemon, "GLOOM", 30, 50), "GLOOM", "today's rule: Gloom stays")
eq(Scaling.evolve(pokemon, "SCYTHER", 30, 40, T), "SCIZOR", "fixed target: Scyther, Scizor")
eq(Scaling.evolve(pokemon, "SCYTHER", 30, 40, { trainer = true, item = "EVERSTONE" }), "SCYTHER",
  "an Everstone still stays")
local e1 = Scaling.evolve(pokemon, "EEVEE", 20, 40, { trainer = true, seed = 4 * 131 + 1 })
local e2 = Scaling.evolve(pokemon, "EEVEE", 25, 45, { trainer = true, seed = 4 * 131 + 1 })
eq(e1 ~= "EEVEE", true, "Eevee: a trainer's one")
eq(e1, e2, "Eevee: the same trainer, the same one")
local seen = {}
for seed = 0, 7 do seen[Scaling.evolve(pokemon, "EEVEE", 20, 40, { trainer = true, seed = seed })] = true end
local kinds = 0
for _ in pairs(seen) do kinds = kinds + 1 end
eq(kinds, 8, "Eevee: eight seeds, the eight targets")
eq(Scaling.evolve(pokemon, "EEVEE", 20, 29, { trainer = true, seed = 3 }), "EEVEE", "Eevee: under 30 stays")
eq(Scaling.evolve(pokemon, "TYROGUE", 10, 30, { trainer = true, stats = { attack = 40, defense = 30 } }), "HITMONLEE",
  "Tyrogue: Attack above, Hitmonlee")
eq(Scaling.evolve(pokemon, "TYROGUE", 10, 30, { trainer = true, stats = { attack = 30, defense = 40 } }), "HITMONCHAN",
  "Tyrogue: below, Hitmonchan")
eq(Scaling.evolve(pokemon, "TYROGUE", 10, 30, { trainer = true, stats = { attack = 30, defense = 30 } }), "HITMONTOP",
  "Tyrogue: equal, Hitmontop")
eq(Scaling.evolve(pokemon, "TYROGUE", 10, 19, { trainer = true, stats = { attack = 40, defense = 30 } }), "TYROGUE",
  "Tyrogue: under 20 stays")
eq(Scaling.evolve(pokemon, "TYROGUE", 10, 30), "TYROGUE", "today's rule: Tyrogue stays")
local chain = { "CHARMANDER" }
Scaling.evolve(pokemon, "CHARMANDER", 10, 40, { trainer = true, chain = chain })
eq(table.concat(chain, ","), "CHARMANDER,CHARMELEON,CHARIZARD", "the chain is recorded")

-- B: the new moves.
local MOVES = {
  GUST = { power = 40, pp = 35 }, MUD_SLAP = { power = 20, pp = 10 }, QUICK_ATTACK = { power = 40, pp = 30 },
  ROOST = { power = 0, pp = 10 }, WING_ATTACK = { power = 60, pp = 35 }, AIR_SLASH = { power = 75, pp = 15 },
  HURRICANE = { power = 110, pp = 10 }, AGILITY = { power = 0, pp = 30 }, TACKLE = { power = 35, pp = 35 },
  HYPNOSIS = { power = 0, pp = 20 }, LEER = { power = 0, pp = 30 }, EMBER = { power = 40, pp = 25 },
  FLAMETHROWER = { power = 90, pp = 15 }, SLASH = { power = 70, pp = 20 }, DRAGON_BREATH = { power = 60, pp = 20 },
  SEISMIC_TOSS = { power = 1, pp = 20, effect = "EFFECT_LEVEL_DAMAGE" },
  NIGHT_SHADE = { power = 1, pp = 15, effect = "EFFECT_LEVEL_DAMAGE" },
  DAZZLING_GLEAM = { power = 80, pp = 10 }, FRESH_SNACK = { power = 0, pp = 10 },
  TOXIC = { power = 0, pp = 10 }, THUNDER_WAVE = { power = 0, pp = 20 },
}
local function moveDef(id) return MOVES[id] end
local function makeMove(id) return { id = id, pp = MOVES[id].pp, maxPp = MOVES[id].pp } end
local function set(...)
  local out = {}
  for _, id in ipairs({ ... }) do out[#out + 1] = makeMove(id) end
  return out
end
local function ids(moves)
  local out = {}
  for _, m in ipairs(moves) do out[#out + 1] = m.id end
  return table.concat(out, ",")
end
local ms = set("GUST", "MUD_SLAP", "QUICK_ATTACK", "ROOST")
eq(Scaling.addMoves(ms, { "HURRICANE", "AIR_SLASH", "WING_ATTACK" }, moveDef, makeMove), 2, "two at most")
eq(ids(ms), "AIR_SLASH,HURRICANE,QUICK_ATTACK,ROOST",
  "the weakest attacks go (Mud-Slap, then the first 40), Roost stays")
ms = set("GUST", "MUD_SLAP", "QUICK_ATTACK", "ROOST")
Scaling.addMoves(ms, { "AGILITY", "TACKLE", "WING_ATTACK" }, moveDef, makeMove)
eq(ids(ms), "WING_ATTACK,TACKLE,QUICK_ATTACK,ROOST", "a status candidate needs a free slot; Tackle beats Mud-Slap")
ms = set("FLAMETHROWER", "SLASH", "AIR_SLASH", "ROOST")
eq(Scaling.addMoves(ms, { "TACKLE", "GUST" }, moveDef, makeMove), 0, "an attack never replaces a stronger one")
ms = set("HYPNOSIS", "LEER", "ROOST", "AGILITY")
eq(Scaling.addMoves(ms, { "HURRICANE" }, moveDef, makeMove), 0, "a row of status moves is never touched")
ms = set("GUST", "ROOST")
Scaling.addMoves(ms, { "AGILITY", "HURRICANE", "AIR_SLASH" }, moveDef, makeMove)
eq(ids(ms), "GUST,ROOST,AGILITY,HURRICANE", "free slots first, any kind")
ms = set("GUST", "MUD_SLAP", "QUICK_ATTACK")
Scaling.addMoves(ms, { "GUST", "HURRICANE", "AIR_SLASH" }, moveDef, makeMove)
eq(ids(ms), "GUST,AIR_SLASH,QUICK_ATTACK,HURRICANE", "a known move is skipped; two of the row stay")
-- Cap's Blissey (gpicart's playtest, 2026-11-26): Seismic Toss's power 1
-- is not its damage, so Dazzling Gleam must not take its slot.
ms = set("FRESH_SNACK", "SEISMIC_TOSS", "TOXIC", "THUNDER_WAVE")
eq(Scaling.addMoves(ms, { "DAZZLING_GLEAM" }, moveDef, makeMove), 0, "a fixed-damage attack is never replaced")
ms = set("GUST", "NIGHT_SHADE", "ROOST", "AGILITY")
Scaling.addMoves(ms, { "HURRICANE" }, moveDef, makeMove)
eq(ids(ms), "HURRICANE,NIGHT_SHADE,ROOST,AGILITY", "a real attack goes before Night Shade")
ms = set("GUST", "ROOST", "AGILITY", "TACKLE")
eq(Scaling.addMoves(ms, { "SEISMIC_TOSS" }, moveDef, makeMove), 0, "a fixed-damage candidate needs a free slot")

pokemon.CHARMELEON.evolutionMove = nil
pokemon.CHARIZARD.evolutionMove = "SLASH"
pokemon.CHARIZARD.levelMoves = { { level = 1, move = "EMBER" }, { level = 30, move = "DRAGON_BREATH" },
  { level = 38, move = "FLAMETHROWER" }, { level = 50, move = "HURRICANE" } }
eq(table.concat(Scaling.levelCandidates(pokemon, { "CHARMANDER", "CHARMELEON", "CHARIZARD" }, 20, 40), ","),
  "SLASH,FLAMETHROWER,DRAGON_BREATH", "the evolution move, then the level moves on the way, newest first")

-- DIFFICULTY.
eq(Scaling.difficultyShare("normal", 5), 0, "Normal: nothing")
eq(Scaling.difficultyShare("ultra", 0), 3, "Ultra: all")
eq(Scaling.difficultyShare("hard", 0), 1, "Hard at Falkner: a third")
eq(Scaling.difficultyShare("hard", 1), 2, "Hard at Bugsy: two thirds")
eq(Scaling.difficultyShare("hard", 2), 3, "Hard from Whitney: all")
local evs = { hp = 32, attack = 0, defense = 0, speed = 0, specialAttack = 0, specialDefense = 0 }
local dvs = { hp = 15, attack = 3, defense = 3, speed = 3, specialAttack = 3, specialDefense = 3 }
Scaling.toughen(evs, dvs, 1)
eq(evs.attack, 84, "a third: 84 EVs")
eq(evs.hp, 84, "the row's 32 HP raised to 84")
eq(dvs.attack, 5, "a third: DV 5")
eq(dvs.hp, 15, "a DV above stays")
Scaling.toughen(evs, dvs, 3)
eq(evs.specialDefense, 252, "Ultra: 252")
eq(dvs.speed, 15, "Ultra: DV 15")

-- The whole pass on a team.
local function team(levels, species)
  local out = {}
  for i, l in ipairs(levels) do
    out[i] = { species = species or "CHARMANDER", level = l,
      statExp = { hp = 0, attack = 0, defense = 0, speed = 0, specialAttack = 0, specialDefense = 0 },
      dvs = { hp = 0, attack = 0, defense = 0, speed = 0, specialAttack = 0, specialDefense = 0 } }
  end
  return out
end
local rebuilt, restated = {}, 0
local env = {
  save = { party = mons(30, 30, 30) }, badges = 0, pokemon = pokemon,
  rebuild = function(mon, species, level, keep) mon.species, mon.level = species, level rebuilt[#rebuilt + 1] = keep end,
  restat = function() restated = restated + 1 end,
}
local falkner = { class = { index = 5 }, trainer = { party = { { species = "CHARMANDER", moves = { "SCRATCH" } }, { species = "CHARMANDER" } } } }
env.settings = { difficulty = "normal", levelScaling = "off" }
local t = team({ 9, 13 })
eq(Scaling.trainerParty(falkner, t, env), 0, "Off and Normal: no raise")
eq(t[2].level, 13, "Off: the level stays")
eq(t[2].cartRaisedFrom, nil, "Off: not marked raised")
eq(restated, 0, "Off and Normal: nothing restated")
env.settings = { difficulty = "ultra", levelScaling = "bosses" }
t = team({ 9, 13 })
eq(Scaling.trainerParty(falkner, t, env), 19, "Bosses at reference 30: 30 + 2 - 13")
eq(t[1].level, 28, "every mon the same: 9 + 19")
eq(t[2].level, 32, "the ace at 32")
eq(t[2].species, "CHARMELEON", "Charmander to 32: Charmeleon")
eq(rebuilt[1], true, "a row with moves keeps them")
eq(rebuilt[2], false, "a row without moves takes the level's")
eq(t[1].statExp.attack, 252, "Ultra on the boss")
eq(t[2].cartScaledEvolved, "CHARMANDER", "an evolved mon is marked")
eq(t[1].cartRaisedFrom, 9, "a raised mon keeps its ROM level (TrainerBag.lua)")

-- Playtest (2026-11-16, 2026-12-08): Lyra's first battle (Elm's lab, one
-- row per starter: LYRA1_1 to LYRA1_3) and Silver's first (Cherrygrove,
-- RIVAL0) keep their levels on every LEVEL SCALING row and have no EVs on
-- any DIFFICULTY.  Lyra's second (Route 34, LYRA1_4) is raised and toughened.
do
  local function trainer(classId, index, id)
    return { class = { id = classId, index = index }, trainer = { id = id, party = { { species = "CHARMANDER" } } } }
  end
  local function lyra(id) return trainer("LYRA1", 31, id) end
  local lyra1, lyra2 = lyra("LYRA1_1"), lyra("LYRA1_4")
  for _, difficulty in ipairs({ "normal", "hard", "ultra" }) do
    for _, mode in ipairs({ "bosses", "all" }) do
      env.settings = { difficulty = difficulty, levelScaling = mode }
      for _, id in ipairs({ "LYRA1_1", "LYRA1_2", "LYRA1_3" }) do
        local l = team({ 5 })
        local what = id .. " (" .. difficulty .. ", " .. mode .. ")"
        eq(Scaling.trainerParty(lyra(id), l, env), 0, what .. ": no raise")
        eq(l[1].level, 5, id .. ": her Pokemon stays at 5")
        eq(l[1].statExp.attack, 0, what .. ": no EVs")
      end
      for member = 1, 3 do
        local r = team({ 5 })
        local what = "Silver's Cherrygrove battle " .. member .. " (" .. difficulty .. ", " .. mode .. ")"
        eq(Scaling.trainerParty(trainer("RIVAL0", 28, "RIVAL0" .. member), r, env), 0, what .. ": no raise")
        eq(r[1].level, 5, "his Pokemon stays at 5")
        eq(r[1].statExp.attack, 0, what .. ": no EVs")
      end
    end
  end
  env.settings = { difficulty = "ultra", levelScaling = "bosses" }
  local l1 = team({ 5 })
  eq(Scaling.trainerParty(lyra1, l1, env), 0, "Lyra's first battle: no raise")
  local l2 = team({ 5 })
  eq(Scaling.trainerParty(lyra2, l2, env) > 0, true, "Lyra's second battle is raised")
  eq(l2[1].statExp.attack, 252, "and toughened by DIFFICULTY")
  env.settings = { difficulty = "hard", levelScaling = "all" }
  local silver2 = Scaling.trainerParty(trainer("RIVAL1", 29, "RIVAL1_1"), team({ 5 }), env)
  eq(silver2 > 0, true, "Silver's second battle is raised")
  eq(Scaling.noRaise(lyra1) and not Scaling.noRaise(lyra2) and not Scaling.noRaise(nil), true, "noRaise")
  local byClass = Scaling.noRaise({ class = 28 }) and Scaling.noRaise({ class = "RIVAL0" })
  eq(byClass and not Scaling.noRaise({ class = 29 }), true, "noRaise by RIVAL0's class")
  local cap1 = { class = { index = 300, boss = true }, trainer = { id = "CAP_1", party = { { species = "CHARMANDER" } } } }
  local c1 = team({ 5 })
  Scaling.trainerParty(cap1, c1, env)
  eq(c1[1].statExp.attack, 0, "Cap's first battle: DIFFICULTY leaves its EVs")
  -- Nor its levels, on any DIFFICULTY (gpicart's playtest, 2026-12-31).
  for _, difficulty in ipairs({ "normal", "hard", "ultra" }) do
    env.settings = { difficulty = difficulty, levelScaling = "all" }
    local c = team({ 7, 8 })
    eq(Scaling.trainerParty(cap1, c, env), 0, "Cap's first battle: no raise (" .. difficulty .. ")")
    eq(c[1].level * 10 + c[2].level, 78, "his two stay at 7 and 8")
  end
end

-- B on the team pass: a boss row with moves, evolved, takes new moves; a
-- small raise without an evolution leaves them.
local function bteam(levels)
  local out = team(levels)
  for _, mon in ipairs(out) do mon.moves = set("EMBER", "TACKLE", "LEER", "MUD_SLAP") end
  return out
end
env.moveDef, env.makeMove = moveDef, makeMove
env.rebuild = function(mon, species, level) mon.species, mon.level = species, level end
env.settings = { difficulty = "normal", levelScaling = "bosses" }
env.save = { party = mons(38, 38, 38) }
t = bteam({ 25, 20 })
eq(Scaling.trainerParty(falkner, t, env), 15, "Bosses at 38: 38 + 2 - 25")
eq(t[1].species, "CHARIZARD", "Charmander 25 to 40: Charizard")
eq(ids(t[1].moves), "EMBER,FLAMETHROWER,LEER,SLASH", "Normal: the evolution move and the newest level move")
env.save = { party = mons(29, 29, 29) }
t = bteam({ 26 })
t[1].species = "CHARMELEON"
eq(Scaling.trainerParty(falkner, t, env), 5, "a raise of 5")
eq(ids(t[1].moves), "EMBER,TACKLE,LEER,MUD_SLAP", "under 6 without evolving: the row's moves")
env.save = { party = mons(32, 32, 32) }
t = bteam({ 26 })
t[1].species = "CHARMELEON"
pokemon.CHARMELEON.levelMoves = { { level = 30, move = "SLASH" } }
eq(Scaling.trainerParty(falkner, t, env), 8, "a raise of 8")
eq(t[1].species, "CHARMELEON", "no evolution at 34")
eq(ids(t[1].moves), "EMBER,TACKLE,LEER,SLASH", "6 or more: new moves without evolving")
env.save = { party = mons(29, 29, 29) }
t = bteam({ 26 })
t[1].species = "CHARMELEON"
eq(Scaling.trainerParty(falkner, t, env), 5, "a raise of 5 again")
eq(ids(t[1].moves), "EMBER,TACKLE,LEER,SLASH", "under 6 past a level move: the move learned on the way")
env.pickMoves = function() return { "HURRICANE" } end
t = bteam({ 26 })
t[1].species = "CHARMELEON"
Scaling.trainerParty(falkner, t, env)
eq(ids(t[1].moves), "EMBER,TACKLE,LEER,HURRICANE", "under 6 on Hard: the picker's moves")
env.pickMoves = nil
env.save = { party = mons(32, 32, 32) }
env.pickMoves = function(_species, _level) return { "HURRICANE", "DRAGON_BREATH", "AGILITY" } end
t = bteam({ 26 })
t[1].species = "CHARMELEON"
Scaling.trainerParty(falkner, t, env)
eq(ids(t[1].moves), "EMBER,DRAGON_BREATH,LEER,HURRICANE", "Hard: the picker's moves")
local row = falkner.trainer.party[2]
t = bteam({ 25, 26 })
Scaling.trainerParty(falkner, t, env)
eq(ids(t[2].moves), "EMBER,TACKLE,LEER,MUD_SLAP", "a row without moves is not B's (Sets does it later)")
env.pickMoves = nil
env.save = { party = mons(30, 30, 30) }
local youngster = { class = { index = 33 }, trainer = { party = { { species = "CHARMANDER" } } } }
env.settings = { difficulty = "ultra", levelScaling = "all" }
t = team({ 4 })
eq(Scaling.trainerParty(youngster, t, env), 21, "All, a Youngster: 30 - 5 - 4")
eq(t[1].level, 25, "at 25")
eq(t[1].statExp.attack, 0, "Ultra leaves a normal trainer alone")
env.save = { party = mons(100, 100, 100) }
env.settings = { levelScaling = "bosses" }
t = team({ 95 })
Scaling.trainerParty(falkner, t, env)
eq(t[1].level, 100, "capped at 100")
local tower = { class = { index = 5 }, trainer = { party = { { species = "CHARMANDER", stats = {} } } } }
t = team({ 10 })
eq(Scaling.trainerParty(tower, t, env), 0, "a prebuilt team is left alone")

-- Hard and Ultra with no raise (PR 5): an ordinary trainer's Pokemon past
-- its evolution level evolves; the jokes, an Everstone or an Eviolite, a
-- boss, Normal and the trainers before the first badge keep the ROM's row.
do
  local function ordinary(classId, trainerId, rows)
    return { class = { index = 33, id = classId }, trainer = { id = trainerId, party = rows or { { species = "CHARMANDER" } } } }
  end
  local function one(species, level, item)
    local m = team({ level }, species)
    m[1].item = item
    return m
  end
  local e = {
    save = { party = mons(10, 10, 10) }, badges = 3, pokemon = pokemon,
    rebuild = function(mon, species, level) mon.species, mon.level = species, level end,
    restat = function() end,
    settings = { difficulty = "hard", levelScaling = "off" },
  }
  local m = one("CHARMANDER", 40)
  eq(Scaling.trainerParty(ordinary("YOUNGSTER", "JOEY"), m, e), 0, "Hard, Off: no raise")
  eq(m[1].species, "CHARIZARD", "Hard: a Charmander at 40 is a Charizard")
  eq(m[1].level, 40, "  at its own level")
  eq(m[1].cartScaledEvolved, "CHARMANDER", "  marked as evolved by the rules")
  eq(m[1].cartRaisedFrom, nil, "  not marked raised")
  m = one("CHARMANDER", 15)
  Scaling.trainerParty(ordinary("YOUNGSTER", "JOEY"), m, e)
  eq(m[1].species, "CHARMANDER", "a Charmander at 15 stays")
  m = one("ONIX", 40)
  Scaling.trainerParty(ordinary("HIKER", "ANTHONY"), m, e)
  eq(m[1].species, "STEELIX", "a trade row at 40: past 34, evolves")
  m = one("ONIX", 30)
  Scaling.trainerParty(ordinary("HIKER", "ANTHONY"), m, e)
  eq(m[1].species, "ONIX", "a trade row at 30 stays")
  e.settings = { difficulty = "ultra", levelScaling = "off" }
  m = one("CHARMANDER", 40)
  Scaling.trainerParty(ordinary("YOUNGSTER", "JOEY"), m, e)
  eq(m[1].species, "CHARIZARD", "Ultra too")
  m = one("CHARMANDER", 40, "EVERSTONE")
  Scaling.trainerParty(ordinary("YOUNGSTER", "JOEY"), m, e)
  eq(m[1].species, "CHARMANDER", "an Everstone keeps it")
  m = one("CHARMANDER", 40, "EVIOLITE")
  Scaling.trainerParty(ordinary("YOUNGSTER", "JOEY"), m, e)
  eq(m[1].species, "CHARMANDER", "an Eviolite keeps it")
  m = one("CHARMANDER", 59)
  Scaling.trainerParty(ordinary("POKEFANM", "CARTER"), m, e)
  eq(m[1].species, "CHARMANDER", "Carter's starters stay")
  pokemon.MAGIKARP = { evolutions = { { method = "EVOLVE_LEVEL", level = 20, into = "GYARADOS" } } }
  pokemon.GYARADOS = {}
  pokemon.METAPOD = { evolutions = { { method = "EVOLVE_LEVEL", level = 10, into = "BUTTERFREE" } } }
  pokemon.BUTTERFREE = {}
  m = one("MAGIKARP", 50)
  Scaling.trainerParty(ordinary("FISHER", "VIRGIL"), m, e)
  eq(m[1].species, "MAGIKARP", "a Fisher's Magikarp stays")
  m = one("MAGIKARP", 50)
  Scaling.trainerParty(ordinary("SWIMMERM", "HAROLD"), m, e)
  eq(m[1].species, "GYARADOS", "a Swimmer's Magikarp at 50 does not")
  m = one("METAPOD", 60)
  Scaling.trainerParty(ordinary("BUG_MANIAC", "STACEY"), m, e)
  eq(m[1].species, "METAPOD", "a Bug Maniac's cocoon stays")
  m = one("CHARMANDER", 40)
  Scaling.trainerParty(ordinary("BUG_MANIAC", "STACEY"), m, e)
  eq(m[1].species, "CHARIZARD", "  (the class's other Pokemon do not)")
  m = one("CHARMANDER", 40)
  e.settings = { difficulty = "normal", levelScaling = "off" }
  Scaling.trainerParty(ordinary("YOUNGSTER", "JOEY"), m, e)
  eq(m[1].species, "CHARMANDER", "Normal keeps Polished's row")
  e.settings = { difficulty = "hard", levelScaling = "off" }
  e.badges = 0
  m = one("CHARMANDER", 40)
  Scaling.trainerParty(ordinary("YOUNGSTER", "JOEY"), m, e)
  eq(m[1].species, "CHARMANDER", "before the first badge: the ROM's row")
  e.badges = 3
  m = one("CHARMANDER", 40)
  Scaling.trainerParty({ class = { index = 5 }, trainer = { party = { { species = "CHARMANDER" } } } }, m, e)
  eq(m[1].species, "CHARMANDER", "Hard, Off: a boss keeps its rows")
  -- A row with its own moves keeps them, with the set picker's new ones.
  local moveDef2 = function(id) return ({ SCRATCH = { power = 40 }, FLAMETHROWER = { power = 90 } })[id] end
  e.moveDef, e.makeMove = moveDef2, function(id) return { id = id } end
  e.pickMoves = function() return { "FLAMETHROWER" } end
  m = one("CHARMANDER", 40)
  m[1].moves = { { id = "SCRATCH" }, { id = "GROWL" } }
  Scaling.trainerParty(ordinary("YOUNGSTER", "JOEY", { { species = "CHARMANDER", moves = { "SCRATCH", "GROWL" } } }), m, e)
  eq(ids(m[1].moves), "SCRATCH,GROWL,FLAMETHROWER", "the row's moves and the picker's new one")
end

-- Signature Pokemon never evolve (gpicart's playtest, 2026-12-03: Yellow's
-- Chuchu raised with her team came out a Raichu).
do
  pokemon.PIKACHU = { evolutions = { { method = "EVOLVE_ITEM", item = "THUNDERSTONE", into = "RAICHU" } } }
  pokemon.RAICHU = {}
  local function pika(level, form, dvsForm)
    local m = team({ level }, "PIKACHU")
    m[1].form = form
    if dvsForm then m[1].dvs.form = dvsForm end
    return m
  end
  local e = {
    save = { party = mons(60, 60, 60) }, badges = 8, pokemon = pokemon,
    rebuild = function(mon, species, level) mon.species, mon.level = species, level end,
    restat = function() end,
    settings = { difficulty = "normal", levelScaling = "all" },
  }
  local yellow = { class = { index = 300, boss = true, id = "YELLOW" },
    trainer = { id = "YELLOW1", party = { { species = "PIKACHU", form = "PIKACHU_YELLOW_FORM" } } } }
  local m = pika(30, "PIKACHU_YELLOW_FORM")
  eq(Scaling.trainerParty(yellow, m, e) > 0, true, "Yellow's team is raised")
  eq(m[1].species, "PIKACHU", "  her Chuchu stays a Pikachu")
  eq(m[1].cartScaledEvolved, nil, "  not marked evolved")
  eq(m[1].level > 30, true, "  but at the raised level")
  m = pika(30, nil, "PIKACHU_YELLOW_FORM")
  Scaling.trainerParty(yellow, m, e)
  eq(m[1].species, "PIKACHU", "  the form on the DVs only")
  m = pika(30)
  Scaling.trainerParty(yellow, m, e)
  eq(m[1].species, "PIKACHU", "  the form on the ROM's row only")
  local plain = { class = { index = 300, boss = true, id = "YELLOW" }, trainer = { id = "X", party = { { species = "PIKACHU" } } } }
  m = pika(30)
  Scaling.trainerParty(plain, m, e)
  eq(m[1].species, "RAICHU", "a plain Pikachu raised past 30 still evolves")
  for _, form in ipairs({ "PIKACHU_RED_FORM", "PIKACHU_SPARK_FORM", "PIKACHU_SURF_FORM", "PIKACHU_FLY_FORM" }) do
    eq(Scaling.evolve(pokemon, "PIKACHU", 30, 70, { trainer = true, form = form }), "PIKACHU", form .. " never evolves")
  end
  eq(Scaling.evolve(pokemon, "PIKACHU", 30, 70, { trainer = true }), "RAICHU", "a plain one does")
  pokemon.PICHU = { evolutions = { { method = "EVOLVE_HAPPINESS", into = "PIKACHU" } } }
  eq(Scaling.evolve(pokemon, "PICHU", 30, 70, { trainer = true, form = "PICHU_SPIKY_EARED_FORM" }), "PICHU",
    "the spiky-eared Pichu stays")
  -- The Pokefans' Pikachu: raised and on Hard unraised.
  local joshua = { class = { index = 33, id = "POKEFANM" }, trainer = { id = "JOSHUA", party = { { species = "PIKACHU" } } } }
  m = pika(40)
  Scaling.trainerParty(joshua, m, e)
  eq(m[1].species, "PIKACHU", "Joshua's Pikachu raised stays")
  e.settings = { difficulty = "hard", levelScaling = "off" }
  m = pika(54)
  Scaling.trainerParty(joshua, m, e)
  eq(m[1].species, "PIKACHU", "  and on Hard at its own 54")
  local ruth = { class = { index = 33, id = "POKEFANF" }, trainer = { id = "RUTH", party = { { species = "PIKACHU" } } } }
  m = pika(54)
  Scaling.trainerParty(ruth, m, e)
  eq(m[1].species, "PIKACHU", "Ruth's too")
  m = team({ 40 }, "CHARMANDER")
  Scaling.trainerParty(joshua, m, e)
  eq(m[1].species, "CHARIZARD", "  (a Pokefan's other Pokemon do)")
  local twins = { class = { index = 33, id = "TWINS" }, trainer = { id = "DAYANDDANI1", party = { { species = "PIKACHU" } } } }
  m = pika(54)
  Scaling.trainerParty(twins, m, e)
  eq(m[1].species, "RAICHU", "another class's plain Pikachu evolves on Hard")
end

-- Wild.
eq(Scaling.wildLevel(3, 4, 30), 19, "the table's top at 30 - 10: 3 + 16")
eq(Scaling.wildLevel(4, 4, 30), 20, "the top at 20")
eq(Scaling.wildLevel(4, 4, 10), 4, "never down")
eq(Scaling.wildLevel(30, 20, 40), 30, "a slot above the table stops at reference - 10")
eq(Scaling.wildLevel(25, 20, 40), 30, "and is not pushed past it")
-- The Bug-Catching Contest's top: the highest `max` of its rows (playtest
-- 2026-11-17: the contest follows WILD SCALING).
do
  local data = { gen2Encounters = { bugContest = {
    { species = "CATERPIE", chance = 20, min = 7, max = 18 },
    { species = "PINSIR", chance = 5, min = 13, max = 14 },
  } } }
  eq(Scaling.contestTop(data), 18, "the contest's top level")
end
eq(Scaling.wildLevel(95, 95, 200), 100, "capped at 100")
eq(Scaling.highest({ { level = 3 }, { level = 7 }, { day = { level = 9 }, nite = { level = 4 } } }), 9,
  "the highest, rods' day and nite too")
local tables = { grass = { R29 = { slots = { DAY = { { level = 2 }, { level = 4 } }, NITE = { { level = 6 } } } } },
  water = { R29 = { slots = { { level = 10 } } } } }
eq(Scaling.highest(Scaling.rolledSlots(tables, { mapId = "R29", terrain = "grass", daytime = "DAY" })), 4,
  "grass by day")
eq(Scaling.highest(Scaling.rolledSlots(tables, { mapId = "R29", terrain = "grass", daytime = "DARK" })), 6,
  "DARK reads NITE")
eq(Scaling.highest(Scaling.rolledSlots(tables, { mapId = "R29", terrain = "water" })), 10, "the water list")

-- WILD SCALING evolves the rare slots (ai-wild plan, PR 4).
eq(Scaling.isRareSlot("grass", 3), false, "grass slot 3 (20%): common")
eq(Scaling.isRareSlot("grass", 4), true, "grass slot 4 (10%): rare")
eq(Scaling.isRareSlot("grass", 7), true, "grass slot 7 (2%): rare")
eq(Scaling.isRareSlot("water", 2), false, "water slot 2 (30%): common")
eq(Scaling.isRareSlot("water", 3), true, "water slot 3 (10%): rare")
eq(Scaling.isRareSlot("grass", nil), false, "no slot: not rare")
local rod = { { species = "MAGIKARP" }, { species = "GOLDEEN" }, { day = { species = "POLIWAG" }, nite = { species = "POLIWHIRL" } } }
eq(Scaling.isLastEntry(rod, "POLIWAG", false), true, "the rod's last entry, by day")
eq(Scaling.isLastEntry(rod, "POLIWHIRL", true), true, "and by night")
eq(Scaling.isLastEntry(rod, "GOLDEEN", false), false, "not the last")
eq(Scaling.isLastEntry({ { species = "ZUBAT" }, { species = "ZUBAT" } }, "ZUBAT"), false,
  "a last entry that repeats a common one: not rare")
local POKE = {
  PIDGEY = { evolutions = { { method = "EVOLVE_LEVEL", level = 18, into = "PIDGEOTTO" } } },
  PIDGEOTTO = { evolutions = { { method = "EVOLVE_LEVEL", level = 36, into = "PIDGEOT" } } },
  PIDGEOT = { evolutions = {} },
  EEVEE = { evolutions = { { method = "EVOLVE_ITEM", item = "FIRE_STONE", into = "FLAREON" },
    { method = "EVOLVE_ITEM", item = "WATER_STONE", into = "VAPOREON" },
    { method = "EVOLVE_ITEM", item = "THUNDERSTONE", into = "JOLTEON" } } },
}
for _, t2 in ipairs({ "JOLTEON", "VAPOREON", "FLAREON", "ESPEON", "UMBREON", "LEAFEON", "GLACEON", "SYLVEON" }) do
  POKE[t2] = { evolutions = {} }
  local ev = POKE.EEVEE.evolutions
  local found = false
  for _, r in ipairs(ev) do if r.into == t2 then found = true end end
  if not found then ev[#ev + 1] = { method = "EVOLVE_HAPPINESS", into = t2 } end
end
eq(Scaling.wildEvolve(POKE, "PIDGEY", 3, 40, "ROUTE_29"), "PIDGEOT", "a Pidgey raised 3 -> 40: Pidgeot")
eq(Scaling.wildEvolve(POKE, "PIDGEY", 3, 20, "ROUTE_29"), "PIDGEOTTO", "3 -> 20: Pidgeotto, never past the level")
eq(Scaling.wildEvolve(POKE, "PIDGEY", 20, 20, "ROUTE_29"), "PIDGEY",
  "no raise: no change (no catch-up without a raise)")
local e12 = Scaling.wildEvolve(POKE, "EEVEE", 20, 40, "ROUTE_29")
eq(Scaling.wildEvolve(POKE, "EEVEE", 20, 40, "ROUTE_29"), e12, "Eevee: the same target on the same map")
eq(e12 ~= "EEVEE", true, "Eevee evolves past 34 (" .. tostring(e12) .. ")")
-- Common slots: each evolution level Scaling.COMMON_EVOLVE_DELAY later.
eq(Scaling.COMMON_EVOLVE_DELAY, 10, "common slots evolve 10 levels late")
eq(Scaling.wildEvolve(POKE, "PIDGEY", 3, 27, "ROUTE_29", nil, true), "PIDGEY", "a common Pidgey at 27: still a Pidgey")
eq(Scaling.wildEvolve(POKE, "PIDGEY", 3, 28, "ROUTE_29", nil, true), "PIDGEOTTO",
  "a common Pidgey at 28 (18 + 10): Pidgeotto")
eq(Scaling.wildEvolve(POKE, "PIDGEY", 3, 46, "ROUTE_29", nil, true), "PIDGEOT",
  "a common Pidgey at 46 (36 + 10): Pidgeot")
eq(Scaling.wildEvolve(POKE, "PIDGEY", 30, 30, "ROUTE_29", nil, true), "PIDGEY",
  "a common slot with no raise: no change")
eq(Scaling.wildEvolve(POKE, "EEVEE", 20, 39, "ROUTE_29", nil, true), "EEVEE",
  "a common Eevee at 39: a stone row (30) counts from 40")
eq(Scaling.wildEvolve(POKE, "EEVEE", 20, 40, "ROUTE_29", nil, true), e12, "a common Eevee at 40: the map's target")
-- The encounter.roll link, through Scaling.apply with a stand-in mod.
do
  local hooks = {}
  local mod = { hooks = { wrap = function(_, name, fn) hooks[name] = fn end },
    game = { save = {}, data = { pokemon = POKE } } }
  local Options = { get = function(_, key)
    if key == "wildScaling" then return true end
    if key == "scaleFrom" then return "party" end
  end }
  mod.game.save.party = mons(50, 50, 50)
  Scaling.apply(mod, Options, nil)
  local slotsTable = { grass = { R29 = { slots = { DAY = {
    { species = "PIDGEY", level = 3 }, { species = "PIDGEY", level = 3 }, { species = "PIDGEY", level = 3 },
    { species = "PIDGEY", level = 3 }, { species = "PIDGEY", level = 4 }, { species = "PIDGEY", level = 4 },
    { species = "PIDGEY", level = 4 } } } } } }
  local function roll(slot, terrain)
    return hooks["encounter.roll"](function() return { species = "PIDGEY", level = 3, slot = slot } end,
      slotsTable, { kind = "wild", mapId = "R29", terrain = terrain or "grass", daytime = "DAY" })
  end
  local common, rare = roll(1), roll(5)
  eq(common.species, "PIDGEOTTO", "a common slot at " .. common.level .. ": Pidgeotto, Pidgeot only from 46")
  eq(rare.species, "PIDGEOT", "a rare slot at " .. rare.level .. ": a Pidgeot")
  mod.game.save.party = mons(5, 5, 5)
  eq(roll(5).species, "PIDGEY", "no raise: the table's species")
  mod.game.save.party = mons(50, 50, 50)
  local fish = hooks["encounter.fishing"](function() return { species = "PIDGEY", level = 3 } end, "SUPER_ROD", "R29",
    { super = { { species = "MAGIKARP", level = 3 }, { species = "PIDGEY", level = 3 } } }, { tod = "DAY" })
  eq(fish.species, "PIDGEOT", "the rod's last entry evolves")
  -- A DexNav base call (DexNav.keepBase): the next rare roll stays, once.
  Scaling.state.keepBase = true
  local kept = roll(5)
  eq(kept.species, "PIDGEY", "keepBase: the rare slot stays a Pidgey")
  eq(kept.level > 3 and kept.cartScaledFrom == nil, true, "raised, with no scaled-from mark")
  eq(Scaling.state.keepBase, nil, "the ask is used once")
  eq(roll(5).species, "PIDGEOT", "the next rare roll evolves again")
  local fishCommon = hooks["encounter.fishing"](function() return { species = "MAGIKARP", level = 3 } end, "SUPER_ROD", "R29",
    { super = { { species = "MAGIKARP", level = 3 }, { species = "PIDGEY", level = 3 } } }, { tod = "DAY" })
  eq(fishCommon.species, "MAGIKARP", "the rod's other entries stay")
end

-- Scripted wild battles (the Rocket Hideout's traps, the legendaries): a
-- `loadwildmon` row of Scaling.SCRIPTED goes up to reference - 10.
eq(Scaling.isScripted("VOLTORB", 30), true, "the Hideout's trap Voltorb is scripted")
eq(Scaling.isScripted("ELECTRODE", 33), true, "and its generator Electrode")
eq(Scaling.isScripted("HO_OH", 75), true, "the legendaries too")
eq(Scaling.isScripted("PIDGEY", 5), false, "the tutorial Pidgey is not")
eq(Scaling.isScripted("VOLTORB", 31), false, "another level (the cart's own loadwildmon) is not")
do
  local hooks = {}
  local data = { pokemon = { VOLTORB = { index = 100 }, HO_OH = { index = 250 }, PIDGEY = { index = 16 } } }
  local mod = { hooks = { wrap = function(_, name, fn) hooks[name] = fn end },
    game = { save = { party = mons(50, 50, 50) }, data = data } }
  local on = true
  local Options = { get = function(_, key)
    if key == "wildScaling" then return on end
    if key == "scaleFrom" then return "party" end
  end }
  Scaling.apply(mod, Options, nil)
  local cmdHook = hooks["script.command"]
  local function load(species, level, op)
    local seen2
    local cmd = { op = op or "loadwildmon", species = species, level = level, args = { species % 256, 0, level } }
    cmdHook(function(_, _, args, row2) seen2 = { row = row2, args = args } end, {}, op or "loadwildmon", cmd.args, cmd)
    return seen2.row, seen2.args, cmd
  end
  local row3, args, cmd = load(100, 30)
  eq(row3.level, 40, "the trap Voltorb 30 -> 40 (reference 50 - 10)")
  eq(row3.species, 100, "the species stays (Explosion is Voltorb's)")
  eq(args[3], 30, "the operand bytes are not touched")
  eq(cmd.level, 30, "the script's own row is not changed")
  eq(load(250, 75).level, 75, "Ho-Oh 75 is above 40: never down")
  eq(load(16, 5).level, 5, "the tutorial Pidgey stays")
  eq(load(100, 31).level, 31, "a Voltorb at another level stays")
  eq(load(100, 30, "givepoke").level, 30, "another command is left alone")
  mod.game.save.party = mons(100, 100, 100)
  eq(load(250, 75).level, 90, "Ho-Oh with a reference of 100: 90")
  on = false
  eq(load(100, 30).level, 30, "WILD SCALING off: the ROM's level")
end

-- Psychic Inver (gpicart's playtest, 2026-12-03: his team stayed at 65):
-- a boss, raised to the reference plus two, and his Porygon2 keeps its
-- Eviolite's species on the way.
do
  pokemon.PORYGON2 = { evolutions = { { method = "EVOLVE_TRADE", item = "DUBIOUS_DISC", into = "PORYGON_Z" } } }
  pokemon.PORYGON_Z = {}
  pokemon.SNORLAX = {}
  local inver = { class = { id = "INVER", index = 123 }, member = 1, trainer = { id = "INVER1", party = {
    { species = "PORYGON2", item = "EVIOLITE", moves = { "RECOVER" } }, { species = "SNORLAX", moves = { "REST" } } } } }
  local p = team({ 65, 65 })
  p[1].species, p[1].item, p[2].species = "PORYGON2", "EVIOLITE", "SNORLAX"
  local old = env.settings
  env.settings = { difficulty = "hard", levelScaling = "all" }
  env.save, env.badges = { party = mons(85, 82, 81) }, 16
  eq(Scaling.trainerParty(inver, p, env), 19, "Inver at reference 82: 82 + 2 - 65")
  eq(p[1].level, 84, "Inver's Pokemon at 84")
  eq(p[1].species, "PORYGON2", "the Eviolite holder does not evolve")
  eq(p[2].statExp.attack, 252, "Hard from two badges: the boss's share")
  env.settings = old
end

print(("%d/%d passed"):format(passed, total))
os.exit(passed == total and 0 or 1)
