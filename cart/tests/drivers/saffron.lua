-- Phase 13, PR 3: Saffron and the Magnet Train (docs/dev/phase13-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/saffron.lua
--
-- 1. Route 6's gate into Saffron City.
-- 2. Silph Co.: the officer after the power, up to 3F, the Cherish Ball.
-- 3. Copycat finds out about the Lost Item; the Clefairy doll from the
--    Vermilion Fan Club; the Pass for it.
-- 4. The Magnet Train to Goldenrod and back.
-- 5. Sabrina's gym: the warp pads walked by a search over the pads,
--    Sabrina, the badge and TM29 Psychic.
-- 6. Mr. Psychic, the Fighting Dojo (closed until the rematches, PR 10),
--    the Trainer Fan Club.
-- 7. Route 5's gate, the Underground to Route 6, and the gates of Routes 7
--    and 8.
-- 8. Cap and Laser's scene in Saffron (phase 29, PR 2): with both last
--    story battles won they wait in the square south of Silph Co.; the step
--    in from Route 8's gate plays it, and they walk in to the player, as
--    the square is off screen from there; once one of them has beaten Red it
--    is gone (a new save, seen nowhere).
--
-- Stand-ins, all logged: the party, the League beaten, the power restored
-- (PR 4's Power Plant), the warp to Route 6's gate.
--
-- Chain mode (phase 31, tools/longrun.sh): from cerulean.lua's save (the
-- power back), walked to Route 6's gate.  Part 8 is left to stand-in mode:
-- it sets the rivals' wins by hand and puts them back.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "saffron")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  MET_COPYCAT_FOUND_OUT_ABOUT_LOST_ITEM = 321, RETURNED_LOST_ITEM_TO_COPYCAT = 322,
  GOT_PASS_FROM_COPYCAT = 323, GOT_LOST_ITEM_FROM_FAN_CLUB = 324, GOT_TM29_PSYCHIC = 339,
  GOT_CHERISH_BALL_FROM_SAFFRON = 345, BEAT_SABRINA = 758, RESTORED_POWER_TO_KANTO = 318,
}

