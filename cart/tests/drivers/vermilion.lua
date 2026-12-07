-- Phase 13, PR 2: the S.S. Aqua and Vermilion (docs/dev/phase13-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/vermilion.lua
--
-- 1. Elm's S.S. Ticket after the Hall of Fame.
-- 2. The Olivine port: the sailor reads the ticket, the gangway.
-- 3. The cruise: the worried grandpa, a cabin trainer, the granddaughter in
--    the captain's cabin (the fades and the palette routines), the Macho
--    Brace and the arrival; the sailor lets the player out in Vermilion.
-- 4. Vermilion City, the sleeping Snorlax, the Seagallop gate's sailor and
--    the Orange Ticket.
-- 5. Lt. Surge's gym: the fences, the two trash cans (a wrong can first),
--    Surge, the Thunder Badge.
-- 6. Diglett's Cave: the fossil maniac buys a Rare Bone, then to Route 2's
--    mouth and back.
-- 7. Route 6, walked to its gate (Route 11 is behind the Snorlax: PR 5).
--
-- Stand-ins, all logged: the party, the eight Johto badges and the League
-- beaten, the warps to Elm's lab and the Olivine port.
--
-- Chain mode (phase 31, tools/longrun.sh): from league.lua's save in New
-- Bark after the Hall of Fame, walking to Elm's lab and to the Olivine
-- port.  Part 6 is left to stand-in mode: Diglett's Cave is behind the
-- Snorlax until the Poke Flute, so it warps there and back.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "vermilion")

local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  GOT_SS_TICKET_FROM_ELM = 42, BEAT_ELITE_FOUR = 73,
  VERMILION_GYM_SWITCH_1 = 354, VERMILION_GYM_SWITCH_2 = 355, BEAT_LTSURGE = 755,
}

