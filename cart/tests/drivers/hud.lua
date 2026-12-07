-- Polished's battle HUD and move info box in the running game
-- (docs/dev/phase5-plan.md, PR 2).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/hud.lua
--
-- A wild battle with a shiny, burned, male lead against a female, paralyzed
-- Pidgey the player has caught before: both HUDs with Polished's status
-- icons, gender, star, caught ball, HP badge and exp bar; then rain, for the
-- weather icon beside the battle menu; then the move list, for the move info
-- box with its category and type icons, power, accuracy and PP (a physical
-- move, a special one that never misses, a status move).  Last, a trainer
-- battle's opening, for the party icon borders.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local BattleState = require("src.ui.gen2.BattleState")

return function(game)
  L.open("hud")
  L.U.wait(30)
  local world = game.world
  L.check(world and world.map, "the world is up (%s)", tostring(world and world.map and world.map.id))
  local data, save = game.data, game.save

  -- The patches are the cart's.
  local info = debug.getinfo(BattleState.drawPlayerHud, "S")
  -- With the voxel mod installed, compat/VoxelBattle.lua wraps it last.
  L.check(info and (info.source:find("Hud.lua", 1, true) or info.source:find("VoxelBattle.lua", 1, true)),
    "drawPlayerHud is the cart's (%s)", info and info.source)

  local lead = Mon.new(data, "CYNDAQUIL", 30)
  lead.moves = {
    { id = "TACKLE", pp = 35, maxPp = 35 },
    { id = "SWIFT", pp = 20, maxPp = 20 },
    { id = "SWORDS_DANCE", pp = 30, maxPp = 30 },
    { id = "EMBER", pp = 25, maxPp = 25 },
  }
  lead.item = nil
  lead.shiny, lead.gender, lead.status = true, "male", "burn"
  lead.hp = math.floor((lead.maxHp or 60) * 0.6)
  save.party = { lead }
  local wild = Mon.new(data, "PIDGEY", 5, { wild = true })
  wild.moves = { { id = "GROWL", pp = 40, maxPp = 40 } }
  wild.item = nil
  wild.gender, wild.status = "female", "paralyze"
  save.pokedex = save.pokedex or {}
  save.pokedex.caught = save.pokedex.caught or {}
  save.pokedex.caught[wild.species] = true

  L.check(world:startBattle({ wild = wild }), "a wild battle starts")
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle then screen = top return true end
  end, 600)
  L.waitFor("the battle menu", function()
    if screen.phase == "menu" then return true end
    L.U.tap(game, "a")
    return false
  end, 2500)
  L.U.wait(20)
  L.U.still(game, L.out .. "/hud-menu.png")
  L.say("the menu with both HUDs")

  screen.battle.weather, screen.battle.weatherTurns = "rain", 5
  L.U.wait(5)
  L.U.still(game, L.out .. "/hud-rain.png")
  L.say("rain")
  screen.battle.weather, screen.battle.weatherTurns = "sun", 5
  L.U.wait(5)
  L.U.still(game, L.out .. "/hud-sun.png")
  screen.battle.weather, screen.battle.weatherTurns = nil, 0

  -- The move list: FIGHT, then each move in turn.
  L.U.tap(game, "a")
  L.waitFor("the move list", function() return screen.phase == "moves" end, 120)
  L.U.wait(10)
  for i, name in ipairs({ "tackle", "swift", "swords_dance", "ember" }) do
    L.U.still(game, L.out .. "/hud-move-" .. name .. ".png")
    L.say("move %d: %s", i, name)
    L.U.tap(game, "down")
    L.U.wait(8)
  end
  -- Back out, then finish the wild battle.
  L.U.tap(game, "b")
  L.U.wait(10)
  screen.battle.enemy.hp = 1
  for _ = 1, 2500 do
    if game.stack:top() ~= screen then break end
    if screen.phase == "menu" then
      L.U.tap(game, "a"); L.U.wait(4)
      if screen.phase == "moves" then L.U.tap(game, "a") end
    elseif screen.phase == "learn" or screen.phase == "ask-forget" or screen.phase == "choose-forget" then
      L.U.tap(game, "b")
    else
      L.U.tap(game, "a")
    end
    L.U.wait(2)
  end
  L.check(game.stack:top() ~= screen, "the wild battle ended")

  -- A trainer's opening, for the ball rows and their borders.
  local class = data.trainers and data.trainers.classes and data.trainers.classes.YOUNGSTER
  local ok, trainer = pcall(world.trainerParty, world, class and class.index, 1)
  if ok and trainer then
    lead.hp = lead.maxHp or lead.hp
    world:startScriptedBattle(trainer, nil, function() end)
    local tscreen
    L.waitFor("the trainer battle", function()
      local top = game.stack:top()
      if top and top.battle and top ~= screen then tscreen = top return true end
    end, 600)
    local shot = false
    for _ = 1, 900 do
      if tscreen.ballRows and (tscreen.ballRows.player or tscreen.ballRows.enemy) then
        L.U.wait(4)
        L.U.still(game, L.out .. "/hud-trainer-balls.png")
        shot = true
        break
      end
      L.U.wait(1)
    end
    L.check(shot, "the trainer battle shows its ball rows")
  else
    L.say("no trainer to fight: %s", tostring(trainer))
  end
  L.pass("the battle HUD is Polished's")
end