return function(game)
  L.open("saffron")
  L.U.wait(30)
  local world, save = game.world, game.save
  L.check(world and world.map, "the world is up")
  local function ev(name) return game.world.events:get(EV[name]) and true or false end
  local function has(id) return ((game.save.inventory or {})[id] or 0) > 0 end
  local function text(m) return P.joined(P.since(m)) end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end
  local yes = function() if game.world.choicebox then return "a" end end

  local chained = L.start(game, "saffron", {
    badges = K.JOHTO, kantoBadges = { "THUNDER", "CASCADE" }, events = { EV.RESTORED_POWER_TO_KANTO },
    party = 1, level = 85, partyLevel = 85, settle = W.settle,
    set = function()
      K.party(game)
      K.afterHallOfFame(game)
      K.restorePower(game)
    end,
  })
  world, save = game.world, game.save

  -- 1. Into Saffron from Route 6's gate.
  P.reach(game, "ROUTE_6_SAFFRON_GATE", 4, 6, "up", "Route 6's Saffron gate")
  local standInsBefore = #P.standIns
  P.input = yes
  P.goTo(game, "SAFFRON_CITY")
  L.check(game.world.map.id == "SAFFRON_CITY", "into Saffron City (%s)", game.world.map.id)
  P.shot(game, "saffron-city")

  -- 2. Silph Co.
  P.goTo(game, "SILPH_CO_1F")
  local m = P.mark()
  -- After the power the callback moves him beside the stairs (14,1).
  P.talkAt(game, 14, 1, "the Silph officer")
  P.settle(game)
  local officer = text(m)
  L.say("the Silph officer: %s", short(officer))
  L.check(officer:find("power supply", 1, true) ~= nil, "the officer thanks the player for the power")
  P.goTo(game, "SILPH_CO_2F")
  P.goTo(game, "SILPH_CO_3F")
  L.check(game.world.map.id == "SILPH_CO_3F", "up to Silph Co. 3F (%s)", game.world.map.id)
  m = P.mark()
  P.talkAt(game, 10, 7, "the Silph employee")
  P.settle(game)
  L.say("the employee: %s", short(text(m)))
  L.check(ev("GOT_CHERISH_BALL_FROM_SAFFRON") and has("CHERISH_BALL"), "the Cherish Ball from Silph")
  P.shot(game, "silph-3f")
  P.goTo(game, "SILPH_CO_2F")
  P.goTo(game, "SILPH_CO_1F")
  P.goTo(game, "SAFFRON_CITY")

  -- 3. Copycat, the doll and the Pass.
  P.goTo(game, "COPYCATS_HOUSE_1F")
  P.goTo(game, "COPYCATS_HOUSE_2F")
  m = P.mark()
  P.talkAt(game, 4, 3, "Copycat")
  P.settle(game)
  L.say("Copycat: %s", short(text(m), 500))
  L.check(ev("MET_COPYCAT_FOUND_OUT_ABOUT_LOST_ITEM"),
    "Copycat lost her doll (EVENT_MET_COPYCAT_FOUND_OUT_ABOUT_LOST_ITEM)")
  P.shot(game, "copycat")
  P.goTo(game, "COPYCATS_HOUSE_1F")
  P.goTo(game, "SAFFRON_CITY")
  P.goTo(game, "ROUTE_6_SAFFRON_GATE")
  P.goTo(game, "ROUTE_6")
  P.leave(game, "down", "VERMILION_CITY")
  P.goTo(game, "POKEMON_FAN_CLUB")
  m = P.mark()
  P.talkAt(game, 2, 4, "the Clefairy fan")
  P.settle(game)
  L.say("the fan: %s", short(text(m), 500))
  L.check(ev("GOT_LOST_ITEM_FROM_FAN_CLUB") and has("LOST_ITEM"), "the Lost Item from the Vermilion Fan Club")
  P.goTo(game, "VERMILION_CITY")
  P.leave(game, "up", "ROUTE_6")
  P.goTo(game, "ROUTE_6_SAFFRON_GATE")
  P.goTo(game, "SAFFRON_CITY")
  P.goTo(game, "COPYCATS_HOUSE_1F")
  P.goTo(game, "COPYCATS_HOUSE_2F")
  m = P.mark()
  P.talkAt(game, 4, 3, "Copycat")
  P.settle(game)
  L.say("Copycat: %s", short(text(m), 500))
  L.check(ev("RETURNED_LOST_ITEM_TO_COPYCAT") and ev("GOT_PASS_FROM_COPYCAT") and has("PASS"),
    "the doll returned, the Pass")
  P.goTo(game, "COPYCATS_HOUSE_1F")
  P.goTo(game, "SAFFRON_CITY")

  -- 4. The Magnet Train, both ways.
  P.goTo(game, "SAFFRON_TRAIN_STATION")
  m = P.mark()
  P.talkAt(game, 9, 9, "the station's officer")
  P.settle(game)
  L.say("Saffron's station: %s", short(text(m)))
  L.check(game.world.map.id == "GOLDENROD_MAGNET_TRAIN_STATION", "the train to Goldenrod (%s)", game.world.map.id)
  P.shot(game, "goldenrod-station")
  local _, gx, gy = W.where(game.world)
  L.say("arrived at (%d,%d)", gx, gy)
  m = P.mark()
  P.talkAt(game, 9, 9, "Goldenrod's officer")
  P.settle(game)
  L.say("Goldenrod's station: %s", short(text(m)))
  L.check(game.world.map.id == "SAFFRON_TRAIN_STATION", "the train back to Saffron (%s)", game.world.map.id)
  P.shot(game, "saffron-station")
  P.goTo(game, "SAFFRON_CITY")

  -- 5. Sabrina's gym.
  P.goTo(game, "SAFFRON_GYM")
  L.check(game.world.map.id == "SAFFRON_GYM", "into Sabrina's gym (%s)", game.world.map.id)
  L.check(K.overPads(game, W, P, 9, 9), "over the pads to Sabrina")
  P.shot(game, "gym-pads")
  K.heal(game)
  m = P.mark()
  P.talkAt(game, 9, 8, "Sabrina")
  P.settle(game)
  local sabrina = text(m)
  L.say("Sabrina: %s", short(sabrina, 600))
  local badges = {}
  for b in pairs(save.player.kantoBadges or {}) do badges[#badges + 1] = b end
  table.sort(badges)
  L.say("Kanto badges: %s", table.concat(badges, ", "))
  L.check(ev("BEAT_SABRINA"), "Sabrina beaten (EVENT_BEAT_SABRINA)")
  L.check(K.hasKanto(save, "MARSH") or K.hasKanto(save, "SOUL"), "Sabrina's badge")
  L.check(ev("GOT_TM29_PSYCHIC") and (has("TM_PSYCHIC") or sabrina:find("Psychic", 1, true) ~= nil), "TM29 Psychic")
  P.shot(game, "sabrina")
  -- Back over the pads to the door.
  K.overPads(game, W, P, 8, 16)
  P.goTo(game, "SAFFRON_CITY")

  -- 6. Mr. Psychic, the Dojo, the Trainer Fan Club.
  P.goTo(game, "MR_PSYCHICS_HOUSE")
  -- Polished's Mr. Psychic tutors Zen Headbutt, free in the cart (the
  -- engine's tutor screen, walked in ecruteak.lua): offered with no Silver
  -- Leaf in the bag, then refused.
  save.inventory.SILVER_LEAF = nil
  P.input = function() if game.world.choicebox then return "b" end end
  m = P.mark()
  P.talkAt(game, 5, 3, "Mr. Psychic")
  P.settle(game)
  P.input = yes
  local psychic = text(m)
  L.say("Mr. Psychic: %s", short(psychic, 500))
  L.check(psychic:find("Zen Headbutt?", 1, true) ~= nil and not psychic:find("Leaf", 1, true),
    "Mr. Psychic offers Zen Headbutt with no leaf")
  P.goTo(game, "SAFFRON_CITY")
  P.goTo(game, "FIGHTING_DOJO")
  m = P.mark()
  P.talkAt(game, 4, 3, "the Dojo's black belt")
  P.settle(game)
  L.say("the Dojo: %s", short(text(m)))
  L.check(#text(m) > 0, "the Dojo's black belt talks")
  P.shot(game, "dojo")
  P.goTo(game, "SAFFRON_CITY")
  P.goTo(game, "POKEMON_TRAINER_FAN_CLUB")
  L.check(game.world.map.id == "POKEMON_TRAINER_FAN_CLUB", "the Trainer Fan Club (%s)", game.world.map.id)
  P.shot(game, "trainer-fan-club")
  P.goTo(game, "SAFFRON_CITY")

  -- 7. The gates and the Underground.
  P.goTo(game, "ROUTE_7_SAFFRON_GATE")
  P.goTo(game, "ROUTE_7")
  L.check(game.world.map.id == "ROUTE_7", "west to Route 7 (%s)", game.world.map.id)
  P.goTo(game, "ROUTE_7_SAFFRON_GATE")
  P.goTo(game, "SAFFRON_CITY")
  P.goTo(game, "ROUTE_8_SAFFRON_GATE")
  P.goTo(game, "ROUTE_8")
  L.check(game.world.map.id == "ROUTE_8", "east to Route 8 (%s)", game.world.map.id)
  P.goTo(game, "ROUTE_8_SAFFRON_GATE")
  P.goTo(game, "SAFFRON_CITY")
  P.goTo(game, "ROUTE_5_SAFFRON_CITY_GATE")
  P.goTo(game, "ROUTE_5")
  L.check(game.world.map.id == "ROUTE_5", "north to Route 5 (%s)", game.world.map.id)
  P.goTo(game, "ROUTE_5_UNDERGROUND_PATH_ENTRANCE")
  P.goTo(game, "UNDERGROUND_PATH")
  L.check(game.world.map.id == "UNDERGROUND_PATH", "down into the Underground (%s)", game.world.map.id)
  P.shot(game, "underground")
  P.goTo(game, "ROUTE_6_UNDERGROUND_PATH_ENTRANCE")
  P.goTo(game, "ROUTE_6")
  L.check(game.world.map.id == "ROUTE_6", "out on Route 6 (%s)", game.world.map.id)
  P.input = nil

  -- 8. Cap and Laser.
  if not chained then
    local function loaded(suffix, field)
      for key, value in pairs(package.loaded) do
        if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
          return value
        end
      end
    end
    local Rivals = loaded("runtime.Rivals", "sceneByKey")
    local Options = loaded("runtime.Options", "extrasOn")
    L.check(Rivals and Options, "the cart's Rivals and Options are loaded")
    local scene = Rivals.sceneByKey("saffron")
    local wasOff, wasExtras = Rivals.state.off, Options.extrasOn(save)
    local saved = { rivals = save.gleamingRivals, red = save.gleamingRedBeaten, finale = save.gleamingFinale }
    Rivals.state.off = false
    Options.set(save, "extras", true)
    save.gleamingRivals, save.gleamingRedBeaten, save.gleamingFinale = {}, nil, nil
    L.say("stand-in: the extra rivals on, EXTRAS On, no rival battle won, Red not beaten")
    local function standing()
      local n = 0
      for _, a in ipairs(scene.actors) do
        if P.npcAt(game.world, a.at[1], a.at[2]) then n = n + 1 end
      end
      return n
    end
    local function enter()
      game.world:warpToMapId("SAFFRON_POKECENTER_1F", 3, 7, "up"); P.settle(game)
      game.world:warpToMapId("SAFFRON_CITY", 38, 19, "left"); P.settle(game)
    end
    enter()
    L.check(standing() == 0, "before their last battles: nobody in the square (%d)", standing())
    for _, key in ipairs({ "cap", "laser" }) do
      local r = Rivals.byKey(key)
      Rivals.setWon(save, r, #r.battles)
    end
    L.say("stand-in: Cap's Vermilion battle and Laser's Lavender battle won")
    enter()
    L.check(standing() == 2, "both last battles won: Cap and Laser in the square (%d)", standing())
    P.shot(game, "scene-before")
    -- From the east of the city the square is off screen (gpicart's playtest,
    -- 2026-12-02: the lines with nobody there): they walk in, Laser first.
    local walkIn, walked, inScene = Rivals.sceneWalkIn, nil, nil
    Rivals.sceneWalkIn = function(actors, ...)
      walked = walkIn(actors, ...)
      local p = game.world.player
      inScene = {}
      for _, a in ipairs(actors) do
        local npc = game.world:objectEntity(a.obj + 1)
        inScene[#inScene + 1] = npc and { a.who, npc.cellX, npc.cellY } or { a.who }
      end
      inScene.me = { p.cellX, p.cellY }
      return walked
    end
    local shotTaken = false
    P.input = function()
      local t = game.world and game.world.lastText
      if not shotTaken and type(t) == "string" and t:find("same kid", 1, true) then
        shotTaken = true
        P.shot(game, "scene-walked-in")
      end
    end
    local m2 = P.mark()
    -- West, off the east gate's cells: the first step anywhere starts it (as
    -- after Fly or out of a building's door).
    P.walkTo(game, 36, 19)
    P.through(game, "the Saffron scene")
    P.settle(game)
    P.input = nil
    Rivals.sceneWalkIn = walkIn
    L.check(walked == true, "a step in the city off the square: they walk in (%s)", tostring(walked))
    for _, c in ipairs(inScene or {}) do
      L.say("in the scene: %s at (%s,%s), the player at (%d,%d)", c[1], tostring(c[2]), tostring(c[3]),
        inScene.me[1], inScene.me[2])
      L.check(c[2] and Rivals.onScreen({ c[2], c[3] }, inScene.me), "%s is on screen for the lines", c[1])
    end
    L.check(shotTaken, "a shot at the first line")
    local said = text(m2)
    L.say("the scene: %s", short(said, 400))
    for _, w in ipairs({ "same kid", "outlasted", "Our own", "Mt. Silver", "studied him" }) do
      L.check(said:find(w, 1, true), "the scene has %q", w)
    end
    L.check(Rivals.sceneSeen(save, scene), "the scene is seen")
    L.check(standing() == 0 and game.world.map.id == "SAFFRON_CITY", "both have gone (%d), still in Saffron",
      standing())
    P.shot(game, "scene-after")
    enter()
    L.check(standing() == 0, "and they are not there again")
    -- A save where it was never seen, and one of them has beaten Red.
    save.gleamingRivals.scenes = nil
    save.gleamingRedBeaten = true
    save.gleamingFinale = { start = 0, first = { who = "cap", day = 0 } }
    L.say("stand-in: Red beaten, and Cap has beaten him too")
    enter()
    L.check(standing() == 0, "one of them has beaten Red: the scene is gone (%d)", standing())
    save.gleamingRivals, save.gleamingRedBeaten, save.gleamingFinale = saved.rivals, saved.red, saved.finale
    Options.set(save, "extras", wasExtras)
    Rivals.state.off = wasOff
  end

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.check(#P.standIns == standInsBefore, "no stand-in on the way")
  L.pass(chained and "chain: Saffron and the Magnet Train" or "Saffron and the Magnet Train, and Cap and Laser's scene")
end
