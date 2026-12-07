-- Phase 13, PR 4: Cerulean, the Power Plant and Misty (docs/dev/phase13-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/cerulean.lua
--
-- 1. Route 5 to Cerulean City; Route 9 to Route 10 and the Power Plant:
--    the manager's generator was robbed.
-- 2. Back in Cerulean, the Rocket runs out of Misty's gym.
-- 3. Route 24's grunt (the bridges' routines on the way) tells of the
--    Machine Part; Route 25 to the Cape, Misty's date interrupted, Bill's
--    house.
-- 4. The Machine Part in the gym's pool; the Power Plant restored and the
--    manager's TM.
-- 5. Misty back in her gym: the Cascade Badge and TM63.
-- 6. Rock Tunnel to Route 10's south end (Dim Cave's mouth on the Cape in 3).
--
-- Stand-ins, all logged: the party, the League beaten, the warp to Route 5.
--
-- Chain mode (phase 31, tools/longrun.sh): from vermilion.lua's save at
-- Route 6's gate, walked through Saffron to Route 5 (the story's way: the
-- power comes back before Saffron's Magnet Train, so Cerulean goes first).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "cerulean")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  LEARNED_ABOUT_MACHINE_PART = 313, MET_MANAGER_AT_POWER_PLANT = 315,
  MET_ROCKET_GRUNT_AT_CERULEAN_GYM = 316, RESTORED_POWER_TO_KANTO = 318, GOT_TM63_WATER_PULSE = 335,
  FOUND_MACHINE_PART_IN_CERULEAN_GYM = 440, BEAT_MISTY = 754, BEAT_ROCKET_GRUNTM_31 = 943,
  TRAINERS_IN_CERULEAN_GYM = 2021,
}

