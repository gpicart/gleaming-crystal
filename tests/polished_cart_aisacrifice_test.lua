-- Explosion, Destiny Bond and the like, evasion past +2 and a boosted
-- Pokemon's switch in the trainer AI (cart/runtime/battle/AiSacrifice.lua),
-- on synthetic battles.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Ai = require("cart.runtime.battle.Ai")
local AiSharp = require("cart.runtime.battle.AiSharp")
local AiSacrifice = require("cart.runtime.battle.AiSacrifice")

local checks = require("tests.polished_harness").new()
local eq = checks.eq

local Options = { get = function(save, key)
  if key == "difficulty" then return type(save) == "table" and save.difficulty or "normal" end
  return nil
end }
AiSharp.install(Ai, Options)
Ai.sacrifice = AiSacrifice
AiSacrifice.state.Ai = Ai

local function def(id, power, effect, t, extra)
  local d = { id = id, power = power, type = t or "NORMAL", effect = effect or "EFFECT_NORMAL_HIT",
    category = power > 0 and "PHYSICAL" or "STATUS", accuracy = 100 }
  for k, v in pairs(extra or {}) do d[k] = v end
  return d
end
local DEFS = {
  TACKLE = def("TACKLE", 40), STRONG = def("STRONG", 100), WEAK = def("WEAK", 10),
  TOXIC = def("TOXIC", 0, "EFFECT_TOXIC", "POISON"),
  POISONPOWDER = def("POISONPOWDER", 0, "EFFECT_POISON", "POISON"),
  LEECH_SEED = def("LEECH_SEED", 0, "EFFECT_LEECH_SEED", "GRASS"),
  PROTECT = def("PROTECT", 0, "EFFECT_PROTECT"),
  RECOVER = def("RECOVER", 0, "EFFECT_HEAL"),
  SUBSTITUTE = def("SUBSTITUTE", 0, "EFFECT_SUBSTITUTE"),
  GROWL = def("GROWL", 0, "EFFECT_ATTACK_DOWN"),
  EXPLOSION = def("EXPLOSION", 250, "EFFECT_SELFDESTRUCT"),
  SELFDESTRUCT = def("SELFDESTRUCT", 100, "EFFECT_SELFDESTRUCT"),
  MEMENTO = def("MEMENTO", 0, "EFFECT_NORMAL_HIT", "DARK"),
  DESTINY_BOND = def("DESTINY_BOND", 0, "EFFECT_DESTINY_BOND", "GHOST"),
  CURSE = def("CURSE", 0, "EFFECT_CURSE", "GHOST"),
  DOUBLE_TEAM = def("DOUBLE_TEAM", 0, "EFFECT_EVASION_UP"),
  MINIMIZE = def("MINIMIZE", 0, "EFFECT_MINIMIZE"),
  BIG = def("BIG", 300),
}
local function mon(o)
  o.stats = o.stats or { hp = o.maxHp or 100, attack = 50, defense = 50, speed = 50,
    specialAttack = 50, specialDefense = 50 }
  o.maxHp = o.maxHp or 100
  o.hp = o.hp or o.maxHp
  o.level = o.level or 20
  o.moves = o.moves or {}
  return o
