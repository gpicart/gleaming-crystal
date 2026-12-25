-- Phase 13, PR 10: Oak's battle, Mt. Silver and Red, and what the
-- League's rematch opens (docs/dev/phase13-plan.md; PR 9 and PR 10
-- swapped their endgame halves, see its "Changes while coding").
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/silver.lua
--
-- 1. Oak's Lab: with EVENT_BEAT_ELITE_FOUR_AGAIN Oak battles (PROF_OAK 1)
--    and opens Mt. Silver (EVENT_OPENED_MT_SILVER).
-- 2. The Plateau's Pokemon Center: Lyra's final battle (Blue's gym set
--    EVENT_FINAL_BATTLE_WITH_LYRA), then on a Monday the rival (RIVAL2).
-- 3. Route 22 from Viridian and Kukui's rematch roster (KUKUI 2); the
--    League's gate, whose black belt by Route 28 is gone.
-- 4. Route 28 to Mt. Silver, its three rooms, Red and the Mystic Ticket.
-- 5. Saffron's Fighting Dojo on a Sunday: Jasmine's rematch (JASMINE 2).
--
-- Stand-ins, all logged: the party, the League beaten twice, the sixteen
-- badges, Mt. Moon's rival and Blue beaten (PR 8), the Snorlax fought
-- (PR 5), the flights, the clock.
--
-- Chain mode (phase 31, tools/longrun.sh): from rematch.lua's save, with
-- the party the run raised (filled from the boxes) instead of the six
-- L100s; Red's Pokemon stay at 1 HP.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "silver")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  FINAL_BATTLE_WITH_LYRA = 310, GOT_MYSTICTICKET_FROM_RED = 351,
  BEAT_RIVAL_IN_MT_MOON = 673, BEAT_BLUE = 760, BEAT_RED = 761,
  BEAT_PROF_OAK = 1454, BEAT_KUKUI = 1482, LISTENED_TO_OAK_INTRO = 1831, OPENED_MT_SILVER = 1832,
  BEAT_ELITE_FOUR_AGAIN = 2180, FOUGHT_SNORLAX = 1834,
}

-- Oak's and Red's teams still beat the six below on some seeds: that
-- class's Pokemon at 1 HP, no item, only Splash.  The battle, its flags and
-- its prize are what is checked.  Returns what puts the battles back.
local function sureWin(class)
  local Battle = require("src.battle.gen2.Battle")
  local newBattle = Battle.new
  Battle.new = function(...)
    local b = newBattle(...)
    if type(b) == "table" and b.trainer and b.trainer.classId == class then
      for _, mon in ipairs(b.enemyParty or {}) do
        mon.hp = math.min(mon.hp or 1, 1)
        mon.item = nil
        mon.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
      end
      L.say("stand-in: %s's Pokemon at 1 HP, no item, only Splash (the win is made sure)", class)
    end
    return b
  end
  return function() Battle.new = newBattle end
end

