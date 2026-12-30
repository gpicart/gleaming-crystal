-- Block 0 in the 2D map's drawing (Collision.patchBlockZero is its
-- collision).
--
-- Crystal's LoadMetatiles draws the map's border block wherever the block
-- list holds 0, and so does the engine (BorderFill.blockFor).  Polished's
-- LoadBlockData fills the margin with the border block itself and its
-- _LoadMapPart draws every block as it is, so 0 is a block like any other:
-- open water in Kanto's tilesets, a wall of trees in Johto's.  Where the
-- border block is another one (34 maps: Cerulean Cape, Route 23, Route
-- 44...) the sea and the trees came out as the border's rock.
--
-- The engine also asks blockFor(0, fill) for the margin around the map
-- (World.borderWaterFrame, World.borderCacheKey); there 0 still means the
-- border, so those two keep the engine's rule.
local here = (...):match("^(.-)[^%.]+$")
local Patch = require(here .. "Patch")

local BlockZero = {}

-- True while the engine picks the margin's block.
local inMargin = false

-- Runs a margin function under the engine's rule.  The two nest, so the
-- flag goes back to what it was.
local function leave(was, ...)
  inMargin = was
  return ...
end

local function keepMargin(World, name)
  local original = Patch.original(World, name)
  Patch.wrap(World, name, function(...)
    local was = inMargin
    inMargin = true
    return leave(was, original(...))
  end)
end

function BlockZero.apply(BorderFill, World)
  local blockFor = Patch.original(BorderFill, "blockFor")
  Patch.wrap(BorderFill, "blockFor", function(blockId, borderBlock)
    if blockId == 0 and not inMargin then return 0 end
    return blockFor(blockId, borderBlock)
  end)
  keepMargin(World, "borderWaterFrame")
  keepMargin(World, "borderCacheKey")
end

return BlockZero
