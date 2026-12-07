-- Toxic, Poison and Leech Seed in the trainer AI (cart/runtime/battle/
-- AiResidual.lua), on synthetic battles: the damage race on every
-- DIFFICULTY, the abilities that turn the status round, and the follow-up
-- on Hard and Ultra.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Ai = require("cart.runtime.battle.Ai")
local AiSharp = require("cart.runtime.battle.AiSharp")
local AiResidual = require("cart.runtime.battle.AiResidual")

local checks = require("tests.polished_harness").new()
local eq = checks.eq

local Options = { get = function(save, key)
  if key == "difficulty" then return type(save) == "table" and save.difficulty or "normal" end
  return nil
end }
AiSharp.install(Ai, Options)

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
  for _, id in ipairs(moveIds) do out[id] = AiResidual.score(Ai, cart, cart.byId[id], 20) end
  Ai.state.battle = nil
  return out
end

-- ------------------------------------------------------ the damage race
do
  -- STRONG does 50: two hits on a 100 HP player.
  local s = scores(battle(), { "STRONG", "TOXIC" })
  eq(s.TOXIC, 23, "two hits to win: Toxic discouraged (+3)")
  eq(s.STRONG, 20, "attacks left alone")
  -- TACKLE does 20: five hits; the player's TACKLE does 20 to the user, five hits.
  s = scores(battle(), { "TACKLE", "TOXIC" })
  eq(s.TOXIC, 19, "a slow race and a bulky user: Toxic encouraged (-1)")
  -- three hits: 60 HP player, TACKLE 20
  s = scores(battle({ player = mon({ hp = 60 }) }), { "TACKLE", "TOXIC" })
  eq(s.TOXIC, 22, "three hits to win: +2")
  s = scores(battle({ player = mon({ hp = 60 }) }), { "TACKLE", "TOXIC", "PROTECT" })
  eq(s.TOXIC, 21, "three hits to win with Protect: +1")
  -- a frail user: 30 HP, takes TACKLE 20 -> two hits
  s = scores(battle({ enemy = mon({ hp = 30 }) }), { "TACKLE", "TOXIC" })
  eq(s.TOXIC, 22, "a frail user with no stall: +2")
  s = scores(battle({ enemy = mon({ hp = 30 }) }), { "TACKLE", "TOXIC", "RECOVER" })
  eq(s.TOXIC, 19, "a frail user that can heal: -1")
  s = scores(battle(), { "TACKLE", "TOXIC", "PROTECT" })
  eq(s.TOXIC, 18, "a wall with Protect: -2")
  s = scores(battle({ enemy = mon({ item = "LEFTOVERS", heldEffect = "HELD_LEFTOVERS" }) }), { "WEAK", "TOXIC" })
  eq(s.TOXIC, 18, "Leftovers count as stalling")
  s = scores(battle(), { "WEAK", "TOXIC", "LEECH_SEED" })
  eq(s.TOXIC, 18, "Leech Seed beside Toxic counts as stalling")
  eq(s.LEECH_SEED, 18, "and Toxic beside Leech Seed")
  s = scores(battle(), { "WEAK", "TOXIC", "POISONPOWDER" })
  eq(s.TOXIC, 19, "a second poison move is not stalling")
  -- nothing shown: three hits assumed (the assumed STAB still counts)
  s = scores(battle({ shown = {} , enemy = mon({ hp = 500, maxHp = 500 }) }), { "WEAK", "TOXIC" })
  eq(s.TOXIC, 19, "nothing shown: the assumed STAB reads a bulky user")
  s = scores(battle(), { "STRONG", "POISONPOWDER" })
  eq(s.POISONPOWDER, 23, "Poison Powder runs the same race")
end

-- ---------------------------------------------------------- the abilities
do
  for _, a in ipairs({ "GUTS", "MARVEL_SCALE", "QUICK_FEET", "TOXIC_BOOST", "POISON_HEAL", "MAGIC_GUARD" }) do
    local s = scores(battle({ playerAbility = a }), { "WEAK", "TOXIC", "PROTECT" })
    eq(s.TOXIC, 20 + Ai.DISMISS, a .. ": Toxic dismissed")
  end
  local s = scores(battle({ playerAbility = "SYNCHRONIZE" }), { "WEAK", "TOXIC", "PROTECT" })
  eq(s.TOXIC, 20 + Ai.DISMISS, "Synchronize: Toxic dismissed")
  s = scores(battle({ playerAbility = "SYNCHRONIZE", enemy = mon({ types = { "POISON" } }) }),
    { "WEAK", "TOXIC", "PROTECT" })
  eq(s.TOXIC, 18, "Synchronize against a Poison type: no backfire")
  s = scores(battle({ playerAbility = "GUTS" }), { "WEAK", "LEECH_SEED", "PROTECT" })
  eq(s.LEECH_SEED, 18, "Guts does not stop Leech Seed")
  s = scores(battle({ player = mon({ types = { "GRASS" } }) }), { "WEAK", "LEECH_SEED" })
  eq(s.LEECH_SEED, 20 + Ai.DISMISS, "Leech Seed on a Grass type dismissed")
end

-- ------------------------------------------------------------ the scope
do
  eq(scores(battle({ wild = true }), { "STRONG", "TOXIC" }).TOXIC, 20, "a wild battle: left alone")
  eq(scores(battle({ prebuilt = true }), { "STRONG", "TOXIC" }).TOXIC, 20, "a prebuilt roster: left alone")
  eq(scores(battle({ difficulty = "hard" }), { "STRONG", "TOXIC" }).TOXIC, 23, "Hard: the same race")
end

-- -------------------------------------------------------- the follow-up
do
  local function poisoned(o)
    local b = battle(o)
    b.player.status = "toxic"
    return b
  end
  local hurt = function() return mon({ hp = 60 }) end
  local s = scores(poisoned({ difficulty = "hard", enemy = hurt() }), { "TACKLE", "RECOVER", "PROTECT", "SUBSTITUTE" })
  eq(s.RECOVER, 19, "Hard, player poisoned, under 2/3: heal (-1)")
  eq(s.PROTECT, 17, "Hard, player poisoned: Protect (-3)")
  eq(s.SUBSTITUTE, 19, "Hard, player poisoned, above half: Substitute (-1)")
  eq(s.TACKLE, 20, "attacks left alone")
  s = scores(poisoned({ difficulty = "hard" }), { "RECOVER" })
  eq(s.RECOVER, 20, "Hard, near full HP: no heal push")
  local b = poisoned({ difficulty = "hard" })
  b:volatile(b.enemy).protectCount = 1
  eq(scores(b, { "PROTECT" }).PROTECT, 20, "Hard: no Protect twice in a row")
  b = battle({ difficulty = "hard", enemy = hurt() })
  b:volatile(b.player).leechSeed = true
  eq(scores(b, { "PROTECT" }).PROTECT, 17, "Hard, player seeded: Protect")
  s = scores(battle({ difficulty = "hard", enemy = hurt() }), { "RECOVER", "PROTECT" })
  eq(s.PROTECT, 20, "Hard, nothing draining: left alone")
  s = scores(poisoned({ enemy = hurt() }), { "RECOVER", "PROTECT", "SUBSTITUTE" })
  eq(s.PROTECT + s.RECOVER + s.SUBSTITUTE, 60, "Normal: no follow-up")
end

print(("polished_cart_airesidual_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
