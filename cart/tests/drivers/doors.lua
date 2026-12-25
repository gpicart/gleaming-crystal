-- Every door of the game, taken once.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/doors.lua
--
--   DOORS_MAPS=ROUTE_29,...     just these maps
--
-- For each warp of each map: the player is put on its cell, the engine's own
-- rule (World:checkWarpOnArrive, with the d-pad held on a carpet) takes it,
-- and the player has to land on the warp it names, on that map, with no
-- error and no script command the engine does not know.  Each map's
-- connections have to name a map too.  doors.tsv has every outcome:
--
--   ok      landed where the warp says
--   way in  the cell is no warp tile (landed on, or opened by an event)
--   scene   a coord event on the cell speaks before the door
--   link    the engine's own link rooms, entered by its script
--   else    a failure
--
-- Then the player flies: every fly point's spawn has to exist, stand on a
-- floor cell and have the flag that lights it.
--
-- Stand-in: the player is put on every door, and a scene that starts on
-- arrival is cut short.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Permissions = require("src.world.gen2.Permissions")
local FieldMoves = require("src.world.gen2.FieldMoves")

local LIMIT = 240 -- frames one door may take
local LINK_ROOMS = { TRADE_CENTER = true, COLOSSEUM = true }
local FINE = { ok = true, ["way in"] = true, scene = true, link = true }

local function wantedMaps(maps)
  local only, list = os.getenv("DOORS_MAPS"), {}
  for id, def in pairs(maps) do
    if type(def) == "table" and def.blocks and (not only or ("," .. only .. ","):find("," .. id .. ",", 1, true)) then
      list[#list + 1] = id
    end
  end
  table.sort(list)
  return list
end

-- Ends whatever runs: the arrival's scene, its text, a battle it started.
local function cut(game)
  local world = game.world
  local vm = world.vm
  if vm then vm.busy, vm.co, vm.pending, vm.waitLeft = false, nil, nil, nil end
  world.textbox, world.choicebox, world.moveState, world.followState = nil, nil, nil, nil
  world.pendingTrainerBattle, world.warpCooldown = nil, nil
  if game.stack and game.stack.clear and game.stack:top() then game.stack:clear() end
end

local function unknownOps(world)
  local n = 0
  for _, c in pairs((world.vm and world.vm.unknownOps) or {}) do n = n + (tonumber(c) or 1) end
  return n
end

local function near(player, warp)
  return math.abs(player.cellX - warp.x) + math.abs(player.cellY - warp.y) <= 1
end

-- Puts the player on the door's cell and takes it; the outcome's word.
local function take(game, id, warp)
  local world = game.world
  cut(game)
  if not world:setMap(id, warp.x, warp.y, "down") then return "the map does not load" end
  cut(game)
  local coll = world.map:cellCollision(warp.x, warp.y)
  local destMap, destWarp = world:resolveWarp(warp)
  local dest = world.maps[destMap] and world.maps[destMap].warps[destWarp]
  if LINK_ROOMS[destMap] then return "link" end
  if not dest then return ("no warp %s of %s"):format(tostring(destWarp), tostring(destMap)) end
  if not Permissions.isWarpCollision(coll) then return "way in" end
  world.heldDir = Permissions.carpetDirection(coll)
  if not world:checkWarpOnArrive() then return "the engine does not take it" end
  if world.vm:running() and not world.mapSetup then return "scene" end
  -- A coord event with nothing to say: the d-pad is still held on the carpet.
  if world.map.id == id and not world.mapSetup then world:checkCarpetWhileStanding() end
  for _ = 1, LIMIT do
    if world.map.id == destMap and not world.mapSetup then break end
    L.U.wait(1)
  end
  if world.map.id ~= destMap then return ("landed on %s, not %s"):format(world.map.id, destMap) end
  if not near(world.player, dest) then
    return ("landed on %d,%d, not %d,%d"):format(world.player.cellX, world.player.cellY, dest.x, dest.y)
  end
  return "ok"
end

local function doors(game, tsv, failed)
  local world, counts, seen = game.world, {}, 0
  for _, id in ipairs(wantedMaps(world.maps)) do
    for i, warp in ipairs(world.maps[id].warps or {}) do
      local before = unknownOps(world)
      local ok, outcome = pcall(take, game, id, warp)
      if not ok then outcome = "error: " .. tostring(outcome) end
      if outcome == "ok" and unknownOps(world) > before then outcome = "an unknown script command" end
      tsv:write(("%s\t%d\t%d,%d\t%s\t%s\n"):format(id, i, warp.x, warp.y, tostring(warp.destMap), outcome))
      seen = seen + 1
      counts[outcome] = (counts[outcome] or 0) + 1
      if not FINE[outcome] then
        failed[#failed + 1] = ("%s warp %d (%d,%d): %s"):format(id, i, warp.x, warp.y, outcome)
      end
      if seen % 250 == 0 then L.say("%d doors", seen); tsv:flush() end
    end
  end
  L.say("%d doors: %d taken, %d only a way in, %d with a scene first, %d to a link room", seen, counts.ok or 0,
    counts["way in"] or 0, counts.scene or 0, counts.link or 0)
end

local function connections(world, failed)
  local n = 0
  for _, id in ipairs(wantedMaps(world.maps)) do
    for side, c in pairs(world.maps[id].connections or {}) do
      local to = type(c) == "table" and c.mapId
      n = n + 1
      if not world.maps[to] then failed[#failed + 1] = ("%s's %s side names %s"):format(id, side, tostring(to)) end
    end
  end
  L.say("%d connections", n)
end

local function flypoints(game, failed)
  local world, spawns = game.world, game.data.gen2Landmarks.spawns
  for _, row in ipairs(FieldMoves.FLYPOINTS) do
    local at = spawns[row.spawn]
    local what = not at and "no spawn" or not world.maps[at.map] and "no map" or not row.flag and "no flag"
    if not what then
      cut(game)
      world:setMap(at.map, at.x, at.y, "down")
      if not world.map:isWalkable(at.x, at.y) then what = "not on a floor cell" end
    end
    if what then failed[#failed + 1] = ("fly point %s: %s"):format(tostring(row.spawn), what) end
  end
  L.say("%d fly points", #FieldMoves.FLYPOINTS)
end

return function(game)
  L.open("doors")
  L.U.wait(30)
  L.start(game, "doors", { party = 1 })
  game.save.repelSteps = 99999
  local failed = {}
  local tsv = assert(io.open(L.out .. "/doors.tsv", "w"))
  doors(game, tsv, failed)
  tsv:close()
  connections(game.world, failed)
  if not os.getenv("DOORS_MAPS") then flypoints(game, failed) end
  for _, line in ipairs(failed) do L.say("FAIL %s", line) end
  L.check(#failed == 0, "every door leads where it says (%d wrong)", #failed)
  L.pass("every door and fly point")
end