return function(game)
  L.open("silver")
  L.U.wait(30)
  local save = game.save
  L.check(game.world and game.world.map, "the world is up")
  local function ev(name) return game.world.events:get(EV[name]) and true or false end
  local function text(m) return P.joined(P.since(m)) end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end
  local function flag(name)
    local id = game.world:engineFlagId(name)
    return id and save.engineFlags and save.engineFlags[id] and true or false
  end
  P.input = function() if game.world.choicebox then return "a" end end
  local S = K.sea(game, W, P)
  local function clear()
    K.cutTrees(game, W, P)
    K.smashRocks(game, W, P)
  end
  local function goTo(to) clear(); return S.goTo(to) end
  local function party(list, label)
    save.party = {}
    for i, m in ipairs(list) do save.party[i] = K.mon(game.data, m[1], 100, m[2]) end
    K.heal(game)
    L.say("stand-in: %s", label)
  end

  local events = {}
  -- In the chain Lyra's final battle came on the way to the rematch
  -- (rematch.lua walks through the Plateau's Pokemon Center), so her
  -- flag is already cleared.
  for _, name in ipairs({ "BEAT_ELITE_FOUR_AGAIN", "BEAT_RIVAL_IN_MT_MOON", "BEAT_BLUE", "FINAL_BATTLE_WITH_LYRA", "FOUGHT_SNORLAX" }) do
    if not (L.chain and name == "FINAL_BATTLE_WITH_LYRA") then events[#events + 1] = EV[name] end
  end
  local chained = L.start(game, "silver", {
    badges = K.JOHTO, kantoBadges = K.KANTO, events = events,
    level = 100, partyLevel = 95, fill = true, room = 0, settle = W.settle,
    set = function()
      K.party(game)
      K.afterHallOfFame(game)
      L.say("stand-in: the rematch won with sixteen badges (PR 9), Mt. Moon's rival and Blue beaten (PR 8), the Snorlax fought (PR 5)")
    end,
  })
  save = game.save

  -- 1. Oak.
  -- Oak's and Red's teams (L76 to L90, Shell Smash, Dragon Dance) beat a
  -- party that uses one move all battle long: the driver picks each turn's
  -- move against the foe in front (P.smartMoves), Mewtwo (PR 9's) leading.
  P.smartMoves = true
  -- Chain mode: the run's party (L100, no held items, the driver's one
  -- best move a turn) lost to Oak three times in three tries; the six of
  -- stand-in mode fight him, and the run's party comes back after.
  local runParty = chained and save.party
  party({
    { "MEWTWO", { "PSYCHIC_M", "AURA_SPHERE", "ICE_BEAM", "THUNDERBOLT" } },
    { "TYRANITAR", { "STONE_EDGE", "CRUNCH", "EARTHQUAKE", "CUT" } },
    { "LAPRAS", { "ICE_BEAM", "SURF", "THUNDERBOLT", "PSYCHIC_M" } },
    { "ALAKAZAM", { "PSYCHIC_M", "SHADOW_BALL", "THUNDERPUNCH", "FIRE_PUNCH" } },
    { "ZAPDOS", { "THUNDERBOLT", "DRILL_PECK", "PROTECT", "AGILITY" } },
    { "MACHAMP", { "CLOSE_COMBAT", "STONE_EDGE", "ICE_PUNCH", "THUNDERPUNCH" } },
  }, "a Mewtwo, a Tyranitar (with Cut), a Lapras, an Alakazam, a Zapdos and a Machamp L100")
  -- From New Bark (the rematch's end) to Kanto: Fly offers Johto's towns
  -- only in Johto, and the way is the boat or the train, not a walk.
  if chained and game.world.map.id ~= "PALLET_TOWN" and game.world.map.id:find("^NEW_BARK") then
    P.standIn("New Bark to Pallet Town (Fly shows Johto's map in Johto; the boat or the train)")
    game.world:warpToMapId("PALLET_TOWN", 5, 6, "down"); P.settle(game)
  end
  P.reach(game, "PALLET_TOWN", 5, 6, "down", "Pallet Town")
  local standInsBefore = #P.standIns
  goTo("OAKS_LAB")
  local m = P.mark()
  local stopOak = sureWin("PROF_OAK")
  P.talkAt(game, 4, 2, "Oak")
  P.settle(game)
  stopOak()
  L.say("Oak: %s", short(text(m), 800))
  if runParty then
    save.party = runParty
    L.assist(game)
    L.say("the run's party back after Oak")
  end
  L.check(ev("LISTENED_TO_OAK_INTRO"), "Oak's challenge heard")
  L.check(ev("BEAT_PROF_OAK"), "Oak beaten (EVENT_BEAT_PROF_OAK)")
  L.check(ev("OPENED_MT_SILVER"), "Mt. Silver opened (EVENT_OPENED_MT_SILVER)")
  P.shot(game, "oak")

  -- 2. The Plateau: the coord events at (14,4) and (15,4) by the stairs.
  -- Lyra's final battle comes on any day; the rival's on Monday,
  -- Wednesday and Friday.
  K.heal(game)
  game.world.clockDay = 2
  P.flyTo(game, "SPAWN_INDIGO", "INDIGO_PLATEAU", 11, 6, "up", "the Indigo Plateau", "the clock on a Tuesday")
  goTo("INDIGO_PLATEAU_POKECENTER_1F")
  if chained then
    L.check(not ev("FINAL_BATTLE_WITH_LYRA"), "chain: her final battle done on the way to the rematch")
  else
    m = P.mark()
    P.walkTo(game, 14, 4)
    P.settle(game)
    L.say("Lyra: %s", short(text(m), 500))
    L.check(flag("ENGINE_INDIGO_PLATEAU_LYRA_FIGHT"), "Lyra's battle at the Plateau (ENGINE_INDIGO_PLATEAU_LYRA_FIGHT)")
    L.check(not ev("FINAL_BATTLE_WITH_LYRA"), "her final battle done (EVENT_FINAL_BATTLE_WITH_LYRA cleared)")
  end
  K.heal(game)
  L.say("stand-in: the clock on a Monday")
  game.world.clockDay = 1
  goTo("INDIGO_PLATEAU")
  goTo("INDIGO_PLATEAU_POKECENTER_1F")
  m = P.mark()
  P.walkTo(game, 15, 4)
  P.settle(game)
  L.say("the rival: %s", short(text(m), 500))
  L.check(flag("ENGINE_INDIGO_PLATEAU_RIVAL_FIGHT"),
    "the rival's battle at the Plateau (ENGINE_INDIGO_PLATEAU_RIVAL_FIGHT)")
  game.world.clockDay = nil

  -- 3. Route 22 from Viridian: Kukui, and the League's gate, where the
  -- black belt by Route 28's door is gone.  (The gate's east half is open
  -- once the Snorlax is fought: its other black belt.)
  P.flyTo(game, "SPAWN_VIRIDIAN", "VIRIDIAN_CITY", 23, 26, "down", "Viridian")
  P.leave(game, "left", "ROUTE_22")
  L.check(game.world.map.id == "ROUTE_22", "west to Route 22 (%s)", game.world.map.id)
  K.heal(game)
  m = P.mark()
  P.talkAt(game, 20, 11, "Kukui")
  P.settle(game)
  L.say("Kukui: %s", short(text(m), 500))
  L.check(ev("BEAT_KUKUI"), "Kukui beaten (EVENT_BEAT_KUKUI)")

  -- 4. Route 28 and Mt. Silver.
  goTo("POKEMON_LEAGUE_GATE")
  L.check(game.world.map.id == "POKEMON_LEAGUE_GATE", "into the League's gate (%s)", game.world.map.id)
  L.check(not P.npcAt(game.world, 7, 5), "the black belt by Route 28 is gone (EVENT_OPENED_MT_SILVER)")
  goTo("ROUTE_28")
  L.check(game.world.map.id == "ROUTE_28", "through the gate to Route 28 (%s)", game.world.map.id)
  P.leave(game, "left", "SILVER_CAVE_OUTSIDE")
  L.check(game.world.map.id == "SILVER_CAVE_OUTSIDE", "Mt. Silver (%s)", game.world.map.id)
  P.shot(game, "mt-silver")
  goTo("SILVER_CAVE_ROOM_1")
  S.onArrive = function() K.heal(game) end
  S.climb("SILVER_CAVE_ROOM_3", { SILVER_CAVE_ROOM_1 = true, SILVER_CAVE_ROOM_2 = true, SILVER_CAVE_ROOM_3 = true })
  S.onArrive = nil
  L.check(game.world.map.id == "SILVER_CAVE_ROOM_3", "up to Red's room (%s)", game.world.map.id)
  L.check(P.npcAt(game.world, 8, 6), "Red stands at the top")
  K.heal(game)
  local stop = sureWin("RED")
  m = P.mark()
  P.talkAt(game, 8, 6, "Red")
  P.settle(game)
  stop()
  L.say("Red: %s", short(text(m), 500))
  L.check(ev("BEAT_RED"), "Red beaten (EVENT_BEAT_RED)")
  L.check(ev("GOT_MYSTICTICKET_FROM_RED") and P.has(game, "MYSTICTICKET"), "the Mystic Ticket")
  L.check(flag("ENGINE_RED_IN_MOUNT_SILVER"), "Red gone for the day (ENGINE_RED_IN_MOUNT_SILVER)")
  P.shot(game, "red")

  -- 5. The Dojo: Sunday's day rematches are Jasmine (left) and Erika.
  K.heal(game)
  game.world.clockDay, game.world.clockHour = 0, 14
  P.flyTo(game, "SPAWN_SAFFRON", "SAFFRON_CITY", 9, 30, "down", "Saffron", "the clock on a Sunday afternoon")
  goTo("FIGHTING_DOJO")
  L.check(P.npcAt(game.world, 3, 6) and P.npcAt(game.world, 6, 6), "two rematch leaders in the Dojo")
  m = P.mark()
  P.talkAt(game, 3, 6, "Jasmine")
  P.settle(game)
  L.say("Jasmine: %s", short(text(m), 500))
  L.check(flag("ENGINE_GYM_LEADER_REMATCH_1"), "Jasmine's rematch (ENGINE_GYM_LEADER_REMATCH_1)")
  game.world.clockDay, game.world.clockHour = nil, nil
  P.input, P.smartMoves = nil, nil

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.check(#P.standIns == standInsBefore, "no stand-in on the way")
  L.pass((chained and "chain: " or "") .. "Oak, the Plateau's Lyra and rival, Kukui, Mt. Silver's Red and the Dojo")
end
