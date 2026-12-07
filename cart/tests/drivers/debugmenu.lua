-- The debug menu, PR 1 (docs/dev/debug-menu-plan.md, cart/debug/), in the
-- running game.  The drivers' build is a dev build (tools/upstream.sh), so
-- the menu is there.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/debugmenu.lua
--
-- 1. Every map of the cache is in one row of the warp's pages, and each has
--    a landing on a walkable cell that is not a warp tile.
-- 2. DEBUG is the last row of START; A opens the menu (shot: debug-root).
-- 3. The warp's page (shot: debug-warp), a town's maps (shot:
--    debug-maps), and three warps through the menu: a town (Goldenrod
--    City), an inside map (Goldenrod Dept. Store 1F) and a cave (Union
--    Cave 1F): the player is on the map, on foot, on a walkable cell, the
--    menus closed.
-- 4. Heal: a hurt party is healed; the save is marked DEBUG and its slot
--    copied once (the copy is the file as it was).
-- 5. The switches: on, no wild encounter on 300 steps' worth of rolls in
--    tall grass; off again at the end.  Walk through walls: a current and
--    an ice cell push the player with it off and not with it on.
-- 6. The file card shows DEBUG on the save screen (shot: debug-filecard).
--
-- Stand-ins, all logged: the start on Route 29 with a hurt Totodile.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function debugModule(game, name)
  return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".debug." .. name)
end

local function top(game) return game.stack:top() end

local function isList(screen) return type(screen) == "table" and screen.screenId == "GleamingDebugList" end

-- Moves an open debug list's cursor to the row labelled `label` and
-- presses A.
local function pick(game, label)
  local list = top(game)
  if not isList(list) then return false end
  local at
  for i, row in ipairs(list.rows) do if row.label == label then at = i end end
  if not at then return false end
  for _ = 1, 400 do
    if list.index == at then break end
    L.U.tap(game, list.index < at and "down" or "up"); L.U.wait(2)
  end
  L.U.tap(game, "a"); L.U.wait(12)
  return true
end

local function settled(game)
  local world = game.world
  return L.waitFor("the warp", function()
    return not world.mapSetup and not world:busy() and not top(game)
  end, 600)
end

