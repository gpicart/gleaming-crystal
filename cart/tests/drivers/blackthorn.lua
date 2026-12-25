-- Phase 10, PR 3: Clair, the Dragon's Den and the Shrine's test, Routes 45
-- and 46 (docs/dev/phase10-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/blackthorn.lua
--
-- 1. Blackthorn Gym: 2F's three boulders pushed with Strength into their
--    holes (usestonetable), each landing on 1F where its callback turns the
--    pit under it into floor (changeblock); the gym's trainers and Clair,
--    who holds back the badge and sends the player to the Dragon's Den.
-- 2. The Dragon's Den: through 1F and over B1F's water to the Shrine.
-- 3. The Shrine's test: five questions (loadmenu + verticalmenu), all
--    answered right; Clair comes in, the elder gives the Rising Badge, the
--    Master Ball call is queued; then Dratini with Extreme Speed.
-- 4. Back on B1F, Clair gives TM Dragon Pulse.
-- 5. Routes 45 and 46 south to Route 29.
--
-- Stand-ins, all logged: the party and the seven badges, the warp to
-- Blackthorn City, any cell the walk cannot reach.
--
-- Chain mode (phase 31, tools/longrun.sh): from icepath.lua's save in
-- Blackthorn; the Dragon Tamer has stepped aside for the story's own
-- reason (the Radio Tower), a Lapras for Surf and Whirlpool is an assist,
-- and the walk to Route 45 is the city's own.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "blackthorn")
local Mon = require("src.battle.gen2.Mon")

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  GOT_TM59_DRAGON_PULSE = 15, GOT_DRATINI = 288, ANSWERED_DRAGON_MASTER_QUIZ_WRONG = 292,
  BEAT_CLAIR = 747, BOULDER_IN_BLACKTHORN_GYM_1 = 1755, BOULDER_IN_BLACKTHORN_GYM_2 = 1756,
  BOULDER_IN_BLACKTHORN_GYM_3 = 1757, CLEARED_RADIO_TOWER = 39,
  BLACKTHORN_CITY_DRAGON_TAMER_BLOCKS_GYM = 1716, BLACKTHORN_CITY_DRAGON_TAMER_DOES_NOT_BLOCK_GYM = 1717,
}

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

local function heal(game)
  for _, mon in ipairs(game.save.party or {}) do
    mon.hp = mon.maxHp or (mon.stats and mon.stats.hp) or mon.hp
    mon.status = nil
    for _, m in ipairs(mon.moves or {}) do m.pp = m.maxPp or m.pp end
  end
end

-- 2F's stone table (maps/BlackthornGym2F.asm): boulder -> its hole.
local BOULDERS = {
  { from = { 8, 2 }, hole = { 8, 3 } },
  { from = { 2, 3 }, hole = { 2, 5 } },
  { from = { 6, 16 }, hole = { 8, 7 } },
}

