-- Phase 8, PR 4: Routes 40 and 41, Cianwood, Routes 47 and 48 and the
-- Yellow Forest (docs/dev/phase8-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/cianwood.lua
--
-- 1. Route 40's beach, Surf by the HM in the bag, the sea of Routes 40 and
--    41 to Cianwood; its swimmers on the way.
-- 2. Cianwood: the Pharmacy's Secret Potion (after Jasmine's ask), the
--    Photo Studio (Special_CianwoodPhotograph: happiness, `pokepic 0`),
--    Kirk's Shuckie (givepoke with Kirk's OT and ID), HM Strength from the
--    Pokemon Center's gym guy, Chuck and the Storm Badge.
-- 3. The Cliff Edge Gate, Route 47 with its bridges, the Cliff Cave and
--    Route 48 with Polished's Team Rocket, to the Yellow Forest: its bridge
--    (overhead and underfoot), Yellow at the foot of Walker's stairs (the
--    cart's YellowSpot.lua): she shuts the way to him until beaten, then
--    steps aside; Walker's battle and HM Fly.
--
-- Stand-ins, all logged: the party, the first four badges, HM Surf, the
-- warp to Route 40, Jasmine's ask (EVENT_JASMINE_EXPLAINED_AMPHYS_SICKNESS),
-- TM Rock Smash, a repel in the Cliff Cave.  CIANWOOD_FROM=city, =gate or
-- =route47 or =forest resumes from the checkpoint on arriving in Cianwood,
-- after Chuck, out of the Cliff Cave, or in the Yellow Forest.
--
-- Chain mode (phase 31, tools/longrun.sh): from olivine.lua's save on the
-- Lighthouse, walked to Route 40's beach.  HM Surf stays a stand-in (the
-- story's is the Dance Theater's, which no driver plays yet), with a
-- Lapras that knows Surf as an assist (the story party has no Surf user);
-- Kirk's Shuckie goes to the box instead of away.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "cianwood")
local Mon = require("src.battle.gen2.Mon")
local PartyMenu = require("src.ui.gen2.PartyMenu")

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  JASMINE_EXPLAINED = 62, GOT_SECRETPOTION = 41, GOT_SHUCKIE = 74, GOT_STRENGTH = 19,
  BEAT_CHUCK = 745, GOT_DYNAMICPUNCH = 12, CLEARED_YELLOW_FOREST = 2193,
  BEAT_WALKER = 1489, GOT_FLY = 17, BEAT_YELLOW = 1488, ROUTE_48_JESSIE = 1867,
  YELLOW_FOREST_ROCKET_TAKEOVER = 2192,
}

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

local function objectAt(game, pred)
  for _, obj in ipairs(game.world.map.def.objects or {}) do
    if pred(obj) then return obj end
  end
end

local function heal(game)
  for _, mon in ipairs(game.save.party or {}) do
    mon.hp = mon.maxHp or (mon.stats and mon.stats.hp) or mon.hp
    mon.status = nil
    for _, m in ipairs(mon.moves or {}) do m.pp = m.maxPp or m.pp end
  end
end

local function event(game, id) return game.world.events:get(id) end

