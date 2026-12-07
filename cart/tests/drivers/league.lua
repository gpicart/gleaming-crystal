-- Phase 10, PR 5: the Pokemon League, the Hall of Fame and the credits
-- (docs/dev/phase10-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/league.lua
--
-- 1. From the Indigo Plateau's Pokemon Center through Will's, Koga's,
--    Bruno's and Karen's rooms: each door closes behind the player and
--    opens ahead after the win.
-- 2. Lance's room: the walk up to him, his battle, Mary and Oak.
-- 3. The Hall of Fame: Lance's words, the trophy, the induction, the
--    credits, and back home with Elm's S.S. Ticket call pending.
--
-- Stand-ins, all logged: the party and the eight badges, the warp to the
-- Plateau's Pokemon Center.
--
-- Chain mode (phase 31, tools/longrun.sh): from victoryroad.lua's save on
-- the Plateau, with the story's party raised to L75 (assists, logged): the
-- first half of the long run ends here, in the Hall of Fame.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "league")
local Mon = require("src.battle.gen2.Mon")
local Phone = require("src.core.gen2.Phone")
local HallOfFame = require("src.core.gen2.HallOfFame")

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  GOT_SS_TICKET_FROM_ELM = 42, BEAT_ELITE_FOUR = 73, DECO_SILVER_TROPHY = 601,
  BEAT_ELITE_4_WILL = 748, BEAT_ELITE_4_KOGA = 749, BEAT_ELITE_4_BRUNO = 750, BEAT_ELITE_4_KAREN = 751,
  BEAT_CHAMPION_LANCE = 752, ROUTE_36_SUDOWOODO = 1738, WHIRL_ISLAND_LUGIA_CHAMBER_LUGIA = 1813,
}

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

local function heal(game)
  for _, mon in ipairs(game.save.party or {}) do
    mon.hp = mon.maxHp or (mon.stats and mon.stats.hp) or mon.hp
    mon.status = nil
    for _, m in ipairs(mon.moves or {}) do m.pp = m.maxPp or m.pp end
  end
end

