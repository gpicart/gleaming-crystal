-- Clouds in the 3D sky and water (compat/VoxelClouds.lua,
-- docs/dev/clouds-plan.md): shots of a pond and its sky per orbit rung,
-- with CLOUDS off (the mod's own water, streaks included) and on, then two
-- seconds later for the drift; then dusk and night, and a real rainy day
-- (the Lake of Rage on a Monday) at day, dusk and night; last, the first
-- person and over-the-shoulder cameras (CL_FREE_MAP, default the first map).
--
--   CL_MAPS   maps (default ROUTE_32,NEW_BARK_TOWN)
--   CL_RUNGS  orbit rungs (default 1,4,5)
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelclouds.lua
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local function settle(game)
  for _ = 1, 600 do
    local w = game.world
    local busy = w and (w.mapSetup or (w.vm and w.vm.running and w.vm:running()) or w.textbox or w.choicebox)
    if w and not busy then return end
    if w and (w.textbox or w.choicebox) then L.U.tap(game, "b") end
    L.U.wait(2)
  end
end

return function(game)
  L.open("voxelclouds")
  L.game = game
  L.U.wait(10)
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then return L.pass("no voxel mod") end
  local V = Voxel.state.exports.lib
  local Clouds = cartModule(game, "compat.VoxelClouds")
  local Options = cartModule(game, "Options")
  local Water = V.require("Water")
  local DayNight = V.require("DayNight")
  love.window.setMode(1280, 720, { resizable = true })
  if love.resize then love.resize(1280, 720) end
  L.U.wait(5)
  local Pipelines = require("src.render.Pipelines")
  Pipelines.setLevel("voxel", 1)
  local world = game.world
  world.mapScenes.ELMS_LAB, world.mapScenes.PLAYERS_HOUSE_1F, world.mapScenes.NEW_BARK_TOWN = 6, 1, 1
  local labels = {}
  for level = 0, Pipelines.maxLevel("voxel") do
    labels[#labels + 1] = level .. "=" .. tostring(Pipelines.levelLabel("voxel", level))
  end
  L.say("rungs: %s", table.concat(labels, " "))

  local Permissions = require("src.world.gen2.Permissions")
  local places = {}
  for m in (os.getenv("CL_MAPS") or "ROUTE_32,NEW_BARK_TOWN"):gmatch("[%w_]+") do places[#places + 1] = { m } end
  -- the cell with the most water around it (radius 4)
  local function pondCell()
    local map = world.map
    local W, H = map.widthCells, map.heightCells
    local wet = {}
    for y = 0, H - 1 do
      wet[y] = {}
      for x = 0, W - 1 do
        local ok, c = pcall(map.cellCollision, map, x, y)
        wet[y][x] = ok and c and Permissions.isWater(c) and 1 or 0
      end
    end
    local best, bx, by = -1, 0, 0
    for y = 0, H - 1 do for x = 0, W - 1 do
      if wet[y][x] == 0 then
        local n = 0
        for dy = -4, 4 do for dx = -4, 4 do
          local row = wet[y + dy]
          n = n + (row and row[x + dx] or 0)
        end end
        if n > best then best, bx, by = n, x, y end
      end
    end end
    return bx, by, best
  end
  local rungs = {}
  for r in (os.getenv("CL_RUNGS") or "1,4,5"):gmatch("%d+") do rungs[#rungs + 1] = tonumber(r) end
  local function shot(name)
    L.U.wait(20)
    L.U.shot(game, ("%s/clouds-%s.png"):format(L.out, name))
  end
  for _, p in ipairs(places) do
    world:warpToMapId(p[1], 4, 4, "down")
    settle(game)
    local x, y, n = pondCell()
    L.say("%s: pond next to %d,%d (%d water cells)", p[1], x, y, n)
    world:warpToMapId(p[1], x, y, "down")
    settle(game)
    DayNight.setting:setValue("day", game)
    for _, r in ipairs(rungs) do
      Pipelines.setLevel("voxel", r)
      L.U.wait(10)
      Options.set(game.save, "clouds", false)
      L.check(not Clouds.enabled(), "CLOUDS off")
      shot(("%s-r%d-before"):format(p[1]:lower(), r))
      L.check(Water.WAVE_SLOPE == Clouds.slope, "off: the mod's own wave slope")
      Options.set(game.save, "clouds", true)
      L.check(Clouds.enabled(), "CLOUDS on")
      shot(("%s-r%d-day"):format(p[1]:lower(), r))
      L.check(Water.WAVE_SLOPE == 0, "on: no wave slope")
      L.U.wait(120)
      shot(("%s-r%d-day-later"):format(p[1]:lower(), r))
    end
    for _, r in ipairs({ rungs[1], rungs[#rungs] }) do
      Pipelines.setLevel("voxel", r)
      DayNight.setting:setValue("dusk", game)
      shot(("%s-r%d-dusk"):format(p[1]:lower(), r))
      DayNight.setting:setValue("night", game)
      shot(("%s-r%d-night"):format(p[1]:lower(), r))
    end
    DayNight.setting:setValue("day", game)
  end
  -- A rainy day from Polished's overcast table, not a forced flag: the
  -- Lake of Rage rains on a Monday.
  local rainMap = os.getenv("CL_RAIN_MAP") or "LAKE_OF_RAGE"
  world.clockDay = 1 -- Monday
  world:warpToMapId(rainMap, 4, 4, "down")
  settle(game)
  local x, y = pondCell()
  world:warpToMapId(rainMap, x, y, "down")
  settle(game)
  L.U.wait(60)
  local sim = require("src.world.gen2.World").cartWeatherState
  L.say("%s: weather %s", rainMap, tostring(sim and sim.weather))
  L.check(Clouds.raining(), "%s: it rains on the map (Weather)", rainMap)
  for _, r in ipairs({ rungs[1], rungs[#rungs] }) do
    Pipelines.setLevel("voxel", r)
    DayNight.setting:setValue("day", game)
    shot(("%s-r%d-rain"):format(rainMap:lower(), r))
    DayNight.setting:setValue("dusk", game)
    shot(("%s-r%d-rain-dusk"):format(rainMap:lower(), r))
    DayNight.setting:setValue("night", game)
    shot(("%s-r%d-rain-night"):format(rainMap:lower(), r))
  end
  -- The free cameras (PR 3): first person and over the shoulder, at a
  -- pond in daylight, off and on, then a turn of the head.
  local free = os.getenv("CL_FREE_MAP") or places[1][1]
  world:warpToMapId(free, 4, 4, "down")
  settle(game)
  local fx, fy = pondCell()
  world:warpToMapId(free, fx, fy, "down")
  settle(game)
  DayNight.setting:setValue("day", game)
  for _, label in ipairs({ "1ST", "3RD" }) do
    local rung
    for level = 0, Pipelines.maxLevel("voxel") do
      if tostring(Pipelines.levelLabel("voxel", level)) == label then rung = level end
    end
    if rung then
      Pipelines.setLevel("voxel", rung)
      L.U.wait(20)
      Options.set(game.save, "clouds", false)
      shot(("%s-%s-before"):format(free:lower(), label:lower()))
      Options.set(game.save, "clouds", true)
      shot(("%s-%s-day"):format(free:lower(), label:lower()))
      L.U.tap(game, "left")
      shot(("%s-%s-turned"):format(free:lower(), label:lower()))
      DayNight.setting:setValue("dusk", game)
      shot(("%s-%s-dusk"):format(free:lower(), label:lower()))
      DayNight.setting:setValue("day", game)
    else
      L.say("no %s rung", label)
    end
  end
  Clouds.force.rain = nil
  DayNight.setting:setValue("day", game)
  Pipelines.setLevel("voxel", 0)
  return L.pass("shots taken")
end
