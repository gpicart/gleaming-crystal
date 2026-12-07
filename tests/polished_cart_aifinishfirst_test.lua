-- Finish before healing (cart/runtime/battle/AiFinishFirst.lua): no item
-- and no voluntary switch with a knock-out in hand, a potion only in
-- danger, and Normal's moves at a quarter HP, on synthetic battles.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Ai = require("cart.runtime.battle.Ai")
local AiSharp = require("cart.runtime.battle.AiSharp")
local AiFinishFirst = require("cart.runtime.battle.AiFinishFirst")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local Options = { get = function(save, key)
  if key == "difficulty" then return type(save) == "table" and save.difficulty or "normal" end
  return nil
end }
AiSharp.install(Ai, Options)
Ai.finishFirst = AiFinishFirst

local function def(id, power, effect, t, extra)
  local d = { id = id, power = power, type = t or "NORMAL", effect = effect or "EFFECT_NORMAL_HIT",
    category = power > 0 and "PHYSICAL" or "STATUS", accuracy = 100, priority = 0 }
  for k, v in pairs(extra or {}) do d[k] = v end
  return d
end
local DEFS = {
  TACKLE = def("TACKLE", 40), STRONG = def("STRONG", 100), WEAK = def("WEAK", 10),
  QUICK = def("QUICK", 100, nil, nil, { priority = 1 }),
  GROWL = def("GROWL", 0, "EFFECT_ATTACK_DOWN"),
  SWORDS_DANCE = def("SWORDS_DANCE", 0, "EFFECT_ATTACK_UP_2"),
  RECOVER = def("RECOVER", 0, "EFFECT_HEAL"),
  CONFUSE_RAY = def("CONFUSE_RAY", 0, "EFFECT_CONFUSE", "GHOST"),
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
local function moves(list)
  local out = {}
  for _, id in ipairs(list) do out[#out + 1] = { id = id, pp = 10 } end
  return out
end
local function battle(o)
  o = o or {}
  local enemy = o.enemy or mon({ moves = moves({ "TACKLE" }) })
  local player = o.player or mon({})
  local b = {
    enemy = enemy, player = player, enemyParty = { enemy, mon({ level = 10, moves = moves({ "TACKLE" }) }) },
    party = { player, mon({}) },
    enemyIndex = 1, playerIndex = 1, stages = { enemy = {}, player = {} }, screens = { enemy = {}, player = {} },
    data = { type_chart = {} }, save = { difficulty = o.difficulty or "normal" },
    trainer = { class = 4, attributes = { 0, 0, 25, 0, 0, o.byte or Ai.CONTEXT_USE, 0 },
      items = o.items or { "SUPER_POTION" }, prebuilt = o.prebuilt },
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
  function b.moveDisabled() return false end
  b:volatile(enemy).ability = false
  b:volatile(player).ability = false
  b:volatile(player).usedMoves = o.shown or { "WEAK", "GROWL", "GROWL", "GROWL" }
  b:volatile(player).lastMove = o.last
  return b
end
-- damage: power / 2, both ways
Ai.Rules = { damage = function(c) return math.floor((c.opts.power or c.move.power) / 2) end }
local function carry() return 0 end

-- ------------------------------------------------------------ finish first
do
  -- Tackle does 20 (17 at the minimum roll); the player at 15 HP.
  local b = battle({ enemy = mon({ hp = 20, moves = moves({ "TACKLE" }) }), player = mon({ hp = 15 }) })
  check(AiFinishFirst.finishes(Ai, b), "a knock-out in hand: finish first")
  eq(Ai.tryItem(b, carry), nil, "no potion at a fifth HP with the knock-out")
  b.player.hp = 30
  check(not AiFinishFirst.finishes(Ai, b), "no knock-out: nothing to finish")
  b.player.hp = 15
  b.enemy.status = "sleep"
  check(not AiFinishFirst.finishes(Ai, b), "asleep, it cannot attack")
  b.enemy.status = nil
  b.wild = true
  check(not AiFinishFirst.finishes(Ai, b), "not in a wild battle")
end

do
  -- The player is faster and has shown STRONG (50 > the enemy's 20 HP).
  local function race(enemyMoves)
    return battle({ enemy = mon({ hp = 20, speed = 10, moves = moves(enemyMoves) }),
      player = mon({ hp = 15, speed = 90 }), shown = { "STRONG" } })
  end
  check(not AiFinishFirst.finishes(Ai, race({ "TACKLE" })), "the player knocks it out first: as before")
  -- STRONG does 50: a Potion (20 -> 40 HP) does not outlast it, a Max
  -- Potion (100) does.
  check(not AiFinishFirst.outlasts(Ai, race({ "TACKLE" }), "POTION"), "a Potion that dies to the hit: attack")
  check(AiFinishFirst.outlasts(Ai, race({ "TACKLE" }), "MAX_POTION"), "a Max Potion that outlasts it: heal")
  local none = race({ "WEAK" })
  check(AiFinishFirst.outlasts(Ai, none, "POTION"), "no knock-out in hand: the old rule")
  check(AiFinishFirst.finishes(Ai, race({ "TACKLE", "QUICK" })), "a priority knock-out goes first: finish")
  local slow = race({ "TACKLE" })
  slow.enemy.stats.speed, slow.player.stats.speed = 90, 10
  check(AiFinishFirst.finishes(Ai, slow), "the enemy faster: finish")
end

do
  -- The switch: Polished's matchup would leave (SWITCH_OFTEN, a big gap),
  -- but the knock-out stays.
  local b = battle({ enemy = mon({ hp = 20, moves = moves({ "TACKLE" }) }), player = mon({ hp = 15 }),
    byte = Ai.SWITCH_OFTEN })
  local original = Ai.wantsSwitch
  Ai.wantsSwitch = function() return 0x30, 2 end
  eq(Ai.maybeSwitch(b, function() return 255 end), nil, "a knock-out in hand: no switch")
  b.player.hp = 60
  eq(Ai.maybeSwitch(b, function() return 255 end), 2, "without it, the switch as before")
  b.player.hp = 15
  b:volatile(b.enemy).perish = 1
  eq(Ai.maybeSwitch(b, function() return 255 end), 2, "Perish Song at one still switches")
  Ai.wantsSwitch = original
end

-- ------------------------------------------------------------ danger
do
  -- At 40 HP, the player's best shown hit 5 (WEAK): no danger.
  local b = battle({ enemy = mon({ hp = 40, moves = moves({ "WEAK" }) }), player = mon({ hp = 100 }) })
  check(not AiFinishFirst.inDanger(Ai, b), "a weak player: no danger at 40%")
  eq(Ai.tryItem(b, carry), nil, "so no potion")
  b:volatile(b.player).usedMoves = { "TACKLE" }
  check(AiFinishFirst.inDanger(Ai, b), "two Tackles (40) take what is left: danger")
  eq(Ai.tryItem(b, carry), "SUPER_POTION", "the potion")
  b.enemy.hp = 60
  check(not AiFinishFirst.inDanger(Ai, b), "never above half HP")
  -- Nothing shown: the assumed STAB (40 power at no badges -> 20).
  b.enemy.hp = 40
  b:volatile(b.player).usedMoves = {}
  check(AiFinishFirst.inDanger(Ai, b), "nothing shown: the assumed STAB counts")
  -- Full Heal keeps its rule with no danger.
  local sleepy = battle({ enemy = mon({ hp = 100, status = "sleep", moves = moves({ "WEAK" }) }),
    items = { "FULL_HEAL" } })
  eq(Ai.tryItem(sleepy, carry), "FULL_HEAL", "Full Heal on sleep, as before")
end

-- ------------------------------------------------------------ Normal, low HP
local function scores(b, ids)
  Ai.state.battle = b
  local list = {}
  for _, id in ipairs(ids) do list[#list + 1] = { id = id } end
  local view = { random = function() return 0 end,
    context = { moves = list, moveDef = function(m) return DEFS[m] end } }
  local cart = Ai.board(view)
  local out = {}
  for _, id in ipairs(ids) do out[id] = AiFinishFirst.lowScore(Ai, cart, cart.byId[id], 20) end
  Ai.state.battle = nil
  return out
end
do
  local ids = { "TACKLE", "GROWL", "SWORDS_DANCE", "RECOVER", "CONFUSE_RAY" }
  local b = battle({ enemy = mon({ hp = 20, moves = moves(ids) }), last = "TACKLE", shown = { "TACKLE" } })
  local s = scores(b, ids)
  eq(s.TACKLE, 20, "an attack untouched")
  eq(s.GROWL, 22, "a stat-down at a fifth HP: +2")
  eq(s.SWORDS_DANCE, 22, "a set-up move at a fifth HP: +2")
  eq(s.RECOVER, 20, "Recover (50) heals more than the last hit (20): kept")
  eq(s.CONFUSE_RAY, 20, "other status moves untouched")
  b:volatile(b.player).usedMoves, b:volatile(b.player).lastMove = { "STRONG" }, "STRONG"
  eq(scores(b, ids).RECOVER, 22, "Recover (50) no more than the last hit (50): +2")
  b.enemy.hp = 30
  eq(scores(b, ids).GROWL, 20, "above a quarter: nothing")
  b.enemy.hp = 20
  b.save.difficulty = "hard"
  eq(scores(b, ids).GROWL, 20, "Hard reads the damage race already: nothing")
end

print(("polished cart aifinishfirst: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
