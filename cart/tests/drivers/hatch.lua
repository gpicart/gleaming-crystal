-- An egg hatching on the moment screens' stage and its newborn's card
-- (docs/dev/moment-screens-plan.md, PR 2).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/hatch.lua
--
-- A Togepi egg with one of its egg moves, ready to hatch, through the
-- world's own HatchEggs: "Huh?", the wobbles on the green stage, the
-- shell, the newborn's card (nature, ability, moves, "Egg moves: 1"), then
-- the world's "came out of its egg" and the nickname question (No).
-- Captures go to SHOT_DIR.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local EggHatchAnim = require("src.ui.gen2.EggHatchAnim")

local function shot(game, label) L.U.shot(game, L.out .. "/hatch-" .. label .. ".png") end

local function settle(game)
  L.waitFor("the world to settle", function()
    local w = game.world
    return game.phase == "play" and w and w.map and not game.stack:top() and not w:busy()
      and not (w.player and w.player.moving)
  end, 1200)
  L.U.wait(10)
end

-- Through the hatch: shots of the stage and the card, A to close it, then
-- the world's lines and No to the nickname.
local function run(game)
  local anim, card, shots, closed = nil, nil, 0, false
  for i = 1, 4000 do
    local top = game.stack:top()
    if top and getmetatable(top) == EggHatchAnim then
      anim = top
      if top.cartCardView then
        if not card then
          card = top.cartCardView
          L.U.wait(4)
          shot(game, "3-card")
        end
        L.U.tap(game, "a")
        L.U.wait(4)
      elseif i % 120 == 0 and shots < 2 then
        shots = shots + 1
        shot(game, shots .. "-stage")
      end
    elseif anim and card then
      closed = true
      -- The world's lines and the nickname question: A, then No.
      if game.world.choicebox or (top and top.choice) then L.U.tap(game, "b") else L.U.tap(game, "a") end
    elseif not anim then
      L.U.tap(game, "a")
    end
    if closed and not game.stack:top() and not game.world:busy() then break end
    L.U.wait(2)
  end
  return anim, card, closed
end

return function(game)
  L.open("hatch")
  L.game = game
  L.U.wait(30)
  settle(game)
  local data = game.data
  game.world:warpToMapId("ROUTE_34", 10, 14, "down")
  settle(game)

  local egg = Mon.new(data, "TOGEPI", 1)
  local eggMove = (data.pokemon.TOGEPI.eggMoves or {})[1]
  L.check(eggMove ~= nil, "Togepi has egg moves (%s)", tostring(eggMove))
  if eggMove then Mon.learnMove(egg, eggMove, data) end
  egg.isEgg, egg.eggSteps = true, 0
  egg.caught = { time = 2, level = 1, location = 0, ball = "POKE_BALL" }
  game.save.party = { Mon.new(data, "QUILAVA", 30), egg }
  game.world:hatchEggs()

  local anim, card, closed = run(game)
  L.check(anim ~= nil, "the hatch screen ran")

  L.check(card ~= nil, "the newborn's card")
  if card then
    L.say("the card: %s, %s nature (+%s -%s), %s, moves %s, egg moves %d, place %s", tostring(card.name),
      tostring(card.natureName), tostring(card.natureUp), tostring(card.natureDown), tostring(card.ability),
      table.concat(card.moves or {}, ", "), card.eggMoves or 0, tostring(card.place))
    L.check((card.eggMoves or 0) >= 1, "the egg move counted")
    L.check(card.natureName ~= nil and card.ability ~= nil, "a nature and an ability")
  end
  L.check(closed, "the world went on after the card")
  local hatched = game.save.party[2]
  L.check(hatched and not hatched.isEgg and hatched.species == "TOGEPI", "Togepi in the party")
  L.pass("an egg hatching: the stage and the newborn's card")
end
