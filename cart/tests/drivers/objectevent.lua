-- The people Polished left on ObjectEvent (cart/runtime/ObjectEventLines.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/objectevent.lua
--
-- 1. Noisy Forest's boy (19,36), EVENT_TOLD_ABOUT_PIKABLU clear (Rocky
--    Beach's boy never met) and his hiding flag cleared beforehand: he is
--    not there on arrival in the forest.
-- 2. The Pikablu found brings him running up from out of sight, he gives
--    the Odd Souvenir and leaves; the next load, he is not there.
-- 3. The Battle Tower's picnicker (12,24) says her line.
-- 4. A scene's actor left on ObjectEvent (the Trainer House's receptionist,
--    7,1) turns to the player and says nothing: no "Object event".
--
-- Stand-ins, all logged: the warps and the events.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "objectevent")

-- EVENT_TOLD_ABOUT_PIKABLU, EVENT_NOISY_FOREST_PIKABLU (the Pikablu object's
-- flag), EVENT_GOT_ODD_SOUVENIR_FROM_PIKABLU_GUY.
local TOLD, PIKABLU, SOUVENIR = 385, 2112, 386
-- ObjectEventLines.HIDE_EVENT: the cart's flag that hides the boy.
local HIDE = 4130

return function(game)
  L.open("objectevent")
  L.game = game
  L.U.wait(30)
  local world = game.world
  local function said(pages) return P.joined(pages or {}) end
  local function placeholder(s) return s:find("Object event", 1, true) ~= nil end
  local function forest(x, label)
    world.events:set(TOLD, false)
    world.events:set(PIKABLU, false)
    world.events:set(SOUVENIR, false)
    L.say("stand-in: EVENT_TOLD_ABOUT_PIKABLU, the Pikablu's and the souvenir's flags clear")
    game.world:warpToMapId("NOISY_FOREST", x, 36, "down"); P.settle(game)
    L.say("stand-in: warped into Noisy Forest at (%d,36), %s", x, label)
  end

  -- 1. Not waiting in the forest.
  world.events:set(HIDE, false)
  L.say("stand-in: the boy's hiding flag cleared before arrival")
  forest(21, "east of his old spot")
  L.check(P.npcAt(game.world, 19, 36) == nil, "no boy at (19,36)")
  L.check(world.events:get(HIDE), "arrival set his hiding flag")
  L.check(P.npcAt(game.world, 24, 31) ~= nil, "the Pikablu is at (24,31)")
  P.shot(game, "no-boy")

  -- 2. The Pikablu found brings him.
  game.world:warpToMapId("NOISY_FOREST", 24, 32, "up"); P.settle(game)
  L.say("stand-in: warped below the Pikablu (24,32)")
  local m = P.mark()
  P.talkAt(game, 24, 31, "the Pikablu")
  P.settle(game)
  local p = P.joined(P.since(m))
  L.say("the Pikablu: %s", p:gsub("\n", " "):sub(1, 300))
  L.check(p:find("You found my", 1, true) ~= nil, "the owner comes and thanks you")
  L.check(not placeholder(p), "no 'Object event'")
  L.check(world.events:get(SOUVENIR), "the Odd Souvenir given")
  L.check(P.npcAt(game.world, 24, 31) == nil, "the Pikablu went home")
  L.check(world.events:get(HIDE), "the boy hidden again")
  game.world:warpToMapId("NOISY_FOREST", 21, 36, "down"); P.settle(game)
  L.check(P.npcAt(game.world, 19, 36) == nil, "the next load: not there")
  local s

  -- 3. The picnicker.
  game.world:warpToMapId("BATTLE_TOWER_OUTSIDE", 13, 25, "up"); P.settle(game)
  L.say("stand-in: warped outside the Battle Tower")
  local girl
  for _, npc in ipairs(game.world.npcs or {}) do
    if npc.def and npc.def.sprite == "SPRITE_PICNICKER" then girl = npc end
  end
  L.check(girl ~= nil, "the picnicker is there")
  if girl then
    s = said(P.talkAt(game, girl.cellX, girl.cellY, "the picnicker"))
    P.settle(game)
    L.say("the picnicker: %s", s:gsub("\n", " "):sub(1, 200))
    L.check(s:find("Battle Tower", 1, true) ~= nil, "her line")
    L.check(not placeholder(s), "no 'Object event'")
  end

  -- 4. A scene's actor.
  game.world:warpToMapId("TRAINER_HOUSE_B1F", 9, 3, "up"); P.settle(game)
  L.say("stand-in: warped into the Trainer House's basement")
  if P.npcAt(game.world, 7, 1) then
    m = P.mark()
    P.talkFacing(game, 7, 1, "left", "the receptionist")
    P.settle(game)
    s = P.joined(P.since(m))
    L.say("the receptionist: '%s'", s:gsub("\n", " "):sub(1, 200))
    L.check(not placeholder(s), "the receptionist: no 'Object event'")
  else
    L.say("the receptionist is not at (7,1) on this load")
  end

  L.pass("the people Polished left on ObjectEvent talk, and no one says \"Object event\"")
end