end
local function battle(o)
  o = o or {}
  local enemy, player = o.enemy or mon({}), o.player or mon({})
  local b = {
    enemy = enemy, player = player, enemyParty = { enemy }, party = { player },
    enemyIndex = 1, playerIndex = 1, stages = { enemy = {}, player = {} }, screens = { enemy = {}, player = {} },
    data = { type_chart = {} }, save = { difficulty = o.difficulty or "normal" },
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
  b:volatile(enemy).ability = o.enemyAbility or false
  b:volatile(player).ability = o.playerAbility or false
  b:volatile(player).usedMoves = o.shown or { "TACKLE", "GROWL", "GROWL", "GROWL" }
  return b
end
-- damage: power / 2, both ways
Ai.Rules = { damage = function(c) return math.floor((c.opts.power or c.move.power) / 2) end }

-- Every move's RESIDUAL score from 20.
local function scores(b, moveIds)
  Ai.state.battle = b
  local list = {}
  for _, id in ipairs(moveIds) do list[#list + 1] = { id = id } end
  local view = { random = function() return 0 end,
    context = { moves = list, moveDef = function(m) return DEFS[m] end } }
  local cart = Ai.board(view)
  local out = {}
  for _, id in ipairs(moveIds) do out[id] = AiSacrifice.score(Ai, cart, cart.byId[id], 20) end
  Ai.state.battle = nil
  return out
end


local function bench(b, m)
  b.enemyParty[#b.enemyParty + 1] = m or mon({})
  return b
end
local function playerBench(b)
  b.party[#b.party + 1] = mon({})
  return b
end
-- An enemy with a bench and a player with two Pokemon: the usual case.
local function usual(o)
  return playerBench(bench(battle(o)))
end

-- ------------------------------------------------------------ Explosion
do
  local s = scores(usual(), { "TACKLE", "EXPLOSION" })
  eq(s.EXPLOSION, 20 + Ai.DISMISS, "full HP, not threatened: Explosion dismissed")
  eq(s.TACKLE, 20, "the other attacks left alone")
  s = scores(usual({ enemy = mon({ hp = 30 }) }), { "TACKLE", "EXPLOSION" })
  eq(s.EXPLOSION, 15, "a third of its HP, Explosion knocks out: -5")
  s = scores(usual({ enemy = mon({ hp = 30 }), player = mon({ hp = 40 }) }), { "TACKLE", "STRONG", "EXPLOSION" })
  eq(s.EXPLOSION, 22, "cornered, but STRONG knocks out too: +2")
  s = scores(usual({ enemy = mon({ hp = 30 }), player = mon({ hp = 220, maxHp = 220 }) }), { "TACKLE", "EXPLOSION" })
  eq(s.EXPLOSION, 19, "cornered, half the player's HP: -1")
  s = scores(usual({ enemy = mon({ hp = 30 }), player = mon({ hp = 400, maxHp = 400 }) }), { "TACKLE", "EXPLOSION" })
  eq(s.EXPLOSION, 22, "cornered, a weak hit: +2")
  -- the player's BIG (150) knocks the user out and is faster
  local b = usual({ shown = { "BIG" }, player = mon({ stats = { hp = 100, attack = 50, defense = 50, speed = 90,
    specialAttack = 50, specialDefense = 50 } }) })
  s = scores(b, { "TACKLE", "EXPLOSION" })
  eq(s.EXPLOSION, 15, "full HP but a faster player knocks it out: Explosion")
  b = usual({ shown = { "BIG" }, enemy = mon({ stats = { hp = 100, attack = 50, defense = 50, speed = 90,
    specialAttack = 50, specialDefense = 50 } }) })
  s = scores(b, { "TACKLE", "EXPLOSION" })
  eq(s.EXPLOSION, 20 + Ai.DISMISS, "the user moves first: it can still fight, dismissed")
  -- no bench, the player on two Pokemon
  s = scores(playerBench(battle({ enemy = mon({ hp = 10 }) })), { "TACKLE", "EXPLOSION" })
  eq(s.EXPLOSION, 20 + Ai.DISMISS, "the last Pokemon against two: dismissed")
  s = scores(battle({ enemy = mon({ hp = 10 }) }), { "TACKLE", "EXPLOSION" })
  eq(s.EXPLOSION, 15, "the last against the last: Explosion wins it")
  s = scores(usual({ enemy = mon({ hp = 30 }) }), { "SELFDESTRUCT" })
  eq(s.SELFDESTRUCT, 19, "Self-Destruct alone: no other move, cornered, half the HP")
  -- every other move fails: TOXIC on a poisoned player
  b = usual()
  b.player.status = "poison"
  s = scores(b, { "TOXIC", "EXPLOSION" })
  eq(s.EXPLOSION, 15, "nothing else works: Explosion")
  s = scores(usual({ enemy = mon({ hp = 30 }) }), { "MEMENTO" })
  eq(s.MEMENTO, 19, "Memento cornered: -1")
  s = scores(usual(), { "TACKLE", "MEMENTO" })
  eq(s.MEMENTO, 20 + Ai.DISMISS, "Memento at full HP: dismissed")
end

-- ------------------------------------------------- AI_Aggressive's best
do
  Ai.state.battle = usual()
  local view = { random = function() return 0 end,
    context = { moves = { { id = "TACKLE" }, { id = "EXPLOSION" } }, moveDef = function(m) return DEFS[m] end } }
  local cart = Ai.board(view)
  eq(cart.bestIndex, 1, "Explosion is never the strongest attack")
  Ai.state.battle = nil
end

-- ---------------------------------------------------------- Destiny Bond
do
  local fast = { hp = 100, attack = 50, defense = 50, speed = 90, specialAttack = 50, specialDefense = 50 }
  local s = scores(usual({ shown = { "BIG" }, enemy = mon({ stats = fast }) }), { "TACKLE", "DESTINY_BOND" })
  eq(s.DESTINY_BOND, 17, "knocked out, but moves first: Destiny Bond -3")
  s = scores(usual({ shown = { "BIG" }, player = mon({ stats = fast }) }), { "TACKLE", "DESTINY_BOND" })
  eq(s.DESTINY_BOND, 23, "the player knocks it out first: +3")
  s = scores(usual(), { "TACKLE", "DESTINY_BOND" })
  eq(s.DESTINY_BOND, 20 + Ai.DISMISS, "full HP, no threat: dismissed")
  s = scores(usual({ enemy = mon({ hp = 30 }) }), { "TACKLE", "DESTINY_BOND" })
  eq(s.DESTINY_BOND, 20, "a third of its HP: left to the rest")
end

-- ------------------------------------------------------------ Ghost Curse
do
  local s = scores(usual({ enemy = mon({ hp = 50, types = { "GHOST" } }) }), { "TACKLE", "CURSE" })
  eq(s.CURSE, 23, "a Ghost at half HP: Curse would faint it, +3")
  s = scores(usual({ enemy = mon({ hp = 30, types = { "GHOST" } }) }), { "TACKLE", "CURSE" })
  eq(s.CURSE, 20, "cornered: left to the rest")
  s = scores(usual({ enemy = mon({ types = { "GHOST" } }) }), { "TACKLE", "CURSE" })
  eq(s.CURSE, 20, "full HP: not a sacrifice")
end

-- ---------------------------------------------------------------- evasion
do
  local b = usual()
  b.stages.enemy.evasion = 1
  eq(scores(b, { "DOUBLE_TEAM" }).DOUBLE_TEAM, 20, "+1 evasion: left alone")
  b.stages.enemy.evasion = 2
  eq(scores(b, { "DOUBLE_TEAM", "MINIMIZE" }).MINIMIZE, 22, "+2: +2")
  b.stages.enemy.evasion = 4
  eq(scores(b, { "DOUBLE_TEAM" }).DOUBLE_TEAM, 20 + Ai.DISMISS, "+4: dismissed")
end

-- ------------------------------------------------------------- the switch
do
  local b = usual()
  eq(AiSacrifice.keepsBoosts(Ai, b), false, "no boosts: free to switch")
  b.stages.enemy.evasion = 2
  eq(AiSacrifice.keepsBoosts(Ai, b), true, "+2 evasion: stays")
  b.stages.enemy = { attack = 1, defense = 1 }
  eq(AiSacrifice.keepsBoosts(Ai, b), true, "+1/+1: stays")
  b:volatile(b.enemy).perish = 1
  eq(AiSacrifice.keepsBoosts(Ai, b), false, "Perish Song at one: goes")
  -- Hard: a shown move of a faster player knocks it out
  b = usual({ difficulty = "hard", shown = { "BIG" }, player = mon({ stats = { hp = 100, attack = 50, defense = 50,
    speed = 90, specialAttack = 50, specialDefense = 50 } }) })
  b.stages.enemy = { attack = 2 }
  eq(AiSacrifice.keepsBoosts(Ai, b), false, "Hard, a shown knock-out first: may go")
  b.stages.enemy = { evasion = 2 }
  eq(AiSacrifice.keepsBoosts(Ai, b), true, "Hard, the same with +2 evasion: stays")
  b = usual({ wild = true })
  b.stages.enemy = { attack = 2 }
  eq(AiSacrifice.keepsBoosts(Ai, b), false, "a wild battle: left alone")
end

-- ------------------------------------------------------------ ping-pong
do
  local b = bench(usual())
  b.turn = 5
  eq(AiSacrifice.pingPong(b, 2), false, "no switch yet: free")
  AiSacrifice.noteSwitch(b, 2)
  b.enemyIndex = 2
  b.enemy = b.enemyParty[2]
  b.turn = 6
  eq(AiSacrifice.pingPong(b), true, "switched in last turn: stays")
  b.turn = 7
  eq(AiSacrifice.pingPong(b), false, "a turn later: may go")
  eq(AiSacrifice.pingPong(b, 1), true, "but not back to the one it swapped out")
  eq(AiSacrifice.pingPong(b, 3), false, "to a third one: fine")
  b.turn = 8
  eq(AiSacrifice.pingPong(b, 1), true, "three turns later: still not back")
  b.turn = 9
  eq(AiSacrifice.pingPong(b, 1), false, "four turns later: back is fine")
  b.turn = 6
  b:volatile(b.player).usedMoves = { "BIG" }
  b.player.stats.speed = 90
  eq(AiSacrifice.pingPong(b), false, "a shown move of a faster player knocks it out: goes")
  b:volatile(b.player).usedMoves = { "TACKLE" }
  b:volatile(b.enemy).perish = 1
  eq(AiSacrifice.pingPong(b), false, "Perish Song at one: goes")
end

-- ------------------------------------------------ the switch budget
-- gpicart's playtest (2026-12-02): three Gengar and an Alakazam rotated in
-- against one Scizor.  Two switches against the same player Pokemon, then
-- it fights.
do
  local b = bench(bench(bench(usual())))
  b.turn = 1
  AiSacrifice.noteSwitch(b, 2)
  b.enemyIndex, b.enemy = 2, b.enemyParty[2]
  b.turn = 3
  eq(AiSacrifice.spent(b), false, "one switch: not spent")
  eq(AiSacrifice.pingPong(b, 3), false, "a second switch to a third one: fine")
  AiSacrifice.noteSwitch(b, 3)
  b.enemyIndex, b.enemy = 3, b.enemyParty[3]
  b.turn = 9
  eq(AiSacrifice.spent(b), true, "two switches against the same Pokemon: spent")
  eq(AiSacrifice.pingPong(b), true, "spent: no third switch, even turns later")
  eq(AiSacrifice.pingPong(b, 4), true, "not to a fresh one either")
  b:volatile(b.enemy).perish = 1
  eq(AiSacrifice.pingPong(b), false, "Perish Song at one still gets out")
  b:volatile(b.enemy).perish = nil
  b.player = b.party[2]
  eq(AiSacrifice.spent(b), false, "the player sends another Pokemon: a fresh budget")
  eq(AiSacrifice.pingPong(b, 4), false, "and the switch is free again")
end

print(("polished_cart_aisacrifice_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
