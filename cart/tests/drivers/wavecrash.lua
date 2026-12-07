-- Wave Crash, the cart's first move of its own (cart/runtime/NewMoves.lua,
-- docs/dev/learnset-audit-plan.md, PR 1).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/wavecrash.lua
--
-- 1. The move is in the game's data with the cart's record (Water,
--    physical, 120, recoil), and in the moves registry the battle reads.
-- 2. Its animation is the cart's script (Play.COMPOSED.WAVE_CRASH), it
--    plays from both sides to its end, and pictures are kept.
-- 3. A turn of it in a wild battle: the foe loses HP, the user takes a
--    third of that back (Rules.THIRD_RECOIL), and the turn ends.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

local SHOTS = {}
for f = 20, 140, 6 do SHOTS[f] = true end

return function(game)
  L.open("wavecrash")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world

  -- 1. The data.
  local def = data.moves and data.moves.WAVE_CRASH
  L.check(def ~= nil, "Wave Crash is in the game's moves")
  if def then
    L.say("WAVE_CRASH: name=%s type=%s power=%s acc=%s pp=%s effect=%s category=%s", tostring(def.name),
      tostring(def.type), tostring(def.power), tostring(def.accuracy), tostring(def.pp), tostring(def.effect),
      tostring(def.category))
    L.check(def.type == "WATER" and def.power == 120 and def.effect == "EFFECT_RECOIL_HIT",
      "Water, 120 power, recoil")
  end

  -- 2. The animation.
  local Play = runtimeModule("battle.anims.Play")
  L.check(Play and Play.keyFor("WAVE_CRASH") == Play.composedKey("WAVE_CRASH"),
    "Wave Crash plays the cart's script (%s)", tostring(Play and Play.keyFor("WAVE_CRASH")))
  local failures = {}
  local original = Play.log
  local say = original and original.say
  Play.log = { say = function(fmt, ...)
    failures[#failures + 1] = tostring(fmt):format(...)
    if say then say(fmt, ...) end
  end }

  local lead = Mon.new(data, "BLASTOISE", 50)
  lead.moves = { { id = "WAVE_CRASH", pp = 10, maxPp = 10 } }
  save.party = { lead }
  local foe = Mon.new(data, "SNORLAX", 60, { wild = true })
  foe.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  -- No held items: a wild Snorlax's Leftovers would heal after the hit.
  lead.item, foe.item = nil, nil
  L.check(world:startBattle({ wild = foe }), "a wild battle starts")
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle then screen = top return true end
  end, 600)
  for _ = 1, 600 do
    if screen.phase == "menu" then break end
    L.U.tap(game, "a") L.U.wait(2)
  end
  L.check(screen.phase == "menu", "the battle menu")

  for _, side in ipairs({ "player", "enemy" }) do
    L.check(screen:animForMove("WAVE_CRASH", side, 0), "the animation starts (%s)", side)
    local runner, frames = screen.anim, 0
    L.check(runner and runner.cartPolished and runner.data == Play.data, "on Polished's data (%s)", side)
    while runner and screen.anim == runner and frames < 1500 do
      L.U.wait(1)
      frames = frames + 1
      if side == "player" and SHOTS[frames] then
        L.U.still(game, ("%s/wavecrash-%03d.png"):format(L.out, frames))
      end
    end
    screen.pendingAfterAnim = nil
    while screen.anim do L.U.wait(1) end
    L.say("WAVE_CRASH/%s: %d frames", side, frames)
    L.check(frames > 30 and frames < 1500, "it plays and ends (%s, %d frames)", side, frames)
  end

  -- 3. A turn.
  local user, target = screen.battle.player, screen.battle.enemy
  user.item, target.item = nil, nil
  local userHp, foeHp = user.hp, target.hp
  screen:submit({ kind = "move", move = "WAVE_CRASH", index = 1 })
  for frame = 1, 3000 do
    if screen.phase == "menu" or screen.battle.over then break end
    if frame % 6 == 0 then L.U.tap(game, "a") end
    L.U.wait(1)
  end
  local dealt, taken = foeHp - target.hp, userHp - user.hp
  L.say("the turn: the foe lost %d HP, the user %d", dealt, taken)
  L.check(dealt > 0, "Wave Crash hits")
  L.check(taken == math.max(1, math.floor(dealt / 3)), "the user takes a third back (%d of %d)", taken, dealt)
  L.check(#failures == 0, "no animation failed (%s)", table.concat(failures, " | "))
  Play.log = original
  L.pass("wavecrash")
end
