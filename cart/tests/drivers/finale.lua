-- Phase 28, PR 3: Cap and Laser's finale in the running game
-- (docs/dev/phase28-plan.md, cart/runtime/RivalsFinale.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/finale.lua
--
--   1. The calendar: the day of the start nobody is up; the day after both
--      have beaten Red and the news says so.  No call that day; a day
--      later the invitation by phone would ring.
--   2. Whoever the day's visitor is (Mom here), both are in the room: the
--      AGENDA says so, the invitation's lines, a visit counted for each,
--      gone.
--   3. The summit: both wait either side of the way to Red; the AGENDA's
--      week part says so.  A loss with a weak party: no white-out, healed,
--      both still there.
--   4. The two won answering NO: the closing lines, two prizes, 10 BP,
--      RECORDS 2's SUMMIT with its star, both gone.
--   5. Lavender's scene, once.
--   6. A week later: the rematch, won answering YES, 5 BP, the order of
--      the two turned.
--
-- Stand-ins, all logged: Red beaten and every rival battle won, the house
-- owned, the finale's start and last win moved back in days, the day's
-- visitor, the parties, the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "finale")
local Mon = require("src.battle.gen2.Mon")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

local function strong(data)
  local out = {}
  local sets = {
    { "MEWTWO", { "PSYCHIC_M", "SHADOW_BALL", "ICE_BEAM", "THUNDERBOLT" } },
    { "TYRANITAR", { "CRUNCH", "EARTHQUAKE", "STONE_EDGE", "FIRE_PUNCH" } },
    { "GENGAR", { "SHADOW_BALL", "SLUDGE_BOMB", "THUNDERBOLT", "FOCUS_BLAST" } },
    { "STARMIE", { "SURF", "THUNDERBOLT", "ICE_BEAM", "PSYCHIC_M" } },
    { "MACHAMP", { "CLOSE_COMBAT", "STONE_EDGE", "KNOCK_OFF", "BULLET_PUNCH" } },
    { "DRAGONITE", { "OUTRAGE", "EARTHQUAKE", "FIRE_PUNCH", "EXTREMESPEED" } },
  }
  for i, s in ipairs(sets) do
    local m = Mon.new(data, s[1], 100)
    m.moves = {}
    for j, id in ipairs(s[2]) do m.moves[j] = mv(id, 10) end
    out[i] = m
  end
  return out
end

