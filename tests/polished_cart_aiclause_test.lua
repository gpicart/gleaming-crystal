-- The sleep clause, a status move that keeps failing and a slow sleep move
-- at a quarter HP (cart/runtime/battle/AiClause.lua), on synthetic battles.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Ai = require("cart.runtime.battle.Ai")
local AiClause = require("cart.runtime.battle.AiClause")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function def(id, power, effect, t)
  return { id = id, power = power, type = t or "NORMAL", effect = effect or "EFFECT_NORMAL_HIT",
    category = power > 0 and "PHYSICAL" or "STATUS", accuracy = 100, priority = 0 }
end
local DEFS = {
  TACKLE = def("TACKLE", 40),
  HYPNOSIS = def("HYPNOSIS", 0, "EFFECT_SLEEP", "PSYCHIC"),
  YAWN = def("YAWN", 0, "EFFECT_NORMAL_HIT"),
  THUNDER_WAVE = def("THUNDER_WAVE", 0, "EFFECT_PARALYZE", "ELECTRIC"),
  CONFUSE_RAY = def("CONFUSE_RAY", 0, "EFFECT_CONFUSE", "GHOST"),
  THUNDERBOLT = def("THUNDERBOLT", 90, "EFFECT_PARALYZE_HIT", "ELECTRIC"),
  AGILITY = def("AGILITY", 0, "EFFECT_SPEED_UP_2", "PSYCHIC"),
}
local function mon(o)
  o.stats = o.stats or { hp = o.maxHp or 100, attack = 50, defense = 50, speed = o.speed or 50,
    specialAttack = 50, specialDefense = 50 }
  o.maxHp = o.maxHp or 100
  o.hp = o.hp or o.maxHp
  o.level = o.level or 20
  o.moves = o.moves or {}
  return o
end
local function battle(o)
  o = o or {}
  local enemy = o.enemy or mon({ speed = 60 })
  local player = mon({ speed = 40 })
  local other = mon({})
  local b = {
    enemy = enemy, player = player, enemyParty = { enemy }, party = { player, other },
    enemyIndex = 1, playerIndex = 1, stages = { enemy = {}, player = {} }, screens = { enemy = {}, player = {} },
    data = { type_chart = {} }, save = {},
    trainer = { class = 4, attributes = { 0, 0, 25, 0, 0, 0, 0 }, items = {}, prebuilt = o.prebuilt },
    wild = o.wild, vol = {},
  }
  function b:volatile(m) self.vol[m] = self.vol[m] or {} return self.vol[m] end
  function b:sideOf(m) return m == self.player and "player" or "enemy" end
  function b.battlerTypes(_, m) return m.types or { "NORMAL" } end
  function b.matchupsAgainst() return nil end
  function b.effectiveSpeed(_, m) return (m.stats or {}).speed or 1 end
  function b.moveDef(_, id) return DEFS[id] end
  function b.speciesDef(_, m) return { types = m.types } end
  function b.heldEffect(_, m) return m.heldEffect, 0 end
  b:volatile(enemy).ability = false
  b:volatile(player).ability = false
  return b, other
end
Ai.Rules = { damage = function(c) return math.floor((c.opts.power or c.move.power) / 2) end }

