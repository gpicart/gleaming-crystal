-- A form's pic loop in 3D (playtest 2026-12-03: Yellow's Pikachu showed the
-- white between its tail and its body in the frames of its loop).
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> CRYSTAL_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelformloop.lua
--
-- Without the mod it passes at once.  A wild battle in New Bark Town,
-- Yellow's Pikachu (PIKACHU_YELLOW_FORM) on both sides, classic pics, PIC
-- LOOP on, 3D BACK PIC off:
-- 1. the form's animation sheet goes through the mod's cutout (compat/
--    VoxelBattle.lua ownSheet) with its key, anim/pikachu_yellow;
-- 2. in every frame of the sheet the seeded gap is cleared;
-- 3. a shot of the battle with the player's side mid-loop
--    (voxelformloop.png).
-- Stand-ins, all logged: the party, both sides' moves (Splash).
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
  L.open("voxelformloop")
  L.game = game
  L.U.wait(10)
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then
    return L.pass("no voxel mod (%s): no battle in 3D", tostring(Voxel.state.reason))
  end
  local V = Voxel.state.exports.lib
  local Sprites = V.require("BattleSprites")
  local VB = cartModule(game, "compat.VoxelBattle")
  local Forms = cartModule(game, "Forms")
  local Options = cartModule(game, "Options")
  local Pipelines = require("src.render.Pipelines")
  local data, save = game.data, game.save
  local saved = { party = save.party, back = Options.get(save, "voxelBackPic"), loop = Options.get(save, "picLoop") }
  love.window.setMode(1280, 960, { resizable = true })
  if love.resize then love.resize(1280, 960) end
  L.U.wait(5)
  Pipelines.setLevel("voxel", 1)
  Sprites.setting:setValue("native", game)
  Options.set(save, "voxelBackPic", false)
  Options.set(save, "picLoop", true)

  local sheets = {}
  local addGaps = VB.addGaps
  VB.addGaps = function(mask, w, h, pixel, key)
    local out = addGaps(mask, w, h, pixel, key)
    if key == "anim/pikachu_yellow" then
      local cleared, frames = 0, math.floor(h / w)
      local seed = VB.PIC_GAPS["front/pikachu_yellow"][1]
      for frame = 0, frames - 1 do
        if out[(seed[2] + frame * w) * w + seed[1]] then cleared = cleared + 1 end
      end
      sheets[#sheets + 1] = { frames = frames, cleared = cleared }
    end
    return out
  end

  local world = game.world
  world.mapScenes.ELMS_LAB, world.mapScenes.PLAYERS_HOUSE_1F, world.mapScenes.NEW_BARK_TOWN = 6, 1, 1
  world:warpToMapId("NEW_BARK_TOWN", 10, 10, "left")
  settle(game)
  local function pikachu(opts)
    local mon = Mon.new(data, "PIKACHU", 40, opts)
    Forms.set(mon, "PIKACHU_YELLOW_FORM")
    mon.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
    mon.item = nil
    return mon
  end
  L.say("stand-in: level 40 Pikachu in Yellow's form on both sides, with Splash")
  save.party = { pikachu() }
  L.check(world:startBattle({ wild = pikachu({ wild = true }) }), "a wild battle starts")
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle then screen = top return true end
  end, 600)
  local shot = false
  for _ = 1, 2500 do
    local entry = (screen.cartPicLoop or {}).player
    if not shot and #sheets > 0 and entry and entry.runner and entry.runner:currentFrame() > 0 then
      L.U.shot(game, ("%s/voxelformloop.png"):format(L.out))
      shot = true
    end
    if shot then break end
    if screen.phase ~= "menu" then L.U.tap(game, "a") end
    L.U.wait(1)
  end
  L.check(#sheets > 0, "the form's sheet went through the cutout as anim/pikachu_yellow")
  local s = sheets[1] or { frames = 0, cleared = -1 }
  L.check(s.frames > 1 and s.cleared == s.frames, "the gap is cleared in every frame (%d of %d)", s.cleared, s.frames)
  L.check(shot, "the player's Pikachu was shot mid-loop")

  VB.addGaps = addGaps
  save.party = saved.party
  Options.set(save, "voxelBackPic", saved.back)
  Options.set(save, "picLoop", saved.loop)
  Pipelines.setLevel("voxel", 0)
  L.pass("a form's pic loop in 3D: its sheet is cut, the gap cleared in each frame")
end
