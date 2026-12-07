-- Phase 7, PR 5b2: the Wing Case and the wings from the Headbutt trees
-- (docs/dev/phase7-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/wings.lua
--
-- 1. The Wing Case from the key items, on a Cyndaquil with 250 HP EVs: the
--    wing menu, a wing with none ("You don't have any."), three Health
--    Wings asked, two applied (CheckEVCap's 252), the yes/no, "rose".
--    Screenshots to compare with the ROM's (PyBoy, the same counts).
-- 2. A Headbutt tree in Ilex Forest with no mon: a wing roll pinned to five
--    Muscle Wings, the found line with the wing's icon; the roll without the
--    case, and on a map with no tree set, gives nothing.
--
-- Stand-ins, all logged: the party, the bag, the wings and the rolls set by
-- hand.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local PackMenu = require("src.ui.gen2.PackMenu")

return function(game)
  L.open("wings")
  L.U.wait(30)
  local world, save, data = game.world, game.save, game.data
  L.check(world and world.map, "the world is up")
  local WingCase
  for name, mod in pairs(package.loaded) do
    if type(name) == "string" and name:find("runtime%.WingCase$") then WingCase = mod end
  end
  L.check(WingCase and WingCase.state, "the cart's Wing Case is on")

  local mon = Mon.new(data, "CYNDAQUIL", 12)
  mon.moves = { { id = "HEADBUTT", pp = 15, maxPp = 15 } }
  save.party = { mon }
  local Stats
  for name, mod in pairs(package.loaded) do
    if type(name) == "string" and name:find("battle%.Stats$") and mod.evTotal then Stats = mod end
  end
  if not Stats.isEVs(mon.statExp) then mon.statExp = Stats.evView(mon.statExp) end
  for _, key in ipairs(Stats.ORDER) do mon.statExp[key] = 0 end
  mon.statExp.hp = 250
  local wings = WingCase.amounts(save)
  for i, v in ipairs({ 3, 300, 0, 12, 1, 999 }) do wings[i] = v end
  save.inventory = save.inventory or {}
  save.inventory.WING_CASE = 1
  L.say("stand-in: a Cyndaquil L12 with 250 HP EVs, the Wing Case, wings 3/300/0/12/1/999")

  -- 1. The Wing Case.
  local pack = PackMenu.new(game, { pocket = "KEY_ITEM" })
  pack:rebuild()
  for i, row in ipairs(pack.rows or {}) do
    if row.id == "WING_CASE" then pack.index = i end
  end
  L.check((pack.rows[pack.index] or {}).id == "WING_CASE", "the Wing Case is in the key items")
  game.stack:push(pack)
  L.U.wait(10)
  pack:useSelected()
  L.U.wait(20)
  local party = game.stack:top()
  L.check(party ~= pack and party.party ~= nil, "the party is up")
  L.U.shot(game, L.out .. "/wings-1-party.png")
  L.U.tap(game, "a"); L.U.wait(10)
  local screen = game.stack:top()
  L.check(screen.phase == "menu", "the wing menu is up")
  L.U.shot(game, L.out .. "/wings-2-menu.png")
  L.U.tap(game, "down"); L.U.wait(4)
  L.U.shot(game, L.out .. "/wings-3-muscle.png")
  L.U.tap(game, "down"); L.U.wait(4)
  L.U.tap(game, "a"); L.U.wait(6)
  L.check(screen.phase == "none", "no Resist Wings: \"You don't have any.\"")
  L.U.shot(game, L.out .. "/wings-4-none.png")
  L.U.tap(game, "a"); L.U.wait(6)
  L.check(game.stack:top() == party, "back to the party")
  L.U.tap(game, "a"); L.U.wait(10)
  screen = game.stack:top()
  L.check(screen.phase == "menu" and screen.index == 1, "the menu opens on the first wing again")
  L.U.tap(game, "a"); L.U.wait(6)
  L.check(screen.phase == "qty" and screen.offer == 3, "how many, at most the 3 Health Wings")
  L.U.tap(game, "up"); L.U.wait(3); L.U.tap(game, "up"); L.U.wait(3)
  L.check(screen.quantity == 3, "three asked")
  L.U.shot(game, L.out .. "/wings-5-howmany.png")
  L.U.tap(game, "a"); L.U.wait(6)
  L.check(screen.phase == "confirm" and screen.quantity == 2, "only two fit under 252")
  L.U.shot(game, L.out .. "/wings-6-apply.png")
  local hpBefore = mon.maxHp
  L.U.tap(game, "a"); L.U.wait(10)
  L.check(screen.phase == "rose", "the stat rose")
  L.U.shot(game, L.out .. "/wings-7-rose.png")
  L.check(mon.statExp.hp == 252 and wings[1] == 1, "252 HP EVs and one Health Wing left (%d, %d)",
    mon.statExp.hp, wings[1])
  L.say("max HP %d -> %d (stats.hp %s, hp %s)",
    hpBefore or 0, mon.maxHp or 0, tostring(mon.stats and mon.stats.hp), tostring(mon.hp))
  L.U.tap(game, "a"); L.U.wait(6)
  L.check(game.stack:top() == party, "back to the party after the use")
  L.U.tap(game, "b"); L.U.wait(6)
  L.check(game.stack:top() == pack, "B goes back to the pack")
  game.stack:pop()
  L.U.wait(10)

  -- 2. The Headbutt tree.
  L.say("stand-in: warped into Ilex Forest, the tree's mon roll pinned to nothing")
  world:warpToMapId("ILEX_FOREST", 9, 30, "up")
  L.U.wait(60)
  world = game.world
  world.treemonRandom = function(n) return n - 1 end
  local rolls = { 1, 4 }
  world.wingRandom = function(n) return table.remove(rolls, 1) or (n - 1) end
  local before = wings[2]
  local result = world:tryHeadbutt(9, 29)
  L.U.wait(150)
  L.check(result == "battle" and wings[2] == before + 5, "five Muscle Wings from the tree (%s, %d)",
    tostring(result), wings[2])
  local box = game.stack:top()
  L.check(box and box.isTextBox and box.cartItemIcon ~= nil, "the found line with the wing's icon")
  L.U.shot(game, L.out .. "/wings-8-tree.png")
  L.U.tap(game, "a"); L.U.wait(20)
  while game.stack:top() and game.stack:top().isTextBox do L.U.tap(game, "a"); L.U.wait(10) end

  save.inventory.WING_CASE = nil
  rolls = { 1, 4 }
  result = world:tryHeadbutt(9, 29)
  L.check(result == "nothing" and wings[2] == before + 5, "no case, no wings")
  L.U.wait(10)
  while game.stack:top() and game.stack:top().isTextBox do L.U.tap(game, "a"); L.U.wait(10) end

  L.check(WingCase.treeDrop({ polishedWings = { 999, 0, 0, 0, 0, 0 } }, function() return 0 end) == nil,
    "a wing at 999 gives none")
  L.pass("the Wing Case and the Headbutt trees' wings")
end
