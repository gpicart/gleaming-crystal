-- The weather icon and SELECT's item on the battle menu, apart.
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/weatherchip.lua
--
-- Rain on and Master Balls as SELECT's item: the battle menu shot in 2D
-- (classic box) and, with the voxel mod, in 3D with the cards.
-- WEATHER_WINDOW=1024x768 shoots another window size.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("weatherchip")
  L.game = game
  L.U.wait(10)
  local ww, wh = (os.getenv("WEATHER_WINDOW") or ""):match("^(%d+)x(%d+)$")
  if ww then
    love.window.setMode(tonumber(ww), tonumber(wh), { resizable = true })
    if love.resize then love.resize(tonumber(ww), tonumber(wh)) end
    L.U.wait(5)
  end
  local tag = ww and (ww .. "x" .. wh) or "default"
  local data, save = game.data, game.save
  local QuickItem = cartModule(game, "battle.QuickItem")
  local Pipelines = require("src.render.Pipelines")
  local lead = Mon.new(data, "VAPOREON", 50)
  lead.moves = { { id = "RAIN_DANCE", pp = 5, maxPp = 5 } }
  lead.item = nil
  save.party = { lead }
  save.inventory = save.inventory or {}
  save.inventory.MASTER_BALL = 26
  save[QuickItem.KEY] = "MASTER_BALL"
  L.say("stand-in: a Vaporeon, 26 Master Balls as the last item, rain on")

  local function shoot(label, species)
    local wild = Mon.new(data, species or "MOLTRES", 50, { wild = true })
    wild.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
    wild.item = nil
    L.check(game.world:startBattle({ wild = wild }), "a wild battle (%s)", label)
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
    for _, w in ipairs({ "rain", "sun", "sandstorm", "hail" }) do
      screen.battle.weather = w
      L.U.wait(20)
      L.U.shot(game, L.out .. "/weatherchip-" .. label .. "-" .. tag .. "-" .. w .. ".png")
    end
    -- The voxel mod's own HUD (BATTLE HUD CLASSIC).
    if label == "3d" then
      local Options = cartModule(game, "Options")
      local was = Options.get(save, "battleHud")
      Options.set(save, "battleHud", "classic")
      screen.battle.weather = "rain"
      L.U.wait(20)
      L.U.shot(game, L.out .. "/weatherchip-3d-classic-" .. tag .. "-rain.png")
      Options.set(save, "battleHud", was)
    end
    screen.battle.enemy.hp = 0
    for _ = 1, 800 do
      local inside = false
      for _, st in ipairs(game.stack.states or {}) do if st == screen then inside = true end end
      if not inside then break end
      L.U.tap(game, "a") L.U.wait(2)
    end
  end

  if Pipelines.setLevel then Pipelines.setLevel("voxel", 0) end
  shoot("2d")
  -- A ten-letter name: the icon a column further.
  shoot("2d-long", "FERALIGATR")
  local Voxel = cartModule(game, "compat.Voxel")
  if Voxel.state.api then
    Pipelines.setLevel("voxel", 1)
    L.U.wait(30)
    shoot("3d")
  else
    L.say("no voxel mod: 2D only")
  end
  L.pass("shots taken")
end
