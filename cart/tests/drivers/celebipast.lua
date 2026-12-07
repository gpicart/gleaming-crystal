-- Playtest (2026-12-07): Celebi's trip to the past.
--
--   POLISHED_ROM=<rom> CRYSTAL_ROM=<rom> tools/cart_run.sh cart/tests/drivers/celebipast.lua
--
--   1. With Gmarc's mod: Giovanni's cave radio and the Cinnabar Lab's doors
--      in 3D (cart/runtime/voxel/props.lua: cave_radio, lab_door,
--      lab_door_b), and in 2D for comparison.  Shots past-*.png.
--   2. Route22Past's scene (Polished's maps/Route22Past.asm), from the
--      shrine's warp to the warp into Giovanni's cave: Giovanni and Silver
--      are seen at the start, and once each walks out he is gone
--      (Celebi.installPast) before the scene ends.  Shots of the moment
--      Lyra says "a child three years ago".
--
-- Stand-ins, all logged: the warps.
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

local function npcBySprite(world, sprite)
  for _, npc in ipairs(world.npcs or {}) do
    if npc.def and npc.def.sprite == sprite then return npc end
  end
end

local function seen(world, sprite)
  local npc = npcBySprite(world, sprite)
  return npc ~= nil and not npc.hidden
end

local function textOf(world)
  return type(world and world.lastText) == "string" and world.lastText or ""
end

return function(game)
  L.open("celebipast")
  L.game = game
  L.U.wait(30)
  local Voxel = cartModule(game, "compat.Voxel")
  local has3d = Voxel.state.api ~= nil
  local Pipelines = require("src.render.Pipelines")
  local function view(level)
    if has3d then Pipelines.setLevel("voxel", level) end
    L.U.wait(60)
  end

  -- ------------------------------------------------ 1: the 3D props
  for _, case in ipairs({
    { "cave-radio", "GIOVANNIS_CAVE", 15, 5, "up" },
    { "lab-room-door", "CINNABAR_LAB", 2, 8, "up" },
    { "lab-corridor-doors", "CINNABAR_LAB", 17, 16, "up" },
  }) do
    game.world:warpToMapId(case[2], case[3], case[4], case[5])
    settle(game)
    L.say("stand-in: warped to %s (%d,%d)", case[2], case[3], case[4])
    view(0)
    L.U.shot(game, ("%s/past-%s-2d.png"):format(L.out, case[1]))
    if has3d then
      view(1)
      L.U.shot(game, ("%s/past-%s-3d.png"):format(L.out, case[1]))
      view(0)
    end
  end
  if not has3d then L.say("no voxel mod (%s): 2D shots only", tostring(Voxel.state.reason)) end

  -- ------------------------------------------------ 2: the past
  -- What the cart put in the scene, and every `disappear` that reaches the
  -- world (the log says why if they stay).
  local scripts = game.data.gen2Scripts or {}
  local def = game.data.gen2Maps and game.data.gen2Maps.ROUTE_22_PAST
  for _, scene in pairs(def and def.sceneScripts or {}) do
    local defer = scripts[scene.scriptKey]
    local key = defer and defer[1] and defer[1].script
    for i, row in ipairs(key and scripts[key] or {}) do
      if row.op == "disappear" or (row.op == "applymovement" and (row.object == 3 or row.object == 4)) then
        L.say("scene row %d: %s object %s movement %s%s", i, row.op, tostring(row.object), tostring(row.movement),
          row.cartCelebiPast and " (the cart's)" or "")
      end
    end
  end
  local World = require("src.world.gen2.World")
  local disappear = World.disappearObject
  World.disappearObject = function(self, id, ...)
    local o = self.map and self.map.def and self.map.def.objects and self.map.def.objects[(id or 0) - 1]
    L.say("disappear %s on %s: %s", tostring(id), tostring(self.map and self.map.id), tostring(o and o.sprite))
    return disappear(self, id, ...)
  end
  game.world:warpToMapId("ROUTE_22_PAST", 6, 7, "up")
  L.say("stand-in: the shrine's warp to ROUTE_22_PAST (6,7)")
  L.U.wait(20)
  if has3d then Pipelines.setLevel("voxel", 1) end
  local world = game.world
  local atStart = { giovanni = false, rival = false }
  local last = { giovanni = true, rival = true }
  local shotTaken, frames = false, 0
  local vm = world.vm
  if vm and vm.disappearFn then
    local fn = vm.disappearFn
    vm.disappearFn = function(id, ...)
      L.say("vm disappear %s", tostring(id))
      return fn(id, ...)
    end
  else
    L.say("no vm.disappearFn to watch (%s)", tostring(vm))
  end
  local function report(tag)
    local w = game.world
    for _, sprite in ipairs({ "SPRITE_GIOVANNI", "SPRITE_RIVAL" }) do
      local npc = npcBySprite(w, sprite)
      local key = npc and npc.def and w.objectMaskKey and w:objectMaskKey(npc.def)
      L.say("%s: %s npc %s at (%s,%s) hidden %s mapId %s fromMap %s mask %s", tag, sprite, tostring(npc ~= nil),
        tostring(npc and npc.cellX), tostring(npc and npc.cellY), tostring(npc and npc.hidden),
        tostring(npc and npc.mapId), tostring(npc and w.peopleFromMap and w.peopleFromMap[npc]),
        tostring(key and w.objectMasks and w.objectMasks[key]))
    end
  end
  while frames < 20000 do
    world = game.world
    local id = world.map and world.map.id
    if id ~= "ROUTE_22_PAST" then break end
    local g, r = seen(world, "SPRITE_GIOVANNI"), seen(world, "SPRITE_RIVAL")
    if g ~= last.giovanni or r ~= last.rival then
      L.say("frame %d: Giovanni %s, Silver %s", frames, g and "seen" or "gone", r and "seen" or "gone")
    end
    atStart.giovanni = atStart.giovanni or g
    atStart.rival = atStart.rival or r
    last.giovanni, last.rival = g, r
    if world.textbox then
      local text = textOf(world)
      if not shotTaken and text:find("removed", 1, true) then
        shotTaken = true
        L.say("Lyra's line on screen: Giovanni %s, Silver %s", g and "seen" or "gone", r and "seen" or "gone")
        report("at Lyra's line")
        L.check(not g and not r, "at Lyra's \"three years ago\" both are gone")
        L.U.shot(game, ("%s/past-lyra-line.png"):format(L.out))
      end
      L.U.tap(game, "a")
      L.U.wait(4)
      frames = frames + 6
    else
      L.U.wait(2)
      frames = frames + 2
    end
  end
  if has3d then Pipelines.setLevel("voxel", 0) end
  L.check(game.world.map and game.world.map.id == "GIOVANNIS_CAVE", "the scene ended in Giovanni's cave (%s)",
    tostring(game.world.map and game.world.map.id))
  L.check(atStart.giovanni and atStart.rival, "Giovanni and Silver were there for the scene")
  L.check(not last.giovanni and not last.rival, "both gone before the warp (Giovanni %s, Silver %s)",
    tostring(last.giovanni), tostring(last.rival))
  if not shotTaken then L.say("Lyra's line not read from the textbox: no shot of it") end
  L.pass("Celebi's past: Giovanni and Silver leave for good; the cave's radio and the lab's doors shot")
end
