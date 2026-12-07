-- Walking around New Bark (docs/dev/phase2-plan.md, PR 4).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/walk.lua
--
-- From the bedroom: down the stairs, out the front door, around the town,
-- into Elm's lab and back, out to Route 29 by land and to Route 27 by water,
-- and the town sign read with A.  Every step goes through the engine's own
-- movement, collision, warp and connection code; only the stand-ins below
-- are set by hand.
--
-- Stand-ins: the scene scripts and coord events of the house, the town and
-- the lab are Polished's opening (Mom's Pokegear, Lyra at the lab door, the
-- neighbour at the town's west exit), which talk.lua plays; this driver puts
-- those maps past them (`mapScenes`) to walk freely, and gives the player
-- SURF's state by hand for the Route 27 crossing.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local where, settle, walk, at = W.where, W.settle, W.walk, W.at
local goTo, refused, through = W.goTo, W.refused, W.through

local function quietScenes(world)
  -- Past the opening's coord events and scene scripts (see the header).
  for _, id in ipairs({ "PLAYERS_HOUSE_1F", "NEW_BARK_TOWN", "ELMS_LAB" }) do
    world.mapScenes[id] = 99
  end
end

return function(game)
  L.open("walk")
  L.U.wait(5)
  local world = game.world
  L.check(world and world.map, "a world is up")
  quietScenes(world)
  settle(world)
  at(world, "PLAYERS_HOUSE_2F", 3, 3, "the bedroom")

  -- The bedroom: the table's cells (4,4)-(5,4) are solid, the stairs at (7,0)
  -- go down.
  walk(game, "right", 1)
  refused(game, "down", "the bedroom table")
  goTo(game, 7, 1)
  through(game, "up", 2)
  at(world, "PLAYERS_HOUSE_1F", nil, nil, "down the stairs to the floor below")
  L.say("1F arrival at (%d,%d)", select(2, where(world)), select(3, where(world)))
  quietScenes(world)
  L.U.wait(20)
  L.U.shot(game, L.out .. "/walk-1f.png")

  -- The floor below: the dining table (7,3)-(8,4) is solid; the door mat
  -- (8,7)-(9,7) goes out.
  goTo(game, 6, 3)
  refused(game, "right", "the dining table")
  goTo(game, 9, 6)
  through(game, "down", 3)
  at(world, "NEW_BARK_TOWN", nil, nil, "out of the front door into the town")
  L.say("town arrival at (%d,%d)", select(2, where(world)), select(3, where(world)))
  quietScenes(world)
  L.U.wait(20)
  L.U.shot(game, L.out .. "/walk-town.png")

  -- The town sign at (8,8): solid, and A from (8,9) facing up reads it.
  goTo(game, 8, 9)
  refused(game, "up", "the town sign")
  L.U.tap(game, "a")
  L.U.wait(60)
  L.check(world.textbox ~= nil, "A on the sign opens a text box")
  L.U.shot(game, L.out .. "/walk-sign.png")
  for _ = 1, 20 do
    if world.textbox == nil then break end
    L.U.tap(game, "a")
    L.U.wait(10)
  end
  L.check(world.textbox == nil, "and it closes")

  -- Elm's lab: the door is (6,3), entered from (6,4); its mat is (4,11)-(5,11).
  goTo(game, 6, 4)
  through(game, "up", 2)
  at(world, "ELMS_LAB", nil, nil, "in through the lab's door")
  quietScenes(world)
  L.U.wait(20)
  L.U.shot(game, L.out .. "/walk-lab.png")
  through(game, "down", 2)
  at(world, "NEW_BARK_TOWN", nil, nil, "and back out of the lab")

  -- Route 29 by land.  The road is rows 8-9; at (0,12) the town goes on but
  -- Route 29's edge is a wall, and the step is refused, as on the cartridge.
  goTo(game, 0, 12)
  refused(game, "left", "Route 29's wall beside the road")
  goTo(game, 1, 9)
  L.U.shot(game, L.out .. "/walk-west-edge.png")
  through(game, "left", 2)
  at(world, "ROUTE_29", nil, nil, "west of the town is Route 29")
  L.say("Route 29 arrival at (%d,%d)", select(2, where(world)), select(3, where(world)))
  through(game, "right", 2)
  at(world, "NEW_BARK_TOWN", 0, 9, "and back east into the town")

  -- Route 27 by water, from the shore east of the town.
  goTo(game, 17, 7)
  world:applyPlayerState("surf")
  L.U.wait(5)
  local surfDef = world.player and world.player.spriteDef
  L.check(surfDef and surfDef.id == "SPRITE_CHRIS_SURF",
    "surfing, Chris rides SPRITE_CHRIS_SURF (%s)", tostring(surfDef and surfDef.id))
  through(game, "right", 6)
  at(world, "ROUTE_27", nil, nil, "east across the water is Route 27")
  L.say("Route 27 arrival at (%d,%d)", select(2, where(world)), select(3, where(world)))
  L.U.wait(20)
  L.U.shot(game, L.out .. "/walk-route27.png")
  through(game, "left", 2)
  at(world, "NEW_BARK_TOWN", nil, nil, "and back west into the town")

  L.pass("New Bark walks: stairs, doors, walls, the sign, Route 29 and Route 27")
end
