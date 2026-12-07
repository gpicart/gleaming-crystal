-- Playtest (2026-11-18): a picture of every building's front in 3D, for a
-- person to look at.  voxelaudit.lua counts tiles the mod draws as a plain
-- box; a building the cart pins or models on purpose counts as done there
-- however it looks (Goldenrod's gatehouse stood as a flat roof slab over a
-- flat front and the audit called it fine).  This driver stands in front of
-- each door of an outdoor map and takes one shot, so the fronts can be
-- reviewed side by side (tools/voxel_sheet.py --shots makes the sheet).
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelexteriors.lua
--   tools/voxel_mod.sh --remove
--
-- Environment:
--   VOXEL_EXTERIORS  "gates" (the default: doors into a route gate), "all"
--                    (every door of an outdoor map), or a list of map ids.
--   VOXEL_ZOOM       zoom steps out before each shot (default 1).
--   VOXEL_PART       "k/n": only the k-th of n slices of the doors.  The
--                    mod keeps every map's models it built, so one run over
--                    all 107 gate doors climbs past 13 GB: run it in parts.
--   VOXEL_SHOTS      "name MAP x y [facing [zoom]];..." instead: shots of
--                    those cells only (before/after pictures of a fix).
--
-- Each shot is exterior-<map>-<x>-<y>.png in SHOT_DIR; exteriors.tsv lists
-- them with the map the door leads to.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local function settle(game)
  for i = 1, 600 do
    local w = game.world
    local busy = w and (w.mapSetup or (w.vm and w.vm.running and w.vm:running()) or w.textbox or w.choicebox)
    if w and not busy then return end
    -- A choice some menus will not cancel (Dragon Shrine's) takes its first answer.
    if w and w.choicebox then L.U.tap(game, (i % 20 == 0) and "a" or "b")
    elseif w and w.textbox then L.U.tap(game, "b") end
    L.U.wait(2)
  end
end

-- A battle a map's script started (a coord event, the Battle Tower's
-- hallway walk) would hold every later shot: drop it and the script that
-- waits on it.
local function dropBattle(game, next)
  local top = game.stack:top()
  while top and top.battle do
    L.say("%s: dropped a battle the last map started", next)
    game.stack:pop()
    top = game.stack:top()
  end
  local vm = game.world and game.world.vm
  if vm and vm.busy then vm.busy = false end
end

-- A map is indoors when its tileset is one of the rooms (no sky, no
-- connections); outdoor maps have connections or a town/route name.
local function outdoor(def)
  if type(def) ~= "table" or not def.warps then return false end
  if def.connections and next(def.connections) then return true end
  local id = def.id or ""
  return id:find("ROUTE_") == 1 or id:find("_CITY$") or id:find("_TOWN$") or id:find("_ISLAND$") or false
end

local function isGate(id, maps)
  if id:find("_GATE") then return true end
  local d = maps[id]
  return d and d.tileset == "TILESET_GATE" or false
end

