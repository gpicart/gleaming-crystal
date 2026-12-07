-- Phase 21, PR 7: the last item with SELECT in the running game
-- (docs/dev/phase21-plan.md, cart/runtime/battle/QuickItem.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/quickitem.lua
--
--   1. A wild Pidgey, nothing used yet: SELECT says "No last item."
--   2. A Potion from the pack on the hurt Totodile; next turn SELECT asks
--      which Pokemon again and spends a second Potion.
--   3. A second wild Pidgey with a Poke Ball as the last item: SELECT
--      throws it at once.
--   4. The last Potion gone: "No last item." again.
--   The party list's "can evolve" mark on the Totodile at 20.
--   SELECT's item on the menu (docs/dev/quick-item-hint-plan.md), in the
--   classic box in 2D: nothing before the first item, "Potion" after one
--   from the pack, nothing once the last Potion is gone.
--
-- Stand-ins, all logged: the party, the bag, the wild battles, the Potion
-- used through the battle's own useItem (the pack's onChoose), the Poke
-- Ball set as the last item.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("quickitem")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local QuickItem = cartModule(game, "battle.QuickItem")
  -- The classic box is the 2D screen's.
  local okP, Pipelines = pcall(require, "src.render.Pipelines")
  if okP and Pipelines.setLevel then Pipelines.setLevel("voxel", 0) end
  local a = Mon.new(data, "TOTODILE", 20)
  a.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  a.item = nil
  a.hp = 5
  save.party = { a }
  save.inventory = save.inventory or {}
  save.inventory.POTION = 2
  save.inventory.POKE_BALL = 5
  save[QuickItem.KEY] = nil
  L.say("stand-in: a Totodile at 5 HP, two Potions and five Poke Balls")

  local function battle(label)
    local wild = Mon.new(data, "PIDGEY", 3, { wild = true })
    wild.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
    wild.item = nil
    L.check(world:startBattle({ wild = wild }), "a wild Pidgey (%s)", label)
    local screen
    L.waitFor("the battle screen", function()
      local top = game.stack:top()
      if top and top.battle then screen = top return true end
    end, 600)
    return screen
  end
  local function toMenu(screen)
    for _ = 1, 800 do
      if game.stack:top() == screen and screen.phase == "menu" then return true end
      if game.stack:top() ~= screen then return false end
      L.U.tap(game, "a") L.U.wait(2)
    end
    return screen.phase == "menu"
  end
  -- Answers a party pick with A until the battle is back on its menu.
  local function pickFirst(screen)
    for _ = 1, 400 do
      local top = game.stack:top()
      if top == screen and screen.phase == "menu" then return true end
      L.U.tap(game, "a") L.U.wait(3)
    end
    return false
  end
  local function leave(screen)
    screen.battle.enemy.hp = 0
    for _ = 1, 800 do
      local inside = false
      for _, st in ipairs(game.stack.states or {}) do if st == screen then inside = true end end
      if not inside then break end
      L.U.tap(game, "a") L.U.wait(2)
    end
    L.U.wait(30)
  end

  -- 1. Nothing yet.
  local screen = battle("first")
  L.check(toMenu(screen), "the battle menu")
  L.U.wait(10)
  L.check(QuickItem.hint(screen) == nil, "no item used yet: nothing on the menu")
  L.U.still(game, L.out .. "/quickitem-0-menu-none.png")
  local refused = QuickItem.state.refused
  L.U.tap(game, "select") L.U.wait(4)
  L.check(QuickItem.state.refused == refused + 1 and tostring(screen.message or ""):find("No last item", 1, true),
    "SELECT with nothing used: %s", tostring(screen.message))
  L.U.still(game, L.out .. "/quickitem-1-none.png")

  -- 2. A Potion from the pack, then SELECT.
  L.check(toMenu(screen), "back on the menu")
  screen:useItem("POTION")
  L.check(pickFirst(screen), "the Potion on the Totodile")
  L.check(save[QuickItem.KEY] == "POTION" and save.inventory.POTION == 1, "the Potion is the last item (%s, %s left)",
    tostring(save[QuickItem.KEY]), tostring(save.inventory.POTION))
  local hint = QuickItem.hint(screen)
  L.check(hint and hint.name == "Potion" and hint.count == 1, "the menu shows SELECT's Potion (%s x%s)",
    tostring(hint and hint.name), tostring(hint and hint.count))
  L.U.still(game, L.out .. "/quickitem-1-menu-potion.png")
  local hp = a.hp
  a.hp = 5
  L.say("Potion: %d HP; stand-in: back to 5 HP", hp)
  local uses = QuickItem.state.uses
  L.U.tap(game, "select") L.U.wait(10)
  L.U.still(game, L.out .. "/quickitem-2-select-potion.png")
  -- The "can evolve" mark: a Totodile at 20 is past Croconaw's 18.
  local top = game.stack:top()
  local row = top and top.polishedView and top.polishedView.rows and top.polishedView.rows[1]
  L.check(row and row.canEvolve, "the party list marks the Totodile at 20 as able to evolve")
  L.check(pickFirst(screen), "SELECT: which Pokemon, then the turn")
  L.check(QuickItem.state.uses == uses + 1 and (save.inventory.POTION or 0) == 0 and a.hp > 5,
    "SELECT spent the second Potion (%s left, %d HP)", tostring(save.inventory.POTION), a.hp)

  -- 4. None left.
  L.check(toMenu(screen), "the menu again")
  L.check(QuickItem.hint(screen) == nil, "the last Potion gone: nothing on the menu")
  refused = QuickItem.state.refused
  L.U.tap(game, "select") L.U.wait(4)
  L.check(QuickItem.state.refused == refused + 1, "the last Potion gone: %s", tostring(screen.message))
  leave(screen)

  -- 3. A Poke Ball.
  save[QuickItem.KEY] = "POKE_BALL"
  L.say("stand-in: a Poke Ball as the last item")
  screen = battle("ball")
  L.check(toMenu(screen), "the battle menu")
  save.inventory.ULTRA_BALL = 12
  save[QuickItem.KEY] = "ULTRA_BALL"
  L.U.wait(4)
  L.U.still(game, L.out .. "/quickitem-3-menu-ultra-ball.png")
  save[QuickItem.KEY] = "POKE_BALL"
  L.U.tap(game, "select") L.U.wait(10)
  L.U.still(game, L.out .. "/quickitem-3-ball.png")
  L.check(save.inventory.POKE_BALL == 4, "SELECT threw a Poke Ball at once (%s left)",
    tostring(save.inventory.POKE_BALL))
  for _ = 1, 1200 do
    local inside = false
    for _, st in ipairs(game.stack.states or {}) do if st == screen then inside = true end end
    if not inside then break end
    if screen.phase == "menu" then leave(screen) break end
    L.U.tap(game, "a") L.U.wait(2)
  end
  L.pass("SELECT's item: none yet, a Potion again with its party pick, a Poke Ball at once, none left")
end
