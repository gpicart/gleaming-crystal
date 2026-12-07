-- Phase 22, PR 2: the fishing chain (docs/dev/phase22-plan.md,
-- cart/runtime/Fishing.lua and DexNavChain.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/fishchain.lua
--
-- On a bank of Route 32 with the Old Rod:
--   1. With no chain, 300 casts: the share of the Old Rod's second species.
--   2. A chain of ten of that species: 300 casts again, and the share is
--      well above the first (half the bites are made the chained species).
--   3. A hooked Pokemon of another species, run from: the chain stays.
--   4. One of the chained species, run from: the chain ends.
-- Stand-ins, all logged: the chain set by hand, the bite forced (the
-- group's bite chance), the lead a level 40 Totodile.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local Mon = require("src.battle.gen2.Mon")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local function warp(game, map, x, y, facing)
  game.world:warpToMapId(map, x, y, facing or "down")
  L.U.wait(30)
  for _ = 1, 5 do
    if not game.world.mapSetup then break end
    L.U.wait(60)
  end
  W.settle(game.world)
end

local function battleScreen(game)
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle then screen = top return true end
  end, 600)
  return screen
end

-- Runs from the battle on screen: RUN in the menu, then the lines.
local function runAway(game, screen)
  for _ = 1, 3000 do
    if game.stack:top() ~= screen then break end
    if screen.phase == "menu" then
      screen.menuIndex = 4
      L.U.tap(game, "a")
    else
      L.U.tap(game, "a")
    end
    L.U.wait(3)
  end
  L.check(game.stack:top() ~= screen, "the battle ended")
  L.U.wait(30)
  return screen.battle and screen.battle.outcome
end

return function(game)
  L.open("fishchain")
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  local Fishing = cartModule(game, "Fishing")
  local Chain = cartModule(game, "DexNavChain")
  save.inventory = save.inventory or {}
  save.inventory.NAV_BOOSTER = 1  -- the chain needs it (InfoUnlocks.lua)
  local lead = Mon.new(data, "TOTODILE", 40)
  lead.hp = lead.maxHp
  save.party = { lead }
  L.say("stand-in: a level 40 Totodile leads")

  warp(game, "ROUTE_32", 6, 10)
  local def = world.maps.ROUTE_32
  local group = Fishing.state.groups[def.fishGroup]
  L.check(group and group.old, "Route 32's fish group (%s)", tostring(def.fishGroup))
  local spot
  local P = require("src.world.gen2.Permissions")
  for y = 4, world.map.height * 2 - 5 do
    for x = 4, world.map.width * 2 - 5 do
      if not spot and world.map:isWalkableCell(x, y) and not world:npcAt(x, y) then
        for _, d in ipairs({ { 0, 1, "down" }, { 1, 0, "right" }, { -1, 0, "left" }, { 0, -1, "up" } }) do
          if not spot and P.isWater(world:cellCollisionAcross(world.map, x + d[1], y + d[2])) then
            spot = { x, y, d[3] }
          end
        end
      end
    end
  end
  L.check(spot ~= nil, "Route 32 has a bank")
  warp(game, "ROUTE_32", spot[1], spot[2], spot[3])
  world.player.facing = spot[3]

  -- The Old Rod's species, in order; the target is the last distinct one
  -- (the rarest row).
  local order, seen = {}, {}
  for _, row in ipairs(group.old) do
    if row.species and row.species ~= 0 and not seen[row.species] then
      seen[row.species] = true
      order[#order + 1] = row.species
    end
  end
  L.say("the Old Rod's list: %s", table.concat(order, " "))
  L.check(#order >= 2, "two species or more on the Old Rod")
  local target = order[#order]
  local other = order[1]

  local Encounter = require("src.battle.gen2.Encounter")
  local triggers = Encounter.triggers
  Encounter.triggers = function() return true end
  L.say("stand-in: every cast bites")
  local function share(n)
    local hits, bites = 0, 0
    for _ = 1, n do
      local outcome, wild = world:rollFishing("OLD_ROD")
      Fishing.state.hooked = nil
      if outcome == "battle" and wild then
        bites = bites + 1
        if wild.species == target then hits = hits + 1 end
      end
    end
    Fishing.state.fished = nil
    return hits, bites
  end

  -- 1. No chain.
  Chain.set(save, nil)
  local h1, b1 = share(300)
  L.say("no chain: %s %d of %d bites", target, h1, b1)
  -- 2. A chain of ten (50%).
  Chain.set(save, { species = target, count = 10, map = "ROUTE_32" })
  L.say("stand-in: a chain of ten %s on Route 32", target)
  local h2, b2 = share(300)
  L.say("chain of ten: %s %d of %d bites", target, h2, b2)
  L.check(b1 > 250 and b2 > 250, "the casts bite (%d, %d)", b1, b2)
  L.check(h2 / b2 >= 0.45 and h2 / b2 > h1 / b1 + 0.2,
    "the chain makes %s bite more often (%.2f against %.2f)", target, h2 / b2, h1 / b1)

  -- 3. Another species hooked and run from: the chain stays.
  local wild
  for _ = 1, 200 do
    local outcome, w = world:rollFishing("OLD_ROD")
    Fishing.state.hooked = nil
    if outcome == "battle" and w and w.species ~= target then wild = w break end
  end
  L.check(wild ~= nil, "a hooked %s", wild and wild.species or "mon of another species")
  wild.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  world:startBattle({ wild = wild })
  local outcome = runAway(game, battleScreen(game))
  local chain = Chain.get(game.save)
  L.check(outcome == "run", "got away (%s)", tostring(outcome))
  L.check(chain and chain.species == target and chain.count == 10,
    "running from a hooked %s keeps the chain (%s)", wild.species, chain and (chain.species .. " x" .. chain.count) or "none")

  -- 4. The chained species hooked and run from: the chain ends.
  wild = nil
  for _ = 1, 200 do
    local o, w = world:rollFishing("OLD_ROD")
    Fishing.state.hooked = nil
    if o == "battle" and w and w.species == target then wild = w break end
  end
  L.check(wild ~= nil, "a hooked %s", target)
  wild.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  world:startBattle({ wild = wild })
  outcome = runAway(game, battleScreen(game))
  L.check(outcome == "run" and Chain.get(game.save) == nil, "running from the chained %s ends it", target)
  Encounter.triggers = triggers
  L.say("other: %s", tostring(other))

  L.pass("the fishing chain: the chained species bites more often, running from another keeps the chain")
end
