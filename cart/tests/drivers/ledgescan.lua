-- Which maps have jump ledges, by tileset, and whether each one is drawn
-- the Yellow Forest's way (the drop in a wall cell after the ledge cell)
-- or Johto's (the floor right after it).  Draws nothing.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("ledgescan")
  L.game = game
  L.U.wait(30)
  local world = game.world
  local Levels = cartModule(game, "voxel.Levels")
  local data = cartModule(game, "voxel.mountain_levels")
  local listed = {}
  for _, ids in ipairs(data.groups) do for _, id in ipairs(ids) do listed[id] = true end end
  local Map = require("src.world.Map")
  local ids, shoot = {}, {}
  for id in pairs(world.maps) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local def = world.maps[id]
    local record = world.tilesets[def.tileset]
    if record then
      local ok, g = pcall(function() return Levels.gridOf(Map.new(def, record), record) end)
      if ok and g then
        local johto, wallJump, first = 0, 0, nil
        for y = 0, g.H - 1 do
          for x = 0, g.W - 1 do
            local hop = Levels.LEDGE[g.coll(x, y) or -1]
            if hop then
              first = first or { x, y, hop }
              local land = Levels.kind(g, { face = {}, stair = {} }, x + hop[1], y + hop[2]) == "land"
              if land then johto = johto + 1 else wallJump = wallJump + 1 end
            end
          end
        end
        if johto + wallJump > 0 then
          L.say("%s %s: %d ledge cells onto the floor, %d over a wall%s", id, tostring(record.base or def.tileset),
            johto, wallJump, listed[id] and " (levels)" or "")
          if (os.getenv("LEDGE_SHOTS") or ""):find(id, 1, true) then shoot[#shoot + 1] = { id, first } end
        end
      end
    end
  end
  -- LEDGE_SHOTS="MAP MAP": a low 3D shot of each one's first ledge, from
  -- two cells past it.
  local Pipelines = require("src.render.Pipelines")
  for _, s in ipairs(shoot) do
    local f = s[2]
    local face = f[3][2] > 0 and "up" or (f[3][1] > 0 and "left" or "right")
    world:warpToMapId(s[1], f[1] + 2 * f[3][1], f[2] + 2 * f[3][2], face)
    L.U.wait(20)
    L.say("%s: ledge at %d,%d", s[1], f[1], f[2])
    Pipelines.setLevel("voxel", 3); L.U.wait(60)
    L.U.shot(game, ("%s/ledge-%s.png"):format(L.out, s[1]))
    Pipelines.setLevel("voxel", 0); L.U.wait(10)
  end
  L.pass("ledges scanned")
end
