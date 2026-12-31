-- The replacement after a faint (cart/runtime/battle/Ai.lua's
-- Ai.replacement and Ai.patchReplacement, ai-wild plan PR 1), on synthetic
-- battles: Polished's GetSwitchScores pick on every difficulty, the first
-- of a tie, a link battle and a wild battle left to the engine, and Hard's
-- pick skipping the bench Pokemon a shown move knocks out.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Ai = require("cart.runtime.battle.Ai")
local AiSharp = require("cart.runtime.battle.AiSharp")
local Battle = require("src.battle.gen2.Battle")
local Damage = require("src.battle.gen2.Damage")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

AiSharp.install(Ai, { get = function(save, key)
  if key == "difficulty" then return type(save) == "table" and save.difficulty or "normal" end
end })

-- A small type chart: Water beats Fire, Fire resists Fire, Grass resists Water.
local ROWS = { ["WATER/FIRE"] = 20, ["FIRE/FIRE"] = 5, ["WATER/GRASS"] = 5, ["FIRE/GRASS"] = 20,
  ["WATER/WATER"] = 5, ["GRASS/WATER"] = 20 }
local typeMultiplier = Damage.typeMultiplier
Damage.typeMultiplier = function(moveType, types)
  local x = 10
  for _, t in ipairs(types or {}) do
    local r = ROWS[moveType .. "/" .. t]
    if r then x = math.floor(x * r / 10) end
  end
  return x
end

local DEFS = {
  TACKLE = { id = "TACKLE", power = 40, type = "NORMAL", effect = "EFFECT_NORMAL_HIT", category = "PHYSICAL", accuracy = 100 },
  EMBER = { id = "EMBER", power = 40, type = "FIRE", effect = "EFFECT_NORMAL_HIT", category = "SPECIAL", accuracy = 100 },
  WATER_GUN = { id = "WATER_GUN", power = 40, type = "WATER", effect = "EFFECT_NORMAL_HIT", category = "SPECIAL", accuracy = 100 },
  VINE = { id = "VINE", power = 40, type = "GRASS", effect = "EFFECT_NORMAL_HIT", category = "SPECIAL", accuracy = 100 },
}
local function mon(o)
  o.stats = o.stats or { hp = o.maxHp or 100, attack = 50, defense = 50, speed = 50,
    specialAttack = 50, specialDefense = 50 }
  o.maxHp = o.maxHp or 100
  o.hp = o.hp or o.maxHp
  o.level = o.level or 20
  o.moves = o.moves or { { id = "TACKLE" } }
  o.types = o.types or { "NORMAL" }
  return o
