-- Phase 13, PR 6: Fuchsia, the Safari Zone and the south
-- (docs/dev/phase13-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/fuchsia.lua
--
-- 1. Route 16 to the Cycling Road's gate (the Bicycle check), Route 17
--    downhill on the bike, Route 18 and its gate to Fuchsia City.
-- 2. Janine's gym (the variable sprites of her four doubles): the Marsh
--    Badge and TM66 Poison Jab.
-- 3. The Safari Zone's gate and hub (no Safari Game in 3.2.3: the warden
--    is away).
-- 4. Route 19's gate, its rocks shut until the Seafoam Islands' cave-in,
--    and the beach house: Victor wants a surfing Pikachu
--    (CheckForSurfingPikachu).
-- 5. Back north by Routes 15, 14, 13 and 12 to Lavender; Route 13's old
--    man cannot see Lucky Island (CheckIfTrendyPhraseIsLucky).
--
-- Stand-ins, all logged: the party, the League beaten, the Bicycle
-- (Goldenrod's), TM Rock Smash (Ecruteak's), Route 19's rocks cleared
-- (Seafoam, PR 7), a Pikachu with Surf for Victor, the warp to Celadon.
--
-- Chain mode (phase 31, tools/longrun.sh): from celadon.lua's save, with
-- Goldenrod's Bicycle and Ecruteak's TM; the Pikachu and Route 19's rocks
-- stay stand-ins (no surfing Pikachu event in the story).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "fuchsia")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = { CINNABAR_ROCKS_CLEARED = 328, GOT_TM66_POISON_JAB = 338, BEAT_JANINE = 757, BEAT_VICTOR = 1486 }

