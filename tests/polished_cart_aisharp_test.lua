-- DIFFICULTY Hard and Ultra's sharper AI (cart/runtime/battle/AiSharp.lua,
-- phase 18), on synthetic battles: the roll sites' smart branches, the
-- first turn, the full bag, and Normal left as Polished's.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Ai = require("cart.runtime.battle.Ai")
local AiSharp = require("cart.runtime.battle.AiSharp")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- A stand-in for Options: the save says its difficulty.
local Options = { get = function(save, key)
  if key == "difficulty" then return type(save) == "table" and save.difficulty or "normal" end
  return nil
end }
AiSharp.install(Ai, Options)

-- ------------------------------------------- Normal is Polished's, whole
-- The whole AI suite with the seam installed and no save (Normal): every
-- score as before.  It exits non-zero on a failure.
do
  local out = io.popen("LUA_PATH='" .. package.path .. "' " .. (os.getenv("LUA") or "luajit") .. " -e \"" ..
    "local Ai = require('cart.runtime.battle.Ai'); " ..
    "require('cart.runtime.battle.AiSharp').install(Ai, { get = function() return 'normal' end }); " ..
    "dofile('tests/polished_cart_ai_test.lua')\" 2>&1")
  local text = out:read("*a")
  local ok = out:close()
  check(ok == true or ok == 0, "the AI suite on Normal with the seam in: " .. text:gsub("\n", " | "))
  check(text:match("polished_cart_ai_test: (%d+)/(%1)") ~= nil, "every AI test passes on Normal")
end

