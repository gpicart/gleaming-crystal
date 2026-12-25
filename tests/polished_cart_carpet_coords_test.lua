-- A coord event on a carpet warp fires before the carpet warps
-- (cart/runtime/CarpetCoords.lua): Silver's Victory Road 2F trigger.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local World = require("src.world.gen2.World")
local CarpetCoords = require("cart.runtime.CarpetCoords")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

CarpetCoords.apply(nil)

local CARPET_DOWN, FLOOR, DOOR = 0x70, 0x00, 0x71

-- Victory Road 2F's exit: the carpet at (25,9) with Silver's coord event
-- (scene 0) on it, the d-pad still held down as the step lands.
local function world(coll, opts)
  opts = opts or {}
  local w = {
    player = { cellX = 25, cellY = 9 }, heldDir = opts.held or "down",
    coordFired = 0, warped = 0,
    map = {
      cellCollision = function() return coll end,
      warpAt = function() return { def = { map = "ROUTE_23_NORTH" } } end,
    },
  }
  function w:tryCoordScript()
    if opts.coord then self.coordFired = self.coordFired + 1 return true end
    return false
  end
  function w:takeWarp() self.warped = self.warped + 1 return true end
  function w:warpsSuppressed() return false end
  return w
end

local w = world(CARPET_DOWN, { coord = true })
check(World.checkWarpOnArrive(w), "the landing is handled")
eq(w.coordFired, 1, "Silver's coord event fires on the carpet")
eq(w.warped, 0, "and the carpet does not warp over it")

w = world(CARPET_DOWN, { coord = false })
check(World.checkWarpOnArrive(w), "no coord event: the held carpet warps as before")
eq(w.warped, 1, "one warp")

w = world(CARPET_DOWN, { coord = false, held = "right" })
check(not World.checkWarpOnArrive(w), "carpet not pressed: no warp yet")

w = world(DOOR, { coord = true })
check(World.checkWarpOnArrive(w), "a door warps at once")
eq(w.coordFired, 0, "a door's coord event is not asked first (CheckWarpTile's carry)")
eq(w.warped, 1, "the door's warp")

w = world(FLOOR, { coord = true })
check(not World.checkWarpOnArrive(w), "floor: nothing from the warp check")
eq(w.coordFired, 0, "floor's coord events stay with tryCoordScript")

print(("polished cart carpet coords: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
