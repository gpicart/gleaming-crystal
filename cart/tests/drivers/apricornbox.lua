-- The Apricorn Box from the bag (ui/ApricornBoxView.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/apricornbox.lua
--
-- The key item from the field pack: the screen opens over the pack on the
-- first Apricorn held, with the seven counts, the names and the balls; the
-- d-pad walks the cells; A does nothing; B goes back to the pack.  Shots of
-- the screen on three cells (one held, one empty, one full) go to SHOT_DIR.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local PackMenu = require("src.ui.gen2.PackMenu")

local function settle(game)
  L.waitFor("the world to settle", function()
    local w = game.world
    return game.phase == "play" and w and w.map and not game.stack:top() and not w:busy()
      and not (w.player and w.player.moving)
  end, 1200)
  L.U.wait(10)
end

return function(game)
  L.open("apricornbox")
  L.game = game
  L.U.wait(30)
  settle(game)
  local save = game.save
  local Items = require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime.Items")
  local id = Items.engineId("APRICORN_BOX")
  save.inventory = save.inventory or {}
  save.inventory[id] = 1
  save.polishedApricorns = { 0, 3, 0, 7, 99, 0, 5 }
  L.say("stand-in: the Apricorn Box put in the bag by hand, with 3 Blu, 7 Grn, 99 Wht and 5 Pnk")
  local pack = PackMenu.new(game, { pocket = "KEY_ITEM" })
  pack:rebuild()
  for i, row in ipairs(pack.rows or {}) do
    if row.id == id then pack.index = i end
  end
  game.stack:push(pack)
  L.U.wait(10)
  pack:useSelected()
  L.U.wait(20)
  local top = game.stack:top()
  L.check(top ~= pack and top.screenId == "GleamingApricornBox", "the box's screen is up over the pack")
  L.say("names: %s", table.concat(top.names, ", "))
  L.say("balls: %s", table.concat(top.balls, ", "))
  L.check(top.index == 2 and top.counts[5] == 99, "it opens on Blu, the first held, with the counts")
  L.check(top.names[3] == "Ylw Apricorn" and top.balls[3] == "Moon Ball", "Ylw makes Moon Balls")
  L.U.still(game, L.out .. "/apricornbox-1-blu.png")
  L.U.tap(game, "a"); L.U.wait(5)
  L.check(game.stack:top() == top and top.index == 2, "A does nothing")
  L.U.tap(game, "right"); L.U.wait(3)
  L.check(top.index == 3, "right: Ylw")
  L.U.still(game, L.out .. "/apricornbox-2-empty.png")
  L.U.tap(game, "left"); L.U.wait(3)
  L.U.tap(game, "left"); L.U.wait(3)
  L.U.tap(game, "down"); L.U.wait(3)
  L.check(top.index == 5, "down from Red: Wht")
  L.U.still(game, L.out .. "/apricornbox-3-full.png")
  L.U.tap(game, "b"); L.U.wait(10)
  L.check(game.stack:top() == pack, "B goes back to the pack")
  game.stack:pop()
  L.pass("the Apricorn Box from the bag")
end
