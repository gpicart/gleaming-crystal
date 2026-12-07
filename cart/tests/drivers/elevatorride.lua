-- A real ride in Goldenrod's department store elevator: the button's own
-- script (`elevator`, `closetext`, `pause 5`, `playsound SFX_ELEVATOR`,
-- `earthquake 60`, `waitsfx`), the menu answered with the keys.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/elevatorride.lua
--
-- Checks: the rumble (Sfx_Elevator) starts after a ride to another floor,
-- the doors lead to the floor picked, and picking the floor you are on
-- plays no rumble.  Every gated sound the ride asks for is logged with
-- whether it started.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local ELEVATOR = "GOLDENROD_DEPT_STORE_ELEVATOR"

local function settle(game)
  for _ = 1, 600 do
    local w = game.world
    local busy = w and (w.mapSetup or (w.vm and w.vm.running and w.vm:running()) or w.textbox or w.choicebox)
    local top = game.stack:top()
    if w and not busy and not (top and top.floors) then return end
    L.U.wait(2)
  end
end

return function(game)
  L.open("elevatorride")
  L.game = game
  L.U.wait(30)
  local world = game.world
  world.checkTrainerBattle = function() return false end
  local Sound = require("src.core.Sound")
  local asked = {}
  local play = Sound.play
  Sound.play = function(data, name)
    local src = play(data, name)
    local resolved = Sound.resolve(data, name)
    asked[#asked + 1] = { name = resolved, started = src ~= nil }
    L.say("sfx %s %s", resolved, src and "started" or "DROPPED")
    return src
  end
  local function heard(name)
    for _, a in ipairs(asked) do if a.name == name and a.started then return true end end
    return false
  end
  local function askedFor(name)
    for _, a in ipairs(asked) do if a.name == name then return true end end
    return false
  end

  -- The button: the elevator map's one bg event.
  world:warpToMapId(ELEVATOR, 1, 2, "up")
  settle(game)
  L.check(world.map and world.map.id == ELEVATOR, "in the elevator")
  local button
  for _, bg in ipairs(world.map.def and world.map.def.bgEvents or {}) do button = bg end
  L.check(button ~= nil, "the elevator has its button")
  L.say("button at %s,%s", tostring(button and button.x), tostring(button and button.y))

  local function ride(fromMap, downs)
    asked = {}
    world.backupMapId = fromMap
    world:warpToMapId(ELEVATOR, button.x, button.y + 1, "up")
    settle(game)
    world.backupMapId = fromMap
    L.U.tap(game, "a")
    L.waitFor("the elevator menu", function()
      local top = game.stack:top()
      return top ~= nil and top.floors ~= nil
    end, 300)
    local menu = game.stack:top()
    L.say("menu: %d floors, cursor %s, now on %s", #menu.floors, tostring(menu.index), tostring(menu.origin))
    if downs == 0 then
      -- The floor you are on: put the cursor there.
      while menu.index > (menu.origin or 1) do L.U.tap(game, "up"); L.U.wait(4) end
      while menu.index < (menu.origin or 1) do L.U.tap(game, "down"); L.U.wait(4) end
    end
    for _ = 1, downs do L.U.tap(game, "down"); L.U.wait(4) end
    L.say("picked row %s", tostring(menu.index))
    L.U.tap(game, "a")
    for _ = 1, 240 do L.U.wait(1) end
    settle(game)
    return world.backupWarp
  end

  local warp = ride("GOLDENROD_DEPT_STORE_1F", 3)
  L.say("rode to %s", tostring(warp and warp.map))
  L.check(warp and warp.map ~= "GOLDENROD_DEPT_STORE_1F", "a ride to another floor")
  L.check(askedFor("Sfx_Elevator"), "the script asks for the rumble")
  L.check(heard("Sfx_Elevator"), "and the rumble plays")

  ride("GOLDENROD_DEPT_STORE_1F", 0)
  L.check(not askedFor("Sfx_Elevator"), "staying on the same floor plays no rumble")
  L.pass("the elevator rides with its rumble")
end
