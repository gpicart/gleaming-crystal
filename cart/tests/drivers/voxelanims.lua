-- Playtest (2026-11-17): in a battle staged in 3D, a move's effect over
-- the player's Pokemon (Thunder Wave's bolts, Dizzy Punch's hit) was drawn
-- behind its card.  The foe uses VOXEL_ANIM_MOVE (THUNDER_WAVE by default)
-- on the player's Pokemon; shots every few frames of the animation, and a
-- check that the cart pulls the effects layer in front of the player's
-- card (compat/VoxelBattle.lua, installFx).
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelanims.lua
--
-- VOXEL_ANIM_BY=player  the player's Pokemon uses the move on the foe
--                       instead (no check: the effect is over the foe)
-- VOXEL_ANIM_2D=1       the same turn in 2D, for shots to compare
-- VOXEL_ANIM_SHOTS      how many shots at most (default 60), one every
-- VOXEL_ANIM_EVERY      steps (default 2)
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
  L.open("voxelanims")
  L.game = game
  L.U.wait(10)
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then
    return L.pass("no voxel mod (%s): no battle in 3D", tostring(Voxel.state.reason))
  end
  local VoxelBattle = cartModule(game, "compat.VoxelBattle")
  local ww, wh = (os.getenv("VOXEL_WINDOW") or ""):match("^(%d+)x(%d+)$")
  if ww then
    love.window.setMode(tonumber(ww), tonumber(wh), { resizable = true })
    if love.resize then love.resize(tonumber(ww), tonumber(wh)) end
    L.U.wait(5)
  end
  local Pipelines = require("src.render.Pipelines")
  local flat = os.getenv("VOXEL_ANIM_2D") == "1"
  local byPlayer = os.getenv("VOXEL_ANIM_BY") == "player"
  local maxShots = tonumber(os.getenv("VOXEL_ANIM_SHOTS") or "") or 60
  local every = tonumber(os.getenv("VOXEL_ANIM_EVERY") or "") or 2
  Pipelines.setLevel("voxel", flat and 0 or 1)
  local world = game.world
  world.mapScenes.ELMS_LAB, world.mapScenes.PLAYERS_HOUSE_1F, world.mapScenes.NEW_BARK_TOWN = 6, 1, 1
  world:warpToMapId("ROUTE_30", 8, 40, "left")
  settle(game)

  local data, save = game.data, game.save
  local moveId = os.getenv("VOXEL_ANIM_MOVE") or "THUNDER_WAVE"
  local lead = Mon.new(data, "QUILAVA", 30)
  lead.moves = { { id = byPlayer and moveId or "GROWL", pp = 40, maxPp = 40 } }
  lead.item, lead.status = nil, nil
  save.party = { lead }
  -- A foe that lives through the player's move (a Pikachu fell to Earth Power).
  local wild = Mon.new(data, byPlayer and "SNORLAX" or "PIKACHU", byPlayer and 50 or 30, { wild = true })
  wild.moves = { { id = byPlayer and "GROWL" or moveId, pp = 20, maxPp = 20 } }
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
    if screen.anim and step % every == 0 and shots < maxShots then
      shots = shots + 1
      L.U.shot(game, ("%s/voxelanims-%02d.png"):format(L.out, shots))
    end
    if step % 150 == 0 then
      L.say("step %d: phase %s anim %s timer %s top %s", step, tostring(screen.phase), tostring(screen.anim),
        tostring(screen.messageTimer), tostring(game.stack:top() == screen))
    end
    if (screen.phase == "menu" or screen.phase == "done") and step > 20 then return true end
    if not screen.anim and screen.phase ~= "moves" and step % 6 == 0 then L.U.tap(game, "a") end
    L.U.wait(1)
    return false
  end, 4000)
  L.say("%d shots of %s", shots, moveId)
  Pipelines.setLevel("voxel", 0)
  if flat or byPlayer then
    return L.pass("%s %s: %d shots", moveId, flat and "in 2D" or "in 3D", shots)
  end
  L.check(VoxelBattle.fxPulls and VoxelBattle.fxPulls > 0, "the effects layer was pulled forward (%s)",
    tostring(VoxelBattle.fxPulls))
  Pipelines.setLevel("voxel", 0)
  L.pass("%s in 3D: the effect in front of the player's Pokemon", moveId)
end
