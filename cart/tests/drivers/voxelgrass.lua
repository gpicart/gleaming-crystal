-- Playtest (2026-11-27): the tall grass of Rugged Road was drawn flat in 3D.
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelgrass.lua
--
-- Gmarc's Gen 2 Voxel Mod stands two rows of tufts on a tall-grass cell
-- (his Structures.buildGrass) only where the cell's tiles are in his
-- "grass" class.  Polished draws its tall grass with tiles his Crystal
-- profile does not name on several tilesets, and those cells stayed flat.
-- The cart pins them (`grass` in cart/runtime/voxel/*.lua).
--
-- Every map: each tile of a tall-grass cell (the engine's isGrassCell) is
-- in the grass class, so the mod stands it up.  The misses are listed by
-- tileset and SOURCE tile, with the maps they are on.  With
-- VOXEL_GRASS_SHOTS="MAP:x:y ...", a 3D shot per spot (grass-<MAP>.png).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

-- Tall-grass tiles left flat on purpose: pinning one as grass would flatten
-- what it draws outside the grass too.
local ALLOWED = {
  -- National Park: the tall grass's edge against the fence, and the fence
  -- itself on 328 wall tiles.
  ["TILESET_PARK 0x014"] = true,
}

local function keyOf(tx, ty) return (ty + 64) * 4096 + (tx + 64) end

local function settle(game)
  for _ = 1, 600 do
    local w = game.world
    local busy = w and (w.mapSetup or (w.vm and w.vm.running and w.vm:running()) or w.textbox or w.choicebox)
    if w and not busy then return end
    if w and (w.textbox or w.choicebox) then L.U.tap(game, "b") end
    L.U.wait(2)
  end
end

-- The flat tall-grass tiles of one map, added to `misses` (key "TILESET 0xNNN" ->
-- { map id -> tiles }); the number of tall-grass cells.
local function checkMap(Structures, Map, id, def, record, misses, order)
  local base = record.base or def.tileset
  local map = Map.new(def, record)
  local S, cells = nil, 0
  for cy = 0, def.height * 2 - 1 do
    for cx = 0, def.width * 2 - 1 do
      if map:isGrassCell(cx, cy) then
        S = S or Structures.forMap(map)
        cells = cells + 1
        for dy = 0, 1 do
          for dx = 0, 1 do
            local tx, ty = cx * 2 + dx, cy * 2 + dy
            local s = S.shapeAt[keyOf(tx, ty)]
            local tile = map:tileAt(tx, ty) or 0
            local source = record.sources and record.sources[tile + 1] or tile
            local key = ("%s 0x%03x"):format(base, source)
            if not (s and s.art == "grass") and not ALLOWED[key] then
              if not misses[key] then misses[key] = {}; order[#order + 1] = key end
              misses[key][id] = (misses[key][id] or 0) + 1
            end
          end
        end
      end
    end
  end
  return cells
end

return function(game)
  L.open("voxelgrass")
  L.game = game
  L.U.wait(30)
  local world = game.world
  L.check(world and world.map, "the world is up")
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then return L.pass("no voxel mod (%s): nothing to check", tostring(Voxel.state.reason)) end
  local Structures = Voxel.state.exports.lib.require("Structures")
  local Map = require("src.world.Map")

  local ids = {}
  for id, def in pairs(world.maps) do
    if type(def) == "table" and def.tileset and world.tilesets[def.tileset] then ids[#ids + 1] = id end
  end
  table.sort(ids)
  local misses, order, cells, maps = {}, {}, 0, 0
  for _, id in ipairs(ids) do
    local def = world.maps[id]
    local n = checkMap(Structures, Map, id, def, world.tilesets[def.tileset], misses, order)
    cells = cells + n
    if n > 0 then maps = maps + 1 end
  end
  table.sort(order)
  for _, key in ipairs(order) do
    local list = {}
    for id, n in pairs(misses[key]) do list[#list + 1] = ("%s:%d"):format(id, n) end
    table.sort(list)
    L.say("flat grass: %s on %s", key, table.concat(list, " "))
  end
  L.say("%d tall-grass cells on %d maps", cells, maps)
  L.check(#order == 0, "every tall-grass tile stands up in 3D (%d source tiles flat)", #order)

  local Pipelines = require("src.render.Pipelines")
  for spot in (os.getenv("VOXEL_GRASS_SHOTS") or ""):gmatch("%S+") do
    local id, x, y = spot:match("([^:]+):(%d+):(%d+)")
    world:warpToMapId(id, tonumber(x), tonumber(y), "down")
    settle(game)
    Pipelines.setLevel("voxel", 1)
    L.U.wait(240)
    L.U.shot(game, ("%s/grass-%s.png"):format(L.out, id))
  end
  Pipelines.setLevel("voxel", 0)
  return L.pass("tall grass stands up on every map")
end
