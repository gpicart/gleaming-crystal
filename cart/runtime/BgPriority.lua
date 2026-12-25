-- The map tiles drawn over people (BG_PRIO, attribute bit 7), as the console
-- draws them.
--
-- Two things of the engine's overdraw showed on Polished 3.3.0's arches,
-- whose eaves are such tiles with trees peeping through:
--
--   * a tile's colour 0 never hides a sprite, priority or not.  The engine
--     drew the whole tile, so the trees behind the eaves (FacingCells.lua's
--     ARCH_TREE rows) were painted over in white.  Its grass overdraw keys
--     colour 0 out already; the priority one now does the same.
--   * TileAttrs.drawFlippedTile adds half a tile unscaled, so a flipped
--     tile drawn at the screen's scale landed three pixels up and left.
--
-- Patches of engine modules: docs/dev/cart-seams.md.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local BgPriority = {}

local HALF = 4 -- of a tile

-- How far a flipped tile has to move: its scaled half less the plain one.
function BgPriority.shift(scale)
  return HALF * ((scale or 1) - 1)
end

function BgPriority.patchTiles(TileAttrs)
  local draw = Patch.original(TileAttrs, "drawFlippedTile")
  Patch.wrap(TileAttrs, "drawFlippedTile", function(atlas, quad, x, y, attr, sx, sy)
    if attr and (attr.xFlip or attr.yFlip) then
      x, y = x + BgPriority.shift(sx), y + BgPriority.shift(sy)
    end
    return draw(atlas, quad, x, y, attr, sx, sy)
  end)
end

local function isPriority(info) return info.attr.priority end

function BgPriority.patchWorld(World, OamFootprint)
  Patch.replace(World, "drawBgPriorityOver", function(self, entity, ox, oy, s)
    if not self:isCrystal() then return end
    local x0, y0, x1, y1 = OamFootprint.spriteBBox(entity)
    self:blitBgOverRegion(self.map.def, ox, oy, s, x0, y0, x1, y1, true, isPriority)
  end)
end

function BgPriority.apply()
  BgPriority.patchTiles(require("src.world.gen2.TileAttrs"))
  BgPriority.patchWorld(require("src.world.gen2.World"), require("src.world.gen2.OamFootprint"))
end

return BgPriority
