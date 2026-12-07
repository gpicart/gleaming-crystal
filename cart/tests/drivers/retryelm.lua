-- The boss retry on a battle the story lets the player lose (Retry.lua;
-- gpicart's playtest 2026-11-27: Prof. Elm's one battle was an ordinary
-- trainer's, and a loss lost it for good).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/retryelm.lua
--
-- With RETRY BOSSES on, DIFFICULTY Hard and Falkner beaten, Elm asks for
-- his battle in the lab (PROF_ELM1, BATTLETYPE_CANLOSE).  His Pokemon hold
-- the boss table's items.  Lost with a weak party: the retry card shows
-- "Keep the loss"; Try again is back in the lab before the talk, the
-- battle still owed (EVENT_BATTLED_PROF_ELM clear), no money lost.  Lost
-- again, Give up: no blackout, still in the lab, the battle marked done,
-- no money lost.
--
-- Stand-ins, logged: the ROM's events of the moment (Falkner beaten, Elm
-- wanting to battle), the Zephyr Badge, the warp to the lab, the party.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "retryelm")
local Mon = require("src.battle.gen2.Mon")

-- Polished 3.2.3's constants/event_flags.asm.
local EVENT_BEAT_FALKNER, EVENT_ELM_WANTS_TO_BATTLE, EVENT_BATTLED_PROF_ELM = 740, 127, 1455
local MAP = "ELMS_LAB"
local ELM = { 5, 2 }
local SCENE_ELMSLAB_NOOP = 2

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

local function retryCard(game)
  local top = game.stack:top()
  return top and top.screenId == "GleamingRetry" and top or nil
end

return function(game)
  L.open("retryelm")
  L.game = game
  L.U.wait(30)
  local Options = runtimeModule("runtime.Options")
  local Retry = runtimeModule("runtime.Retry")
  L.check(Options and Retry, "the cart's modules are loaded")
  local save, data = game.save, game.data
  Options.set(save, "retryBosses", true)
  Options.set(save, "difficulty", "hard")

  L.say("stand-in: Falkner beaten (event %d), the Zephyr Badge, Elm wants to battle (event %d)",
    EVENT_BEAT_FALKNER, EVENT_ELM_WANTS_TO_BATTLE)
  local events = game.world.events
  events:set(EVENT_BEAT_FALKNER, true)
  events:set(EVENT_ELM_WANTS_TO_BATTLE, true)
  events:set(EVENT_BATTLED_PROF_ELM, false)
  save.player.badges = save.player.badges or {}
  save.player.badges.ZEPHYR = true
  game.world.mapScenes[MAP] = SCENE_ELMSLAB_NOOP
  L.say("stand-in: the lab's scene SCENE_ELMSLAB_NOOP (%d)", SCENE_ELMSLAB_NOOP)

  L.say("stand-in: the warp to %s", MAP)
  game.world:warpToMapId(MAP, ELM[1], ELM[2] + 1, "up")
  P.settle(game)
  L.check(game.world.map.id == MAP, "in Elm's lab (%s)", tostring(game.world.map.id))

  local function weakParty()
    local weak = Mon.new(data, "SENTRET", 2)
    weak.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
    weak.hp = 3
    game.save.party = { weak }
    game.save.player.money = 5000
  end
  weakParty()
  L.say("stand-in: the party is one Sentret L2 with Splash, money 5000")

  local Battle = require("src.battle.gen2.Battle")
  local seen = {}
  local lostFn = Battle.lostBattle
  Battle.lostBattle = function(self, ...)
    local t = self.trainer or {}
    local classes = game.data and game.data.trainers and game.data.trainers.classes
    seen.battleType, seen.classId = self.battleType, t.classId or t.class
    seen.eligible = Retry.eligible(self, game.save, Retry.state.pointMap, classes)
    seen.items = {}
    for _, mon in ipairs(self.enemyParty or {}) do seen.items[#seen.items + 1] = tostring(mon.item) end
    L.say("lost: class %s, battleType %s, eligible %s, items %s", tostring(seen.classId),
      tostring(seen.battleType), tostring(seen.eligible), table.concat(seen.items, " "))
    return lostFn(self, ...)
  end

  local presses = 0
  local function loseInput(top)
    presses = presses + 1
    if presses > 1500 then L.fail("stuck after %d presses", presses) end
    if top and type(top.battle) == "table" then
      if top.phase == "moves" then top.moveIndex = 1 end
      return "a"
    end
    if game.world and (game.world.textbox or game.world.choicebox) then return "a" end
  end

  local function fightElm(label)
    presses = 0
    game.world.player.facing = "up"
    W.step(game, "up", true)
    L.U.tap(game, "a")
    L.U.wait(10)
    P.input, P.stop = loseInput, function() return retryCard(game) ~= nil end
    P.through(game, label)
    P.input, P.stop = nil, nil
  end

  -- 1. Lost, Try again.
  fightElm("Elm")
  local card = retryCard(game)
  L.check(card ~= nil, "the loss to Elm shows the retry card")
  L.check(seen.battleType == Battle.BATTLETYPE_CANLOSE, "Elm's battle is a can-lose one (%s)",
    tostring(seen.battleType))
  L.check(seen.eligible, "Elm is a boss for the retry")
  local held = 0
  for _, it in ipairs(seen.items or {}) do if it ~= "nil" then held = held + 1 end end
  L.check(held >= 5, "on Hard every Pokemon of Elm's holds an item (%d)", held)
  L.check(card and card.card and card.card.canLose, "the card knows the battle could be lost")
  P.shot(game, "card")
  L.U.wait(25)
  L.U.tap(game, "a")
  local back = false
  for _ = 1, 240 do
    L.U.wait(1)
    local w = game.world
    if not retryCard(game) and w and w.map and w.map.id == MAP and not w.battleActive then back = true break end
  end
  P.settle(game)
  L.check(back, "Try again: back in the lab")
  L.check(not game.world.events:get(EVENT_BATTLED_PROF_ELM), "Elm's battle is still owed")
  L.check(game.save.player.money == 5000, "no money lost (%d)", game.save.player.money)

  -- 2. Lost again, Give up.
  weakParty()
  game.world:warpToMapId(MAP, ELM[1], ELM[2] + 1, "up")
  P.settle(game)
  fightElm("Elm again")
  L.check(retryCard(game) ~= nil, "the second loss shows the card")
  L.U.wait(25)
  L.U.tap(game, "down")
  L.U.wait(4)
  L.U.tap(game, "a")
  for _ = 1, 240 do
    L.U.wait(1)
    if not retryCard(game) and not game.world.battleActive then break end
  end
  P.input = function() if game.world.textbox or game.world.choicebox then return "a" end end
  P.settle(game)
  P.input = nil
  L.check(game.world.map.id == MAP, "Give up: no blackout, still in the lab (%s)", tostring(game.world.map.id))
  L.check(game.world.events:get(EVENT_BATTLED_PROF_ELM), "Give up: Elm's battle is done, as Polished plays it")
  L.check(game.save.player.money == 5000, "no money lost (%d)", game.save.player.money)

  Battle.lostBattle = lostFn
  L.pass("the retry on a can-lose boss battle: Prof. Elm in his lab")
end
