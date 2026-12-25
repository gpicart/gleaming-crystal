-- The four players' running and fishing sheets, and fishing again (Polished
-- 3.3.0; PlayerSheets.lua, Fishing.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/playersheets.lua
--
-- Each player runs with B held (the running sheet) and stands again (the
-- walking one); casts from the bank and from the water; and a cast without a
-- bite asks "Keep fishing?": Yes casts again, No puts the rod away.
--
-- Stand-ins: the warps, the player's row, the surfing state, the casts'
-- outcome.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local Permissions = require("src.world.gen2.Permissions")
local Players

local function shot(game, name) L.U.shot(game, ("%s/playersheets-%s.png"):format(L.out, name)) end

local function wear(game, key)
  local world = game.world
  game.save.player.gender = key
  world.playerState = "normal"
  world.player:setSprite(world.sprites[Players.sprite(key, "normal")])
  world:applySpritePalette(world.player)
end

local function run(game, key)
  local world = game.world
  world:setMap("ROUTE_29", 50, 8, "left")
  W.settle(world)
  wear(game, key)
  game.input.state.b = true
  L.U.hold(game, "left", 12)
  local ran = world.player.spriteDef
  shot(game, key .. "-run")
  game.input.state.b = false
  W.settle(world)
  L.U.wait(4)
  L.check(ran == world.sprites[Players.sprite(key, "run")], "%s runs on the running sheet", key)
  L.check(world.player.spriteDef == world.sprites[Players.sprite(key, "normal")], "and stands on the walking one")
end

-- Whether a cell is open water, with water on every side.
local function openWater(world, x, y)
  for _, d in ipairs({ { 0, 0 }, { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } }) do
    if not Permissions.isWater(world:cellCollisionAcross(world.map, x + d[1], y + d[2])) then return false end
  end
  return true
end

-- A cell of the map next to water, and the water's side.
local function bank(world, dir, dx, dy, water)
  for y = 6, world.map.height * 2 - 7 do
    for x = 6, world.map.width * 2 - 7 do
      local ok = water and openWater(world, x, y) or (not water and world.map:isWalkableCell(x, y))
      ok = ok and not world:npcAt(x, y)
      if ok and Permissions.isWater(world:cellCollisionAcross(world.map, x + dx, y + dy)) then return x, y, dir end
    end
  end
end

local function fish(game, key, side, water)
  local world = game.world
  local x, y, facing = bank(world, side[1], side[2], side[3], water)
  if not x then return end
  world:setMap("ROUTE_32", x, y, facing)
  W.settle(world)
  wear(game, key)
  if water then
    world.playerState = "surf"
    world.player:setSprite(world.sprites[Players.sprite(key, "surf")])
    world:applySpritePalette(world.player)
  end
  world.player.facing = facing
  world:beginFishing("nibble")
  L.U.wait(6)
  shot(game, ("%s-%s-%s"):format(key, water and "surf" or "land", facing))
  world.fishing = nil
  world.player.fishing, world.player.fishingState = nil, nil
  world.playerState = "normal"
end

local function again(game)
  local world = game.world
  local x, y, facing = bank(world, "down", 0, 1)
  if not x then x, y, facing = bank(world, "right", 1, 0) end
  world:setMap("ROUTE_32", x, y, facing)
  W.settle(world)
  wear(game, "male")
  world.player.facing = facing
  local casts, roll = 0, world.rollFishing
  world.rollFishing = function(_, rod)
    casts = casts + 1
    L.check(rod == "GOOD_ROD", "cast %d with the same rod", casts)
    return "nibble"
  end
  world:beginFishing(world:rollFishing("GOOD_ROD"))
  local Fishing = require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime.Fishing")
  Fishing.state.rod = "GOOD_ROD"
  local function ask()
    L.waitFor("the question", function()
      if world.textbox and not world.choicebox then L.U.tap(game, "a") end
      return world.choicebox
    end, 900)
    L.U.wait(10)
  end
  ask()
  shot(game, "keep-fishing")
  L.U.tap(game, "a")
  L.waitFor("the second cast", function() return not world.choicebox end, 60)
  ask()
  L.check(casts == 2, "Yes casts again")
  L.U.tap(game, "b")
  L.waitFor("the rod away", function() return not world:busy() end, 300)
  L.check(casts == 2 and not world.player.fishing, "No puts it away")
  world.rollFishing = roll ~= getmetatable(world).__index.rollFishing and roll or nil
end

return function(game)
  L.open("playersheets")
  L.U.wait(30)
  L.start(game, "playersheets", { party = 1 })
  game.save.repelSteps = 99999
  Players = require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime.Players")
  for _, key in ipairs(Players.ORDER) do run(game, key) end
  game.world:setMap("ROUTE_32", 6, 10, "down")
  W.settle(game.world)
  for _, key in ipairs(Players.ORDER) do
    for _, side in ipairs({ { "down", 0, 1 }, { "right", 1, 0 }, { "left", -1, 0 }, { "up", 0, -1 } }) do
      fish(game, key, side)
      fish(game, key, side, true)
    end
  end
  again(game)
  L.pass("the players' sheets")
end
