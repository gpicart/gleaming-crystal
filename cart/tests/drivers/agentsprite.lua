-- Playtest (2026-11-24): the house's estate agent in Goldenrod's Dept.
-- Store 1F (House.AGENT), who sells the house and its furniture, looked
-- like any other passer-by.  Shots of the agent with each sprite of
-- AGENT_SPRITES (default: the one House.AGENT names) and each palette of
-- AGENT_PALETTES, in 2D and, with Gmarc's Gen 2 Voxel Mod, in 3D, for a
-- person to look at.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/agentsprite.lua
--
-- Shots in SHOT_DIR (the driver's out folder):
-- agentsprite-<sprite>[-pal<n>]-<2d|3d>.png.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

local function settle(game)
  for i = 1, 600 do
    local w = game.world
    local busy = w and (w.mapSetup or (w.vm and w.vm.running and w.vm:running()) or w.textbox or w.choicebox)
    if w and not busy then return end
    if w and w.choicebox then L.U.tap(game, (i % 20 == 0) and "a" or "b")
    elseif w and w.textbox then L.U.tap(game, "b") end
    L.U.wait(2)
  end
end

return function(game)
  L.open("agentsprite")
  L.game = game
  L.U.wait(30)
  local save, world = game.save, game.world
  local House = module("runtime.House", "makeMaps")
  local Options = module("runtime.Options", "extrasOn")
  L.check(House and Options, "the cart's modules are loaded")
  Options.set(save, "extras", true)
  save.player.badges = { ZEPHYR = true, HIVE = true, PLAIN = true, FOG = true }
  world.checkTrainerBattle = function() return false end
  local a = House.AGENT
  local Pipelines = require("src.render.Pipelines")
  local Voxel = module("compat.Voxel", "state")
  local has3d = Voxel and Voxel.state and Voxel.state.api
  L.say("3D: %s", has3d and "yes" or ("no (" .. tostring(Voxel and Voxel.state and Voxel.state.reason) .. ")"))

  local sprites = {}
  for name in (os.getenv("AGENT_SPRITES") or a.sprite):gmatch("[%w_]+") do sprites[#sprites + 1] = name end
  local function npcAt(x, y)
    for _, npc in ipairs(game.world.npcs or {}) do
      if npc.cellX == x and npc.cellY == y and not npc.hidden then return npc end
    end
  end
  -- AGENT_PALETTES: OBJ palettes (0-7) to try on each sprite (default:
  -- House.AGENT's own).
  local palettes = {}
  for id in (os.getenv("AGENT_PALETTES") or ""):gmatch("%d+") do palettes[#palettes + 1] = tonumber(id) end
  local runs = {}
  for _, sprite in ipairs(sprites) do
    if #palettes == 0 then runs[#runs + 1] = { sprite, nil, sprite } end
    for _, id in ipairs(palettes) do runs[#runs + 1] = { sprite, id, sprite .. "-pal" .. id } end
  end
  for _, run in ipairs(runs) do
    local sprite, name = run[1], run[3]
    a.sprite = sprite
    if run[2] then a.palette = 8 + run[2] end
    for _, mode in ipairs(has3d and { "2d", "3d" } or { "2d" }) do
      Pipelines.setLevel("voxel", mode == "3d" and 1 or 0)
      world:warpToMapId(a.map, a.x - 3, a.y + 1, "up")
      settle(game)
      L.U.wait(mode == "3d" and 120 or 20)
      local o = npcAt(a.x, a.y)
      L.check(o ~= nil, "%s (%s): the agent at (%d,%d)", name, mode, a.x, a.y)
      L.U.shot(game, L.out .. "/agentsprite-" .. name .. "-" .. mode .. ".png")
    end
  end
  Pipelines.setLevel("voxel", 0)
  -- Her desk (HouseAgentDesk.lua): she answers across it, from two cells
  -- west of her.
  world:warpToMapId(a.map, a.x - 2, a.y, "right")
  settle(game)
  local m = world.map
  L.check(m.blocks[2 * m.width + 7 + 1] == 0x63 and m.blocks[3 * m.width + 7 + 1] == 0x64,
    "her desk on blocks (7,2) and (7,3)")
  L.check(not m:isWalkableCell(a.x - 1, a.y), "the desk's bar between her and the player")
  world.player.facing = "right"
  L.U.tap(game, "a")
  local spoke = false
  for _ = 1, 60 do
    L.U.wait(2)
    if world.textbox then spoke = true break end
  end
  L.check(spoke, "she answers across her desk")
  settle(game)
  L.pass("%d sprites shot", #runs)
end