local IDS = { "TACKLE", "HYPNOSIS", "YAWN", "THUNDER_WAVE", "CONFUSE_RAY" }
local function scores(b, ids)
  ids = ids or IDS
  Ai.state.battle = b
  local list = {}
  for _, id in ipairs(ids) do list[#list + 1] = { id = id } end
  local view = { random = function() return 0 end,
    context = { moves = list, moveDef = function(m) return DEFS[m] end } }
  local cart = Ai.board(view)
  local out = {}
  for _, id in ipairs(ids) do out[id] = AiClause.score(Ai, cart, cart.byId[id], 20) end
  Ai.state.battle = nil
  return out
end

-- A move of the enemy's through the record: `missed` marks the event,
-- `sleeps` puts the target to sleep.
local function use(b, moveId, o)
  o = o or {}
  local before = b.player.status
  b.moveEvent = { kind = "move", missed = o.missed or nil }
  if o.sleeps then b.player.status = "sleep" end
  AiClause.note(b, b.enemy, b.player, moveId, before)
end

-- ------------------------------------------------------------ the clause
do
  local b, other = battle()
  local s = scores(b)
  eq(s.HYPNOSIS, 20, "nobody asleep: Hypnosis untouched")
  use(b, "HYPNOSIS", { sleeps = true })
  -- the player switches the sleeper out
  b.player, b.party = other, { other, b.player }
  s = scores(b)
  eq(s.HYPNOSIS, 20 + Ai.DISMISS, "the bench Pokemon sleeps from Hypnosis: dismissed")
  eq(s.YAWN, 20 + Ai.DISMISS, "Yawn too")
  eq(s.THUNDER_WAVE, 20, "other status moves untouched")
  eq(s.TACKLE, 20, "attacks untouched")
  b.party[2].status = nil
  eq(scores(b).HYPNOSIS, 20, "the sleeper woke: the clause lifts")
  b.party[2].status, b.party[2].hp = "sleep", 0
  eq(scores(b).HYPNOSIS, 20, "the sleeper fainted: the clause lifts")
end

do
  -- Rest's sleep does not count.
  local b, other = battle()
  local sleeper = b.player
  sleeper.status = "sleep"
  b.player, b.party = other, { other, sleeper }
  eq(scores(b).HYPNOSIS, 20, "a self-inflicted sleep: no clause")
  local wild = battle({ wild = true })
  use(wild, "HYPNOSIS", { sleeps = true })
  eq(wild.cartSleptByEnemy, nil, "nothing recorded in a wild battle")
end

-- ------------------------------------------------------------ once is enough
do
  local b = battle()
  use(b, "HYPNOSIS", { sleeps = true })
  b.player.status = nil
  local s = scores(b)
  eq(s.HYPNOSIS, 20 + Ai.DISMISS, "slept once and woke: no second Hypnosis")
  eq(s.YAWN, 20 + Ai.DISMISS, "nor Yawn")
  eq(s.THUNDER_WAVE, 20, "paralysis is still fine")
  local fresh = battle()
  eq(scores(fresh).HYPNOSIS, 20, "a Pokemon never slept by the trainer: untouched")
  local rested = battle()
  rested.player.status = "sleep"
  rested.player.status = nil
  eq(scores(rested).HYPNOSIS, 20, "Rest's sleep does not count")
end

-- ------------------------------------------------------------ failing twice
do
  local b = battle()
  use(b, "HYPNOSIS", { missed = true })
  eq(scores(b).HYPNOSIS, 20, "one miss: untouched")
  use(b, "HYPNOSIS", { missed = true })
  local s = scores(b)
  eq(s.HYPNOSIS, 24, "two misses in a row: +4")
  eq(s.THUNDER_WAVE, 20, "only that move")
  use(b, "HYPNOSIS", { missed = true })
  eq(scores(b).HYPNOSIS, 24, "still +4 on the third")
  use(b, "TACKLE")
  eq(scores(b).HYPNOSIS, 20, "another move used: the run ends")
  use(b, "THUNDER_WAVE", { missed = true })
  use(b, "CONFUSE_RAY", { missed = true })
  s = scores(b)
  check(s.THUNDER_WAVE == 20 and s.CONFUSE_RAY == 20, "two different moves failing: no run")
  use(b, "CONFUSE_RAY", { missed = true })
  eq(scores(b).CONFUSE_RAY, 24, "Confuse Ray failed twice running: +4")
  use(b, "CONFUSE_RAY")
  eq(scores(b).CONFUSE_RAY, 20, "it worked: the run ends")
end

-- ------------------------------------------------------------ slow sleep
do
  local b = battle({ enemy = mon({ hp = 20, speed = 30 }) })
  local s = scores(b)
  eq(s.HYPNOSIS, 22, "a quarter HP and slower: +2")
  eq(s.THUNDER_WAVE, 20, "only sleep moves")
  b.enemy.stats.speed = 90
  eq(scores(b).HYPNOSIS, 20, "faster: untouched")
  b.enemy.stats.speed, b.enemy.hp = 30, 40
  eq(scores(b).HYPNOSIS, 20, "above a quarter: untouched")
  b.enemy.hp = 20
  b.trainer.prebuilt = true
  eq(scores(b).HYPNOSIS, 20, "not for a prebuilt roster")
end

-- ------------------------------------------------------------ sure failures
-- gpicart's playtest (2026-12-02): a Raichu used Thunder Wave on a
-- Fire/Ground Typhlosion; its Electric attacks were dismissed too.
do
  local b = battle()
  b.data.type_chart = { matchups = { { attacker = "ELECTRIC", defender = "GROUND", multiplier = 0 } } }
  b.player.types = { "FIRE", "GROUND" }
  local set = { "THUNDERBOLT", "THUNDER_WAVE", "AGILITY", "TACKLE" }
  local s = scores(b, set)
  eq(s.THUNDER_WAVE, 20 + AiClause.SURE_FAIL, "Thunder Wave into a Ground type: below the rest")
  eq(s.THUNDERBOLT, 20 + AiClause.SURE_FAIL, "an Electric attack into it too")
  eq(s.AGILITY, 20, "a move that works: untouched")
  eq(s.TACKLE, 20, "Tackle: untouched")
  s = scores(b, { "THUNDERBOLT", "THUNDER_WAVE" })
  check(s.THUNDER_WAVE == 20 and s.THUNDERBOLT == 20, "every move fails: nothing changes (the switch decides)")
  b.player.types = { "FIRE" }
  eq(scores(b, set).THUNDER_WAVE, 20, "a pure Fire type: Thunder Wave untouched")
  b.player.status = "burn"
  eq(scores(b, set).THUNDER_WAVE, 20 + AiClause.SURE_FAIL, "a Pokemon with a status: below the rest")
  b.player.status = nil
  b.wild = true
  eq(scores(b, set).THUNDER_WAVE, 20, "not in a wild battle")
end

-- ------------------------------------------------------- Sucker Punch
-- gpicart's playtest, 2026-12-03: Victreebel's Sucker Punch failed into
-- Swords Dance turn after turn.
DEFS.SUCKER_PUNCH = def("SUCKER_PUNCH", 70, "EFFECT_SUCKER_PUNCH", "DARK")
DEFS.SWORDS_DANCE = def("SWORDS_DANCE", 0, "EFFECT_ATTACK_UP_2")
do
  local ids = { "TACKLE", "SUCKER_PUNCH" }
  local b, other = battle()
  b:volatile(b.player).lastMove = "SWORDS_DANCE"
  eq(scores(b, ids).SUCKER_PUNCH, 20, "Normal, not baited yet: Sucker Punch untouched")
  use(b, "SUCKER_PUNCH", { missed = true })
  eq(scores(b, ids).SUCKER_PUNCH, 20 + AiClause.REPEAT, "failed into Swords Dance: put down")
  eq(scores(b, ids).TACKLE, 20, "the other attack untouched")
  b:volatile(b.player).lastMove = "TACKLE"
  eq(scores(b, ids).SUCKER_PUNCH, 20, "the player attacked last: Sucker Punch back")
  b:volatile(b.player).lastMove = "SWORDS_DANCE"
  use(b, "SUCKER_PUNCH")
  eq(scores(b, ids).SUCKER_PUNCH, 20, "it hit since: the bait is forgotten")
  use(b, "SUCKER_PUNCH", { missed = true })
  b.player, b.party = other, { other, b.player }
  b:volatile(other).lastMove = "SWORDS_DANCE"
  eq(scores(b, ids).SUCKER_PUNCH, 20, "another Pokemon of the player's: not baited by it")
  -- Hard guesses before the first failure.
  local hb = battle()
  hb:volatile(hb.player).lastMove = "SWORDS_DANCE"
  local had = Ai.sharp
  Ai.sharp = { active = function() return true end }
  eq(AiClause.sucker(Ai, hb), AiClause.SUCKER_GUESS, "Hard: after a status move, Sucker Punch a little down")
  Ai.sharp = had
end

print(("polished cart aiclause: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
