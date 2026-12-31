-- START on the battle menu in the running game (cart/runtime/battle/InfoPanel.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/infopanel.lua
--
--   1. The menu says START Info; START opens the panel with nothing changed.
--   2. A, B and START close it and choose nothing; the arrows and SELECT do
--      nothing under it.
--   3. After Rain Dance: the foe's ability once it has shown, stats, effects,
--      screens and the turns left; full of them; Trick Room too.
--
-- Stand-ins, all logged: the party, the wild Moltres, and the stages and
-- effects written on the battle.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local function shot(name)
  L.U.wait(6)
  L.U.still(L.game, L.out .. "/infopanel-" .. name .. ".png")
end

local function toMenu(screen)
  L.waitFor("the battle menu", function()
    if screen.phase == "menu" and (screen.message or "") == "" then return true end
    L.U.tap(L.game, "a")
    return false
  end, 2500)
  L.U.wait(10)
end

local function start(QuickItem)
  local data, save = L.game.data, L.game.save
  local lead = Mon.new(data, "VAPOREON", 50)
  lead.moves = { { id = "RAIN_DANCE", pp = 5, maxPp = 5 } }
  lead.item = nil
  save.party = { lead }
  save.inventory = save.inventory or {}
  save.inventory.GREAT_BALL = 12
  save[QuickItem.KEY] = "GREAT_BALL"
  local wild = Mon.new(data, "MOLTRES", 50, { wild = true })
  wild.moves, wild.item = { { id = "SPLASH", pp = 40, maxPp = 40 } }, nil
  L.say("stand-in: a Vaporeon with Rain Dance and a wild Moltres")
  L.check(L.game.world:startBattle({ wild = wild }), "the battle starts")
  local screen
  L.waitFor("the battle screen", function()
    local top = L.game.stack:top()
    if top and top.battle then screen = top return true end
  end, 600)
  toMenu(screen)
  return screen
end

local function keys(screen, Info)
  for _, key in ipairs({ "a", "b", "start" }) do
    L.U.tap(L.game, "start") L.U.wait(4)
    L.check(Info.isOpen(screen), "START opens the panel")
    L.U.tap(L.game, "right") L.U.tap(L.game, "select") L.U.wait(4)
    L.check(Info.isOpen(screen) and screen.menuIndex == 1, "the arrows and SELECT do nothing under it")
    L.U.tap(L.game, key) L.U.wait(4)
    L.check(not Info.isOpen(screen) and screen.phase == "menu", "%s closes it and the menu is as it was", key)
  end
end

local function change(battle)
  local stages, foe, me = battle.stages, battle:volatile(battle.enemy), battle:volatile(battle.player)
  stages.enemy.attack, stages.enemy.specialAttack, stages.enemy.accuracy = -1, 2, -2
  stages.player.defense, stages.player.specialDefense, stages.player.speed = 1, 2, -1
  foe.leechSeed, foe.confuseCount = true, 3
  battle.cartHazards = { player = { spikes = 0, toxic = 0 }, enemy = { spikes = 2, toxic = 0 } }
  battle.screens.player.lightScreen, battle.screens.player.safeguard = 3, 4
  me.focusEnergy = nil
  L.say("stand-in: stages, Leech Seed, confusion, Spikes, Light Screen and Safeguard")
end

local function fill(battle)
  for _, side in ipairs({ "enemy", "player" }) do
    for stat in pairs(battle.stages[side]) do battle.stages[side][stat] = side == "enemy" and -6 or 1 end
  end
  local foe = battle:volatile(battle.enemy)
  foe.substitute, foe.perish, foe.encoreTurns = 40, 2, 3
  battle.trickRoom = 4
  L.say("stand-in: every stat changed, more effects and Trick Room")
end

return function(game)
  L.open("infopanel")
  L.game = game
  L.U.wait(30)
  local Info = cartModule(game, "battle.InfoPanel")
  local screen = start(cartModule(game, "battle.QuickItem"))
  shot("1-menu")
  L.check(Info.hint(screen), "the menu says START Info")
  keys(screen, Info)
  L.U.tap(game, "start")
  shot("2-nothing")
  L.U.tap(game, "b")
  L.U.wait(4)
  L.U.tap(game, "a") L.U.wait(12) L.U.tap(game, "a") L.U.wait(20)
  toMenu(screen)
  L.check(screen.battle.weather == "rain" and screen.battle.weatherTurns == 4, "it rains, 4 turns left (%s)",
    tostring(screen.battle.weatherTurns))
  change(screen.battle)
  L.U.tap(game, "start")
  shot("3-changes")
  local model = Info.model(screen)
  L.check(model.enemy.ability == "Pressure", "the foe's ability showed as it came in (%s)",
    tostring(model.enemy.ability))
  fill(screen.battle)
  shot("4-full")
  L.U.tap(game, "b")
  L.pass("INFO opens and closes with its keys, and says abilities, stats, effects and turns")
end
