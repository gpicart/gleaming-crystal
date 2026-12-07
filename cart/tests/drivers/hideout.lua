-- Phase 9, PR 3: the Rocket Hideout and Pryce (docs/dev/phase9-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/hideout.lua
--
-- 1. Mahogany's mart: Lance and Dragonite uncover the stairs (scene 1, set
--    by Lance's ask at the Lake).
-- 2. B1F: a security camera's two grunts, a trap's Pokemon, the secret
--    switch behind the Persian statue (the cameras off).
-- 3. B2F: Lance heals the party; B3F: the rival, the two grunts' passwords,
--    Petrel at the boss's door; B2F again: Ariana with Lance, the locked
--    door, the three Electrodes, the transmitter, the Hideout cleared and
--    Lance's TM.
-- 4. The weird broadcast on the Pokegear, Pryce's gym: the ice, his
--    trainers, Pryce, the Glacier Badge and his TM.
--
-- Stand-ins, all logged: the party, the six badges and the events up to
-- Lance's ask (mahogany.lua plays those), the warps that start each part.
--
-- Chain mode (phase 31, tools/longrun.sh): from mahogany.lua's save at the
-- Lake of Rage, walked to the mart and the gym.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "hideout")
local Mon = require("src.battle.gen2.Mon")

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  GOT_TM67_AVALANCHE = 14, CLEARED_ROCKET_HIDEOUT = 40, LANCE_HEALED = 80, DECIDED_TO_HELP_LANCE = 99,
  GOT_TM46_THIEF_FROM_LANCE = 297, UNCOVERED_STAIRCASE = 621, TURNED_OFF_SECURITY_CAMERAS = 622,
  SECURITY_CAMERA_1 = 623, LEARNED_HAIL_GIOVANNI = 650, OPENED_DOOR_TO_TRANSMITTER = 651,
  LEARNED_SLOWPOKETAIL = 652, LEARNED_RATICATE_TAIL = 653, OPENED_DOOR_TO_GIOVANNIS_OFFICE = 654,
  BEAT_JASMINE = 744, BEAT_PRYCE = 746, BEAT_PETREL_2 = 1449, BEAT_ARIANA_2 = 1453,
  MAHOGANY_TOWN_POKEFAN_M_BLOCKS_GYM = 1841,
}

local function runtimeModule(suffix)
  for name, mod in pairs(package.loaded) do
    if type(name) == "string" and name:find("runtime%." .. suffix .. "$") then return mod end
  end
end

local function itemId(polished)
  local Items = runtimeModule("Items")
  return Items and Items.engineId and Items.engineId(polished) or polished
end

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

local function heal(game)
  for _, mon in ipairs(game.save.party or {}) do
    mon.hp = mon.maxHp or (mon.stats and mon.stats.hp) or mon.hp
    mon.status = nil
    for _, m in ipairs(mon.moves or {}) do m.pp = m.maxPp or m.pp end
  end
end

-- A trainer by where it stood: one that saw the player walked up to it,
-- so it is spoken to where it is now.
local function talkTrainer(P2, game, x, y, label)
  for _, n in ipairs(game.world.npcs or {}) do
    if n.def and (n.def.x == x and n.def.y == y) and not n.hidden then
      return P2.talkAt(game, n.cellX, n.cellY, label)
    end
  end
  return P2.talkAt(game, x, y, label)
end

local function npcBySprite(game, sprite)
  for _, n in ipairs(game.world.npcs or {}) do
    if n.def and n.def.sprite == sprite and not n.hidden then return n end
  end
end

