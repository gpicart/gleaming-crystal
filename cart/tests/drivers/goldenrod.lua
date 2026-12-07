-- From Route 34 to Goldenrod City (docs/dev/phase6-plan.md, PR 5): the
-- Day Care with Lyra and the Odd Egg, Polished's eggs, Goldenrod's Bike
-- Shop, the Radio Tower quiz, Whitney.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/goldenrod.lua
--
-- 1. azalea.lua's run (which plays on from violet.lua), ending at the
--    Route 34 gate; its end is written to $CHECKPOINT_DIR/goldenrod-start.save,
--    and GOLDENROD_FROM=1 loads it instead (a shortcut while writing the
--    driver; the batch runs the whole chain).
-- 2. Route 34 to the Day Care: Lyra's scene, the Odd Egg from the man.
-- 3. Polished's eggs: two Pidgey in the Day Care (the female with an
--    Everstone), the yard's steps run until the egg, then the Day Care man
--    outside hands it over: level 1, the mother's nature, Polished's hatch
--    counter.
-- 4. Goldenrod City: the Bike Shop's Bicycle.
-- 5. The Radio Tower: the Radio Card quiz (yes, yes, no, no, no).
-- 6. The PokeCom Center: the nurse, and the engineer and Cap at the
--    tables where the Judge Machine stood (pokecom-tables-plan.md; the
--    whole corner is pokecom.lua's). The gym: Whitney, her tears, Jo by
--    the door, the Plain Badge and TM45 Attract.
--
-- Stand-ins: the two Pidgey and the Day Care's steps run without walking
-- (the yard is the engine's, and its step rule is tested in its own
-- suite); the rest as azalea.lua's.  All logged.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "goldenrod")

-- A Polished mon with set DVs and personality.
local function polishedMon(game, species, level, female, nature, item)
  local Mon = require("src.battle.gen2.Mon")
  local mon = Mon.new(game.data, species, level, {
    dvs = { hp = 10, attack = 10, defense = 10, speed = 10, specialAttack = 10, specialDefense = 10,
      special = 10, nature = nature, abilitySlot = 1, shiny = false, female = female },
  })
  mon.item = item
  mon.otId = game.save.player and game.save.player.id
  return mon
end

-- Talks to the object at (x, y) from next to it, or across a counter (two
-- cells away), facing it.
local AROUND = { { 0, 1, "up" }, { -1, 0, "right" }, { 1, 0, "left" }, { 0, -1, "down" } }
local function talkNear(game, x, y, label)
  local world = game.world
  for dist = 1, 2 do
    for _, d in ipairs(AROUND) do
      local nx, ny = x + d[1] * dist, y + d[2] * dist
      if world.map:isWalkableCell(nx, ny) and not world:npcAt(nx, ny) and W.route(world, nx, ny) then
        P.walkTo(game, nx, ny)
        game.world.player.facing = d[3]
        W.step(game, d[3], true)
        local since = game.world.lastText or false
        L.U.tap(game, "a")
        L.U.wait(10)
        return P.through(game, label, since)
      end
    end
  end
  local m, px, py = W.where(world)
  L.fail("%s: no way to (%d,%d) on %s from (%d,%d)", label, x, y, m, px, py)
end

return function(game)
  if L.resume(game, "goldenrod", W.settle, "GOLDENROD_FROM") then
    L.open("goldenrod")
    L.say("from the checkpoint")
  else
    GOLDENROD_CHAIN = true
    dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/azalea.lua")(game)
    L.open("goldenrod")
  end
  game.save.repelSteps = 99999
  local m, x, y = W.where(game.world)
  L.say("start: %s (%d,%d)", m, x, y)

  -- 2. Route 34 and the Day Care: Lyra, then the Odd Egg.
  P.goTo(game, "ROUTE_34")
  P.shot(game, "route34")
  local before = #game.save.party
  local mark = P.mark()
  P.goTo(game, "DAYCARE")
  P.through(game, "Lyra at the Day Care")
  L.check(P.joined(P.since(mark)):find("Lyra", 1, true) ~= nil or P.joined(P.since(mark)) ~= "",
    "Lyra's scene in the Day Care")
  local odd = P.joined(P.talkAt(game, 2, 3, "the Day Care man"))
  L.check(#game.save.party == before + 1 and game.save.party[#game.save.party].isEgg,
    "the Odd Egg (%s)", odd:sub(1, 120))
  local oddEgg = game.save.party[#game.save.party]
  if oddEgg and oddEgg.isEgg then
    local dizzy = false
    for _, m2 in ipairs(oddEgg.moves or {}) do if m2.id == "DIZZY_PUNCH" then dizzy = true end end
    L.check(dizzy and oddEgg.dvs and oddEgg.dvs.shiny and oddEgg.eggSteps == 20,
      "Polished's Odd Egg: %s, shiny, Dizzy Punch, 20 cycles", tostring(oddEgg.species))
  end
  P.shot(game, "daycare")

  -- 3. Polished's eggs.
  local Breeding = require("src.core.gen2.Breeding")
  local data = game.data
  local mother = polishedMon(game, "PIDGEY", 12, true, "MODEST", "EVERSTONE")
  local father = polishedMon(game, "PIDGEY", 12, false, "ADAMANT", nil)
  local dc = Breeding.dayCare(game.save)
  Breeding.side(game.save, "man").mon = father
  Breeding.side(game.save, "lady").mon = mother
  P.standIn("two Pidgey put in the Day Care (the female with an Everstone)")
  Breeding.initBreeding(data, game.save, { playerName = game.save.player.name, playerId = game.save.player.id })
  L.check(dc.compatible, "two Pidgey of one OT are compatible (moderately, in Polished)")
  local steps = 0
  while not dc.hasEgg and steps < 20000 do
    Breeding.dayCareStep(data, game.save)
    steps = steps + 1
  end
  P.standIn("the yard's %d steps run without walking", steps)
  L.check(dc.hasEgg, "an egg after %d steps", steps)
  P.goTo(game, "ROUTE_34")
  -- The Day Care man is outside while an egg waits (EVENT_DAYCARE_MAN_ON_ROUTE_34).
  local count = #game.save.party
  if count >= 6 then table.remove(game.save.party) end
  count = #game.save.party
  local gave = P.joined(P.talkAt(game, 10, 15, "the Day Care man outside"))
  local egg = game.save.party[count + 1]
  L.check(egg and egg.isEgg, "the Day Care man's egg (%s)", gave:sub(1, 120))
  if egg then
    L.say("egg: %s L%s, nature %s, slot %s, steps %s, moves %s", tostring(egg.species), tostring(egg.level),
      tostring(egg.dvs and egg.dvs.nature), tostring(egg.dvs and egg.dvs.abilitySlot), tostring(egg.eggSteps),
      tostring(#(egg.moves or {})))
    L.check(egg.species == "PIDGEY" and egg.level == 1, "a level 1 Pidgey egg (Polished's EGG_LEVEL)")
    L.check(egg.dvs and egg.dvs.nature == "MODEST", "the Everstone passes the mother's nature")
    L.check(egg.eggSteps == 15, "Polished's hatch counter: 5 x (HATCH_FAST + 1) = %s", tostring(egg.eggSteps))
  end

  -- 4. Goldenrod City (Route 34's north edge) and the Bike Shop.
  if not P.leave(game, "up", "GOLDENROD_CITY") then P.goTo(game, "GOLDENROD_CITY") end
  P.shot(game, "city")
  P.goTo(game, "GOLDENROD_BIKE_SHOP")
  talkNear(game, 7, 2, "the bike shop clerk")
  L.check(P.has(game, "BICYCLE"), "the Bicycle")
  P.goTo(game, "GOLDENROD_CITY")

  -- 5. The Radio Card quiz: yes, yes, no, no, no.
  P.goTo(game, "RADIO_TOWER_1F")
  local answered = {}
  P.input = function()
    local world = game.world
    local text = world.lastText or ""
    if world.choicebox and not answered[text] then
      for _, q in ipairs({ "Question 3", "Question 4", "final" }) do
        if text:find(q, 1, true) then answered[text] = true return "b" end
      end
    end
    return nil
  end
  local quiz = P.joined(talkNear(game, 12, 6, "the Radio Card quiz"))
  P.input = nil
  L.check(quiz:find("got it wrong", 1, true) == nil and quiz:lower():find("radio", 1, true) ~= nil,
    "the quiz won (%s)", quiz:sub(-160))
  P.shot(game, "radio")
  P.goTo(game, "GOLDENROD_CITY")

  -- 6. Whitney.
  -- Polished's Goldenrod has the PokeCom Center (the nurse at 7,7).
  P.goTo(game, "GOLDENROD_POKECOM_CENTER_1F")
  talkNear(game, 7, 7, "the PokeCom Center nurse")
  P.shot(game, "pokecom")
  -- 6b. The tables where the Judge Machine stood (pokecom-tables-plan.md):
  -- the engineer at the first table, Cap at the second.
  -- Their seats from PokecomTables.SEATS (moved right after a playtest).
  local SEATS = require("mods.gleaming_crystal.runtime.PokecomTables").SEATS
  local engineer = P.joined(P.talkAt(game, SEATS.engineer.x, SEATS.engineer.y, "the engineer at the tables") or {})
  L.check(engineer:find("Judge Machine", 1, true) ~= nil, "the engineer's joke (%s)", engineer:sub(1, 80))
  local cap = P.joined(P.talkAt(game, SEATS.cap.x, SEATS.cap.y, "Cap, the coder") or {})
  L.check(cap:find("coder", 1, true) ~= nil, "Cap the coder (%s)", cap:sub(1, 80))
  P.goTo(game, "GOLDENROD_CITY")
  P.goTo(game, "GOLDENROD_GYM")
  -- Stand-in: a level 40 Machoke leads for Whitney. The driver picks one
  -- move at a time, and her Munchlax's Rollout and Miltank's Milk Drink
  -- outlast a level 31 Bayleef.
  do
    local Mon = require("src.battle.gen2.Mon")
    table.insert(game.save.party, 1, Mon.new(game.data, "MACHOKE", 40))
    while #game.save.party > 6 do table.remove(game.save.party) end
    L.say("assist: a level 40 Machoke leads for Whitney")
  end
  -- Twice at most: a script on the way (the Togepi egg hatching, its
  -- nickname asked) can take the first walk's A press.
  local whitney
  for _ = 1, 2 do
    before = #P.log
    talkNear(game, 8, 3, "Whitney")
    for i = before + 1, #P.log do
      if P.log[i].trainer and P.log[i].trainer:find("WHITNEY") then whitney = P.log[i] end
    end
    if whitney then break end
  end
  L.check(whitney ~= nil and whitney.outcome == "win", "Whitney battled and lost (%s)",
    tostring(whitney and whitney.outcome))
  local cry = P.joined(talkNear(game, 8, 3, "Whitney crying"))
  L.say("whitney after: %s", cry:sub(1, 120))
  -- Jo by the gym's middle (coord_event 8, 5, scene 1).
  P.walkTo(game, 8, 6)
  P.walkTo(game, 8, 5)
  P.through(game, "Jo")
  talkNear(game, 8, 3, "Whitney again")
  local badges = game.save.player.badges or {}
  L.check(badges.PLAIN or badges[3], "the Plain Badge")
  L.check(P.has(game, "TM_ATTRACT"), "TM45 Attract")
  P.shot(game, "whitney")

  -- 7. The Department Store, up its stairs to the rooftop.
  P.goTo(game, "GOLDENROD_CITY")
  P.goTo(game, "GOLDENROD_DEPT_STORE_1F")
  local floors = {}
  for _, f in ipairs({ "1F", "2F", "3F", "4F", "5F", "6F" }) do floors["GOLDENROD_DEPT_STORE_" .. f] = true end
  floors.GOLDENROD_DEPT_STORE_ROOF = true
  L.check(P.climb(game, "GOLDENROD_DEPT_STORE_ROOF", floors), "up the Department Store's stairs to the roof")
  P.shot(game, "roof")

  for _, entry in ipairs(P.log) do
    L.say("fought: %s: %s (%s) -> %s", entry.label, tostring(entry.trainer), entry.party, entry.outcome)
  end
  -- Phase 7 goes on from here.
  L.saveCheckpoint(game, "goldenrod-end")
  L.say("stand-ins: %d%s", #P.standIns, #P.standIns > 0 and (": " .. table.concat(P.standIns, "; ")) or "")
  L.pass("Route 34 to Goldenrod: the Day Care, Lyra and the Odd Egg, Polished's eggs, the Bicycle, the Radio Card, the Judge Machine, Whitney, the Department Store")
end
