-- Playtest (2026-11-18): the rocks Rock Smash breaks looked like the
-- Strength boulders (FieldRocks.lua).
--
--   tools/voxel_mod.sh                      # optional: the 3D half
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelrocks.lua
--
-- Every map: no rock or boulder is left on Polished's shared sheet.  On
-- VOXEL_ROCKS_MAP (default Cianwood City, the playtest's shot): every
-- smashable rock is on SPRITE_ROCK and every Strength boulder on
-- SPRITE_BOULDER, each drawing its own picture; a shot in 2D
-- (rocks-2d.png).  With Gmarc's mod: his solid models take both (his
-- StaticProps), and shots in 3D by a rock (rocks-3d.png) and by a boulder
-- on VOXEL_BOULDER_MAP (default Cianwood's gym, boulder-3d.png).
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

local WANT = {
  SPRITEMOVEDATA_SMASHABLE_ROCK = "SPRITE_ROCK",
  SPRITEMOVEDATA_STRENGTH_BOULDER = "SPRITE_BOULDER",
}

return function(game)
  L.open("voxelrocks")
  L.game = game
  L.U.wait(30)
  local world = game.world
  L.check(world and world.map, "the world is up")
  world.mapScenes.ELMS_LAB, world.mapScenes.PLAYERS_HOUSE_1F, world.mapScenes.NEW_BARK_TOWN = 6, 1, 1
  local mapId = os.getenv("VOXEL_ROCKS_MAP") or "CIANWOOD_CITY"

  -- The data: no object of either kind is left on Polished's shared sheet.
  local counts = { SPRITE_ROCK = 0, SPRITE_BOULDER = 0 }
  for id, def in pairs(game.data.gen2Maps) do
    for n, obj in ipairs(type(def) == "table" and def.objects or {}) do
      local want = WANT[obj.polishedMovement]
      if want then
        L.check(obj.sprite ~= "SPRITE_BOULDER_ROCK_FOSSIL", "%s object %d (%s) is off the shared sheet", id, n,
          obj.polishedMovement)
        if obj.sprite == want then counts[want] = counts[want] + 1
        else L.say("%s object %d (%s) is on %s", id, n, obj.polishedMovement, tostring(obj.sprite)) end
      end
    end
  end
  L.say("%d smashable rocks on SPRITE_ROCK, %d boulders on SPRITE_BOULDER", counts.SPRITE_ROCK, counts.SPRITE_BOULDER)
  L.check(counts.SPRITE_ROCK > 0 and counts.SPRITE_BOULDER > 0, "both kinds found")
  local rock, boulder = world.sprites.SPRITE_ROCK, world.sprites.SPRITE_BOULDER
  L.check(rock and boulder, "both sprite defs are in the world's table")
  L.check(rock.image ~= boulder.image, "the rock draws a sheet of its own (%s)", tostring(rock and rock.image))

  -- Stands two cells below (or `dx` cells beside) the first object of `kind` on `map`, after
  -- checking every rock and boulder there wears its def; the object or nil.
  local function standBy(map, kind, dx)
    world:warpToMapId(map, 10, 10, "down")
    settle(game)
    local target
    for _, npc in ipairs(world.npcs or {}) do
      local obj = npc.obj or npc.def
      local want = obj and WANT[obj.polishedMovement]
      if want and obj.sprite == want then
        L.check(npc.spriteDef and npc.spriteDef.id == want, "%s at (%d,%d) wears %s", want, npc.cellX, npc.cellY,
          tostring(npc.spriteDef and npc.spriteDef.id))
        if want == kind and not target then target = npc end
      end
    end
    L.check(target ~= nil, "%s has a %s", map, kind)
    if dx then world:warpToMapId(map, target.cellX + dx, target.cellY, dx > 0 and "left" or "right")
    else world:warpToMapId(map, target.cellX, target.cellY + 2, "up") end
    settle(game)
    L.U.wait(20)
    return target
  end

  standBy(mapId, "SPRITE_ROCK")
  L.U.shot(game, L.out .. "/rocks-2d.png")
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then
    return L.pass("no voxel mod (%s): 2D only", tostring(Voxel.state.reason))
  end
  local Props = Voxel.state.exports.lib.require("StaticProps")
  L.check(Props.handles(rock) and Props.handles(boulder), "the mod's solid models take the rock and the boulder")
  local Pipelines = require("src.render.Pipelines")
  Pipelines.setLevel("voxel", 1)
  L.U.wait(120)
  L.U.shot(game, L.out .. "/rocks-3d.png")
  standBy(os.getenv("VOXEL_BOULDER_MAP") or "CIANWOOD_GYM", "SPRITE_BOULDER", 2)
  L.U.wait(100)
  L.U.shot(game, L.out .. "/boulder-3d.png")
  Pipelines.setLevel("voxel", 0)
  return L.pass("the rocks and the boulders each draw their own picture")
end