return function(game)
  L.open("finale")
  L.game = game
  L.U.wait(30)
  local save, data = game.save, game.data
  local F = module("runtime.RivalsFinale", "summit")
  local Rivals = module("runtime.Rivals", "playLines")
  local V = module("runtime.HouseVisitors", "draw")
  local House = module("runtime.House", "makeMaps")
  local DailyObjects = module("runtime.DailyObjects", "daily")
  local Records = module("runtime.Records", "compute2")
  L.check(F and Rivals and V and House and DailyObjects and Records, "the cart's modules are loaded")
  -- The parts below talk to the two themselves; the start on the first
  -- step (StepEvents.lua) is part 7's.
  local StepEvents = module("runtime.StepEvents", "check")
  StepEvents.state.off = true
  L.check(not Rivals.state.off, "the extra rivals are on")

  -- Chain mode (phase 32, the long run's extras): the run's house, its Red
  -- and its rivals; only the rival battles the run has not won are set.
  -- The house, the summit and Lavender are walked to; the parties are lent.
  local chained = L.start(game, "finale", {
    badges = { "ZEPHYR" }, party = 1, settle = W.settle,
    set = function()
      game.save.gleamingHouse = { owned = true, plots = {} }
      game.save.gleamingRedBeaten = true
      game.save.gleamingRivals = {}
      game.save.gleamingFinale = nil
    end,
  })
  save = game.save
  if chained then
    L.check(save.gleamingHouse and save.gleamingHouse.owned, "chain: the house owned (the house segment)")
    L.check(save.gleamingRedBeaten, "chain: Red beaten (the silver segment)")
    -- The run's finale began when it beat Red (RivalsFinale's record);
    -- its start is moved back below like the stand-in run's.
    local f = save.gleamingFinale
    L.say("chain: the run's finale record: %s",
      f and ("start " .. tostring(f.start) .. (f.won and ", won" or "")) or "none")
    L.check(not (f and f.won), "chain: the finale not won yet")
  end
  local set = 0
  for _, r in ipairs(Rivals.list()) do
    for n = 1, #r.battles do
      if not Rivals.won(save, r, n) then set = set + 1; Rivals.setWon(save, r, n) end
    end
  end
  if set > 0 then
    L.say("stand-in: %s%d of Cap's and Laser's battles won", chained and "" or "the house owned, Red beaten, ", set)
  end
  local day = DailyObjects.today()
  local tid = DailyObjects.trainerId(save)
  local rec = F.record(save)
  rec.start, rec.beat, rec.first, rec.second = day, nil, nil, nil
  rec.invited = nil -- a long run can have had the invitation on its own
  L.say("stand-in: the finale starts today (%d)", day)
  local function today() return (F.now(game)) end
  -- Chain mode walks; stand-in mode warps (unlogged, as it always did).
  local function into(map, x, y, facing, label)
    if chained and game.world.map.id ~= map then
      -- The cup ends on the Indigo Plateau; from there the house in
      -- Cherrygrove, and from the house Mt. Silver and Lavender, are across
      -- Johto and Kanto: a player takes the boat or the train (silver.lua's
      -- reason).  Back into the same map (a visitor, the summit a week on)
      -- the walk goes out and in.
      L.say("stand-in: to %s from %s (the boat or the train between Johto and Kanto)", label, game.world.map.id)
      game.world:warpToMapId(map, x, y, facing)
    elseif chained then
      -- Out and back in through Mt. Silver's caves: a wild battle there
      -- only cuts the walk short (a run's wild ONIX L76 once kept the
      -- rematch from starting), so a repel.
      if (tonumber(game.save.repelSteps) or 0) < 1000 then
        game.save.repelSteps = 99999
        L.say("stand-in: a repel for the walk out and back in")
      end
      P.enter(game, map, x, y, facing, label)
    else
      game.world:warpToMapId(map, x, y, facing)
    end
    P.settle(game)
  end
  -- At the summit Cap fights first the first time (F.secondOf).
  local capFirst = true

  -- ------------------------------------------------ 1: the day after
  rec = today()
  L.check(F.stage(rec) == "climbing" and #F.newsRows(rec, day) == 0, "the day of the start: nobody up (%s)",
    F.stage(rec))
  rec.start = (day - 1) % F.WRAP
  L.say("stand-in: the finale started yesterday")
  rec = today()
  L.check(F.stage(rec) == "beaten" and rec.beat == day, "the day after: both have beaten Red (%s)", F.stage(rec))
  local rows = F.newsRows(rec, day)
  L.check(#rows == 1 and rows[1][2] == F.TEXT.news, "the news: %s / %s",
    tostring(rows[1] and rows[1][1]), tostring(rows[1] and rows[1][2]))
  L.check(F.calls(game) == nil, "the first day: they wait at the house, no call (%s)", tostring(F.calls(game)))
  rec.beat = (day - 1) % F.WRAP
  L.check(F.calls(game) == "invite:" .. rec.beat, "a day later the invitation would ring (%s)", tostring(F.calls(game)))
  rec.beat = day
  local C = V.CELL
  local function visitor(key)
    DailyObjects.daily(save).visitor = { key = key, day = day }
    save.gleamingHouse.lastVisitor = { key = key, day = day }
    L.say("stand-in: today's visitor is %s", key)
    into(House.ROOM, C[1] - 1, C[2], "right", "the house's room")
  end
  L.lendParty(game, "six level 100 Pokemon", function() save.party = strong(data) end)
  local said

  -- ------------------------------------------------ 2: the invitation
  local cap0, laser0 = V.guest(save, "cap").visits or 0, V.guest(save, "laser").visits or 0
  visitor("mom")
  local function present(cells)
    local n = 0
    for _, c in pairs(cells) do if P.npcAt(game.world, c[1], c[2]) then n = n + 1 end end
    return n
  end
  L.check(present(F.ROOM) == 2, "both in the room (%d)", present(F.ROOM))
  local agenda = V.agendaRows(game)
  L.check(L.agendaText(agenda[1]) == "Visitor: Cap & Laser at home", "the AGENDA: %s", L.agendaText(agenda[1]))
  P.shot(game, "invitation")
  said = P.joined(P.talkAt(game, C[1], C[2], "the invitation"))
  P.settle(game)
  L.say("the invitation: %s", said:sub(1, 300))
  L.check(said:find("beat Red", 1, true) and said:find("Mt. Silver", 1, true) and said:find("Champion", 1, true),
    "the invitation's lines: they beat Red, the summit")
  L.check(F.stage(F.record(save)) == "invited", "invited (%s)", F.stage(F.record(save)))
  L.check(present(F.ROOM) == 0, "both gone (%d)", present(F.ROOM))
  L.check((V.guest(save, "cap").visits or 0) == cap0 + 1 and (V.guest(save, "laser").visits or 0) == laser0 + 1,
    "a visit counted for each")
  local pool = table.concat(V.pool(V.poolEnv(game)), ",")
  L.check(not pool:find("cap", 1, true) and not pool:find("laser", 1, true),
    "neither visits while they wait at the summit (%s)", pool)

  -- ------------------------------------------------ 3: the summit, lost
  into(F.MAP, 7, 10, "up", "the summit")
  L.check(present(F.SUMMIT) == 2, "both at the summit (%d)", present(F.SUMMIT))
  local week = F.agendaRows(game)
  L.check(week[1] and week[1].detail == F.TEXT.agenda and week[1].map == F.MAP, "the AGENDA's row: %s",
    L.agendaText(week[1]))
  P.shot(game, "summit")
  save.party = { Mon.new(data, "MAGIKARP", 5) }
  L.say("stand-in: a level 5 Magikarp")
  P.input = function() if game.world.choicebox then return "a" end end
  P.talkAt(game, F.SUMMIT.cap[1], F.SUMMIT.cap[2], "the summit, lost")
  P.settle(game)
  P.input = nil
  L.check(F.state.last == "lost", "the first fight lost (%s)", tostring(F.state.last))
  local firstKey = F.secondOf(F.record(save)) == "cap" and "laser" or "cap"
  L.check(game.world.cartBattleSong == Rivals.byKey(firstKey).music.summit,
    "the first fight to %s's summit song (%s)", firstKey, tostring(game.world.cartBattleSong))
  L.check(game.world.map.id == F.MAP, "no white-out: still at the summit (%s)", game.world.map.id)
  L.check(save.party[1].hp == (save.party[1].maxHp or save.party[1].stats.hp), "the party healed")
  L.check(present(F.SUMMIT) == 2 and not F.record(save).won, "both still there, nothing won")

  -- ------------------------------------------------ 4: won, NO
  save.party = strong(data)
  L.say("stand-in: six level 100 Pokemon")
  -- Their teams would come up to level 100 too (the player's highest);
  -- the driver's moves are no match for that, so the top is held at 60.
  local top = F.top
  F.top = function() return 60 end
  L.say("stand-in: the rivals' teams raised to level 60, not 100")
  P.smartMoves = true
  local bp = tonumber(save.cartBattlePoints) or 0
  local second = F.secondOf(F.record(save))
  if capFirst then
    L.check(second == "laser", "Laser second the first time")
  else
    L.say("%s second the first time (the run's order)", second)
  end
  P.input = function() if game.world.choicebox then return "b" end end
  local m = P.mark()
  P.talkAt(game, F.SUMMIT.cap[1], F.SUMMIT.cap[2], "the summit, NO")
  P.settle(game)
  P.input = nil
  said = P.joined(P.since(m))
  L.say("the summit: %s", said:sub(1, 400))
  rec = F.record(save)
  L.check(F.state.last == "won" and rec.won, "both won (%s)", tostring(F.state.last))
  L.check(game.world.cartBattleSong == Rivals.byKey(second).music.summit,
    "the second fight to %s's summit song (%s)", second, tostring(game.world.cartBattleSong))
  L.check(said:find("heal", 1, true), "the heal question")
  if capFirst then L.check(said:find("respect", 1, true), "Laser's NO line") end
  L.check(said:find("No stalling", 1, true) and said:find("finish", 1, true), "the closing lines")
  L.check(rec.wonNo, "won answering NO")
  L.check((tonumber(save.cartBattlePoints) or 0) == bp + F.BP_FIRST, "10 BP (%d -> %d)", bp,
    tonumber(save.cartBattlePoints) or 0)
  L.check(Records.compute2(save).summit, "RECORDS 2: SUMMIT")
  L.check(present(F.SUMMIT) == 0, "both gone (%d)", present(F.SUMMIT))
  L.check(F.secondOf(rec) ~= second, "the other one second next time (%s)", tostring(F.secondOf(rec)))
  P.shot(game, "summit-won")
  into(F.MAP, 7, 10, "up", "the summit")
  L.check(present(F.SUMMIT) == 0, "not there again before the week")

  -- ------------------------------------------------ 5: Lavender
  into("LAVENDER_TOWN", 10, 17, "up", "Lavender")
  local lav = Rivals.sceneByKey("lavender")
  L.check(present({ { 15, 16 }, { 16, 16 } }) == 2, "the two in Lavender")
  P.shot(game, "lavender")
  m = P.mark()
  P.walkTo(game, 10, 15)
  P.through(game, "Lavender")
  P.settle(game)
  said = P.joined(P.since(m))
  L.say("Lavender: %s", said:sub(1, 300))
  L.check(said:find("fell ill", 1, true) and said:find("start again", 1, true), "Lavender's lines")
  L.check(Rivals.sceneSeen(save, lav), "seen")
  L.check(present({ { 15, 16 }, { 16, 16 } }) == 0, "both gone")

  -- ------------------------------------------------ 6: the rematch, YES
  rec.lastWin = (day - 7) % F.WRAP
  L.say("stand-in: the last win a week ago")
  into(F.MAP, 7, 10, "up", "the summit")
  L.check(present(F.SUMMIT) == 2, "a week on: both at the summit again")
  bp = tonumber(save.cartBattlePoints) or 0
  P.input = function() if game.world.choicebox then return "a" end end
  m = P.mark()
  P.talkAt(game, F.SUMMIT.laser[1], F.SUMMIT.laser[2], "the rematch, YES")
  P.settle(game)
  P.input = nil
  said = P.joined(P.since(m))
  L.check(F.state.last == "rematch", "the rematch won (%s)", tostring(F.state.last))
  L.check((tonumber(save.cartBattlePoints) or 0) == bp + F.BP_WEEK, "5 BP (%d -> %d)", bp,
    tonumber(save.cartBattlePoints) or 0)
  if capFirst then L.check(said:find("wait", 1, true), "Cap's YES line (%s)", said:sub(1, 200)) end
  L.check(F.secondOf(F.record(save)) == second, "the order turned again")
  L.check(F.record(save).wonNo, "the star stays")

  -- ------------------------------------------------ 7: the first step
  -- gpicart's playtest (2026-11-17): a rematch waiting in a room starts on
  -- the first step there, wherever it lands.
  StepEvents.state.off = nil
  rec.lastWin = (day - 7) % F.WRAP
  L.say("stand-in: the last win a week ago, again")
  game.world:warpToMapId("LAVENDER_TOWN", 10, 17, "up"); P.settle(game)
  -- (2026-12-07) Off the stairs the two are out of sight: nothing yet.
  game.world:warpToMapId(F.MAP, 7, 29, "up"); P.settle(game)
  L.check(present(F.SUMMIT) == 2, "both at the summit")
  local lastBefore = F.state.last
  P.walkTo(game, 7, 27); P.settle(game)
  L.check(F.state.last == lastBefore and not StepEvents.fired("summit"),
    "two steps off the stairs: the summit waits (%s)", tostring(F.state.last))
  P.shot(game, "summit-stairs")
  P.walkTo(game, 7, 10); P.settle(game)
  L.check(F.state.last == lastBefore and not StepEvents.fired("summit"),
    "below the stairs' top: the summit still waits (%s)", tostring(F.state.last))
  bp = tonumber(save.cartBattlePoints) or 0
  P.input = function() if game.world.choicebox then return "a" end end
  m = P.mark()
  P.walkTo(game, 7, 9)
  P.through(game, "the summit, once they are in sight")
  P.settle(game)
  P.input = nil
  said = P.joined(P.since(m))
  L.say("first step: %s", said:sub(1, 200))
  L.check(F.state.last == "rematch", "one step in: the summit played and was won (%s)", tostring(F.state.last))
  L.check((tonumber(save.cartBattlePoints) or 0) == bp + F.BP_WEEK, "5 BP again")

  F.top = top
  L.pass((chained and "chain: " or "") .. "the finale: the calendar, the news, the invitation, "
    .. "the summit lost and won, Lavender, the rematch, the summit on the first step")
end
