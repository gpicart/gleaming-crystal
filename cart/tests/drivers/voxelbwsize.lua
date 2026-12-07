-- Playtest (2026-12-07): with BLACK/WHITE sprites Lugia stood tiny next to
-- a Vaporeon: the mod fits every frame in the 56-pixel box, so the biggest
-- art shrank the most (compat/VoxelBattle.lua, TRUE_SIZE).
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelbwsize.lua
--
-- Needs Gmarc's Gen 2 Voxel Mod and an imported Black/White sprite pack
-- (gen1recomp Extras, IMPORTERS) in the LOVE identity the driver runs in;
-- without either it passes at once.  A wild battle in New Bark Town with
-- BTL SPRITES on BLACK/WHITE for each pair of VOXEL_SPRITE_PAIRS (the
-- player's Pokemon and the foe, default Vaporeon against Lugia): a shot
-- for each of VOXEL_BW_VARIANTS ("before" the mod's fit-the-box scale, a
-- number fits by that height, "real" the frames' own size; default
-- "before,56").  VOXEL_BW_ARENA=flatB stages it on the mod's platforms,
-- VOXEL_BW_ZOOM adds the shots again with the battle camera zoomed.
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
  L.open("voxelbwsize")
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
  L.check(Sprites.cartSharp == true, "the cart's Black/White frames are installed")
  local ww, wh = (os.getenv("VOXEL_WINDOW") or "1280x960"):match("^(%d+)x(%d+)$")
  love.window.setMode(tonumber(ww), tonumber(wh), { resizable = true })
  if love.resize then love.resize(tonumber(ww), tonumber(wh)) end
  L.U.wait(5)
  local GoldBattle = V.require("GoldBattle")
  -- VOXEL_BW_ARENA=flatB stages the fight on the mod's platforms, clear of trees.
  if os.getenv("VOXEL_BW_ARENA") then GoldBattle.setting:setValue(os.getenv("VOXEL_BW_ARENA"), game) end
  local Pipelines = require("src.render.Pipelines")
  Pipelines.setLevel("voxel", 1)
  Sprites.setting:setValue("gen5_bw", game)
  L.check(Sprites.setting:get() == "gen5_bw", "BTL SPRITES is BLACK/WHITE")
  local Options = cartModule(game, "Options")
  local data, save = game.data, game.save
  if Options.set then Options.set(save, "voxelBackPic", false) end
  local world = game.world
  world.mapScenes.ELMS_LAB, world.mapScenes.PLAYERS_HOUSE_1F, world.mapScenes.NEW_BARK_TOWN = 6, 1, 1
  world:warpToMapId(os.getenv("VOXEL_BW_MAP") or "NEW_BARK_TOWN", tonumber(os.getenv("VOXEL_BW_X") or "10"), tonumber(os.getenv("VOXEL_BW_Y") or "10"), "left")
  settle(game)

  local pairs_ = {}
  for pair in (os.getenv("VOXEL_SPRITE_PAIRS") or "VAPOREON:LUGIA"):gmatch("[^,]+") do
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
    L.U.wait(tonumber(os.getenv("VOXEL_BW_WAIT") or "30"))
    L.check(GoldBattle.active() == screen, "the mod stages the battle on the map")
    local name = (pair[1] .. "-" .. pair[2]):lower()
    -- L.U.wait can step without drawing; a shot draws a frame first.
    local CamControl = V.require("CamControl")
    local variants = {}
    for v in (os.getenv("VOXEL_BW_VARIANTS") or "before,56"):gmatch("[^,]+") do variants[#variants + 1] = v end
    for zi, zoom in ipairs({ 0, tonumber(os.getenv("VOXEL_BW_ZOOM") or "0") }) do
      if zi == 1 or zoom ~= 0 then
        if zoom ~= 0 then CamControl.zoomBy(zoom) L.U.wait(60) end
        for _, v in ipairs(variants) do
          VB.TRUE_SIZE = v ~= "before"
          -- "before": the mod's fit; a number: that height; "real": own size.
          VB.TRUE_HEIGHT = tonumber(v)
          L.U.shot(game, L.out .. "/voxelbwsize-" .. name .. "-z" .. zoom .. "-" .. v .. ".png")
          L.say("%s zoom %d %s: foe anchor %s", name, zoom, v,
            VB.trueAnchor.enemy and table.concat(VB.trueAnchor.enemy, ",") or "-")
          if v == "before" then
            L.check(VB.trueAnchor.enemy == nil, "off: the foe's side is not moved")
          else
            L.check(VB.trueAnchor.enemy ~= nil, "on: the foe's side stands on the moved anchor")
          end
        end
      end
    end
    VB.TRUE_SIZE, VB.TRUE_HEIGHT = true, 56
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
  L.pass("Black/White sprites at their own size: before and after for %d pairs", #pairs_)
end
