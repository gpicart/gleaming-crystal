-- Phase 14, PR 7: the Battle Factory (docs/dev/phase14-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/factory.lua
--
-- 1. The receptionist's Battle Floor: the quick save, the rental challenge
--    begun (seven trainers, the seventh the Head on a streak of 14), the
--    hallway: what is known of the opponent, six rentals, three chosen.
-- 2. The first battle with the rentals at L50; the points; "Ready?"
--    declined, the session saved and ended: SAVED_AND_LEFT, the soft reset.
-- 3. CONTINUE: "We've been waiting for you", the hallway again, a trade
--    offered and made (one rental for one of the last foe's), the battles
--    left, the Head's warning, Thorton.
-- 4. The lobby: the Mint Leaf, the points of the run, EVENT_BEAT_THORTON,
--    the streak, its record and the swap; the party untouched.
--
-- Stand-ins, all logged: the League, a Factory streak of 14 (Thorton's run),
-- the warp into the lobby, the opponents at L30, a lost room tried again
-- (the streak set back to 14).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "factory")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

local EV = { BEAT_THORTON = 1460 }

local function runtimeModule(name)
  local ok, m = pcall(require, "mods.gleaming_crystal.runtime." .. name)
  return ok and m or nil
end

return function(game)
  L.open("factory")
  L.U.wait(30)
  local save = game.save
  L.check(game.world and game.world.map, "the world is up")
  local BattleTower = runtimeModule("BattleTower")
  local T = runtimeModule("TowerChallenge")
  L.check(BattleTower and T and T.data, "the cart's Battle Factory, its data in the cache")
  if not (BattleTower and T and T.data) then return L.fail("no Battle Factory") end
  local Items = runtimeModule("Items")
  local function itemId(id) return Items and Items.engineId and Items.engineId(id) or id end
  local function count(id) return (game.save.inventory or {})[itemId(id)] or 0 end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end
  local ScriptMenu = require("src.ui.gen2.ScriptMenu")
  local Save = require("src.core.gen2.Save")
  local Missions = require("mods.gleaming_crystal.runtime.Missions")

  -- Chain mode (phase 32, the long run's extras): the run's save, walked
  -- into the lobby; the run's points come back after.
  local chained = L.start(game, "factory", {
    badges = K.JOHTO, party = 1, settle = W.settle,
    set = function() K.afterHallOfFame(game) end,
  })
  save = game.save
  P.smartMoves = true
  local pointsBefore = save.cartBattlePoints or 0
  local partyBefore = {}
  for i, mon in ipairs(save.party) do partyBefore[i] = mon.species .. ":" .. mon.level end
  local st = BattleTower.streaks(save)
  st.factoryCur, st.factoryTop, st.swapCount = 14, 14, 0
  save.cartBattlePoints = 0
  L.say("stand-in: a Factory streak of 14 (the run that ends on the Head), no swaps, no points")
  if game.writeSave then game:writeSave() end
  T.foeLevel = 30
  -- Phase 15, PR 6: the brain's team as drawn (silver on a streak of 14).
  local brainTeam
  local generate = T.generateOpponent
  T.generateOpponent = function(s, data, ...)
    local picks = generate(s, data, ...)
    local _, trainer = T.currentTrainer(s, data)
    if trainer and trainer.class == "FACTORYHEAD" then
      local species = {}
      for i, p in ipairs(picks) do species[i] = (T.tier(data, p.tier)[p.index + 1] or {}).species or "?" end
      brainTeam = table.concat(species, ",")
    end
    return picks
  end
  L.say("stand-in: the opponents' sets at L30 (the floor's flow, not the AI, is driven)")

  local resets = 0
  local softReset = game.softReset
  game.softReset = function(self, ...)
    resets = resets + 1
    return softReset(self, ...)
  end

  -- The menus: the three rentals chosen are the first three; one trade is
  -- made after the resume (the first of ours for the last foe's first).
  local rentalsShown, swapMenus, swapStep, tradeAsked = 0, 0, 0, 0
  local declined, traded = false, false
  local function input(top)
    if top and top.cartLabel and top.switchPrompt then
      if top.itemResult then return "a" end
      if top.submenu then return "a" end
      if swapStep == 0 then
        swapMenus = swapMenus + 1
        if top.index > 1 then return "up" end
        swapStep = 1
        return "a"
      end
      if top.switchFrom then
        if top.index < 4 then return "down" end
        if top.index > 4 then return "up" end
        traded = true
        return "a"
      end
      return "a"
    end
    if top and top.cartLabel then
      if #top.party == 6 and rentalsShown == 0 then rentalsShown = #top.party end
      if top.itemResult then return "a" end
      if top.submenu then return "a" end
      for n = 1, 3 do
        if top.cartLabel(n, top.party[n]) ~= T.LABELS[n] then
          if top.index < n then return "down" end
          if top.index > n then return "up" end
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
      if last:find("trade a", 1, true) then
        tradeAsked = tradeAsked + 1
        return (resets > 0 and not traded) and "a" or "b"
      end
      return "a"
    end
  end
  P.input = input

  local function lobby()
    game.world:warpToMapId("BATTLE_FACTORY_1F", 12, 8, "up"); P.settle(game)
  end
  local function run(label, untilReset)
    for _ = 1, 40 do
      local ok, err = pcall(P.settle, game)
      if untilReset and resets > 0 then break end
      if not ok then error(err, 0) end
      if game.world and game.world.map.id == "BATTLE_FACTORY_1F" and BattleTower.challengeState(game.save) == 0
          and (game.world.mapScenes.BATTLE_FACTORY_1F or 0) == 1 and not P.busy(game.world) then
        break
      end
    end
    L.say("%s: on %s, state %d", label, game.world and game.world.map.id or "?", BattleTower.challengeState(game.save))
  end
  local function points(text)
    local n, sum = 0, 0
    for p in text:gmatch("earned%s*(%d+) BP") do n, sum = n + 1, sum + tonumber(p) end
    return n, sum
  end

  -- 1-2. The challenge, the rentals, the first battle, the session saved.
  if chained then
    P.reach(game, "BATTLE_FACTORY_1F", 12, 8, "up", "the Battle Factory's lobby")
    if game.writeSave then game:writeSave() end
  else
    lobby()
    L.say("stand-in: warped into the Battle Factory's lobby")
  end
  P.stop = function() return resets > 0 end
  local m = P.mark()
  P.talkAt(game, 12, 5, "the receptionist")
  run("the first floor", true)
  P.stop = nil
  local said = P.joined(P.since(m))
  L.say("the challenge: %s", short(said, 1500))
  L.check(said:find("progress will", 1, true) ~= nil, "the quick save's question")
  L.check(said:find("researched", 1, true) ~= nil, "\"I've researched the next opponent.\"")
  L.check(said:find("You can expect to", 1, true) ~= nil and said:find("with", 1, true) ~= nil,
    "a streak of 14: the first mon and its first move told")
  L.check(said:find("rental", 1, true) ~= nil, "\"We'll hold your Pokemon safe and offer you 6 rental Pokemon.\"")
  L.check(rentalsShown == 6, "six rentals in the menu (%d)", rentalsShown)
  local sram = BattleTower.sram(game.save)
  L.check(#(sram.trainers or {}) == 7, "seven trainers drawn")
  L.check(sram.trainers[7] == BattleTower.FACTORYHEAD, "the seventh is the Head on a streak of 14 (%s)",
    tostring(sram.trainers[7]))
  L.check(#(sram.monParty or {}) == 3, "three rentals kept (%d)", #(sram.monParty or {}))
  L.check(said:find("earned", 1, true) ~= nil, "the points of the first battle")
  L.check(said:find("No. 16", 1, true) ~= nil, "the next number: 16")
  L.check(resets == 1, "the session saved and ended: the soft reset (%d)", resets)
  local disk = Save.load(save.version)
  L.check(disk and disk.cartTowerSram and disk.cartTowerSram.status % 8 == BattleTower.SAVED_AND_LEFT
    and math.floor(disk.cartTowerSram.status / 8) % 2 == 1, "SAVED_AND_LEFT in rental mode on disk")
  L.check(disk and disk.cartTowerSram and #(disk.cartTowerSram.monParty or {}) == 3, "the rentals on disk")
  local firstPoints = select(2, points(said))

  -- 3. CONTINUE.
  m = P.mark()
  game:continueGame(Save.load(save.version))
  L.U.wait(60)
  L.say("CONTINUE: on %s", game.world and game.world.map.id or "?")
  local resumed = tostring(game.world and game.world.lastText or "")
  L.say("the first page: %s", short(resumed, 200))
  save = game.save
  st = BattleTower.streaks(save)
  local tries = 0
  for try = 1, 3 do
    tries = try
    run("the rest of the floor")
    if game.world.events:get(EV.BEAT_THORTON) then break end
    if try < 3 then
      st.factoryCur = 14
      L.say("stand-in: the floor lost (try %d), the streak back to 14", try)
      if game.writeSave then game:writeSave() end
      lobby()
      P.talkAt(game, 12, 5, "the receptionist")
    end
  end
  said = P.joined(P.since(m))
  L.say("the floor: %s", short(said, 2000))
  if tries == 1 then
    L.check((resumed .. said):find("waiting", 1, true) ~= nil, "\"We've been waiting for you.\"")
    L.check(traded, "a rental traded for one of the last foe's")
  end
  L.check(tradeAsked >= 1, "the trade offered")
  L.check(said:find("Factory Head", 1, true) ~= nil, "the Head's warning")
  L.check(game.world.events:get(EV.BEAT_THORTON), "EVENT_BEAT_THORTON")
  L.check(brainTeam == "SCIZOR,MAGNEZONE,SKARMORY", "Thorton's silver team (%s)", tostring(brainTeam))
  L.check(count("MINT_LEAF") >= 1, "the Mint Leaf")
  L.check(st.factoryCur == 21 and st.factoryTop == 21, "the streak 21, its record 21 (%d, %d)",
    st.factoryCur, st.factoryTop)
  if tries == 1 then
    L.check(st.swapCount == 1, "one swap counted (%d)", st.swapCount or -1)
    local n, rest = points(said)
    -- The day's mission can be won here too (Missions.lua), with its points.
    if (resumed .. said):find("Mission complete", 1, true) then rest = rest + Missions.BP end
    L.check(n == 6 and (save.cartBattlePoints or 0) == firstPoints + rest,
      "the run's points: %d + %d over %d battles (%d)", firstPoints, rest, n, save.cartBattlePoints or 0)
  end
  L.check(BattleTower.challengeState(save) == 0, "the state back to 0")
  local after = {}
  for i, mon in ipairs(save.party) do after[i] = mon.species .. ":" .. mon.level end
  L.check(table.concat(after, ",") == table.concat(partyBefore, ","), "the party untouched (%s)",
    table.concat(after, ","))
  P.shot(game, "lobby")
  T.foeLevel = nil
  T.generateOpponent = generate
  if chained then
    save.cartBattlePoints = pointsBefore + (save.cartBattlePoints or 0)
    L.say("chain: the run's %d points and this run's: %d", pointsBefore, save.cartBattlePoints)
  end
  L.pass((chained and "chain: " or "") .. "the Battle Factory: rentals, a trade, a floor to Thorton, saved and resumed")
end
