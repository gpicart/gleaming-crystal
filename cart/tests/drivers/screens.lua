-- Phase 7, PR 5: the set-aside screens and the bag
-- (docs/dev/phase7-plan.md; the bag redrawn by bag-plan.md, PR 2).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/screens.lua
--
-- 1. The bag: every pocket, with an item in each so the cards show their
--    icons; the bar's open tile moves with the pocket; no Cancel row; an
--    empty pocket.  Screenshots.
--
-- 2. The Type Chart from the key items: the cart's look-up
--    (last-screens-plan.md; its own driver is typechart.lua), then B back
--    to the pack.
--
-- Stand-ins, all logged: the bag's contents and the player's gender set by
-- hand.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local PackMenu = require("src.ui.gen2.PackMenu")

-- The grid (bag plan, PR 3): START > View, the cursor by cells and rows,
-- the pocket at a row's end, SELECT's move, and back to the cards.
local function gridView(game, save, pack)
  local function view(label)
    L.U.tap(game, "start"); L.U.wait(6)
    local rows = pack.submenu and pack.submenu.rows or {}
    local at
    for i, r in ipairs(rows) do if r == "View" then at = i end end
    L.check(at ~= nil, "START's menu has View (%s)", table.concat(rows, ","))
    for _ = 2, at or 1 do L.U.tap(game, "down"); L.U.wait(3) end
    L.U.tap(game, "a"); L.U.wait(6)
    L.check(save.gleamingBagView == label, "View: %s (%s)", label, tostring(save.gleamingBagView))
  end
  view("grid")
  local n = #pack.rows
  L.say("the held pocket in the grid: %d items, cursor %d, scroll %d", n, pack.index, pack.scroll)
  pack.index = 1; pack:ensureVisible()
  L.U.tap(game, "right"); L.U.wait(3)
  L.check(pack.index == 2 and pack:pocket().id == "HELD", "right: the next cell")
  L.U.tap(game, "down"); L.U.wait(3)
  L.check(pack.index == 8, "down: a row (%d)", pack.index)
  for _ = 1, 2 do L.U.tap(game, "down"); L.U.wait(3) end
  L.check(pack.scroll == 6 and pack.index == 20, "down past the third row scrolls a row (index %d, scroll %d)",
    pack.index, pack.scroll)
  L.U.shot(game, L.out .. "/screens-grid-scrolled.png")
  pack.index = 5; pack:ensureVisible()
  L.U.tap(game, "select"); L.U.wait(5)
  L.U.tap(game, "right"); L.U.wait(3)
  L.U.tap(game, "right"); L.U.wait(3)
  L.check(pack.switching == 5 and pack.index == 6 and pack:pocket().id == "HELD",
    "moving: right stops at the row's end, the pocket stays (%d)", pack.index)
  L.U.shot(game, L.out .. "/screens-grid-moving.png")
  L.U.tap(game, "b"); L.U.wait(5)
  L.U.shot(game, L.out .. "/screens-grid.png")
  L.U.tap(game, "right"); L.U.wait(8)
  L.check(pack:pocket().id == "MEDICINE", "right at the row's end: the next pocket (%s)", pack:pocket().id)
  L.U.shot(game, L.out .. "/screens-grid-medicine.png")
  L.U.tap(game, "left"); L.U.wait(8)
  L.check(pack:pocket().id == "HELD", "left on the first column: back")
  view("cards")
  L.check(pack.index >= 1 and pack.index <= #pack.rows, "the cards keep a row")
end

local function longPocket(game, save)
  -- A long pocket: the scroll, the arrows, the submenu, a message.
  local filled = {}
  for id, def in pairs(game.data.items) do
    if type(def) == "table" and def.pocket == "HELD" and not save.inventory[id] and #filled < 24 then
      filled[#filled + 1] = id
      save.inventory[id] = 1
    end
  end
  local long = PackMenu.new(game, { pocket = "HELD", onClose = function() game.stack:pop() end })
  game.stack:push(long)
  L.U.wait(5)
  for _ = 1, 7 do L.U.tap(game, "down"); L.U.wait(3) end
  L.check(long.index == 8 and long.scroll == 3, "down scrolls the cards (row %d, scroll %d)", long.index, long.scroll)
  L.U.shot(game, L.out .. "/screens-pack-scrolled.png")
  L.U.tap(game, "a"); L.U.wait(5)
  L.check(long.submenu ~= nil, "A opens the item's submenu")
  L.U.shot(game, L.out .. "/screens-pack-submenu.png")
  L.U.tap(game, "b"); L.U.wait(5)
  L.U.tap(game, "select"); L.U.wait(5)
  L.check(long.switching and long.message, "SELECT asks where to move the item")
  L.U.tap(game, "up"); L.U.wait(3)
  L.U.shot(game, L.out .. "/screens-pack-moving.png")
  L.U.tap(game, "b"); L.U.wait(5)
  gridView(game, save, long)
  L.U.tap(game, "b"); L.U.wait(10)
  L.check(game.stack:top() ~= long, "B closes the bag")
  for _, id in ipairs(filled) do save.inventory[id] = nil end
end

return function(game)
  L.open("screens")
  L.U.wait(30)
  local world, save = game.world, game.save
  L.check(world and world.map, "the world is up")
  local Pack
  for name, mod in pairs(package.loaded) do
    if type(name) == "string" and name:find("ui%.Pack$") then Pack = mod end
  end
  L.check(Pack ~= nil, "the cart's pack module is loaded")

  save.inventory = save.inventory or {}
  for _, id in ipairs({ "REPEL", "LEFTOVERS", "POTION", "GREAT_BALL", "TM_DIG", "BERRY", "BICYCLE" }) do
    save.inventory[id] = (save.inventory[id] or 0) + 1
  end
  L.say("stand-in: a Repel, the Leftovers, a Potion, a Great Ball, TM Dig, an Oran Berry and the Bicycle in the bag")

  for _, pocket in ipairs({ "ITEM", "HELD", "MEDICINE", "BALL", "TM_HM", "BERRIES", "KEY_ITEM" }) do
    local pack = PackMenu.new(game, { pocket = pocket })
    pack:rebuild()
    L.check(pack:pocket().id == pocket, "the pack opens on %s", pocket)
    L.check(pack:total() == #pack.rows and not pack:isCancel(), "%s: no Cancel row (%d rows, total %d)",
      pocket, #pack.rows, pack:total())
    game.stack:push(pack)
    L.U.wait(20)
    L.U.shot(game, ("%s/screens-pack-%s.png"):format(L.out, pocket:lower()))
    game.stack:pop()
    L.U.wait(5)
  end
  longPocket(game, save)
  local kept = save.inventory.LEFTOVERS
  save.inventory.LEFTOVERS = nil
  local empty = PackMenu.new(game, { pocket = "HELD" })
  L.check(#empty.rows == 0 and empty:total() == 1 and empty.index == 1, "an empty pocket keeps a cursor")
  game.stack:push(empty)
  L.U.wait(10)
  L.U.shot(game, L.out .. "/screens-pack-empty.png")
  L.U.tap(game, "a"); L.U.wait(5)
  L.check(game.stack:top() == empty and not empty.submenu, "A on an empty pocket does nothing")
  game.stack:pop()
  save.inventory.LEFTOVERS = kept
  -- 2. The Type Chart, from the key items.
  save.inventory.TYPE_CHART = 1
  local pack = PackMenu.new(game, { pocket = "KEY_ITEM" })
  pack:rebuild()
  for i, row in ipairs(pack.rows or {}) do
    if row.id == "TYPE_CHART" then pack.index = i end
  end
  L.check((pack.rows[pack.index] or {}).id == "TYPE_CHART", "the Type Chart is in the key items")
  game.stack:push(pack)
  L.U.wait(10)
  pack:useSelected()
  L.U.wait(20)
  local top = game.stack:top()
  L.check(top ~= pack and top.chart ~= nil, "the Type Chart's look-up is up")
  L.U.shot(game, L.out .. "/screens-type-chart.png")
  L.U.tap(game, "b")
  L.U.wait(10)
  L.check(game.stack:top() == pack, "B goes back to the pack")
  game.stack:pop()

  L.check(Pack.total({ rows = {} }) == 1 and Pack.total({ rows = { 1, 2 } }) == 2, "the bag's total")
  L.pass("the bag's pockets and the Type Chart")
end
