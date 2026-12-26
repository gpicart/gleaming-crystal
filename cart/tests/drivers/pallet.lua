-- Phase 13, PR 8: Pallet, Viridian, Pewter and Mt. Moon
-- (docs/dev/phase13-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/pallet.lua
--
-- 1. Pallet Town, by Fly (Blue's pass shuts the harbor off from Route 21).
-- 2. Oak's Lab: the Catch Charm and the Pokedex rating (ProfOaksPCBoot by
--    Polished's table), then the Oval Charm once all are seen (CountSeen).
-- 3. Daisy's massage at three in the afternoon (Special_DaisyMassage).
-- 4. Route 1 to Viridian; the Trainer House's daily opponent (three
--    `callasm` routines), its battle and its Battle Point.
-- 5. Route 2, Viridian Forest and Pewter: the Museum revives the Old Amber,
--    Brock's Boulder Badge (the fifteenth).
-- 6. Route 3 and Mt. Moon: the rival's battle on 1F, then Route 4 and the
--    Square's Clefairy dance on a Monday night.
-- 7. Blue leaves Cinnabar with fifteen badges: his gym in Viridian and the
--    Earth Badge.
--
-- Stand-ins, all logged: the party, the League beaten, the Kanto badges of
-- PR 2 to 7, the flight to Pallet, the clock (Daisy's hour, the
-- Square's Monday night), the Pokedex all seen (the Oval Charm), the Old
-- Amber, the two flights to Cinnabar and back to Viridian.
--
-- Chain mode (phase 31, tools/longrun.sh): from cinnabar.lua's save, the
-- party filled from the boxes; Pallet is reached as the walk can.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "pallet")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  GOT_TM48_ROCK_SLIDE = 334, GOT_TM71_STONE_EDGE = 341, TALKED_TO_OAK_IN_KANTO = 343,
  BEAT_RIVAL_IN_MT_MOON = 673, BEAT_BROCK = 753, BEAT_BLUE = 760,
  BLUE_IN_CINNABAR = 2035, VIRIDIAN_GYM_BLUE = 2036, MT_MOON_RIVAL = 2040,
}

