-- Fly (gpicart's playtest, 2026-11-18): only visited flypoints, and the
-- bird and leaves in 3D (cart/runtime/compat/VoxelFly.lua).
--
--   tools/voxel_mod.sh            (for the 3D half; without it, 2D only)
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelfly.lua
--
-- 1. New Bark and Cherrygrove entered by warp, nothing else: the Fly screen
--    offers those two and no other (Ecruteak and Mahogany were offered
--    before, through Crystal's flag numbers).
-- 2. Fly to Cherrygrove from Route 29: FlyFromAnim runs, and in 3D the
--    engine's flight is drawn through the mod's field effects while the
--    player is hidden; FlyToAnim on landing.  Shots of both.
--
--    FLY_FROM="MAP,x,y" takes off from there (default Route 29).
--
-- Stand-ins, all logged: the warps, a Pidgeotto with Fly, the Storm Badge.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local FieldMoves = require("src.world.gen2.FieldMoves")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("voxelfly")
  L.U.wait(30)
  local save = game.save
  local Voxel = cartModule(game, "compat.Voxel")
  local in3d = Voxel.state.api ~= nil
  if in3d then
    require("src.render.Pipelines").setLevel("voxel", 1)
    L.say("3D on (Gmarc's mod)")
  else
    L.say("no voxel mod (%s): 2D only", tostring(Voxel.state.reason))
  end

  -- 1. Only the visited flypoints.
  -- FLY_FROM="MAP,x,y": take off there instead (a raised mountain floor:
  -- ROUTE_47,38,18 stands at 96 px).
  local from = { "ROUTE_29", 50, 8 }
  if os.getenv("FLY_FROM") then
    from = {}
    for part in os.getenv("FLY_FROM"):gmatch("[^,]+") do from[#from + 1] = tonumber(part) or part end
  end
  for _, at in ipairs({ { "NEW_BARK_TOWN", 5, 5 }, { "CHERRYGROVE_CITY", 5, 5 }, from }) do
    game.world:warpToMapId(at[1], at[2], at[3], "down")
    L.U.wait(120)
  end
  L.say("stand-in: warped to New Bark, Cherrygrove, then %s", from[1])
  local visited = {}
  for _, row in ipairs(FieldMoves.FLYPOINTS) do
    if FieldMoves.hasVisitedSpawn(save, row.spawn) then visited[#visited + 1] = row.spawn end
  end
  L.check(table.concat(visited, ",") == "SPAWN_NEW_BARK,SPAWN_CHERRYGROVE",
    "visited: New Bark and Cherrygrove only (%s)", table.concat(visited, ","))
  local mon = Mon.new(game.data, "PIDGEOTTO", 20)
  mon.moves = { { id = "FLY", pp = 15, maxPp = 15 } }
  save.party = { mon }
  save.player.badges.STORM = true
  L.say("stand-in: a Pidgeotto with Fly and the Storm Badge")
  local world = game.world
  L.check(world:openFlyMap(mon), "the Fly screen opens")
  L.U.wait(20)
  local fly = game.stack:top()
  local offered = {}
  for _, row in ipairs(fly.fly or {}) do offered[#offered + 1] = row.spawn end
  L.check(table.concat(offered, ",") == "SPAWN_NEW_BARK,SPAWN_CHERRYGROVE",
    "the Fly screen offers the two visited (%s)", table.concat(offered, ","))
  L.U.shot(game, L.out .. "/voxelfly-1-screen.png")

  -- 2. The flight.
  L.cursorTo(fly, "CHERRYGROVE_CITY"); L.U.wait(6)
  L.check(fly:flyRow().spawn == "SPAWN_CHERRYGROVE", "the cursor on Cherrygrove")
  local drawn = 0
  local drawFly = world.drawFlyAnim
  world.drawFlyAnim = function(self, s, billboard, ...)
    if self.flyAnim and s == 1 and billboard == nil then drawn = drawn + 1 end
    return drawFly(self, s, billboard, ...)
  end
  game.driverSpeed = 1
  L.U.tap(game, "a")
  L.waitFor("the bird takes off", function() return game.world.flyAnim ~= nil end, 120)
  local hidden = game.world:flyHides()
  L.check(hidden, "the player is hidden while the bird flies")
  L.U.wait(50)
  L.U.shot(game, L.out .. "/voxelfly-2-takeoff.png")
  L.U.wait(30)
  L.U.shot(game, L.out .. "/voxelfly-3-rising.png")
  if in3d then L.check(drawn > 0, "3D: the flight is drawn in the mod's field effects (%d frames)", drawn) end
  world.drawFlyAnim = nil
  L.waitFor("the flight reaches Cherrygrove", function()
    local w = game.world
    return w.map and w.map.id == "CHERRYGROVE_CITY" and w.flyAnim ~= nil and w.flyAnim.phase == "to"
  end, 900)
  L.U.wait(25)
  L.U.shot(game, L.out .. "/voxelfly-4-landing.png")
  L.waitFor("it lands", function()
    local w = game.world
    return w.map and w.map.id == "CHERRYGROVE_CITY" and not w.flyAnim and not w.mapSetup
  end, 600)
  game.driverSpeed = nil
  L.U.wait(20)
  L.U.shot(game, L.out .. "/voxelfly-5-landed.png")
  L.pass("Fly: visited flypoints only, the flight in %s", in3d and "3D" or "2D")
end