-- Pushes each boulder on this map to its hole, in whichever order the room
-- allows (icepath.lua's loop).
-- The holes and the ladders, which a push's walk keeps off.
local function holes(game, list)
  local avoid = {}
  for _, b in ipairs(list) do avoid[b.hole[1] .. "," .. b.hole[2]] = true end
  for _, w in ipairs(game.world.map.def.warps or {}) do avoid[w.x .. "," .. w.y] = true end
  return avoid
end

local function boulders(game, list)
  local avoid = holes(game, list)
  local left = {}
  for i, b in ipairs(list) do
    local npc = P.npcAt(game.world, b.from[1], b.from[2])
    L.check(npc ~= nil, "boulder %d at (%d,%d)", i, b.from[1], b.from[2])
    left[#left + 1] = { i = i, b = b, npc = npc }
  end
  while #left > 0 do
    local pick
    for k, e in ipairs(left) do
      if P.boulderPlan(game.world, e.npc.cellX, e.npc.cellY, e.b.hole[1], e.b.hole[2], avoid) then pick = k break end
    end
    if not pick then
      local t = {}
      for _, e in ipairs(left) do t[#t + 1] = ("%d at (%d,%d)"):format(e.i, e.npc.cellX, e.npc.cellY) end
      local n = {}
      for _, o in ipairs(game.world.npcs or {}) do
        if not o.hidden then n[#n + 1] = ("(%d,%d)"):format(o.cellX, o.cellY) end
      end
      L.fail("no boulder can reach its hole now: %s; player at (%d,%d); objects at %s", table.concat(t, ", "),
        game.world.player.cellX, game.world.player.cellY, table.concat(n, " "))
    end
    local e = table.remove(left, pick)
    local steps, pages = P.pushBoulder(game, e.npc.cellX, e.npc.cellY, e.b.hole[1], e.b.hole[2], avoid, "boulder " .. e.i)
    P.settle(game)
    L.say("boulder %d: %d moves; %s", e.i, steps, P.joined(pages):gsub("\n", " "))
    L.check(not P.npcAt(game.world, e.b.hole[1], e.b.hole[2]), "boulder %d fell through the hole", e.i)
  end
end

return function(game)
  L.open("blackthorn")
  L.U.wait(30)
  L.check(game.world and game.world.map, "the world is up")
  local function ev(name) return game.world.events:get(EV[name]) and true or false end
  local chained = L.start(game, "blackthorn", {
    badges = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER" },
    events = { EV.CLEARED_RADIO_TOWER }, items = { "HM_STRENGTH", "HM_WHIRLPOOL" },
    party = 1, level = 68, partyLevel = 60, settle = W.settle,
    set = function()
      local lead = Mon.new(game.data, "LAPRAS", 75)
      lead.moves = { mv("ICE_BEAM", 10), mv("SURF"), mv("STRENGTH"), mv("WHIRLPOOL") }
      local second = Mon.new(game.data, "TYPHLOSION", 70)
      second.moves = { mv("FLAMETHROWER"), mv("CRUNCH"), mv("EARTHQUAKE", 10), mv("THUNDERPUNCH") }
      game.save.party = { lead, second }
      game.save.player.money = 20000
      L.say("stand-in: a Lapras L75 (Ice Beam, Surf, Strength, Whirlpool) and a Typhlosion L70, 20000 money")
      -- The gym's door is kept by a Dragon Tamer until the Radio Tower is
      -- taken back (RadioTower5F.asm moves him aside).
      L.say("stand-in: the Radio Tower taken back (the Dragon Tamer stands aside)")
      game.world.events:set(EV.BLACKTHORN_CITY_DRAGON_TAMER_BLOCKS_GYM, true)
      game.world.events:set(EV.BLACKTHORN_CITY_DRAGON_TAMER_DOES_NOT_BLOCK_GYM, false)
    end,
    chain = function()
      game.save.repelSteps = 99999
      L.assistMon(game, "LAPRAS", 65, { "SURF", "ICE_BEAM", "STRENGTH", "WHIRLPOOL" }, "Surf and Whirlpool")
      L.assistMove(game, "WHIRLPOOL", "LAPRAS", 65, "the Dragon's Den")
      L.assistMove(game, "STRENGTH", "MACHOKE", 55, "Clair's boulders")
    end,
  })
  local world, data, save = game.world, game.data, game.save
  if chained then
    L.check(ev("BLACKTHORN_CITY_DRAGON_TAMER_BLOCKS_GYM") and not ev("BLACKTHORN_CITY_DRAGON_TAMER_DOES_NOT_BLOCK_GYM"),
      "the Radio Tower's end moved the Dragon Tamer aside")
  end

  -- 1. The gym.
  P.reach(game, "BLACKTHORN_CITY", 18, 13, "up", "Blackthorn City by the gym")
  P.goTo(game, "BLACKTHORN_GYM_1F")
  L.check(game.world.map.id == "BLACKTHORN_GYM_1F", "into Clair's gym (%s)", game.world.map.id)
  P.shot(game, "gym-1f")
  P.input = function() if game.world.choicebox then return "b" end end
  P.goTo(game, "BLACKTHORN_GYM_2F")
  L.check(game.world.map.id == "BLACKTHORN_GYM_2F", "up to 2F (%s)", game.world.map.id)
  -- 2F's other boulders are in the way: the one at (6,1) closes the top
  -- row to the first boulder's corner, so it goes to the row's end; the one
  -- at (3,3) closes the second boulder's corner (the top row's Ace Trainer
  -- stands west of it), so it goes up out of the way; the one at (8,14)
  -- closes the bottom corner behind the third boulder, so it goes down into
  -- that corner's last row.
  for _, h in ipairs({ { 6, 1, 9, 1, "the top row's boulder" }, { 3, 3, 3, 1, "the corner's boulder" },
      { 8, 14, 8, 17, "the bottom corner's boulder" } }) do
    local steps, _, b = P.pushBoulder(game, h[1], h[2], h[3], h[4], holes(game, BOULDERS), h[5])
    L.say("%s: %d moves, at (%s,%s)", h[5], steps, tostring(b and b.cellX), tostring(b and b.cellY))
    L.check(P.npcAt(game.world, h[3], h[4]) ~= nil, "%s at (%d,%d)", h[5], h[3], h[4])
  end
  boulders(game, BOULDERS)
  for k = 1, 3 do L.check(ev("BOULDER_IN_BLACKTHORN_GYM_" .. k), "boulder %d's flag", k) end
  P.shot(game, "gym-2f")
  -- Down the ladder at (7,9): its corner of 1F reaches Clair over the
  -- pits the boulders filled ($3b at (8,2) and (8,6)).
  local ladder
  for _, w in ipairs(game.world.map.def.warps or {}) do
    if w.x == 7 and w.y == 9 then ladder = w end
  end
  P.takeWarp(game, ladder, "BLACKTHORN_GYM_1F")
  L.check(game.world.map.id == "BLACKTHORN_GYM_1F" and game.world.player.cellY == 9,
    "down 2F's other ladder (%s %d,%d)",
    game.world.map.id, game.world.player.cellX, game.world.player.cellY)
  P.input = nil
  heal(game)
  P.shot(game, "gym-1f-filled")
  local standIns = #P.standIns
  P.walkTo(game, 5, 4)
  L.check(#P.standIns == standIns, "over the filled pits to Clair (%d,%d)", game.world.player.cellX,
    game.world.player.cellY)

  -- Clair: the battle, no badge, the Dragon's Den.
  local m = P.mark()
  -- Phase 34, PR 3: a loss (Hard's report run lost here) is fought again,
  -- healed, from where the player stands.
  P.boss(game, "Clair", {
    fight = function() P.talkFacing(game, 5, 3, "up", "Clair") end,
    won = function() return ev("BEAT_CLAIR") end,
  })
  heal(game)
  local clair = P.joined(P.since(m))
  L.say("Clair: %s", clair:gsub("\n", " "):sub(1, 700))
  L.check(ev("BEAT_CLAIR"), "Clair is beaten")
  L.check(not save.player.badges.RISING, "and holds back the badge")
  L.check(clair:find("Dragon's Den", 1, true) ~= nil, "she sends the player to the Dragon's Den")
  P.shot(game, "clair")

  -- 2. The Dragon's Den: the gramps stands aside, 1F, B1F's water to the
  -- Shrine.
  -- Out the way in: up the ladder by Clair, down the other to the door.
  local GYM = { BLACKTHORN_GYM_1F = true, BLACKTHORN_GYM_2F = true, BLACKTHORN_CITY = true }
  P.input = function() if game.world.choicebox then return "b" end end
  P.climb(game, "BLACKTHORN_CITY", GYM)
  L.check(game.world.map.id == "BLACKTHORN_CITY", "back out of the gym (%s)", game.world.map.id)
  -- The Den's mouth is over the pond north of the city; its gramps stands
  -- aside once Clair is beaten.
  L.check(not P.npcAt(game.world, 20, 2), "the gramps no longer blocks the Den")
  L.check(P.voyage(game, 20, 2, heal), "over the pond to the Den's mouth (%d,%d)",
    game.world.player.cellX, game.world.player.cellY)
  W.step(game, "up", true)
  P.settle(game)
  L.check(game.world.map.id == "DRAGONS_DEN_1F", "into the Dragon's Den (%s)", game.world.map.id)
  P.climb(game, "DRAGONS_DEN_B1F", { DRAGONS_DEN_1F = true, DRAGONS_DEN_B1F = true })
  L.check(game.world.map.id == "DRAGONS_DEN_B1F", "down to B1F (%s)", game.world.map.id)
  P.input = nil
  heal(game)
  P.shot(game, "den-b1f")
  -- B1F's water: the Shrine's island is behind the whirlpool at (30,17).
  L.check(P.voyage(game, 29, 17, heal), "over the water to the whirlpool (%d,%d)",
    game.world.player.cellX, game.world.player.cellY)
  P.input = function() if game.world.choicebox then return "a" end end
  game.world.player.facing = "right"
  local since = game.world.lastText or false
  L.U.tap(game, "a"); L.U.wait(10)
  local pool = P.joined(P.through(game, "the whirlpool", since))
  P.settle(game)
  P.input = nil
  L.say("the whirlpool: %s", pool:gsub("\n", " "))
  L.check(game.world.player.cellX == 31, "through the whirlpool (%d,%d)", game.world.player.cellX,
    game.world.player.cellY)
  local shrineDoor
  for _, w in ipairs(game.world.map.def.warps or {}) do
    -- The first of the three: the others are the back door, by the altar.
    if (w.map or w.destMap) == "DRAGON_SHRINE" then shrineDoor = shrineDoor or w end
  end
  L.check(P.voyage(game, shrineDoor.x, shrineDoor.y + 1, heal), "over the water to the Shrine's door (%d,%d)",
    game.world.player.cellX, game.world.player.cellY)

  -- 3. The Shrine's test: the right answer to each question (any of them
  -- where two are right).
  local RIGHT = { Ally = true, Friend = true, Strategy = true, Training = true, ["Tough person"] = true,
    Anybody = true, Love = true, Knowledge = true, Both = true }
  local asked, questions = {}, 0
  P.input = function(top)
    local items = top and top.header and top.header.items
    if items and top.row then
      local want
      for i, it in ipairs(items) do
        local label = type(it) == "table" and (it.text or it.label or it.name) or it
        if RIGHT[tostring(label)] then want = want or i end
      end
      if not want then return "b" end
      if top.row < want then return "down" end
      if top.row > want then return "up" end
      if not asked[top] then
        asked[top] = true
        questions = questions + 1
        L.say("question %d: %s", questions, tostring(type(items[want]) == "table" and items[want].text or items[want]))
      end
      return "a"
    end
    if game.world.choicebox then return "a" end
  end
  m = P.mark()
  W.step(game, "up", true)
  P.through(game, "the Shrine")
  P.settle(game)
  P.input = nil
  local shrine = P.joined(P.since(m))
  L.say("the Shrine: %s", shrine:gsub("\n", " "):sub(1, 1500))
  L.check(game.world.map.id == "DRAGON_SHRINE", "in the Shrine (%s)", game.world.map.id)
  L.check(questions == 5, "five questions (%d)", questions)
  L.check(not ev("ANSWERED_DRAGON_MASTER_QUIZ_WRONG"), "every answer right")
  L.check(save.player.badges.RISING, "the Rising Badge")
  local Phone = require("src.core.gen2.Phone")
  L.check(Phone.specialCallVar(save) == 8, "Elm's Master Ball call is queued (%s)",
    tostring(Phone.specialCallVar(save)))
  P.shot(game, "shrine")

  -- 4. Back on B1F: Clair and TM Dragon Pulse.
  m = P.mark()
  P.goTo(game, "DRAGONS_DEN_B1F")
  P.through(game, "Clair on B1F")
  P.settle(game)
  L.say("on B1F: %s", P.joined(P.since(m)):gsub("\n", " "):sub(1, 600))
  L.check(ev("GOT_TM59_DRAGON_PULSE"), "Clair gives TM Dragon Pulse")
  P.shot(game, "den-tm")

  -- 5. Back into the Shrine (the elder talks again once the map reloads):
  -- Dratini, with Extreme Speed for the test passed without a wrong answer.
  P.goTo(game, "DRAGON_SHRINE")
  L.check(game.world.map.id == "DRAGON_SHRINE", "back in the Shrine (%s)", game.world.map.id)
  local before = #save.party
  local elder
  for _, n in ipairs(game.world.npcs or {}) do
    if n.def and n.def.x == 4 and n.def.y == 5 and not n.hidden then elder = n end
  end
  L.check(elder ~= nil, "the elder is there")
  P.input = function() if game.world.choicebox then return "b" end end
  local dratini = P.joined(P.talkAt(game, elder.cellX, elder.cellY, "the elder"))
  P.input = nil
  L.say("the elder: %s", dratini:gsub("\n", " "):sub(1, 600))
  L.check(ev("GOT_DRATINI") and #save.party == before + 1, "Dratini from the elder (%d mons)", #save.party)
  local mon = save.party[#save.party]
  local moves = {}
  for _, mv2 in ipairs(mon.moves or {}) do moves[#moves + 1] = mv2.id end
  L.say("Dratini: %s L%d, %s, holding %s",
    tostring(mon.species), mon.level or 0, table.concat(moves, ","), tostring(mon.item))
  L.check(mon.species == "DRATINI" and mon.level == 15, "a Dratini at level 15")
  L.check(table.concat(moves, ","):find("EXTREMESPEED", 1, true) ~= nil, "with Extreme Speed")


  -- 6. Routes 45 and 46: south from Blackthorn, down Route 45's ledges and
  -- west onto Route 46, through its gate to Route 29.
  -- Elm's call rings outside, on the way out of the Den in chain mode.
  m = P.mark()
  P.reach(game, "BLACKTHORN_CITY", 21, 30, "down", "Blackthorn City's Pokemon Center door (no Fly in the party)")
  heal(game)
  P.input = function() if game.world.choicebox then return "b" end end
  P.leave(game, "down", "ROUTE_45")
  heal(game)
  P.shot(game, "route45")
  P.leave(game, "left", "ROUTE_46")
  heal(game)
  P.shot(game, "route46")
  P.goTo(game, "ROUTE_29_46_GATE")
  P.goTo(game, "ROUTE_29")
  P.input = nil
  L.check(game.world.map.id == "ROUTE_29", "down Routes 45 and 46 to Route 29 (%s)", game.world.map.id)
  -- Elm's call rang on the way (SPECIALCALL_MASTERBALL rings outside):
  -- Elm asks the player to swing by his lab.
  local calls = P.joined(P.since(m))
  local at = calls:find("swing by", 1, true)
  L.say("Elm's call: %s", at and calls:sub(math.max(1, at - 300), at + 200):gsub("\n", " ") or "none")
  L.check(at ~= nil and Phone.specialCallVar(save) == 0, "Elm called for the Master Ball (%s)",
    tostring(Phone.specialCallVar(save)))

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.pass("Clair, the Dragon's Den and the Shrine's test, Routes 45 and 46")
end
