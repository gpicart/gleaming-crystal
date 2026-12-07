-- Phase 15, PR 6: Palmer's and Thorton's fixed teams
-- (docs/dev/phase15-plan.md, criterion 9; TowerChallenge.brainTeam).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/brains.lua
--
-- 1. A Battle Tower room begun on a streak of 35: the seventh is Palmer
--    with his gold team (Alakazam, Snorlax, Heracross), beaten.
-- 2. A Battle Factory floor begun on 35: Thorton with his gold team
--    (Tyranitar, Magnezone, Scizor), beaten.
-- The silver teams (a streak of 14) are tower.lua's and factory.lua's
-- rooms; the unit test checks every member against the cache.
--
-- Stand-ins, all logged: the party (strong mons), the League, the streaks,
-- the warps into the lobbies, the opponents at L30, a lost room tried again.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "brains")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

local EV = { BEAT_PALMER = 1459, BEAT_THORTON = 1460 }

local function runtimeModule(name)
  local ok, m = pcall(require, "mods.gleaming_crystal.runtime." .. name)
  return ok and m or nil
end

return function(game)
  L.open("brains")
  L.U.wait(30)
  local save = game.save
  L.check(game.world and game.world.map, "the world is up")
  local BattleTower = runtimeModule("BattleTower")
  local T = runtimeModule("TowerChallenge")
  L.check(BattleTower and T and T.data and T.brainTeam, "the cart's tower, its data and the brains' teams")
  if not (BattleTower and T and T.data and T.brainTeam) then return L.fail("no brains") end
  local Items = runtimeModule("Items")
  local function itemId(id) return Items and Items.engineId and Items.engineId(id) or id end
  local ScriptMenu = require("src.ui.gen2.ScriptMenu")
  local Mon = require("src.battle.gen2.Mon")

  local function party()
    local list = {
      { "TYRANITAR", { "STONE_EDGE", "CRUNCH", "EARTHQUAKE", "ICE_PUNCH" }, "LEFTOVERS" },
      { "SCIZOR", { "IRON_HEAD", "X_SCISSOR", "BULLET_PUNCH", "SWORDS_DANCE" }, "SCOPE_LENS" },
      { "LAPRAS", { "ICE_BEAM", "SURF", "THUNDERBOLT", "PSYCHIC_M" }, "SHELL_BELL" },
      { "MACHAMP", { "CLOSE_COMBAT", "STONE_EDGE", "ICE_PUNCH", "THUNDERPUNCH" }, "KINGS_ROCK" },
    }
    game.save.party = {}
    for i, m in ipairs(list) do
      local mon = K.mon(game.data, m[1], 100, m[2])
      mon.dvs = { attack = 15, defense = 15, speed = 15, special = 15 }
      mon.statExp = { hp = 65535, attack = 65535, defense = 65535, speed = 65535, special = 65535 }
      mon.item = itemId(m[3])
      mon.hp = nil
      Mon.refreshStats(mon, game.data)
      game.save.party[i] = mon
    end
    K.heal(game)
  end
  party()
  L.say("stand-in: a Tyranitar, a Scizor, a Lapras and a Machamp L100, distinct items")
  K.afterHallOfFame(game)
  P.smartMoves = true
  T.foeLevel = 30
  L.say("stand-in: the opponents' sets at L30 (the room's flow, not the AI, is driven)")

  -- The brain's team as drawn: the species of each pick.
  local met = {}
  local generate = T.generateOpponent
  T.generateOpponent = function(s, data, ...)
    local picks = generate(s, data, ...)
    local _, trainer = T.currentTrainer(s, data)
    if trainer and T.BRAIN_TEAMS[trainer.class] then
      local species = {}
      for i, p in ipairs(picks) do species[i] = (T.tier(data, p.tier)[p.index + 1] or {}).species or "?" end
      met[trainer.class] = table.concat(species, ",")
      L.say("%s's team: %s (a streak of %d)", trainer.class, met[trainer.class], (BattleTower.curStreak(s)))
    end
    return picks
  end

  local WANT = { 1, 2, 3 }
  P.input = function(top)
    if top and top.cartLabel and top.switchPrompt then return "b" end
    if top and top.cartLabel then
      if top.itemResult then return "a" end
      if top.submenu then return "a" end
      for n, slot in ipairs(WANT) do
        if top.cartLabel(slot, top.party[slot]) ~= T.LABELS[n] then
          if top.index < slot then return "down" end
          if top.index > slot then return "up" end
          return "a"
        end
      end
      return "a"
    end
    if top and getmetatable(top) == ScriptMenu then return "a" end
    if game.world and game.world.choicebox then
      local last = tostring(game.world.lastText or "")
      if last:find("trade a", 1, true) then return "b" end
      return "a"
    end
  end

  local function room(map, x, y, talkX, talkY, label, streakKey, event)
    for try = 1, 3 do
      local st = BattleTower.streaks(game.save)
      st[streakKey] = 35
      L.say("stand-in: a streak of 35 (%s, try %d)", label, try)
      party()
      game.world:warpToMapId(map, x, y, "up"); P.settle(game)
      L.say("stand-in: warped into the %s's lobby", label)
      P.talkAt(game, talkX, talkY, "the receptionist")
      for _ = 1, 40 do
        P.settle(game)
        if game.world.map.id == map and BattleTower.challengeState(game.save) == 0
            and (game.world.mapScenes[map] or 0) == 1 and not P.busy(game.world) then
          break
        end
      end
      if game.world.events:get(event) then return true end
    end
    return false
  end

  -- 1. Palmer's gold.
  local beaten = room("BATTLE_TOWER_1F", 10, 10, 10, 7, "Tower", "towerCur", EV.BEAT_PALMER)
  L.check(met.TOWERTYCOON == "ALAKAZAM,SNORLAX,HERACROSS", "Palmer's gold team (%s)", tostring(met.TOWERTYCOON))
  L.check(beaten, "Palmer beaten")
  L.check(BattleTower.streaks(game.save).towerCur == 42, "the streak 42 (%d)", BattleTower.streaks(game.save).towerCur)

  -- 2. Thorton's gold.
  party()
  beaten = room("BATTLE_FACTORY_1F", 12, 8, 12, 5, "Factory", "factoryCur", EV.BEAT_THORTON)
  L.check(met.FACTORYHEAD == "TYRANITAR,MAGNEZONE,SCIZOR", "Thorton's gold team (%s)", tostring(met.FACTORYHEAD))
  L.check(beaten, "Thorton beaten")

  T.generateOpponent = generate
  T.foeLevel = nil
  L.pass("the brains: Palmer's and Thorton's gold teams, beaten")
end
