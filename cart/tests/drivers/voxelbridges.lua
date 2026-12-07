-- The two-level bridges on the mountain-levels maps (docs/dev/mountain-levels-plan.md, PR 4):
-- every bridge routine in the script cache, and on BRIDGE_MAPS each one's cells, the stored
-- block and the block it writes (tile sources and collision), with the solved levels.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end
-- BRIDGE_SHOTS=1: on each listed bridge of Route 47, a 3D shot from its
-- west bank, then walking onto the deck (the walk-over blocks) and one on
-- it, with where the player stands.
local function shots(game, world)
  local Pipelines = require("src.render.Pipelines")
  local data2 = cartModule(game, "voxel.mountain_levels")
  local VoxelScene = cartModule(game, "compat.Voxel").state.exports.lib.require("VoxelScene")
  local VL = cartModule(game, "compat.VoxelLevels")
  for i, b in ipairs((data2.maps.ROUTE_47 or {}).bridges or {}) do
    world:warpToMapId("ROUTE_47", b[1] - 3, b[2], "right")
    L.U.wait(30)
    local info = VL.forMap(world.map)
    for y = b[2], b[4] do
      local row = {}
      for x = b[1] - 3, b[3] + 3 do
        local k, h = VL.heightAt(info, x * 2, y * 2)
        local d = info.deck[y * info.W + x]
        row[#row + 1] = ("%d:%s%s%s"):format(x, k:sub(1, 1), h, d and ("/" .. d) or "")
      end
      L.say("bridge %d row %d: %s", i, y, table.concat(row, " "))
    end
    Pipelines.setLevel("voxel", 1); L.U.wait(60)
    L.U.shot(game, ("%s/bridge%d-bank.png"):format(L.out, i))
    L.U.hold(game, "right", 16 * 5)
    L.U.wait(40)
    local p = world.player
    local okG, gh = pcall(VoxelScene.groundAt, world.map, p.cellX, p.cellY)
    L.say("bridge %d: player at %d,%d ground %s water %s", i, p.cellX, p.cellY, tostring(okG and gh),
      tostring(world.map:isWaterCell(p.cellX, p.cellY)))
    L.U.shot(game, ("%s/bridge%d-deck.png"):format(L.out, i))
    Pipelines.setLevel("voxel", 0); L.U.wait(10)
  end
end

return function(game)
  L.open("voxelbridges")
  L.game = game
  L.U.wait(30)
  local world, data = game.world, game.data
  local Bridges = cartModule(game, "Bridges")
  local f = assert(io.open(L.out .. "/bridges.txt", "w"))
  local found = {}
  for key, rows in pairs(data.gen2Scripts or {}) do
    if type(rows) == "table" then
      for i, row in ipairs(rows) do
        if type(row) == "table" and row.bridge then
          found[#found + 1] = { key = tostring(key), i = i, b = row.bridge }
        end
      end
    end
  end
  table.sort(found, function(a, b) return a.key < b.key end)
  for _, e in ipairs(found) do
    local parts = {}
    for _, r in ipairs(e.b.blocks or {}) do parts[#parts + 1] = r[1] .. ":" .. r[2] end
    f:write(("script %s row %d scene %s blocks %s\n"):format(e.key, e.i, tostring(e.b.scene), table.concat(parts, " ")))
  end
  local Map = require("src.world.Map")
  for id in (os.getenv("BRIDGE_MAPS") or "ROUTE_47"):gmatch("%S+") do
    local def = world.maps[id]
    local record = world.tilesets[def.tileset]
    local map = Map.new(def, record)
    f:write(("== %s %dx%d blocks\n"):format(id, def.width, def.height))
    for _, ev in ipairs(def.coordEvents or {}) do
      f:write(("coord %d,%d scene %s script %s\n"):format(ev.x, ev.y, tostring(ev.sceneId), tostring(ev.scriptKey)))
    end
    local function src(t) return record.sources and record.sources[t + 1] or t end
    local function blockLine(b)
      local blk = record.blocks[b + 1] or {}
      local out = {}
      for i = 1, 16 do out[i] = ("%02x"):format(src(blk[i] or 0)) end
      return table.concat(out, " ")
    end
    for _, e in ipairs(found) do
      local cells = Bridges.cells(def.width, e.b)
      local inside = true
      for _, c in ipairs(cells) do
        if c[1] < 0 or c[2] < 0 or c[1] >= def.width or c[2] >= def.height then inside = false end
      end
      if inside and #cells > 0 then
        f:write(("  %s scene %s\n"):format(e.key, tostring(e.b.scene)))
        for _, c in ipairs(cells) do
          local stored = map:blockAt(c[1], c[2])
          f:write(("    block %d,%d stored %d [%s] -> %d [%s]\n"):format(c[1], c[2], stored, blockLine(stored),
            c[3], blockLine(c[3])))
        end
      end
    end
  end
  f:close()
  if os.getenv("BRIDGE_SHOTS") == "1" then shots(game, world) end
  L.pass("bridges dumped")
end
