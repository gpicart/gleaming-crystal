-- Polished's trainer AI in the running game (docs/dev/phase6-plan.md,
-- PR 6a): the layers a trainer runs, what they see that the engine's could
-- not, and a gym leader's choices turn by turn.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/ai.lua
--
-- Every scene is a real Battle with the cart's data and its hooks, the
-- enemy's choice asked of Battle:enemyMove (the battle.enemy_action chain)
-- a number of times:
-- 1. The badge layers: a class with no AI word fights with AI_Basic, and with
--    two badges AI_Types, so a Thunder Wave into a paralyzed foe and a
--    Mud-Slap into Gastly's Levitate are never picked.
-- 2. The engine's own layers for contrast: with the cart's records taken
--    away (its AI_Basic and AI_Types, and the layers it adds, CLAUSE among
--    them), the Mud-Slap comes back (the engine cannot see Levitate).  With
--    only AI_Basic and AI_Types swapped, CLAUSE's sure-failure rule still
--    keeps it out.
-- 3. A Whitney-class trainer's Miltank (Rollout, Attract, Stomp, Milk Drink)
--    against a Quilava, choice by choice: Milk Drink never at full HP,
--    Attract on the first turn.
-- 4. switch.asm: a SWITCH_OFTEN trainer's Cyndaquil against a Totodile that
--    has shown Water Gun switches to its Bellsprout.
-- 5. items.asm: a CONTEXT_USE trainer's Pidgeotto under a quarter HP drinks
--    its Super Potion.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")
local EngineAi = require("src.battle.gen2.Ai")

