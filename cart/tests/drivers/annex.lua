-- Phase 17, PR 1: Trial Isle's annex (docs/dev/phase17-plan.md;
-- cart/runtime/Annex.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/annex.lua
--
-- 1. On Trial Isle, the second building south of the first: its sign, its
--    door into the annex's lobby.
-- 2. The lobby: the Hall's desk and the Arcade's (no one entered), the nurse,
--    the records sign; both battle rooms entered and left by warp.
-- 3. Out by the front door, onto the island in front of the annex.
-- 4. EXTRAS off: back on the island the door is a wall; on again, it opens.
--
-- Stand-ins, all logged: the warp onto the island's landing, the warps into
-- the two rooms (PR 2 and PR 4 bring the scripts that lead there).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "annex")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("annex")
  L.U.wait(30)
  local save = game.save
  L.check(game.world and game.world.map, "the world is up")
  local Annex = module("runtime.Annex", "shutDoor")
  local Rogue = module("runtime.Rogue", "doorScene")
  local Options = module("runtime.Options", "extrasOn")
  L.check(Annex and Rogue and Options, "the cart's Annex, Rogue and Options are loaded")
  local function at(id) return game.world.map.id == id end
  local function cell() return game.world.player.cellX, game.world.player.cellY end
  P.input = function() if game.world.choicebox then return "a" end end
  local function talk(x, y, label)
    local m = P.mark()
    P.talkAt(game, x, y, label)
    P.settle(game)
    return P.joined(P.since(m))
  end
  -- Across a counter: from two cells below, facing up.
  local function across(x, y, label)
    local m = P.mark()
    P.nurse(game, x, y + 2)
    P.settle(game)
    L.say("%s: %s", label, P.joined(P.since(m)):sub(1, 120))
    return P.joined(P.since(m))
  end
  local function into(map, x, y, facing)
    game.world:warpToMapId(map, x, y, facing or "up"); P.settle(game)
    L.check(at(map), "on %s (%s)", map, game.world.map.id)
  end
  Options.set(save, "extras", true)
  L.say("stand-in: EXTRAS on")

  -- 1. The island's second building.
  into(Rogue.ISLE, Rogue.AT.isleLanding[1], Rogue.AT.isleLanding[2])
  L.say("stand-in: onto Trial Isle's landing")
  P.walkTo(game, 28, 24)
  P.shot(game, "isle")
  local text = talk(29, 25, "the annex's sign")
  L.check(text:find("BATTLE ANNEX", 1, true), "the island's sign (%s)", text:sub(1, 60))
  P.walkTo(game, 28, 24)
  W.step(game, "up", true)
  P.settle(game)
  L.check(at(Annex.LOBBY), "through the annex's door into its lobby (%s)", game.world.map.id)
  local x, y = cell()
  L.check(x == 11 and y == 15, "on the lobby's mat (%d,%d)", x, y)
  P.walkTo(game, 11, 10)
  P.shot(game, "lobby")

  -- 2. The lobby.
  text = across(14, 8, "the Hall's desk")
  L.check(text:find("Battle Hall", 1, true) and text:find("come", 1, true), "the Hall's desk answers (%s)",
    text:sub(1, 80))
  text = across(18, 8, "the Arcade's desk")
  L.check(text:find("Battle Arcade", 1, true), "the Arcade's desk answers (%s)", text:sub(1, 80))
  local Mon = require("src.battle.gen2.Mon")
  save.party = { Mon.new(game.data, "TYPHLOSION", 50), Mon.new(game.data, "AMPHAROS", 50) }
  for _, mon in ipairs(save.party) do mon.hp = 1 end
  L.say("stand-in: a party of two at 1 HP")
  text = across(6, 8, "the nurse")
  local full = #(save.party or {}) > 0
  for _, mon in ipairs(save.party or {}) do if mon.hp ~= mon.maxHp then full = false end end
  L.check(full and text:find("fully healed", 1, true), "the nurse heals (%s)", text:sub(1, 60))
  save.gleamingHall = { streak = 3, record = 12 }
  L.say("stand-in: a Hall streak of 3, record 12")
  text = talk(9, 7, "the records")
  L.check(text:find("Streak: 3", 1, true) and text:find("Record: 12", 1, true), "the records (%s)", text:sub(1, 90))
  save.gleamingHall = nil
  for _, room in ipairs({ Annex.HALL_ROOM, Annex.ARCADE_ROOM }) do
    into(room, Annex.AT.roomLanding[1], Annex.AT.roomLanding[2])
    L.say("stand-in: into %s by warp", room)
    P.shot(game, room:lower())
    into(Annex.LOBBY, Annex.AT.lobbyLanding[1], Annex.AT.lobbyLanding[2])
  end

  -- 3. Out.
  P.walkTo(game, 11, 15)
  W.step(game, "down", true)
  P.settle(game)
  L.check(at(Rogue.ISLE), "out onto the island (%s)", game.world.map.id)
  x, y = cell()
  L.check(y == 24 and (x == 27 or x == 28), "in front of the annex (%d,%d)", x, y)

  -- 4. EXTRAS off: the door is a wall.
  Options.set(save, "extras", false)
  L.say("stand-in: EXTRAS off")
  into(Rogue.ISLE, Rogue.AT.isleLanding[1], Rogue.AT.isleLanding[2])
  P.walkTo(game, 28, 24)
  W.step(game, "up", true)
  P.settle(game)
  x, y = cell()
  L.check(at(Rogue.ISLE) and y == 24, "the annex's door is a wall (%s %d,%d)", game.world.map.id, x, y)
  P.shot(game, "isle-shut")
  P.walkTo(game, 28, 14)
  W.step(game, "up", true)
  P.settle(game)
  L.check(at(Rogue.LOBBY), "Trial Isle's own door still opens (%s)", game.world.map.id)
  Options.set(save, "extras", true)
  L.say("stand-in: EXTRAS on")
  into(Rogue.ISLE, Rogue.AT.isleLanding[1], Rogue.AT.isleLanding[2])
  P.walkTo(game, 28, 24)
  W.step(game, "up", true)
  P.settle(game)
  L.check(at(Annex.LOBBY), "on again, the door opens (%s)", game.world.map.id)
  L.pass("the annex: the island's second building, its lobby, desks, nurse and records, the rooms, and the door shut with EXTRAS off")
end
