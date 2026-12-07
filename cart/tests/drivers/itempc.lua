-- The item PC's Withdraw and Toss as the bag's cards
-- (docs/dev/last-screens-plan.md, PR 2).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/itempc.lua
--
-- Five stacks put in the PC by hand; the item PC opened over the field.
-- Withdraw: the cards, the cursor walking past the fourth (the engine's
-- scroll), the quantity box over the cards, one Potion withdrawn into the
-- bag.  Toss: the red tag, B back to the menu.  Captures go to SHOT_DIR.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local ItemPcMenu = require("src.ui.gen2.ItemPcMenu")

local function settle(game)
  L.waitFor("the world to settle", function()
    local w = game.world
    return game.phase == "play" and w and w.map and not game.stack:top() and not w:busy()
      and not (w.player and w.player.moving)
  end, 1200)
  L.U.wait(10)
end

local function shot(game, label) L.U.still(game, L.out .. "/itempc-" .. label .. ".png") end

local function pick(game, pc, id)
  for i, e in ipairs(pc.entries) do
    if e.id == id then
      pc.index = i
      L.U.tap(game, "a")
      L.U.wait(10)
      return true
    end
  end
  return false
end

return function(game)
  L.open("itempc")
  L.game = game
  L.U.wait(30)
  settle(game)
  local save = game.save
  save.pcItems = { POTION = 5, GREAT_BALL = 12, RARE_CANDY = 2, NUGGET = 1, REVIVE = 3 }
  save.inventory = save.inventory or {}
  local potions = save.inventory.POTION or 0
  L.say("stand-in: five stacks put in the PC by hand")
  local pc = ItemPcMenu.new(game, {})
  game.stack:push(pc)
  L.U.wait(10)
  -- The PC's menus in Polished's case, not Crystal's capitals (gpicart,
  -- 2026-11-18): every row of <PLAYER>'s PC and of the whose-PC menu.
  local RomText = require("src.core.RomText")
  for _, e in ipairs(pc.entries) do
    if e.romLabel then
      local text = RomText(game.data, e.romLabel)
      L.check(text:find("%l") ~= nil, "%s reads %q", e.romLabel, text)
    end
  end
  local center = require("src.ui.gen2.CenterPcMenu").new(game, {})
  for _, e in ipairs(center.entries or {}) do
    L.check(tostring(e.label):find("%l") ~= nil, "the whose-PC row %s reads %q", e.id, tostring(e.label))
  end
  shot(game, "0-menu")
  L.check(pick(game, pc, "withdraw") and pc.phase == "withdraw", "Withdraw")
  L.check(#pc.rows == 5, "five stacks (%d)", #pc.rows)
  shot(game, "1-withdraw")
  for _ = 1, 4 do L.U.tap(game, "down"); L.U.wait(3) end
  L.check(pc.listIndex == 5 and pc.scroll == 1, "the fifth stack scrolls one row (scroll %d)", pc.scroll)
  shot(game, "2-scrolled")
  for _ = 1, 6 do
    if (pc.rows[pc.listIndex] or {}).id == "POTION" then break end
    L.U.tap(game, "up"); L.U.wait(3)
  end
  L.check((pc.rows[pc.listIndex] or {}).id == "POTION", "on the Potions")
  L.U.tap(game, "a"); L.U.wait(10)
  L.waitFor("the quantity", function() return pc.qtyState ~= nil and not require("src.ui.gen2.Typer").typing(pc) end,
    300)
  shot(game, "3-how-many")
  L.U.tap(game, "a"); L.U.wait(10)
  for _ = 1, 40 do
    if pc.phase == "withdraw" and not pc.message and not pc.qtyState then break end
    L.U.tap(game, "a"); L.U.wait(6)
  end
  L.check((save.inventory.POTION or 0) == potions + 1 and save.pcItems.POTION == 4,
    "one Potion withdrawn (%s in the PC)", tostring(save.pcItems.POTION))
  L.U.tap(game, "b"); L.U.wait(6)
  L.check(pc.phase == "menu", "B: back to the menu")
  L.check(pick(game, pc, "toss") and pc.phase == "toss", "Toss")
  shot(game, "4-toss")
  L.U.tap(game, "b"); L.U.wait(6)
  L.check(pc.phase == "menu", "B: back to the menu")
  L.U.tap(game, "b"); L.U.wait(10)
  L.pass("the item PC's Withdraw and Toss as cards")
end
