-- The Hall of Fame on the moment screens' stage, its cards and the team's
-- photo (docs/dev/moment-screens-plan.md, PR 3).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/halloffame.lua
--
-- A six-Pokémon party inducted (the screen alone, without the League's
-- script or the credits): the slides on the gold stage, a card, the photo
-- waiting for A.  Then the PC's viewer over that team and an older one of
-- two: the photo, the Pokémon, the closing photo, the next team, B.
-- league.lua runs the real ceremony.  Captures go to SHOT_DIR.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Core = require("src.core.gen2.HallOfFame")
local Screens = require("src.ui.Screens")

local function shot(game, label) L.U.shot(game, L.out .. "/halloffame-" .. label .. ".png") end

local function settle(game)
  L.waitFor("the world to settle", function()
    local w = game.world
    return game.phase == "play" and w and w.map and not game.stack:top() and not w:busy()
  end, 1200)
  L.U.wait(10)
end

local TEAM = { { "QUILAVA", 36 }, { "NOCTOWL", 34 }, { "AMPHAROS", 35 }, { "UMBREON", 35 }, { "HERACROSS", 36 },
  { "TOGEPI", 30 } }

-- The induction: shots of a slide, a card, and the photo; A closes it.
local function induct(game, entry)
  local closed = false
  Screens.push(game, "Gen2HallOfFame", { save = game.save, mode = "induct", entry = entry, text = game.world.text,
    onDone = function() closed = true; game.stack:pop() end })
  local screen = game.stack:top()
  L.check(screen and screen.phase == "backpic", "the induction starts with a slide")
  local seen, photo = {}, false
  for _ = 1, 6000 do
    local phase = screen.phase
    if phase == "frontpic" and not seen.slide and screen.scx < 40 then seen.slide = true; shot(game, "1-slide") end
    if phase == "display" and not seen.card and screen.index == 1 then
      L.U.wait(20); seen.card = true; shot(game, "2-card")
    end
    if phase == "display" and not seen.last and screen.index == #entry.mons then
      L.U.wait(20); seen.last = true; shot(game, "3-card-last")
    end
    if phase == "playerFront" and not seen.player and screen.scx < 60 then
      seen.player = true; shot(game, "4-player")
    end
    if phase == "player" then
      L.U.wait(30)
      photo = screen.phase == "player" and not closed
      shot(game, "5-photo")
      break
    end
    L.U.wait(1)
  end
  L.check(seen.card and seen.last, "the cards")
  L.check(photo, "the photo waits for A")
  L.U.tap(game, "a")
  L.U.wait(10)
  L.check(closed, "A closes the photo")
end

-- The viewer over two teams.
local function view(game)
  local closed = false
  Screens.push(game, "Gen2HallOfFame", { save = game.save, mode = "view",
    onDone = function() closed = true; game.stack:pop() end })
  local screen = game.stack:top()
  L.U.wait(10)
  L.check(screen.phase == "photo" and screen.entry.winCount == 2, "the viewer opens on the newest team's photo")
  shot(game, "6-view-photo")
  -- The viewer reads no button while a Pokémon's pic animation plays, as
  -- in the ROM (halloffame.asm:313-317); since the pics play Polished's own
  -- frames (classic pic loop plan, PR 1) one can last longer than 90 frames,
  -- so each press waits for the animation to end first.
  local function press(key, frames)
    for _ = 1, 600 do
      if not screen.picAnim then break end
      L.U.wait(1)
    end
    L.U.tap(game, key)
    L.U.wait(frames or 90)
  end
  press("a")
  L.check(screen.phase == "display" and screen.index == 1, "A: the first Pokémon")
  shot(game, "7-view-mon")
  for _ = 2, 6 do press("a") end
  L.check(screen.phase == "display" and screen.index == 6, "the sixth")
  press("a", 10)
  L.check(screen.phase == "photo" and screen.cartClosing, "A on the last: the photo again")
  press("a", 10)
  L.check(screen.phase == "photo" and screen.entry.winCount == 1, "A again: the older team's photo")
  shot(game, "8-view-older")
  press("b", 10)
  L.check(closed, "B leaves")
end

return function(game)
  L.open("halloffame")
  L.game = game
  L.U.wait(30)
  settle(game)
  local data = game.data
  game.world:warpToMapId("INDIGO_PLATEAU_POKECENTER_1F", 5, 7, "up")
  settle(game)

  local save = game.save
  local old = {}
  for _, m in ipairs({ { "CYNDAQUIL", 12 }, { "PIDGEY", 10 } }) do old[#old + 1] = Mon.new(data, m[1], m[2]) end
  Core.induct(save, old)
  local party = {}
  for _, m in ipairs(TEAM) do party[#party + 1] = Mon.new(data, m[1], m[2]) end
  party[6].shiny = true
  save.party = party
  local entry = Core.induct(save, party)
  L.check(entry and #entry.mons == 6, "six inducted")
  L.check(entry and entry.cartPlayer and entry.cartPlayer.name ~= nil, "the caption kept on the entry")
  L.say("the entry: No.%s, %s, %d badges, Pokédex %d", tostring(entry.winCount), tostring(entry.cartPlayer.name),
    entry.cartPlayer.badges, entry.cartPlayer.caught)

  induct(game, entry)
  settle(game)
  view(game)
  L.pass("the Hall of Fame: the stage, the cards, the team's photo, the viewer")
end
