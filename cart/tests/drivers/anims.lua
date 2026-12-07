-- Polished's move animations in the running game (docs/dev/
-- polished-anims-plan.md, PRs 2 to 4).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/anims.lua
--
-- 1. The cart loaded Polished's animation data and switched moves on.
-- 2. In a wild battle, every move switched on is played from both sides
--    the way a turn plays it (BattleState.animForMove): the runner is the
--    cart's Polished one, over Polished's scripts, and it ends; nothing is
--    logged as failing.  A few frames are kept as pictures.
-- 3. Every `ANIM_*` animation the battle asks for that Polished has plays
--    Polished's script (PR 5); one Polished lacks (ANIM_WOBBLE) keeps
--    Crystal's.
-- 4. A turn of Growl plays Polished's stat animation (ANIM_STAT_DOWN on the
--    foe) and not Crystal's after-anim.
-- 5. Dazzling Gleam (gpicart's playtest, 2026-11-18: it played no
--    animation; 2026-11-25: only flashes) plays the cart's script
--    (Play.COMPOSED: sparkles shot at the foe), with the whole background
--    (pics, HUD, text box) in its pink palette for a while (pictures kept).
-- 6. Bulldoze (gpicart's playtest, 2026-11-18: Polished's script showed
--    nearly nothing) plays Magnitude's script, rocks and all.
-- 7. A Great Ball and a Master Ball are thrown with Polished's throw: the
--    ball's own sheet and colours (pictures kept), and the capture ends.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

local PICTURES = { BUBBLE_BEAM = 20, DRAGON_PULSE = 30, PLAY_ROUGH = 25, TOXIC_SPIKES = 30, AQUA_JET = 30,
  DARK_PULSE = 20, ROOST = 40, AIR_SLASH = 25, BULLDOZE = 30, FACADE = 30, FLARE_BLITZ = 40, IRON_HEAD = 30,
  THUNDERBOLT = 30, EMBER = 20 }

