-- The 3D height audit (tests/drivers/heights_lib.lua; playtest 2026-11-27,
-- the Rugged Road's pits and sunk bridge, Snowtop's flat plateaus, trees
-- under the water): every outdoor and cave map's heights in 3D against what
-- its 2D drawing says.
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelheights.lua
--   HEIGHTS_SHOTS=1 HEIGHTS_FROM=1 HEIGHTS_COUNT=20 \
--     POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelheights.lua
--
-- Scan (the default): the mod's own scene builder (lib Structures.forMap, as
-- voxelaudit.lua runs it) once per map, without warping there, and the
-- mesher's ground height of each tile.  Writes voxel-heights.tsv (one row
-- per case) and voxel-heights-zones.tsv (one row per zone, worst first).
-- HEIGHTS_MAPS="ID ID": only those maps.  Nothing is drawn: a few minutes.
--
-- Shots (HEIGHTS_SHOTS=1): reads voxel-heights-zones.tsv (HEIGHTS_TSV) and
-- warps to a slice of the zones (HEIGHTS_FROM, 1-based, HEIGHTS_COUNT), the
-- player a few cells below the zone's first case, for a 2D and a 3D shot,
-- zone-<n>-2d.png and zone-<n>-3d.png.  A driver that warps through many
-- maps runs out of memory, so run one slice per process.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Heights = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/heights_lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local function keyOf(tx, ty) return (ty + 64) * 4096 + (tx + 64) end

-- Maps whose arrival opens a screen of their own (voxelsuspects.lua's list).
local SKIP = { BATTLE_TOWER_BATTLE_ROOM = true, HALL_OF_FAME = true, BATTLE_FACTORY_HALLWAY = true,
  SHAMOUTI_HOTEL_RESTAURANT = true, DRAGON_SHRINE = true }

local function settle(game)
  for _ = 1, 600 do
    local w = game.world
    local busy = w and (w.mapSetup or (w.vm and w.vm.running and w.vm:running()) or w.textbox or w.choicebox)
    if w and not busy then return end
    if w and (w.textbox or w.choicebox) then L.U.tap(game, "b") end
    L.U.wait(2)
  end
end

-- The mesher's ground height of a tile (lib ChunkMesher's heightAt).
local function heightFn(S, shapes, TileShape)
  local function waterGround(k)
    local g = S.ground[k]
    local shape = g and shapes and shapes[g]
    return shape and TileShape.baseClass(shape) == "water" and shape or nil
  end
  return function(tx, ty)
    local k = keyOf(tx, ty)
    if S.skip[k] then
      local water = waterGround(k)
      return water and water.h or 0
    end
    local run = S.runs[k]
    if run then return run.h end
    local s = S.shapeAt[k]
    return s and s.h or 0
  end
end

