-- Polished's experience (cart/runtime/battle/Experience.lua), without the
-- ROM: GiveExperiencePoints' formula with the three boosts, the one-pass
-- Exp. Share split (P + E) / (2·e·p), EXP GAIN New's base (GetNewBaseExp:
-- the stages, the legendaries, Chansey, Blissey and Happiny) and its level
-- scale with the integer square root, the minimum of 1, Gen 6 and Gen 6
-- reduced, No (EVs only) and the award's order and lines on a fake battle.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Experience = require("cart.runtime.battle.Experience")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- .GetSqrt.
eq(Experience.isqrt(1), 1, "isqrt 1")
eq(Experience.isqrt(70), 8, "isqrt 70")
eq(Experience.isqrt(90), 9, "isqrt 90")
eq(Experience.isqrt(81), 9, "isqrt 81")
eq(Experience.isqrt(224), 14, "isqrt 224")
eq(Experience.isqrt(250), 15, "isqrt from 225 is 15")

-- Old: base x level / 7.  A level 5 foe with base 55: 39.
local function amount(t)
  local p = { base = 55, mode = "old", foeLevel = 5, level = 5, participant = true, participants = 1, holders = 0 }
  for k, v in pairs(t or {}) do p[k] = v end
  return Experience.amount(p)
end
eq(amount(), 39, "Old: 55 x 5 / 7 = 39")
eq(amount({ trainer = true }), 58, "a trainer battle: x1.5 floored")
eq(amount({ traded = true, trainer = true }), 87, "traded and trainer: 39 -> 58 -> 87")
eq(amount({ traded = true, trainer = true, luckyEgg = true }), 130, "and a Lucky Egg: 130")
eq(amount({ participants = 2 }), 19, "two participants: 39 / 2")
eq(amount({ base = 1, foeLevel = 2 }), 1, "at least 1")

-- The one-pass split.  Base 78 after the boosts: base 109 at level 5 (545/7 = 77) ...
-- use a base that gives 78 exactly: 78 x 7 / 7.
local function split(t)
  local p = { base = 78, mode = "old", foeLevel = 7, level = 5 }
  for k, v in pairs(t) do p[k] = v end
  return Experience.amount(p)
end
eq(split({ participant = true, participants = 1, holders = 0 }), 78, "one participant, no Share: 78")
eq(split({ participant = true, participants = 1, holders = 1 }), 39, "a participant with a holder elsewhere: half")
eq(split({ holder = true, participants = 1, holders = 1 }), 39, "the non-participant holder: half")
eq(split({ participant = true, holder = true, participants = 1, holders = 1 }), 78,
  "a participant holding the Share: the whole, once")
eq(split({ participant = true, participants = 2, holders = 1 }), 19, "2 participants, 1 holder: 78 x 1 / 4")
eq(split({ holder = true, participants = 2, holders = 1 }), 39, "the holder: 78 x 2 / 4")
eq(split({ participant = true, holder = true, participants = 2, holders = 1 }), 58, "both: 78 x 3 / 4")
eq(split({ holder = true, participants = 0, holders = 2 }), 39, "no participant (a catch): over the holders")

-- Gen 6: the participants whole, the rest half or a quarter.
eq(split({ participant = true, share = 1 }), 78, "Gen 6: a participant gets it all")
eq(split({ share = 1 / 2 }), 39, "Gen 6: the rest, half")
eq(split({ share = 1 / 4 }), 19, "Gen 6 reduced: a quarter")
local share235 = { base = 235, mode = "old", foeLevel = 7 }
local function s235(f) share235.share = f return Experience.amount(share235) end
eq(s235(1), 235, "235 whole")
eq(s235(1 / 2), 117, "117 for the rest")
eq(s235(1 / 4), 58, "58 reduced")

