-- Azalea Gym's Spinarak carts on Polished 3.3.0 (HalfSteps.lua): the player
-- steps on, both ride half a cell off the grid, and get off on the far side.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/spinarak.lua
--
-- Each of the three carts by the entrance is ridden up and back down: the
-- cart ends right behind the player, nobody is left off the grid, and the
-- ride down ends where the ride up began.
--
-- Stand-in: the warp to each cart.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)

local CARTS = { { 2, 18 }, { 6, 18 }, { 11, 18 } }

local function cartAt(world, x, y)
  for _, npc in ipairs(world.npcs or {}) do
    if npc.cellX == x and npc.cellY == y then return npc end
  end
end

-- Talks to the cart in front and rides it to the end; returns the most
-- pixels off the grid seen, and whether the two ever parted.
local function ride(game, cart, shot)
  local world, player = game.world, game.world.player
  L.U.tap(game, "a")
  local most, parted, shotDone = 0, false, false
  L.waitFor("the ride to start", function() return player.cartRiding end, 300)
  L.waitFor("the ride to end", function()
    most = math.max(most, math.abs(player.spriteYOffset or 0))
    if player.cartRiding then
      parted = parted or player.px ~= cart.px or player.py ~= cart.py
        or (player.spriteYOffset or 0) ~= (cart.spriteYOffset or 0)
      if shot and not shotDone and player.cartHalfY and player.moving then
        shotDone = true
        L.U.shot(game, L.out .. "/spinarak-" .. shot .. ".png")
      end
    end
    return not player.cartRiding and not world:busy()
  end, 3000)
  return most, parted
end

local function place(player) return ("%d,%d"):format(player.cellX, player.cellY) end

return function(game)
  L.open("spinarak")
  L.U.wait(30)
  L.start(game, "spinarak", { party = 1 })
  game.save.repelSteps = 99999
  for i, at in ipairs(CARTS) do
    game.world:setMap("AZALEA_GYM", at[1], at[2] + 1, "up")
    W.settle(game.world)
    local player, cart = game.world.player, cartAt(game.world, at[1], at[2])
    L.check(cart ~= nil, "cart %d waits at (%d,%d)", i, at[1], at[2])
    L.U.shot(game, L.out .. "/spinarak-start" .. i .. ".png")
    local from = place(player)
    local most, parted = ride(game, cart, "cart" .. i)
    L.say("cart %d: %s to %s, the cart at %s", i, from, place(player), place(cart))
    L.check(most == 8, "cart %d rode half a cell off the grid (%d px)", i, most)
    L.check(not parted, "the player and the cart stayed together")
    L.check(player.spriteYOffset == 0 and cart.spriteYOffset == 0, "both back on the grid")
    L.check(cart.cellX == player.cellX and cart.cellY == player.cellY + 1, "the cart right behind")
    player.fixedFacing = nil
    player.facing = "down"
    ride(game, cart)
    L.check(place(player) == from, "and down again to %s (%s)", from, place(player))
  end
  L.pass("the Spinarak carts run")
end
