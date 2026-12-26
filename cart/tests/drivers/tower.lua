-- Phase 14, PR 6: the Battle Tower (docs/dev/phase14-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/tower.lua
--
-- 1. The receptionist's Battle: the selection screen (a banned Mewtwo, three
--    entered), the quick save, the challenge begun (seven trainers, the
--    seventh the Tycoon on a streak of 14), the walk to the elevator, the
--    hallway, the battle room.
-- 2. The first battle at L50 against three sets of the tower; the points;
--    "Ready?" declined, the session saved and ended: SAVED_AND_LEFT, the
--    soft reset.
-- 3. CONTINUE: "We've been waiting for you", back to the room, the six
--    battles left, the Tycoon's warning, Palmer.
-- 4. The lobby: the Ability Patch, the points of the run, EVENT_BEAT_PALMER,
--    the streak and its record; the party back at its own levels.
--
-- Stand-ins, all logged: the party (strong mons and a Mewtwo), the League,
-- a streak of 14 (Palmer's run), the warp into the lobby, a lost battle
-- tried again (healed, the streak set back to 14).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "tower")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

local EV = { BEAT_PALMER = 1459 }

local function runtimeModule(name)
  local ok, m = pcall(require, "mods.gleaming_crystal.runtime." .. name)
  return ok and m or nil
end

