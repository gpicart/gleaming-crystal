-- Phase 21, PR 5: the Underground market in the running game
-- (docs/dev/phase21-plan.md, cart/runtime/UndergroundMarket.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/market.lua
--
--   1. The seller in Goldenrod's Underground, before the Radio Tower is
--      cleared: his stall is closed.
--   2. After: the bargain flow with his lines and today's five rows, a row
--      bought (the money, the bag), the row sold out, the Underground's own
--      bargain flags untouched; a second visit keeps it sold out.
--   3. The next day draws five rows again and nothing is sold out.
--
-- Stand-ins, all logged: the warp, the money, the Radio Tower's event, the
-- purchase made through the menu's own calls, the day.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("market")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local Market = cartModule(game, "UndergroundMarket")
  local Items = cartModule(game, "Items")

  -- ------------------------------------------------ 1: closed
  world.events:set(Market.EVENT_CLEARED_RADIO_TOWER, false)
  world:warpToMapId(Market.NPC.map, Market.NPC.x + 1, Market.NPC.y, "left")
  L.U.wait(90)
  L.check(world.map.id == Market.NPC.map, "in the Underground (%s)", tostring(world.map.id))
  local pages = W.talkTo(game, "left", "the seller", L.out .. "/market-1-closed.png")
  L.say("closed: %s", table.concat(pages, " | "))
  L.check(Market.state.last == "closed" and table.concat(pages, " "):find("Rockets", 1, true),
    "closed before the Radio Tower is cleared")

  -- ------------------------------------------------ 2: open
  world.events:set(Market.EVENT_CLEARED_RADIO_TOWER, true)
  save.player.money = 99999
  save.bargainShop = nil
  L.say("stand-in: the Radio Tower cleared, ¥99,999")
  W.step(game, "left", true)
  L.U.tap(game, "a")
  local menu
  L.waitFor("the market's shop", function()
    local top = game.stack:top()
    if top and top.cartMarket then menu = top return true end
    if W.waiting(game.world) then L.U.tap(game, "a") end
  end, 900)
  L.check(menu and #menu.entries == Market.ROWS, "five rows (%d)", menu and #menu.entries or -1)
  for _, e in ipairs(menu.entries) do L.say("row: %s %s ¥%d%s", e.id, e.name, e.price, e.soldOut and " sold out" or "") end
  L.waitFor("the buy list", function()
    if menu.phase == "buy" then return true end
    L.U.tap(game, "a")
  end, 600)
  L.U.wait(20)
  L.U.shot(game, L.out .. "/market-2-list.png")
  local entry = menu.entries[1]
  local before = save.player.money
  local had = (save.inventory or {})[entry.id] or 0
  menu.index = 1
  menu.qtyItem, menu.qty = entry, 1
  menu:completePurchase(entry.price)
  L.say("stand-in: bought row 1 through the menu's purchase (%s)", entry.id)
  L.check(save.player.money == before - entry.price, "paid ¥%d (%d -> %d)", entry.price, before, save.player.money)
  L.check(((save.inventory or {})[entry.id] or 0) == had + 1, "%s in the bag", entry.id)
  L.check(entry.soldOut, "the row is sold out")
  L.check(save.bargainShop == nil or save.bargainShop[entry.id] == nil, "the Underground's bargain flags are untouched")
  L.check(save[Market.KEY].sold[entry.id] == true, "the market's record has it")
  L.U.wait(10)
  for _ = 1, 600 do
    if game.stack:top() ~= menu then break end
    if menu.phase == "buy" and not menu.message then menu:leaveBuy() end
    L.U.tap(game, "a"); L.U.wait(4)
  end
  L.check(game.stack:top() ~= menu, "the shop closed")
  W.talkThrough(game, "the seller's end", 600)

  W.step(game, "left", true)
  L.U.tap(game, "a")
  menu = nil
  L.waitFor("the market again", function()
    local top = game.stack:top()
    if top and top.cartMarket then menu = top return true end
    if W.waiting(game.world) then L.U.tap(game, "a") end
  end, 900)
  L.check(menu.entries[1].id == entry.id and menu.entries[1].soldOut, "still sold out on a second visit")
  menu:quit()
  for _ = 1, 300 do
    if game.stack:top() ~= menu then break end
    L.U.tap(game, "a"); L.U.wait(4)
  end
  W.talkThrough(game, "the seller's end", 600)

  -- ------------------------------------------------ 3: the next day
  local day = require("src.core.gen2.BugContest").now().day
  local rows = Market.rowsFor(save, data, day + 1)
  L.check(#rows == Market.ROWS, "five rows tomorrow")
  local rec = Market.record(save, day + 1)
  L.check(next(rec.sold) == nil, "nothing sold out tomorrow")
  L.say("stand-in: tomorrow's record read (day %d)", day + 1)

  L.pass("the Underground market: closed before the Radio Tower, five rows, a row bought and sold out, the bargain flags untouched, the next day")
end
