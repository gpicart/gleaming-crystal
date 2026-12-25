-- The boss retry against the cart's own rivals (Retry.lua; playtest
-- 2026-11-18: the loss to Laser on Route 38 offered no "Try again?"; his
-- battle is in Olivine's lighthouse since).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/retryrival.lua
--
-- With RETRY BOSSES on and Morty beaten:
--   1. Cap's catch-up in Ecruteak (his battle walked past), lost with a weak
--      party: the retry card shows, Try again.
--   2. In through Ecruteak's west gate (Cap and Laser's scene there,
--      rivals/Scenes.lua), out onto Route 38; then Olivine's lighthouse,
--      the step in onto his trigger and his battle lost.  The retry card
--      shows; Try again is back in the lighthouse on his trigger, his
--      walk-up starts again by itself, the battle still owed, no money lost.
-- Each loss logs what Retry.lua sees (the class, the point, eligible).
--
-- Stand-ins, logged: the ROM's events of the moment, Cap's battles won
-- before part 2, the warps to Ecruteak and Olivine, the parties.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "retryrival")
local Mon = require("src.battle.gen2.Mon")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

local function retryCard(game)
  local top = game.stack:top()
  return top and top.screenId == "GleamingRetry" and top or nil
end

local function warpTo(game, dest)
  for _, w in ipairs(game.world.map.def.warps or {}) do
    if (w.map or w.destMap) == dest then
      P.takeWarp(game, w, dest)
      return game.world.map.id == dest
    end
  end
  return false
end