-- The sea: a route over water and land cells (the player surfs from one to
-- the other), with no warp under it but the goal.
local function seaRoute(world, x, y)
  local map = world.map
  local w, h = map.def.width * 2, map.def.height * 2
  local avoid = P.warpCells(world, x, y)
  local p = world.player
  local start, goal = p.cellY * w + p.cellX, y * w + x
  local from, queue, head = { [start] = false }, { start }, 1
  local dirs = { { 0, 1, "down" }, { 0, -1, "up" }, { 1, 0, "right" }, { -1, 0, "left" } }
  while queue[head] do
    local cur = queue[head]; head = head + 1
    if cur == goal then break end
    local cx, cy = cur % w, math.floor(cur / w)
    for _, d in ipairs(dirs) do
      local nx, ny = cx + d[1], cy + d[2]
      local key = ny * w + nx
      if nx >= 0 and ny >= 0 and nx < w and ny < h and from[key] == nil and not avoid[nx .. "," .. ny]
          and (map:isWaterCell(nx, ny) or map:isWalkableCell(nx, ny)) and not world:npcAt(nx, ny)
          and not (map.stepPermitted and not map:stepPermitted(cx, cy, d[3])) then
        from[key] = { cur, d[3] }
        queue[#queue + 1] = key
      end
    end
  end
  if from[goal] == nil then return nil end
  local path, cur = {}, goal
  while from[cur] do
    table.insert(path, 1, from[cur][2])
    cur = from[cur][1]
  end
  return path
end

local function swimTo(game, x, y)
  local map = game.world.map.id
  for _ = 1, 30 do
    local _, px, py = W.where(game.world)
    if game.world.map.id ~= map then return false end
    if px == x and py == y then return true end
    local path = seaRoute(game.world, x, y)
    if not path then L.fail("no way over the sea of %s from (%d,%d) to (%d,%d)", map, px, py, x, y) end
    for _, dir in ipairs(path) do
      local since = game.world.lastText or false
      W.step(game, dir, true)
      if P.busy(game.world) or P.inBattle(game) then P.through(game, "at sea on " .. map, since) heal(game) break end
      if game.world.map.id ~= map then return false end
    end
  end
  return true
end

-- Out of the map by the `dir` edge over the sea, to the connected map `to`.
local function swimOut(game, dir, to)
  local world = game.world
  local map = world.map
  local w, h = map.def.width * 2, map.def.height * 2
  local best
  for i = 0, (dir == "left" or dir == "right") and h - 1 or w - 1 do
    local x = dir == "left" and 0 or dir == "right" and w - 1 or i
    local y = dir == "up" and 0 or dir == "down" and h - 1 or i
    if map:isWaterCell(x, y) or map:isWalkableCell(x, y) then
      local route = seaRoute(world, x, y)
      if route and (not best or #route < best[3]) then best = { x, y, #route } end
    end
  end
  L.check(best ~= nil, "a way out of %s to the %s", world.map.id, dir)
  swimTo(game, best[1], best[2])
  if game.world.map.id == world.map.id then W.through(game, dir, 3) end
  P.settle(game)
  L.check(game.world.map.id == to, "over the sea to %s (%s)", to, game.world.map.id)
end

-- Surf from the shore, facing `dir`: A and yes to Polished's question.
local function surf(game, dir, where)
  local asked
  P.input = function()
    if game.world.choicebox then
      asked = asked or game.world.lastText
      return "a"
    end
  end
  local m, px, py = W.where(game.world)
  L.say("surfing from %s (%d,%d), facing %s", m, px, py, dir)
  game.world.player.facing = dir
  L.U.tap(game, "a"); L.U.wait(4)
  P.through(game, where)
  P.settle(game)
  P.input = nil
  L.check(game.world.playerState == "surf", "Surf from %s (%s; asked: %s)", where, tostring(game.world.playerState),
    tostring(asked and asked:gsub("\n", " ")))
end

-- A party pick: the first mon.
local function pickFirst(top)
  if top and getmetatable(top) == PartyMenu then return "a" end
end

return function(game)
  L.open("cianwood")
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  L.check(world and world.map, "the world is up")

  local function standIn()
    local lead = Mon.new(data, "TYPHLOSION", 60)
    lead.moves = { mv("FLAMETHROWER"), mv("CRUNCH"), mv("EARTHQUAKE", 10) }
    local second = Mon.new(data, "FERALIGATR", 60)
    second.moves = { mv("SURF"), mv("CRUNCH"), mv("ICE_PUNCH") }
    local third = Mon.new(data, "AMPHAROS", 58)
    third.moves = { mv("THUNDERBOLT"), mv("POWER_GEM") }
    save.party = { lead, second, third }
    save.player.badges = save.player.badges or {}
    for _, b in ipairs({ "ZEPHYR", "HIVE", "PLAIN", "FOG" }) do save.player.badges[b] = true end
    save.inventory = save.inventory or {}
    save.inventory.HM_SURF = 1
    game.world.events:set(EV.JASMINE_EXPLAINED, true)
    L.say("stand-in: Typhlosion L60, Feraligatr L60 (Surf), Ampharos L58; four badges; HM Surf; Jasmine's ask")
  end
  local chained = L.chain
  local function setUp()
    L.start(game, "cianwood", {
      badges = { "ZEPHYR", "HIVE", "PLAIN", "FOG" }, events = { EV.JASMINE_EXPLAINED }, party = 1,
      level = 45, partyLevel = 41, settle = W.settle,
      set = standIn,
      chain = function()
        game.save.repelSteps = 99999
        if not P.has(game, "HM_SURF") then
          game.save.inventory.HM_SURF = 1
          L.say("stand-in: HM Surf in the bag (the Dance Theater's)")
        end
        L.assistMon(game, "LAPRAS", 45, { "SURF", "ICE_BEAM" }, "Surf")
      end,
    })
    save = game.save
  end

  local function toCianwood()
    setUp()
    -- 1. Route 40's beach and the sea.
    P.reach(game, "ROUTE_40", 13, 13, "down", "Route 40's beach (13,13)")
    local _, px, py = W.where(game.world)
    L.say("on the beach at (%d,%d), facing the sea", px, py)
    surf(game, "down", "the beach")
    P.shot(game, "route40")
    swimOut(game, "down", "ROUTE_41")
    P.shot(game, "route41")
    swimOut(game, "left", "CIANWOOD_CITY")
    L.saveCheckpoint(game, "cianwood-city")
  end

  local function inCianwood()
    L.check(game.world.map.id == "CIANWOOD_CITY", "Cianwood (%s)", game.world.map.id)
    P.shot(game, "city")
    -- Ashore.
    local pc = P.warpsTo(game.world.map.def, "CIANWOOD_POKECENTER_1F")[1]
    swimTo(game, pc.x, pc.y + 1)
    game.world.playerState = game.world.playerState == "surf" and "normal" or game.world.playerState
    heal(game)

    -- The Pharmacy.
    P.goTo(game, "CIANWOOD_PHARMACY")
    -- Across the counter.
    P.walkTo(game, 4, 5)
    game.world.player.facing = "up"
    W.step(game, "up", true)
    local since = game.world.lastText or false
    L.U.tap(game, "a"); L.U.wait(10)
    local potion = P.through(game, "the pharmacist", since)
    L.say("the pharmacist: %s", P.joined(potion):sub(1, 300))
    L.check(event(game, EV.GOT_SECRETPOTION), "the Secret Potion")
    P.goTo(game, "CIANWOOD_CITY")

    -- The Photo Studio.
    P.goTo(game, "CIANWOOD_CITY_PHOTO_STUDIO")
    local lead = game.save.party[1]
    local before = lead.happiness or lead.friendship
    P.input = function(top)
      if game.world.choicebox then return "a" end
      return pickFirst(top)
    end
    local pic
    local m = P.mark()
    P.talkAt(game, 2, 3, "the photographer")
    P.input = nil
    local photo = P.joined(P.since(m))
    L.say("the photographer: %s", photo:sub(1, 300))
    L.check(photo:find("Presto", 1, true) or photo:find("All done", 1, true), "the photograph is taken")
    local after = lead.happiness or lead.friendship
    L.check(after and before and after > before, "and the lead is happier (%s -> %s)", tostring(before),
      tostring(after))
    P.goTo(game, "CIANWOOD_CITY")

    -- Kirk's Shuckie.
    P.goTo(game, "MANIAS_HOUSE")
    local n = #game.save.party
    P.input = function()
      local w = game.world
      if w.choicebox then
        if (w.lastText or ""):lower():find("nickname", 1, true) then return "b" end
        return "a"
      end
    end
    local kirk = objectAt(game, function(o) return o.sprite == "SPRITE_ROCKER" end)
    local ask = P.talkAt(game, kirk.x, kirk.y, "Kirk")
    P.input = nil
    L.say("Kirk: %s", P.joined(ask):sub(1, 300))
    local shuckie = game.save.party[#game.save.party]
    L.check(#game.save.party == n + 1 and shuckie.species == "SHUCKLE", "Kirk's Shuckie joins (%s)",
      tostring(shuckie and shuckie.species))
    L.check(shuckie.otId == 518 and (shuckie.ot == "Kirk" or shuckie.otName == "Kirk"),
      "with Kirk's OT and ID (%s, %s)", tostring(shuckie.ot or shuckie.otName), tostring(shuckie.otId))
    L.check(event(game, EV.GOT_SHUCKIE), "EVENT_GOT_SHUCKIE")
    L.putAway(game, #game.save.party, "Shuckie, so the party keeps its room")
    P.goTo(game, "CIANWOOD_CITY")

    -- HM Strength from the gym guy.
    P.goTo(game, "CIANWOOD_POKECENTER_1F")
    P.nurse(game)
    local guy = P.talkAt(game, 6, 3, "the gym guy")
    L.say("the gym guy: %s", P.joined(guy):sub(1, 300))
    L.check(P.has(game, "HM_STRENGTH"), "HM Strength from the Pokemon Center")
    P.goTo(game, "CIANWOOD_CITY")

    -- Chuck.
    heal(game)
    P.goTo(game, "CIANWOOD_GYM")
    P.shot(game, "gym")
    local chuck = objectAt(game, function(o) return o.sprite == "SPRITE_CHUCK" end)
    -- Chuck trains under the waterfall and does not notice the player until
    -- both boulders on row 4 stand on it, side by side at (12,4) and (13,4):
    -- three pushes right for the left one, three left for the other.
    P.input = function() if game.world.choicebox then return "a" end end
    local OFF = { up = { 0, 1 }, left = { 1, 0 }, right = { -1, 0 }, down = { 0, -1 } }
    local function push(bx, by, dir)
      local npc = P.npcAt(game.world, bx, by)
      L.check(npc ~= nil, "a boulder at (%d,%d)", bx, by)
      local o = OFF[dir]
      P.walkTo(game, bx + o[1], by + o[2])
      game.world.player.facing = dir
      L.U.tap(game, "a"); L.U.wait(10)
      local words = P.through(game, "the boulder")
      if #words > 0 then L.say("the boulder at (%d,%d): %s", bx, by, P.joined(words):sub(1, 160)) end
      W.step(game, dir, true); P.settle(game)
      L.check(npc.cellX ~= bx or npc.cellY ~= by, "Strength pushes the boulder at (%d,%d) %s, to (%d,%d)", bx, by, dir,
        npc.cellX, npc.cellY)
    end
    if P.npcAt(game.world, 9, 4) then
      for i = 0, 2 do push(9 + i, 4, "right") end
      for i = 0, 2 do push(16 - i, 4, "left") end
    end
    P.input = nil
    P.shot(game, "gym-pushed")
    local talk = P.talkAt(game, chuck.x, chuck.y, "Chuck")
    L.say("Chuck: %s", P.joined(talk):sub(1, 300))
    L.check(event(game, EV.BEAT_CHUCK), "Chuck is beaten")
    L.check(game.save.player.badges.STORM, "the Storm Badge")
    if not event(game, EV.GOT_DYNAMICPUNCH) then
      P.talkAt(game, chuck.x, chuck.y, "Chuck again")
    end
    L.check(P.has(game, "TM_DYNAMICPUNCH"), "TM Dynamic Punch")
    P.goTo(game, "CIANWOOD_CITY")
    L.saveCheckpoint(game, "cianwood-gate")
  end

  local function toForest()
    -- 3. The Cliff Edge Gate, Route 47, the Cliff Cave, Route 48.
    heal(game)
    -- The gate's door is behind Rock Smash rocks.
    if not P.has(game, "TM_ROCK_SMASH") then
      game.save.inventory.TM_ROCK_SMASH = 1
      L.say("stand-in: TM Rock Smash in the bag (Ecruteak's Rock Smash guy)")
    end
    for _ = 1, 6 do
      if W.route(game.world, 4, 26, P.warpCells(game.world, -1, -1)) then break end
      local smashed = false
      for _, o in ipairs(game.world.npcs or {}) do
        local obj = o.obj
        if not smashed and obj and obj.polishedMovement == "SPRITEMOVEDATA_SMASHABLE_ROCK" then
          for _, d in ipairs({ { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } }) do
            if not smashed and W.route(game.world, o.cellX + d[1], o.cellY + d[2], P.warpCells(game.world, -1, -1)) then
              local rx, ry = o.cellX, o.cellY
              local words = P.talkAt(game, rx, ry, "a rock")
              L.say("the rock at (%d,%d): %s", rx, ry, P.joined(words):sub(1, 120))
              smashed = P.npcAt(game.world, rx, ry) == nil
            end
          end
        end
      end
      if not smashed then break end
    end
    P.goTo(game, "CLIFF_EDGE_GATE")
    P.shot(game, "gate")
    P.goTo(game, "ROUTE_47")
    P.shot(game, "route47")
    heal(game)
    -- Route 47's northern part, past the cave, to Route 48: in by the
    -- middle mouth (53,21), out of the cave's north mouth (7,9) onto
    -- (52,17), whose side reaches the north edge.
    -- The run's own repel from the bag when it has one (phase 32), else
    -- the steps set by hand.
    local used
    if L.chain then
      for _, id in ipairs({ "MAX_REPEL", "SUPER_REPEL", "REPEL" }) do
        if not used and P.has(game, id) then
          used = game.world:useFieldItem(id) and id
          P.through(game, "the " .. id)
        end
      end
    end
    if used then L.say("a %s from the bag for the cave", used)
    else
      L.say("stand-in: a repel for the cave (the party is L60, its mons L19-22)")
      game.save.repelSteps = 99999
    end
    local function warpAt(x, y)
      for _, wp in ipairs(game.world.map.def.warps or {}) do
        if wp.x == x and wp.y == y then return wp end
      end
    end
    L.check(P.takeWarp(game, warpAt(53, 21), "CLIFF_CAVE"), "into the Cliff Cave")
    P.shot(game, "cliff-cave")
    -- The mouth's room has two ladders; the west one (3,17) climbs to the
    -- room of the north mouth.
    P.takeWarp(game, warpAt(3, 17), "CLIFF_CAVE")
    local _, lx, ly = W.where(game.world)
    L.check(lx == 3 and ly == 3, "up the west ladder to (3,3) (%d,%d)", lx, ly)
    L.check(P.takeWarp(game, warpAt(7, 9), "ROUTE_47"), "out of its north mouth")
    local _, ox, oy = W.where(game.world)
    L.check(ox == 52 and (oy == 17 or oy == 18), "onto Route 47's northern part (%d,%d)", ox, oy)
    L.saveCheckpoint(game, "cianwood-route47")
    game.save.repelSteps = 0
  end

  local function toRoute48()
    -- The cave's north mouth opens by Route 47's second bridge, over the
    -- falls: its east end (50,18) puts it underfoot (Bridges.lua).
    local map47 = game.world.map
    local before = map47:blockAt(23, 9)
    P.walkTo(game, 50, 18)
    P.settle(game)
    local after = game.world.map:blockAt(23, 9)
    L.check(after ~= before, "Route 47's bridge over the falls is underfoot ($%02x -> $%02x)", before or -1,
      after or -1)
    P.walkTo(game, 43, 18)
    local _, bx, by = W.where(game.world)
    L.check(bx == 43 and by == 18, "over the falls on the bridge (%d,%d)", bx, by)
    P.shot(game, "route47-bridge")
    P.walkTo(game, 42, 18)
    P.settle(game)
    L.check(game.world.map:blockAt(23, 9) == before, "and overhead again off its west end")
    -- West over the third bridge, north, and back east over the fourth to
    -- the path north (the couple's trainers on it).
    local function cross(ox, y, ux, fx, ex, what)
      P.walkTo(game, ox, y); P.settle(game)
      P.walkTo(game, ux, y); P.settle(game)
      P.walkTo(game, fx, y); P.settle(game)
      P.walkTo(game, ex, y); P.settle(game)
      local _, cx, cy = W.where(game.world)
      L.check(cx == ex and cy == y, "over %s to (%d,%d) (%d,%d)", what, ex, y, cx, cy)
    end
    cross(27, 24, 26, 19, 18, "the third bridge")
    cross(18, 16, 19, 26, 27, "the fourth bridge")
    heal(game)
    -- Route 48's south edge is water above x 21-23 and land above 25-27.
    P.walkTo(game, 26, 0)
    W.through(game, "up", 3)
    P.settle(game)
    L.check(game.world.map.id == "ROUTE_48", "Route 48 (%s)", game.world.map.id)
    P.shot(game, "route48")
    heal(game)
    -- Jessie and James by the sign (Route48JessieJamesScript1), then Archer
    -- in front of the gate; beating him clears the forest and the nurse
    -- heals the party.
    P.walkTo(game, 20, 12); P.settle(game)
    L.check(event(game, EV.ROUTE_48_JESSIE), "Jessie and James on Route 48")
    heal(game)
    local archer = P.npcAt(game.world, 11, 6)
    L.check(archer ~= nil, "Archer in front of the gate")
    local words = P.talkAt(game, 11, 6, "Archer")
    L.say("Archer: %s", P.joined(words):sub(1, 300))
    L.check(event(game, EV.CLEARED_YELLOW_FOREST), "Archer is beaten and the forest cleared")
    L.check(not event(game, EV.YELLOW_FOREST_ROCKET_TAKEOVER), "and the takeover is over")
    P.shot(game, "archer")
    P.goTo(game, "YELLOW_FOREST_GATE")
    P.goTo(game, "YELLOW_FOREST")
    L.check(game.world.map.id == "YELLOW_FOREST", "the Yellow Forest (%s)", game.world.map.id)
    P.shot(game, "forest")
    L.saveCheckpoint(game, "cianwood-forest")
  end

  local from = os.getenv("CIANWOOD_FROM")
  if from == "forest" and L.loadCheckpoint(game, "cianwood-forest", W.settle) then
    L.say("from the checkpoint in the Yellow Forest")
    save = game.save
  elseif from == "route47" and L.loadCheckpoint(game, "cianwood-route47", W.settle) then
    L.say("from the checkpoint on Route 47's northern part")
    save = game.save
  elseif from == "gate" and L.loadCheckpoint(game, "cianwood-gate", W.settle) then
    L.say("from the checkpoint after Chuck")
    save = game.save
  else
    if from == "city" and L.loadCheckpoint(game, "cianwood-city", W.settle) then
      L.say("from the checkpoint in Cianwood")
      save = game.save
    else
      toCianwood()
    end
    inCianwood()
  end
  if game.world.map.id ~= "YELLOW_FOREST" then
    if game.world.map.id ~= "ROUTE_47" then toForest() end
    toRoute48()
  end

  -- Yellow, at the foot of the stairs up to Walker (YellowSpot.lua): the
  -- one way to him goes through her cell until she is beaten.
  heal(game)
  local yellow = objectAt(game, function(o) return o.sprite == "SPRITE_YELLOW" end)
  L.check(yellow and yellow.x == 7 and yellow.y == 28, "Yellow stands at the stairs' foot (%s,%s)",
    tostring(yellow and yellow.x), tostring(yellow and yellow.y))
  L.check(P.npcAt(game.world, 7, 28) ~= nil, "and she is there")
  local function toWalker() return W.route(game.world, 7, 25) end
  if not event(game, EV.BEAT_YELLOW) then
    L.check(toWalker() == nil, "no way up to Walker past her")
  end
  for try = 1, 6 do
    if event(game, EV.BEAT_YELLOW) then break end
    local talk = P.talkAt(game, 7, 28, "Yellow")
    L.say("Yellow (try %d): %s", try, P.joined(talk):sub(1, 300))
    heal(game)
  end
  L.check(event(game, EV.BEAT_YELLOW), "Yellow is beaten")
  L.check(P.has(game, "LIGHT_BALL"), "the Light Ball from Yellow")
  P.settle(game)
  L.check(P.npcAt(game.world, 7, 28) == nil, "she steps off the stairs' foot")
  L.check(toWalker() ~= nil, "and the way up to Walker is open")
  P.shot(game, "yellow")
  -- A later load: beside the stairs, out of the way.
  L.say("stand-in: the forest loaded again at (9,31), below the stairs")
  game.world:warpToMapId("YELLOW_FOREST", 9, 31, "up"); P.settle(game)
  L.check(P.npcAt(game.world, 8, 28) ~= nil, "reloaded, she stands beside the stairs (8,28)")
  L.check(toWalker() ~= nil, "and the way up stays open")

  -- Walker and HM Fly.
  heal(game)
  local walker = objectAt(game, function(o) return o.sprite == "SPRITE_WALKER" end)
  L.check(walker ~= nil, "Walker is in the forest")
  local fly = P.talkAt(game, walker.x, walker.y, "Walker")
  L.say("Walker: %s", P.joined(fly):sub(1, 400))
  L.check(event(game, EV.BEAT_WALKER), "Walker is beaten")
  L.check(P.has(game, "HM_FLY"), "HM Fly from Walker")
  L.check(P.npcAt(game.world, walker.x, walker.y) == nil, "and Walker flies off")
  P.shot(game, "walker")


  -- The Yellow Forest's bridge: from the west end, (33,16) puts the bridge
  -- underfoot; then over the river to (38,16).
  local map = game.world.map
  local function blockAt(cx, cy) return map:blockAt(math.floor(cx / 2), math.floor(cy / 2)) end
  local overhead = blockAt(34, 16)
  L.say("the bridge's block at (34,16): $%02x (scene %s)", overhead or -1,
    tostring(game.world.vm and game.world.vm.getSceneFn and game.world.vm.getSceneFn()))
  P.walkTo(game, 32, 16)
  P.walkTo(game, 33, 16)
  P.settle(game)
  local underfoot = blockAt(34, 16)
  L.say("after (33,16): $%02x", underfoot or -1)
  L.check(underfoot ~= overhead, "the bridge's blocks change when the player steps on its end ($%02x -> $%02x)",
    overhead or -1, underfoot or -1)
  L.check(map:isWalkableCell(35, 16), "and the bridge is walkable")
  P.walkTo(game, 38, 16)
  local _, bx, by = W.where(game.world)
  L.check(bx == 38 and by == 16, "over the river on the bridge (%d,%d)", bx, by)
  P.shot(game, "bridge")
  P.walkTo(game, 39, 16)
  P.settle(game)
  L.check(blockAt(34, 16) == overhead, "and back overhead off its east end")

  L.pass("Routes 40 and 41, Cianwood, Routes 47 and 48 and the Yellow Forest: Surf, Chuck, the bridges, Walker's HM Fly")
end
