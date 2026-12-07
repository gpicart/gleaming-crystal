-- Route 42's Suicune runs off, drawn once (cart/runtime/SeamTwins.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/suicuneflee.lua
--
-- Polished writes Route 42's Suicune into Route 42 (object 1 at (26, 16)) and
-- Violet Outskirts (object 1 at (16, -2)), the same cell across the seam.
-- Both are SPRITE_MON_ICON objects, whose live copy carries the built sprite
-- table (cart/runtime/MonIconObjects.lua), so the seam-twin filter missed
-- them: the neighbour's ghost stood still on the home cell while the live
-- Suicune jumped away.  The driver steps on the coord_event (24, 14) with
-- the map's scene set to 2 and checks that no ghost Suicune is drawn, before,
-- during and after the flight.  With Gmarc's Gen 2 Voxel Mod installed the
-- 3D mode is on for the shots (SUICUNE_2D=1 keeps the 2D view).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local HOME_X, HOME_Y = 26, 16

local function spriteId(def)
  local s = def and def.sprite
  if type(s) == "table" then return def.polishedSprite or s.id end
  return s
end

-- Ghosts drawn as a Pokemon icon on Suicune's home cell.
local function ghostSuicunes(world)
  local out = 0
  for _, g in ipairs(world.ghosts or {}) do
    local d = g.npc and g.npc.def
    if d and spriteId(d) == "SPRITE_MON_ICON" and d.x + math.floor((g.ox or 0) / 16) == HOME_X
      and d.y + math.floor((g.oy or 0) / 16) == HOME_Y then
      out = out + 1
    end
  end
  return out
end

local function suicune(world)
  for _, n in ipairs(world.npcs or {}) do
    if n.def and n.def.index == 1 and spriteId(n.def) == "SPRITE_MON_ICON" then return n end
  end
end

return function(game)
  L.open("suicuneflee")
  L.game = game
  L.U.wait(30)
  local world = game.world
  L.check(world and world.map, "the world is up")
  local Voxel = cartModule(game, "compat.Voxel")
  local voxel = Voxel.state.api ~= nil and os.getenv("SUICUNE_2D") ~= "1"
  if voxel then require("src.render.Pipelines").setLevel("voxel", 1) end
  L.say("3D: %s", voxel and "on" or "off")

  -- EVENT_SAW_SUICUNE_ON_ROUTE_42 hides both copies until the beasts roam;
  -- clear it on the map's objects, load the map again, and set scene 2 (what
  -- Lyra's Whirlpool script leaves).
  world:warpToMapId("ROUTE_42", 24, 15, "up")
  L.U.wait(30)
  local flag
  for _, o in pairs(world.map.def.objects or {}) do
    if o.sprite == "SPRITE_MON_ICON" and o.x == HOME_X and o.y == HOME_Y then flag = o.eventFlag end
  end
  L.check(flag ~= nil, "Route 42's Suicune object is in the map (flag %s)", tostring(flag))
  world.events:set(flag, false)
  world:warpToMapId("ROUTE_42", 24, 15, "up")
  for _ = 1, 60 do
    if world.textbox or world.choicebox then L.U.tap(game, "b") end
    L.U.wait(2)
  end
  world.mapScenes[world.map.id] = 2

  local mon = suicune(world)
  L.check(mon ~= nil and mon.cellX == HOME_X and mon.cellY == HOME_Y, "Suicune stands at (26, 16)")
  L.check(ghostSuicunes(world) == 0, "Violet Outskirts' copy of Suicune is not drawn (%d)", ghostSuicunes(world))
  L.U.wait(20)
  L.U.shot(game, L.out .. "/suicuneflee-before.png")

  L.U.hold(game, "up", 18)
  local moved, worst, shot = false, 0, false
  for _ = 1, 90 do
    L.U.wait(2)
    mon = suicune(world)
    if mon and (mon.px ~= HOME_X * 16 or mon.py ~= HOME_Y * 16) then moved = true end
    worst = math.max(worst, ghostSuicunes(world))
    if moved and not shot and mon and mon.cellY <= 12 then
      L.U.shot(game, L.out .. "/suicuneflee-running.png")
      shot = true
    end
  end
  L.check(moved, "Suicune ran off")
  L.check(worst == 0, "no Suicune stayed behind while it ran (%d)", worst)
  L.waitFor("Suicune is gone", function() return suicune(world) == nil end, 600)
  L.check(suicune(world) == nil, "Suicune is gone")
  L.check(ghostSuicunes(world) == 0, "no Suicune is left on its cell")
  L.waitFor("the scene back to 0", function() return world:scene() == 0 end, 300)
  L.check(world:scene() == 0, "the scene is back to 0")
  L.U.shot(game, L.out .. "/suicuneflee-after.png")
  L.pass("Route 42's Suicune runs off as one sprite%s", voxel and " (3D)" or "")
end