-- New: GetNewBaseExp.
local pokemon = {
  PIDGEY = { baseStats = { hp = 40, attack = 45, defense = 40, speed = 56, specialAttack = 35, specialDefense = 35 },
    egg = { species = "PIDGEY", form = 1 }, evolutions = { { into = "PIDGEOTTO", form = 1 } } },
  PIDGEOTTO = { baseStats = { hp = 63, attack = 60, defense = 55, speed = 71, specialAttack = 50, specialDefense = 50 },
    egg = { species = "PIDGEY", form = 1 }, evolutions = { { into = "PIDGEOT", form = 1 } } },
  PIDGEOT = { baseStats = { hp = 83, attack = 80, defense = 75, speed = 101, specialAttack = 70, specialDefense = 70 },
    egg = { species = "PIDGEY", form = 1 }, evolutions = {} },
  TAUROS = { baseStats = { hp = 75, attack = 100, defense = 95, speed = 110, specialAttack = 40, specialDefense = 70 },
    egg = { species = "TAUROS", form = 1 }, evolutions = {} },
  EKANS = { baseStats = { hp = 35, attack = 60, defense = 44, speed = 55, specialAttack = 40, specialDefense = 54 },
    egg = { species = "EKANS", form = 0 }, evolutions = { { into = "ARBOK", form = 1 } } },
  SUICUNE = { baseStats = { hp = 100, attack = 75, defense = 115, speed = 85, specialAttack = 90, specialDefense = 115 },
    egg = { species = "EGG", speciesId = 255, form = 16 }, evolutions = {} },
  DITTO = { baseStats = { hp = 48, attack = 48, defense = 48, speed = 48, specialAttack = 48, specialDefense = 48 },
    egg = { species = "EGG", speciesId = 255 }, evolutions = {} },
}
eq(Experience.stageMultiplier(pokemon, "PIDGEY", 1), 4, "Pidgey: basic, evolves")
eq(Experience.stageMultiplier(pokemon, "PIDGEOTTO", 1), 7, "Pidgeotto: first stage")
eq(Experience.stageMultiplier(pokemon, "PIDGEOT", 1), 10, "Pidgeot: second stage")
eq(Experience.stageMultiplier(pokemon, "TAUROS", 1), 7, "Tauros: never evolves")
eq(Experience.stageMultiplier(pokemon, "EKANS", 1), 10, "Ekans (egg with NO_FORM): counts as a second stage")
eq(Experience.stageMultiplier(pokemon, "SUICUNE", 1), 10, "a legendary")
eq(Experience.stageMultiplier(pokemon, "DITTO", 1), 7, "no egg species ($ff): 7")
eq(Experience.newBaseExp(pokemon, "PIDGEY", 1), 50, "Pidgey: 251 x 4 / 20 = 50.2 -> 50")
eq(Experience.newBaseExp(pokemon, "PIDGEOT", 1), 240, "Pidgeot: 479 x 10 / 20 = 239.5 -> 240 (rounds up)")
eq(Experience.newBaseExp(pokemon, "TAUROS", 1), 172, "Tauros: 490 x 7 / 20 = 171.5 -> 172")
-- The exceptions' table matches nothing in the ROM (GetNewBaseExp keys it
-- on the extended-species bit alone; phase 33, PR 2): the stage formula.
pokemon.CHANSEY = { baseStats = { hp = 250, attack = 5, defense = 5, speed = 50, specialAttack = 35, specialDefense = 105 },
  egg = { species = "HAPPINY", form = 1 }, evolutions = { { into = "BLISSEY", form = 1 } } }
pokemon.HAPPINY = { speciesId = 261, baseStats = { hp = 100, attack = 5, defense = 5, speed = 30, specialAttack = 15, specialDefense = 65 },
  egg = { species = "HAPPINY", form = 1 }, evolutions = { { into = "CHANSEY", form = 1 } } }
eq(Experience.newBaseExp(pokemon, "CHANSEY", 1), 158, "Chansey: 450 x 7 / 20 = 157.5 -> 158, not the table's 395")
eq(Experience.newBaseExp(pokemon, "HAPPINY", 1), 44, "Happiny: 220 x 4 / 20 = 44, not the table's 110")
-- New's scale: a level 40 Pidgey against a level 20 mon: 742.
eq(Experience.amount({ base = 50, mode = "new", foeLevel = 40, level = 20, participant = true, participants = 1 }),
  742, "New: L40 Pidgey to a L20 mon, 742")
eq(Experience.amount({ base = 50, mode = "new", foeLevel = 40, level = 40, participant = true, participants = 1 }),
  400, "New at the same level: (90/90)^2.5, 8 x 50 = 400")

