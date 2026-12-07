-- Phase 19, PR 2: the autosave and the boss retry in the running game
-- (docs/dev/phase19-plan.md, scenes 4 and 5).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/autosave.lua
--
--   4. The autosave: a SAVE, then three map changes without one; the slot's
--      file is untouched; at the title CONTINUE asks about the newer
--      autosave: YES stands on the third map, NO where SAVE was.
--   5. The retry: a lost battle against Falkner with RETRY BOSSES on shows
--      the retry card (ui/RetryCard.lua; B does nothing, down lights Give
--      up); Try again is back on the same tile with the same money and
--      party; with RETRY BOSSES off the loss whites out and costs money.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Save = require("src.core.gen2.Save")
local MainMenu = require("src.ui.gen2.MainMenu")

local function shot(game, label) L.U.still(game, L.out .. "/autosave-" .. label .. ".png") end

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

local function settle(game)
  L.waitFor("the world to settle", function()
    local w = game.world
    return game.phase == "play" and w and w.map and not game.stack:top() and not w:busy()
      and not (w.player and w.player.moving)
  end, 1200)
  L.U.wait(10)
end

local function asked(game)
  local top = game.stack:top()
  return top and top.screenId == "GleamingAsk" and top or nil
end

local function retryCard(game)
  local top = game.stack:top()
  return top and top.screenId == "GleamingRetry" and top or nil
end

-- The title: one A on Continue (the moment screens' main menu asks about
-- the autosave on that press).
local function continueFromTitle(game)
  game:showMainMenu()
  L.U.wait(20)
  local menu = game.stack:top()
  L.check(getmetatable(menu) == MainMenu, "the main menu")
  L.check(menu.cartNewer == true, "the menu's line: a newer autosave")
  L.U.tap(game, "a")
  L.U.wait(10)
  return menu
end