return function(game)
  L.open("debugmenu")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local Debug = debugModule(game, "Debug")
  local Warp = debugModule(game, "Warp")

  -- 1. Every map, one row, a landing.
  local groups = Warp.groups(world.maps, data.gen2Landmarks)
  local total, seen = 0, {}
  for _ in pairs(world.maps) do total = total + 1 end
  local twice = {}
  for _, region in ipairs(Warp.REGIONS) do
    for _, entry in ipairs(groups[region]) do
      for _, id in ipairs(entry.maps) do
        if seen[id] then twice[#twice + 1] = id end
        seen[id] = true
      end
    end
  end
  L.check(Warp.count(groups) == total and #twice == 0, "every map in one row: %d of %d%s", Warp.count(groups), total,
    #twice > 0 and (" (twice: " .. table.concat(twice, ", ") .. ")") or "")
  L.say("rows: %d Johto, %d Kanto, %d islands, %d other", #groups.johto, #groups.kanto, #groups.islands,
    #groups.other)
  local bad, hows = {}, {}
  local ids = {}
  for id in pairs(world.maps) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local map = Warp.mapFor(world, id)
    local x, y, how = Warp.landingFor(game, id)
    if not (map and x and map:isWalkableCell(x, y) and (how == "spawn" or not map:isWarpTileCell(x, y))) then
      bad[#bad + 1] = id
    else
      hows[how] = (hows[how] or 0) + 1
    end
  end
  L.check(#bad == 0, "every map has a walkable landing (%d spawn, %d by a warp, %d middle)%s",
    hows.spawn or 0, hows.warp or 0, hows.middle or 0,
    #bad > 0 and (": no landing on " .. table.concat(bad, ", ")) or "")

  -- The stand-in: Route 29, a hurt Totodile.
  local mon = Mon.new(data, "TOTODILE", 12, {})
  mon.hp = 3
  save.party = { mon }
  save.gleamingDebug = nil
  world:warpToMapId("ROUTE_29", 50, 8, "down")
  L.U.wait(90)
  L.say("stand-in: Route 29, a Totodile at 3 HP")

  -- The slot's file before any debug action (the driver's own save).
  -- (What was there is put back at the end.)
  local path, fs = Debug.saveFile(save)
  local before = fs and path and fs.read(path) or nil
  if fs and path then
    fs.write(path, "-- the driver's save before the debug menu\n")
    fs.remove(path .. Debug.COPY_SUFFIX)
  end

  -- 2. START's last row.
  local menu = L.startMenu(game)
  L.check(menu, "START opens")
  local items = menu and menu.items or {}
  L.check(#items > 0 and items[#items].label == "Debug", "Debug is START's last row (%s)",
    tostring(items[#items] and items[#items].label))
  L.U.wait(10)
  L.U.shot(game, L.out .. "/debug-start")
  L.startPick(game, "Debug", 16)
  L.check(isList(top(game)), "A opens the debug menu")
  L.U.wait(10)
  L.U.shot(game, L.out .. "/debug-root")

  -- 3. The warp.
  local function warpTo(tab, landmark, mapLabel, mapId)
    if not isList(top(game)) then
      L.startPick(game, "Debug", 16)
    end
    L.check(pick(game, "Warp to map"), "the warp's page opens")
    local list = top(game)
    for _ = 1, 4 do
      if list.tab == tab then break end
      L.U.tap(game, "r"); L.U.wait(4)
    end
    L.check(list.tab == tab, "the region's tab (%d)", tab)
    local shotRow = landmark == "Goldenrod City" and mapLabel
    L.check(pick(game, landmark), "the landmark's row: %s", landmark)
    if mapLabel then
      L.check(isList(top(game)) and top(game) ~= list, "a landmark's maps: %s", landmark)
      if shotRow then L.U.wait(6) L.U.shot(game, L.out .. "/debug-maps") end
      L.check(pick(game, mapLabel), "the map's row: %s", mapLabel)
    end
    settled(game)
    local p = world.player
    L.check(world.map.id == mapId, "on %s (%s)", mapId, tostring(world.map.id))
    L.check(world.map:isWalkableCell(p.cellX, p.cellY), "on a walkable cell (%d,%d)", p.cellX, p.cellY)
    L.check(top(game) == nil, "the menus are closed")
    L.check(world.playerState == nil or world.playerState == 0 or world.playerState == "normal"
      or world.playerState == require("src.world.gen2.FieldMoves").PLAYER_NORMAL, "on foot")
    L.U.wait(20)
  end
  -- The warp's page shot, on Johto.
  if isList(top(game)) and pick(game, "Warp to map") then
    L.U.wait(6)
    for _ = 1, 22 do L.U.tap(game, "down"); L.U.wait(2) end
    L.U.wait(6)
    L.U.shot(game, L.out .. "/debug-warp")
    L.U.tap(game, "b"); L.U.wait(8)
  end
  warpTo(1, "Goldenrod City", "Goldenrod City", "GOLDENROD_CITY")
  L.U.shot(game, L.out .. "/debug-goldenrod")
  warpTo(1, "Goldenrod City", "Goldenrod Dept Store 1F", "GOLDENROD_DEPT_STORE_1F")
  L.U.shot(game, L.out .. "/debug-deptstore")
  warpTo(1, "Union Cave", "Union Cave 1F", "UNION_CAVE_1F")
  L.U.shot(game, L.out .. "/debug-unioncave")

  -- 4. Heal, the mark and the copy.
  L.check(save.gleamingDebug == true, "the warp marked the save DEBUG")
  if fs and path then
    L.check(fs.read(path .. Debug.COPY_SUFFIX) == "-- the driver's save before the debug menu\n",
      "the slot was copied once, as it was (%s)", path .. Debug.COPY_SUFFIX)
  end
  mon.hp = 3
  L.startPick(game, "Debug", 16)
  L.check(pick(game, "Heal party"), "Heal party")
  L.check(mon.hp == mon.maxHp, "the party is healed (%d/%d)", mon.hp, mon.maxHp)
  L.U.wait(4)
  L.U.shot(game, L.out .. "/debug-healed")

  -- 5. The switches.
  L.check(pick(game, "No wild encounters"), "No wild encounters")
  L.check(Debug.switches.noWild, "the switch is on")
  L.check(pick(game, "Walk through walls") and Debug.switches.walls, "walk through walls on")
  L.check(pick(game, "Trainers do not see you") and Debug.switches.blind, "trainers blind on")
  L.U.wait(4)
  L.U.shot(game, L.out .. "/debug-switches")
  local encounters = 0
  for _ = 1, 300 do
    if world:tryWildEncounter() then encounters = encounters + 1 end
  end
  L.check(encounters == 0, "no wild encounter with the switch on (%d)", encounters)
  L.check(world:checkTrainerBattle() == false, "no trainer sees the player")
  for _, key in ipairs({ "noWild", "walls", "blind" }) do Debug.switches[key] = false end
  L.U.tap(game, "b"); L.U.wait(10)
  for _ = 1, 4 do if top(game) then L.U.tap(game, "b"); L.U.wait(10) end end

  -- 5b. Walk through walls: nothing underfoot moves the player.  The first
  -- map (by id) with a current cell and the first with an ice cell: the
  -- player is put on the cell and left still.  Off, the tile pushes (the
  -- control); on, the player stays where they were put.
  local Permissions = require("src.world.gen2.Permissions")
  local function findCell(test)
    for _, id in ipairs(ids) do
      local map = Warp.mapFor(world, id)
      if map and map.cellCollision then
        for y = 0, map.heightCells - 1 do
          for x = 0, map.widthCells - 1 do
            if test(map:cellCollision(x, y)) then return id, x, y end
          end
        end
      end
    end
  end
  local function standStill(id, x, y, facing, latch)
    world:warpToMapId(id, x, y, facing or "down")
    L.waitFor("the warp", function() return not world.mapSetup and not world:busy() end, 600)
    world.turningDirection = latch
    local at = world.player.cellX == x and world.player.cellY == y
    L.U.wait(40)
    return at and world.map.id == id and world.player.cellX == x and world.player.cellY == y
  end
  local forced = {
    { "a current", function(c) return Permissions.currentDirection(c) ~= nil and not Permissions.isWaterfall(c) end },
    { "ice", function(c) return Permissions.isIce(c) end, "down" },
  }
  for _, f in ipairs(forced) do
    local id, x, y = findCell(f[2])
    L.check(id ~= nil, "a map with %s: %s (%s,%s)", f[1], tostring(id), tostring(x), tostring(y))
    if id then
      Debug.switches.walls = false
      local stayedOff = standStill(id, x, y, "down", f[3])
      Debug.switches.walls = true
      local stayedOn = standStill(id, x, y, "down", f[3])
      L.check(not stayedOff, "walls off: %s moves the player", f[1])
      L.check(stayedOn, "walls on: %s does not move the player (at %s,%s)", f[1],
        tostring(world.player.cellX), tostring(world.player.cellY))
      if f[1] == "a current" then L.U.shot(game, L.out .. "/debug-current-still") end
      Debug.switches.walls = false
    end
  end
  for _ = 1, 4 do if top(game) then L.U.tap(game, "b"); L.U.wait(10) end end

  -- 6. The file card.
  local okS = L.startPick(game, "save", 30)
  L.U.wait(30)
  L.U.shot(game, L.out .. "/debug-filecard")
  L.say("save screen open: %s", tostring(okS ~= nil))
  for _ = 1, 4 do if top(game) then L.U.tap(game, "b"); L.U.wait(10) end end
  if fs and path then
    if before then fs.write(path, before) else fs.remove(path) end
    fs.remove(path .. Debug.COPY_SUFFIX)
  end
  return L.pass("the debug menu: warp, heal, the switches, the mark")
end
