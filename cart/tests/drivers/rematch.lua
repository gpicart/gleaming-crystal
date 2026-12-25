-- Phase 13, PR 9: Zapdos, Cerulean Cave and the League's rematch
-- (docs/dev/phase13-plan.md; see its "Changes while coding" for why
-- the rematch comes before Mt. Silver).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/rematch.lua
--
-- 1. Route 10 North with the power back: Zapdos at the Power Plant's door
--    (Route10North.asm, loadwildmon ZAPDOS, 65).
-- 2. Cerulean City with Blue beaten: the guard is gone, the cave's mouth is
--    across the water; down to B1F and Mewtwo (loadwildmon MEWTWO, 80).
-- 3. The Indigo Plateau with sixteen badges: Will, Koga, Bruno and Karen
--    with their rematch teams (`ifequal 16, .Rematch`), Lance's LANCE2.
-- 4. The Hall of Fame: the Gold Trophy (DECO_GOLD_TROPHY) and
--    EVENT_BEAT_ELITE_FOUR_AGAIN, which opens Oak's battle (PR 10).
--
-- Stand-ins, all logged: the party, the League beaten once, the sixteen
-- badges, the power restored, Blue beaten, the flights to Route 10, to
-- Cerulean and to the Plateau.
--
-- Chain mode (phase 31, tools/longrun.sh): from pallet.lua's save in
-- Viridian, the party filled from the boxes; the flights stay stand-ins.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "rematch")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  BEAT_ELITE_FOUR = 73, DECO_GOLD_TROPHY = 600, DECO_SILVER_TROPHY = 601,
  BEAT_ELITE_4_WILL = 748, BEAT_ELITE_4_KOGA = 749, BEAT_ELITE_4_BRUNO = 750, BEAT_ELITE_4_KAREN = 751,
  BEAT_CHAMPION_LANCE = 752, BEAT_BLUE = 760,
  ZAPDOS_GONE = 2047, ROUTE_10_ZAPDOS = 2048, CERULEAN_CAVE_MEWTWO = 2050,
  BEAT_ELITE_FOUR_AGAIN = 2180,
}