end
local function battle(o)
  local fainted = mon({ hp = 0 })
  local party = { fainted }
  for _, m in ipairs(o.bench) do party[#party + 1] = m end
  local player = o.player or mon({ types = { "FIRE" }, moves = { { id = "EMBER" } } })
  local b = {
    enemy = fainted, player = player, enemyParty = party, party = { player },
    enemyIndex = 1, playerIndex = 1, stages = { enemy = {}, player = {} }, screens = { enemy = {}, player = {} },
    data = { type_chart = {} }, save = { difficulty = o.difficulty or "normal" },
    trainer = o.wild and nil or (o.trainer or { class = 4, attributes = { 0, 0, 25, 0, 0, 0, 0 }, items = {} }),
    wild = o.wild, linkBattle = o.link, vol = {}, participants = {},
  }
  function b:volatile(m) self.vol[m] = self.vol[m] or {} return self.vol[m] end
  function b:sideOf(m) return m == self.player and "player" or "enemy" end
  function b:battlerTypes(m) return m.types end
  function b:matchupsAgainst() return nil end
  function b:effectiveSpeed(m) return (m.stats or {}).speed or 1 end
  function b:moveDef(id) return DEFS[id] end
  function b:speciesDef(m) return { types = m.types } end
  function b:heldEffect(m) return m.heldEffect, 0 end
  for _, m in ipairs(party) do b:volatile(m).ability = false end
  b:volatile(player).ability = false
  return b
end
Ai.Rules = { damage = function(c) return math.floor((c.opts.power or c.move.power) / 2) end }

-- ------------------------------------------------- Ai.replacement
do
  -- The player's Fire mon: a Grass bench mon loses, a Water one wins.
  local grass = mon({ types = { "GRASS" }, moves = { { id = "VINE" } } })
  local water = mon({ types = { "WATER" }, moves = { { id = "WATER_GUN" } } })
  local normal = mon({})
  local b = battle({ bench = { grass, normal, water } })
  eq(Ai.replacement(b), 4, "Normal: GetSwitchScores' best (the Water mon), not the party's order")
  local tie = battle({ bench = { mon({}), mon({}) } })
  eq(Ai.replacement(tie), 2, "a tie keeps the first")
  eq(Ai.replacement(battle({ bench = { grass, water }, link = true })), nil, "a link battle: the engine's")
  eq(Ai.replacement(battle({ bench = { grass, water }, wild = true })), nil, "a wild battle: the engine's")
end

-- ------------------------------------------------- Hard
do
  -- Two Water mons; the player has shown Vine, which knocks the frail one out.
  local frail = mon({ types = { "WATER" }, moves = { { id = "WATER_GUN" } }, hp = 10 })
  local sturdy = mon({ types = { "WATER" }, moves = { { id = "WATER_GUN" } }, hp = 100 })
  local player = mon({ types = { "FIRE" }, moves = { { id = "EMBER" }, { id = "VINE" } } })
  local normal = battle({ bench = { frail, sturdy }, player = player })
  normal:volatile(player).usedMoves = { "VINE" }
  eq(Ai.replacement(normal), 2, "Normal: the first of the tie, whatever was shown")
  local hard = battle({ bench = { frail, sturdy }, player = player, difficulty = "hard" })
  hard:volatile(player).usedMoves = { "VINE" }
  eq(Ai.replacement(hard), 3, "Hard: never the one a shown move knocks out")
  local tower = battle({ bench = { frail, sturdy }, player = player, difficulty = "hard",
    trainer = { class = 4, attributes = { 0, 0, 25, 0, 0, 0, 0 }, items = {}, prebuilt = true } })
  tower:volatile(player).usedMoves = { "VINE" }
  eq(Ai.replacement(tower), 2, "Hard, a prebuilt roster: the parity layer only")
end

-- ------------------------------------------------- Hard: the ace kept
do
  local function fire(speed) return mon({ types = { "FIRE" }, moves = { { id = "EMBER" } }, hp = 100,
    stats = { hp = 100, attack = 50, defense = 50, speed = speed, specialAttack = 50, specialDefense = 50 } }) end
  local function grass(level, hp, speed)
    return mon({ types = { "GRASS" }, moves = { { id = "VINE" } }, level = level, hp = hp, maxHp = 200,
      stats = { hp = 200, attack = 50, defense = 50, speed = speed or 10, specialAttack = 50, specialDefense = 50 } })
  end
  local function pick(bench, player)
    local b = battle({ bench = bench, player = player, difficulty = "hard" })
    b:volatile(player).usedMoves = { "EMBER" }
    return Ai.replacement(b)
  end
  -- An attack does 20 here: Vine needs five on the Fire mon.
  eq(pick({ grass(45, 20), grass(30, 15), grass(50, 20) }, fire(100)), 3, "none gets to act: the lowest level")
  eq(pick({ grass(30, 40), grass(45, 60), grass(50, 40) }, fire(100)), 3, "none wins: the closest of those that act")
  local water = mon({ types = { "WATER" }, moves = { { id = "WATER_GUN" } }, level = 50, hp = 160, maxHp = 200 })
  eq(pick({ grass(30, 40), grass(45, 60), water }, fire(100)), 4, "one wins: it comes in, ace or not")
end

-- ------------------------------------------------- the patch on the engine
do
  Ai.patchReplacement(Battle)
  Ai.patchReplacement(Battle) -- twice is once
  local function stub(b)
    b.sent = {}
    function b:announceEnemyFaint() self.enemyFaintAnnounced = self.enemy end
    function b:announcePlayerFaint() end
    function b:awardExperience() end
    function b:emit() end
    function b:forcedReplacement(side, index) self.sent[#self.sent + 1] = { side, index } end
    return setmetatable(b, { __index = Battle })
  end
  local grass = mon({ types = { "GRASS" }, moves = { { id = "VINE" } } })
  local water = mon({ types = { "WATER" }, moves = { { id = "WATER_GUN" } } })
  local b = stub(battle({ bench = { grass, water } }))
  b:resolveFaints(true)
  check(b.sent[1] and b.sent[1][1] == "enemy" and b.sent[1][2] == 3,
    "resolveFaints sends the Water mon (sent " .. tostring(b.sent[1] and b.sent[1][2]) .. ")")
  -- Both down: the pick waits in pendingEnemyIndex (DoubleSwitch).
  local both = stub(battle({ bench = { grass, water } }))
  both.player.hp = 0
  both.party[2] = mon({})
  both:resolveFaints(true)
  eq(both.pendingEnemyIndex, 3, "a mutual faint: the pick is the one held for DoubleSwitch")
  -- Outside resolveFaints the engine's first healthy stands.
  eq(Battle.firstHealthy(b.enemyParty), 2, "firstHealthy elsewhere: the party's order")
  local link = stub(battle({ bench = { grass, water }, link = true }))
  link.enemyFaintAnnounced = nil
  link:resolveFaints(true)
  eq(link.sent[1], nil, "a link battle: the engine's path, no forced replacement")
  eq(Battle.firstHealthy(link.party), 1, "the player's party: untouched")
end

Damage.typeMultiplier = typeMultiplier
print(("polished_cart_ai_replacement_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