return function(game)
  L.open("retryrival")
  L.game = game
  L.U.wait(30)
  local Options = runtimeModule("runtime.Options")
  local Retry = runtimeModule("runtime.Retry")
  local Rivals = runtimeModule("runtime.Rivals")
  L.check(Options and Retry and Rivals, "the cart's modules are loaded")
  L.check(not Rivals.state.off, "gpicart's extra rivals are on (EXTRAS_OWN)")
  local laser = Rivals.byKey("laser")
  local save, data = game.save, game.data

  L.say("stand-in: Falkner to Morty beaten (events 740-743), Laser's Route 33 battle won")
  for _, n in ipairs({ 740, 741, 742, 743 }) do game.world.events:set(n, true) end
  save.gleamingRivals = {}
  Rivals.setWon(save, laser, 1)
  Options.set(save, "retryBosses", true)
  local cap = Rivals.byKey("cap")

  -- What the retry sees when a battle is lost.
  local Battle = require("src.battle.gen2.Battle")
  local lostFn = Battle.lostBattle
  Battle.lostBattle = function(self, ...)
    local w = game.world
    local classes = game.data and game.data.trainers and game.data.trainers.classes
    local t = self.trainer or {}
    L.say("lost: trainer class %s classId %s, battleType %s, point %s on %s, map %s, eligible %s, boss %s, "
      .. "classes has it %s", tostring(t.class), tostring(t.classId), tostring(self.battleType),
      tostring(Retry.state.point ~= nil), tostring(Retry.state.pointMap), tostring(w and w.map and w.map.id),
      tostring(Retry.eligible(self, game.save, Retry.state.pointMap, classes)),
      tostring(Retry.bossTrainer(t, classes)),
      tostring(classes and (classes[t.classId or ""] or classes[t.class or ""]) ~= nil))
    return lostFn(self, ...)
  end

  local function weakParty()
    local weak = Mon.new(data, "SENTRET", 2)
    weak.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
    weak.item = nil
    weak.hp = 3
    save.party = { weak }
    save.player.money = 5000
    L.say("stand-in: the party is one Sentret L2 with Splash")
  end

  -- A bound on the presses, and a line now and then on where they are.
  local presses = 0
  local function loseInput(top)
    presses = presses + 1
    if presses % 100 == 0 then
      local w = game.world
      L.say("presses %d: top %s phase %s, map %s %s,%s, busy %s", presses,
        tostring(top and (top.screenId or (type(top.battle) == "table" and "battle") or "screen")),
        tostring(top and top.phase), tostring(w and w.map and w.map.id), tostring(w and w.player.cellX),
        tostring(w and w.player.cellY), tostring(w and w:busy()))
    end
    if presses > 1500 then L.fail("stuck after %d presses", presses) end
    if top and type(top.battle) == "table" then
      if top.phase == "moves" then top.moveIndex = 1 end
      return "a"
    end
    if game.world and (game.world.textbox or game.world.choicebox) then return "a" end
  end

  -- Steps on the engine's input, without the walk helpers' settle (which
  -- waits out a script that waits on a battle): back and forth along
  -- `dirs` until something holds the world.  Answers whether it did.
  local function stepUntilBusy(dirs, most)
    for i = 1, most do
      local dir = dirs[(i - 1) % #dirs + 1]
      local w = game.world
      local x, y = w.player.cellX, w.player.cellY
      table.insert(game.input.pressQueue, dir)
      for _ = 1, 20 do
        game.input.state[dir] = true
        L.U.wait(1)
        if game.world.player.moving or game.world.player.cellX ~= x or game.world.player.cellY ~= y then break end
      end
      game.input.state[dir] = false
      for k = #game.input.pressQueue, 1, -1 do game.input.pressQueue[k] = nil end
      for _ = 1, 40 do
        L.U.wait(1)
        if game.stack:top() or game.world:busy() then return true end
        if not game.world.player.moving then break end
      end
      if game.stack:top() or game.world:busy() then return true end
    end
    return false
  end

  -- 1. Cap's catch-up in Ecruteak (he was walked past), lost.
  game.world:warpToMapId("ECRUTEAK_CITY", 3, 14, "left")
  P.settle(game)
  weakParty()
  P.input, P.stop = loseInput, function() return retryCard(game) ~= nil end
  L.say("walking about Ecruteak; Cap catches up")
  L.check(stepUntilBusy({ "right", "left" }, 12), "Cap comes in")
  P.through(game, "Cap")
  P.input, P.stop = nil, nil
  L.say("after Cap: map %s, point on %s, top %s", tostring(game.world and game.world.map.id),
    tostring(Retry.state.pointMap), tostring(game.stack:top() and (game.stack:top().screenId or "?")))
  local capCard = retryCard(game) ~= nil
  L.say("RESULT Cap's catch-up: retry card %s", tostring(capCard))
  if capCard then
    L.U.tap(game, "a")
    L.U.wait(60)
  end
  P.settle(game)
  save = game.save
  L.say("then on %s %d,%d", game.world.map.id, game.world.player.cellX, game.world.player.cellY)

  -- 2. Laser in Olivine's lighthouse, after the gate's scene.  Cap's
  -- battles won.
  presses = 0
  for n = 1, #cap.battles do Rivals.setWon(save, cap, n) end
  L.say("stand-in: Cap's battles won")
  local walker = Mon.new(data, "TYPHLOSION", 40)
  walker.moves = { { id = "FLAMETHROWER", pp = 15, maxPp = 15 } }
  save.party = { walker }
  game.world:warpToMapId("ECRUTEAK_CITY", 3, 14, "left")
  P.settle(game)
  L.check(warpTo(game, "ROUTE_38_ECRUTEAK_GATE"), "into Ecruteak's west gate")
  -- Through the gate: the first step starts Cap and Laser's scene.
  L.say("walking through the gate")
  P.walkTo(game, 2, 4)
  P.settle(game)
  L.check(warpTo(game, "ROUTE_38"), "out onto Route 38 (%s)", game.world.map.id)
  P.settle(game)
  L.check(P.npcAt(game.world, 25, 9) == nil, "no Laser on Route 38 any more")
  L.say("stand-in: the warp to Olivine, south of the lighthouse")
  game.world:warpToMapId("OLIVINE_CITY", 33, 23, "up")
  P.settle(game)
  P.walkTo(game, 33, 22) -- Silver by the door
  P.settle(game)
  L.check(warpTo(game, "OLIVINE_LIGHTHOUSE_1F"), "into Olivine's lighthouse (%s)", game.world.map.id)
  P.settle(game)
  L.check(Rivals.active(laser, 2, Rivals.envFor(game.world, game.save)), "Laser's lighthouse battle is owed")
  weakParty()
  local x0, y0 = game.world.player.cellX, game.world.player.cellY

  P.input = loseInput
  P.stop = function() return retryCard(game) ~= nil end
  L.say("walking in onto his trigger")
  L.check(stepUntilBusy({ "up" }, 3) and game.world.player.cellY == 16,
    "Laser's walk-up starts on row 16 (%d,%d)", game.world.player.cellX, game.world.player.cellY)
  P.through(game, "Laser 2")
  P.input, P.stop = nil, nil
  Battle.lostBattle = lostFn
  L.say("after the loss: map %s, point on %s, top %s", tostring(game.world and game.world.map.id),
    tostring(Retry.state.pointMap), tostring(game.stack:top() and (game.stack:top().screenId or "?")))
  local card = retryCard(game)
  L.check(card ~= nil, "the loss to Laser in the lighthouse shows the retry card")
  local c = card and card.card or {}
  L.say("the card: %s, %s, at %s, %d left", tostring(c.name), tostring(c.class), tostring(c.place), c.left or -1)
  L.U.wait(25)
  P.shot(game, "card")
  L.U.tap(game, "a")
  -- Back on his trigger cell, his walk-up starts again with no step
  -- (Retry.recheck; playtest 2026-11-25, Silver in the Underground).
  local again = false
  for _ = 1, 240 do
    L.U.wait(1)
    local w = game.world
    if w and w.map and w.map.id == "OLIVINE_LIGHTHOUSE_1F" and w.vm and w:busy() and not retryCard(game) then
      again = true
      break
    end
  end
  local world = game.world
  L.check(world.map.id == "OLIVINE_LIGHTHOUSE_1F", "Try again: back in the lighthouse (%s %d,%d, from %d,%d)",
    world.map.id,
    world.player.cellX, world.player.cellY, x0, y0)
  L.check(again, "Laser's walk-up starts again by itself")
  L.check(not Rivals.won(game.save, laser, 2), "the battle still owed")
  L.check(game.save.player.money == 5000, "no money lost (%d)", game.save.player.money)
  L.check(capCard, "the loss to Cap's catch-up showed the retry card")
  L.pass("the retry against a cart rival: Laser in Olivine's lighthouse after the gate's scene")
end
