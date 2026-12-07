-- Alphas and legendaries with an AI (cart/runtime/battle/WildAi.lua,
-- ai-wild plan PR 3), on synthetic battles: which wild battles get an AI
-- word, the word itself, the six moves a wild AI keeps away from, and
-- Hard's sharper AI turned on for them.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Ai = require("cart.runtime.battle.Ai")
local AiSharp = require("cart.runtime.battle.AiSharp")
local WildAi = require("cart.runtime.battle.WildAi")
local EngineAi = require("src.battle.gen2.Ai")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local Options = { get = function(save, key)
  if key == "difficulty" then return type(save) == "table" and save.difficulty or "normal" end
end }
Ai.patch()
AiSharp.install(Ai, Options)
WildAi.install(Ai, Options)

local function battle(species, difficulty, o)
  o = o or {}
  local enemy = { species = species, hp = 50, maxHp = 50 }
  return { wild = not o.trainer, trainer = o.trainer, enemy = enemy,
    save = { difficulty = difficulty or "normal", player = { badges = o.badges or {} } } }
end

-- ------------------------------------------------------------ who
do
  local alpha = battle("PIDGEOT")
  eq(WildAi.kind(alpha, alpha.enemy, nil), "alpha", "the alpha on Normal: an AI")
  local alphaHard = battle("PIDGEOT", "hard")
  eq(WildAi.kind(alphaHard, alphaHard.enemy, nil), "alpha", "the alpha on Hard: an AI")
  eq(WildAi.kind(battle("LUGIA"), nil, true), nil, "a legendary on Normal: Polished's random move")
  eq(WildAi.kind(battle("LUGIA", "hard"), nil, true), "static", "a legendary on Hard: an AI")
  eq(WildAi.kind(battle("SUDOWOODO", "ultra"), nil, true), "static", "Sudowoodo on Ultra: an AI")
  eq(WildAi.kind(battle("LUGIA", "hard"), nil, nil), nil, "no loadwildmon (a roamer, a roll): none")
  eq(WildAi.kind(battle("RATTATA", "hard"), nil, true), nil, "a scripted Rattata (the grotto, the dummy): none")
  eq(WildAi.kind(battle("PIDGEY", "hard"), { species = "PIDGEY" }, nil), nil, "a grass Pidgey: none")
  local tr = battle("LUGIA", "hard", { trainer = { attributes = {} } })
  eq(WildAi.kind(tr, nil, true), nil, "a trainer battle: not this module's")
  local kept = battle("LUGIA", "hard")
  WildAi.kind(kept, nil, true)
  eq(WildAi.kind(kept, nil, nil), "static", "the mark is decided once per battle")
end

-- ------------------------------------------------------------ the word
do
  local F = EngineAi.FLAGS
  local alpha = battle("PIDGEOT")
  WildAi.kind(alpha, alpha.enemy, nil)
  local flags = WildAi.flags(Ai, alpha)
  check(flags and EngineAi.has(flags, "BASIC") and EngineAi.has(flags, "SMART")
    and EngineAi.has(flags, "STATUS") and EngineAi.has(flags, "AGGRESSIVE"), "Basic, Smart, Status, Aggressive")
  Ai.state.battle = alpha
  eq(EngineAi.flagsOf(nil), flags, "the engine's flagsOf(nil) answers the word in the alpha's battle")
  local grass = battle("PIDGEY")
  WildAi.kind(grass, nil, nil)
  Ai.state.battle = grass
  eq(EngineAi.flagsOf(nil), 0, "a grass encounter: 0, a random move")
  local badged = battle("PIDGEOT", "normal", { badges = { A = true, B = true, C = true, D = true, E = true, F = true } })
  WildAi.kind(badged, badged.enemy, nil)
  check(EngineAi.has(WildAi.flags(Ai, badged), "SETUP"), "six badges: AI_Setup, as a trainer gets")
  Ai.state.battle = nil
  local _ = F
end

-- ------------------------------------------------------------ Hard
do
  local alpha = battle("PIDGEOT", "normal")
  WildAi.kind(alpha, alpha.enemy, nil)
  check(not AiSharp.active(alpha), "the alpha on Normal: Polished's rolls")
  local hard = battle("PIDGEOT", "hard")
  WildAi.kind(hard, hard.enemy, nil)
  check(AiSharp.active(hard), "the alpha on Hard: the sharper AI (no coin flips, the lethal layer)")
  local grass = battle("PIDGEY", "hard")
  WildAi.kind(grass, nil, nil)
  check(not AiSharp.active(grass), "a grass encounter on Hard: nothing")
end

-- ------------------------------------------------------------ the six moves
do
  local DEFS = {
    EXPLOSION = { id = "EXPLOSION", power = 250, type = "NORMAL", effect = "EFFECT_EXPLOSION" },
    SELFDESTRUCT = { id = "SELFDESTRUCT", power = 200, type = "NORMAL", effect = "EFFECT_EXPLOSION" },
    ROAR = { id = "ROAR", power = 0, type = "NORMAL", effect = "EFFECT_ROAR" },
    WHIRLWIND = { id = "WHIRLWIND", power = 0, type = "NORMAL", effect = "EFFECT_ROAR" },
    TELEPORT = { id = "TELEPORT", power = 0, type = "PSYCHIC", effect = "EFFECT_TELEPORT" },
    MEMENTO = { id = "MEMENTO", power = 0, type = "DARK", effect = "EFFECT_MEMENTO" },
    TACKLE = { id = "TACKLE", power = 40, type = "NORMAL", effect = "EFFECT_NORMAL_HIT" },
  }
  local rec = WildAi.record(Ai)
  local alpha = battle("ELECTRODE")
  WildAi.kind(alpha, alpha.enemy, nil)
  function alpha:moveDef(id) return DEFS[id] end
  Ai.state.battle = alpha
  for _, id in ipairs({ "EXPLOSION", "SELFDESTRUCT", "ROAR", "WHIRLWIND", "TELEPORT", "MEMENTO" }) do
    eq(rec.score({ move = { id = id } }, DEFS[id], 20), 100, id .. " is dismissed")
  end
  eq(rec.score({ move = { id = "TACKLE" } }, DEFS.TACKLE, 20), 20, "Tackle is left alone")
  -- Through the engine's choice: the dismissed move loses to Tackle, and a
  -- Pokemon with nothing else still uses it.
  local data = { gen2AiClasses = { WILD = rec } }
  local function choose(moves)
    local list = {}
    for _, id in ipairs(moves) do list[#list + 1] = { id = id, pp = 5 } end
    return EngineAi.choose({ moves = list, moveDef = function(id) return DEFS[id] end, data = data,
      flags = EngineAi.FLAGS.RISKY, random = function() return 0 end, attacker = {}, defender = {},
      typeChart = dofile("tests/type_categories.lua") })
  end
  for _ = 1, 5 do eq(choose({ "EXPLOSION", "TACKLE" }), "TACKLE", "Explosion or Tackle: Tackle") end
  eq(choose({ "EXPLOSION" }), "EXPLOSION", "only Explosion: it still acts")
  local grass = battle("ELECTRODE")
  WildAi.kind(grass, nil, nil)
  Ai.state.battle = grass
  eq(rec.score({ move = { id = "EXPLOSION" } }, DEFS.EXPLOSION, 20), 20, "a grass Electrode: untouched")
  Ai.state.battle = nil
end

print(("polished_cart_wild_ai_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
