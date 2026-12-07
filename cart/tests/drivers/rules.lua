-- Polished's battle rules in the running game (docs/dev/
-- phase4-plan.md, PR 2).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/rules.lua
--
-- 1. A scripted battle with the real data: Cyndaquil L5 against a wild
--    Pidgey L4, both with fixed DVs, both using Tackle.  With every roll at
--    its top (no critical, 100% damage) and then at its bottom (a critical
--    each hit, 85% damage) the HP each side loses is the number worked out
--    here from Polished's formula.
-- 2. Rates over many rolls: criticals at level 0 near 1/24 (Crystal's was
--    17/256), Tackle at evasion +1 near 75%, Pidgey's held items, sleep
--    counters of 2-4.
-- 3. A full turn loop to the end, with the engine's own random, and no hook
--    failing on the way.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")

local function dvs(v, nature)
  return { hp = v, attack = v, defense = v, speed = v, specialAttack = v, specialDefense = v, special = v,
    nature = nature or "HARDY", abilitySlot = 1, shiny = false, female = false }
end

-- Polished's damage for a plain neutral hit, written out step by step.
local function expected(level, power, attack, defense, stab, critical, roll)
  local v = (math.floor(level * 2 / 5) + 2) * power * attack
  if critical then v = math.floor(v * 3 / 2) end
  v = math.floor(math.floor(v / defense) / 50) + 2
  local byte = stab and 24 or 16
  v = math.max(1, math.floor(v * byte / 16))
  if v >= 2 then v = math.floor(v * roll / 100) end
  return v
end

