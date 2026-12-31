-- Route 31's Finch waits to be spoken to (RouteLeaders.lua): crossing his
-- sight starts nothing, whoever has been beaten.  With somebody left to
-- beat he says so and does not battle; with everyone beaten the first talk
-- is the challenge, and he hands over the Air Balloon.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/routeleaders.lua
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "routeleaders")
local Mon = require("src.battle.gen2.Mon")

-- Polished's event flags (constants/event_flags.asm, counted from 0):
-- Joey, Mikey, Wade and Don; the leader's introduction; Finch beaten; Mom
-- spoken to after the egg (else she rings on this route).
local OTHERS = { 763, 764, 778, 780 }
local INTRODUCED, BEAT_FINCH, GOT_BALLOON, MOM = 142, 1407, 143, 69
local X, Y = 28, 7

-- Walks along the row under him, from one side of his sight to the other.
local function cross(game, label)
  game.world:warpToMapId("ROUTE_31", X - 1, Y + 1, "right")
  P.settle(game)
  for _ = 1, 2 do
    W.step(game, "right", true)
    L.U.wait(20)
    L.check(not game.world:busy() and not W.waiting(game.world), "%s: nobody stops the player at (%d,%d)",
      label, game.world.player.cellX, game.world.player.cellY)
  end
end

-- Speaks to him from below; returns what was said and how many battles.
local function talk(game, label)
  local battles, count = {}, 0
  P.input = function(top)
    local b = top and type(top.battle) == "table" and top.battle
    if b and not battles[b] then battles[b], count = true, count + 1 end
  end
  local pages = P.talkAt(game, X, Y, label)
  P.input = nil
  local said = table.concat(pages or {}, " / ")
  L.say("%s: %s", label, said:sub(1, 300))
  return said, count
end

return function(game)
  L.open("routeleaders")
  L.U.wait(30)
  L.start(game, "routeleaders", { badges = {}, events = {} })
  local lead = Mon.new(game.data, "TYPHLOSION", 60)
  lead.moves = { { id = "FLAMETHROWER", pp = 15, maxPp = 15 } }
  game.save.party = { lead }
  local events = game.world.events
  for _, flag in ipairs({ INTRODUCED, BEAT_FINCH, GOT_BALLOON }) do events:set(flag, false) end
  events:set(MOM, true)

  for _, flag in ipairs(OTHERS) do events:set(flag, false) end
  cross(game, "somebody left")
  local _
  local said, battles = talk(game, "somebody left")
  L.check(said:find("Air Balloons", 1, true) and battles == 0, "he says what he waits for, with no battle")
  L.U.shot(game, L.out .. "/routeleaders-waiting.png")

  for _, flag in ipairs(OTHERS) do events:set(flag, true) end
  cross(game, "everyone beaten")
  _, battles = talk(game, "everyone beaten")
  L.check(battles == 1, "the first talk is the battle (%d)", battles)
  L.check(events:get(BEAT_FINCH) and events:get(GOT_BALLOON), "beaten, and the Air Balloon given")

  cross(game, "after his battle")
  _, battles = talk(game, "after his battle")
  L.check(battles == 0, "no second battle")
  L.pass("Finch waits to be spoken to")
end