-- The `ANIM_*` animations the battle asks for.
local function checkIds(play, Play)
  local ids = { "ANIM_PLAYER_DAMAGE", "ANIM_ENEMY_DAMAGE", "ANIM_MISS", "ANIM_BRN", "ANIM_PSN", "ANIM_SAP",
    "ANIM_SLP", "ANIM_PAR", "ANIM_FRZ", "ANIM_CONFUSED", "ANIM_IN_LOVE", "ANIM_HIT_CONFUSION",
    "ANIM_IN_SANDSTORM", "ANIM_IN_HAIL", "ANIM_UNDER_CURSE", "ANIM_STAT_UP", "ANIM_STAT_DOWN",
    "ANIM_SEND_OUT_MON", "ANIM_RETURN_MON" }
  local wrongIds = {}
  for _, id in ipairs(ids) do
    for _, side in ipairs({ "player", "enemy" }) do
      local runner, ended = play(id, side, side == "enemy" and id == "ANIM_STAT_UP" and 20 or nil)
      if not (runner and runner.cartPolished and runner.data == Play.data and ended) then
        wrongIds[#wrongIds + 1] = ("%s/%s"):format(id, side)
      end
    end
  end
  L.check(#wrongIds == 0, "the ANIM_* animations play Polished's script (%s)", table.concat(wrongIds, " "))
  local wobble = play("ANIM_WOBBLE", "player")
  L.check(wobble and not wobble.cartPolished, "an animation Polished lacks (ANIM_WOBBLE) keeps Crystal's")
  for _ = 1, 30 do L.U.wait(1) end
end

-- A turn of Growl: Polished's stat animation, not Crystal's after-anim.
local function growlTurn(game, screen)
  local seen, order = {}, {}
  screen:submit({ kind = "move", move = "GROWL", index = 1 })
  for frame = 1, 3000 do
    local anim = screen.anim
    if anim and anim.animId and seen[anim.animId] == nil then
      seen[anim.animId] = anim.cartPolished and true or false
      order[#order + 1] = anim.animId
      if anim.animId == "ANIM_STAT_DOWN" then L.U.still(game, ("%s/anims-growl-stat-down.png"):format(L.out)) end
    end
    if screen.phase == "menu" then break end
    if frame % 6 == 0 then L.U.tap(game, "a") end
    L.U.wait(1)
  end
  L.say("the Growl turn played: %s", table.concat(order, " "))
  L.check(seen.ANIM_STAT_DOWN == true, "Growl plays Polished's ANIM_STAT_DOWN")
  L.check(seen.ANIM_ENEMY_STAT_DOWN == nil and seen.ANIM_WOBBLE == nil, "and not Crystal's stat after-anim")
  L.check(screen.phase == "menu", "the turn ends")
end

-- Dazzling Gleam: the cart's script (a stream of sparkles to the foe), the
-- whole background tinted on the hit.
local GLEAM_SHOTS = { [16] = true, [50] = true, [62] = true, [74] = true, [86] = true, [96] = true }
local function dazzlingGleam(game, screen, Play)
  L.check(screen:animForMove("DAZZLINGLEAM", "player", 0), "Dazzling Gleam starts")
  local gleam, tinted, frames, shots = screen.anim, 0, 0, 0
  L.check(gleam and gleam.cartPolished and gleam.data == Play.data, "Dazzling Gleam plays a Polished-data script")
  while gleam and screen.anim == gleam and frames < 1500 do
    L.U.wait(1)
    frames = frames + 1
    if Play.wholeBgTint(screen.anim) then tinted = tinted + 1 end
    -- The ring, the stream on its way, the hit and the foe's ring.
    if GLEAM_SHOTS[frames] then
      shots = shots + 1
      L.U.still(game, ("%s/anims-dazzlinggleam-%03d.png"):format(L.out, frames))
    end
  end
  screen.pendingAfterAnim = nil
  while screen.anim do L.U.wait(1) end
  L.say("DAZZLINGLEAM: %d frames, %d with the whole background tinted", frames, tinted)
  L.check(tinted > 0 and frames < 1500, "with the whole background in its palette, and it ends")
  L.check(Play.wholeBgTint(screen.anim) == nil, "the tint ends with the animation")
end

-- One throw of `ball`; answers the throw's runner and whether the battle
-- went back to the menu or ended.
local function throwBall(game, screen, ball)
  game.save.inventory[ball] = 5
  screen:useItem(ball)
  local runner = screen.anim
  local frames = 0
  for frame = 1, 3000 do
    frames = frame
    if screen.anim == runner and (frame == 40 or frame == 120) then
      L.U.still(game, ("%s/anims-throw-%s-%d.png"):format(L.out, ball:lower(), frame))
    end
    if screen.phase == "menu" or (screen.battle and screen.battle.over and screen.anim == nil) then break end
    if frame % 6 == 0 and screen.anim == nil then L.U.tap(game, "a") end
    L.U.wait(1)
  end
  L.say("%s: %d frames", ball, frames)
  return runner
end

return function(game)
  L.open("anims")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local Play = runtimeModule("battle.anims.Play")
  L.check(Play and Play.data and Play.keys, "the cart's Polished animations are loaded")
  local moves = {}
  for move in pairs(Play.keys or {}) do moves[#moves + 1] = move end
  table.sort(moves)
  L.say("%d moves play Polished's animation", #moves)
  L.check(#moves >= 250, "the moves of this stage are switched on (%d)", #moves)
  L.check(Play.keyFor("BULLDOZE") ~= nil and Play.keyFor("BULLDOZE") == Play.keyFor("MAGNITUDE"),
    "Bulldoze plays Magnitude's script")

  local failures = {}
  local original = Play.log
  local say = original and original.say
  Play.log = { say = function(fmt, ...)
    failures[#failures + 1] = tostring(fmt):format(...)
    if say then say(fmt, ...) end
  end }

  local lead = Mon.new(data, "MEW", 50)
  lead.moves = { { id = "GROWL", pp = 40, maxPp = 40 }, { id = "TACKLE", pp = 35, maxPp = 35 } }
  save.party = { lead }
  L.check(world:startBattle({ wild = Mon.new(data, "SNORLAX", 50, { wild = true }) }), "a wild battle starts")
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

  -- Plays one move's animation; answers the runner, whether it ended, and
  -- the frames it took.
  local function play(move, side, picture)
    local started
    if move:sub(1, 5) == "ANIM_" then
      started = screen:animForId(move, side, 0)
    else
      started = screen:animForMove(move, side, 0)
    end
    local runner = screen.anim
    if not started or not runner then return nil, false, 0 end
    local frames = 0
    while screen.anim == runner and frames < 1500 do
      L.U.wait(1)
      frames = frames + 1
      if picture and frames == picture then
        L.U.still(game, ("%s/anims-%s-%s.png"):format(L.out, move:lower(), side))
      end
    end
    screen.pendingAfterAnim = nil
    while screen.anim do L.U.wait(1) end
    return runner, screen.anim ~= runner, frames
  end

  local played, wrong = 0, {}
  for _, move in ipairs(moves) do
    for _, side in ipairs({ "player", "enemy" }) do
      local runner, ended, frames = play(move, side, side == "player" and PICTURES[move] or nil)
      local ok = runner and runner.cartPolished and runner.data == Play.data and ended
      if ok then played = played + 1 else wrong[#wrong + 1] = ("%s/%s"):format(move, side) end
      if side == "player" then L.say("%s: %d frames", move, frames) end
    end
  end
  L.check(#wrong == 0, "every switched-on move plays Polished's animation to its end (%s)", table.concat(wrong, " "))
  L.say("%d animations played", played)

  checkIds(play, Play)
  growlTurn(game, screen)

  dazzlingGleam(game, screen, Play)

  screen.battle.enemy.hp = screen.battle.enemy.maxHp
  local great = throwBall(game, screen, "GREAT_BALL")
  L.check(great and great.cartPolished and great.animId == "ANIM_THROW_POKE_BALL",
    "a Great Ball is thrown with Polished's throw")
  L.check(great and great.cartBallColors ~= nil, "in the Great Ball's colours")
  local master = throwBall(game, screen, "MASTER_BALL")
  L.check(master and master.cartPolished and master.param == 4, "a Master Ball takes Polished's Master Ball branch")
  L.check(screen.battle.over, "the Master Ball catches")
  L.check(#failures == 0, "no Polished animation failed (%s)", table.concat(failures, " | "))
  Play.log = original
  L.pass("anims")
end
