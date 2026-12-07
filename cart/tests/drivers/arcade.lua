-- Phase 17, PR 4: the Battle Arcade's effects (docs/dev/phase17-plan.md;
-- cart/runtime/annex/Arcade.lua, the Arcade's scenes in Annex.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/arcade.lua
--
-- 1. The Arcade's desk: three Pokemon entered through the Tower's menu,
--    the quick save, the room, seven battles each under a panel: SWAP (the
--    player's lead is the foe's set), RAIN (the rain in the first turn's
--    text), POISON on the foe, LEVEL DOWN on the foe, BERRY for the player,
--    ATK UP for the player's lead, BP UP; the Tower's points plus 3, the
--    PP Max, a streak of 7.
-- 2. A second challenge: one win, "Save and end" yes; CONTINUE from the
--    file, "We've been waiting for you", resumed with a new roll, and lost:
--    the points so far, the streak back to 0.
--
-- Stand-ins, all logged: the party (a Gengar, a Lapras and a Snorlax at
-- L100), the warp into the annex, the panels the roulette lands on (PR 5
-- draws the board), the foes 20 levels down for the wins and at L100 for
-- the loss (the flow, not the AI, is driven).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "arcade")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

local function runtimeModule(name)
  local ok, m = pcall(require, "mods.gleaming_crystal.runtime." .. name)
  return ok and m or nil
end