return function(game)
  L.open("hideout")
  L.game = game
  L.U.wait(30)
  L.check(game.world and game.world.map, "the world is up")
  local function ev(name) return game.world.events:get(EV[name]) and true or false end
  local chained = L.start(game, "hideout", {
    badges = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL" },
    events = { EV.BEAT_JASMINE, EV.DECIDED_TO_HELP_LANCE }, party = 1, level = 60, partyLevel = 52, settle = W.settle,
    set = function()
      local lead = Mon.new(game.data, "TYPHLOSION", 75)
      lead.moves = { mv("FLAMETHROWER"), mv("CRUNCH"), mv("EARTHQUAKE", 10), mv("THUNDERPUNCH") }
      local second = Mon.new(game.data, "FERALIGATR", 75)
      second.moves = { mv("SURF"), mv("CRUNCH"), mv("ICE_PUNCH") }
      game.save.party = { lead, second }
      game.save.player.money = 20000
      game.world.mapScenes.MAHOGANY_MART_1F = 1
      L.say("stand-in: a Typhlosion L75 and a Feraligatr L75, 20000 money, the mart's scene 1")
    end,
    chain = function() game.save.repelSteps = 99999 end,
  })
  local world, data, save = game.world, game.data, game.save
  if chained then
    L.check((game.world.mapScenes.MAHOGANY_MART_1F or 0) == 1, "Lance's ask set the mart's scene (%s)",
      tostring(game.world.mapScenes.MAHOGANY_MART_1F))
    L.check(not ev("CLEARED_ROCKET_HIDEOUT"), "the Hideout is not cleared yet")
  end

  -- Every yes/no answered yes, no nickname.
  local badgeShot = false
  P.input = function()
    local w = game.world
    -- The badge's line with its icon, once, while the jingle plays.
    if not badgeShot and (w.lastText or ""):find("Glacier Badge.", 1, true) then
      badgeShot = true
      for _ = 1, 200 do
        local box = w.stayedTextBox or game.stack:top()
        if type(box) == "table" and box.cartItemIcon and box.done then break end
        L.U.wait(1)
      end
      P.shot(game, "badge")
    end
    if w.choicebox then
      if (w.lastText or ""):find("nickname", 1, true) then return "b" end
      return "a"
    end
  end

  local m, battles, pages
  -- HIDEOUT_FROM=gym starts at the gym, the Hideout cleared (a stand-in).
  if os.getenv("HIDEOUT_FROM") == "gym" then
    L.say("stand-in: the Hideout cleared (HIDEOUT_FROM=gym)")
    world.events:set(EV.CLEARED_ROCKET_HIDEOUT, true)
    world.events:set(EV.TURNED_OFF_SECURITY_CAMERAS, true)
    -- The man by the gym's door steps away when the Hideout is cleared.
    world.events:set(EV.MAHOGANY_TOWN_POKEFAN_M_BLOCKS_GYM, true)
  else
    -- 1. The mart.
    P.reach(game, "MAHOGANY_TOWN", 11, 8, "up", "Mahogany Town by the mart")
    m = P.mark()
    P.goTo(game, "MAHOGANY_MART_1F")
    P.settle(game)
    local lance = P.joined(P.since(m))
    L.say("the mart: %s", lance:sub(1, 300))
    L.check(ev("UNCOVERED_STAIRCASE"), "Lance and Dragonite uncover the stairs")
    P.shot(game, "mart-stairs")
    heal(game)

    -- 2. B1F.
    P.goTo(game, "TEAM_ROCKET_BASE_B1F")
    L.check(game.world.map.id == "TEAM_ROCKET_BASE_B1F", "B1F (%s)", game.world.map.id)
    P.shot(game, "b1f")
    battles = #P.log
    m = P.mark()
    P.walkTo(game, 24, 3)
    P.settle(game)
    L.say("the camera: %s", P.joined(P.since(m)):sub(1, 200))
    L.check(#P.log > battles, "a camera calls a grunt (%d battles)", #P.log - battles)
    heal(game)
    P.mark()
    pages = P.talkFacing(game, 19, 11, "up", "the secret switch")
    L.say("the switch: %s", P.joined(pages or {}):sub(1, 200))
    L.check(ev("TURNED_OFF_SECURITY_CAMERAS"), "the secret switch turns the cameras off")
    heal(game)

    -- 3. B2F: Lance heals the party by the stairs.
    P.goTo(game, "TEAM_ROCKET_BASE_B2F")
    L.check(game.world.map.id == "TEAM_ROCKET_BASE_B2F", "B2F (%s)", game.world.map.id)
    P.settle(game)
    P.shot(game, "b2f")
    for _, mon in ipairs(save.party) do mon.hp = 1 end
    m = P.mark()
    P.walkTo(game, 5, 14)
    P.settle(game)
    L.say("Lance: %s", P.joined(P.since(m)):sub(1, 200))
    L.check(ev("LANCE_HEALED"), "Lance heals the party")
    L.check(save.party[1].hp == save.party[1].maxHp, "the party is healed (%s/%s)", save.party[1].hp,
      save.party[1].maxHp)

    -- B3F: Lance's passwords on arrival, then the floor's two parts.  The
    -- bottom (from B2F's east stairs) holds the two grunts; the west part
    -- (from B2F's north-west stairs, by the top corridor) holds the rival and
    -- the boss's door.
    local function by(x, y, to)
      for _, w in ipairs(game.world.map.def.warps or {}) do
        if w.x == x and w.y == y then
          P.takeWarp(game, w, to)
          L.check(game.world.map.id == to, "the stairs at (%d,%d) to %s (%s)", x, y, to, game.world.map.id)
          return
        end
      end
      L.fail("no warp at (%d,%d) on %s", x, y, game.world.map.id)
    end
    m = P.mark()
    by(27, 14, "TEAM_ROCKET_BASE_B3F")
    P.settle(game)
    L.say("B3F on arrival: %s", P.joined(P.since(m)):sub(1, 300))
    L.check((game.world.mapScenes.TEAM_ROCKET_BASE_B3F or 0) >= 1, "Lance tells of the two passwords")
    P.shot(game, "b3f")
    heal(game)
    -- The battle ends the script (endifjustbattled); the password comes
    -- when the grunt is spoken to again.
    talkTrainer(P, game, 21, 7, "the Slowpoke Tail grunt")
    P.settle(game)
    heal(game)
    pages = talkTrainer(P, game, 21, 7, "the Slowpoke Tail grunt, beaten")
    L.say("the grunt: %s", P.joined(pages or {}):sub(1, 200))
    L.check(ev("LEARNED_SLOWPOKETAIL"), "the grunt gives away 'Slowpoke Tail'")
    -- The battle ends the script (endifjustbattled); the password comes
    -- when the grunt is spoken to again.
    talkTrainer(P, game, 5, 14, "the Raticate Tail grunt")
    P.settle(game)
    heal(game)
    pages = talkTrainer(P, game, 5, 14, "the Raticate Tail grunt, beaten")
    L.say("the grunt: %s", P.joined(pages or {}):sub(1, 200))
    L.check(ev("LEARNED_RATICATE_TAIL"), "the grunt gives away 'Raticate Tail'")
    by(27, 2, "TEAM_ROCKET_BASE_B2F")
    heal(game)
    by(3, 2, "TEAM_ROCKET_BASE_B3F")
    heal(game)
    m = P.mark()
    P.walkTo(game, 8, 10)
    P.settle(game)
    L.say("the rival: %s", P.joined(P.since(m)):sub(1, 200))
    L.check((game.world.mapScenes.TEAM_ROCKET_BASE_B3F or 0) >= 2, "the rival shoves past (scene %s)",
      tostring(game.world.mapScenes.TEAM_ROCKET_BASE_B3F))
    local door = P.talkFacing(game, 10, 9, "up", "the boss's door")
    L.say("the door: %s", P.joined(door or {}):sub(1, 200))
    L.check(ev("OPENED_DOOR_TO_GIOVANNIS_OFFICE"), "the passwords open the boss's door")
    P.shot(game, "b3f-door")
    heal(game)
    m = P.mark()
    P.walkTo(game, 10, 8)
    P.settle(game)
    L.say("Petrel: %s", P.joined(P.since(m)):sub(1, 300))
    L.check(ev("BEAT_PETREL_2"), "Petrel is beaten")
    heal(game)
    pages = P.talkAt(game, 7, 2, "the Murkrow")
    L.say("the Murkrow: %s", P.joined(pages or {}):sub(1, 200))
    L.check(ev("LEARNED_HAIL_GIOVANNI"), "the Murkrow gives away 'Hail Giovanni'")

    -- B2F again, round to the transmitter's door; Ariana with Lance past it.
    by(3, 2, "TEAM_ROCKET_BASE_B2F")
    by(27, 2, "TEAM_ROCKET_BASE_B3F")
    by(27, 14, "TEAM_ROCKET_BASE_B2F")
    heal(game)
    door = P.talkFacing(game, 14, 12, "up", "the transmitter's door")
    L.say("the door: %s", P.joined(door or {}):sub(1, 200))
    L.check(ev("OPENED_DOOR_TO_TRANSMITTER"), "'Hail Giovanni' opens the transmitter's door")
    m = P.mark()
    P.walkTo(game, 14, 11)
    P.settle(game)
    L.say("Ariana: %s", P.joined(P.since(m)):sub(1, 400))
    L.check(ev("BEAT_ARIANA_2"), "Ariana is beaten, with Lance and Dragonite")
    P.shot(game, "b2f-ariana")
    heal(game)
    -- WILD SCALING on for the Electrodes (gpicart's playtest, 2026-11-25):
    -- the scripted `loadwildmon ELECTRODE, 33` goes up to reference - 10.
    local Options = runtimeModule("Options")
    local Scaling = runtimeModule("battle%.Scaling")
    local wasWild = Options and Options.get(save, "wildScaling")
    if Options then Options.set(save, "wildScaling", true) end
    local want = Scaling and Scaling.wildLevel(33, 33, Scaling.reference(save, Options.get(save, "scaleFrom")))
    for i, y in ipairs({ 5, 7, 9 }) do
      heal(game)
      if not ev("CLEARED_ROCKET_HIDEOUT") then
        m = P.mark()
        battles = #P.log
        P.talkAt(game, 7, y, "Electrode " .. i)
        P.settle(game)
        L.say("Electrode %d: %s", i, P.joined(P.since(m)):sub(1, 300))
        local entry = #P.log > battles and P.log[#P.log]
        L.check(entry and want and entry.party:find("L" .. want, 1, true) ~= nil,
          "WILD SCALING raises Electrode %d: %s (want L%s)", i, tostring(entry and entry.party), tostring(want))
      end
    end
    if Options then Options.set(save, "wildScaling", wasWild) end
    L.check(ev("CLEARED_ROCKET_HIDEOUT"), "the three Electrodes down, the Hideout is cleared")
    L.check(ev("GOT_TM46_THIEF_FROM_LANCE"), "Lance gives TM Thief")
    L.check(ev("MAHOGANY_TOWN_POKEFAN_M_BLOCKS_GYM"), "the man by the gym's door steps away")
    P.shot(game, "cleared")
    local tx = P.talkFacing(game, 12, 10, "up", "the transmitter")
    L.say("the transmitter: %s", P.joined(tx or {}):sub(1, 200))
  end

  -- 4. Pryce's gym.
  P.reach(game, "MAHOGANY_TOWN", 6, 14, "up", "Mahogany Town by the gym")
  L.check(not P.npcAt(game.world, 6, 14), "nobody stands in the gym's door")
  heal(game)
  P.goTo(game, "MAHOGANY_GYM")
  L.check(game.world.map.id == "MAHOGANY_GYM", "Pryce's gym (%s)", game.world.map.id)
  P.shot(game, "gym")
  battles = #P.log
  m = P.mark()
  -- The ice: the walk plans each slide (walking.lua's route), the gym's
  -- trainers stop it on the way.
  for _ = 1, 4 do
    if P.walkTo(game, 5, 4) then break end
  end
  L.say("by Pryce at (%s)", table.concat({ select(2, W.where(game.world)) }, ","))
  -- The walk's fight always picks the strongest move and is lost in a
  -- switch's menus: a Machamp L80 with Close Combat fights Pryce alone, the
  -- party back after (a stand-in, logged).
  local party = save.party
  local machamp = Mon.new(data, "MACHAMP", 80)
  machamp.moves = { mv("CLOSE_COMBAT", 5), mv("ROCK_SLIDE", 10) }
  save.party = { machamp }
  L.say("stand-in: a Machamp L80 alone against Pryce")
  -- Phase 34, PR 3: a loss (Hard's report run lost here) is fought again,
  -- the Machamp healed, from beside Pryce.
  P.boss(game, "Pryce", {
    fight = function() pages = P.talkFacing(game, 5, 3, "up", "Pryce") end,
    won = function() return ev("BEAT_PRYCE") end,
  })
  save.party = party
  heal(game)
  L.say("Pryce: %s", P.joined(P.since(m)):sub(1, 600))
  L.check(ev("BEAT_PRYCE"), "Pryce is beaten (%d battles in the gym)", #P.log - battles)
  L.check(save.player.badges.GLACIER, "the Glacier Badge")
  L.check(ev("GOT_TM67_AVALANCHE"), "Pryce gives TM Avalanche")
  P.shot(game, "pryce")
  L.check(P.joined(P.since(m)):find("received\nthe Glacier Badge.", 1, true) ~= nil,
    "the badge's line (GiveBadgeScript)")

  -- The weird broadcast: Pryce's script queues Elm's call, which rings on
  -- the first steps outside.
  local Phone = require("src.core.gen2.Phone")
  L.check(Phone.specialCallVar(save) == 4, "Elm's call is queued (special call %s)",
    tostring(Phone.specialCallVar(save)))
  heal(game)
  m = P.mark()
  P.goTo(game, "MAHOGANY_TOWN")
  W.step(game, "down", true)
  P.through(game, "outside the gym")
  for _ = 1, 6 do
    if P.joined(P.since(m)):find("radio", 1, true) then break end
    W.step(game, "right", true)
    P.through(game, "outside the gym")
    W.step(game, "left", true)
    P.through(game, "outside the gym")
  end
  L.say("the call: %s", P.joined(P.since(m)):sub(1, 400))
  P.shot(game, "elm-call")
  L.check(P.joined(P.since(m)):find("radio broadcasts", 1, true) ~= nil, "Elm calls about the weird broadcast")

  L.pass("the Rocket Hideout and Pryce")
end