-- The award on a fake battle.
local function battle(party, opts)
  local b = { party = party, enemy = { species = "PIDGEY", level = 7 }, msgs = {}, paid = {} }
  b.trainer = opts and opts.trainer or nil
  function b:speciesDef() return { baseExp = 78 } end
  function b:isOutsider() return false end
  function b:emit(e) self.msgs[#self.msgs + 1] = e.text end
  return b
end
local function award(b, recipients, settings)
  local env = { pending = {}, newBase = function() return 50 end, restText = function() return Experience.REST_TEXT end }
  local log = {}
  local ctx = { recipients = recipients, loser = b.enemy, applyShare = function(mon, _, ...)
    local announce = ...
    log[#log + 1] = { name = mon.name, amount = env.pending[mon], said = announce and true or false }
  end }
  Experience.award(b, ctx, settings, env)
  return log
end
local A = { name = "A", hp = 10, level = 10 }
local B = { name = "B", hp = 10, level = 10, item = "EXP_SHARE" }
local C = { name = "C", hp = 10, level = 10 }
local D = { name = "D", hp = 0, level = 10, item = "EXP_SHARE" }
local E = { name = "E", hp = 10, level = 100 }
local F = { name = "F", hp = 10, level = 1, isEgg = true }
local b = battle({ A, B, C, D, E, F })
local log = award(b, { 1, 5 }, { exp = "old", expShare = "held" })
eq(#log, 3, "Held: A and E fought, B holds; C, the fainted D and the egg get nothing")
eq(log[1].name .. log[1].amount, "A19", "A: p = 2 (A, E), e = 1: 78 x 1 / 4")
eq(log[1].said, true, "with its line")
eq(log[2].name .. log[2].amount, "B39", "B, the holder: 78 x 2 / 4")
eq(log[3].name .. log[3].amount, "E0", "E at level 100: EVs, no experience")
eq(log[3].said, false, "and no line")
eq(#b.msgs, 0, "Held: no summary line")

-- EXP GAIN No: EVs only, silently.
log = award(battle({ A, B, C }), { 1 }, { exp = "none", expShare = "held" })
eq(#log, 2, "No: the participant and the holder still get their EVs")
eq(log[1].amount .. tostring(log[1].said), "0false", "and no experience, no line")

-- Gen 6: the participant whole, the rest half with one line, the item ignored.
b = battle({ A, B, C, D, E, F })
log = award(b, { 1 }, { exp = "old", expShare = "gen6" })
eq(#log, 4, "Gen 6: every live mon but the egg (A, B, C, E)")
eq(log[1].name .. log[1].amount .. tostring(log[1].said), "A78true", "A fought: 78 with its line")
eq(log[2].name .. log[2].amount .. tostring(log[2].said), "B39false", "B: half, silently (the Share does nothing)")
eq(log[3].name .. log[3].amount, "C39", "C: half")
eq(log[4].name .. log[4].amount, "E0", "E at 100: nothing")
eq(#b.msgs, 1, "one summary line")
eq(b.msgs[1], Experience.REST_TEXT, "The rest of your team gained EXP. Points!")
b = battle({ A, B, C })
log = award(b, { 1 }, { exp = "old", expShare = "gen6reduced" })
eq(log[2].amount, 19, "Gen 6 reduced: a quarter")
b = battle({ A })
award(b, { 1 }, { exp = "old", expShare = "gen6" })
eq(#b.msgs, 0, "no rest, no summary line")

-- New on the award: the base from GetNewBaseExp, the scale by each mon's level.
b = battle({ { name = "L", hp = 5, level = 7 } })
log = award(b, { 1 }, { exp = "new", expShare = "held" })
eq(log[1].amount, 70, "New: 50 x 7 / 5 = 70 at the foe's level")

-- EXP RATE: a percentage of the whole, last, at least 1.
eq(Experience.amount({ base = 55, foeLevel = 5, participants = 1, participant = true, rate = 100 }), 39,
  "EXP RATE 100%: 39")
eq(Experience.amount({ base = 55, foeLevel = 5, participants = 1, participant = true, rate = 75 }), 29,
  "EXP RATE 75%: 29")
eq(Experience.amount({ base = 55, foeLevel = 5, participants = 1, participant = true, rate = 50 }), 19,
  "EXP RATE 50%: 19")
eq(Experience.amount({ base = 55, foeLevel = 5, participants = 1, participant = true, rate = 25 }), 9,
  "EXP RATE 25%: 9")
eq(Experience.amount({ base = 1, foeLevel = 2, participants = 1, participant = true, rate = 25 }), 1,
  "EXP RATE: at least 1")

-- Phase 33, PR 2: real battles in the ROM (tests/fixtures/exp_parity_rom.lua,
-- measured by tools/rom/exp_parity.py).  Old takes the ROM's base
-- experience; New the ROM's base stats (in the fixture) with the stub's
-- families through GetNewBaseExp (Rattata's family added here).
pokemon.RATTATA = { baseStats = { hp = 30, attack = 56, defense = 35, speed = 72, specialAttack = 25, specialDefense = 35 },
  egg = { species = "RATTATA", form = 1 }, evolutions = { { into = "RATICATE", form = 1 } } }
-- The fixture is the ROM's data, so it stays out of the public tree (phase
-- 38, M5): without it this part is skipped.
local okRom, romRows = pcall(dofile, "tests/fixtures/exp_parity_rom.lua")
if not okRom then print("  (no tests/fixtures/exp_parity_rom.lua: the ROM's battles are not checked)") end
for _, row in ipairs(okRom and romRows or {}) do
  local parts, holders = 0, 0
  for _, mon in ipairs(row.party) do
    if mon.participant then parts = parts + 1 end
    if mon.item == "EXP_SHARE" then holders = holders + 1 end
  end
  -- The ROM's base stats (Polished changed some: Pidgeot's 479 is 510).
  if pokemon[row.foe] then pokemon[row.foe].baseStats = row.baseStats end
  local base = row.mode == "new" and Experience.newBaseExp(pokemon, row.foe, 1) or row.baseExp
  for i, mon in ipairs(row.party) do
    local paid = (mon.participant or mon.item == "EXP_SHARE") and Experience.amount({
      base = base, mode = row.mode, foeLevel = row.foeLevel, level = mon.level,
      traded = mon.traded, trainer = row.trainer, luckyEgg = mon.item == "LUCKY_EGG",
      participant = mon.participant, holder = mon.item == "EXP_SHARE",
      participants = parts, holders = holders,
    }) or 0
    eq(paid, mon.gained, ("ROM: %s, mon %d"):format(row.name, i))
  end
end

print(("%d/%d passed"):format(passed, total))
os.exit(passed == total and 0 or 1)