return function(game)
  L.open("fuchsia")
  L.U.wait(30)
  local world, save = game.world, game.save
  L.check(world and world.map, "the world is up")
  local Items = require("mods.gleaming_crystal.runtime.Items")
  local function ev(name) return game.world.events:get(EV[name]) and true or false end
  local function text(m) return P.joined(P.since(m)) end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end
  local yesno = {}
  P.input = function()
    if game.world.choicebox then
      local yes = table.remove(yesno, 1)
      if yes == false then return "b" end
      return "a"
    end
  end
  local function leave(dir, to)
    K.cutTrees(game, W, P)
    K.smashRocks(game, W, P)
    return P.leave(game, dir, to)
  end
  local function goTo(to)
    K.cutTrees(game, W, P)
    K.smashRocks(game, W, P)
    return P.goTo(game, to)
  end

  local chained = L.start(game, "fuchsia", {
    badges = K.JOHTO, party = 1, level = 85, partyLevel = 85, settle = W.settle,
    set = function()
      K.party(game)
      K.afterHallOfFame(game)
      save.inventory[Items.engineId("BICYCLE")] = 1
      L.say("stand-in: the Bicycle (Goldenrod's)")
      save.inventory.TM_ROCK_SMASH = 1
      L.say("stand-in: TM Rock Smash (Ecruteak's; Route 19's rocks)")
    end,
  })
  world, save = game.world, game.save
  if chained then
    L.check((save.inventory[Items.engineId("BICYCLE")] or 0) > 0, "chain: the Bicycle from Goldenrod")
  end
  P.reach(game, "CELADON_CITY", 20, 10, "down", "Celadon City")
  local standInsBefore = #P.standIns

  -- 1. The Cycling Road.
  leave("left", "ROUTE_16_NORTHEAST")
  goTo("ROUTE_16_17_GATE")
  L.check(game.world.map.id == "ROUTE_16_17_GATE", "the Cycling Road's gate (%s)", game.world.map.id)
  goTo("ROUTE_16_SOUTH")
  L.check(game.world.map.id == "ROUTE_16_SOUTH", "through the gate on the Bicycle (%s)", game.world.map.id)
  leave("down", "ROUTE_17")
  L.check(game.world.map.id == "ROUTE_17", "onto the Cycling Road (%s, %s)", game.world.map.id,
    tostring(game.world.playerState))
  L.say("on Route 17: %s", tostring(game.world.playerState))
  P.shot(game, "cycling-road")
  K.rideDown(game, W, P, "ROUTE_18_WEST")
  goTo("ROUTE_18_GATE")
  goTo("ROUTE_18_EAST")
  leave("right", "FUCHSIA_CITY")
  L.check(game.world.map.id == "FUCHSIA_CITY", "east to Fuchsia City (%s)", game.world.map.id)
  P.shot(game, "fuchsia-city")

  -- 2. Janine.
  goTo("FUCHSIA_GYM")
  L.check(game.world.map.id == "FUCHSIA_GYM", "Janine's gym (%s)", game.world.map.id)
  local doubles = 0
  for _, c in ipairs({ { 1, 10 }, { 5, 11 }, { 9, 4 }, { 4, 2 } }) do
    if P.npcAt(game.world, c[1], c[2]) then doubles = doubles + 1 end
  end
  L.check(doubles == 4, "her four doubles stand in the gym (%d)", doubles)
  P.shot(game, "fuchsia-gym")
  K.heal(game)
  local m = P.mark()
  -- Phase 34, PR 3: a loss is fought again, healed.
  P.boss(game, "Janine", {
    fight = function() P.talkAt(game, 5, 7, "Janine") end,
    won = function() return ev("BEAT_JANINE") end,
  })
  L.say("Janine: %s", short(text(m), 600))
  L.check(ev("BEAT_JANINE") and K.hasKanto(save, "MARSH"), "Janine beaten, the Marsh Badge")
  L.check(ev("GOT_TM66_POISON_JAB"), "TM66 Poison Jab")
  goTo("FUCHSIA_CITY")

  -- 3. The Safari Zone.
  goTo("SAFARI_ZONE_FUCHSIA_GATE")
  goTo("SAFARI_ZONE_HUB")
  L.check(game.world.map.id == "SAFARI_ZONE_HUB", "into the Safari Zone (%s)", game.world.map.id)
  P.shot(game, "safari-zone")
  goTo("SAFARI_ZONE_FUCHSIA_GATE")
  goTo("FUCHSIA_CITY")

  -- 4. Route 19's beach house: first without a surfing Pikachu.
  goTo("ROUTE_19_FUCHSIA_GATE")
  goTo("ROUTE_19")
  L.check(game.world.map.id == "ROUTE_19", "Route 19 (%s)", game.world.map.id)
  -- Route19ClearRocks: the construction's rocks shut the way south until
  -- the Seafoam Islands' cave-in (SeafoamIslands1F.asm, PR 7).
  L.check(not W.route(game.world, 5, 14), "the rocks shut Route 19 before Seafoam")
  world.events:set(EV.CINNABAR_ROCKS_CLEARED, true)
  L.say("stand-in: the rocks cleared (EVENT_CINNABAR_ROCKS_CLEARED, the Seafoam Islands' PR 7)")
  goTo("ROUTE_19_FUCHSIA_GATE")
  goTo("ROUTE_19")
  goTo("ROUTE_19_BEACH_HOUSE")
  L.check(game.world.map.id == "ROUTE_19_BEACH_HOUSE", "the beach house (%s)", game.world.map.id)
  m = P.mark()
  P.talkAt(game, 2, 3, "Victor")
  P.settle(game)
  L.say("Victor: %s", short(text(m), 300))
  L.check(not ev("BEAT_VICTOR"), "no battle: the Feraligatr surfs, not a Pikachu")
  local awayForPikachu
  if #save.party >= 6 then
    awayForPikachu = save.party[#save.party]
    table.remove(save.party)
    L.say("stand-in: %s set aside for the Pikachu (a full party)", tostring(awayForPikachu.species))
  end
  table.insert(save.party, 1, K.mon(game.data, "PIKACHU", 100, { "SURF", "THUNDERBOLT", "QUICK_ATTACK", "IRON_TAIL" }))
  L.say("stand-in: a Pikachu with Surf at the head of the party")
  K.heal(game)
  m = P.mark()
  P.talkAt(game, 2, 3, "Victor")
  P.settle(game)
  L.say("Victor: %s", short(text(m), 400))
  L.check(ev("BEAT_VICTOR"), "Victor's battle with the surfing Pikachu")
  table.remove(save.party, 1)
  if awayForPikachu then save.party[#save.party + 1] = awayForPikachu end
  goTo("ROUTE_19")
  goTo("ROUTE_19_FUCHSIA_GATE")
  goTo("FUCHSIA_CITY")

  -- 5. North to Lavender.
  goTo("ROUTE_15_FUCHSIA_GATE")
  goTo("ROUTE_15")
  leave("right", "ROUTE_14")
  L.check(game.world.map.id == "ROUTE_14", "Route 15 to Route 14 (%s)", game.world.map.id)
  leave("up", "ROUTE_13_WEST")
  leave("right", "ROUTE_13_EAST")
  L.check(game.world.map.id == "ROUTE_13_EAST", "Route 13 (%s)", game.world.map.id)
  m = P.mark()
  P.talkAt(game, 5, 13, "the old man")
  P.settle(game)
  L.say("the old man: %s", short(text(m), 300))
  L.check(text(m):find("can't see Lucky", 1, true), "no Lucky Island: the trendy phrase is not \"Lucky\"")
  leave("up", "ROUTE_12_SOUTH")
  goTo("ROUTE_12_GATE") -- the bridge's north end is the gate
  goTo("ROUTE_12_NORTH")
  leave("up", "LAVENDER_TOWN")
  L.check(game.world.map.id == "LAVENDER_TOWN", "Route 12 to Lavender (%s)", game.world.map.id)
  P.input = nil

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.check(#P.standIns == standInsBefore, "no stand-in on the way")
  L.pass(chained and "chain: Fuchsia, the Safari Zone and the south" or "Fuchsia, the Safari Zone and the south")
end
