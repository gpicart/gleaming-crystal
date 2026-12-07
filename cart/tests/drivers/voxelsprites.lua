-- Playtest (2026-11-18): Black/White sprites bigger than the 56-pixel box
-- were blocky in battles on the map (compat/VoxelBattle.lua,
-- installSharpFrames).
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelsprites.lua
--
-- Needs Gmarc's Gen 2 Voxel Mod and an imported Black/White sprite pack
-- (gen1recomp Extras, IMPORTERS) in the LOVE identity the driver runs in;
-- without either it passes at once.  A wild battle in New Bark Town with
-- BTL SPRITES on BLACK/WHITE, for each pair of VOXEL_SPRITE_PAIRS (the
-- player's Pokemon and the foe, default Alakazam and Dodrio, both bigger
-- than the box, then Pikachu and Pidgey, both smaller): a shot with the fix
-- off (the mod's canvas) and one with it on.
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
  L.open("voxelsprites")
  L.game = game
  L.U.wait(10)
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then
    return L.pass("no voxel mod (%s): no battle in 3D", tostring(Voxel.state.reason))
  end
  local V = Voxel.state.exports.lib
  local Sprites = V.require("BattleSprites")
  local why = Sprites.unavailableReason()
  if why then return L.pass("no Black/White sprites: %s", why) end
  local VB = cartModule(game, "compat.VoxelBattle")
  L.check(Sprites.cartSharp == true, "the cart's sharp frames are installed")
  local ww, wh = (os.getenv("VOXEL_WINDOW") or "1280x960"):match("^(%d+)x(%d+)$")
  love.window.setMode(tonumber(ww), tonumber(wh), { resizable = true })
  if love.resize then love.resize(tonumber(ww), tonumber(wh)) end
  L.U.wait(5)
  local GoldBattle = V.require("GoldBattle")
  local Pipelines = require("src.render.Pipelines")
  Pipelines.setLevel("voxel", 1)
  Sprites.setting:setValue("gen5_bw", game)
  L.check(Sprites.setting:get() == "gen5_bw", "BTL SPRITES is BLACK/WHITE")
  local Options = cartModule(game, "Options")
  local data, save = game.data, game.save
  if Options.set then Options.set(save, "voxelBackPic", false) end
  local world = game.world
  world.mapScenes.ELMS_LAB, world.mapScenes.PLAYERS_HOUSE_1F, world.mapScenes.NEW_BARK_TOWN = 6, 1, 1
  world:warpToMapId("NEW_BARK_TOWN", 10, 10, "left")
  settle(game)

  local pairs_ = {}
  for pair in (os.getenv("VOXEL_SPRITE_PAIRS") or "ALAKAZAM:DODRIO,PIKACHU:PIDGEY"):gmatch("[^,]+") do
    local a, b = pair:match("^([%w_]+):([%w_]+)$")
    pairs_[#pairs_ + 1] = { a, b }
  end
  for _, pair in ipairs(pairs_) do
    local lead = Mon.new(data, pair[1], 38)
    lead.moves = { { id = "TACKLE", pp = 35, maxPp = 35 } }
    lead.item, lead.gender, lead.nickname = nil, "male", pair[1]
    save.party = { lead }
    local wild = Mon.new(data, pair[2], 32, { wild = true })
    wild.moves = { { id = "GROWL", pp = 40, maxPp = 40 } }
    wild.item, wild.gender = nil, "male"
    L.check(game.world:startBattle({ wild = wild }), "a wild battle starts (%s against %s)", pair[1], pair[2])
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
    L.U.wait(30)
    L.check(GoldBattle.active() == screen, "the mod stages the battle on the map")
    local name = (pair[1] .. "-" .. pair[2]):lower()
    -- L.U.wait can step without drawing; a shot draws a frame first.
    VB.SHARP = false
    L.U.shot(game, L.out .. "/voxelsprites-" .. name .. "-before.png")
    L.say("%s off: player %s, foe %s", name, tostring(VB.sharpLast.player), tostring(VB.sharpLast.enemy))
    L.check(VB.sharpLast.player == nil and VB.sharpLast.enemy == nil, "off: the mod's canvas")
    VB.SHARP = true
    L.U.shot(game, L.out .. "/voxelsprites-" .. name .. "-after.png")
    L.say("%s on: player %s, foe %s", name, tostring(VB.sharpLast.player), tostring(VB.sharpLast.enemy))
    L.waitFor("the battle over", function()
      local top = game.stack:top()
      if not (top and top.battle) then return true end
      if top.phase == "menu" then
        L.U.tap(game, "down") L.U.tap(game, "right") L.U.tap(game, "a")
      else
        L.U.tap(game, "a")
      end
      return false
    end, 2500)
    settle(game)
  end
  Sprites.setting:setValue("native", game)
  Pipelines.setLevel("voxel", 0)
  L.pass("Black/White sprites on the map: before and after for %d pairs", #pairs_)
end
