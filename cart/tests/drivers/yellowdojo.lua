-- Yellow's first Fighting Dojo rematch any day (cart/runtime/YellowDojo.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/yellowdojo.lua
--
-- 1. Beaten in the Yellow Forest, the Dojo open: the cart's Yellow stands
--    at (8,5) on a Monday night; not before she is beaten in the forest.
-- 2. On a Friday afternoon only Polished's Yellow stands (one Yellow).
-- 3. Beaten there: the win recorded, her beaten line on the same load.
-- 4. Monday again: no cart Yellow; Friday afternoon: Polished's.
--
-- Stand-ins, all logged: the events, the clock, a Mewtwo L100, her
-- Pokemon at 1 HP with Splash only, the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "yellowdojo")
local Mon = require("src.battle.gen2.Mon")

return function(game)
  L.open("yellowdojo")
  L.game = game
  L.U.wait(30)
  local save, data, world = game.save, game.data, game.world
  local lead = Mon.new(data, "MEWTWO", 100)
  lead.moves = { { id = "PSYCHIC_M", pp = 10, maxPp = 10 }, { id = "AURA_SPHERE", pp = 20, maxPp = 20 } }
  save.party = { lead }
  L.say("stand-in: a Mewtwo L100")
  local Battle = require("src.battle.gen2.Battle")
  local newBattle = Battle.new
  Battle.new = function(...)
    local b = newBattle(...)
    if type(b) == "table" and b.trainer then
      for _, mon in ipairs(b.enemyParty or {}) do
        mon.hp = 1; mon.item = nil
        mon.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
      end
      L.say("stand-in: the trainer's Pokemon at 1 HP with Splash only")
    end
    return b
  end
  local function enter(day, hour, label)
    game.world.clockDay, game.world.clockHour = day, hour
    game.world:warpToMapId("FIGHTING_DOJO", 4, 9, "up"); P.settle(game)
    L.say("stand-in: %s, in the Dojo", label)
  end
  local function cartYellow() return P.npcAt(game.world, 8, 5) end
  local function yellows()
    local n = 0
    for _, npc in ipairs(game.world.npcs or {}) do
      if npc.def and (npc.def.sprite == "SPRITE_YELLOW" or npc.sprite == "SPRITE_YELLOW") then n = n + 1 end
    end
    return n
  end

  world.events:set(760, true)
  world.events:set(1488, false)
  save.gleamingYellowDojo = nil
  L.say("stand-in: the Dojo open (event 760), Yellow not beaten")
  enter(1, 22, "Monday night")
  L.check(cartYellow() == nil, "not beaten in the forest: no Yellow")

  world.events:set(1488, true)
  L.say("stand-in: EVENT_BEAT_YELLOW")
  enter(1, 22, "Monday night")
  L.check(cartYellow() ~= nil, "Monday night: Yellow at (8,5)")
  P.shot(game, "monday")
  enter(5, 14, "Friday afternoon")
  L.check(cartYellow() == nil, "Friday afternoon: the cart's stays away")
  L.check(P.npcAt(game.world, 6, 6) ~= nil, "Polished's Friday Yellow stands at (6,6)")
  L.check(yellows() <= 1, "never two Yellows (%d)", yellows())
  enter(5, 8, "Friday morning")
  L.check(cartYellow() ~= nil, "Friday morning: the cart's Yellow")

  enter(1, 22, "Monday night")
  local m = P.mark()
  P.talkAt(game, 8, 5, "Yellow")
  P.settle(game)
  L.say("Yellow: %s", P.joined(P.since(m)):sub(1, 400))
  L.check(save.gleamingYellowDojo == true, "the Dojo win recorded")
  m = P.mark()
  P.talkAt(game, 8, 5, "Yellow again")
  P.settle(game)
  local again = P.joined(P.since(m))
  L.say("Yellow again: %s", again:sub(1, 300))
  L.check(again:find("done battling", 1, true) ~= nil, "talked again: Polished's beaten line")

  enter(2, 22, "Tuesday night")
  L.check(cartYellow() == nil, "beaten once: no Yellow on a Tuesday")
  enter(5, 14, "Friday afternoon")
  L.check(P.npcAt(game.world, 6, 6) ~= nil, "Polished's Friday Yellow still comes")
  game.world.clockDay, game.world.clockHour = nil, nil
  L.pass("Yellow's first Dojo rematch any day, then Polished's Friday afternoons")
end