-- The doors to shoot: one per run of side-by-side warps into the same map.
local function doors(maps, which)
  local list, set = {}, nil
  if which ~= "gates" and which ~= "all" then
    set = {}
    for id in which:gmatch("%S+") do set[id] = true end
  end
  local ids = {}
  for id, def in pairs(maps) do
    if type(def) == "table" and (set and set[id] or (not set and outdoor(def))) then ids[#ids + 1] = id end
  end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local seen = {}
    for _, w in ipairs(maps[id].warps or {}) do
      local dest = w.destMap
      local key = tostring(dest) .. ":" .. w.y .. ":" .. math.floor(w.x / 4)
      if dest and dest ~= id and not seen[key] and (which ~= "gates" or isGate(dest, maps)) then
        seen[key] = true
        list[#list + 1] = { map = id, x = w.x, y = w.y, dest = dest }
      end
    end
  end
  return list
end

-- VOXEL_SHOTS' places.
local function shotList(shots)
  local list = {}
  for spec in shots:gmatch("[^;]+") do
    local name, map, x, y, facing, z = spec:match("^%s*(%S+)%s+(%S+)%s+(%d+)%s+(%d+)%s*(%a*)%s*(%-?%d*)")
    if name then
      list[#list + 1] = { name = name, map = map, x = tonumber(x), y = tonumber(y),
        facing = facing ~= "" and facing or "up", zoom = tonumber(z), dest = "-" }
    end
  end
  return list
end

-- VOXEL_PART's slice ("k/n") of `list`.
local function part(list, spec)
  local k, n = (spec or ""):match("^(%d+)/(%d+)$")
  if not k then return list end
  local out, size = {}, math.ceil(#list / tonumber(n))
  for i = (tonumber(k) - 1) * size + 1, math.min(#list, tonumber(k) * size) do out[#out + 1] = list[i] end
  return out
end

return function(game)
  L.open("voxelexteriors")
  L.game = game
  L.U.wait(30)
  local data, world = game.data, game.world
  L.check(world and world.map, "the world is up")
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then return L.pass("no voxel mod (%s): nothing to draw", tostring(Voxel.state.reason)) end
  local Pipelines = require("src.render.Pipelines")
  Pipelines.setLevel("voxel", 1)
  -- No trainer walks up to the camera: a battle would hold every later shot.
  world.checkTrainerBattle = function() return false end
  world.mapScenes.ELMS_LAB, world.mapScenes.PLAYERS_HOUSE_1F, world.mapScenes.NEW_BARK_TOWN = 6, 1, 1

  local which = os.getenv("VOXEL_EXTERIORS") or "gates"
  local zoom = tonumber(os.getenv("VOXEL_ZOOM") or "1") or 1
  local list = os.getenv("VOXEL_SHOTS") and shotList(os.getenv("VOXEL_SHOTS"))
    or part(doors(data.gen2Maps, which), os.getenv("VOXEL_PART"))
  L.say("%d doors (%s)", #list, which)
  local suffix = (os.getenv("VOXEL_PART") or ""):gsub("/", "of")
  local tsv = assert(io.open(L.out .. "/exteriors" .. suffix .. ".tsv", "w"))
  tsv:write("shot\tmap\tx\ty\tleads_to\n")
  for _, d in ipairs(list) do
    -- One cell in front of the door; a door on the map's bottom edge is
    -- shot from on it.
    local def = data.gen2Maps[d.map]
    local y = d.y + 1
    if d.name or y >= (def.height or 0) * 2 then y = d.y end
    local steps = d.zoom or zoom
    dropBattle(game, d.map)
    world:warpToMapId(d.map, d.x, y, d.facing or "up")
    settle(game)
    -- Playtest (2026-12-02): a dark cave's close-ups came out black and were
    -- passed; every shot is lit as after Flash (a map that is not dark
    -- ignores the flag).
    world.flashUsed = true
    if world:applyPalettes() then world:refreshMapImages() end
    L.U.wait(20)
    for _ = 1, steps do game:zoomStep(-1) end
    L.U.wait(steps > 0 and 120 or 10)
    local name = d.name and ("shot-" .. d.name .. ".png") or ("exterior-%s-%d-%d.png"):format(d.map:lower(), d.x, d.y)
    if world.map.id == d.map then
      L.U.shot(game, L.out .. "/" .. name)
      tsv:write(("%s\t%s\t%d\t%d\t%s\n"):format(name, d.map, d.x, d.y, tostring(d.dest)))
    else
      L.say("%s %d,%d: ended up in %s", d.map, d.x, d.y, tostring(world.map.id))
    end
    for _ = 1, steps do game:zoomStep(1) end
  end
  tsv:close()
  Pipelines.setLevel("voxel", 0)
  L.pass("%d building fronts drawn in 3D for review", #list)
end
