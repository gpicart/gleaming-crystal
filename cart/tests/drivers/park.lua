-- Polished's Bug-Catching Contest in the running game (docs/dev/phase7-plan.md, PR 2).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/park.lua
--
-- 1. The tables: the engine's contest mons, rivals and flags are Polished's.
-- 2. On a Tuesday the Route 35 gate's officer takes the entry: the party is
--    masked to the lead, twenty Park Balls, the clock runs, five of the ten
--    rivals are in the park.
-- 3. The park's grass: a contest battle with one of Polished's contest mons,
--    Park Balls thrown from the battle menu until one holds.
-- 4. The clock runs out; the north gate's judging names Polished's rivals
--    and scores the player's catch with Polished's ContestScore; the party
--    comes back with the catch, and the prize is given.
-- 5. Another day: the officer's day check (Wednesday: no contest).
--
-- Stand-ins: the warp into the gate and onto the park's grass; the day and
-- hour set by hand; the
-- caught mon's HP set to 1 before each throw; the catch's stats raised so
-- it wins; the clock's start moved back an hour to end the contest.  All
-- logged.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "park")
local Mon = require("src.battle.gen2.Mon")
local Engine = require("src.core.gen2.BugContest")

local function loaded(pattern)
  for name, mod in pairs(package.loaded) do
    if type(name) == "string" and name:find(pattern) then return mod end
  end
end

