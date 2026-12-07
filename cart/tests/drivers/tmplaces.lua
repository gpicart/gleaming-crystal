-- The new TMs' places in the world (docs/dev/tutor-sprite-and-places-plan.md,
-- PR 2; cart/runtime/TmPlaces.lua).
--
-- 1. Every ball and giver is on its map; the 5F counter lists the fangs at
--    ¥10,000; the TM Radar's sources name a world place for all twelve.
-- 2. Each ball: the player stands beside it (2D and, with Gmarc's Voxel
--    Mod, 3D shots), presses A, and the TM is in the bag, the ball gone.
-- 3. Each giver: shots, a talk, the TM.  The Radio Tower's producer first
--    with Team Rocket still there (no TM), then after.
--
--   tools/drivers.sh tmplaces
--
-- Shots in SHOT_DIR: tmplaces-<tm>-<2d|3d>.png.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Map = require("src.world.gen2.Map")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

local function settle(game)
  for i = 1, 600 do
    local w = game.world
    local busy = w and (w.mapSetup or (w.vm and w.vm.running and w.vm:running()) or w.textbox or w.choicebox)
    if w and not busy then return end
    if w and w.choicebox then L.U.tap(game, (i % 20 == 0) and "a" or "b")
    elseif w and w.textbox then L.U.tap(game, "b") end
    L.U.wait(2)
  end
end

-- The side the player stands on: below (looking up) when it is floor,
-- else above, left, right.
local SIDES = { { 0, 1, "up" }, { 0, -1, "down" }, { -1, 0, "right" }, { 1, 0, "left" } }

