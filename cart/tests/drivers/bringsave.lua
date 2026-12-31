-- A 1.0 save brought into 1.2 from the main menu (docs/dev/
-- old-saves-plan.md, PR 2), on the saves of tests/fixtures/old_saves.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/bringsave.lua
--
--   1. No 1.2 save: the "1.0 save" row, the list, the question.
--   2. Whole save: its card on the main menu, CONTINUE, a SAVE, and the save
--      loaded again.
--   3. Only Pokemon: a new game in a slot of its own, with them in the PC;
--      the 1.2 save before it is still in its slot.
--   4. CONTINUE on a 1.0 save goes to its question.
--   5. The 1.0 files are byte for byte what they were.
-- The slots it makes are deleted at the end.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local SaveData = require("src.core.SaveData")
local Save = require("src.core.gen2.Save")
local Boxes = require("src.core.gen2.Boxes")
local FIXTURES = os.getenv("POLISHED_CART_DIR") .. "/../tests/fixtures/old_saves/"
local CART = "gleaming_crystal"

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

local function shot(game, label) L.U.still(game, L.out .. "/bringsave-" .. label .. ".png") end

local function settle(game)
  L.waitFor("the world to settle", function()
    local w = game.world
    return game.phase == "play" and w and w.map and not game.stack:top() and not w:busy()
      and not (w.player and w.player.moving)
  end, 1200)
  L.U.wait(10)
end

local function tap(game, ...)
  for _, key in ipairs({ ... }) do
    L.U.tap(game, key)
    L.U.wait(15)
  end
end

-- A fixture's bytes in a slot of the mod alone, or of the 1.0 cartridge.
local function plant(fixture, cart)
  local f = assert(io.open(FIXTURES .. fixture .. ".save", "rb"))
  local bytes = f:read("*a")
  f:close()
  local slot = cart and SaveData.createCartSlot(CART) or not cart and SaveData.createSlot("crystal")
  local dir = "saves/" .. (cart and "cart_" .. CART or "crystal")
  love.filesystem.createDirectory(dir)
  local path = dir .. "/" .. slot .. ".lua"
  assert(love.filesystem.write(path, bytes))
  return { slot = slot, path = path, bytes = bytes, cart = cart }
end

-- The team's and the boxes'; `count` has the two Day Cares' too.
local function monCount(save)
  local n = #save.party
  for _, box in pairs(save.boxes) do n = n + #box end
  return n
end

local function pickRow(game, value)
  local menu = game.stack:top()
  for i, item in ipairs(menu.list.items) do if item.value == value then menu.list.index = i end end
  L.U.wait(5)
  return menu
end

local function mainMenu(game)
  game:showMainMenu()
  L.U.wait(20)
  return game.stack:top()
end

local function whole(game, planted, slot)
  L.check(SaveData.activeSlot("crystal") == slot, "the empty slot in use is taken (%s)", slot)
  local view = game.stack:top()
  L.check(view.answer ~= nil, "the answer")
  L.say("%s / %s", view.answer.title, view.answer.detail)
  shot(game, "4-brought")
  tap(game, "a")
  L.check(game.stack:top().hasSave, "the main menu has the save")
  tap(game, "a")
  settle(game)
  local save = game.save
  L.say("on %s, %d Pokemon, stamp v%s", game.world.map.id, monCount(save), tostring(save.gleamingCart.v))
  L.check(monCount(save) == planted.own, "every Pokemon came (%d)", planted.own)
  L.check(game:writeSave(), "SAVE writes it")
  tap(game, "down", "down")
  mainMenu(game)
  tap(game, "a")
  if game.stack:top() then tap(game, "b") end
  settle(game)
  L.check(monCount(game.save) == planted.own and game.save.gleamingCart.v == 2, "loaded again")
end

local function onlyPokemon(game, planted, before)
  local kept = SaveData.readSlotSource("crystal", before)
  mainMenu(game)
  shot(game, "5-row-with-card")
  pickRow(game, "old_saves")
  tap(game, "a", "a", "down")
  shot(game, "6-only-pokemon")
  tap(game, "a")
  L.check(SaveData.activeSlot("crystal") == before, "the slot in use does not change yet")
  L.check(game.stack:top() ~= nil and game.phase == "boot", "the opening is on")
  L.check(#game.save.party == 0 and monCount(game.save) == planted.count, "%d wait in the PC", planted.count)
  L.check(next(game.save.player.badges or {}) == nil, "no badges")
  game.stack:clear()
  game:startWorld()
  settle(game)
  L.check(Boxes.withdraw(game.save, 1, 1), "one comes out of the box")
  L.check(#game.save.party == 1, "into the team")
  L.say("%s at level %s, %s HP", game.save.party[1].species, tostring(game.save.party[1].level),
    tostring(game.save.party[1].hp))
  L.check(game:writeSave(), "SAVE writes the new game")
  local slot = SaveData.activeSlot("crystal")
  L.check(slot ~= before, "in a slot of its own (%s)", tostring(slot))
  L.check(game:writeSave() and SaveData.activeSlot("crystal") == slot, "and the next SAVE stays there")
  local again = Save.load(nil, game.data)
  L.check(again and monCount(again) == planted.count, "loaded again")
  local other = SaveData.readSlotSource("crystal", before)
  L.check(other == kept, "the save brought before is still in its slot")
  return slot
end

return function(game)
  L.open("bringsave")
  L.game = game
  L.U.wait(30)
  local OldSaves = runtimeModule("runtime.OldSaves")
  local SaveUpgrade = runtimeModule("runtime.SaveUpgrade")
  local activeBefore = SaveData.activeSlot("crystal")
  local alone, cart = plant("phase32-house", false), plant("phase32-red", true)
  local slot = SaveData.createSlot("crystal")
  SaveData.setActiveSlot("crystal", slot)
  local t0 = love.timer.getTime()
  local found = OldSaves.find()
  L.say("found %d in %.0f ms", #found, (love.timer.getTime() - t0) * 1000)
  for _, entry in ipairs(found) do
    local planted = entry.cart and cart or alone
    if entry.slot == planted.slot then
      planted.count, planted.own = #SaveUpgrade.pokemon(entry.save), monCount(entry.save)
    end
  end
  L.check(alone.count and cart.count, "both are found")

  mainMenu(game)
  pickRow(game, "old_saves")
  shot(game, "1-row")
  tap(game, "a")
  shot(game, "2-list")
  tap(game, "a")
  shot(game, "3-question")
  tap(game, "b", "a", "a")
  whole(game, alone, slot)
  local newSlot = onlyPokemon(game, alone, slot)

  SaveData.setActiveSlot("crystal", alone.slot)
  local menu = mainMenu(game)
  L.check(menu.list.items[1].value == "continue", "the 1.0 save's card")
  tap(game, "a")
  local view = game.stack:top()
  L.check(view.screenId == "GleamingOldSaves" and view.picking, "CONTINUE goes to its question")
  shot(game, "7-continue")
  tap(game, "b")
  L.check(game.stack:top() == menu, "B is back on the menu")

  for _, planted in ipairs({ alone, cart }) do
    L.check(love.filesystem.read(planted.path) == planted.bytes, "%s is as it was", planted.path)
  end
  for _, id in ipairs({ alone.slot, slot, newSlot }) do SaveData.deleteSlot("crystal", id) end
  SaveData.deleteCartSlot(CART, cart.slot)
  if activeBefore then SaveData.setActiveSlot("crystal", activeBefore) end
  L.pass("a 1.0 save brought both ways")
end