-- ------------------------------------------------------------ the board
local DEFS = {
  TACKLE = { id = "TACKLE", power = 40, type = "NORMAL", effect = "EFFECT_NORMAL_HIT", category = "PHYSICAL", effectId = 0 },
  SWORDS_DANCE = { id = "SWORDS_DANCE", power = 0, type = "NORMAL", effect = "EFFECT_ATTACK_UP_2",
    category = "STATUS", effectId = 42 },
  GROWL = { id = "GROWL", power = 0, type = "NORMAL", effect = "EFFECT_ATTACK_DOWN", category = "STATUS", effectId = 57 },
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
  local enemy, player = o.enemy or mon({}), o.player or mon({})
  local b = {
    enemy = enemy, player = player, enemyParty = o.enemyParty or { enemy }, party = { player },
    enemyIndex = 1, playerIndex = 1, stages = { enemy = {}, player = {} }, screens = { enemy = {}, player = {} },
    data = { type_chart = {} }, save = { difficulty = o.difficulty or "hard" },
    trainer = o.trainer or { class = 4, attributes = { 0, 0, 25, 0, 0, 0, 0 }, items = {} },
    wild = o.wild, vol = {}, inBattleTowerBattle = o.tower,
  }
  function b:volatile(m) self.vol[m] = self.vol[m] or {} return self.vol[m] end
  function b:sideOf(m) return m == self.player and "player" or "enemy" end
  function b:battlerTypes(m) return m.types or { "NORMAL" } end
  function b:matchupsAgainst() return nil end
  function b:effectiveSpeed(m) return (m.stats or {}).speed or 1 end
  function b:moveDef(id) return DEFS[id] end
  function b:speciesDef(m) return { types = m.types } end
  function b:heldEffect(m) return m.heldEffect, 0 end
  b:volatile(enemy).ability = false
  b:volatile(player).ability = false
  return b
end
Ai.Rules = { damage = function(c) return math.floor((c.opts.power or c.move.power) / 2) end }

-- ---------------------------------------------------------- the sites
do
  local hard, normal = battle(), battle({ difficulty = "normal" })
  local n = 0
  for site, branch in pairs(AiSharp.SITES) do
    n = n + 1
    eq(AiSharp.byte(site, hard), branch == "carry" and 0 or 255, "Hard: " .. site)
    eq(AiSharp.byte(site, normal), nil, "Normal: " .. site .. " rolls")
  end
  check(n >= 60, "every site listed (" .. n .. ")")
  for site in pairs(AiSharp.ROLLED) do
    eq(AiSharp.byte(site, hard), nil, "Hard: " .. site .. " keeps its roll (a peek at the player's move)")
  end
  eq(AiSharp.byte("SETUP_FIRST", battle({ difficulty = "ultra" })), 255, "Ultra as Hard")
  eq(AiSharp.byte("SETUP_FIRST", battle({ wild = true })), nil, "a wild battle rolls")
  eq(AiSharp.byte("SETUP_FIRST", battle({ tower = true })), nil, "the Battle Tower rolls")
  eq(AiSharp.byte("NO_SUCH_SITE", hard), nil, "an unknown site rolls")
end

-- ------------------------------------------------------- the first turn
do
  local hard, normal = battle(), battle({ difficulty = "normal" })
  eq(Ai.enemyTurns(hard), 0, "Hard: the enemy's first turn is 0")
  eq(Ai.enemyTurns(normal), 1, "Normal: Polished's count, 1 on the first turn")
  hard:volatile(hard.enemy).turnsTaken = 2
  eq(Ai.enemyTurns(hard), 2, "Hard: the engine's count after")
end

-- A layer's score through the board, with a Random that always answers
-- `byte`.
local function layer(b, id, moveId, byte)
  Ai.state.battle = b
  local view = { random = function(n) return byte % n end,
    context = { moves = { { id = moveId } }, moveDef = function(m) return DEFS[m] end } }
  local cart = Ai.board(view)
  local score = Ai.LAYERS[id](cart, cart.byId[moveId], 20)
  Ai.state.battle = nil
  return score
end

-- AI_Setup: a stat-up on the first turn.  Polished's code: 50% encouraged
-- (-2); on the ROM it never runs.
do
  eq(layer(battle(), "SETUP", "SWORDS_DANCE", 0), 18, "Hard, first turn: Swords Dance encouraged whatever the byte")
  eq(layer(battle(), "SETUP", "SWORDS_DANCE", 255), 18, "  (byte 255 too)")
  eq(layer(battle({ difficulty = "normal" }), "SETUP", "SWORDS_DANCE", 255), 22,
    "Normal: the turn count is 1, so a stat-up is 'later': discouraged over 12%")
  eq(layer(battle({ difficulty = "normal" }), "SETUP", "SWORDS_DANCE", 10), 20, "Normal: under 12% left alone")
  -- (ai-wild PR 2: on Hard a stat-up reads the damage, not the turn.)
  local later = battle()
  later:volatile(later.enemy).turnsTaken = 1
  eq(layer(later, "SETUP", "SWORDS_DANCE", 10), 18, "Hard, later and safe: encouraged too (ai-wild PR 2)")
  DEFS.LEER = { id = "LEER", power = 0, type = "NORMAL", effect = "EFFECT_DEFENSE_DOWN", category = "STATUS", effectId = 58 }
  eq(layer(battle(), "SETUP", "LEER", 0), 18, "Hard, a stat-down on the player's first turn: encouraged")
  local leerLater = battle()
  leerLater:volatile(leerLater.player).turnsTaken = 1
  eq(layer(leerLater, "SETUP", "LEER", 10), 22, "Hard, a stat-down later: always discouraged (phase 18's rule)")
end

-- The engine's move records carry the effect's name, not its number: the
-- cache's numbers stand in (Ai.EFFECT_IDS, filled by Ai.apply).
do
  DEFS.BULK_UP = { id = "BULK_UP", power = 0, type = "FIGHTING", effect = "EFFECT_BULK_UP", category = "STATUS" }
  eq(layer(battle(), "SETUP", "BULK_UP", 0), 20, "no effect number: AI_Setup cannot see it")
  Ai.EFFECT_IDS.EFFECT_BULK_UP = 50
  eq(layer(battle(), "SETUP", "BULK_UP", 0), 18, "with the cache's number: a stat-up")
  Ai.EFFECT_IDS.EFFECT_BULK_UP = nil
end

-- AI_Status with the engine's lower-case category: a status move the
-- player cannot get is dismissed.
do
  DEFS.WILL_O_WISP = { id = "WILL_O_WISP", power = 0, type = "FIRE", effect = "EFFECT_BURN", category = "status" }
  local fire = battle({ player = mon({ types = { "FIRE" } }) })
  eq(layer(fire, "STATUS", "WILL_O_WISP", 0), 30, "Will-O-Wisp into a Fire type: dismissed (category 'status')")
end

-- AI_Cautious: residual moves after the first turn, 90% discouraged; the
-- first turn skips it on Hard.
do
  DEFS.LEECH_SEED = { id = "LEECH_SEED", power = 0, type = "GRASS", effect = "EFFECT_LEECH_SEED", category = "STATUS" }
  eq(layer(battle(), "CAUTIOUS", "LEECH_SEED", 255), 20, "Hard, first turn: Cautious skips")
  local later = battle()
  later:volatile(later.enemy).turnsTaken = 1
  eq(layer(later, "CAUTIOUS", "LEECH_SEED", 255), 21, "Hard, later: discouraged whatever the byte")
  eq(layer(battle({ difficulty = "normal" }), "CAUTIOUS", "LEECH_SEED", 255), 20, "Normal: the 10% byte leaves it")
end

-- ------------------------------------------------------------ the items
local function itemBattle(o)
  local e = mon({ hp = o.hp, level = 30 })
  local b = battle({ enemy = e, enemyParty = { e, mon({ level = 20 }) }, difficulty = o.difficulty,
    trainer = { class = 4, attributes = { 0, 0, 25, 0, 0, o.byte, 0 }, items = o.items } })
  b.usedItem = nil
  function b:enemyUseItem(id) self.usedItem = id return true end
  function b:changeStage() end
  return b
end
do
  local ctx = Ai.CONTEXT_USE
  -- Between a quarter and half HP: Polished drinks one time in five.
  local hits = 0
  for _ = 1, 10 do
    local b = itemBattle({ hp = 40, byte = ctx, items = { "SUPER_POTION" } })
    Ai.switchOrItem(b, function() return 200 end)
    if b.usedItem == "SUPER_POTION" then hits = hits + 1 end
  end
  eq(hits, 10, "Hard: a leader at 40% drinks its potion every time")
  local b = itemBattle({ hp = 40, byte = ctx, items = { "SUPER_POTION" }, difficulty = "normal" })
  Ai.switchOrItem(b, function() return 200 end)
  eq(b.usedItem, nil, "Normal: over the 20% byte, no potion")
  local above = itemBattle({ hp = 60, byte = ctx, items = { "SUPER_POTION" } })
  Ai.switchOrItem(above, function() return 0 end)
  eq(above.usedItem, nil, "Hard: never above half (the threshold stands)")
  -- An X item on the first turn: Polished's branch, dead on the ROM.
  local x = itemBattle({ hp = 100, byte = ctx, items = { "X_ATTACK" } })
  Ai.switchOrItem(x, function() return 0 end)
  eq(x.usedItem, "X_ATTACK", "Hard: an X item on the first turn (context use)")
  local xn = itemBattle({ hp = 100, byte = ctx, items = { "X_ATTACK" }, difficulty = "normal" })
  Ai.switchOrItem(xn, function() return 0 end)
  eq(xn.usedItem, nil, "Normal: never (the turn count is already 1)")
  local x2 = itemBattle({ hp = 100, byte = ctx, items = { "X_ATTACK" } })
  x2:volatile(x2.enemy).turnsTaken = 1
  Ai.switchOrItem(x2, function() return 0 end)
  eq(x2.usedItem, nil, "Hard: not after the first turn")
end

-- ------------------------------------------------------------ the bag
do
  local b = battle({ trainer = { class = 4, items = { "SUPER_POTION" } } })
  check(AiSharp.fillBag(b), "Hard: Falkner's bag filled")
  eq(#b.trainer.items, 2, "two Super Potions")
  eq(b.trainer.items[2], "SUPER_POTION", "the second is the first's")
  local two = battle({ trainer = { class = 4, items = { "HYPER_POTION", "FULL_HEAL" } } })
  check(not AiSharp.fillBag(two), "two items: kept")
  local none = battle({ trainer = { class = 4, items = {} } })
  check(not AiSharp.fillBag(none) and #none.trainer.items == 0, "no item: nothing added")
  local normal = battle({ difficulty = "normal", trainer = { class = 4, items = { "SUPER_POTION" } } })
  check(not AiSharp.fillBag(normal) and #normal.trainer.items == 1, "Normal: the ROM's bag")
  local youngster = battle({ trainer = { class = 33, items = { "POTION" } } })
  check(not AiSharp.fillBag(youngster) and #youngster.trainer.items == 1, "not a boss: the ROM's bag")
  local rival0 = battle({ trainer = { class = 27, items = { "POTION" } } })
  check(not AiSharp.fillBag(rival0), "Rival0 is not a boss")
end

-- ------------------------------------------------- the lethal layer (PR 2)
local Damage = require("src.battle.gen2.Damage")
local typeMultiplier = Damage.typeMultiplier
local ROWS = { ["NORMAL/GHOST"] = 0, ["FIRE/GHOST"] = 10, ["GHOST/GHOST"] = 20, ["FIGHTING/NORMAL"] = 20 }
Damage.typeMultiplier = function(moveType, types)
  local x = 10
  for _, t in ipairs(types or {}) do
    local r = ROWS[moveType .. "/" .. t]
    if r then x = math.floor(x * r / 10) end
  end
  return x
end
DEFS.STRONG = { id = "STRONG", power = 100, type = "NORMAL", effect = "EFFECT_NORMAL_HIT", category = "PHYSICAL", accuracy = 100 }
DEFS.WILD_SWING = { id = "WILD_SWING", power = 100, type = "NORMAL", effect = "EFFECT_NORMAL_HIT", category = "PHYSICAL", accuracy = 70 }
DEFS.QUICK = { id = "QUICK", power = 40, type = "NORMAL", effect = "EFFECT_PRIORITY_HIT", category = "PHYSICAL", accuracy = 100, priority = 1 }
DEFS.EMBER = { id = "EMBER", power = 40, type = "FIRE", effect = "EFFECT_NORMAL_HIT", category = "SPECIAL", accuracy = 100 }
DEFS.LICK = { id = "LICK", power = 30, type = "GHOST", effect = "EFFECT_NORMAL_HIT", category = "PHYSICAL", accuracy = 100 }
DEFS.KARATE = { id = "KARATE", power = 100, type = "FIGHTING", effect = "EFFECT_NORMAL_HIT", category = "PHYSICAL", accuracy = 100 }

-- Every move's LETHAL score through the board (damage: power / 2 at the
-- maximum roll, so 85% of that at the minimum).
local function lethal(b, moveIds)
  Ai.state.battle = b
  local list = {}
  for _, id in ipairs(moveIds) do list[#list + 1] = { id = id } end
  local view = { random = function() return 0 end,
    context = { moves = list, moveDef = function(m) return DEFS[m] end } }
  local cart = Ai.board(view)
  local out = {}
  for _, id in ipairs(moveIds) do out[id] = AiSharp.lethalScore(Ai, cart, cart.byId[id], 20) end
  Ai.state.battle = nil
  return out
end
do
  -- STRONG: 50 max, 42 min; TACKLE: 20 max, 17 min.
  local s = lethal(battle({ player = mon({ hp = 30 }) }), { "TACKLE", "STRONG" })
  eq(s.STRONG, 15, "a knock-out at the minimum roll: -5 (the only one, so the best)")
  eq(s.TACKLE, 20, "a move that does not knock out: untouched")
  s = lethal(battle({ player = mon({ hp = 45 }) }), { "STRONG" })
  eq(s.STRONG, 20, "50 at the maximum but 42 at the minimum: not counted on")
  s = lethal(battle({ player = mon({ hp = 30 }) }), { "WILD_SWING", "STRONG" })
  check(s.STRONG == 15 and s.WILD_SWING == 17, "two knock-outs: the most accurate first")
  s = lethal(battle({ player = mon({ hp = 15 }) }), { "STRONG", "QUICK" })
  check(s.QUICK == 15 and s.STRONG == 17, "a priority knock-out over the rest")
  s = lethal(battle({ player = mon({ hp = 30, types = { "GHOST" } }) }), { "STRONG" })
  eq(s.STRONG, 20, "an immune target: no knock-out")
  s = lethal(battle({ difficulty = "normal", player = mon({ hp = 30 }) }), { "STRONG" })
  eq(s.STRONG, 20, "Normal: the layer does nothing")
  -- A faster player who has shown a move that knocks the enemy out.
  local threat = battle({ player = mon({ hp = 15, speed = 90 }), enemy = mon({ hp = 40, speed = 30 }) })
  threat:volatile(threat.player).usedMoves = { "STRONG" }
  s = lethal(threat, { "STRONG", "QUICK" })
  eq(s.QUICK, 13, "outsped and threatened: the priority knock-out first of all (-7)")
  local unseen = battle({ player = mon({ hp = 15, speed = 90 }), enemy = mon({ hp = 40, speed = 30 }) })
  s = lethal(unseen, { "STRONG", "QUICK" })
  eq(s.QUICK, 15, "nothing shown: no threat read (the AI does not cheat)")
end

-- ----------------------------------------- FINISH (battle AI audit PR 4)
local function finish(b, moveIds)
  Ai.state.battle = b
  local list = {}
  for _, id in ipairs(moveIds) do list[#list + 1] = { id = id } end
  local view = { random = function() return 0 end,
    context = { moves = list, moveDef = function(m) return DEFS[m] end } }
  local cart = Ai.board(view)
  local out = {}
  for _, id in ipairs(moveIds) do out[id] = AiSharp.finishScore(Ai, cart, cart.byId[id], 20) end
  Ai.state.battle = nil
  return out
end
do
  local s = finish(battle({ difficulty = "normal", player = mon({ hp = 30 }) }), { "TACKLE", "STRONG" })
  eq(s.STRONG, 18, "Normal: a sure knock-out -2")
  eq(s.TACKLE, 20, "the rest untouched")
  s = finish(battle({ difficulty = "normal", player = mon({ hp = 30 }) }), { "WILD_SWING", "STRONG" })
  check(s.STRONG == 18 and s.WILD_SWING == 20, "Normal: of two knock-outs, the most accurate")
  s = finish(battle({ difficulty = "normal", player = mon({ hp = 45 }) }), { "STRONG" })
  eq(s.STRONG, 20, "Normal: not a knock-out at the minimum roll")
  s = finish(battle({ player = mon({ hp = 30 }) }), { "STRONG" })
  eq(s.STRONG, 20, "Hard: LETHAL's, not FINISH's")
  s = finish(battle({ difficulty = "normal", wild = true, player = mon({ hp = 30 }) }), { "STRONG" })
  eq(s.STRONG, 20, "a wild battle: left alone")
end

-- ------------------------------------------------------ switching (PR 2)
local function switchBattle(o)
  local b = battle(o)
  b.trainer.attributes = { 0, 0, 25, 0, 0, Ai.SWITCH_SOMETIMES, 0 }
  return b
end
do
  -- The enemy's Normal attacks cannot touch a Ghost; the bench's Ember can.
  local normal = mon({ moves = { { id = "TACKLE" }, { id = "STRONG" } } })
  local fire = mon({ moves = { { id = "EMBER" } }, types = { "FIRE" } })
  local ghost = mon({ types = { "GHOST" } })
  local b = switchBattle({ enemy = normal, player = ghost, enemyParty = { normal, fire } })
  local w, i = Ai.wantsSwitch(b)
  check(w == 0x30 and i == 2,
    ("no attack touches the Ghost: switch to the Ember (%s, %s)"):format(tostring(w), tostring(i)))
  eq(Ai.maybeSwitch(b, function() return 0 end), nil, "Polished's $30 row: no switch on a low byte...")
  eq(Ai.switchOrItem(b, function() return 0 end) and true, true, "...but on Hard the seam switches")
  local nb = switchBattle({ enemy = normal, player = ghost, enemyParty = { normal, fire }, difficulty = "normal" })
  local orig = { AiSharp.state.polishedWantsSwitch(nb) }
  local again = { Ai.wantsSwitch(nb) }
  check(orig[1] == again[1] and orig[2] == again[2], "Normal: the wrap answers Polished's weight and pick")
  local raw = { AiSharp.state.polishedWantsSwitch(b) }
  check(raw[1] ~= 0x30, "(Polished alone does not see the reason: weight " .. tostring(raw[1]) .. ")")
  -- A shown move that knocks a bench Pokemon out keeps it on the bench.
  local frail = mon({ moves = { { id = "EMBER" } }, types = { "FIRE" }, hp = 10 })
  local sturdy = mon({ moves = { { id = "EMBER" } }, types = { "FIRE" }, hp = 100 })
  local kb = switchBattle({ enemy = normal, player = ghost, enemyParty = { normal, frail, sturdy } })
  kb:volatile(ghost).usedMoves = { "LICK" }
  local _, pick = Ai.wantsSwitch(kb)
  eq(pick, 3, "the bench Pokemon a shown Lick knocks out stays out of it")
  -- Playtest (2026-12-02): nor one a shown move takes half its HP from;
  -- with no other, the one out stays (a Gengar sent its teammates into
  -- Night Slash one after the other).
  local probe = mon({ moves = { { id = "EMBER" } }, types = { "FIRE" }, hp = 1000, maxHp = 1000 })
  local hb0 = switchBattle({ enemy = normal, player = ghost, enemyParty = { normal, probe } })
  hb0:volatile(ghost).usedMoves = { "LICK" }
  local lick = AiSharp.threat(Ai, hb0, probe)
  check(lick > 0, "(the shown Lick hurts the Fire bench: " .. tostring(lick) .. ")")
  local halved = mon({ moves = { { id = "EMBER" } }, types = { "FIRE" }, hp = lick + 1, maxHp = 100 })
  local hb = switchBattle({ enemy = normal, player = ghost, enemyParty = { normal, halved } })
  hb:volatile(ghost).usedMoves = { "LICK" }
  local hw = Ai.wantsSwitch(hb)
  check(hw ~= 0x30, "no attack touches, but the only bench loses half its HP to Lick: it stays")
  -- Threatened: a faster player's shown Karate knocks the Normal enemy out.
  local target = mon({ hp = 40, speed = 30, moves = { { id = "TACKLE" } } })
  local bench = mon({ hp = 120, types = { "GHOST" }, moves = { { id = "LICK" } } })
  local fast = mon({ hp = 100, speed = 90 })
  local tb = switchBattle({ enemy = target, player = fast, enemyParty = { target, bench } })
  tb:volatile(fast).usedMoves = { "KARATE" }
  local tw, ti = Ai.wantsSwitch(tb)
  check(tw == 0x30 and ti == 2,
    ("threatened and slower: out, to the Ghost (%s, %s)"):format(tostring(tw), tostring(ti)))
  local quick = mon({ hp = 40, speed = 30, moves = { { id = "QUICK" } } })
  local qb = switchBattle({ enemy = quick, player = mon({ hp = 15, speed = 90 }), enemyParty = { quick, bench } })
  qb:volatile(qb.player).usedMoves = { "KARATE" }
  local qw = Ai.wantsSwitch(qb)
  check(qw ~= 0x30, "threatened but with a priority knock-out: it stays and strikes")
  local fasterEnemy = mon({ hp = 40, speed = 120, moves = { { id = "TACKLE" } } })
  local fb = switchBattle({ enemy = fasterEnemy, player = mon({ hp = 100, speed = 50 }), enemyParty = { fasterEnemy, bench } })
  fb:volatile(fb.player).usedMoves = { "KARATE" }
  check(Ai.wantsSwitch(fb) ~= 0x30, "threatened but faster: no switch for that")
  -- Battle AI audit PR 3: at a third of its HP or less it stays.
  local low = mon({ hp = 30, speed = 30, moves = { { id = "TACKLE" } } })
  local lb = switchBattle({ enemy = low, player = fast, enemyParty = { low, bench } })
  lb:volatile(fast).usedMoves = { "KARATE" }
  check(Ai.wantsSwitch(lb) ~= 0x30, "threatened at a third of its HP: it stays")
  -- A knock-out of its own that goes first: no switch, even for Polished's
  -- reasons; "no attack touches" still switches.
  local finisher = mon({ hp = 100, speed = 120, moves = { { id = "STRONG" } } })
  local weak = mon({ hp = 20, speed = 50 })
  local kf = switchBattle({ enemy = finisher, player = weak, enemyParty = { finisher, bench } })
  check(AiSharp.koFirst(Ai, kf), "a faster knock-out is seen")
  local w0, i0 = Ai.wantsSwitch(kf)
  check(w0 == 0 and i0 == nil, "a faster knock-out: it stays")
  local slowFinisher = mon({ hp = 100, speed = 10, moves = { { id = "STRONG" } } })
  local kf2 = switchBattle({ enemy = slowFinisher, player = weak, enemyParty = { slowFinisher, bench } })
  check(not AiSharp.koFirst(Ai, kf2), "a slower knock-out does not go first")
  -- Playtest: the only bench Pokemon takes the shown move as hard (a
  -- Bellsprout for a Bellsprout against Ember): it stays and fights.
  local same = mon({ hp = 60, speed = 30, moves = { { id = "TACKLE" } } })
  local sb = switchBattle({ enemy = target, player = fast, enemyParty = { target, same } })
  sb:volatile(fast).usedMoves = { "KARATE" }
  check(Ai.wantsSwitch(sb) ~= 0x30, "threatened, but the bench loses half its HP too: no switch")
  check(not AiSharp.worthSwitch({ resist = 10, score = 10 }, { resist = 10, score = 10 }),
    "a bench Pokemon no better than the one out: no switch")
  check(AiSharp.worthSwitch({ resist = 5, score = 10 }, { resist = 20, score = 10 }),
    "one that resists the last move: worth it")
end

-- ------------------------------------------- reading the damage (ai-wild PR 2)
do
  -- The assumed STAB's power by badges.
  local P = AiSharp.assumedPower
  check(P(0) == 40 and P(1) == 40 and P(2) == 60 and P(4) == 60 and P(5) == 80 and P(7) == 80
    and P(8) == 90 and P(16) == 90, "the assumed power: 40, 60, 80, 90 by badges")
  local function badges(n)
    local t = {}
    for i = 1, n do t["B" .. i] = true end
    return t
  end
  -- Its types and category.
  local b = battle({ player = mon({ types = { "FIRE", "GHOST" } }) })
  b.save.player = { badges = badges(3) }
  local list = AiSharp.assumedMoves(Ai, b)
  check(#list == 2 and list[1].def.type == "FIRE" and list[2].def.type == "GHOST", "one assumed move per type")
  check(list[1].def.power == 60 and list[1].def.category == "PHYSICAL" and list[1].def.accuracy == 100
    and (list[1].def.priority or 0) == 0, "power by badges, physical by the higher stat, sure, no priority")
  b.player.stats.specialAttack = 80
  eq(AiSharp.assumedMoves(Ai, b)[1].def.category, "SPECIAL", "the higher Sp. Atk: special")
  b:volatile(b.player).usedMoves = { "EMBER" }
  list = AiSharp.assumedMoves(Ai, b)
  check(#list == 1 and list[1].def.type == "GHOST", "a shown Fire attack: only the Ghost one is assumed")
  b:volatile(b.player).usedMoves = { "EMBER", "TACKLE", "GROWL", "SWORDS_DANCE" }
  eq(#AiSharp.assumedMoves(Ai, b), 0, "four moves shown: nothing assumed")

  -- Stat moves by the damage: Swords Dance against the player's Normal
  -- type (assumed at 40: 20 at the maximum).
  local function sd(o, moves)
    local sb = battle(o)
    Ai.state.battle = sb
    local ids = moves or { "SWORDS_DANCE" }
    local ml = {}
    for _, id in ipairs(ids) do ml[#ml + 1] = { id = id } end
    local view = { random = function() return 0 end,
      context = { moves = ml, moveDef = function(m) return DEFS[m] end } }
    local cart = Ai.board(view)
    local score = Ai.LAYERS.SETUP(cart, cart.byId.SWORDS_DANCE, 20)
    Ai.state.battle = nil
    return score, sb
  end
  eq((sd({})), 18, "safe: encouraged")
  eq((sd({ enemy = mon({ hp = 40 }) })), 22, "the assumed Normal STAB takes half its HP: discouraged")
  eq((sd({ enemy = mon({ hp = 50 }) })), 18, "it takes under half: encouraged")
  local shown = battle({ enemy = mon({ hp = 100 }) })
  local s1 = (function()
    shown:volatile(shown.player).usedMoves = { "STRONG" }
    Ai.state.battle = shown
    local view = { random = function() return 0 end,
      context = { moves = { { id = "SWORDS_DANCE" } }, moveDef = function(m) return DEFS[m] end } }
    local cart = Ai.board(view)
    local score = Ai.LAYERS.SETUP(cart, cart.byId.SWORDS_DANCE, 20)
    Ai.state.battle = nil
    return score
  end)()
  eq(s1, 22, "a shown move that takes half (Strong, 50): discouraged")
  eq((sd({ player = mon({ hp = 15 }) }, { "SWORDS_DANCE", "STRONG" })), 22, "a move that knocks out now: discouraged")
  local staged = battle()
  staged.stages.enemy.attack = 2
  Ai.state.battle = staged
  local view = { random = function() return 0 end,
    context = { moves = { { id = "SWORDS_DANCE" } }, moveDef = function(m) return DEFS[m] end } }
  local cart = Ai.board(view)
  eq(Ai.LAYERS.SETUP(cart, cart.byId.SWORDS_DANCE, 20), 22, "Attack already at +2: discouraged")
  staged.stages.enemy.attack = 1
  cart = Ai.board({ random = view.random, context = view.context })
  eq(Ai.LAYERS.SETUP(cart, cart.byId.SWORDS_DANCE, 20), 18, "at +1: encouraged")
  Ai.state.battle = nil
  eq((sd({ difficulty = "normal", enemy = mon({ hp = 40 }) })), 20,
    "Normal: Polished's roll, not the damage (byte 0: left alone)")

  -- The switch reads shown moves only: a Fighting type that would knock
  -- out with its assumed STAB does not make the enemy leave.
  local target = mon({ hp = 40, speed = 30, moves = { { id = "TACKLE" } } })
  local bench = mon({ hp = 120, types = { "GHOST" }, moves = { { id = "LICK" } } })
  local fighter = mon({ hp = 100, speed = 90, types = { "FIGHTING" } })
  local ab = switchBattle({ enemy = target, player = fighter, enemyParty = { target, bench } })
  ab.save.player = { badges = badges(8) }
  local _, assumedKo = AiSharp.threat(Ai, ab, target, true)
  check(assumedKo ~= nil, "the assumed Fighting STAB knocks the Normal enemy out (90 power, 2x)")
  check(Ai.wantsSwitch(ab) ~= 0x30, "the switch does not leave on an assumption")
  -- ...but the priority knock-out reads it.
  local qa = battle({ player = mon({ hp = 15, speed = 90, types = { "FIGHTING" } }), enemy = mon({ hp = 40, speed = 30 }) })
  qa.save.player = { badges = badges(8) }
  local sc = lethal(qa, { "STRONG", "QUICK" })
  eq(sc.QUICK, 13, "an assumed knock-out from a faster player: the priority knock-out first (-7)")
end

-- ------------------------------------------- the punish layer (set-up)
DEFS.HAZE = { id = "HAZE", power = 0, type = "ICE", effect = "EFFECT_HAZE", category = "STATUS" }
DEFS.ROAR = { id = "ROAR", power = 0, type = "NORMAL", effect = "EFFECT_ROAR", category = "STATUS" }
DEFS.ENCORE = { id = "ENCORE", power = 0, type = "NORMAL", effect = "EFFECT_ENCORE", category = "STATUS" }
DEFS.PERISH_SONG = { id = "PERISH_SONG", power = 0, type = "NORMAL", effect = "EFFECT_PERISH_SONG", category = "STATUS" }
DEFS.CHARM = { id = "CHARM", power = 0, type = "FAIRY", effect = "EFFECT_ATTACK_DOWN_2", category = "STATUS", effectId = 58 }
DEFS.SCARY_FACE = { id = "SCARY_FACE", power = 0, type = "NORMAL", effect = "EFFECT_SPEED_DOWN_2", category = "STATUS",
  effectId = 59 }
DEFS.THUNDER_WAVE = { id = "THUNDER_WAVE", power = 0, type = "ELECTRIC", effect = "EFFECT_PARALYZE", category = "STATUS" }

local function punish(b, moveIds)
  Ai.state.battle = b
  local list = {}
  for _, id in ipairs(moveIds) do list[#list + 1] = { id = id } end
  local view = { random = function() return 0 end,
    context = { moves = list, moveDef = function(m) return DEFS[m] end } }
  local cart = Ai.board(view)
  local out = {}
  for _, id in ipairs(moveIds) do out[id] = AiSharp.punishDelta(Ai, cart, cart.byId[id]) end
  out.cart = cart
  Ai.state.battle = nil
  return out
end
local ALL = { "HAZE", "ROAR", "ENCORE", "PERISH_SONG", "CHARM", "SCARY_FACE", "THUNDER_WAVE", "TACKLE" }
local function boosted(o, stages)
  local b = battle(o)
  b.party = { b.player, mon({}) }
  b.enemyParty = { b.enemy, mon({}) }
  for k, v in pairs(stages) do b.stages.player[k] = v end
  return b
end
do
  local s = punish(boosted({}, { attack = 1 }), ALL)
  for _, id in ipairs(ALL) do eq(s[id], 0, "+1: nothing for " .. id) end
  local b = boosted({}, { attack = 2 })
  b:volatile(b.player).lastMove = "SWORDS_DANCE"
  s = punish(b, ALL)
  eq(s.HAZE, -4, "+2 Attack: Haze encouraged")
  eq(s.ROAR, -4, "+2: Roar with a player bench")
  eq(s.ENCORE, -7, "+2 after Swords Dance: Encore, AI_Smart's +3 undone")
  eq(s.PERISH_SONG, -2, "+2: Perish Song with an enemy bench")
  eq(s.CHARM, -3, "+2 Attack: Charm")
  eq(s.SCARY_FACE, 0, "Speed not raised: Scary Face left")
  eq(s.THUNDER_WAVE, 0, "Thunder Wave is no answer")
  eq(s.TACKLE, 0, "attacks are LETHAL's")
  b = boosted({}, { attack = 6 })
  s = punish(b, ALL)
  eq(s.HAZE, -5, "+6: one stronger")
  eq(s.ENCORE, 0, "last move not a set-up: no Encore")
  b = boosted({}, { speed = 2 })
  eq(punish(b, ALL).SCARY_FACE, -3, "+2 Speed: Scary Face")
  b = boosted({}, { attack = 2 })
  b.party = { b.player }
  eq(punish(b, ALL).ROAR, 0, "the player's last Pokemon: no Roar")
  b = boosted({}, { attack = 2 })
  b.stages.enemy.defense = 3
  eq(punish(b, ALL).HAZE, 0, "the enemy's boosts are bigger: no Haze")
  eq(punish(boosted({ difficulty = "normal" }, { attack = 6 }), ALL).HAZE, 0, "Normal: Polished's AI")
  -- AI_Setup's stat-down penalty skipped on a raised stat.
  b = boosted({}, { attack = 2 })
  b:volatile(b.player).turnsTaken = 3
  eq(layer(b, "SETUP", "CHARM", 255), 20, "Hard: Charm on raised Attack is no penalty")
  b = boosted({}, { speed = 2 })
  b:volatile(b.player).turnsTaken = 3
  eq(layer(b, "SETUP", "CHARM", 255), 22, "Hard: Charm with Attack not raised keeps the penalty")
  -- The switch: +4 Attack, nothing to answer, a bench Pokemon with Haze.
  local plain = mon({ moves = { { id = "TACKLE" } } })
  local hazer = mon({ moves = { { id = "HAZE" }, { id = "TACKLE" } } })
  local other = mon({ moves = { { id = "TACKLE" } } })
  local sb = switchBattle({ enemy = plain, enemyParty = { plain, other, hazer } })
  sb.stages.player.attack = 4
  local w, i = Ai.wantsSwitch(sb)
  check(w == 0x30 and i == 3, ("+4 with no answer: the Haze user comes in (%s, %s)"):format(tostring(w), tostring(i)))
  local sb2 = switchBattle({ enemy = hazer, enemyParty = { hazer, plain } })
  sb2.stages.player.attack = 4
  check(Ai.wantsSwitch(sb2) ~= 0x30, "the one on the field has an answer: it stays")
  local sb3 = switchBattle({ enemy = plain, enemyParty = { plain, other } })
  sb3.stages.player.attack = 4
  check(Ai.wantsSwitch(sb3) ~= 0x30, "no answer on the bench: it stays")
end

-- ------------------------------------------- the race (set-up, +1)
-- gpicart's playtest, 2026-12-03: a Sunflora's resisted Flamethrower into a
-- Dragon Dancing Dragonite, Politoed on the bench.
DEFS.DRAGON_DANCE = { id = "DRAGON_DANCE", power = 0, type = "DRAGON", effect = "EFFECT_DRAGON_DANCE",
  category = "STATUS" }
DEFS.LEECH_SEED = { id = "LEECH_SEED", power = 0, type = "GRASS", effect = "EFFECT_LEECH_SEED", category = "STATUS" }
DEFS.TOXIC = { id = "TOXIC", power = 0, type = "POISON", effect = "EFFECT_TOXIC", category = "STATUS" }
DEFS.WILL_O_WISP = { id = "WILL_O_WISP", power = 0, type = "FIRE", effect = "EFFECT_BURN", category = "STATUS" }
do
  local RACE = { "HAZE", "ROAR", "ENCORE", "LEECH_SEED", "TOXIC", "WILL_O_WISP", "THUNDER_WAVE", "TACKLE" }
  local function danced(enemyMoves, o)
    local b = boosted(o or {}, { attack = 1, speed = 1 })
    b.enemy.moves = enemyMoves
    b:volatile(b.player).lastMove = "DRAGON_DANCE"
    return b
  end
  -- A weak attack (a fifth of the HP): the race is lost from the first dance.
  local b = danced({ { id = "TACKLE" } })
  check(AiSharp.losingRace(Ai, b), "Tackle for a fifth against a dance: losing the race")
  local s = punish(b, RACE)
  eq(s.ENCORE, -7, "+1 after the dance: Encore")
  eq(s.HAZE, -4, "+1, the race lost: Haze")
  eq(s.ROAR, -4, "+1, the race lost: Roar")
  eq(s.LEECH_SEED, -4, "the race lost: Leech Seed")
  eq(s.TOXIC, -4, "the race lost: Toxic")
  eq(s.WILL_O_WISP, -4, "raised Attack: Will-O-Wisp")
  eq(s.THUNDER_WAVE, -4, "raised Speed: Thunder Wave")
  eq(s.TACKLE, 0, "attacks are LETHAL's")
  -- A two-hit knock-out wins the race: nothing at +1.
  b = danced({ { id = "STRONG" } })
  check(not AiSharp.losingRace(Ai, b), "a two-hit knock-out wins the race")
  s = punish(b, RACE)
  eq(s.HAZE, 0, "winning the race at +1: no Haze")
  eq(s.TOXIC, 0, "winning the race: no Toxic")
  eq(s.ENCORE, -7, "Encore after the dance at +1 regardless")
  -- +1 not from a set-up move (a Flame Charge, Speed Boost): left alone.
  b = danced({ { id = "TACKLE" } })
  b:volatile(b.player).lastMove = "TACKLE"
  check(not AiSharp.losingRace(Ai, b), "+1 after an attack: no race")
  eq(punish(b, RACE).TOXIC, 0, "+1 after an attack: no Toxic")
  -- A status already on, or the seed: those are left.
  b = danced({ { id = "TACKLE" } })
  b.player.status = "paralyze"
  s = punish(b, RACE)
  eq(s.TOXIC, 0, "already paralysed: no Toxic")
  eq(s.LEECH_SEED, -4, "paralysed but not seeded: Leech Seed")
  b = danced({ { id = "TACKLE" } })
  b:volatile(b.player).leechSeed = true
  eq(punish(b, RACE).LEECH_SEED, 0, "already seeded: no Leech Seed")
  -- Only Attack raised: Thunder Wave is no answer, Will-O-Wisp is.
  b = boosted({}, { attack = 2 })
  b.enemy.moves = { { id = "TACKLE" } }
  s = punish(b, RACE)
  eq(s.THUNDER_WAVE, 0, "+2 Attack only: no Thunder Wave")
  eq(s.WILL_O_WISP, -4, "+2 Attack: Will-O-Wisp")
  eq(punish(danced({ { id = "TACKLE" } }, { difficulty = "normal" }), RACE).TOXIC, 0, "Normal: Polished's AI")

  -- The switch: the one on the field loses the race, a bench Pokemon wins it.
  local weak = mon({ moves = { { id = "TACKLE" } } })
  local weak2 = mon({ moves = { { id = "TACKLE" } } })
  local strong = mon({ moves = { { id = "STRONG" } } })
  local function raceSwitch(enemy, party, o)
    local sb = switchBattle(o)
    sb.enemy, sb.enemyParty = enemy, party
    sb.party = { sb.player, mon({}) }
    sb.stages.player.attack, sb.stages.player.speed = 1, 1
    sb:volatile(sb.player).lastMove = "DRAGON_DANCE"
    sb:volatile(enemy).ability = false
    return sb
  end
  local sb = raceSwitch(weak, { weak, weak2, strong })
  local w, i = Ai.wantsSwitch(sb)
  check(w == 0x30 and i == 3, ("+1 after the dance, the race lost: the hard hitter comes in (%s, %s)")
    :format(tostring(w), tostring(i)))
  check(Ai.wantsSwitch(raceSwitch(weak, { weak, weak2 })) ~= 0x30, "no one on the bench wins it: it stays")
  check(Ai.wantsSwitch(raceSwitch(strong, { strong, weak })) ~= 0x30, "the one on the field wins the race: it stays")
  local hazer = mon({ moves = { { id = "HAZE" } } })
  w, i = Ai.wantsSwitch(raceSwitch(weak, { weak, hazer }))
  check(w == 0x30 and i == 2, "a bench Pokemon with Haze comes in too")
  -- Two of the assumed hits knock it out: only a faster one acts in time.
  local slowGlass = mon({ moves = { { id = "STRONG" } }, maxHp = 30, speed = 40 })
  local fastGlass = mon({ moves = { { id = "STRONG" } }, maxHp = 30, speed = 60 })
  check(Ai.wantsSwitch(raceSwitch(weak, { weak, slowGlass })) ~= 0x30,
    "a slower hard hitter that falls to two hits stays")
  w, i = Ai.wantsSwitch(raceSwitch(weak, { weak, fastGlass }))
  check(w == 0x30 and i == 2, "a faster one that takes the switch-in hit comes in")
  local frail = mon({ moves = { { id = "STRONG" } }, hp = 10 })
  check(Ai.wantsSwitch(raceSwitch(weak, { weak, frail })) ~= 0x30, "a hard hitter the assumed hit knocks out stays")
  local low = mon({ moves = { { id = "TACKLE" } }, hp = 30 })
  check(Ai.wantsSwitch(raceSwitch(low, { low, strong })) ~= 0x30, "at a third of its HP: it stays and falls")
  -- After a faint, the one that takes the race over comes in.
  local fainted = mon({ moves = { { id = "TACKLE" } }, hp = 0 })
  local rb = raceSwitch(fainted, { fainted, weak2, strong })
  rb.stages.player.attack = 2
  eq(AiSharp.replacement(Ai, rb), 3, "+2: the replacement is the hard hitter")
  -- After a faint the slower glass cannon takes no switch-in hit: it fits.
  local rb2 = raceSwitch(fainted, { fainted, weak2, slowGlass })
  rb2.stages.player.attack = 2
  check(AiSharp.raceAnswer(Ai, rb2, slowGlass, true), "free switch-in: the slower one acts in time")
  check(not AiSharp.raceAnswer(Ai, rb2, slowGlass), "a switch under fire: it does not")
  local nb = raceSwitch(weak, { weak, weak2, strong }, { difficulty = "normal" })
  local orig = { AiSharp.state.polishedWantsSwitch(nb) }
  local again = { Ai.wantsSwitch(nb) }
  check(orig[1] == again[1] and orig[2] == again[2], "Normal: Polished's switch")
end

Damage.typeMultiplier = typeMultiplier

print(("polished_cart_aisharp_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
