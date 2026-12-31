-- Hard's status and stat moves with a reason (cart/runtime/battle/
-- AiValue.lua, battle AI audit PR 2), on synthetic battles.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Ai = require("cart.runtime.battle.Ai")
local AiSharp = require("cart.runtime.battle.AiSharp")
local AiValue = require("cart.runtime.battle.AiValue")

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
  SWAGGER = def("SWAGGER", 0, "EFFECT_SWAGGER"),
  HYPNOSIS = def("HYPNOSIS", 0, "EFFECT_SLEEP", "PSYCHIC_TYPE"),
  WILL_O_WISP = def("WILL_O_WISP", 0, "EFFECT_BURN", "FIRE"),
  REST = def("REST", 0, "EFFECT_HEAL", "PSYCHIC_TYPE"),
  SLEEP_TALK = def("SLEEP_TALK", 0, "EFFECT_SLEEP_TALK"),
  SPIKES = def("SPIKES", 0, "EFFECT_SPIKES", "GROUND"),
  LEER = def("LEER", 0, "EFFECT_DEFENSE_DOWN"),
  SCARY_FACE = def("SCARY_FACE", 0, "EFFECT_SPEED_DOWN_2"),
  HARDEN = def("HARDEN", 0, "EFFECT_DEFENSE_UP"),
  AMNESIA = def("AMNESIA", 0, "EFFECT_SP_DEF_UP_2", "PSYCHIC_TYPE"),
  BELLY_DRUM = def("BELLY_DRUM", 0, "EFFECT_BELLY_DRUM"),
  LIGHT_SCREEN = def("LIGHT_SCREEN", 0, "EFFECT_LIGHT_SCREEN", "PSYCHIC_TYPE"),
  SPECIAL = def("SPECIAL", 40, "EFFECT_NORMAL_HIT", "NORMAL", { category = "SPECIAL" }),
  BIG = def("BIG", 200),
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
    data = { type_chart = {} }, save = { difficulty = o.difficulty or "hard" },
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
AiValue.install(Ai)
local function party(n)
  local out = {}
  for i = 1, n do out[i] = mon({}) end
  return out