return function(game)
  L.open("cerulean")
  L.U.wait(30)
  local world, save = game.world, game.save
  L.check(world and world.map, "the world is up")
  local function ev(name) return game.world.events:get(EV[name]) and true or false end
  local function has(id) return ((game.save.inventory or {})[id] or 0) > 0 end
  local function text(m) return P.joined(P.since(m)) end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end
  P.input = function() if game.world.choicebox then return "a" end end
  -- The routes' cut trees (Route 9's mouth, Route 25, Route 10's row) fall
  -- to the party's Cut on the way.
  local function leave(dir, to)
    K.cutTrees(game, W, P)
    return P.leave(game, dir, to)
  end

  local chained = L.start(game, "cerulean", {
    badges = K.JOHTO, kantoBadges = { "THUNDER" }, party = 1, level = 85, partyLevel = 85, settle = W.settle,
    set = function()
      K.party(game)
      K.afterHallOfFame(game)
    end,
  })
  world, save = game.world, game.save

  -- 1. To Cerulean, and the Power Plant's manager.
  P.reach(game, "ROUTE_5", 9, 29, "up", "Route 5, north of Saffron's gate")
  local standInsBefore = #P.standIns
  leave("up", "CERULEAN_CITY")
  L.check(game.world.map.id == "CERULEAN_CITY", "north to Cerulean City (%s)", game.world.map.id)
  P.shot(game, "cerulean-city")
  leave("right", "ROUTE_9")
  leave("right", "ROUTE_10_NORTH")
  L.check(game.world.map.id == "ROUTE_10_NORTH", "Route 9 to Route 10 (%s)", game.world.map.id)
  -- The Power Plant's door is across Route 10's river: Surf down it.
  P.voyage(game, 3, 52)
  P.goTo(game, "POWER_PLANT")
  local m = P.mark()
  P.talkAt(game, 14, 10, "the manager")
  P.settle(game)
  L.say("the manager: %s", short(text(m), 400))
  L.check(ev("MET_MANAGER_AT_POWER_PLANT"), "the manager's generator was robbed (EVENT_MET_MANAGER_AT_POWER_PLANT)")
  P.shot(game, "power-plant")
  -- The officer's phone call on the way out (the map's scene 1).
  m = P.mark()
  P.goTo(game, "ROUTE_10_NORTH")
  L.say("the way out: %s", short(text(m), 300))

  -- 2. The Rocket in Misty's gym.
  P.voyage(game, 1, 20)
  leave("left", "ROUTE_9")
  leave("left", "CERULEAN_CITY")
  m = P.mark()
  P.goTo(game, "CERULEAN_GYM")
  P.settle(game)
  L.say("the gym: %s", short(text(m), 400))
  L.check(ev("MET_ROCKET_GRUNT_AT_CERULEAN_GYM"),
    "the Rocket runs out of the gym (EVENT_MET_ROCKET_GRUNT_AT_CERULEAN_GYM)")
  P.goTo(game, "CERULEAN_CITY")

  -- 3. Route 24's grunt, the Cape, Bill's house.
  leave("up", "ROUTE_24")
  L.check(game.world.map.id == "ROUTE_24", "north to Route 24 (%s)", game.world.map.id)
  m = P.mark()
  if P.npcAt(game.world, 21, 25) then P.talkAt(game, 21, 25, "the Route 24 grunt") end
  P.settle(game)
  L.say("the grunt: %s", short(text(m), 500))
  L.check(ev("BEAT_ROCKET_GRUNTM_31") and ev("LEARNED_ABOUT_MACHINE_PART"),
    "the grunt beaten, the Machine Part told of")
  P.shot(game, "route-24")
  leave("right", "ROUTE_25")
  -- The Nugget Bridge's end: Super Nerd Pat, then Kevin, who steps aside
  -- after his battle (Route25.asm, TrainerCooltrainermKevin).
  if P.npcAt(game.world, 25, 7) then P.talkAt(game, 25, 7, "Super Nerd Pat") end
  P.settle(game)
  m = P.mark()
  if P.npcAt(game.world, 30, 8) then P.talkAt(game, 30, 8, "Kevin") end
  P.settle(game)
  L.say("Kevin: %s", short(text(m), 300))
  L.check(not P.npcAt(game.world, 30, 8), "Kevin beaten at the bridge's end")
  leave("right", "CERULEAN_CAPE")
  L.check(game.world.map.id == "CERULEAN_CAPE", "Route 25 to the Cape (%s)", game.world.map.id)
  m = P.mark()
  P.walkTo(game, 9, 12)
  P.settle(game)
  L.say("the date: %s", short(text(m), 400))
  L.check(not ev("TRAINERS_IN_CERULEAN_GYM"), "Misty's date interrupted: she is back in her gym")
  P.shot(game, "cape")
  P.goTo(game, "BILLS_HOUSE")
  L.check(game.world.map.id == "BILLS_HOUSE", "Bill's house (%s)", game.world.map.id)
  P.goTo(game, "CERULEAN_CAPE")
  -- Dim Cave's mouth across the Cape's bay (its floors climb to Route
  -- 10's top): Surf over, in, out, and back over.
  P.voyage(game, 38, 28)
  P.goTo(game, "DIM_CAVE_2F")
  L.check(game.world.map.id == "DIM_CAVE_2F", "into Dim Cave from the Cape (%s)", game.world.map.id)
  P.shot(game, "dim-cave")
  -- Magneton evolves into Magnezone in Dim Cave (EVOLVE_LOCATION, DIM_CAVE),
  -- read from the live map's landmark.
  local Evolutions = require("mods.gleaming_crystal.runtime.Evolutions")
  local entry = { method = "EVOLVE_LOCATION", into = "MAGNEZONE" }
  L.check(Evolutions.METHODS.EVOLVE_LOCATION.check(entry, { species = "MAGNETON" }, {}),
    "Magneton can evolve here (Dim Cave's landmark)")
  P.goTo(game, "CERULEAN_CAPE")
  P.voyage(game, 2, 7)
  leave("left", "ROUTE_25")
  leave("left", "ROUTE_24")
  -- Route 24's bridge from its north end: the coord event at (20,15)
  -- (scene 0) puts the bridge underfoot (Route24_UnderfootBridgeAsm), and
  -- then it can be walked down.
  P.walkTo(game, 20, 15)
  P.settle(game)
  L.check(game.world.mapScenes.ROUTE_24 == 1 or game.world.map:isWalkableCell(20, 16),
    "on the bridge: its blocks underfoot (scene %s)", tostring(game.world.mapScenes.ROUTE_24))
  leave("down", "CERULEAN_CITY")

  -- 4. The Machine Part in the pool, the Power Plant restored.
  P.goTo(game, "CERULEAN_GYM")
  m = P.mark()
  local looked = false
  -- Until the part is in the bag, not one look per side: a swimmer who
  -- sees the player on the way fights first, and the look after that
  -- battle can face nothing (phase 32: "the Machine Part in the pool"
  -- failed once).
  for round = 1, 3 do
    if has("MACHINE_PART") then break end
    if round > 1 then L.say("the pool: no part yet, looked again (round %d)", round) end
    for _, f in ipairs({ { "up" }, { "left" }, { "right" }, { "down" } }) do
      if not has("MACHINE_PART") then
        looked = P.talkFacing(game, 3, 8, f[1], "the pool") or looked
        P.settle(game)
      end
    end
  end
  L.say("the pool: %s", short(text(m), 300))
  L.check(has("MACHINE_PART") and ev("FOUND_MACHINE_PART_IN_CERULEAN_GYM"), "the Machine Part in the pool")
  P.goTo(game, "CERULEAN_CITY")
  leave("right", "ROUTE_9")
  leave("right", "ROUTE_10_NORTH")
  P.voyage(game, 3, 52)
  P.goTo(game, "POWER_PLANT")
  m = P.mark()
  -- The tutors are free (FreeTutors.lua), so he goes on to offer Zap
  -- Cannon at once: NO, or his tutor's party screen waits for a pick.
  local yes = P.input
  P.input = function() if game.world.choicebox then return "b" end end
  P.talkAt(game, 14, 10, "the manager")
  P.settle(game)
  P.input = yes
  local manager = text(m)
  L.say("the manager: %s", short(manager, 600))
  L.check(ev("RESTORED_POWER_TO_KANTO") and not has("MACHINE_PART"),
    "the power restored (EVENT_RESTORED_POWER_TO_KANTO)")
  P.goTo(game, "ROUTE_10_NORTH")

  -- 5. Misty.
  P.voyage(game, 1, 20)
  leave("left", "ROUTE_9")
  leave("left", "CERULEAN_CITY")
  P.goTo(game, "CERULEAN_GYM")
  K.heal(game)
  -- The move against the foe in front, in both modes (phase 32: with the
  -- first move a turn, Lapras's Ice Beam lost to her Lapras on some rolls).
  m = P.mark()
  -- A loss (the driver does not switch: a Pidgeot left in against her
  -- Lanturn) is tried again, healed, from the Center it whites out to.
  P.boss(game, "Misty", {
    fight = function() P.talkAt(game, 5, 3, "Misty") end,
    won = function() return ev("BEAT_MISTY") end,
  })
  local misty = text(m)
  L.say("Misty: %s", short(misty, 600))
  L.check(ev("BEAT_MISTY") and K.hasKanto(save, "CASCADE"), "Misty beaten, the Cascade Badge")
  L.check(ev("GOT_TM63_WATER_PULSE"), "TM63 Water Pulse")
  P.shot(game, "misty")
  P.goTo(game, "CERULEAN_CITY")

  -- 6. Rock Tunnel, from Route 10's river bank to its south end.
  leave("right", "ROUTE_9")
  leave("right", "ROUTE_10_NORTH")
  K.cutTrees(game, W, P)
  P.goTo(game, "ROCK_TUNNEL_1F")
  P.shot(game, "rock-tunnel")
  local within = { ROCK_TUNNEL_1F = true, ROCK_TUNNEL_B1F = true, ROUTE_10_SOUTH = true }
  P.climb(game, "ROUTE_10_SOUTH", within)
  L.check(game.world.map.id == "ROUTE_10_SOUTH", "through Rock Tunnel to Route 10's south end (%s)", game.world.map.id)
  P.input = nil

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.check(#P.standIns == standInsBefore, "no stand-in on the way")
  L.pass(chained and "chain: Cerulean, the Power Plant and Misty" or "Cerulean, the Power Plant and Misty")
end
