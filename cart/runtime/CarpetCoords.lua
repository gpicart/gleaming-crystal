-- A coord event on a carpet warp fires before the carpet warps.
--
-- The cart never warps from a carpet on arrival: CheckWarpTile (home/map.asm)
-- asks CheckDirectionalWarp (engine/overworld/tile_events.asm), which clears
-- carry for COLL_WARP_CARPET_*, so CheckTileEvent falls through to the coord
-- events, and the carpet only warps on the NEXT press in its direction.  The
-- engine's World:checkWarpOnArrive takes the carpet at once when the
-- direction is still held as the step lands, ahead of World:tryCoordScript.
--
-- Victory Road 2F is where that shows: Silver's coord event (25,9, scene 0,
-- VictoryRoadRivalLeft) sits on the exit's WARP_CARPET_DOWN.  Walking down
-- onto it from (25,8) with the d-pad held took the player to Route 23 and
-- skipped him; only the walk in along row 9 (facing right) met him.
--
-- So on a carpet cell the coord events (the map's own, and the cart's rival
-- trigger cells, which wrap tryCoordScript) get the landing first; with none
-- for this cell and scene the engine's own arrival runs unchanged.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local CarpetCoords = {}

function CarpetCoords.apply(Log)
  local Permissions = require("src.world.gen2.Permissions")
  local World = require("src.world.gen2.World")
  local checkWarpOnArrive = Patch.original(World, "checkWarpOnArrive")
  Patch.wrap(World, "checkWarpOnArrive", function(self, ...)
    local p, map = self.player, self.map
    if p and map and map.cellCollision
        and Permissions.carpetDirection(map:cellCollision(p.cellX, p.cellY))
        and self:tryCoordScript() then
      return true
    end
    return checkWarpOnArrive(self, ...)
  end)
  if Log then Log.say("carpet warps: a coord event on the carpet fires before the warp") end
  return true
end

return CarpetCoords