return function(game)
  L.open("league")
  L.U.wait(30)
  L.check(game.world and game.world.map, "the world is up")
  local function ev(name) return game.world.events:get(EV[name]) and true or false end
  local chained = L.start(game, "league", {
    badges = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER", "RISING" },
    party = 1, level = 88, partyLevel = 85, fill = true, room = 0, settle = W.settle,
    set = function() end,
    chain = function()
      -- Ice Beam on the Lapras for Lance's dragons, as the stand-in party has.
      L.assistMove(game, "ICE_BEAM", "LAPRAS", 75, "Lance's dragons")
    end,
  })
  local world, data, save = game.world, game.data, game.save
  if not chained then

  -- Feraligatr leads: the driver picks one move per battle, Ice Beam
  -- first among the strongest (Lance's dragons; a Flamethrower lead stalls
  -- on Flash Fire).
  local lead = Mon.new(data, "FERALIGATR", 100)
  lead.moves = { mv("ICE_BEAM"), mv("SURF"), mv("CRUNCH"), mv("EARTHQUAKE", 10) }
  -- Lapras second, Ice Beam too: Lance's last Dragonite outlasts a
  -- Flamethrower.
  local second = Mon.new(data, "LAPRAS", 100)
  second.moves = { mv("ICE_BEAM"), mv("SURF"), mv("THUNDERBOLT"), mv("PSYCHIC_M") }
  local third = Mon.new(data, "TYPHLOSION", 100)
  third.moves = { mv("FLAMETHROWER"), mv("THUNDERPUNCH"), mv("CRUNCH"), mv("EARTHQUAKE", 10) }
  -- A full party with Ice Beam: a Dragon Dance Dragonite sweeps three.
  local function iceMon(species)
    local mon = Mon.new(data, species, 100)
    mon.moves = { mv("ICE_BEAM"), mv("SURF"), mv("BODY_SLAM"), mv("REST", 10) }
    return mon
  end
  save.party = { lead, second, iceMon("DEWGONG"), iceMon("CLOYSTER"), iceMon("JYNX"), third }
  L.say("stand-in: a Feraligatr, a Lapras, a Dewgong, a Cloyster, a Jynx and a Typhlosion L100")
  end
  P.reach(game, "INDIGO_PLATEAU_POKECENTER_1F", 10, 12, "up", "the Indigo Plateau's Pokemon Center")
  P.input = function() if game.world.choicebox then return "b" end end

  -- 1. The four Elite rooms.
  local rooms = {
    { "WILLS_ROOM", "Will", "BEAT_ELITE_4_WILL", "KOGAS_ROOM" },
    { "KOGAS_ROOM", "Koga", "BEAT_ELITE_4_KOGA", "BRUNOS_ROOM" },
    { "BRUNOS_ROOM", "Bruno", "BEAT_ELITE_4_BRUNO", "KARENS_ROOM" },
    { "KARENS_ROOM", "Karen", "BEAT_ELITE_4_KAREN", "LANCES_ROOM" },
  }
  for _, r in ipairs(rooms) do
    local room, name, flag, nextRoom = r[1], r[2], r[3], r[4]
    heal(game)
    P.goTo(game, room)
    P.settle(game)
    L.check(game.world.map.id == room, "into %s's room (%s)", name, game.world.map.id)
    -- The entrance scene walks the player in and shuts the door: the cell
    -- the player came in by is a wall now.
    local _, px, py = W.where(game.world)
    L.check(py < 17, "%s's room: walked in to (%d,%d)", name, px, py)
    L.check(not game.world.map:isWalkableCell(5, 15),
      "%s's room: the door behind is shut", name)
    P.shot(game, room:lower())
    local m = P.mark()
    P.talkAt(game, 5, 7, name)
    P.settle(game)
    local talk = P.joined(P.since(m))
    L.say("%s: %s", name, talk:gsub("\n", " "):sub(1, 300))
    L.check(ev(flag), "%s beaten (%s)", name, flag)
    L.check(game.world.map:isWalkableCell(4, 2) or game.world.map:isWalkableCell(5, 2),
      "%s's room: the way ahead is open", name)
    P.goTo(game, nextRoom)
  end

  -- 2. Lance.  The coord events at (6,5) and (7,5) walk the player up to
  -- him; after the win Mary and Oak come in and Lance leads on into the
  -- Hall of Fame, whose scene runs into the induction and the credits.
  heal(game)
  P.settle(game)
  L.check(game.world.map.id == "LANCES_ROOM", "into Lance's room (%s)", game.world.map.id)
  P.shot(game, "lances-room")
  -- Stand-in: Sudowoodo beaten on Route 36 and Lugia fought, neither caught,
  -- so RespawnOneOffs has something to put back.
  -- In chain mode the run's own: Sudowoodo was fought on Route 36
  -- (ecruteak.lua); only what the run has not done is set (phase 32).
  local byHand = {}
  for _, e in ipairs({ { "ROUTE_36_SUDOWOODO", "Sudowoodo" }, { "WHIRL_ISLAND_LUGIA_CHAMBER_LUGIA", "Lugia" } }) do
    if not (chained and ev(e[1])) then
      game.world.events:set(EV[e[1]], true)
      byHand[#byHand + 1] = e[2]
    end
  end
  if #byHand > 0 then L.say("stand-in: %s beaten, not caught", table.concat(byHand, " and ")) end
  -- Chain mode: the Lapras that learnt Ice Beam leads against his dragons,
  -- as a player would order the party (phase 32: a run lost to his
  -- Dragonite with a Pidgeot in, and the driver never switches).
  if chained then
    local party = save.party
    for i = 2, #party do
      local knows = false
      for _, mvx in ipairs(party[i].moves or {}) do
        if (type(mvx) == "table" and mvx.id or mvx) == "ICE_BEAM" then knows = true end
      end
      if knows and not (party[i].isEgg or party[i].egg) then
        table.insert(party, 1, table.remove(party, i))
        L.say("assist: %s leads against Lance (Ice Beam for his dragons)", tostring(party[1].species))
        break
      end
    end
  end
  local m = P.mark()
  local screens, shotHall, shotCredits = {}, false, false
  local function top()
    local t = game.stack:top()
    return t and (t.screenId or t.name or t.kind) or "?"
  end
  local pushed = {}
  local push = game.world.pushScreen
  game.world.pushScreen = function(self, id, opts)
    pushed[id] = true
    screens[#screens + 1] = id
    return push(self, id, opts)
  end
  P.stop = function() return pushed.Gen2HallOfFame end
  P.walkTo(game, 6, 6)
  W.step(game, "up", true)
  -- 3. The Hall of Fame and the credits, to the title screen, then
  -- CONTINUE: the induction saved the game with New Bark as the spawn.
  local beat, beatElite, trophy, home = false, false, false, nil
  local lastTop, frames = nil, 0
  for _ = 1, 20000 do
    local w = game.world
    local id = top()
    if not screens[#screens] or screens[#screens] ~= id then screens[#screens + 1] = id end
    if w and w.events then
      beat = beat or ev("BEAT_CHAMPION_LANCE")
      beatElite = beatElite or ev("BEAT_ELITE_FOUR")
      trophy = trophy or ev("DECO_SILVER_TROPHY")
    end
    local t = game.stack:top()
    if t ~= lastTop then
      L.say("top: %s after %d frames", tostring(screens[#screens]), frames)
      lastTop, frames = t, 0
    end
    if pushed.Gen2HallOfFame and not pushed.Gen2Credits and frames % 150 == 0 then
      P.shot(game, "hall-of-fame-" .. frames); shotHall = true
    end
    if pushed.Gen2Credits and not pushed.Gen2TitleState and frames % 300 == 0 then
      P.shot(game, "credits-" .. frames); shotCredits = true
    end
    if w and w.map and shotCredits and (w.map.id == "NEW_BARK_TOWN" or w.map.id:find("PLAYERS_HOUSE")) and not P.busy(w) then
      home = w.map.id
      break
    end
    if w and w.map and not pushed.Gen2HallOfFame and (P.busy(w) or P.inBattle(game)) then
      P.through(game, "Lance's room")
    else
      L.U.tap(game, "a")
      L.U.wait(5)
      frames = frames + 5
    end
  end
  L.say("screens: %s", table.concat(screens, " > "))
  local lance = P.joined(P.since(m))
  L.say("the League's end: %s", lance:gsub("\n", " "):sub(1, 1500))
  L.check(beat, "Lance beaten (EVENT_BEAT_CHAMPION_LANCE)")
  L.check(beatElite, "the Elite Four beaten (EVENT_BEAT_ELITE_FOUR)")
  L.check(trophy, "Lance's silver trophy sent home")
  L.check(shotHall, "the Hall of Fame's screen")
  L.check(shotCredits, "the credits")
  L.check(home ~= nil, "CONTINUE after the credits: home in New Bark (%s)", tostring(home))
  P.input, P.stop = nil, nil

  -- The induction's record, read back from the save CONTINUE loaded: the
  -- newest team is the party as it stood.
  local save2 = game.save
  local team = HallOfFame.team(save2, 1)
  local mons = team and team.mons or {}
  -- The party's lead: the stand-in's Feraligatr, or the story's in chain mode.
  local leadSpecies = chained and tostring((save2.party[1] or {}).species) or "FERALIGATR"
  L.check(#mons == 6 and mons[1].species == leadSpecies,
    "the Hall of Fame's newest team: %d mons, %s first (%d teams)", #mons, tostring(mons[1] and mons[1].species),
    HallOfFame.teamCount(save2))
  L.check(not ev("ROUTE_36_SUDOWOODO") and not ev("WHIRL_ISLAND_LUGIA_CHAMBER_LUGIA"),
    "RespawnOneOffs: Sudowoodo and Lugia are back")
  -- 4. Back home, Elm's S.S. Ticket call (SPECIALCALL_SSTICKET, 5) rings
  -- wherever the player is: "Could you swing by my Lab?"
  L.check(not ev("GOT_SS_TICKET_FROM_ELM"), "no S.S. Ticket yet")
  local queued = Phone.specialCallVar(save2)
  L.check(queued == 5, "Elm's S.S. Ticket call is queued (%s)", tostring(queued))
  local m2 = P.mark()
  local PhoneRing = require("src.core.gen2.PhoneRing")
  local callerId, rung = PhoneRing.callerId, {}
  PhoneRing.callerId = function(name, className)
    local line = callerId(name, className)
    rung[#rung + 1] = line
    return line
  end
  P.input = function() if game.world.choicebox then return "a" end end
  for _, dir in ipairs({ "down", "up", "down", "up", "down", "up" }) do
    if Phone.specialCallVar(game.save) == 0 then break end
    W.step(game, dir, true)
    P.through(game, "New Bark")
  end
  P.input = nil
  PhoneRing.callerId = callerId
  local call = P.joined(P.since(m2))
  L.say("Elm's call: %s", call:gsub("\n", " "):sub(1, 400))
  L.check(call:find("swing by", 1, true) ~= nil and Phone.specialCallVar(game.save) == 0,
    "Elm calls about the S.S. Ticket (%s)", tostring(Phone.specialCallVar(game.save)))
  L.check(rung[1] == "Prof.Elm: Pokémon Prof.", "the caller line is Polished's (%s)", tostring(rung[1]))
  P.shot(game, "new-bark")

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.pass("the Pokemon League, the Hall of Fame and the credits")
end
