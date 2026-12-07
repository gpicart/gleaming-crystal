-- Phase 21, PR 5: the bed in the running game
-- (docs/dev/phase21-plan.md, cart/runtime/Bed.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/bed.lua
--
--   1. In the player's room, A on the bed asks "Sleep until…"; NIGHT at
--      noon: the fade, the clock at 21:00 of the same weekday, the night's
--      colours, the party not healed.
--   2. MORNING at night: 6:00 of the next day (the game's clock moves
--      forward, past midnight); NIGHT again at night:
--      "It's already night!"; CANCEL leaves the clock.
--
-- Stand-ins, all logged: the warp, the clock set to noon first, a hurt
-- party, the menu's answer pressed by the cursor.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local Mon = require("src.battle.gen2.Mon")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("bed")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local Bed = cartModule(game, "Bed")
  local Clock = require("src.core.gen2.Clock")

  local mon = Mon.new(data, "TOTODILE", 10, {})
  mon.hp = 5
  save.party = { mon }
  Clock.setTime(save, 12, 0)
  local weekday = Clock.weekday(save)
  world:warpToMapId(Bed.MAP, 1, 4, "left")
  L.U.wait(90)
  L.say("stand-in: noon, a Totodile at 5 HP, by the bed")

  -- Sleeps choosing menu row `row` (1-based; 5 is CANCEL).
  local function sleep(row, label, shot)
    W.step(game, "left", true)
    local since = world.lastText or false
    L.U.tap(game, "a")
    local menuSeen = false
    local pages, last = {}, since
    for _ = 1, 2400 do
      if world.lastText ~= last and world.lastText ~= nil then
        last = world.lastText
        pages[#pages + 1] = last
      end
      local top = game.stack:top()
      if not menuSeen and top and top.header and top.header.items then
        menuSeen = true
        L.U.wait(10)
        if shot then L.U.shot(game, L.out .. "/" .. shot) end
        for _ = 2, row do L.U.tap(game, "down"); L.U.wait(4) end
        L.U.tap(game, "a")
      elseif W.waiting(world) then
        L.U.tap(game, "a")
        L.U.wait(6)
      elseif not world:busy() and menuSeen then
        break
      end
      L.U.wait(1)
    end
    L.U.wait(40)
    L.check(menuSeen, "%s: the menu", label)
    return Bed.state.last, table.concat(pages, " | ")
  end

  local result, text = sleep(4, "NIGHT at noon", "bed-1-menu.png")
  L.say("night: %s (%s)", tostring(result), text)
  L.check(result == "night", "slept until night")
  L.check(Clock.hour(save) == 21, "21:00 (%d)", Clock.hour(save))
  L.check(Clock.weekday(save) == weekday, "the same weekday")
  L.check(mon.hp == 5, "the party is not healed")
  L.U.shot(game, L.out .. "/bed-2-night.png")

  result = sleep(1, "MORNING at night")
  L.check(result == "morning" and Clock.hour(save) == 6, "slept until morning (%s, %d)", tostring(result),
    Clock.hour(save))
  L.check(Clock.weekday(save) == (weekday + 1) % 7, "past midnight: the next weekday (game-clock-plan.md, PR 2)")
  L.U.shot(game, L.out .. "/bed-3-morning.png")

  result, text = sleep(1, "MORNING in the morning")
  L.check(result == "already" and text:find("already", 1, true), "already morning (%s)", text)
  result = sleep(5, "CANCEL")
  L.check(result == "cancel" and Clock.hour(save) == 6, "CANCEL leaves the clock")

  L.pass("the bed: night at noon, morning at night on the next day, no heal, already, cancel")
end