return function(game)
  L.open("pallet")
  L.U.wait(30)
  local world, save = game.world, game.save
  L.check(world and world.map, "the world is up")
  local function ev(name) return game.world.events:get(EV[name]) and true or false end
  local function text(m) return P.joined(P.since(m)) end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end
  P.input = function() if game.world.choicebox then return "a" end end
  local function clear()
    K.cutTrees(game, W, P)
    K.smashRocks(game, W, P)
  end
  local function goTo(to) clear(); return P.goTo(game, to) end
  local function leave(dir, to) clear(); return P.leave(game, dir, to) end
  -- From one cable car station to the other (tests/drivers/cablecar.lua).
  local function cableCar(to)
    local function ride()
      local top = game.stack:top()
      return top and top.ride and top or nil
    end
    P.walkTo(game, 6, 7)
    W.step(game, "up", true)
    for _ = 1, 600 do
      if ride() then break end
      L.U.tap(game, "a"); L.U.wait(8)
    end
    L.waitFor("the cable car's ride", function() return ride() and ride().ride.phase == "main" end, 120)
    L.U.tap(game, "b")
    L.waitFor("the other station", function() return game.world.map.id == to end, 900)
    L.waitFor("the walk out", function() return not game.world:busy() and game.world.player.cellY == 7 end, 900)
    L.check(game.world.map.id == to, "the cable car to %s", to)
  end
  local function flag(name)
    local id = game.world:engineFlagId(name)
    return id and save.engineFlags and save.engineFlags[id] and true or false
  end

  local chained = L.start(game, "pallet", {
    badges = K.JOHTO, party = 1, level = 92, partyLevel = 90, fill = true, room = 0, settle = W.settle,
    set = function()
      K.party(game)
      K.afterHallOfFame(game)
      -- Kanto's trainers field L55 to L65 mons (the Trainer House six
      -- with items, Route 3 before Mt. Moon's rival): a full party.
      for _, mon in ipairs({
        { "TYRANITAR", { "EARTHQUAKE", "CRUNCH", "STONE_EDGE", "ICE_PUNCH" } },
        { "DRAGONITE", { "OUTRAGE", "EARTHQUAKE", "FIRE_PUNCH", "THUNDERPUNCH" } },
        { "ALAKAZAM", { "PSYCHIC_M", "FOCUS_BLAST", "SHADOW_BALL", "ENERGY_BALL" } },
      }) do
        save.party[#save.party + 1] = K.mon(game.data, mon[1], 100, mon[2])
      end
      L.say("stand-in: a Tyranitar, a Dragonite and an Alakazam L100 (a party of six)")
      K.badges(save, { "THUNDER", "SOUL", "CASCADE", "RAINBOW", "MARSH", "VOLCANO" })
      L.say("stand-in: the Kanto badges of PR 2 to 7 (fourteen in all)")
    end,
  })
  world, save = game.world, game.save
  -- Blue's pass shuts Cinnabar's harbor off from Route 21 (PR 7): the
  -- player comes by Fly (the walk cannot surf either).
  P.reach(game, "PALLET_TOWN", 10, 12, "up", "Pallet Town, by Fly")
  local standInsBefore = #P.standIns
  P.shot(game, "pallet-town")

  -- 2. Oak.
  goTo("OAKS_LAB")
  L.check(game.world.map.id == "OAKS_LAB", "Oak's Lab (%s)", game.world.map.id)
  local m = P.mark()
  P.talkAt(game, 4, 2, "Oak")
  P.settle(game)
  local oak = text(m)
  L.say("Oak: %s", short(oak, 900))
  L.check(ev("TALKED_TO_OAK_IN_KANTO"), "Oak's welcome to Kanto")
  L.check(P.has(game, "CATCH_CHARM"), "the Catch Charm")
  L.check(oak:find("Rating", 1, true), "the Pokedex rating")
  L.check(not P.has(game, "OVAL_CHARM"), "no Oval Charm before all are seen")
  save.pokedex = save.pokedex or {}
  save.pokedex.seen = save.pokedex.seen or {}
  local n = 0
  for species in pairs(game.data.pokemon or {}) do
    if not save.pokedex.seen[species] then save.pokedex.seen[species] = true end
    n = n + 1
  end
  L.say("stand-in: the Pokedex has seen all %d species", n)
  m = P.mark()
  P.talkAt(game, 4, 2, "Oak again")
  P.settle(game)
  L.say("Oak again: %s", short(text(m), 600))
  L.check(P.has(game, "OVAL_CHARM"), "the Oval Charm once all are seen (CountSeen)")
  P.shot(game, "oak")
  goTo("PALLET_TOWN")

  -- 3. Daisy at three in the afternoon.
  game.world.clockHour = 15
  L.say("stand-in: the clock at 15:00 (Daisy's hour)")
  goTo("BLUES_HOUSE_1F")
  local lead = save.party[1]
  local before = lead.happiness or 0
  m = P.mark()
  P.talkAt(game, 2, 3, "Daisy")
  P.settle(game)
  L.say("Daisy: %s", short(text(m), 500))
  L.check(flag("ENGINE_TEA_IN_BLUES_HOUSE"), "the massage given (ENGINE_TEA_IN_BLUES_HOUSE)")
  L.check((lead.happiness or 0) > before or before >= 255, "the lead's happiness up (%d -> %d)", before,
    lead.happiness or 0)
  game.world.clockHour = nil
  goTo("PALLET_TOWN")

  -- 4. Viridian and the Trainer House.
  leave("up", "ROUTE_1")
  goTo("ROUTE_1_VIRIDIAN_GATE") -- Polished's Route 1 ends in a gate
  goTo("VIRIDIAN_CITY")
  L.check(game.world.map.id == "VIRIDIAN_CITY", "Route 1 to Viridian (%s)", game.world.map.id)
  goTo("TRAINER_HOUSE_1F")
  goTo("TRAINER_HOUSE_B1F")
  L.check(game.world.map.id == "TRAINER_HOUSE_B1F", "the Trainer House's hall (%s)", game.world.map.id)
  local pick = save.cartTrainerHouseOpponent
  L.say("today's opponent: %s", tostring(pick))
  L.check(pick and pick >= 1 and pick <= 3, "a daily pick among Cal, Carrie and Jacky (no birds, no beasts caught)")
  P.shot(game, "trainer-house")
  K.heal(game)
  -- The chain's save already holds the Battle Points won before.
  local bp0 = save.cartBattlePoints or 0
  m = P.mark()
  P.walkTo(game, 7, 3)
  P.settle(game)
  -- The battle's end: `reloadmapafterbattle`, then the Battle Point.
  for _ = 1, 10 do
    if (save.cartBattlePoints or 0) > bp0 then break end
    L.U.wait(30); P.settle(game)
  end
  local hall = text(m)
  L.say("the Training Hall: %s", short(hall, 600))
  L.check(hall:find("opponent today", 1, true), "\"... is your opponent today.\"")
  L.check(flag("ENGINE_FOUGHT_IN_TRAINER_HALL_TODAY"), "once a day: ENGINE_FOUGHT_IN_TRAINER_HALL_TODAY")
  L.check((save.cartBattlePoints or 0) == bp0 + 1, "one Battle Point (%s to %s)", bp0, tostring(save.cartBattlePoints))
  K.heal(game)
  goTo("TRAINER_HOUSE_1F")
  goTo("VIRIDIAN_CITY")

  -- 5. Viridian Forest and Pewter.
  leave("up", "ROUTE_2_SOUTH")
  goTo("VIRIDIAN_FOREST_VIRIDIAN_GATE")
  goTo("VIRIDIAN_FOREST")
  L.check(game.world.map.id == "VIRIDIAN_FOREST", "Viridian Forest (%s)", game.world.map.id)
  goTo("VIRIDIAN_FOREST_PEWTER_GATE")
  goTo("ROUTE_2_NORTH")
  leave("up", "PEWTER_CITY")
  L.check(game.world.map.id == "PEWTER_CITY", "through the forest to Pewter (%s)", game.world.map.id)
  P.shot(game, "pewter-city")

  save.inventory[require("mods.gleaming_crystal.runtime.Items").engineId("OLD_AMBER")] = 1
  L.say("stand-in: an Old Amber")
  -- The fossil room is the Museum's east half, by its east door.
  for _, w in ipairs(P.warpsTo(game.world.map.def, "PEWTER_MUSEUM_OF_SCIENCE_1F")) do
    if w.x == 19 and w.y == 7 then P.takeWarp(game, w, "PEWTER_MUSEUM_OF_SCIENCE_1F") end
  end
  local kept = table.remove(save.party) -- room for the revived mon
  local party0 = #save.party
  m = P.mark()
  P.talkAt(game, 18, 3, "the fossil scientist")
  P.settle(game)
  L.say("the scientist: %s", short(text(m), 400))
  local got = save.party[#save.party]
  L.check(#save.party == party0 + 1 and got.species == "AERODACTYL", "the Old Amber revived (%s)",
    tostring(got and got.species))
  save.party[#save.party] = kept
  goTo("PEWTER_CITY")

  goTo("PEWTER_GYM")
  K.heal(game)
  m = P.mark()
  P.talkAt(game, 5, 1, "Brock")
  P.settle(game)
  L.say("Brock: %s", short(text(m), 500))
  L.check(ev("BEAT_BROCK") and K.hasKanto(save, "BOULDER"), "Brock beaten, the Boulder Badge")
  L.check(ev("GOT_TM48_ROCK_SLIDE"), "TM48 Rock Slide")
  P.shot(game, "brock")
  goTo("PEWTER_CITY")

  -- 6. Mt. Moon.
  leave("right", "ROUTE_3")
  K.heal(game)
  -- Up to the Square by Route 3's cable car on a Monday night, and down.
  game.world.clockDay, world.clockHour = 1, 22
  L.say("stand-in: the clock on a Monday night")
  goTo("ROUTE_3_CABLE_CAR_GATE")
  cableCar("MOUNT_MOON_SQUARE_CABLE_CAR_GATE")
  goTo("MOUNT_MOON_SQUARE")
  L.check(game.world.map.id == "MOUNT_MOON_SQUARE", "the Square (%s)", game.world.map.id)
  P.walkTo(game, 21, 11)
  P.settle(game)
  L.check(flag("ENGINE_MT_MOON_SQUARE_CLEFAIRY"), "the Clefairy danced (ENGINE_MT_MOON_SQUARE_CLEFAIRY)")
  P.shot(game, "clefairy")
  game.world.clockDay, world.clockHour = nil, nil
  goTo("MOUNT_MOON_SQUARE_CABLE_CAR_GATE")
  cableCar("ROUTE_3_CABLE_CAR_GATE")
  goTo("ROUTE_3")
  goTo("MOUNT_MOON_1F")
  P.settle(game)
  L.check(ev("BEAT_RIVAL_IN_MT_MOON"), "the rival's battle in Mt. Moon")
  L.check(ev("MT_MOON_RIVAL"), "the rival gone, Route 4's engineers with him")
  P.shot(game, "mt-moon")
  local cave = { MOUNT_MOON_1F = true, MOUNT_MOON_B1F = true, MOUNT_MOON_B2F = true, ROUTE_4 = true }
  -- The floors' trainers, and B2F's two fossil balls, which close the way
  -- to its west ladder until one is taken.
  P.onArrive = function(_, dest)
    K.heal(game); clear()
    if dest == "MOUNT_MOON_B2F" and P.npcAt(game.world, 10, 6) and W.route(game.world, 10, 7) then
      P.talkAt(game, 10, 6, "the Helix Fossil")
      P.settle(game)
      L.say("the Helix Fossil taken: %s", tostring(P.has(game, "HELIX_FOSSIL")))
    end
  end
  -- With EXTRAS on, a day's heist can be in here and its four Rockets fight at
  -- the party's level: a lost battle ends in the last Center, and the bot
  -- comes back for the ones left, as a player would.
  for _ = 1, 6 do
    P.climb(game, "ROUTE_4", cave)
    if game.world.map.id == "ROUTE_4" then break end
    L.say("out of Mt. Moon, back in from Pewter")
    -- The bot fights with no items and no plan: the lead comes back stronger.
    L.assist(game, 100)
    P.flyTo(game, "SPAWN_PEWTER", "PEWTER_CITY", 13, 28, "down", "Pewter")
    leave("right", "ROUTE_3")
    goTo("MOUNT_MOON_1F")
  end
  P.onArrive = nil
  L.check(game.world.map.id == "ROUTE_4", "through Mt. Moon to Route 4 (%s)", game.world.map.id)

  -- 7. Blue: fifteen badges move him from Cinnabar to his gym.
  P.flyTo(game, "SPAWN_CINNABAR", "CINNABAR_ISLAND", 19, 15, "up", "Cinnabar")
  m = P.mark()
  P.talkAt(game, 20, 14, "Blue")
  P.settle(game)
  L.say("Blue: %s", short(text(m), 300))
  L.check(ev("BLUE_IN_CINNABAR") and not ev("VIRIDIAN_GYM_BLUE"), "Blue gone to Viridian")
  P.flyTo(game, "SPAWN_VIRIDIAN", "VIRIDIAN_CITY", 32, 9, "down", "Viridian")
  goTo("VIRIDIAN_GYM")
  L.check(game.world.map.id == "VIRIDIAN_GYM", "Blue's gym (%s)", game.world.map.id)
  K.heal(game)
  m = P.mark()
  P.talkAt(game, 7, 2, "Blue")
  P.settle(game)
  L.say("Blue: %s", short(text(m), 500))
  L.check(ev("BEAT_BLUE") and K.hasKanto(save, "EARTH"), "Blue beaten, the Earth Badge")
  L.check(ev("GOT_TM71_STONE_EDGE"), "TM71 Stone Edge")
  P.shot(game, "blue")
  P.input = nil

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.check(#P.standIns == standInsBefore, "no stand-in on the way")
  L.pass((chained and "chain: " or "") .. "Pallet, Viridian, Pewter and Mt. Moon")
end