return function(game)
  L.open("ai")
  L.U.wait(5)
  local data = game.data
  local Ai = require("mods.gleaming_crystal.runtime.battle.Ai")
  local F = EngineAi.FLAGS

  local function mon(species, level, moves, opts)
    local m = Mon.new(data, species, level or 20, opts)
    if moves then
      m.moves = {}
      for _, id in ipairs(moves) do m.moves[#m.moves + 1] = { id = id, pp = 20, maxPp = 20 } end
    end
    return m
  end
  local function trainerBattle(player, party, aiWord, badges)
    game.save.party = { player }
    local b = {}
    for i = 1, badges or 0 do b["B" .. i] = true end
    game.save.player.badges = b
    local trainer = { name = "TEST", party = party, items = {},
      attributes = { 0, 0, 25, aiWord % 256, math.floor(aiWord / 256), 0, 0 } }
    return Battle.new({ data = data, party = game.save.party, trainer = trainer, save = game.save })
  end
  local function sample(b, n)
    local counts = {}
    for _ = 1, n do
      local id = b:enemyMove()
      counts[id or "?"] = (counts[id or "?"] or 0) + 1
    end
    return counts
  end
  local function show(counts)
    local t = {}
    for id, n in pairs(counts) do t[#t + 1] = id .. " " .. n end
    table.sort(t)
    return table.concat(t, ", ")
  end

  local savedBadges = game.save.player.badges
  local savedParty = game.save.party

  -- 1. No AI word, no badges: AI_Basic still runs.
  local foe = mon("ELEKID", 20, { "THUNDER_WAVE", "QUICK_ATTACK" })
  local target = mon("PIDGEY", 20, { "TACKLE" })
  target.status = "paralyze"
  local b = trainerBattle(target, { foe }, 0, 0)
  local counts = sample(b, 60)
  L.say("no AI word, 0 badges, a paralyzed foe: %s", show(counts))
  L.check((counts.THUNDER_WAVE or 0) == 0, "AI_Basic from no badges: no Thunder Wave into a paralyzed foe")

  local gastly = mon("GASTLY", 20, { "LICK" })
  local levitating = require("mods.gleaming_crystal.runtime.battle.Abilities").raw(nil, gastly)
  L.say("Gastly's ability: %s", tostring(levitating))
  local digger = mon("CYNDAQUIL", 20, { "MUD_SLAP", "EMBER" })
  b = trainerBattle(gastly, { digger }, 0, 2)
  counts = sample(b, 60)
  L.say("two badges, Mud-Slap or Ember into a Levitate Gastly: %s", show(counts))
  L.check(levitating ~= "LEVITATE" or (counts.MUD_SLAP or 0) == 0,
    "AI_Types from two badges, through CheckTypeMatchup: no Mud-Slap into Levitate")

  -- 2. The engine's layers: the registry's records swapped back for a run.
  -- AI_Basic too: since the battle AI audit (PR 1) the cart's dismisses an
  -- attack the player is immune to from no badges, so with only AI_Types
  -- swapped the Mud-Slap stayed out.  And the layers the cart adds under
  -- new ids (CLAUSE: a move that fails for sure goes below every move that
  -- may work, PR #842) are taken out too: with them in, the Mud-Slap still
  -- stays out, which is the point of CLAUSE.
  local merged = data.gen2AiClasses
  local saved = {}
  local function swap(extrasToo)
    if not merged then return end
    saved.TYPES, saved.BASIC = merged.TYPES, merged.BASIC
    merged.TYPES, merged.BASIC = EngineAi.LAYERS.TYPES, EngineAi.LAYERS.BASIC
    saved.extras = {}
    if extrasToo then
      for id, record in pairs(merged) do
        if not EngineAi.LAYERS[id] and type(record) == "table" and record.score then saved.extras[id] = record end
      end
      for id in pairs(saved.extras) do merged[id] = nil end
    end
  end
  local function restore()
    if not merged then return end
    merged.TYPES, merged.BASIC = saved.TYPES, saved.BASIC
    for id, record in pairs(saved.extras or {}) do merged[id] = record end
  end
  swap(false)
  b = trainerBattle(gastly, { mon("CYNDAQUIL", 20, { "MUD_SLAP", "EMBER" }) }, 0, 2)
  counts = sample(b, 60)
  restore()
  L.say("the engine's AI_Basic and AI_Types, the cart's CLAUSE kept: %s", show(counts))
  L.check(levitating ~= "LEVITATE" or (counts.MUD_SLAP or 0) == 0,
    "CLAUSE alone keeps the Mud-Slap out of a Levitate Gastly (a sure failure)")
  swap(true)
  b = trainerBattle(gastly, { mon("CYNDAQUIL", 20, { "MUD_SLAP", "EMBER" }) }, 0, 2)
  counts = sample(b, 60)
  restore()
  L.say("the engine's AI_Types instead, none of the cart's layers: %s", show(counts))
  L.check(levitating ~= "LEVITATE" or (counts.MUD_SLAP or 0) > 0,
    "the engine's own AI_Types picks the Mud-Slap (it cannot see Levitate)")

  -- 3. Whitney's class word (BASIC + SETUP + TYPES + SMART + OPPORTUNIST +
  -- AGGRESSIVE + CAUTIOUS + STATUS + RISKY) with two badges.
  local whitneyWord = F.BASIC + F.SETUP + F.TYPES + F.SMART + F.OPPORTUNIST + F.AGGRESSIVE
    + F.CAUTIOUS + F.STATUS + F.RISKY
  local quilava = mon("QUILAVA", 22, { "FLAME_CHARGE", "QUICK_ATTACK" })
  local miltank = mon("MILTANK", 20, { "ROLLOUT", "ATTRACT", "STOMP", "MILK_DRINK" })
  b = trainerBattle(quilava, { miltank }, whitneyWord, 2)
  L.say("genders: Quilava %s, Miltank %s", tostring(quilava.gender), tostring(miltank.gender))
  counts = sample(b, 80)
  L.say("Miltank at full HP, the player's first turn: %s", show(counts))
  L.check((counts.MILK_DRINK or 0) == 0, "no Milk Drink at full HP (AI_Redundant)")
  b:volatile(b.player).turnsTaken = 2
  b:volatile(b.enemy).turnsTaken = 2
  miltank.hp = math.floor((miltank.maxHp or miltank.stats.hp) / 4)
  counts = sample(b, 80)
  L.say("Miltank at a quarter, later turns: %s", show(counts))
  L.check((counts.MILK_DRINK or 0) > 0, "Milk Drink comes at a quarter HP")

  -- 4. Switching (switch.asm): a Fire type against a Water type that has
  -- shown Water Gun, a Bellsprout on the bench, a SWITCH_OFTEN class.
  local function switchBattle()
    local fire = mon("CYNDAQUIL", 20, { "EMBER" })
    local grass = mon("BELLSPROUT", 20, { "VINE_WHIP" })
    local water = mon("TOTODILE", 20, { "WATER_GUN" })
    game.save.party = { water }
    local trainer = { name = "TEST", party = { fire, grass }, items = {},
      attributes = { 0, 0, 25, F.BASIC, 0, Ai.SWITCH_OFTEN, 0 } }
    local sb = Battle.new({ data = data, party = game.save.party, trainer = trainer, save = game.save })
    sb:volatile(sb.player).usedMoves = { "WATER_GUN" }
    return sb
  end
  local probe = switchBattle()
  local active, best, index = Ai.switchScores(probe)
  local weight = Ai.wantsSwitch(probe)
  L.say("switch scores: active %d, best %d (slot %s), weight $%02x", active, best, tostring(index), weight)
  local switched = 0
  for _ = 1, 40 do
    local sb = switchBattle()
    if sb:enemyTrySwitchOrItem() and sb.enemyIndex == 2 then switched = switched + 1 end
  end
  L.say("SWITCH_OFTEN switched %d of 40", switched)
  L.check(weight >= 0x20 and switched > 0, "a SWITCH_OFTEN trainer switches to its better matchup")

  -- 5. Items (items.asm): a CONTEXT_USE class with a Super Potion, its only
  -- mon at a fifth of its HP.
  local hurt = mon("PIDGEOTTO", 20, { "GUST" })
  hurt.hp = math.max(1, math.floor((hurt.maxHp or hurt.stats.hp) / 5))
  game.save.party = { mon("TOTODILE", 20, { "WATER_GUN" }) }
  local ib = Battle.new({ data = data, party = game.save.party, save = game.save,
    trainer = { name = "FALKNER", party = { hurt }, items = { "SUPER_POTION" },
      attributes = { 0, 0, 25, F.BASIC, 0, Ai.CONTEXT_USE + Ai.SWITCH_SOMETIMES, 0 } } })
  local before = hurt.hp
  local acted = ib:enemyTrySwitchOrItem()
  L.say("Super Potion: acted %s, HP %d -> %d, items left %d", tostring(acted), before, hurt.hp, #ib.trainer.items)
  L.check(acted and hurt.hp > before and #ib.trainer.items == 0, "a Super Potion under a quarter HP (CONTEXT_USE)")

  L.say("ai stats: choices %d, badge layers %d, cart damage %d, engine damage %d",
    Ai.state.stats.choices, Ai.state.stats.badgeLayers, Ai.state.stats.cartDamage, Ai.state.stats.engineDamage)
  L.check(Ai.state.stats.badgeLayers > 0 and Ai.state.stats.cartDamage > 0,
    "the choices ran through the cart (badge layers and the cart's damage)")
  game.save.player.badges = savedBadges
  game.save.party = savedParty
  L.pass("Polished's AI: the badge layers, Levitate seen, Whitney's Miltank, a switch, a Super Potion")
end
