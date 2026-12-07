-- Phase 23, PR 5: battles in 3D (docs/dev/phase23-plan.md).
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelbattle.lua
--
-- With Gmarc's Gen 2 Voxel Mod installed: a wild battle in New Bark Town with the
-- 3D mode on, staged on the map by the mod.  Polished's HUDs inside the mod's
-- glass panels (the player's name, gender and star not cut), the move info
-- box beside the move list, the player's Pokemon from behind with 3D BACK PIC
-- on and from the front with it off; shots of each.  Without the mod it
-- passes at once.  The battle HUD plan's cards (ui/BattleCards.lua) with
-- BATTLE HUD 3D, a message under them, and the mod's own HUD with CLASSIC.
-- SELECT's item on a chip left of the Bag button (a Potion, then a Hyper
-- Potion); VOXEL_WINDOW=1024x768 for the narrow window's two lines.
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
  L.open("voxelbattle")
  L.game = game
  L.U.wait(10)
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then
    return L.pass("no voxel mod (%s): no battle in 3D", tostring(Voxel.state.reason))
  end
  local V = Voxel.state.exports.lib
  -- VOXEL_WINDOW=1280x720 shoots the battle in another window size.
  local ww, wh = (os.getenv("VOXEL_WINDOW") or ""):match("^(%d+)x(%d+)$")
  if ww then
    love.window.setMode(tonumber(ww), tonumber(wh), { resizable = true })
    if love.resize then love.resize(tonumber(ww), tonumber(wh)) end
    L.U.wait(5)
  end
  local GoldBattle = V.require("GoldBattle")
  local Pipelines = require("src.render.Pipelines")
  Pipelines.setLevel("voxel", 1)
  local world = game.world
  world.mapScenes.ELMS_LAB, world.mapScenes.PLAYERS_HOUSE_1F, world.mapScenes.NEW_BARK_TOWN = 6, 1, 1
  -- VOXEL_BATTLE_AT=MAP,x,y puts the battle elsewhere.
  local at = {}
  for part in (os.getenv("VOXEL_BATTLE_AT") or "NEW_BARK_TOWN,10,10"):gmatch("[^,]+") do at[#at + 1] = part end
  world:warpToMapId(at[1], tonumber(at[2]), tonumber(at[3]), "left")
  settle(game)
  world = game.world
  L.check(world.map.id == at[1], "on %s (%s)", at[1], tostring(world.map.id))

  local data, save = game.data, game.save
  local lead = Mon.new(data, "QUILAVA", 30)
  lead.moves = {
    { id = "TACKLE", pp = 35, maxPp = 35 },
    { id = "SWIFT", pp = 20, maxPp = 20 },
    { id = "SMOKESCREEN", pp = 20, maxPp = 20 },
    { id = "FLAME_WHEEL", pp = 25, maxPp = 25 },
  }
  lead.item, lead.shiny, lead.gender, lead.status = nil, true, "male", "burn"
  lead.nickname = "QUILAVA"
  save.party = { lead }
  local wild = Mon.new(data, "SENTRET", 5, { wild = true })
  wild.moves = { { id = "SCRATCH", pp = 35, maxPp = 35 } }
  wild.item, wild.gender = nil, "female"
  save.pokedex = save.pokedex or {}
  save.pokedex.caught = save.pokedex.caught or {}
  save.pokedex.caught[wild.species] = true
  -- SELECT's item (docs/dev/quick-item-hint-plan.md): the chip left of Bag.
  local QuickItem = cartModule(game, "battle.QuickItem")
  save.inventory = save.inventory or {}
  save.inventory.POTION = 3
  save[QuickItem.KEY] = "POTION"
  L.say("stand-in: three Potions, the last item used")

  L.check(game.world:startBattle({ wild = wild }), "a wild battle starts")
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
  local Options = cartModule(game, "Options")
  local back = Options.get and Options.get(save, "voxelBackPic")
  L.say("3D BACK PIC is %s", tostring(back))
  -- The battle HUD plan, PR 1: the cart's cards in place of the mod's glass.
  local Cards = cartModule(game, "ui.BattleCards")
  L.check(Options.get(save, "battleHud") == "3d", "BATTLE HUD is 3D by default")
  L.check(V.require("GoldBattleHud").cartCards == true, "the mod's HUD draw is the cart's")
  L.check(Cards.state.hud ~= nil and not Cards.state.failed, "the cards draw (no fall back)")
  L.U.shot(game, L.out .. "/voxelbattle-menu.png")
  local hint = Cards.quickHint(screen)
  L.check(hint and hint.count == 3, "SELECT's chip: %s x%s", tostring(hint and hint.name),
    tostring(hint and hint.count))
  -- A long name and a two-digit count (two lines on a narrow window).
  save.inventory.HYPER_POTION = 12
  save[QuickItem.KEY] = "HYPER_POTION"
  L.U.wait(4)
  L.U.shot(game, L.out .. "/voxelbattle-menu-long.png")
  save[QuickItem.KEY] = "POTION"

  L.U.tap(game, "a")
  L.waitFor("the move list", function() return screen.phase == "moves" end, 120)
  L.U.wait(10)
  L.U.shot(game, L.out .. "/voxelbattle-moves.png")
  L.U.tap(game, "down")
  L.U.wait(8)
  L.U.shot(game, L.out .. "/voxelbattle-moves-swift.png")
  -- PR 2: the move list is the cart's, with EFFECTIVENESS's marks on it.
  local effective = Options.get(save, "effectiveness")
  Options.set(save, "effectiveness", true)
  L.U.wait(6)
  L.U.shot(game, L.out .. "/voxelbattle-moves-effectiveness.png")
  Options.set(save, "effectiveness", effective)
  L.check(not Cards.state.failed, "the move list draws (no fall back)")
  L.U.tap(game, "b")
  L.waitFor("the menu again", function() return screen.phase == "menu" end, 120)

  -- CLASSIC: the mod's own HUD again.
  Options.set(save, "battleHud", "classic")
  L.U.wait(10)
  L.U.shot(game, L.out .. "/voxelbattle-classic.png")
  Options.set(save, "battleHud", "3d")

  if Options.set then
    Options.set(save, "voxelBackPic", not back)
    L.U.wait(10)
    L.U.shot(game, L.out .. "/voxelbattle-other-side.png")
    Options.set(save, "voxelBackPic", back)
  end

  -- A message: Smokescreen, the box centred under the cards.
  L.U.tap(game, "a")
  L.waitFor("the move list again", function() return screen.phase == "moves" end, 120)
  L.U.tap(game, "down") L.U.wait(4) L.U.tap(game, "down") L.U.wait(4)
  L.U.tap(game, "a")
  local shotMessage = false
  L.waitFor("a message", function()
    if screen.phase ~= "moves" and screen.phase ~= "menu" and screen.message and screen.message ~= "" then
      L.U.wait(20)
      L.U.shot(game, L.out .. "/voxelbattle-message.png")
      shotMessage = true
      return true
    end
    return false
  end, 600)
  L.check(shotMessage, "a message shot")
  L.check(not Cards.state.failed, "no fall back in the turn")

  -- Run away, and the map is 3D again.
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
  L.check(Pipelines.level("voxel") == 1, "still in 3D after the battle")
  Pipelines.setLevel("voxel", 0)
  L.pass("a wild battle in 3D: the menu, the move list, both sides of the player's Pokemon")
end
