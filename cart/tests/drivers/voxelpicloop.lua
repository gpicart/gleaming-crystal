-- PIC LOOP in 3D (docs/dev/classic-pic-loop-plan.md, PR 3): a battle the
-- voxel mod stages on the map, classic pics, 3D BACK PIC off.
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> CRYSTAL_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelpicloop.lua
--
-- Without the mod it passes at once.  A wild battle in New Bark Town, the
-- player's Charizard (front pic, seeded gaps) against a Zubat:
-- 1. both sides get a loop entry; the player's plays its pass when sent out;
-- 2. both sides are seen moving within 1500 frames, the player's through
--    the frame canvas (compat/VoxelBattle.lua drawFrontFrame), with a shot
--    of each side mid-pass (voxelpicloop-player.png, voxelpicloop-foe.png);
-- 3. the sheet's cutout gets the front pic's seeds in every frame;
-- 4. 3D BACK PIC on: the player's side has no entry.
-- Stand-ins, all logged: the party, the wild mon's moves (Splash).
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

local function leave(game, screen)
  for _ = 1, 3000 do
    if game.stack:top() ~= screen then break end
    if screen.phase == "menu" then
      screen.menuIndex = 4
      L.U.tap(game, "a")
    elseif screen.phase == "moves" then
      L.U.tap(game, "b")
    else
      L.U.tap(game, "a")
    end
    L.U.wait(2)
  end
  L.check(game.stack:top() ~= screen, "the battle ended")
  settle(game)
end

local function battle(game, lead, wild)
  game.save.party = { lead }
  L.check(game.world:startBattle({ wild = wild }), "a wild battle starts (%s against %s)", lead.species, wild.species)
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
  return screen
end

return function(game)
  L.open("voxelpicloop")
  L.game = game
  L.U.wait(10)
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then
    return L.pass("no voxel mod (%s): no battle in 3D", tostring(Voxel.state.reason))
  end
  local V = Voxel.state.exports.lib
  local Sprites = V.require("BattleSprites")
  local GoldBattle = V.require("GoldBattle")
  local VB = cartModule(game, "compat.VoxelBattle")
  local Options = cartModule(game, "Options")
  local Pipelines = require("src.render.Pipelines")
  local data, save = game.data, game.save
  local saved = { party = save.party, back = Options.get(save, "voxelBackPic"), loop = Options.get(save, "picLoop") }
  local ww, wh = (os.getenv("VOXEL_WINDOW") or "1280x960"):match("^(%d+)x(%d+)$")
  love.window.setMode(tonumber(ww), tonumber(wh), { resizable = true })
  if love.resize then love.resize(tonumber(ww), tonumber(wh)) end
  L.U.wait(5)
  Pipelines.setLevel("voxel", 1)
  Sprites.setting:setValue("native", game)
  L.check(Sprites.setting:get() == "native", "BTL SPRITES is the classic pics")
  Options.set(save, "voxelBackPic", false)
  Options.set(save, "picLoop", true)
  local world = game.world
  world.mapScenes.ELMS_LAB, world.mapScenes.PLAYERS_HOUSE_1F, world.mapScenes.NEW_BARK_TOWN = 6, 1, 1
  world:warpToMapId("NEW_BARK_TOWN", 10, 10, "left")
  settle(game)

  local frames = 0
  local drawFront = VB.drawFrontFrame
  VB.drawFrontFrame = function(self, mon, back, drawPic)
    local sheet = self:frontAnimFrame(mon)
    if sheet then frames = frames + 1 end
    return drawFront(self, mon, back, drawPic)
  end

  local lead = Mon.new(data, "CHARIZARD", 40)
  lead.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  lead.item = nil
  L.say("stand-in: a level 40 Charizard with Splash")
  local wild = Mon.new(data, "ZUBAT", 10, { wild = true })
  wild.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  wild.item = nil
  local screen = battle(game, lead, wild)
  L.check(GoldBattle.active() == screen, "the mod stages the battle on the map")
  local list = screen.cartPicLoop or {}
  L.check(list.enemy ~= nil, "the foe has a loop entry")
  L.check(list.player ~= nil, "the player's side, a front pic in 3D, has one too")

  -- 2. Both sides moving, shot mid-pass.
  local shot = {}
  for _ = 1, 1500 do
    for _, side in ipairs({ "player", "enemy" }) do
      local entry = (screen.cartPicLoop or {})[side]
      if not shot[side] and entry and entry.runner and entry.runner:currentFrame() > 0 then
        local before = frames
        L.U.shot(game, ("%s/voxelpicloop-%s.png"):format(L.out, side == "player" and "player" or "foe"))
        shot[side] = true
        if side == "player" then
          L.check(frames > before, "the player's frame went through the frame canvas (%d draws)", frames - before)
        end
      end
    end
    if shot.player and shot.enemy then break end
    L.U.wait(1)
  end
  L.check(shot.player, "the player's Charizard moved")
  L.check(shot.enemy, "the foe's Zubat moved")

  -- 3. The sheet's seeds.
  local entry = (screen.cartPicLoop or {}).player
  local count = entry and entry.data and entry.data.count or 0
  local seeds = VB.seedsFor("anim/charizard", 56, 56 * (count + 1)) or {}
  local front = VB.PIC_GAPS["front/charizard"] or {}
  L.check(#front > 0 and #seeds == #front * (count + 1), "the sheet gets the front seeds in each of its %d frames (%d)",
    count + 1, #seeds)
  leave(game, screen)

  -- 4. 3D BACK PIC on.
  Options.set(save, "voxelBackPic", true)
  local wild2 = Mon.new(data, "ZUBAT", 10, { wild = true })
  wild2.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  wild2.item = nil
  local screen2 = battle(game, lead, wild2)
  L.check((screen2.cartPicLoop or {}).player == nil, "3D BACK PIC on: no entry for the player's side")
  leave(game, screen2)

  VB.drawFrontFrame = drawFront
  save.party = saved.party
  Options.set(save, "voxelBackPic", saved.back)
  Options.set(save, "picLoop", saved.loop)
  Pipelines.setLevel("voxel", 0)
  L.pass("pic loop in 3D: both sides loop, the player's through the frame canvas, seeds per frame, BACK PIC on")
end