return function(game)
  L.open("park")
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  L.check(world and world.map, "the world is up (%s)", tostring(world and world.map and world.map.id))
  local Contest = loaded("runtime%.BugContest$")
  L.check(Contest ~= nil, "the cart's BugContest is loaded")

  -- 1. The tables.
  local names = {}
  for _, r in ipairs(Engine.MONS) do names[#names + 1] = r.species end
  L.say("the contest mons: %s", table.concat(names, ", "))
  L.check(#Engine.MONS == 12, "twelve contest rows (%d)", #Engine.MONS)
  local hasYanma = false
  for _, r in ipairs(Engine.MONS) do if r.species == "YANMA" then hasYanma = true end end
  L.check(hasYanma, "Yanma is among them")
  L.check(Engine.CONTESTANTS[2].mons[1].species == "YANMA", "Ed brings a Yanma first (%s)",
    tostring(Engine.CONTESTANTS[2].mons[1].species))
  local johnny = Engine.contestantName(data, 10, "x")
  L.check(johnny:find("Johnny", 1, true) ~= nil, "slot 9 is Schoolboy Johnny (%s)", johnny)
  -- The flags as the engine reads them (v0.4.7: the event tables).
  local FLAGS = Engine.contestantFlags(game.world.eventTables)
  L.check(FLAGS[1] == 1774, "the first rival's flag is Polished's 1774 (%s)", tostring(FLAGS[1]))

  -- 2. The entry.
  local lead = Mon.new(data, "TYPHLOSION", 30)
  lead.moves = { { id = "LEER", pp = 30, maxPp = 30 } }
  local second = Mon.new(data, "PIDGEY", 12)
  save.party = { lead, second }
  save.inventory = save.inventory or {}
  world.clockDay, world.clockHour = Engine.TUESDAY, 10
  L.say("stand-in: Tuesday, 10 in the morning")
  L.say("stand-in: warped into the Route 35 gate")
  world:warpToMapId("ROUTE_35_NATIONAL_PARK_GATE", 15, 6, "up"); P.settle(game)
  local officer = P.npcAt(game.world, 14, 1)
  L.check(officer ~= nil, "the contest officer is at his desk on a Tuesday")
  local nicknamed, podiumShot = false, false
  P.input = function()
    local w = game.world
    local text = w.lastText or ""
    if w.choicebox and text:lower():find("nickname", 1, true) then nicknamed = true return "b" end
    if not podiumShot and text:find("No.1", 1, true) then podiumShot = true P.shot(game, "podium") end
  end
  local entry = P.talkAt(game, 14, 1, "the contest officer")
  L.say("the entry: %s", P.joined(entry):sub(1, 400))
  P.settle(game)
  L.check(game.world.map.id == "NATIONAL_PARK_BUG_CONTEST", "in the contest's park (%s)", game.world.map.id)
  L.check(#save.party == 1 and save.party[1] == lead, "the party is masked to the lead (%d)", #save.party)
  L.check(Engine.isActive(save), "the contest is on")
  L.check(Engine.ballsLeft(save) == 20, "twenty Park Balls (%d)", Engine.ballsLeft(save))
  local absent = 0
  for _, flag in ipairs(FLAGS) do if game.world.vm.events:get(flag) then absent = absent + 1 end end
  L.check(absent == 5, "five of the ten rivals sit this one out (%d flags set)", absent)
  P.shot(game, "in-park")

  -- 3. The grass.
  local map = game.world.map
  local px, py = game.world.player.cellX, game.world.player.cellY
  local best, bestD
  for y = 0, map.def.height * 2 - 1 do
    for x = 0, map.def.width * 2 - 1 do
      if map:isGrassCell(x, y) and map:isGrassCell(x + 1, y) then
        local d = math.abs(x - px) + math.abs(y - py)
        if (not bestD or d < bestD) and W.route(game.world, x, y) then best, bestD = { x, y }, d end
      end
    end
  end
  L.check(best ~= nil, "the park has reachable grass")
  -- The walk there would cross grass and fight what it meets, so the
  -- player is put on the cell (logged).
  L.say("stand-in: put on the park's grass at (%d,%d)", best[1], best[2])
  game.world:warpToMapId("NATIONAL_PARK_BUG_CONTEST", best[1], best[2], "right"); L.U.wait(20)
  local screen
  for i = 1, 400 do
    local top = game.stack:top()
    if top and top.battle then screen = top break end
    local dir = (i % 2 == 1) and "right" or "left"
    W.step(game, dir, true)
    L.U.wait(4)
  end
  L.check(screen ~= nil, "a wild battle in the park's grass")
  L.check(screen.contest, "it is a contest battle (the Park Ball menu)")
  local wild = screen.battle.enemy
  local inTable = false
  for _, r in ipairs(Engine.MONS) do
    if r.species == wild.species and wild.level >= r.min and wild.level <= r.max then inTable = true end
  end
  L.check(inTable, "a contest mon of Polished's table (%s L%d)", wild.species, wild.level)
  L.waitFor("the battle menu", function()
    if screen.phase == "menu" then return true end
    L.U.tap(game, "a")
    return false
  end, 2500)
  P.shot(game, "battle")
  L.say("stand-in: the wild mon's HP set to 1 before each throw")
  local caughtMon
  for throw = 1, 20 do
    if game.stack:top() ~= screen then break end
    screen.battle.enemy.hp = 1
    screen:throwParkBall()
    for _ = 1, 3000 do
      if game.stack:top() ~= screen or screen.phase == "menu" then break end
      L.U.tap(game, "a"); L.U.wait(2)
    end
    caughtMon = (Engine.state(save) or {}).caught
    if caughtMon then
      L.say("throw %d: caught", throw)
      break
    end
  end
  P.settle(game)
  L.check(caughtMon and caughtMon.species == wild.species, "the catch is held for the judge (%s)",
    tostring(caughtMon and caughtMon.species))
  L.check(#save.party == 1, "and not added to the masked party (%d)", #save.party)
  local score = Contest.score(caughtMon)
  L.say("Polished's ContestScore for the %s: %d (Crystal's would be %d)", caughtMon.species, score,
    (function()
      local s = 0
      local function low(v) return math.floor(v or 0) % 256 end
      local st = caughtMon.stats or {}
      s = low(caughtMon.maxHp) * 4 + low(st.attack) + low(st.defense) + low(st.speed) + low(st.specialAttack)
        + low(st.specialDefense) + math.floor(low(caughtMon.hp) / 8)
      return s
    end)())

  -- A Weedle does not beat the rivals, so the catch is made a winner (logged)
  -- for the podium's two-buffer text: "the No.1 finisher, wins <stone>".
  L.say("stand-in: the catch's stats raised to win the podium")
  caughtMon.maxHp, caughtMon.hp = 200, 200
  for _, k in ipairs({ "attack", "defense", "speed", "specialAttack", "specialDefense" }) do
    caughtMon.stats[k] = 200
  end
  score = Contest.score(caughtMon)
  L.say("the raised catch scores %d", score)

  -- 4. Time's up and the judging.
  local stamp = Engine.state(save).startTime
  L.say("stand-in: the contest clock's start moved back an hour")
  stamp.hour = (stamp.hour + 23) % 24
  local balls = Engine.ballsLeft(save)
  local results = P.through(game, "time's up and the judging")
  P.settle(game)
  local all = P.joined(results)
  L.say("the judging: %s", all:sub(1, 600))
  L.check(game.world.map.id == "ROUTE_36_NATIONAL_PARK_GATE", "judged at the north gate (%s)", game.world.map.id)
  local st = Engine.state(save)
  L.check(st.playerScore == score, "the judge used Polished's score (%s, want %d)", tostring(st.playerScore), score)
  local named = 0
  for slot, row in ipairs(Engine.CONTESTANTS) do
    if all:find(row.className .. " " .. row.name, 1, true) then named = named + 1 end
  end
  L.check(named >= 1, "the podium names Polished's rivals (%d named)", named)
  L.check(not Engine.isActive(save), "the contest is over")
  L.check(#save.party == 3, "the party is back, with the catch (%d)", #save.party)
  L.check(save.party[3] and save.party[3].species == caughtMon.species, "the catch joined (%s)",
    tostring(save.party[3] and save.party[3].species))
  L.say("placed %s with %d balls left; asked for a nickname: %s", tostring(st.place), balls, tostring(nicknamed))
  L.check(st.place == 1, "first place (%s)", tostring(st.place))
  L.check(st.cartPrize == "SUN_STONE", "at 10 (day) the first prize is a Sun Stone (%s)", tostring(st.cartPrize))
  L.check(all:find("No.1", 1, true) ~= nil and all:upper():find("SUN STONE", 1, true) ~= nil,
    "the podium reads both buffers: the place and the prize")
  L.check(not all:find("ITEM0", 1, true), "no raw buffer in the text")
  L.check((save.inventory.SUN_STONE or 0) > 0, "the Sun Stone is in the bag (%s)",
    tostring(save.inventory.SUN_STONE))
  P.shot(game, "judged")
  P.input = nil

  -- 5. Wednesday: the officer is away.
  world = game.world
  world.clockDay = Engine.WEDNESDAY
  world:warpToMapId("ROUTE_35_NATIONAL_PARK_GATE", 15, 6, "up"); P.settle(game)
  L.check(P.npcAt(game.world, 14, 1) == nil, "on a Wednesday the contest officer is away")
  L.check(P.npcAt(game.world, 12, 3) ~= nil, "and the other officer stands in")
  P.shot(game, "wednesday")
  L.pass("Polished's Bug-Catching Contest: the entry, a catch, the judging and the day check")
end