-- Footprint and base of the stamped models: { x0, z0, x1, z1, base, what }.
local function stampsOf(S)
  local out = {}
  local function add(st, what)
    local x0, x1, z0, z1, y0 = math.huge, -math.huge, math.huge, -math.huge, math.huge
    for _, q in ipairs(st.quads or {}) do
      for i = 1, 4 do
        x0, x1 = math.min(x0, q[i][1]), math.max(x1, q[i][1])
        z0, z1 = math.min(z0, q[i][3]), math.max(z1, q[i][3])
        y0 = math.min(y0, q[i][2])
      end
    end
    if x0 <= x1 then
      local mx, mz = st.mx or 0, st.mz or 0
      -- the instanced trees are drawn at height 0 whatever `my` says
      local base = y0 + (st.tree and 0 or (st.my or 0))
      out[#out + 1] = { x0 + mx, z0 + mz, x1 + mx, z1 + mz, base, what = what }
    end
  end
  for _, st in ipairs(S.assetStamps or {}) do add(st, st.tree and "tree" or "model") end
  for _, st in ipairs(S.roundStamps or {}) do add(st, "round") end
  return out
end

local function scan(game, world)
  local Voxel = cartModule(game, "compat.Voxel")
  local V = Voxel.state.exports and Voxel.state.exports.lib
  L.check(type(V) == "table" and type(V.require) == "function", "the mod's library is exported")
  local Structures = V.require("Structures")
  local TileShape = V.require("TileShape")
  local Map = require("src.world.Map")
  local Coll = require("src.core.CollPermissions")
  local levels = cartModule(game, "voxel.mountain_levels")
  local Levels = cartModule(game, "voxel.Levels")

  local only = os.getenv("HEIGHTS_MAPS")
  local ids = {}
  for id, def in pairs(world.maps) do
    if type(def) == "table" and def.tileset and world.tilesets[def.tileset]
        and def.environment ~= "INDOOR" and def.environment ~= "GATE"
        and (not only or (" " .. only .. " "):find(" " .. id .. " ", 1, true)) then
      ids[#ids + 1] = id
    end
  end
  table.sort(ids)
  L.say("%d maps to check", #ids)

  local cases, failed = {}, {}
  for n, id in ipairs(ids) do
    local def = world.maps[id]
    local record = world.tilesets[def.tileset]
    local ok, err = pcall(function()
      local map = Map.new(def, record)
      local S = Structures.forMap(map)
      local okShapes, shapes = pcall(TileShape.forMap, map)
      local base = record.base or def.tileset
      local lists = levels.tilesets[base]
      local found = Heights.forMap({
        id = id, tileset = base, W = def.width * 2, H = def.height * 2,
        coll = function(cx, cy) return map:cellCollision(cx, cy) end,
        walkable = function(cx, cy) return Coll.isWalkable(map:cellCollision(cx, cy)) end,
        tile = function(tx, ty)
          local t = map:tileAt(tx, ty)
          if t == nil then return nil end
          return record.sources and record.sources[t + 1] or t
        end,
        h = heightFn(S, okShapes and shapes or nil, TileShape),
        stamps = stampsOf(S),
        data = lists and Levels.tileData(lists) or nil,
      })
      for _, c in ipairs(found) do cases[#cases + 1] = c end
    end)
    if not ok then failed[#failed + 1] = id .. ": " .. tostring(err) end
    pcall(Structures.invalidate, id)
    if n % 50 == 0 then
      L.say("%d of %d maps", n, #ids)
      L.U.wait(1)
    end
  end

  local f = assert(io.open(L.out .. "/voxel-heights.tsv", "w"))
  f:write("map\tcheck\tcell\twant\tgot\tnote\n")
  for _, c in ipairs(cases) do
    f:write(("%s\t%s\t%d,%d\t%s\t%s\t%s\n"):format(c.map, c.check, c.cx, c.cy, tostring(c.want),
      tostring(c.got), c.note))
  end
  f:close()
  local zones = Heights.zones(cases)
  table.sort(zones, function(a, b)
    if a.cases ~= b.cases then return a.cases > b.cases end
    if a.map ~= b.map then return a.map < b.map end
    return a.cy * 4096 + a.cx < b.cy * 4096 + b.cx
  end)
  f = assert(io.open(L.out .. "/voxel-heights-zones.tsv", "w"))
  f:write("zone\tmap\tcell\tcases\tchecks\tbox\n")
  local perCheck, perMap = {}, {}
  for i, z in ipairs(zones) do
    f:write(("%d\t%s\t%d,%d\t%d\t%s\t%d,%d-%d,%d\n"):format(i, z.map, z.cx, z.cy, z.cases, Heights.checkList(z),
      z.x0, z.y0, z.x1, z.y1))
    perMap[z.map] = (perMap[z.map] or 0) + z.cases
  end
  f:close()
  for _, c in ipairs(cases) do perCheck[c.check] = (perCheck[c.check] or 0) + 1 end
  local parts = {}
  for _, k in ipairs(Heights.CHECKS) do parts[#parts + 1] = k .. "=" .. (perCheck[k] or 0) end
  local maps = 0
  for _ in pairs(perMap) do maps = maps + 1 end
  L.say("heights: %d cases in %d zones on %d maps (%s)", #cases, #zones, maps, table.concat(parts, " "))
  for _, msg in ipairs(failed) do L.say("failed: %s", msg) end
  return L.pass("voxel-heights.tsv, voxel-heights-zones.tsv")
end

local function readZones(path)
  local f = assert(io.open(path, "r"), "no zones tsv at " .. tostring(path))
  f:read("*l")
  local zones = {}
  for line in f:lines() do
    local zone, map, x, y, cases, checks = line:match("^(%d+)\t([^\t]+)\t(%d+),(%d+)\t(%d+)\t([^\t]*)")
    if zone then
      zones[#zones + 1] = { zone = zone, map = map, cx = tonumber(x), cy = tonumber(y), cases = cases, checks = checks }
    end
  end
  f:close()
  return zones
end

local function shots(game, world)
  local Pipelines = require("src.render.Pipelines")
  local zones = readZones(os.getenv("HEIGHTS_TSV") or (L.out .. "/voxel-heights-zones.tsv"))
  local from = tonumber(os.getenv("HEIGHTS_FROM") or "1")
  local count = tonumber(os.getenv("HEIGHTS_COUNT") or "20")
  L.say("%d zones; this slice %d..%d", #zones, from, math.min(#zones, from + count - 1))
  world.mapScenes = world.mapScenes or {}
  world.mapScenes.ELMS_LAB, world.mapScenes.PLAYERS_HOUSE_1F, world.mapScenes.NEW_BARK_TOWN = 6, 1, 1
  local home = game.stack:top()
  local index = io.open(L.out .. "/voxel-heights-shots.tsv", from == 1 and "w" or "a")
  local taken = 0
  for i = from, math.min(#zones, from + count - 1) do
    local z = zones[i]
    local def = world.maps[z.map]
    if SKIP[z.map] then
      L.say("zone %s: %s is skipped (its arrival opens a screen)", z.zone, z.map)
    elseif def then
      local W, H = def.width * 2, def.height * 2
      local cx = math.max(0, math.min(W - 1, z.cx))
      local cy = math.max(0, math.min(H - 1, z.cy + 3))
      world:warpToMapId(z.map, cx, cy, "up")
      settle(game)
      L.U.wait(10)
      if game.stack:top() ~= home then
        L.say("zone %s: %s opened a screen; the slice stops here (rerun from %d)", z.zone, z.map, i + 1)
        break
      elseif world.map and world.map.id == z.map then
        local base = ("%s/zone-%s"):format(L.out, z.zone)
        Pipelines.setLevel("voxel", 0); L.U.wait(10)
        L.U.shot(game, base .. "-2d.png")
        Pipelines.setLevel("voxel", 1); L.U.wait(60)
        L.U.shot(game, base .. "-3d.png")
        Pipelines.setLevel("voxel", 0)
        taken = taken + 1
        if index then
          index:write(("%s\t%s\t%d,%d\t%s\t%s\n"):format(z.zone, z.map, z.cx, z.cy, z.cases, z.checks))
        end
      else
        L.say("zone %s: the warp to %s ended in %s", z.zone, z.map, tostring(world.map and world.map.id))
      end
    end
  end
  if index then index:close() end
  return L.pass("%d zones pictured", taken)
end

return function(game)
  L.open("voxelheights")
  L.game = game
  L.U.wait(30)
  local world = game.world
  L.check(world and world.maps, "the world is up")
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then return L.pass("no voxel mod (%s): nothing to check", tostring(Voxel.state.reason)) end
  if os.getenv("HEIGHTS_SHOTS") == "1" then return shots(game, world) end
  return scan(game, world)
end
