-- Buena's prize counter (runtime/BlueCardMart.lua): RADIO_TOWER_2F's
-- receptionist at (12,7) opens MARTTYPE_BLUECARD for a player with the
-- Blue Card.  The balance in Blue Card points, the prizes' points, one
-- prize bought and paid, then the refusal with too few points.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/bluecardmart.lua
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "bluecardmart")

local function runtimeModule(name)
  local ok, m = pcall(require, "mods.gleaming_crystal.runtime." .. name)
  return ok and m or nil
end

return function(game)
  L.open("bluecardmart")
  L.U.wait(30)
  local save = game.save
  L.check(game.world and game.world.map, "the world is up")
  local Items = runtimeModule("Items")
  local BlueCardMart = runtimeModule("BlueCardMart")
  L.check(Items and BlueCardMart, "the cart's Items and Blue Card mart modules")
  if not (Items and BlueCardMart) then return L.fail("no modules") end
  local Bag = require("src.inventory.Bag")
  local card = Items.engineId("BLUE_CARD")
  L.check(card and Bag.add(save, card, 1, game.data), "stand-in: the Blue Card in the bag")
  BlueCardMart.setPoints(save, 10)
  L.say("stand-in: 10 Blue Card points")

  game.world:warpToMapId("RADIO_TOWER_2F", 13, 7, "left")
  P.settle(game)
  L.check(game.world.map.id == "RADIO_TOWER_2F", "in the 2F studio (%s)", game.world.map.id)
  local function top() local t = game.stack:top() return t and t.martType and t end
  game.world.player.facing = "left"
  L.U.tap(game, "a")
  local m
  for _ = 1, 300 do
    m = top()
    if m then break end
    if game.world.textbox then L.U.tap(game, "a") end
    L.U.wait(4)
  end
  L.check(m ~= nil, "the receptionist opens her prize counter")
  if not m then return L.fail("no mart") end
  L.check(m.martType == BlueCardMart.TYPE, "MARTTYPE_BLUECARD (%s)", tostring(m.martType))
  local function line(box) return box and table.concat((box.pages or {})[box.page] or {}, " ") or "" end
  L.say("intro: %s", line(m.message))
  L.check(line(m.message):find("saved points", 1, true) ~= nil, "Buena's intro (_BuenaAskWhichPrizeText)")
  for _ = 1, 300 do
    if m.phase == "buy" and not m.message then break end
    if m.message then L.U.tap(game, "a") end
    L.U.wait(4)
  end
  L.U.wait(20)
  P.shot(game, "list")
  L.check(m:money() == 10, "the balance is the Blue Card's points (%s)", tostring(m:money()))
  local entry = m:selected()
  L.check(entry and entry.id == Items.engineId("ULTRA_BALL") and entry.price == 2,
    "the first prize: an Ultra Ball for 2 points (%s %s)",
    tostring(entry and entry.id), tostring(entry and entry.price))
  local before = (save.inventory or {})[entry.id] or 0
  L.U.tap(game, "a")
  for _ = 1, 200 do
    if m.confirm and m:yesNoVisible() then break end
    if m.message then L.U.tap(game, "a") end
    L.U.wait(4)
  end
  L.check(m.phase ~= "buyQuantity", "no quantity asked")
  L.say("confirm: %s", line(m.confirm))
  L.check(line(m.confirm):find("Is that right", 1, true) ~= nil, "_BuenaIsThatRightText")
  P.shot(game, "confirm")
  L.U.tap(game, "a")
  for _ = 1, 300 do
    if m.phase == "buy" and not m.message and not m.confirm then break end
    if m.message or m.confirm then L.U.tap(game, "a") end
    L.U.wait(4)
  end
  L.check(((save.inventory or {})[entry.id] or 0) == before + 1, "the Ultra Ball in the bag")
  L.check(BlueCardMart.points(save) == 8, "paid 2 points (%d left)", BlueCardMart.points(save))

  BlueCardMart.setPoints(save, 1)
  L.say("stand-in: 1 point")
  L.U.tap(game, "a")
  local said
  for _ = 1, 200 do
    if m.message then said = line(m.message) break end
    if m.confirm and m:yesNoVisible() then L.U.tap(game, "a") end
    L.U.wait(4)
  end
  L.say("short: %s", tostring(said))
  L.check(said and said:find("enough points", 1, true), "_BuenaNotEnoughPointsText")
  L.check(BlueCardMart.points(save) == 1, "nothing paid")
  for _ = 1, 60 do
    if not top() then break end
    L.U.tap(game, "b")
    L.U.wait(8)
  end
  L.check(not top(), "the counter closes")
  L.pass("Buena's prize counter opens, sells for Blue Card points and refuses short")
end
