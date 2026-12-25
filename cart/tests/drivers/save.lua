-- The save screen and the main menu (docs/dev/moment-screens-plan.md,
-- PR 1).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/save.lua
--
-- SAVE from the START menu over Goldenrod City with a party of six (an egg
-- among them): the file card, one question, Cancel lit with right, Save;
-- "Saving...", then the green "Saved" pill, and no "overwrite?" question
-- although a file exists.  The main menu: the card lit with "A Play", New
-- Game lit, one press continues to where SAVE was.  Then the menu with no
-- save: no card, New Game lit; and a 1.x save, which is refused with a
-- notice.  Captures go to SHOT_DIR.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Save = require("src.core.gen2.Save")
local SaveMenu = require("src.ui.gen2.SaveMenu")
local MainMenu = require("src.ui.gen2.MainMenu")
local Screens = require("src.ui.Screens")
local PhoneMenu = require("mods.gleaming_crystal.runtime.ui.PhoneMenu")

local function shot(game, label) L.U.still(game, L.out .. "/save-" .. label .. ".png") end

local function settle(game)
  L.waitFor("the world to settle", function()
    local w = game.world
    return game.phase == "play" and w and w.map and not game.stack:top() and not w:busy()
      and not (w.player and w.player.moving)
  end, 1200)
  L.U.wait(10)
end

return function(game)
  L.open("save")
  L.game = game
  L.U.wait(30)
  settle(game)

  -- A party of six with an egg, in Goldenrod.
  local party = {}
  for _, s in ipairs({ { "QUILAVA", 36 }, { "NOCTOWL", 34 }, { "AMPHAROS", 35 }, { "UMBREON", 33 },
    { "HERACROSS", 34 } }) do
    party[#party + 1] = Mon.new(game.data, s[1], s[2])
  end
  local egg = Mon.new(game.data, "TOGEPI", 1)
  egg.isEgg = true
  party[#party + 1] = egg
  game.save.party = party
  game.world:warpToMapId("GOLDENROD_CITY", 15, 20, "down")
  settle(game)
  L.check(game:writeSave(), "a file on disk first")

  -- 1. SAVE, from the START menu as a player does: the phone stays on the
  -- stack under the save screen but draws nothing (no clock or cursor
  -- between the cards).
  game:openStartMenu()
  L.U.wait(10)
  local phone = game.stack:top()
  L.check(phone and phone.isPhoneMenu, "START opens the phone")
  game:openStartMenuItem("save")
  L.U.wait(5)
  local menu = game.stack:top()
  L.check(getmetatable(menu) == SaveMenu, "the save screen")
  L.check(game.stack.states[#game.stack.states - 1] == phone, "the phone right under it")
  L.check(PhoneMenu.coveredBySave(phone), "the phone hidden under the save screen")
  L.check(menu.existed == false, "told no file exists (one question)")
  L.waitFor("the question", function() return menu:yesNoVisible() end, 300)
  L.check(menu.cartFileView and menu.cartFileView.place == "Goldenrod City", "the place on the card (%s)",
    tostring(menu.cartFileView and menu.cartFileView.place))
  L.check(menu.cartFileView and #menu.cartFileView.party == 6, "six minis")
  shot(game, "1-question")
  L.U.tap(game, "right") L.U.wait(4)
  L.check(menu.choice == 2, "right lights Cancel")
  shot(game, "2-cancel")
  L.U.tap(game, "left") L.U.wait(4)
  L.U.tap(game, "a")
  L.U.wait(4)
  L.check(menu.phase == "saving", "A saves at once (%s)", tostring(menu.phase))
  shot(game, "3-saving")
  L.waitFor("the saved message",
    function() return menu.phase == "done" and not require("src.ui.gen2.Typer").typing(menu) end,
    600)
  L.check(menu.saved == true, "written")
  shot(game, "4-saved")
  -- Done closes the save screen and the START menu together.
  L.waitFor("the screen to close", function() return game.stack:top() == nil end, 600)

  -- 2. The main menu.
  local savedMap = game.world.map.id
  game:showMainMenu()
  L.U.wait(20)
  local title = game.stack:top()
  L.check(getmetatable(title) == MainMenu, "the main menu")
  L.check(title.list.items[title.list.index].value == "continue", "Continue lit")
  shot(game, "5-menu")
  L.U.tap(game, "down") L.U.wait(4)
  shot(game, "6-menu-new-game")
  L.U.tap(game, "right") L.U.wait(4)
  L.check(title.list.items[title.list.index].value == "option", "right to Options")
  L.U.tap(game, "up") L.U.wait(4)
  L.U.tap(game, "up") L.U.wait(4)
  L.check(title.list.items[title.list.index].value == "continue", "back on the card")
  L.U.tap(game, "a")
  L.U.wait(60)
  settle(game)
  L.check(game.world.map.id == savedMap, "one press continues where SAVE was (%s)", tostring(game.world.map.id))

  -- 3. No save.
  game.stack:clear()
  Screens.push(game, "Gen2MainMenu", { hasSave = false })
  L.U.wait(20)
  local fresh = game.stack:top()
  L.check(fresh.list.items[fresh.list.index].value == "new", "no save: New Game lit")
  shot(game, "7-menu-no-save")
  game.stack:clear()
  local onDisk = Save.load()
  L.check(onDisk and onDisk.position and onDisk.position.map == savedMap, "the file on disk is the one saved")

  -- 4. A save of Gleaming 1.x: the notice, the menu again, the file untouched.
  onDisk.gleamingCart = { v = 1 }
  L.check(Save.save(onDisk), "a 1.x save on disk")
  game:showMainMenu()
  L.U.wait(20)
  local old = game.stack:top()
  L.check(getmetatable(old) == MainMenu, "the main menu over a 1.x save")
  L.U.tap(game, "a")
  L.U.wait(30)
  local notice = game.stack:top()
  L.check(notice and notice.screenId == "GleamingAsk" and notice.notice, "a notice, not the game")
  shot(game, "8-old-save")
  L.U.tap(game, "a")
  L.U.wait(10)
  L.check(game.stack:top() == old, "back on the menu")
  local after = Save.load()
  L.check(after and after.gleamingCart and after.gleamingCart.v == 1, "the 1.x save is as it was")

  L.pass("the save screen and the main menu")
end