return function(game)
  L.open("arcade")
  L.U.wait(30)
  L.check(game.world and game.world.map, "the world is up")
  local Annex = runtimeModule("Annex")
  local Arcade = runtimeModule("annex.Arcade")
  local T = runtimeModule("TowerChallenge")
  local Items = runtimeModule("Items")
  L.check(Annex and Arcade and T and T.data, "the cart's annex, Arcade and Tower data")
  if not (Annex and Arcade and T and T.data) then return L.fail("no Battle Arcade") end
  local Save = require("src.core.gen2.Save")
  local Mon = require("src.battle.gen2.Mon")
  local function itemId(id) return Items and Items.engineId and Items.engineId(id) or id end
  local function count(id) return (game.save.inventory or {})[itemId(id)] or 0 end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end
  local function arcade() return game.save.gleamingArcade or {} end

  local list = {
    { "GENGAR", { "SHADOW_BALL", "SLUDGE_BOMB", "THUNDERBOLT", "FOCUS_BLAST" }, "LIFE_ORB" },
    { "LAPRAS", { "ICE_BEAM", "SURF", "THUNDERBOLT", "PSYCHIC_M" }, nil },
    { "SNORLAX", { "BODY_SLAM", "EARTHQUAKE", "CRUNCH", "REST" }, nil },
  }
  -- Chain mode (phase 32, the long run's extras): the run's save, the
  -- ferry to Trial Isle; the party is lent and the run's points come back
  -- after.
  local chained = L.start(game, "arcade", {
    badges = { "ZEPHYR" }, party = 1, settle = W.settle, set = function() end,
  })
  local function party()
    game.save.party = {}
    for i, m in ipairs(list) do
      local mon = K.mon(game.data, m[1], 100, m[2])
      mon.dvs = { attack = 15, defense = 15, speed = 15, special = 15 }
      mon.statExp = { hp = 65535, attack = 65535, defense = 65535, speed = 65535, special = 65535 }
      mon.item = m[3] and itemId(m[3]) or nil
      mon.hp = nil
      Mon.refreshStats(mon, game.data)
      game.save.party[i] = mon
    end
    K.heal(game)
  end
  L.lendParty(game, "a Gengar, a Lapras and a Snorlax L100", party)
  local pointsBefore = chained and (game.save.cartBattlePoints or 0) or 0
  game.save.gleamingArcade = nil
  game.save.cartBattlePoints = 0
  P.smartMoves = true
  -- Under SWAP the built foes are the player's: at L100 then.
  Annex.state.foeLevel = function(level, panel)
    if panel and panel.effect == "SWAP" then return 100 end
    return level - 20
  end
  L.say("stand-in: the Arcade's foes 20 levels down (at L100 under SWAP, the player's then)")
  local PANELS = { "SWAP", "RAIN", "POISON:foe", "LEVEL_DOWN:foe", "BERRY:player", "ATK_UP:player", "BP_UP" }
  Annex.state.panels = {}
  for i, id in ipairs(PANELS) do Annex.state.panels[i] = id end
  L.say("stand-in: the roulette lands on %s", table.concat(PANELS, ", "))

  -- The answers: the Tower's menu enters slots 1, 2 and 3; "Save and end
  -- the session?" no unless `saveAt` wins are in; yes to the rest.
  local WANT = { 1, 2, 3 }
  local saveAt = nil
  local seen, battles = {}, {}
  local function input(top)
    if top and top.cartLabel then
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
    if top and top.battle and not seen[top.battle] then
      seen[top.battle] = true
      local b = top.battle.battle or top.battle
      local lead = b.player or (b.party and b.party[1]) or {}
      local foe = b.enemy or (b.enemyParty and b.enemyParty[1]) or {}
      local stages = b.stages and b.stages.player or {}
      battles[#battles + 1] = {
        lead = lead.species, leadLevel = lead.level, foe = foe.species, foeLevel = foe.level,
        foeStatus = foe.status, item = lead.item, weather = b.weather, attack = stages.attack,
        party = {},
      }
      for i, m in ipairs(b.party or {}) do battles[#battles].party[i] = m.item end
      if #battles <= 2 then
        L.U.wait(150)
        P.shot(game, "battle-" .. #battles)
      end
    end
    if game.world and game.world.choicebox then
      local last = tostring(game.world.lastText or "")
      if last:find("Save and end", 1, true) then
        local a = arcade().active
        if saveAt and a and a.battle >= saveAt then return "a" end
        return "b"
      end
      return "a"
    end
  end
  P.input = input

  local function lobby()
    game.world:warpToMapId(Annex.LOBBY, 18, 10, "up"); P.settle(game)
  end
  local function desk(label)
    local m = P.mark()
    P.nurse(game, 18, 10)
    for _ = 1, 80 do
      P.settle(game)
      if game.world.map.id == Annex.LOBBY and not P.busy(game.world) then break end
    end
    local said = P.joined(P.since(m))
    L.say("%s: %s", label, short(said, 2000))
    return said
  end

  -- 1. Seven wins under seven panels.
  P.toTrialIsle(game, Annex.LOBBY, 18, 10)
  if game.writeSave then game:writeSave() end
  local said = desk("the first challenge")
  local s = arcade()
  L.check(said:find("progress will", 1, true) ~= nil, "the quick save")
  L.check(#battles == 7, "seven battles (%d)", #battles)
  local mine = {}
  for _, mon in ipairs(game.save.party) do mine[mon.species] = true end
  local b1, b2, b3, b4, b5, b6 = battles[1] or {}, battles[2] or {}, battles[3] or {}, battles[4] or {},
    battles[5] or {}, battles[6] or {}
  L.say("the battles' leads: %s", (function()
    local out = {}
    for i, b in ipairs(battles) do
      out[i] = ("%s L%s vs %s L%s %s"):format(tostring(b.lead), tostring(b.leadLevel), tostring(b.foe),
        tostring(b.foeLevel), tostring(b.weather))
    end
    return table.concat(out, "; ")
  end)())
  L.check(b1.lead and not mine[b1.lead] and b1.leadLevel == 100, "SWAP: the player's lead is the foe's set (%s L%s)",
    tostring(b1.lead), tostring(b1.leadLevel))
  L.check(b1.foe and mine[b1.foe], "SWAP: the foe's lead is the player's (%s)", tostring(b1.foe))
  L.check(b2.weather == "rain" or said:find("rain", 1, true), "RAIN: the rain at the start (%s)", tostring(b2.weather))
  L.check(b3.foeStatus == "poison" or (b3.foe and said:find("poison", 1, true)),
    "POISON on the foe (%s)", tostring(b3.foeStatus))
  L.check(b4.foeLevel == 25, "LEVEL DOWN: the foe at 45 (20 down: %s)", tostring(b4.foeLevel))
  L.check(b5.item == itemId("LIFE_ORB") and b5.party[2] == itemId("SITRUS_BERRY"),
    "BERRY: a Sitrus Berry where there was no item (%s, %s)", tostring(b5.item), tostring(b5.party[2]))
  L.check(b6.attack == 1 or said:find("Attack\nrose", 1, true) or said:find("Attack rose", 1, true),
    "ATK UP: the lead's Attack +1 (%s)", tostring(b6.attack))
  L.check(said:find("roulette stops", 1, true) ~= nil, "the roulette's line")
  -- From the first battle on: the save dialog before it is the engine's
  -- (Vm:showRaw keeps the ROM's {DONE}, which TextBox.new strips on screen).
  local battles = said:match("Battle 1 of 7.*") or said
  L.check(not battles:find("{DONE}", 1, true), "the trainers' lines without their terminator")
  L.check((game.save.cartBattlePoints or 0) == 1 + 2 + 2 + 3 + 3 + 4 + 5 + 3,
    "the Tower's points and BP UP: 23 (%d)", game.save.cartBattlePoints or 0)
  L.check(count("PP_MAX") >= 1, "the PP Max")
  L.check(s.streak == 7 and s.record == 7, "a streak of 7 (%s)", tostring(s.streak))
  L.check(s.active == nil, "no challenge left")
  L.check(game.save.party[1].level == 100 and game.save.party[2].item == nil,
    "the party untouched (L%d, %s)", game.save.party[1].level, tostring(game.save.party[2].item))
  P.shot(game, "lobby")

  -- 2. Saved and ended, resumed, lost.
  Annex.state.panels = { "NOTHING" }
  saveAt = 1
  local bp = game.save.cartBattlePoints or 0
  battles = {}
  said = desk("the second challenge")
  s = arcade()
  L.check(s.active and s.active.where == "saved" and s.active.battle == 1, "saved and ended after one win")
  local disk = Save.load(game.save.version)
  L.check(disk and disk.gleamingArcade and disk.gleamingArcade.active and disk.gleamingArcade.active.where == "saved",
    "the saved challenge on disk")
  saveAt = nil
  Annex.state.foeLevel = function() return 100 end
  Annex.state.panels = { "HP_DOWN:player" }
  L.say("stand-in: the Arcade's foes at L100 (a loss), the roulette on HP DOWN for the player")
  game:continueGame(Save.load(game.save.version))
  L.U.wait(60)
  P.settle(game)
  lobby()
  said = desk("the resumed challenge")
  s = arcade()
  L.check(said:find("waiting", 1, true) ~= nil, "\"We've been waiting for you.\"")
  L.check(said:find("half HP", 1, true) ~= nil, "a new roll for the pending battle")
  L.check(s.active == nil and s.streak == 0, "lost: the streak back to 0 (%s)", tostring(s.streak))
  L.check((game.save.cartBattlePoints or 0) == bp + (s.lastPoints or 0) and (s.lastPoints or 0) >= 2,
    "the points so far paid at the loss (%s)", tostring(s.lastPoints))
  Annex.state.foeLevel, Annex.state.panels = nil, nil
  if chained then
    game.save.cartBattlePoints = pointsBefore + (game.save.cartBattlePoints or 0)
    L.say("chain: the run's %d points and this run's: %d", pointsBefore, game.save.cartBattlePoints)
  end
  L.pass((chained and "chain: " or "") .. "the Battle Arcade: seven panels over seven wins, saved and resumed with a new roll, a loss")
end