return function(game)
  L.open("tower")
  L.U.wait(30)
  local save = game.save
  L.check(game.world and game.world.map, "the world is up")
  local BattleTower = runtimeModule("BattleTower")
  local T = runtimeModule("TowerChallenge")
  L.check(BattleTower and T and T.data, "the cart's Battle Tower, its data in the cache")
  if not (BattleTower and T and T.data) then return L.fail("no Battle Tower") end
  local Items = runtimeModule("Items")
  local function itemId(id) return Items and Items.engineId and Items.engineId(id) or id end
  local function count(id) return (game.save.inventory or {})[itemId(id)] or 0 end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end
  local ScriptMenu = require("src.ui.gen2.ScriptMenu")
  local Save = require("src.core.gen2.Save")
  local Missions = require("mods.gleaming_crystal.runtime.Missions")
  local Mon = require("src.battle.gen2.Mon")

  -- The party: four strong mons with distinct items and a Mewtwo.
  local function party()
    local list = {
      { "TYRANITAR", { "STONE_EDGE", "CRUNCH", "EARTHQUAKE", "ICE_PUNCH" }, "LEFTOVERS" },
      { "MEWTWO", { "PSYCHIC_M", "AURA_SPHERE", "ICE_BEAM", "THUNDERBOLT" }, "QUICK_CLAW" },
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
  -- Chain mode (phase 32, the long run's extras): the run's save, walked
  -- into the lobby; the party is lent (the selection's rules want a banned
  -- Mewtwo and distinct items) and the run's points come back after.
  local chained = L.start(game, "tower", {
    badges = K.JOHTO, party = 1, settle = W.settle,
    set = function() K.afterHallOfFame(game) end,
  })
  save = game.save
  L.lendParty(game, "a Tyranitar, a Mewtwo, a Scizor, a Lapras and a Machamp L100, distinct items", party)
  P.smartMoves = true
  local st = BattleTower.streaks(save)
  local pointsBefore = save.cartBattlePoints or 0
  st.towerCur, st.towerTop = 14, 14
  save.cartBattlePoints = 0
  L.say("stand-in: a Tower streak of 14 (the run that ends on the Tycoon), no points")
  if game.writeSave then game:writeSave() end
  -- The tower's sets at L50 beat a driver that picks one move a turn more
  -- often than not; the flow is what is driven here.
  T.foeLevel = 30
  -- Phase 15, PR 6: the brain's team as drawn (silver on a streak of 14).
  local brainTeam
  local generate = T.generateOpponent
  T.generateOpponent = function(s, data, ...)
    local picks = generate(s, data, ...)
    local _, trainer = T.currentTrainer(s, data)
    if trainer and trainer.class == "TOWERTYCOON" then
      local species = {}
      for i, p in ipairs(picks) do species[i] = (T.tier(data, p.tier)[p.index + 1] or {}).species or "?" end
      brainTeam = table.concat(species, ",")
    end
    return picks
  end
  L.say("stand-in: the opponents' sets at L30 (the room's flow, not the AI, is driven)")

  -- The reset, watched: the driver continues from the file afterwards.
  local resets = 0
  local softReset = game.softReset
  game.softReset = function(self, ...)
    resets = resets + 1
    return softReset(self, ...)
  end

  local entered, bannedLabel, declined = {}, nil, false
  local WANT = { 1, 3, 4 }
  local function input(top)
    if top and top.cartLabel then
      bannedLabel = bannedLabel or top.cartLabel(2, top.party[2])
      if top.itemResult then return "a" end
      if top.submenu then return "a" end
      for n, slot in ipairs(WANT) do
        if top.cartLabel(slot, top.party[slot]) ~= T.LABELS[n] then
          if top.index < slot then return "down" end
          if top.index > slot then return "up" end
          entered[#entered + 1] = slot
          return "a"
        end
      end
      return "a"
    end
    if top and getmetatable(top) == ScriptMenu then return "a" end
    if game.world and game.world.choicebox then
      local last = tostring(game.world.lastText or "")
      if last:find("Ready?", 1, true) and not declined then
        declined = true
        return "b"
      end
      return "a"
    end
  end
  P.input = input

  local function lobby()
    game.world:warpToMapId("BATTLE_TOWER_1F", 10, 10, "up"); P.settle(game)
  end
  local m
  local function run(label, untilReset)
    for _ = 1, 40 do
      -- After the soft reset there is no world to settle.
      local ok, err = pcall(P.settle, game)
      if untilReset and resets > 0 then break end
      if not ok then error(err, 0) end
      if game.world and game.world.map.id == "BATTLE_TOWER_1F" and BattleTower.challengeState(game.save) == 0
          and (game.world.mapScenes.BATTLE_TOWER_1F or 0) == 1 and not P.busy(game.world) then
        break
      end
    end
    L.say("%s: on %s, state %d", label, game.world and game.world.map.id or "?", BattleTower.challengeState(game.save))
  end

  -- 1-2. The challenge, the first battle, the session saved and ended.
  if chained then
    P.reach(game, "BATTLE_TOWER_1F", 10, 10, "up", "the Battle Tower's lobby")
    if game.writeSave then game:writeSave() end
  else
    lobby()
    L.say("stand-in: warped into the Battle Tower's lobby")
  end
  P.stop = function() return resets > 0 end
  m = P.mark()
  P.talkAt(game, 10, 7, "the receptionist")
  run("the first room", true)
  P.stop = nil
  local said = P.joined(P.since(m))
  L.say("the challenge: %s", short(said, 1200))
  L.check(bannedLabel == "Banned", "the Mewtwo is Banned (%s)", tostring(bannedLabel))
  L.check(said:find("progress will", 1, true) ~= nil, "the quick save's question")
  local sram = BattleTower.sram(game.save)
  L.check(#(sram.trainers or {}) == 7, "seven trainers drawn")
  L.check(sram.trainers[7] == BattleTower.TOWERTYCOON, "the seventh is the Tycoon on a streak of 14 (%s)",
    tostring(sram.trainers[7]))
  L.check(sram.selections[1] == 1 and sram.selections[2] == 3 and sram.selections[3] == 4,
    "the three entered, in order (%s)", table.concat(sram.selections or {}, ","))
  L.check(said:find("earned", 1, true) ~= nil, "the points of the first battle")
  L.check(said:find("No. 16", 1, true) ~= nil, "the next number: 16")
  L.check(resets == 1, "the session saved and ended: the soft reset (%d)", resets)
  local disk = Save.load(save.version)
  L.check(disk and disk.cartTowerSram and disk.cartTowerSram.status % 8 == BattleTower.SAVED_AND_LEFT,
    "SAVED_AND_LEFT on disk")
  L.check(disk and disk.cartTowerSram and disk.cartTowerSram.curTrainerAndSwap % 8 == 1, "one trainer beaten on disk")

  -- 3. CONTINUE.
  m = P.mark()
  game:continueGame(Save.load(save.version))
  L.U.wait(60)
  L.say("CONTINUE: on %s", game.world and game.world.map.id or "?")
  -- The scene's first page is already up when the settle loop starts, so the
  -- loop takes it as seen: it is read here.
  local resumed = tostring(game.world and game.world.lastText or "")
  L.say("the first page: %s", short(resumed, 200))
  save = game.save
  st = BattleTower.streaks(save)
  local tries = 0
  for try = 1, 3 do
    tries = try
    run("the rest of the room")
    if game.world.events:get(EV.BEAT_PALMER) then break end
    if try < 3 then
      party()
      st.towerCur = 14
      L.say("stand-in: the room lost (try %d), healed, the streak back to 14", try)
      if game.writeSave then game:writeSave() end
      lobby()
      P.talkAt(game, 10, 7, "the receptionist")
    end
  end
  said = P.joined(P.since(m))
  L.say("the room: %s", short(said, 1500))
  if tries == 1 then
    L.check((resumed .. said):find("waiting", 1, true) ~= nil, "\"We've been waiting for you.\"")
  end
  L.check(said:find("Tycoon", 1, true) ~= nil, "the Tycoon's warning")
  L.check(game.world.events:get(EV.BEAT_PALMER), "EVENT_BEAT_PALMER")
  L.check(brainTeam == "GYARADOS,RHYPERIOR,DRAGONITE", "Palmer's silver team (%s)", tostring(brainTeam))
  L.check(count("ABILITYPATCH") >= 1, "the Ability Patch")
  L.check(st.towerCur == 21 and st.towerTop == 21, "the streak 21, its record 21 (%d, %d)", st.towerCur, st.towerTop)
  -- The day's mission can be won here too (Missions.lua), with its points.
  local mission = said:find("Mission complete", 1, true) and Missions.BP or 0
  L.check((save.cartBattlePoints or 0) == 34 + mission, "the run's 34 points, and %d of a mission (%d)",
    mission, save.cartBattlePoints or 0)
  L.check(BattleTower.challengeState(save) == 0, "the state back to 0")
  local levels = {}
  for i, mon in ipairs(save.party) do levels[i] = mon.level end
  L.check(levels[1] == 100 and levels[3] == 100, "the party at its own levels (%s)", table.concat(levels, ","))
  P.shot(game, "lobby")
  T.foeLevel = nil
  T.generateOpponent = generate
  if chained then
    save.cartBattlePoints = pointsBefore + (save.cartBattlePoints or 0)
    L.say("chain: the run's %d points and the 34 of this run: %d", pointsBefore, save.cartBattlePoints)
  end
  L.pass((chained and "chain: " or "") .. "the Battle Tower: a room to Palmer, saved and resumed")
end
