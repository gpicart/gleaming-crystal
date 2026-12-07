-- The Type Chart look-up (docs/dev/last-screens-plan.md, PR 1).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/typechart.lua
--
-- The key item from the field pack: the board opens on Fire, attacking;
-- Fire's lists match the table battles use; the d-pad walks the board with
-- wraparound; SELECT turns it to defending (Steel: Fighting, Ground and
-- Fire double, Poison none); A does nothing; B goes back to the pack.
-- Captures go to SHOT_DIR.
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

local function join(list) return table.concat(list, ",") end

return function(game)
  L.open("typechart")
  L.game = game
  L.U.wait(30)
  settle(game)
  local save = game.save
  save.inventory = save.inventory or {}
  save.inventory.TYPE_CHART = 1
  L.say("stand-in: the Type Chart put in the bag by hand")
  local pack = PackMenu.new(game, { pocket = "KEY_ITEM" })
  pack:rebuild()
  for i, row in ipairs(pack.rows or {}) do
    if row.id == "TYPE_CHART" then pack.index = i end
  end
  game.stack:push(pack)
  L.U.wait(10)
  pack:useSelected()
  L.U.wait(20)
  local top = game.stack:top()
  L.check(top ~= pack and top.chart ~= nil, "the look-up is up, with the battle table")
  local TypeChart = require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime.ui.TypeChart")
  L.check(TypeChart.ORDER[top.index] == "FIRE" and top.attacking, "it opens on Fire, attacking")
  local fire = TypeChart.rows(top.chart, "FIRE", true)
  L.say("Fire: 2x %s, 1/2x %s, 0x %s", join(fire.double), join(fire.half), join(fire.none))
  L.check(join(fire.double) == "BUG,STEEL,GRASS,ICE", "Fire hits Bug, Steel, Grass and Ice for double")
  L.check(join(fire.half) == "ROCK,FIRE,WATER,DRAGON" and #fire.none == 0, "and Rock, Fire, Water, Dragon for half")
  L.U.still(game, L.out .. "/typechart-1-fire.png")
  L.U.tap(game, "a"); L.U.wait(5)
  L.check(game.stack:top() == top, "A does nothing")
  L.U.tap(game, "left"); L.U.wait(3)
  L.check(TypeChart.ORDER[top.index] == "STEEL", "left: Steel")
  L.U.tap(game, "select"); L.U.wait(5)
  L.check(top.attacking == false, "SELECT: defending")
  local steel = TypeChart.rows(top.chart, "STEEL", false)
  L.say("Steel is hit by: 2x %s, 1/2x %s, 0x %s", join(steel.double), join(steel.half), join(steel.none))
  L.check(join(steel.double) == "FIGHTING,GROUND,FIRE" and join(steel.none) == "POISON", "what hits Steel")
  L.U.still(game, L.out .. "/typechart-2-steel.png")
  local _, bottom = TypeChart.list(top:view())
  L.say("the lists end at y %d", bottom)
  -- The longest lists of the 18, both ways, still above the screen's foot.
  local worst = 0
  for _, id in ipairs(TypeChart.ORDER) do
    for _, att in ipairs({ true, false }) do
      local idx, y
      for i, t in ipairs(TypeChart.ORDER) do if t == id then idx = i end end
      _, y = TypeChart.list({ index = idx, attacking = att, chart = top.chart })
      if y > worst then worst = y end
    end
  end
  L.check(worst <= 144, "every list fits on the screen (lowest %d)", worst)
  L.U.tap(game, "up"); L.U.wait(3)
  L.check(TypeChart.ORDER[top.index] == "FLYING", "up: Flying")
  L.U.tap(game, "up"); L.U.wait(3)
  L.check(TypeChart.ORDER[top.index] == "ICE", "up from the top row wraps to the bottom (Ice)")
  L.U.still(game, L.out .. "/typechart-3-ice.png")
  for _ = 1, 4 do L.U.tap(game, "right"); L.U.wait(3) end
  L.check(TypeChart.ORDER[top.index] == "ELECTRIC", "right past the end wraps in the row (Electric)")
  L.U.tap(game, "b"); L.U.wait(10)
  L.check(game.stack:top() == pack, "B goes back to the pack")
  game.stack:pop()
  L.pass("the Type Chart look-up")
end