end
local function board(b, moveIds)
  Ai.state.battle = b
  local list = {}
  for _, id in ipairs(moveIds) do list[#list + 1] = { id = id } end
  local view = { random = function() return 0 end,
    context = { moves = list, moveDef = function(m) return DEFS[m] end } }
  local cart = Ai.board(view)
  return cart
end
local function scores(b, moveIds)
  local cart = board(b, moveIds)
  local out = {}
  for _, id in ipairs(moveIds) do out[id] = AiValue.score(Ai, cart, cart.byId[id], 20) end
  Ai.state.battle = nil
  return out
end
local function special() return mon({ stats = { hp = 100, attack = 30, defense = 50, speed = 50,
  specialAttack = 90, specialDefense = 50 } }) end

-- ------------------------------------------------------------- Swagger
do
  -- The player's TACKLE does 20: five hits on the user.
  local s = scores(battle({ player = special(), shown = { "SPECIAL" } }), { "TACKLE", "SWAGGER" })
  eq(s.SWAGGER, 19, "Swagger against a special attacker, the user takes five hits: -1")
  s = scores(battle(), { "TACKLE", "SWAGGER" })
  eq(s.SWAGGER, 22, "against a physical attacker: +2")
  s = scores(battle({ player = special(), shown = { "BIG" } }), { "TACKLE", "SWAGGER" })
  eq(s.SWAGGER, 22, "a frail user (one hit): +2")
  s = scores(battle({ difficulty = "normal" }), { "TACKLE", "SWAGGER" })
  eq(s.SWAGGER, 20, "Normal: left alone")
  -- Ai.lua's AI_Smart rule steps aside on Hard.
  local b = battle()
  local cart = board(b, { "SWAGGER" })
  eq(Ai.SMART.EFFECT_SWAGGER(cart, cart.byId.SWAGGER), 0, "AI_Smart's Swagger rule: 0 on Hard")
  Ai.state.battle = nil
end

-- ------------------------------------------------- sleep, burn, Rest
do
  local s = scores(battle(), { "TACKLE", "HYPNOSIS", "WILL_O_WISP" })
  eq(s.HYPNOSIS, 18, "sleep on a healthy target: -2")
  eq(s.WILL_O_WISP, 19, "burn against a physical attacker: -1")
  s = scores(battle({ player = special(), shown = { "SPECIAL" } }), { "TACKLE", "WILL_O_WISP" })
  eq(s.WILL_O_WISP, 21, "burn against a special attacker: +1")
  -- the user is slower and the shown BIG knocks it out first
  s = scores(battle({ enemy = mon({ stats = { hp = 100, attack = 50, defense = 50, speed = 10,
    specialAttack = 50, specialDefense = 50 } }), shown = { "BIG" } }), { "TACKLE", "HYPNOSIS" })
  eq(s.HYPNOSIS, 20, "sleep when the user is knocked out first: no encouragement")
  local p = mon({})
  p.status = "paralysis"
  s = scores(battle({ player = p }), { "TACKLE", "HYPNOSIS" })
  eq(s.HYPNOSIS, 20, "sleep on a statused target: left to AI_Basic")
  s = scores(battle({ enemy = mon({ hp = 63 }) }), { "TACKLE", "REST" })
  eq(s.REST, 22, "Rest at 63% HP: +2")
  s = scores(battle({ enemy = mon({ hp = 63 }) }), { "TACKLE", "REST", "SLEEP_TALK" })
  eq(s.REST, 20, "Rest with Sleep Talk: left alone")
  s = scores(battle({ enemy = mon({ hp = 40 }) }), { "TACKLE", "REST" })
  eq(s.REST, 20, "Rest under half HP: left alone")
end

-- ------------------------------------------------------------ low HP
do
  -- 30 HP, slower, the shown BIG knocks it out
  local slow = { hp = 100, attack = 50, defense = 50, speed = 10, specialAttack = 50, specialDefense = 50 }
  local s = scores(battle({ enemy = mon({ hp = 30, stats = slow }), shown = { "BIG" } }),
    { "TACKLE", "LIGHT_SCREEN", "PROTECT", "HYPNOSIS" })
  eq(s.LIGHT_SCREEN, 22, "a screen at a third HP before a knock-out: +2")
  eq(s.PROTECT, 20, "Protect stops the hit")
  eq(s.HYPNOSIS, 22, "sleep from a slower user does not")
  local fast = { hp = 100, attack = 50, defense = 50, speed = 90, specialAttack = 50, specialDefense = 50 }
  s = scores(battle({ enemy = mon({ hp = 30, stats = fast }), shown = { "BIG" } }), { "TACKLE", "HYPNOSIS" })
  eq(s.HYPNOSIS, 18, "sleep from a faster user stops it (and is encouraged)")
end

-- ----------------------------------------------------------- hazards
do
  local b = battle()
  b.party = party(4)
  b.player = b.party[1]
  b.vol[b.player] = { usedMoves = { "TACKLE" } }
  local s = scores(b, { "TACKLE", "SPIKES" })
  eq(s.SPIKES, 18, "Spikes on the first turn against four: -2")
  b = battle()
  b.party = party(2)
  b.player = b.party[1]
  b.vol[b.player] = { usedMoves = { "TACKLE" } }
  s = scores(b, { "TACKLE", "SPIKES" })
  eq(s.SPIKES, 22, "Spikes against two: +2")
end

-- ---------------------------------------------------------- Belly Drum
do
  local slow = { hp = 100, attack = 50, defense = 50, speed = 10, specialAttack = 50, specialDefense = 50 }
  local s = scores(battle({ enemy = mon({ hp = 60, stats = slow }) }), { "TACKLE", "BELLY_DRUM" })
  eq(s.BELLY_DRUM, 20 + Ai.DISMISS, "Belly Drum when a faster hit leaves half HP: dismissed")
  s = scores(battle({ enemy = mon({ stats = slow }) }), { "TACKLE", "BELLY_DRUM" })
  eq(s.BELLY_DRUM, 20, "at full HP the hit leaves more than half: left")
end

-- ------------------------------------------------------- stat-downs
do
  -- the user takes five hits; its TACKLE (20) needs five on the player
  local b = battle()
  local cart = board(b, { "TACKLE", "GROWL", "LEER", "SCARY_FACE" })
  eq(AiValue.down(cart, cart.byId.GROWL), -2, "Growl against a physical attacker in a slow race: -2")
  eq(AiValue.down(cart, cart.byId.LEER), -2, "Leer with a physical best attack: -2")
  eq(AiValue.down(cart, cart.byId.SCARY_FACE), -2, "Scary Face on a speed tie (the player first): -2")
  b.stages.player.attack = -2
  eq(AiValue.down(cart, cart.byId.GROWL), 2, "Growl at -2 already: +2")
  Ai.state.battle = nil
  b = battle({ player = mon({ stats = { hp = 100, attack = 50, defense = 50, speed = 10,
    specialAttack = 50, specialDefense = 50 } }) })
  cart = board(b, { "TACKLE", "SCARY_FACE" })
  eq(AiValue.down(cart, cart.byId.SCARY_FACE), 2, "Scary Face against a slower player: +2")
  Ai.state.battle = nil
  b = battle({ player = special(), shown = { "SPECIAL" } })
  cart = board(b, { "TACKLE", "GROWL" })
  eq(AiValue.down(cart, cart.byId.GROWL), 2, "Growl against a special attacker: +2")
  Ai.state.battle = nil
  b = battle()
  cart = board(b, { "STRONG", "GROWL" })
  eq(AiValue.down(cart, cart.byId.GROWL), 2, "the user wins in two hits: +2")
  Ai.state.battle = nil
  b = battle({ difficulty = "normal" })
  cart = board(b, { "TACKLE", "GROWL" })
  eq(AiValue.down(cart, cart.byId.GROWL), nil, "Normal: Polished's rule")
  Ai.state.battle = nil
end

-- An accuracy drop at -2 has done what it can, while an attack works.
do
  DEFS.FLASH = { id = "FLASH", power = 0, type = "NORMAL", effect = "EFFECT_ACCURACY_DOWN", category = "STATUS",
    accuracy = 100 }
  local function flash(o, stage, moves)
    local b = battle(o)
    b.stages.player.accuracy = stage
    local cart = board(b, moves or { "TACKLE", "FLASH" })
    local d = AiValue.down(cart, cart.byId.FLASH)
    Ai.state.battle = nil
    return d
  end
  eq(flash({}, -1), nil, "Flash at -1: Polished's rule")
  eq(flash({}, -2), Ai.DISMISS, "Flash at -2: dismissed")
  eq(flash({}, -2, { "FLASH", "GROWL" }), nil, "with no attack: Polished's rule")
  eq(flash({ difficulty = "normal" }, -2), nil, "Normal: Polished's rule")
end

-- ------------------------------------------------- defensive boosts
do
  local b = battle()
  local cart = board(b, { "TACKLE", "HARDEN", "AMNESIA" })
  eq(AiValue.defensive(cart, cart.byId.HARDEN), true, "Harden against a physical threat passes")
  eq(AiValue.defensive(cart, cart.byId.AMNESIA), false, "Amnesia against a physical threat does not")
  eq(AiValue.defensive(cart, cart.byId.TACKLE), true, "not a defensive boost: passes")
  Ai.state.battle = nil
end

-- ------------------------------------------------------------ the scope
do
  eq(scores(battle({ wild = true }), { "TACKLE", "HYPNOSIS" }).HYPNOSIS, 20, "a wild battle: left alone")
  eq(scores(battle({ prebuilt = true }), { "TACKLE", "HYPNOSIS" }).HYPNOSIS, 20, "a prebuilt roster: left alone")
  eq(scores(battle({ difficulty = "ultra" }), { "TACKLE", "HYPNOSIS" }).HYPNOSIS, 18, "Ultra: as Hard")
end

print(("polished_cart_aivalue_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