return function(game)
  L.open("rules")
  L.U.wait(5)
  local data = game.data
  local Runtime = require("src.mods.Runtime")
  for _, name in ipairs({ "battle.damage", "battle.crit", "battle.accuracy" }) do
    L.check(Runtime.wantsHook(name), "the %s hook is installed", name)
  end

  local function fight(roll)
    local cynda = Mon.new(data, "CYNDAQUIL", 5, { dvs = dvs(10) })
    cynda.moves = { { id = "TACKLE", pp = 35, maxPp = 35 } }
    local pidgey = Mon.new(data, "PIDGEY", 4, { dvs = dvs(6) })
    pidgey.moves = { { id = "TACKLE", pp = 35, maxPp = 35 } }
    pidgey.item = nil
    game.save.party = { cynda }
    local battle = Battle.new({ data = data, party = game.save.party, wild = pidgey, save = game.save,
      random = function(n) return roll(n) end })
    battle:takeEvents()
    local hpC, hpP = cynda.hp, pidgey.hp
    battle:takeTurn({ kind = "move", move = "TACKLE" })
    return cynda, pidgey, hpC - cynda.hp, hpP - pidgey.hp, battle
  end

  -- 1a. Top rolls: no critical (23 of 24), 100% (15 of 16), every hit lands.
  local cynda, pidgey, lostC, lostP = fight(function(n) return n - 1 end)
  local tackle = data.moves.TACKLE
  L.say("Cyndaquil L5 %d/%d/%d/%d/%d/%d, Pidgey L4 %d/%d/%d/%d/%d/%d, Tackle %d power",
    cynda.stats.hp, cynda.stats.attack, cynda.stats.defense, cynda.stats.speed, cynda.stats.specialAttack,
    cynda.stats.specialDefense, pidgey.stats.hp, pidgey.stats.attack, pidgey.stats.defense, pidgey.stats.speed,
    pidgey.stats.specialAttack, pidgey.stats.specialDefense, tackle.power)
  local wantP = math.min(pidgey.maxHp, expected(5, tackle.power, cynda.stats.attack, pidgey.stats.defense, false, false, 100))
  local wantC = math.min(cynda.maxHp, expected(4, tackle.power, pidgey.stats.attack, cynda.stats.defense, true, false, 100))
  L.check(lostP == wantP, "top rolls: Cyndaquil's Tackle takes %d from Pidgey (%d)", wantP, lostP)
  if pidgey.hp > 0 then
    L.check(lostC == wantC, "and Pidgey's Tackle (STAB) takes %d from Cyndaquil (%d)", wantC, lostC)
  end
  L.say("for mGBA: Cyndaquil L5 with all DVs 10, Hardy (%d Atk) Tackles a Pidgey L4 with all DVs 6 (%d Def): %d-%d",
    cynda.stats.attack, pidgey.stats.defense,
    expected(5, tackle.power, cynda.stats.attack, pidgey.stats.defense, false, false, 85),
    expected(5, tackle.power, cynda.stats.attack, pidgey.stats.defense, false, false, 100))

  -- 1b. Bottom rolls: a critical every hit (0 of 24 is below 1), 85%.
  cynda, pidgey, lostC, lostP = fight(function() return 0 end)
  wantP = math.min(pidgey.maxHp, expected(5, tackle.power, cynda.stats.attack, pidgey.stats.defense, false, true, 85))
  L.check(lostP == wantP, "bottom rolls: a critical at 85%% takes %d (%d)", wantP, lostP)

  -- 2. Rates.
  local _, _, _, _, battle = fight(function(n) return n - 1 end)
  battle.random = nil
  local n, crits = 4800, 0
  local attacker, defender = battle.player, battle.enemy
  defender.hp = defender.maxHp
  for _ = 1, n do
    local _, info = battle:hitOnce(attacker, defender, tackle, { calculateOnly = true })
    if info and info.critical then crits = crits + 1 end
  end
  L.check(crits > n / 24 * 0.6 and crits < n / 24 * 1.4,
    "criticals at level 0 near 1/24 (%d of %d; Crystal's 17/256 would be ~%d)",
    crits, n, math.floor(n * 17 / 256))
  battle.stages[battle:sideOf(defender)].evasion = 1
  local hits = 0
  for _ = 1, n do if battle:accuracyRoll(tackle, attacker, defender) then hits = hits + 1 end end
  L.check(hits > n * 0.70 and hits < n * 0.80, "Tackle against evasion +1 near 75%% (%d of %d)", hits, n)
  battle.stages[battle:sideOf(defender)].evasion = 0

  local Rules = require("mods.gleaming_crystal.runtime.battle.Rules")
  local held, counts, total = nil, {}, 0
  for id, w in pairs(Rules.state.wild) do
    if data.pokemon[id] and w.items[1] and w.items[2] and w.items[1] ~= w.items[2] and not w.alwaysItem2 then
      held = id
      break
    end
  end
  L.check(held ~= nil, "a species with a wild held item (%s)", tostring(held))
  for _ = 1, 2000 do
    local mon = Mon.new(data, held, 5, { wild = true })
    local key = mon.item or "none"
    counts[key] = (counts[key] or 0) + 1
    total = total + 1
  end
  local common = Rules.state.wild[held].items[1]
  L.check((counts[common] or 0) > total * 0.42 and (counts[common] or 0) < total * 0.58,
    "wild %s hold %s about half the time (%d of %d)", held, common, counts[common] or 0, total)

  local sleep = data.gen2Statuses and data.gen2Statuses.sleep
  L.check(sleep and sleep.onInflict, "the sleep record is the cart's")
  local seen = {}
  for _ = 1, 300 do
    local mon = {}
    sleep.onInflict(battle, mon)
    seen[mon.statusTurns] = true
  end
  L.check(seen[2] and seen[3] and seen[4] and not seen[1] and not seen[5] and not seen[6],
    "sleep counters are 2-4 (1-3 turns asleep)")

  -- 3. A whole battle with the engine's random.
  local warnings = 0
  local Logger = require("src.core.Logger")
  local warn = Logger.warn
  Logger.warn = function(fmt, ...)
    local line = tostring(fmt):format(...)
    if line:find("hook") then warnings = warnings + 1 end
    return warn(fmt, ...)
  end
  local starter = Mon.new(data, "CYNDAQUIL", 8, {})
  local wild = Mon.new(data, "SENTRET", 6, { wild = true })
  game.save.party = { starter }
  local b = Battle.new({ data = data, party = game.save.party, wild = wild, save = game.save })
  local turns = 0
  while not b.over and turns < 60 do
    local move = starter.moves[1].id
    for _, m in ipairs(starter.moves) do
      local def = data.moves[m.id]
      if def and (def.power or 0) > 0 and (m.pp or 0) > 0 then move = m.id break end
    end
    b:takeTurn({ kind = "move", move = move })
    turns = turns + 1
  end
  Logger.warn = warn
  L.say("Cyndaquil L8 against a wild Sentret L6: %s in %d turns", tostring(b.outcome), turns)
  L.check(b.over, "the battle ends")
  L.check(warnings == 0, "no hook failed on the way (%d)", warnings)
  L.say("rules: %d hits through Polished's formula, %d left to the engine", Rules.state.stats.damage,
    Rules.state.stats.vanilla)
  L.pass("Polished's battle rules")
end