return function(game)
  L.open("vermilion")
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  L.check(world and world.map, "the world is up")
  local function ev(name) return game.world.events:get(EV[name]) and true or false end
  local function has(id) return ((game.save.inventory or {})[id] or 0) > 0 end

  local chained = L.start(game, "vermilion", {
    badges = K.JOHTO, events = { EV.BEAT_ELITE_FOUR }, party = 1, level = 85, partyLevel = 85, settle = W.settle,
    set = function()
      K.party(game)
      K.afterHallOfFame(game)
      save.inventory = save.inventory or {}
      save.inventory.RARE_BONE = 1
      L.say("stand-in: a Rare Bone")
    end,
  })
  world, save = game.world, game.save

  -- 1. Elm's S.S. Ticket.
  if chained then
    P.reach(game, "ELMS_LAB", 5, 6, "up", "Elm's lab")
  else
    L.say("stand-in: warped to Elm's lab, its scene past the starter (6)")
    game.world.mapScenes.ELMS_LAB = 6
    world:warpToMapId("ELMS_LAB", 5, 6, "up"); P.settle(game)
  end
  P.input = function() if game.world.choicebox then return "a" end end
  -- The Johto chain never walks the egg back to the lab (cherrygrove.lua
  -- ends at the rival), so the officer from the theft still stands in
  -- front of Elm: the player talks to Elm from the side then.
  local face = "up"
  if P.npcAt(game.world, 5, 3) then
    face = "right"
    L.say("the officer stands in front of Elm (the egg was never walked back): Elm from the side")
  end
  local elm = P.joined(P.talkFacing(game, 5, 2, face, "Elm") or {})
  P.settle(game)
  P.input = nil
  L.say("Elm: %s", elm:gsub("\n", " "):sub(1, 400))
  L.check(ev("GOT_SS_TICKET_FROM_ELM"), "Elm gave the S.S. Ticket (EVENT_GOT_SS_TICKET_FROM_ELM)")
  L.check(has("S_S_TICKET"), "the S.S. Ticket is in the bag")

  -- 2. The Olivine port.
  P.reach(game, "OLIVINE_PORT", 14, 5, "down", "the Olivine port")
  P.input = function() if game.world.choicebox then return "a" end end
  P.walkTo(game, 7, 7)
  P.settle(game)
  for _ = 1, 3 do
    if game.world.map.id ~= "OLIVINE_PORT" then break end
    P.through(game, "the gangway")
    L.U.wait(30)
  end
  P.input = nil
  P.settle(game)
  L.check(game.world.map.id == "FAST_SHIP_1F", "aboard the S.S. Aqua (%s)", game.world.map.id)
  P.shot(game, "fast-ship")

  -- 3. The cruise.  The worried grandpa stops the player by the cabins
  -- (scene 2: coord events at (24,6) and (25,6)).
  P.input = function() if game.world.choicebox then return "a" end end
  local m = P.mark()
  P.walkTo(game, 24, 6)
  P.settle(game)
  local grandpa = P.joined(P.since(m))
  L.say("grandpa: %s", grandpa:gsub("\n", " "):sub(1, 300))
  L.check(grandpa:find("granddaughter", 1, true) ~= nil, "the worried grandpa's scene")
  -- The captain's cabin is at the deck's west end (its door at (3,15)),
  -- past B1F's on-duty sailor, who keeps the corridor until the lazy
  -- sailor of the NE cabin is found and beaten (Crystal's first trip).
  local function warpAt(x, y)
    for _, w in ipairs(game.world.map.def.warps or {}) do
      if w.x == x and w.y == y then return w end
    end
  end
  P.takeWarp(game, warpAt(30, 14), "FAST_SHIP_B1F")
  m = P.mark()
  local duty = game.world.events:get(1798) and 27 or 26
  P.talkAt(game, duty, 4, "the on-duty sailor")
  P.settle(game)
  local onDuty = P.joined(P.since(m))
  L.say("the on-duty sailor: %s", onDuty:gsub("\n", " "):sub(1, 300))
  L.check(game.world.events:get(58), "told about the lazy sailor (EVENT_FAST_SHIP_INFORMED_ABOUT_LAZY_SAILOR)")
  P.takeWarp(game, warpAt(27, 11), "FAST_SHIP_1F")
  P.takeWarp(game, warpAt(19, 8), "FAST_SHIP_CABINS_NNW_NNE_NE")
  m = P.mark()
  P.talkAt(game, 4, 26, "the lazy sailor")
  P.settle(game)
  L.say("the lazy sailor: %s", P.joined(P.since(m)):gsub("\n", " "):sub(1, 300))
  L.check(game.world.events:get(57), "Sailor Stanly beaten (EVENT_FAST_SHIP_LAZY_SAILOR)")
  P.goTo(game, "FAST_SHIP_1F")
  P.takeWarp(game, warpAt(30, 14), "FAST_SHIP_B1F")
  P.takeWarp(game, warpAt(1, 9), "FAST_SHIP_1F")
  P.takeWarp(game, warpAt(3, 15), "FAST_SHIP_CABINS_SE_SSE_CAPTAINS_CABIN")
  L.check(game.world.map.id == "FAST_SHIP_CABINS_SE_SSE_CAPTAINS_CABIN", "into the captain's cabin (%s)", game.world.map.id)
  P.shot(game, "captains-cabin")
  m = P.mark()
  P.talkAt(game, 2, 25, "the granddaughter")
  P.settle(game)
  local girl = P.joined(P.since(m))
  L.say("the granddaughter: %s", girl:gsub("\n", " "):sub(1, 600))
  L.check(girl:find("Macho Brace", 1, true) ~= nil or has("MACHO_BRACE"), "the grandpa's Macho Brace")
  L.check(girl:find("Vermilion", 1, true) ~= nil, "the ship arrives in Vermilion")
  P.shot(game, "grandpa")
  -- Back on deck, the sailor at the gangway lets the player out.
  P.goTo(game, "FAST_SHIP_1F")
  P.talkAt(game, 25, 2, "the sailor")
  P.settle(game)
  L.check(game.world.map.id == "VERMILION_PORT", "off the ship in the Vermilion port (%s)", game.world.map.id)
  P.input = nil
  P.shot(game, "vermilion-port")

  -- 4. Vermilion City: Lawrence bumps into the player on the way up from
  -- the port (the map's scene 0), the Seagallop gate's sailor hands over the
  -- Orange Ticket, the Snorlax sleeps without the Poke Flute.
  P.input = function() if game.world.choicebox then return "a" end end
  m = P.mark()
  P.goTo(game, "VERMILION_CITY")
  P.settle(game)
  local lawrence = P.joined(P.since(m))
  L.say("Vermilion: %s", lawrence:gsub("\n", " "):sub(1, 400))
  P.shot(game, "vermilion-city")
  P.goTo(game, "SEAGALLOP_FERRY_VERMILION_GATE")
  -- No to the crossing: the Orange Islands are phase 14's.
  P.input = function() if game.world.choicebox then return "b" end end
  m = P.mark()
  P.talkAt(game, 6, 4, "the ferry's sailor")
  P.settle(game)
  local ferry = P.joined(P.since(m))
  L.say("the ferry: %s", ferry:gsub("\n", " "):sub(1, 400))
  L.check(has("ORANGETICKET"), "the Seagallop sailor's Orange Ticket")
  L.check(game.world.map.id == "SEAGALLOP_FERRY_VERMILION_GATE", "the ferry declined, still in the gate")
  P.input = function() if game.world.choicebox then return "a" end end
  P.goTo(game, "VERMILION_CITY")
  m = P.mark()
  P.talkAt(game, 35, 18, "the Snorlax")
  P.settle(game)
  local snorlax = P.joined(P.since(m))
  L.check(snorlax:find("snoring", 1, true) ~= nil or snorlax:find("asleep", 1, true) ~= nil,
    "the Snorlax sleeps without the Poke Flute (%s)", snorlax:gsub("\n", " "):sub(1, 120))

  -- 5. Lt. Surge's gym, behind the cut tree at (13,23).  The two cans the
  -- map's callback sampled are on the save (VermilionGym.lua).
  m = P.mark()
  P.talkAt(game, 13, 23, "the cut tree")
  P.settle(game)
  -- The chain's save may carry an option that cuts without asking: the
  -- tree gone is the check, the text only logged.
  L.say("the cut tree: %s", P.joined(P.since(m)):gsub("\n", " "):sub(1, 160))
  L.check(not P.npcAt(game.world, 13, 23), "Cut on the tree before the gym")
  P.goTo(game, "VERMILION_GYM")
  local cans = game.save.gleamingVermilionCans or {}
  L.check(cans.can1 and cans.can2 and cans.can1 ~= cans.can2, "the callback sampled two cans (%s, %s)",
    tostring(cans.can1), tostring(cans.can2))
  local function fenceUp(x, y) return P.npcAt(game.world, x, y) ~= nil end
  L.check(fenceUp(4, 5) and fenceUp(5, 5) and fenceUp(4, 4) and fenceUp(5, 4), "both fences up")
  local function canCell(n) return 1 + (n % 5) * 2, 7 + math.floor(n / 5) * 2 end
  local function openCan(n, label)
    local x, y = canCell(n)
    local text
    -- A gym trainer who spots the player on the way takes the tap (chain
    -- mode): open the can again after the battle.
    for _ = 1, 2 do
      local mm = P.mark()
      -- From below, from above, else from any side (a gym trainer can
      -- stand on both).
      if not P.talkFacing(game, x, y, "up", label) and not P.talkFacing(game, x, y, "down", label) then
        P.talkAt(game, x, y, label)
      end
      P.settle(game)
      text = P.joined(P.since(mm))
      if text:find("nothing", 1, true) or text:find("Nothing", 1, true) or text:find("switch", 1, true)
          or text:find("locked", 1, true) then break end
    end
    L.say("can %d at (%d,%d): %s", n, x, y, text:gsub("\n", " "):sub(1, 200))
    return text
  end
  local wrong
  for n = 0, 14 do if n ~= cans.can1 and n ~= cans.can2 then wrong = n break end end
  local t = openCan(wrong, "a wrong can")
  L.check(t:find("nothing in", 1, true) ~= nil and not game.world.events:get(EV.VERMILION_GYM_SWITCH_1),
    "a wrong first can: only trash")
  local first, second = cans.can1, cans.can2
  t = openCan(first, "the first can")
  L.check(game.world.events:get(EV.VERMILION_GYM_SWITCH_1) and not fenceUp(4, 5) and not fenceUp(5, 5),
    "the first switch: the first fence is down")
  P.shot(game, "gym-first-fence")
  wrong = nil
  for n = 0, 14 do if n ~= first and n ~= (game.save.gleamingVermilionCans or {}).can2 then wrong = n break end end
  t = openCan(wrong, "a wrong second can")
  L.check(t:find("locked", 1, true) ~= nil, "a wrong second can locks the fence again")
  L.check(not game.world.events:get(EV.VERMILION_GYM_SWITCH_1) and fenceUp(4, 5), "the first fence is back up")
  cans = game.save.gleamingVermilionCans
  openCan(cans.can1, "the first can again")
  openCan(cans.can2, "the second can")
  L.check(game.world.events:get(EV.VERMILION_GYM_SWITCH_2) and not fenceUp(4, 4) and not fenceUp(5, 4),
    "the second switch: both fences down")
  P.shot(game, "gym-open")
  K.heal(game)
  m = P.mark()
  P.talkAt(game, 5, 2, "Lt. Surge")
  P.settle(game)
  local surge = P.joined(P.since(m))
  L.say("Surge: %s", surge:gsub("\n", " "):sub(1, 600))
  L.check(ev("BEAT_LTSURGE") and K.hasKanto(game.save, "THUNDER"), "Surge beaten, the Thunder Badge")
  L.check(has("TM_WILD_CHARGE") or surge:find("Wild Charge", 1, true) ~= nil, "TM57 Wild Charge")
  P.shot(game, "surge")
  P.goTo(game, "VERMILION_CITY")

  -- 6. Diglett's Cave and the fossil maniac.  Vermilion's mouth of the
  -- cave is behind the Snorlax, who wakes only to the Poke Flute (PR 5):
  -- a stand-in warp to the cave's Vermilion end, then down its ladder.
  if not chained then
  L.say("stand-in: the Snorlax blocks the cave until PR 5; warped into its Vermilion end")
  game.world:warpToMapId("DIGLETTS_CAVE", 37, 16, "up"); P.settle(game)
  P.takeWarp(game, warpAt(39, 13), "DIGLETTS_CAVE")
  local money = game.world:money(0)
  m = P.mark()
  local pickedRareBone = false
  local Screens = require("src.ui.Screens")
  P.input = function(top)
    local w = game.world
    if top and top.onChoose and top.items and not pickedRareBone then
      pickedRareBone = true
      top.onChoose("RARE_BONE", 1)
      return nil
    end
    if w.choicebox then return "a" end
  end
  P.talkAt(game, 11, 15, "the fossil maniac")
  P.settle(game)
  P.input = function() if game.world.choicebox then return "a" end end
  local maniac = P.joined(P.since(m))
  L.say("the fossil maniac: %s", maniac:gsub("\n", " "):sub(1, 600))
  L.check(pickedRareBone, "the pack opened as a chooser")
  L.check(maniac:find("5000", 1, true) ~= nil, "he offers ¥5000 for the Rare Bone")
  L.say("Rare Bones left: %s", tostring((game.save.inventory or {}).RARE_BONE))
  -- The trainers on the way paid too: at least the ¥5000 more.
  L.check(not has("RARE_BONE") and game.world:money(0) >= math.min(999999, money + 5000)
    and maniac:find("thanks", 1, true) ~= nil, "the bone sold: ¥%d -> ¥%d", money, game.world:money(0))
  P.goTo(game, "ROUTE_2_NORTH")
  L.check(game.world.map.id == "ROUTE_2_NORTH", "through the cave to Route 2 (%s)", game.world.map.id)
  P.shot(game, "route-2")
  P.input = nil

  -- 7. Route 6, to its gate.
  L.say("stand-in: back to Vermilion City from Route 2 (the cave's way back is behind the Snorlax)")
  game.world:warpToMapId("VERMILION_CITY", 10, 6, "up"); P.settle(game)
  end
  P.input = function() if game.world.choicebox then return "a" end end
  P.leave(game, "up", "ROUTE_6")
  L.check(game.world.map.id == "ROUTE_6", "north to Route 6 (%s)", game.world.map.id)
  P.goTo(game, "ROUTE_6_SAFFRON_GATE")
  L.check(game.world.map.id == "ROUTE_6_SAFFRON_GATE", "Route 6's gate to Saffron (%s)", game.world.map.id)
  P.shot(game, "route-6-gate")
  -- Route 11 is east of the Snorlax (35,18), who fills the two rows that
  -- reach the city's east edge: it is walked in PR 5, with the Poke Flute.
  P.input = nil

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.pass(chained and "chain: the S.S. Aqua and Vermilion" or "the S.S. Aqua and Vermilion")
end
