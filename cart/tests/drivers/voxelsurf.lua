-- Playtest (2026-11-24): Surf's wave in a battle staged in 3D was only
-- its crest, a blue line over the grass, odd without its water.  The
-- ROM draws only the crest too; gpicart chose a body of water under it in
-- 3D only (compat/VoxelSurfWater.lua).  The foe uses Surf on the player's
-- Pokemon; shots every few frames of the animation, and a check that the
-- water was drawn under the crest.
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelsurf.lua
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local function settle(game)
  for _ = 1, 600 do
    local w = game.world
    local busy = w and (w.mapSetup or (w.vm and w.vm.running and w.vm:running()) or w.textbox or w.choicebox)
    if w and not busy then return end
    if w and (w.textbox or w.choicebox) then L.U.tap(game, "b") end
    L.U.wait(2)
  end
end

return function(game)
  L.open("voxelsurf")
  L.game = game
  L.U.wait(10)
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then
    return L.pass("no voxel mod (%s): no battle in 3D", tostring(Voxel.state.reason))
  end
  local ww, wh = (os.getenv("VOXEL_WINDOW") or ""):match("^(%d+)x(%d+)$")
  if ww then
    love.window.setMode(tonumber(ww), tonumber(wh), { resizable = true })
    if love.resize then love.resize(tonumber(ww), tonumber(wh)) end
    L.U.wait(5)
  end
  local Pipelines = require("src.render.Pipelines")
  Pipelines.setLevel("voxel", 1)
  local world = game.world
  world.mapScenes.ELMS_LAB, world.mapScenes.PLAYERS_HOUSE_1F, world.mapScenes.NEW_BARK_TOWN = 6, 1, 1
  world:warpToMapId("ROUTE_30", 8, 40, "left")
  settle(game)

  local data, save = game.data, game.save
  local moveId = "SURF"
  local lead = Mon.new(data, "QUILAVA", 30)
  lead.moves = { { id = "GROWL", pp = 40, maxPp = 40 } }
  lead.item, lead.status = nil, nil
  save.party = { lead }
  local wild = Mon.new(data, "PIKACHU", 30, { wild = true })
  wild.moves = { { id = moveId, pp = 20, maxPp = 20 } }
  wild.item = nil
  L.check(world:startBattle({ wild = wild }), "a wild battle starts")
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle then screen = top return true end
  end, 600)
  L.waitFor("the battle menu", function()
    if screen.phase == "menu" then return true end
    L.U.tap(game, "a")
    return false
  end, 2500)
  -- Make the foe move second: our Growl first, then its move on us.
  L.U.tap(game, "a")
  L.waitFor("the move list", function() return screen.phase == "moves" end, 120)
  L.U.tap(game, "a")
  local shots, step = 0, 0
  L.waitFor("the turn over", function()
    step = step + 1
    if screen.anim and step % 4 == 0 and shots < 40 then
      shots = shots + 1
      L.U.shot(game, ("%s/voxelsurf-%02d.png"):format(L.out, shots))
    end
    if step % 150 == 0 then
      L.say("step %d: phase %s anim %s timer %s top %s", step, tostring(screen.phase), tostring(screen.anim),
        tostring(screen.messageTimer), tostring(game.stack:top() == screen))
    end
    if screen.phase == "menu" and step > 20 then return true end
    if not screen.anim and screen.phase ~= "moves" and step % 6 == 0 then L.U.tap(game, "a") end
    L.U.wait(1)
    return false
  end, 4000)
  L.say("%d shots of %s", shots, moveId)
  local SurfWater = cartModule(game, "compat.VoxelSurfWater")
  L.check(SurfWater.state.frames > 0, "Surf's water was drawn under the crest (%d frames)", SurfWater.state.frames)
  L.check(not SurfWater.state.inRender, "and the 3D render's flag is down after it")
  Pipelines.setLevel("voxel", 0)
  L.pass("Surf in 3D: water under its crest")
end
