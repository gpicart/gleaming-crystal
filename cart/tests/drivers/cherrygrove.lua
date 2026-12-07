-- To Cherrygrove and Mr. Pokemon and back to the rival (docs/dev/
-- phase3-plan.md, PR 5): the milestone's route, on Polished's scripts.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/cherrygrove.lua
--
-- 1. starter.lua's run: a new game, the lab, Cyndaquil.
-- 2. West out of New Bark: Lyra's catching lesson on Route 29.
-- 3. Through Route 29 to Cherrygrove: the guide gent's tour.
-- 4. North on Route 30, its trainers, to Mr. Pokemon's house: the Mystery
--    Egg (a key item), Oak and the Pokedex, Elm's call.
-- 5. Back to Cherrygrove: the rival's battle (Polished's RIVAL1 class,
--    with the starter that beats Cyndaquil).
--
-- Every step is walked with the engine's input; every script that starts
-- on the way is read through with A.  Stand-ins: Cyndaquil is raised to
-- level 20 after the lab, so a lost battle does not end the run (the
-- check is that the battles are Polished's, not that a level 5 wins them).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local Mon = require("src.battle.gen2.Mon")
local Permissions = require("src.world.gen2.Permissions")

local log = {}

local function busy(world)
  return W.waiting(world) or (world.vm and world.vm:running()) or world:busy()
end

local function inBattle(game)
  local top = game.stack:top()
  return top and top.battle and top or nil
end

-- Fights a battle with FIGHT and the first move until it ends.
local function fight(game, label)
  local state = inBattle(game)
  local battle = state.battle
  local trainer = battle.trainer
  local enemy = battle.enemyParty or (battle.enemy and battle.enemy.party) or {}
  local names = {}
  for _, mon in ipairs(enemy) do names[#names + 1] = tostring(mon.species) .. " L" .. tostring(mon.level) end
  local entry = { label = label, trainer = trainer and (tostring(trainer.classId or trainer.class) .. " " .. tostring(trainer.name)),
    party = table.concat(names, ", ") }
  L.say("battle (%s): %s, %s", label, tostring(entry.trainer or "wild"), entry.party)
  if L.balance then L.balance.before(game, battle) end
  L.U.wait(30)
  L.U.shot(game, L.out .. "/cherrygrove-" .. label:gsub("%W", "") .. ".png")
  L.U.wait(150)
  L.U.shot(game, L.out .. "/cherrygrove-" .. label:gsub("%W", "") .. "-later.png")
  for _ = 1, 1500 do
    if battle.over then break end
    L.U.tap(game, "a")
    L.U.wait(state.phase == "menu" and 4 or 3)
  end
  entry.outcome = tostring(battle.outcome)
  for _ = 1, 900 do
    if not inBattle(game) then break end
    L.U.tap(game, "a")
    L.U.wait(3)
  end
  L.say("battle (%s) ends: %s", label, entry.outcome)
  log[#log + 1] = entry
  if L.balance then L.balance.after(game, battle, entry) end
  return entry
end

-- Reads through whatever the world is running: text and yes/no (A, so
-- YES), waits without a box (A every 90 frames), and battles.
local function through(game, label)
  local pages, last, idle, stuck = {}, game.world.lastText, 0, 0
  for _ = 1, 30000 do
    local world = game.world
    if world.lastText ~= last and world.lastText ~= nil then
      last = world.lastText
      pages[#pages + 1] = last
    end
    if inBattle(game) then
      fight(game, label)
      idle = 0
    elseif W.waiting(world) then
      idle = 0
      L.U.tap(game, "a")
      L.U.wait(6)
    elseif busy(world) or (world.player and world.player.moving) then
      idle, stuck = 0, stuck + 1
      if stuck % 90 == 0 then L.U.tap(game, "a") end
      L.U.wait(1)
    else
      idle = idle + 1
      if idle >= 40 then break end
      L.U.wait(1)
    end
  end
  for i, p in ipairs(pages) do L.say("%s page %d: %s", label, i, (p:gsub("\n", " / "))) end
  return pages
end

-- The map's door and stair cells, which a route must not cross: one seed
-- walked north out of Cherrygrove through the speech house's door (phase
-- 29's close).  As route.lua's.
local function warpCells(world)
  local avoid = {}
  for _, w in ipairs(world.map.def.warps or {}) do
    if Permissions.isWarpCollision(world.map:cellCollision(w.x, w.y)) then avoid[w.x .. "," .. w.y] = true end
  end
  return avoid
end

local STEP = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }

-- Walks to (x, y) on the current map, reading through any script that
-- starts on the way.  Returns false if the map changed.
local function walkTo(game, x, y)
  for _ = 1, 30 do
    local world = game.world
    local map, px, py = W.where(world)
    if px == x and py == y then return true end
    local path = W.route(world, x, y, warpCells(world))
    if not path then L.fail("no way on %s from (%d,%d) to (%d,%d)", map, px, py, x, y) end
    for _, dir in ipairs(path) do
      local _, bx, by = W.where(game.world)
      W.step(game, dir, true)
      if busy(game.world) or inBattle(game) then through(game, "on the way on " .. map) break end
      if game.world.map.id ~= map then return false end
      -- A step that did not land on the path's next cell (a walking NPC in
      -- the way): the rest of the path is off by one, and the next steps
      -- could take a door.  The route is asked again from where the player
      -- stands (phase 32's close: Cherrygrove left by the wrong door).
      local _, ax, ay = W.where(game.world)
      local v = STEP[dir]
      local n = math.abs(ax - bx) + math.abs(ay - by)
      if not ((n == 1 or n == 2) and ax - bx == v[1] * n and ay - by == v[2] * n) then break end
    end
  end
  local m, px, py = W.where(game.world)
  L.check(px == x and py == y, "reached (%d,%d) on %s (at %d,%d)", x, y, m, px, py)
  return true
end

-- Leaves the current map by its `dir` edge.
local function leave(game, dir, to)
  local world = game.world
  local map = world.map.id
  local w, h = world.map.def.width * 2, world.map.def.height * 2
  local best
  for i = 0, (dir == "left" or dir == "right") and h - 1 or w - 1 do
    local x = dir == "left" and 0 or dir == "right" and w - 1 or i
    local y = dir == "up" and 0 or dir == "down" and h - 1 or i
    if (dir == "left" or dir == "right") then y = i end
    if world.map:isWalkableCell(x, y) then
      local route = W.route(world, x, y, warpCells(world))
      if route and (not best or #route < best[3]) then best = { x, y, #route } end
    end
  end
  if not best then L.fail("no way out of %s to the %s", map, dir) end
  walkTo(game, best[1], best[2])
  if game.world.map.id == map then W.through(game, dir, 3) end
  L.U.wait(20)
  through(game, "entering " .. tostring(to))
  W.at(game.world, to, nil, nil, "out of " .. map .. " to the " .. dir)
end

local function warpCell(def, to)
  for _, w in ipairs(def.warps or {}) do
    if (w.map or w.destMap) == to then return w end
  end
end

return function(game)
  CART_DRIVER_CHAIN = true
  dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/starter.lua")(game)
  L.open("cherrygrove")
  local data = game.data

  -- The classes are Polished's.
  local classes = data.trainers.classes
  L.check(classes.YOUNGSTER and classes.YOUNGSTER.index == 32, "Polished's YOUNGSTER is class 32 (%s)",
    tostring(classes.YOUNGSTER and classes.YOUNGSTER.index))
  L.check(classes.LYRA1 ~= nil and classes.RIVAL1 ~= nil, "Lyra's and the rival's classes are there")

  -- The battle screen colours a class by its id in the palette table.
  local pals = data.gen2Palettes and data.gen2Palettes.trainers or {}
  L.check(pals.RIVAL0 ~= nil and pals.LYRA1 ~= nil, "Polished's classes have their palettes")

  -- A move's secondary effect chance reaches the battle as its byte.
  local ember = data.moves.EMBER or {}
  L.check(ember.effectChanceRaw == 25, "Ember's 10%% burn is byte 25 (%s)", tostring(ember.effectChanceRaw))

  -- The stand-in: Cyndaquil at 20.
  local starter = game.save.party[1]
  local strong = Mon.new(data, starter.species, L.levelLimit(game, 20))
  strong.item, strong.nickname = starter.item, starter.nickname
  -- FIGHT then A picks the first move: put the strongest one first.
  table.sort(strong.moves, function(a, b)
    local pa = (data.moves[a.id] or {}).power or 0
    local pb = (data.moves[b.id] or {}).power or 0
    return pa > pb
  end)
  game.save.party[1] = strong
  L.say("assist: the starter raised to L%d, its strongest move first", strong.level)
  -- Wild battles only slow the walk down: a long repel.
  game.save.repelSteps = 9999

  -- 2. West to Route 29 (Lyra's lesson).
  through(game, "after the lab")
  leave(game, "left", "ROUTE_29")
  -- 3. To Cherrygrove.
  leave(game, "left", "CHERRYGROVE_CITY")
  -- 4. North to Route 30 and Mr. Pokemon's.
  leave(game, "up", "ROUTE_30")
  -- A Route 30 youngster: walk up to him and talk (or be seen on the way).
  local youngster
  for _, npc in ipairs(game.world.npcs) do
    local t = npc.def and npc.def.trainer
    if t and t.class == 32 and t.member == 6 then youngster = npc end
  end
  L.check(youngster ~= nil, "Route 30 has a youngster (class 32, trainer 6)")
  local expected = classes.YOUNGSTER.trainers[6]
  local before = #log
  -- His corner of the route is fenced off from the south path (the way in
  -- is from the north, past the cut tree's side), and the cell in his sight
  -- is Joey's Pidgey's (Polished's pokemon_event, there until Elm's lab sets
  -- EVENT_ROUTE_30_BATTLE): the player is put beside him and talks to him.
  -- A stand-in for the walk.
  local _, backX, backY = W.where(game.world)
  local side
  for _, d in ipairs({ { -1, "right" }, { 1, "left" } }) do
    local x = youngster.cellX + d[1]
    if not side and game.world.map:isWalkableCell(x, youngster.cellY) and not game.world:npcAt(x, youngster.cellY) then
      side = { x, d[2] }
    end
  end
  L.check(side ~= nil, "a free cell beside the youngster")
  L.say("stand-in: put beside the Route 30 youngster, and back after")
  game.world:warpToMapId("ROUTE_30", side[1], youngster.cellY, side[2])
  L.U.wait(30)
  W.settle(game.world)
  game.world.player.facing = side[2]
  L.U.tap(game, "a")
  L.U.wait(10)
  through(game, "Route 30's youngster")
  local fought = log[before + 1]
  L.check(fought and fought.trainer and fought.trainer:find("^YOUNGSTER ") ~= nil,
    "the youngster battled as YOUNGSTER (%s)", tostring(fought and fought.trainer))
  local want = {}
  for _, mon in ipairs(expected.party) do want[#want + 1] = tostring(mon.species) .. " L" .. tostring(mon.level) end
  L.check(fought.party == table.concat(want, ", "), "with Polished's party (%s)", fought.party)
  L.check(fought.outcome == "win", "and the battle was won (%s)", fought.outcome)
  game.world:warpToMapId("ROUTE_30", backX, backY, "up")
  L.U.wait(30)
  W.settle(game.world)
  local door = warpCell(game.world.map.def, "MR_POKEMONS_HOUSE")
  L.check(door ~= nil, "Route 30 has Mr. Pokemon's door")
  walkTo(game, door.x, door.y + 1)
  W.through(game, "up", 2)
  L.U.wait(20)
  local pages = through(game, "Mr. Pokemon's house")
  W.at(game.world, "MR_POKEMONS_HOUSE", nil, nil, "in Mr. Pokemon's house")
  L.check((game.save.inventory or {}).MYSTERY_EGG, "the Mystery Egg is in the bag")
  L.check(game.save.pokedexReceived == true, "Oak gave the Pokedex")
  L.check(#pages > 5, "the scene ran (%d pages)", #pages)
  -- Out and back south.
  local exit = game.world.map.def.warps[1]
  walkTo(game, exit.x, exit.y - 1)
  W.through(game, "down", 3)
  L.U.wait(20)
  through(game, "leaving Mr. Pokemon's")
  W.at(game.world, "ROUTE_30", nil, nil, "back on Route 30")
  leave(game, "down", "CHERRYGROVE_CITY")
  -- 5. The rival, on the way east.
  local rival
  for _ = 1, 3 do
    for _, entry in ipairs(log) do
      if entry.trainer and entry.trainer:find("RIVAL") then rival = entry end
    end
    if rival then break end
    walkTo(game, 33, 7)
    through(game, "Cherrygrove's east side")
  end
  for _, entry in ipairs(log) do
    L.say("fought: %s: %s (%s) -> %s", entry.label, tostring(entry.trainer), entry.party, entry.outcome)
  end
  L.check(rival ~= nil, "the rival battled in Cherrygrove")
  if ANYSTARTER_RIVAL then
    -- Phase 22, PR 3: anystarter.lua's run; its save is not the chain's.
    L.check(rival.party:find(ANYSTARTER_RIVAL), "with %s (%s)", ANYSTARTER_RIVAL, rival.party)
    -- anystarter.lua stops here; the long run's profile (profile.lua) goes on.
    if not L.profile then return log end
  else
    L.check(rival.party:find("CHIKORITA") or rival.party:find("TOTODILE"),
      "with a starter that is not Cyndaquil (%s)", rival.party)
  end
  -- Phase 23, PR 4: voxelstory.lua's run in 3D; its save is not the chain's.
  if VOXEL_STORY then return log end
  L.saveCheckpoint(game, "violet-start")
  if VIOLET_CHAIN then
    L.say("OK from the lab to Mr. Pokemon and back to the rival")
    return
  end
  L.pass("from the lab to Mr. Pokemon and back to the rival")
end