return function(game)
  L.open("rematch")
  L.U.wait(30)
  local save = game.save
  L.check(game.world and game.world.map, "the world is up")
  local function ev(name) return game.world.events:get(EV[name]) and true or false end
  local function text(m) return P.joined(P.since(m)) end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end
  P.input = function() if game.world.choicebox then return "b" end end
  local S = K.sea(game, W, P)

  -- The rematch teams are L70 to L80: six L100 mons, Ice Beam and
  -- Earthquake among them (Lance's dragons, Zapdos).
  local chained = L.start(game, "rematch", {
    -- 318: EVENT_RESTORED_POWER_TO_KANTO.
    badges = K.JOHTO, kantoBadges = K.KANTO, events = { 318, EV.BEAT_BLUE },
    level = 90, partyLevel = 88, fill = true, room = 0, settle = W.settle,
    set = function()
      K.party(game)
      for _, mon in ipairs({
        { "TYRANITAR", { "EARTHQUAKE", "CRUNCH", "STONE_EDGE", "ICE_PUNCH" } },
        { "DRAGONITE", { "ICE_BEAM", "EARTHQUAKE", "FIRE_BLAST", "THUNDERBOLT" } },
        { "ALAKAZAM", { "PSYCHIC_M", "SHADOW_BALL", "THUNDERPUNCH", "FIRE_PUNCH" } },
      }) do
        save.party[#save.party + 1] = K.mon(game.data, mon[1], 100, mon[2])
      end
      L.say("stand-in: a Tyranitar, a Dragonite and an Alakazam L100 (a party of six)")
      K.afterHallOfFame(game)
      L.say("stand-in: the eight Kanto badges (sixteen in all)")
      K.restorePower(game)
      save.inventory.HM_STRENGTH = 1
      L.say("stand-in: HM Strength (Cianwood's)")
      L.say("stand-in: Blue beaten in Viridian (PR 8)")
    end,
  })
  save = game.save
  if chained then P.smartMoves = true end

  -- 1. Zapdos.  Route10North.asm's MAPCALLBACK_OBJECTS shows it once the
  -- power is back and until it is fought.  Its ledge is walled off from
  -- the rest of the route (COLL_TOP_WALL): the way in is Rock Tunnel's 2F,
  -- whose exit (4,43) opens on it.
  P.reach(game, "ROUTE_10_NORTH", 11, 36, "down", "Route 10 (the Rock Tunnel fly point)")
  local standInsBefore = #P.standIns
  local function byZapdos() return game.world.map.id == "ROUTE_10_NORTH" and W.route(game.world, 13, 45) ~= nil end
  P.goTo(game, "ROCK_TUNNEL_1F")
  -- B1F's Strength boulder (10,25) shuts its south passage, the way to
  -- the west ladders and the pocket of 1F's ladder up to 2F.
  P.onArrive = function(_, dest)
    K.heal(game)
    if dest ~= "ROCK_TUNNEL_B1F" or not P.npcAt(game.world, 10, 25) or not W.route(game.world, 11, 25) then return end
    for _, gx in ipairs({ 8, 9 }) do
      if P.npcAt(game.world, 10, 25) and P.boulderPlan(game.world, 10, 25, gx, 25, {}) then
        P.pushBoulder(game, 10, 25, gx, 25, {}, "B1F's boulder")
      end
    end
  end
  P.climb(game, "ROCK_TUNNEL_2F", { ROCK_TUNNEL_1F = true, ROCK_TUNNEL_B1F = true, ROCK_TUNNEL_2F = true })
  P.onArrive = nil
  L.check(game.world.map.id == "ROCK_TUNNEL_2F", "Rock Tunnel's 2F (%s)", game.world.map.id)
  P.shot(game, "rock-tunnel-2f")
  -- 2F's three boulders (12,2), (12,3) and (13,3) shut the way east: the
  -- top one right, the lower left one down, the lower right one right.
  for _, push in ipairs({ { 12, 2, 13, 2 }, { 12, 3, 12, 4 }, { 13, 3, 14, 3 } }) do
    local bx, by, gx, gy = push[1], push[2], push[3], push[4]
    L.check(P.boulderPlan(game.world, bx, by, gx, gy, {}), "2F's boulder (%d,%d) to (%d,%d)", bx, by, gx, gy)
    P.pushBoulder(game, bx, by, gx, gy, {}, "2F's boulder")
    L.check(P.npcAt(game.world, gx, gy), "2F's boulder at (%d,%d)", gx, gy)
  end
  S.goTo("ROUTE_10_NORTH")
  L.check(byZapdos(), "through Rock Tunnel's 2F to Zapdos's ledge (%s)", game.world.map.id)
  L.check(P.npcAt(game.world, 13, 44), "Zapdos at the Power Plant's door")
  K.heal(game)
  local m = P.mark()
  S.talk(13, 44, "Zapdos")
  P.settle(game)
  L.say("Zapdos: %s", short(text(m)))
  L.check(ev("ROUTE_10_ZAPDOS") and ev("ZAPDOS_GONE"), "Zapdos met (EVENT_ROUTE_10_ZAPDOS, EVENT_ZAPDOS_GONE)")
  L.check(not P.npcAt(game.world, 13, 44), "Zapdos gone from the route")
  P.shot(game, "zapdos")

  -- 2. Cerulean Cave: the guard at (2,8) stands until Blue is beaten; the
  -- mouth at (2,7) is reached over the water.
  P.flyTo(game, "SPAWN_CERULEAN", "CERULEAN_CITY", 19, 18, "down", "Cerulean")
  L.check(not P.npcAt(game.world, 2, 8), "the cave's guard is gone (EVENT_BEAT_BLUE)")
  -- The cave's water is shut off from the city's streets: in by Route 24's
  -- river, Surfing south past the Nugget Bridge.
  P.leave(game, "up", "ROUTE_24")
  L.check(game.world.map.id == "ROUTE_24", "north to Route 24 (%s)", game.world.map.id)
  -- Over the Nugget Bridge (its first row raises it over the river, its last
  -- one lets the river pass) to the grass on its west bank.
  P.walkTo(game, 20, 37)
  P.walkTo(game, 15, 15)
  P.sail(game, "down", "CERULEAN_CITY")
  L.check(game.world.map.id == "CERULEAN_CITY" and game.world.map:isWaterCell(select(2, W.where(game.world)), select(3, W.where(game.world))),
    "down the river into Cerulean (%s)", game.world.map.id)
  S.goTo("CERULEAN_CAVE_1F")
  L.check(game.world.map.id == "CERULEAN_CAVE_1F", "into Cerulean Cave (%s)", game.world.map.id)
  P.shot(game, "cerulean-cave")
  S.onArrive = function() K.heal(game) end
  local ok = S.climb("CERULEAN_CAVE_B1F", { CERULEAN_CAVE_1F = true, CERULEAN_CAVE_2F = true, CERULEAN_CAVE_B1F = true },
    function() return P.seaRoute(game.world, 7, 14) ~= nil or W.route(game.world, 7, 14) ~= nil end)
  S.onArrive = nil
  L.check(ok and game.world.map.id == "CERULEAN_CAVE_B1F", "down to B1F (%s)", game.world.map.id)
  K.heal(game)
  m = P.mark()
  S.talk(7, 13, "Mewtwo")
  P.settle(game)
  L.say("Mewtwo: %s", short(text(m)))
  L.check(ev("CERULEAN_CAVE_MEWTWO"), "Mewtwo met (EVENT_CERULEAN_CAVE_MEWTWO)")
  P.shot(game, "mewtwo")

  -- 3. The League again.  The Pokemon Center's MAPCALLBACK_NEWMAP clears
  -- the rooms' events; each room's script reads VAR_BADGES.
  -- The rematch's teams are at L70 to L80: the first move every turn loses
  -- some of the six battles on some rolls, so the move list's cursor goes
  -- to the move a player would pick.
  P.smartMoves = true
  -- Out of the cave first: Fly works outdoors only.
  if L.chain then P.journey(game, "CERULEAN_CITY", { noFly = true }) end
  if L.chain and P.canFly(game) then
    P.fly(game, "SPAWN_INDIGO", "the Indigo Plateau")
    P.journey(game, "INDIGO_PLATEAU_POKECENTER_1F", { noFly = true })
    P.walkTo(game, 10, 12); game.world.player.facing = "up"
  else
    L.say("stand-in: flown to the Indigo Plateau")
    game.world:warpToMapId("INDIGO_PLATEAU_POKECENTER_1F", 10, 12, "up"); P.settle(game)
  end
  L.check(not ev("BEAT_ELITE_4_WILL") and not ev("BEAT_CHAMPION_LANCE"), "the rooms' events cleared")
  -- The rematch's teams are L70 to L80 with Polished's AI and items, and
  -- Lance's LANCE2 has Charizard's Flare Blitz and Roost and a Weakness
  -- Policy Dragonite: the Kanto party loses some of the five on some rolls
  -- (it lost to Bruno and to Lance on v0.4.2's).  A party with an answer to
  -- each room: psychic, fighting, ground, rock, ice and electric.
  local function mon(species, moves) return K.mon(game.data, species, 100, moves) end
  save.party = {
    mon("STARMIE", { "SURF", "THUNDERBOLT", "ICE_BEAM", "PSYCHIC_M" }),
    mon("MACHAMP", { "CLOSE_COMBAT", "STONE_EDGE", "ICE_PUNCH", "EARTHQUAKE" }),
    mon("TYRANITAR", { "STONE_EDGE", "CRUNCH", "EARTHQUAKE", "ICE_PUNCH" }),
    mon("MAMOSWINE", { "EARTHQUAKE", "STONE_EDGE", "ICE_BEAM", "PROTECT" }),
    mon("JOLTEON", { "THUNDERBOLT", "SHADOW_BALL", "QUICK_ATTACK", "PROTECT" }),
    mon("ALAKAZAM", { "PSYCHIC_M", "SHADOW_BALL", "THUNDERPUNCH", "PROTECT" }),
  }
  L.say("stand-in: the League's party: a Starmie, a Machamp, a Tyranitar, a Mamoswine, a Jolteon and an Alakazam L100")
  local rooms = {
    { "WILLS_ROOM", "Will", "BEAT_ELITE_4_WILL", "KOGAS_ROOM" },
    { "KOGAS_ROOM", "Koga", "BEAT_ELITE_4_KOGA", "BRUNOS_ROOM" },
    { "BRUNOS_ROOM", "Bruno", "BEAT_ELITE_4_BRUNO", "KARENS_ROOM" },
    { "KARENS_ROOM", "Karen", "BEAT_ELITE_4_KAREN", "LANCES_ROOM" },
  }
  for _, r in ipairs(rooms) do
    local room, name, flag, nextRoom = r[1], r[2], r[3], r[4]
    K.heal(game)
    P.goTo(game, room)
    P.settle(game)
    L.check(game.world.map.id == room, "into %s's room (%s)", name, game.world.map.id)
    m = P.mark()
    P.talkAt(game, 5, 7, name)
    P.settle(game)
    local talk = short(text(m))
    L.say("%s: %s", name, talk)
    L.check(ev(flag), "%s beaten again (%s)", name, flag)
    P.goTo(game, nextRoom)
  end

  -- 4. Lance's LANCE2, then the Hall of Fame: the Gold Trophy this time.
  K.heal(game)
  P.settle(game)
  L.check(game.world.map.id == "LANCES_ROOM", "into Lance's room (%s)", game.world.map.id)
  m = P.mark()
  local pushed = {}
  local push = game.world.pushScreen
  game.world.pushScreen = function(self, id, opts)
    pushed[id] = true
    return push(self, id, opts)
  end
  local beat, again, gold, home = false, false, false, nil
  -- Through the boss helper (phase 35, PR 1): LANCE2 wins on some rolls on
  -- Hard.  A loss whites out to a Center; the try ends there and the helper
  -- puts the player back at the room's door.
  P.boss(game, "Lance", {
    fight = function()
      P.stop = function() return pushed.Gen2HallOfFame end
      P.walkTo(game, 6, 6)
      W.step(game, "up", true)
      for _ = 1, 20000 do
        local w = game.world
        if w and w.events then
          beat = beat or ev("BEAT_CHAMPION_LANCE")
          again = again or ev("BEAT_ELITE_FOUR_AGAIN")
          gold = gold or ev("DECO_GOLD_TROPHY")
        end
        if w and w.map and pushed.Gen2Credits and (w.map.id == "NEW_BARK_TOWN" or w.map.id:find("PLAYERS_HOUSE")) and not P.busy(w) then
          home = w.map.id
          break
        end
        if w and w.map and not beat and w.map.id ~= "LANCES_ROOM" and not P.busy(w) and not P.inBattle(game) then
          L.say("Lance's room: lost, on %s", w.map.id)
          break
        end
        if w and w.map and not pushed.Gen2HallOfFame and (P.busy(w) or P.inBattle(game)) then
          P.through(game, "Lance's room")
        else
          L.U.tap(game, "a")
          L.U.wait(5)
        end
      end
      P.input, P.stop = nil, nil
    end,
    won = function() return beat end,
  })
  local lance = text(m)
  L.say("the rematch's end: %s", short(lance, 1500))
  L.check(beat, "Lance beaten again (EVENT_BEAT_CHAMPION_LANCE)")
  L.check(gold, "the Gold Trophy sent home (EVENT_DECO_GOLD_TROPHY)")
  L.check(again, "the Elite Four beaten with sixteen badges (EVENT_BEAT_ELITE_FOUR_AGAIN)")
  L.check(pushed.Gen2HallOfFame and pushed.Gen2Credits, "the Hall of Fame and the credits")
  L.check(home ~= nil, "CONTINUE after the credits: home (%s)", tostring(home))

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.check(#P.standIns == standInsBefore, "no stand-in on the way")
  L.pass((chained and "chain: " or "") .. "Zapdos, Cerulean Cave's Mewtwo and the League's rematch")
end
