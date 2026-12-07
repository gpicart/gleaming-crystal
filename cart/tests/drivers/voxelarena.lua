-- The overworld battle's arena on a mountain-levels map (docs/dev/mountain-levels-plan.md, PR 3):
-- ARENA_AT="MAP,x,y"; writes the arena the mod picks, its camera and the terrain along its sight lines.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end
return function(game)
  L.open("voxelarena")
  L.game = game
  L.U.wait(30)
  local world = game.world
  local Voxel = cartModule(game, "compat.Voxel")
  local VL = cartModule(game, "compat.VoxelLevels")
  local V = Voxel.state.exports.lib
  VL.install(V)
  VL.bind(world.maps, world.tilesets)
  local at = {}
  for part in (os.getenv("ARENA_AT") or "ROUTE_48,10,11"):gmatch("[^,]+") do at[#at + 1] = part end
  world:warpToMapId(at[1], tonumber(at[2]), tonumber(at[3]), "down")
  L.U.wait(60)
  local map = world.map
  local BattleArena, BattleCam, BattleScene, VoxelScene = V.require("BattleArena"), V.require("BattleCam"),
    V.require("BattleScene"), V.require("VoxelScene")
  local f = assert(io.open(L.out .. "/arenadump.txt", "w"))
  local info = VL.forMap(map)
  local arena = BattleArena.search(map, tonumber(at[2]), tonumber(at[3]), false)
  if not arena then f:write("no arena\n"); f:close(); return L.pass("no arena") end
  local g = BattleScene.groundY(map, arena)
  local rig = BattleCam.rig(arena, g)
  local function v3(v) return ("%.1f,%.1f,%.1f"):format(v[1], v[2], v[3]) end
  f:write(("map %s %dx%d cells; arena player cell %d,%d enemy cell %d,%d; player %s enemy %s;"
    .. " discs %s cam %s\n"):format(
    map.id, map.widthCells or -1, map.heightCells or -1, arena.playerCell[1], arena.playerCell[2],
    arena.enemyCell[1], arena.enemyCell[2], v3({ arena.player[1], 0, arena.player[2] }),
    v3({ arena.enemy[1], 0, arena.enemy[2] }), tostring(arena.discs), tostring(arena.cam)))
  f:write(("groundY %s; eye %s focus %s; clearance %s\n"):format(tostring(g), v3(rig.eye), v3(rig.focus),
    tostring(BattleArena.clearance(map, arena))))
  for _, mark in ipairs({ { "player", arena.player }, { "enemy", arena.enemy } }) do
    local e, t = rig.eye, mark[2]
    f:write(mark[1] .. " line:\n")
    for i = 0, 20 do
      local s = i / 20
      local x, y, z = e[1] + (t[1] - e[1]) * s, e[2] + (g + 8 - e[2]) * s, e[3] + (t[2] - e[3]) * s
      local tx, ty = math.floor(x / 8), math.floor(z / 8)
      local kind, h = "-", 0
      if info then kind, h = VL.heightAt(info, tx, ty) end
      local okG, gh = pcall(VoxelScene.groundAt, map, math.floor(tx / 2), math.floor(ty / 2))
      f:write(("  s %.2f at %.0f,%.1f,%.0f tile %d,%d inBounds %s levels %s %s groundAt %s\n"):format(
        s, x, y, z,
        tx, ty, tostring(map:inBounds(math.floor(tx / 2),
          math.floor(ty / 2))), kind, tostring(h), tostring(okG and gh)))
    end
  end
  f:close()
  L.pass("arenadump done")
end