return function(game)
  L.open("autosave")
  L.game = game
  L.U.wait(30)
  local Options = runtimeModule("runtime.Options")
  local Autosave = runtimeModule("runtime.Autosave")
  L.check(Options and Autosave, "the cart's modules are loaded")
  L.check(Options.get(game.save, "autosave") == true, "AUTOSAVE on by default")
  L.check(Options.get(game.save, "retryBosses") == false, "RETRY BOSSES off by default")
  settle(game)

  -- ------------------------------------------------ 4. the autosave
  local wrote = game:writeSave()
  L.check(wrote, "SAVE writes the slot")
  local onDisk = Save.load()
  local savedAt = onDisk and onDisk.meta and onDisk.meta.savedAt
  local savedMap = onDisk and onDisk.position and onDisk.position.map
  L.say("the slot: %s at %s", tostring(savedMap), tostring(savedAt))
  L.U.wait(200)
  -- The gap between autosaves (M8) is off for these checks, and checked by
  -- tests/polished_cart_autosave_test.lua.
  local gap = Autosave.GAP
  Autosave.GAP = 0
  local before = Autosave.state.writes
  local stops = { { "NEW_BARK_TOWN", 13, 6 }, { "ROUTE_29", 50, 8 }, { "CHERRYGROVE_CITY", 30, 8 } }
  for _, s in ipairs(stops) do
    game.world:warpToMapId(s[1], s[2], s[3], "down")
    settle(game)
    L.U.wait(60)
  end
  L.check(Autosave.state.writes - before >= 3, "three map changes, three autosaves (%d)",
    Autosave.state.writes - before)
  L.check(Autosave.state.last and Autosave.state.last.map == "CHERRYGROVE_CITY", "the last on Cherrygrove (%s)",
    tostring(Autosave.state.last and Autosave.state.last.map))
  local again = Save.load()
  L.check(again and again.meta and again.meta.savedAt == savedAt and again.position.map == savedMap,
    "the slot's file is untouched")
  -- START opened and closed back to the overworld: no autosave is armed or
  -- taken (gpicart, 2026-11-24: only maps and battles autosave).
  local menuBefore, skippedBefore = Autosave.state.writes, Autosave.state.skipped
  L.U.tap(game, "start") L.U.wait(20)
  local opened = game.stack:top() ~= nil
  L.U.tap(game, "b") L.U.wait(60)
  L.check(opened and game.stack:top() == nil and Autosave.state.writes == menuBefore
    and Autosave.state.skipped == skippedBefore and Autosave.state.armed == nil,
    "START opened and closed: no autosave (%d written, %d skipped)",
    Autosave.state.writes - menuBefore, Autosave.state.skipped - skippedBefore)
  -- What one costs (phase 38's M8): a snapshot, its fingerprint and the write.
  do
    local t0 = love.timer.getTime()
    local n = 0
    for i = 1, 10 do
      game.save.money = (tonumber(game.save.money) or 0) + i
      if Autosave.write(game) then n = n + 1 end
    end
    local ms = (love.timer.getTime() - t0) * 1000 / 10
    L.say("autosave cost: %.1f ms a write (%d of 10 written)", ms, n)
    t0 = love.timer.getTime()
    for _ = 1, 10 do Autosave.write(game) end
    L.say("autosave cost: %.1f ms an unchanged moment (not written)", (love.timer.getTime() - t0) * 1000 / 10)
  end
  Autosave.GAP = gap

  -- CONTINUE: the question; YES loads the autosave.
  continueFromTitle(game)
  local ask = asked(game)
  L.check(ask ~= nil, "CONTINUE asks about the newer autosave")
  L.say("the question: %s", tostring(ask and ask.text))
  shot(game, "4-question")
  L.U.wait(25)
  L.U.tap(game, "a")
  L.U.wait(60)
  settle(game)
  L.check(game.world.map.id == "CHERRYGROVE_CITY", "YES: on Cherrygrove (%s)", tostring(game.world.map.id))

  -- NO loads the save.
  continueFromTitle(game)
  L.check(asked(game) ~= nil, "asked again (the autosave is still newer)")
  L.U.wait(25)
  L.U.tap(game, "b")
  L.U.wait(60)
  settle(game)
  L.check(game.world.map.id == savedMap, "NO: where SAVE was (%s)", tostring(game.world.map.id))

  -- AUTOSAVE off: nothing written.
  Options.set(game.save, "autosave", false)
  before = Autosave.state.writes
  game.world:warpToMapId("NEW_BARK_TOWN", 13, 6, "down")
  settle(game)
  L.U.wait(30)
  L.check(Autosave.state.writes == before, "AUTOSAVE off: no autosave")
  Options.set(game.save, "autosave", true)

  -- ------------------------------------------------ 5. the retry
  local data, save = game.data, game.save
  game.world:warpToMapId("ROUTE_29", 50, 8, "down")
  settle(game)
  local weak = Mon.new(data, "SENTRET", 2)
  weak.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  weak.item = nil
  weak.hp = 3
  save.party = { weak }
  save.player.money = 5000
  Options.set(save, "retryBosses", true)
  local world = game.world
  local x, y = world.player.cellX, world.player.cellY
  L.U.wait(20)

  local function loseTo(_leader)
    settle(game)
    local trainer = world:trainerParty(4, 1)
    L.check(trainer ~= nil, "Falkner's party")
    world:startScriptedBattle(trainer, nil, function() end)
    local screen
    L.waitFor("the battle", function()
      local top = game.stack:top()
      if top and top.battle then screen = top return true end
    end, 600)
    for _ = 1, 6000 do
      if asked(game) or retryCard(game) or game.stack:top() ~= screen then break end
      if screen.phase == "moves" then screen.moveIndex = 1 end
      L.U.tap(game, "a")
      L.U.wait(3)
    end
    return screen
  end

  local first = loseTo()
  do
    local Retry = runtimeModule("runtime.Retry")
    local top = game.stack:top()
    L.say("after the loss: top %s, outcome %s, point on %s, phase %s", tostring(top and (top.screenId or top.phase)),
      tostring(first.battle and first.battle.outcome), tostring(Retry.state.pointMap), tostring(first.phase))
  end
  local card5 = retryCard(game)
  L.check(card5 ~= nil, "a lost boss battle shows the retry card (last-screens-plan.md)")
  local c = card5 and card5.card or {}
  L.say("the card: %s, %s, at %s, %d left, out %s %s/%s, pic %s", tostring(c.name), tostring(c.class),
    tostring(c.place), c.left or -1, tostring(c.active and c.active.name), tostring(c.active and c.active.hp),
    tostring(c.active and c.active.max), tostring(card5 and card5.pic ~= nil))
  L.check(c.name ~= "" and c.class ~= "" and (c.left or 0) >= 1 and c.active ~= nil, "the boss, what they had left")
  L.check(card5 and card5.pic ~= nil, "the boss's picture")
  L.check(card5 and card5.index == 1, "the cursor on Try again")
  L.U.wait(25)
  shot(game, "5-retry-card")
  L.U.tap(game, "b"); L.U.wait(5)
  L.check(retryCard(game) == card5, "B does nothing")
  L.U.tap(game, "down"); L.U.wait(5)
  L.check(card5.index == 2, "down: Give up")
  shot(game, "5-retry-give-up")
  L.U.tap(game, "up"); L.U.wait(5)
  L.U.tap(game, "a")
  L.U.wait(60)
  settle(game)
  world = game.world
  save = game.save
  L.check(world.map.id == "ROUTE_29" and world.player.cellX == x and world.player.cellY == y,
    "YES: back on the same tile (%s %d,%d)", world.map.id, world.player.cellX, world.player.cellY)
  L.check(save.player.money == 5000, "no money lost (%d)", save.player.money)
  L.check(save.party[1] and save.party[1].hp == 3, "the party as before the battle (HP %s)",
    tostring(save.party[1] and save.party[1].hp))

  -- Off: Polished's whiteout.
  Options.set(save, "retryBosses", false)
  L.U.wait(20)
  loseTo()
  L.check(asked(game) == nil and retryCard(game) == nil, "off: no question")
  settle(game)
  world, save = game.world, game.save
  L.check(world.map.id ~= "ROUTE_29", "off: whited out (%s)", world.map.id)
  L.check(save.player.money < 5000, "off: the loss cost money (%d)", save.player.money)

  L.pass("the autosave apart from the save, the CONTINUE question, the boss retry")
end
