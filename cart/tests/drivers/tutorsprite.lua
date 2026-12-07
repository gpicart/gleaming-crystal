-- The move tutors' sprite (docs/dev/tutor-sprite-and-places-plan.md,
-- PR 1): every tutor of the maps on SPRITE_CART_MOVE_TUTOR in purple, the
-- Move Maniac on his own, and shots of a few tutors in 2D and, with Gmarc's
-- Gen 2 Voxel Mod, in 3D, on a light floor and a dark one, for a person to
-- look at.
--
--   tools/drivers.sh tutorsprite
--
-- Shots in SHOT_DIR: tutorsprite-<map>-<2d|3d>.png.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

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

-- Light floors and dark ones, outside and inside; the player stands below
-- the tutor (dx, dy from him) looking up.
local PLACES = {
  { map = "ROUTE_31", x = 17, y = 7, dx = 0, dy = 2, face = "up" },
  { map = "VIRIDIAN_CITY", x = 6, y = 23, dx = 0, dy = 2, face = "up" },
  { map = "ROUTE_27_REST_HOUSE", x = 2, y = 4, dx = 1, dy = 1, face = "up" },
  { map = "MOUNT_MORTAR_B1F", x = 11, y = 31, dx = 0, dy = 2, face = "up" },
}

return function(game)
  L.open("tutorsprite")
  L.game = game
  L.U.wait(30)
  local world = game.world
  local T = module("runtime.TutorSprite", "apply")
  L.check(T ~= nil, "the cart's TutorSprite is loaded")
  world.checkTrainerBattle = function() return false end
  local data = game.data
  local sprites = data and (rawget(data, "gen2Sprites") or data.sprites)
  local maps = data and (rawget(data, "gen2Maps") or data.maps)
  local scripts = data and (rawget(data, "gen2Scripts") or data.scripts)
  local def = sprites and sprites[T.NAME]
  L.check(def and def.walker and def.palette == T.PALETTE, "the sprite def: a walking person, purple")

  -- Every tutor dressed, nobody else, the Maniac not.
  local tutors, others, maniac, new = 0, 0, nil, 0
  for id, map in pairs(maps or {}) do
    for _, obj in ipairs(type(map) == "table" and map.objects or {}) do
      local move = T.taughtMove(scripts, obj.scriptKey)
      if obj.cartNewTutor and obj.sprite == T.NAME and obj.palette == T.PALETTE then
        -- The five new tutors (NewTutors.lua, plan PR 3).
        new = new + 1
      elseif obj.sprite == T.NAME then
        if move and move ~= 0 and obj.palette == T.PALETTE then tutors = tutors + 1 else others = others + 1 end
      elseif move and move ~= 0 then
        L.say("a tutor not dressed: %s (%d,%d) %s", id, obj.x, obj.y, tostring(obj.sprite))
        others = others + 1
      end
      if move == 0 then maniac = obj end
    end
  end
  L.check(tutors == 29 and others == 0, "29 tutors on the sprite in purple, nobody else (%d, %d)", tutors, others)
  L.check(new == 5, "and the five new tutors (%d)", new)
  L.check(maniac and maniac.sprite ~= T.NAME, "the Move Maniac keeps his")

  local Pipelines = require("src.render.Pipelines")
  local Voxel = module("compat.Voxel", "state")
  local has3d = Voxel and Voxel.state and Voxel.state.api
  L.say("3D: %s", has3d and "yes" or ("no (" .. tostring(Voxel and Voxel.state and Voxel.state.reason) .. ")"))
  local function npcAt(x, y)
    for _, npc in ipairs(game.world.npcs or {}) do
      if npc.cellX == x and npc.cellY == y and not npc.hidden then return npc end
    end
  end
  for _, p in ipairs(PLACES) do
    for _, mode in ipairs(has3d and { "2d", "3d" } or { "2d" }) do
      Pipelines.setLevel("voxel", mode == "3d" and 1 or 0)
      world:warpToMapId(p.map, p.x + p.dx, p.y + p.dy, p.face)
      settle(game)
      L.U.wait(mode == "3d" and 120 or 20)
      local o = npcAt(p.x, p.y)
      L.check(o ~= nil, "%s (%s): the tutor at (%d,%d)", p.map, mode, p.x, p.y)
      L.U.shot(game, L.out .. "/tutorsprite-" .. p.map:lower() .. "-" .. mode .. ".png")
    end
  end
  Pipelines.setLevel("voxel", 0)
  L.pass("%d tutors dressed, %d places shot", tutors, #PLACES)
end
