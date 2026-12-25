-- The Elite Four opens the Unown door (cart/runtime/UnownDoor.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/unowndoor.lua
--
-- 1. Before the League: Route 47's tower door is rock (a step up from
--    below it stays on Route 47).
-- 2. EXTRAS Off, the League beaten: still rock (Polished's, the Unown only).
-- 3. EXTRAS on, the League beaten: on arrival the event is set and the step
--    up enters the Embedded Tower.
-- 4. The Ruins of Alph from outside: the small chamber's door open, the
--    step up enters it.
-- 5. The scientist with all 28 Unown and the door already open: the Unown
--    Doll, the climax marked done, no earthquake and no walk outside.
--
-- Stand-ins, all logged: the League beaten (73), EXTRAS, the Unown caught
-- (save.unownDex), the scientist shown (1753 cleared), the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "unowndoor")

return function(game)
  L.open("unowndoor")
  L.game = game
  L.U.wait(30)
  local save = game.save
  local Door = require("mods.gleaming_crystal.runtime.UnownDoor")
  local Options = require("mods.gleaming_crystal.runtime.Options")
  local Announce = require("mods.gleaming_crystal.runtime.Announce")
  Announce.state.off = true
  P.input = function() if game.world.choicebox then return "b" end end
  local ev = game.world.events

  -- Below the tower's door, facing it, and one step up.
  local function tower(label)
    game.world:warpToMapId("ROUTE_47", 8, 24, "up")
    P.settle(game)
    L.say("stand-in: warped below the Embedded Tower's door (%s)", label)
    P.shot(game, "route47-" .. label)
    W.step(game, "up", true)
    P.settle(game)
    L.U.wait(30)
    P.settle(game)
    return game.world.map.id
  end

  Options.set(save, "extras", true)
  ev:set(Door.EVENT_BEAT_ELITE_FOUR, false)
  ev:set(Door.EVENT_DOOR_OPENED, false)
  L.say("stand-in: EXTRAS on, the League not beaten, the door shut")
  L.check(tower("before") == "ROUTE_47", "before the League: the door is rock (%s)", game.world.map.id)
  L.check(not ev:get(Door.EVENT_DOOR_OPENED), "the event not set")

  Options.set(save, "extras", false)
  ev:set(Door.EVENT_BEAT_ELITE_FOUR, true)
  L.say("stand-in: EXTRAS Off, the League beaten")
  L.check(tower("extras-off") == "ROUTE_47", "EXTRAS Off: still rock (%s)", game.world.map.id)
  L.check(not ev:get(Door.EVENT_DOOR_OPENED), "the event not set")

  Options.set(save, "extras", true)
  L.say("stand-in: EXTRAS on")
  local into = tower("league")
  L.check(ev:get(Door.EVENT_DOOR_OPENED), "the League opened it (702 set)")
  L.check(into == "EMBEDDED_TOWER", "the step up enters the Embedded Tower (%s)", tostring(into))
  P.shot(game, "embedded-tower")

  -- 4. The Ruins of Alph's small chamber (warp 11,11 outside).
  game.world:warpToMapId("RUINS_OF_ALPH_OUTSIDE", 11, 12, "up")
  P.settle(game)
  L.say("stand-in: warped below the Ruins of Alph's small chamber")
  P.shot(game, "ruins-outside")
  W.step(game, "up", true)
  P.settle(game)
  L.U.wait(30)
  P.settle(game)
  L.check(game.world.map.id == "RUINS_OF_ALPH_SINJOH_CHAMBER", "the small chamber is open (%s)", game.world.map.id)

  -- 5. The scientist, the door already open.
  save.unownDex = {}
  for i = 1, 28 do save.unownDex[i] = i end
  ev:set(1753, false) -- EVENT_RUINS_OF_ALPH_RESEARCH_CENTER_SCIENTIST: he stands at his desk
  ev:set(Door.EVENT_UNOWN_DOLL, false)
  ev:set(Door.EVENT_CLIMAX_DONE, false)
  L.say("stand-in: all 28 Unown caught, the scientist at his desk, no doll yet")
  game.world:warpToMapId("RUINS_OF_ALPH_RESEARCH_CENTER", 4, 6, "up")
  P.settle(game)
  local said = P.talkAt(game, 4, 5, "the scientist") or ""
  L.U.wait(60)
  P.settle(game)
  said = type(said) == "table" and table.concat(said, " / ") or tostring(said)
  L.say("the scientist: %s", said:gsub("\n", " "):sub(1, 400))
  L.check(ev:get(Door.EVENT_UNOWN_DOLL), "the Unown Doll given (590)")
  L.check(ev:get(Door.EVENT_CLIMAX_DONE), "the climax marked done (2190)")
  L.check(not ev:get(2189), "no climax scene waiting outside (2189)")
  L.check(game.world.map.id == "RUINS_OF_ALPH_RESEARCH_CENTER", "still in the Research Center (%s)", game.world.map.id)
  L.check(not said:find("THAT?!", 1, true), "no second quake")
  P.shot(game, "scientist")

  P.input = nil
  L.pass("the Unown door: shut before the League and with EXTRAS Off, open after it, the scientist's doll without a quake")
end