return function(game)
  L.open("tmplaces")
  L.game = game
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  local function cartModule(name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end
  local P = cartModule("TmPlaces")
  local TmSources = cartModule("TmSources")
  L.check(P and TmSources, "the cart's TmPlaces and TmSources are loaded")
  world.checkTrainerBattle = function() return false end
  local maps = rawget(data, "gen2Maps") or data.maps
  local items = data.items
  save.inventory = save.inventory or {}

  -- 1. On the maps, in the shop, in the sources.
  local function objectOf(mapId, field, value)
    for _, o in ipairs(maps[mapId] and maps[mapId].objects or {}) do
      if o[field] == value then return o end
    end
  end
  for _, b in ipairs(P.BALLS) do
    local o = objectOf(b.map, "cartMachine", b.tm)
    L.check(o and o.itemball and o.itemball.item == items[b.tm].index,
      "%s: a ball on %s (%d,%d) with the TM's index", b.tm, b.map, b.x, b.y)
  end
  for _, g in ipairs(P.GIFTS) do
    L.check(objectOf(g.map, "cartTmGiver", g.who), "%s: the %s on %s (%d,%d)", g.tm, g.who, g.map, g.x, g.y)
  end
  local marts = data.gen2Marts
  local engineList = marts and marts.lists and marts.lists[P.SHOP.mart + 1]
  local onSale = {}
  for _, id in ipairs(engineList or {}) do onSale[id] = true end
  for _, r in ipairs(P.SHOP.rows) do
    L.check(onSale[r.tm], "%s on the 5F counter", r.tm)
    L.check(items[r.tm] and items[r.tm].price == r.price, "%s costs %d (%s)", r.tm, r.price,
      tostring(items[r.tm] and items[r.tm].price))
  end
  local sources = TmSources.fromGame(game)
  for _, r in ipairs(P.sources()) do
    local best = TmSources.best(sources, r.id)
    L.check(TmSources.covered(sources, r.id) and best and best.map == r.map, "%s: the radar names %s (%s)",
      r.id, r.map, best and TmSources.line(best) or "none")
  end

  local Pipelines = require("src.render.Pipelines")
  local Voxel = module("compat.Voxel", "state")
  local has3d = Voxel and Voxel.state and Voxel.state.api
  local lib = has3d and Voxel.state.exports and Voxel.state.exports.lib
  local Mesher = lib and lib.require("ChunkMesher")
  L.say("3D: %s", has3d and "yes" or ("no (" .. tostring(Voxel and Voxel.state and Voxel.state.reason) .. ")"))

  local function standBeside(mapId, x, y)
    local def = world.maps[mapId]
    local map = Map.new(def, world.tilesets[def.tileset])
    for _, s in ipairs(SIDES) do
      local sx, sy = x + s[1], y + s[2]
      if map:inBounds(sx, sy) and map:cellCollision(sx, sy) == 0 then return sx, sy, s[3] end
    end
  end
  local function visit(mapId, x, y, name)
    local sx, sy, face = standBeside(mapId, x, y)
    L.check(sx ~= nil, "%s: a floor cell beside (%d,%d)", name, x, y)
    for _, mode in ipairs(has3d and { "2d", "3d" } or { "2d" }) do
      Pipelines.setLevel("voxel", mode == "3d" and 1 or 0)
      world:warpToMapId(mapId, sx, sy, face)
      settle(game)
      L.U.wait(20)
      -- A dark cave (the Whirl Islands) as after Flash.
      if world.maps[mapId] and world.maps[mapId].inDarkness and not world.flashUsed then
        world.flashUsed = true
        if world:applyPalettes() then world:refreshMapImages() end
      end
      if mode == "3d" and Mesher then
        for _ = 1, 300 do
          if Mesher.pending() == 0 then break end
          L.U.wait(5)
        end
        L.U.wait(20)
      end
      L.U.shot(game, ("%s/tmplaces-%s-%s.png"):format(L.out, name, mode))
      collectgarbage("collect")
    end
    Pipelines.setLevel("voxel", 0)
    world:warpToMapId(mapId, sx, sy, face)
    settle(game)
    L.U.wait(10)
  end
  local function npcAt(x, y)
    for _, npc in ipairs(world.npcs or {}) do
      if npc.cellX == x and npc.cellY == y and not npc.hidden then return npc end
    end
  end
  local function press()
    L.U.tap(game, "a")
    L.U.wait(10)
    settle(game)
    L.U.wait(10)
  end

  -- 2. The balls.
  for i, b in ipairs(P.BALLS) do
    save.inventory[b.tm] = nil
    world.events:set(P.ballFlag(i), false)
    visit(b.map, b.x, b.y, b.tm:lower())
    L.check(npcAt(b.x, b.y), "%s: the ball shows at (%d,%d)", b.tm, b.x, b.y)
    press()
    L.check((save.inventory[b.tm] or 0) > 0, "%s: picked up", b.tm)
    L.check(world.events:get(P.ballFlag(i)), "%s: its flag set", b.tm)
    L.check(not npcAt(b.x, b.y), "%s: the ball is gone", b.tm)
  end

  -- 3. The givers.
  for i, g in ipairs(P.GIFTS) do
    save.inventory[g.tm] = nil
    world.events:set(P.giftFlag(i), false)
    if g.hiddenBy then world.events:set(g.hiddenBy, false) end
    if g.needs then
      world.events:set(g.needs, false)
      visit(g.map, g.x, g.y, g.tm:lower() .. "-before")
      L.check(npcAt(g.x, g.y), "%s: the %s stands at (%d,%d)", g.tm, g.who, g.x, g.y)
      press()
      L.check(not save.inventory[g.tm], "%s: not before event %d", g.tm, g.needs)
      world.events:set(g.needs, true)
    end
    visit(g.map, g.x, g.y, g.tm:lower())
    L.check(npcAt(g.x, g.y), "%s: the %s stands at (%d,%d)", g.tm, g.who, g.x, g.y)
    press()
    L.check((save.inventory[g.tm] or 0) > 0, "%s: given", g.tm)
    L.check(world.events:get(P.giftFlag(i)), "%s: its flag set", g.tm)
    save.inventory[g.tm] = nil
    press()
    L.check(not save.inventory[g.tm], "%s: given once", g.tm)
  end
  L.pass("%d balls picked up, %d gifts taken, %d shop rows", #P.BALLS, #P.GIFTS, #P.SHOP.rows)
end
