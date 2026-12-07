-- The boss retry on a scene a step starts (Retry.lua, Retry.recheck;
-- gpicart's playtest 2026-11-25: after Try again against Silver in the
-- Goldenrod Underground, a step forward walked past him).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/retrystep.lua
--
-- With RETRY BOSSES on: the rival's coord event in the Underground's switch
-- room entrances, stepped onto from the next cell, his battle lost with a
-- weak party.  Try again puts the player back on the trigger cell and the
-- scene starts again by itself, no step taken; the battle comes and is
-- still owed.
--
-- Stand-ins, logged: the warp to the map, the party.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "retrystep")
local Mon = require("src.battle.gen2.Mon")

local MAP = "UNDERGROUND_PATH_SWITCH_ROOM_ENTRANCES"
local STEPS = { { 0, -1, "down" }, { 0, 1, "up" }, { -1, 0, "right" }, { 1, 0, "left" } }

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

local function retryCard(game)
  local top = game.stack:top()
  return top and top.screenId == "GleamingRetry" and top or nil
end

local function battling(game)
  local top = game.stack:top()
  return top and type(top.battle) == "table" and top or nil
end

return function(game)
  L.open("retrystep")
  L.game = game
  L.U.wait(30)
  local Options = runtimeModule("runtime.Options")
  local Retry = runtimeModule("runtime.Retry")
  L.check(Options and Retry, "the cart's modules are loaded")
  local save, data = game.save, game.data
  Options.set(save, "retryBosses", true)

  L.say("stand-in: the warp to %s", MAP)
  game.world:warpToMapId(MAP, 1, 1, "down")
  P.settle(game)
  local world = game.world
  L.check(world.map.id == MAP, "on %s (%s)", MAP, tostring(world.map.id))
  local scene = world:scene()
  local trigger
  for _, ev in ipairs(world.map.def.coordEvents or {}) do
    L.say("coord event %s,%s scene %s: %s", tostring(ev.x), tostring(ev.y), tostring(ev.sceneId),
      tostring(ev.scriptKey))
    -- The map's only scene-0 coord events are the rival's two (19,4 and
    -- 19,5), keyed by ROM address (UndergroundRivalScene1/2).
    if not trigger and (ev.sceneId or 0) == scene and ev.scriptKey then trigger = ev end
  end
  L.check(trigger ~= nil, "the rival's trigger in scene %s", tostring(scene))
  -- The cell next to it the player can stand on, and the step onto it.
  local from
  for _, s in ipairs(STEPS) do
    local x, y = trigger.x + s[1], trigger.y + s[2]
    if world.map:isWalkableCell(x, y) and not P.npcAt(world, x, y) then from = { x, y, s[3] } break end
  end
  L.check(from ~= nil, "a cell next to the trigger")
  game.world:warpToMapId(MAP, from[1], from[2], from[3])
  P.settle(game)

  local weak = Mon.new(data, "SENTRET", 2)
  weak.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  weak.hp = 3
  save = game.save
  save.party = { weak }
  save.player.money = 5000
  L.say("stand-in: the party is one Sentret L2 with Splash")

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

  -- The step onto the trigger.
  local dir = from[3]
  L.say("stepping %s onto the trigger %d,%d from %d,%d", dir, trigger.x, trigger.y, from[1], from[2])
  table.insert(game.input.pressQueue, dir)
  for _ = 1, 20 do
    game.input.state[dir] = true
    L.U.wait(1)
    if game.world.player.moving then break end
  end
  game.input.state[dir] = false
  for k = #game.input.pressQueue, 1, -1 do game.input.pressQueue[k] = nil end
  local started = false
  for _ = 1, 60 do
    L.U.wait(1)
    if game.stack:top() or game.world:busy() then started = true break end
  end
  L.check(started and game.world.player.cellX == trigger.x and game.world.player.cellY == trigger.y,
    "the rival's scene starts on the trigger (%d,%d)", game.world.player.cellX, game.world.player.cellY)

  P.input, P.stop = loseInput, function() return retryCard(game) ~= nil end
  P.through(game, "rival")
  P.input, P.stop = nil, nil
  L.check(retryCard(game) ~= nil, "the loss to the rival shows the retry card")
  L.U.wait(25)
  L.U.tap(game, "a")

  -- Try again: back on the trigger, and the scene starts again with no step.
  local back, again = false, false
  for _ = 1, 240 do
    L.U.wait(1)
    local w = game.world
    if w and w.map and w.map.id == MAP and w.player.cellX == trigger.x and w.player.cellY == trigger.y then
      back = true
      if w.vm and w:busy() and not retryCard(game) then again = true break end
    end
  end
  L.check(back, "Try again: back on the trigger cell")
  L.check(again, "the rival's scene starts again by itself (playtest 2026-11-25)")
  L.check(game.save.player.money == 5000, "no money lost (%d)", game.save.player.money)

  -- And it leads to the battle again.
  presses = 0
  local fought = false
  P.input = function(top)
    if battling(game) then fought = true end
    return loseInput(top)
  end
  P.stop = function() return fought end
  P.through(game, "rival again")
  P.input, P.stop = nil, nil
  L.check(fought, "the battle comes again")
  L.pass("the retry against a scene a step starts: the rival in the Goldenrod Underground")
end
