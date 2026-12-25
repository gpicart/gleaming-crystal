-- The ROM scripts the cart corrects (cart/runtime/RomScriptFixes.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/romscriptfixes.lua
--
-- 1. Elm, told by phone that the Egg hatched, without Togepi: "I thought the
--    Egg hatched".
-- 2. The same with Togepi in the party: he sees it and gives the souvenir,
--    and does not ask where it is.
-- 3. Pewter's fossil scientist with the party and every box full: he
--    refuses and the Old Amber stays in the Bag.
-- 4. The same with a free place in Box 1: the Aerodactyl, and no Old Amber.
--
-- Stand-ins, all logged: the party, the events, the warps, the boxes, the
-- Old Amber.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "romscriptfixes")
local Mon = require("src.battle.gen2.Mon")

-- Polished 3.2.3's event flags (constants/event_flags.asm, counted from 0).
local EV = { SS_TICKET = 42, SHOWED_TOGEPI = 89, SOUVENIR = 90, TOLD_ELM = 121, MASTER_BALL = 126, WANTS_BATTLE = 127 }

local function talk(game, x, y, label)
  local mark = P.mark()
  P.talkAt(game, x, y, label)
  P.settle(game)
  local said = P.joined(P.since(mark)):gsub("\n", " ")
  L.say("%s: %s", label, said:sub(1, 600))
  return said
end

local function elm(game)
  local save, world, events = game.save, game.world, game.world.events
  save.party = { Mon.new(game.data, "RATTATA", 20) }
  for _, id in ipairs({ EV.SHOWED_TOGEPI, EV.SOUVENIR, EV.WANTS_BATTLE }) do events:set(id, false) end
  for _, id in ipairs({ EV.TOLD_ELM, EV.SS_TICKET, EV.MASTER_BALL }) do events:set(id, true) end
  world.mapScenes.ELMS_LAB = 6
  world:warpToMapId("ELMS_LAB", 5, 4, "up")
  P.settle(game)
  L.say("stand-in: warped into Elm's lab, told by phone that the Egg hatched, no Togepi")
  local said = talk(game, 5, 2, "Elm, no Togepi")
  L.check(said:find("thought the Egg", 1, true) ~= nil, "1: he thought the Egg hatched")
  L.check(not events:get(EV.SHOWED_TOGEPI), "1: Togepi not shown")

  save.party[2] = Mon.new(game.data, "TOGEPI", 5, { otId = save.player and save.player.id, ot = save.player and save.player.name })
  L.say("stand-in: a Togepi of the player's in the party")
  said = talk(game, 5, 2, "Elm, with Togepi")
  L.check(events:get(EV.SHOWED_TOGEPI), "2: Togepi shown")
  L.check(events:get(EV.SOUVENIR), "2: the souvenir given")
  L.check(not said:find("thought the Egg", 1, true), "2: he does not ask where it is")
end

local function fossil(game, Storage)
  local save, bag = game.save, game.save.inventory
  save.party = {}
  for i = 1, 6 do save.party[i] = Mon.new(game.data, "RATTATA", 20) end
  for box = 1, Storage.NUM_BOXES do
    local list = Storage.list(save, box)
    for i = #list + 1, Storage.MONS_PER_BOX do list[i] = Mon.new(game.data, "RATTATA", 5) end
    Storage.grid(save, box)
  end
  bag.OLD_AMBER = 1
  game.world:warpToMapId("PEWTER_MUSEUM_OF_SCIENCE_1F", 17, 4, "up")
  P.settle(game)
  L.say("stand-in: warped into Pewter's museum with an Old Amber, the party and every box full")
  P.input = function() if game.world.choicebox then return "a" end end
  local said = talk(game, 18, 3, "the scientist, no room")
  L.check(said:find("full, too", 1, true) ~= nil, "3: he says there is no room")
  L.check(bag.OLD_AMBER == 1, "3: the Old Amber stays in the Bag (%s)", tostring(bag.OLD_AMBER))

  local list = Storage.list(save, 1)
  list[#list] = nil
  L.say("stand-in: one place free in Box 1")
  P.input = function()
    if not game.world.choicebox then return end
    return (game.world.lastText or ""):lower():find("nickname", 1, true) and "b" or "a"
  end
  talk(game, 18, 3, "the scientist, with room")
  P.input = nil
  L.check((bag.OLD_AMBER or 0) == 0, "4: the Old Amber is gone (%s)", tostring(bag.OLD_AMBER))
  local got
  for _, mon in ipairs(Storage.list(save, 1)) do if mon.species == "AERODACTYL" then got = mon end end
  L.check(got ~= nil, "4: the Aerodactyl is in Box 1")
end

return function(game)
  L.open("romscriptfixes")
  L.game = game
  L.U.wait(30)
  elm(game)
  fossil(game, require("mods.gleaming_crystal.runtime.Storage"))
  L.pass("Elm sees Togepi and does not ask for it; the fossil is taken only with the Pokemon given")
end
