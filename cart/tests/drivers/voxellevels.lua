-- The mountain floors' solver (runtime/voxel/Levels.lua,
-- docs/dev/mountain-levels-plan.md) over the real maps it lists
-- (runtime/voxel/mountain_levels.lua): each group of maps joined into one grid,
-- solved, and reported in levels-report.txt (areas, levels, dropped
-- constraints, floating pockets).  Fails on a dropped constraint between
-- land that no pin covers.  Draws nothing; needs no voxel mod.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxellevels.lua
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("voxellevels")
  L.game = game
  L.U.wait(30)
  local world = game.world
  L.check(world and world.maps, "the world is up")
  local Levels = cartModule(game, "voxel.Levels")
  local data = cartModule(game, "voxel.mountain_levels")
  local VL = cartModule(game, "compat.VoxelLevels")
  local Map = require("src.world.Map")
  local out = assert(io.open(L.out .. "/levels-report.txt", "w"))
  local errors = 0
  for _, ids in ipairs(data.groups) do
    local at = Levels.layout(ids, function(id) return world.maps[id] end)
    local parts, base = {}, nil
    for _, id in ipairs(ids) do
      local def = world.maps[id]
      L.check(def and at[id], id .. " is placed in its group")
      local record = world.tilesets[def.tileset]
      local tileset = record.base or def.tileset
      base = base or tileset
      L.check(data.tilesets[tileset], id .. ": the solver knows " .. tostring(tileset))
      local grid = VL.gridOf(id, Map.new(def, record), record)
      if (data.maps[id] or {}).solveReached then VL.dropUnreached(grid, Map.new(def, record)) end
      parts[#parts + 1] = { grid, at[id][1], at[id][2], id = id }
    end
    local grid = Levels.join(parts)
    -- LEVELS_GRID=1: the joined grid as a Lua file, to try the solver on
    -- the real maps without the game (coll per cell, tile per 8x8 tile).
    if os.getenv("LEVELS_GRID") == "1" then
      local g = assert(io.open(("%s/grid-%s.lua"):format(L.out, table.concat(ids, "+")), "w"))
      g:write(("return { W = %d, H = %d, coll = {"):format(grid.W, grid.H))
      for y = 0, grid.H - 1 do
        for x = 0, grid.W - 1 do g:write(tostring(grid.coll(x, y) or "false"), ",") end
      end
      g:write("}, tile = {")
      for ty = 0, grid.H * 2 - 1 do
        for tx = 0, grid.W * 2 - 1 do g:write(tostring(grid.tile(tx, ty) or "false"), ",") end
      end
      g:write("} }\n")
      g:close()
    end
    local result = Levels.solve(grid, VL.dataFor(ids[1], base), VL.pinsOf(parts, grid))
    local name = table.concat(ids, "+")
    local lines = Levels.report(name, result)
    for _, p in ipairs(parts) do
      lines[#lines + 1] = ("  %s at %d,%d of the grid"):format(p.id, p[2] - grid.x0, p[3] - grid.y0)
    end
    out:write(table.concat(lines, "\n"), "\n")
    L.say("%s", lines[1])
    -- a `rockWalls` map's levels come from what the player reaches, not
    -- from the solver (compat/VoxelLevels.rockLevels): its report is shown,
    -- its contradictions are not errors
    local rock = #ids == 1 and (data.maps[ids[1]] or {}).rockWalls
    for _, c in ipairs(rock and {} or Levels.errors(result)) do
      errors = errors + 1
      L.say("  error: %s at %d,%d (area %d - area %d = %d, solved %d)", c.why, c.at[1], c.at[2], c.a, c.b, c.d,
        c.had or 0)
    end
  end
  out:close()
  L.check(errors == 0, "no dropped constraint between land without a pin")
  L.pass("%d groups solved: levels-report.txt", #data.groups)
end
