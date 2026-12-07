-- The naming screen (docs/dev/naming-plan.md; phase 11 before it).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/naming.lua
--
-- The player's screen as Crys: the "Your name" tile, Crys's icon, the upper
-- board, lower case after the first letter, a ligature from the lower board,
-- Del back to upper case, OK.  Then a nickname (a shiny female Cyndaquil):
-- capitals with nothing typed, five letters, a full name; and a box with its
-- name and theme colour.  Captures go to SHOT_DIR.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local function shot(game, label) L.U.shot(game, L.out .. "/naming-" .. label .. ".png") end

local NamingScreen = require("src.ui.gen2.NamingScreen")
local Screens = require("src.ui.Screens")

local function open(game, opts)
  local result = {}
  opts.onDone = function(name)
    result.name = name
    game.stack:pop()
  end
  Screens.push(game, "Gen2NamingScreen", opts)
  L.U.wait(10)
  local top = game.stack:top()
  L.check(getmetatable(top) == NamingScreen, "the naming screen (%s)", opts.type)
  return top, result
end

local function press(game, key, times)
  for _ = 1, times or 1 do L.U.tap(game, key) L.U.wait(4) end
end

return function(game)
  L.open("naming")
  L.game = game
  L.U.wait(30)

  -- 1. The player, as Crys.
  local screen, result = open(game, { type = "player", gender = "enby" })
  local Naming = require("mods.gleaming_crystal.runtime.ui.Naming")
  L.check(Naming.label(Naming.state(screen)) == "Your name", "the player's tile")
  L.check(screen:bottomRow() == 5, "five rows, then the buttons")
  L.check(screen.iconImage ~= nil, "the player's walking icon")
  shot(game, "1-player")
  -- C (row 0, col 2)
  press(game, "right", 2) press(game, "a")
  L.check(screen.text == "C" and screen.lower, "C, then lower case (%s)", screen.text)
  shot(game, "2-lower")
  -- r (row 1, col 8), y (row 2, col 6), s (row 2, col 0)
  press(game, "down") press(game, "right", 6) press(game, "a")
  press(game, "down") press(game, "left", 2) press(game, "a")
  press(game, "left", 6) press(game, "a")
  L.check(screen.text == "Crys", "Crys typed (%s)", screen.text)
  -- 's from the fourth row: one glyph.
  press(game, "down") press(game, "right", 5) press(game, "a")
  L.say("typed: %s (%d bytes)", screen.text, #screen.text)
  L.check(screen.text == "Crys's", "a ligature (%s)", screen.text)
  shot(game, "3-ligature")
  -- Del six times: one glyph each.
  press(game, "b", 6)
  L.check(screen.text == "" and not screen.lower, "empty and upper again (%s)", screen.text)
  -- O (row 1, col 5), then OK with Start.
  press(game, "up", 2) press(game, "a")
  press(game, "start") press(game, "a")
  L.check(result.name == "O", "OK gives the name (%s)", tostring(result.name))

  -- 2. A nickname: a shiny female Cyndaquil.
  local Mon = require("src.battle.gen2.Mon")
  local mon = Mon.new(game.data, "CYNDAQUIL", 5)
  mon.shiny = true
  mon.gender = "female"
  local nick = open(game, { type = "nickname", mon = mon, initial = "" })
  L.U.wait(20)
  L.check(nick.maxLength == 10, "ten letters for a mon (%s)", tostring(nick.maxLength))
  L.check(nick.iconImage ~= nil, "the mini")
  local st = Naming.state(nick)
  L.check(st.shiny and st.gender == "female", "shiny and female")
  L.say("subject line: %s", tostring(st.monName))
  shot(game, "4-capitals")
  -- F (row 0, col 5), then l a m i from the lower board.
  press(game, "right", 5) press(game, "a")
  press(game, "down") press(game, "left", 3) press(game, "a") -- l
  press(game, "up") press(game, "left", 2) press(game, "a") -- a
  press(game, "down") press(game, "right", 3) press(game, "a") -- m
  press(game, "up") press(game, "right", 5) press(game, "a") -- i
  L.check(nick.text == "Flami", "Flami typed (%s)", nick.text)
  press(game, "down") press(game, "left", 5) -- on m, as the mock-up
  shot(game, "5-nickname")
  -- Five more: a full name parks the cursor on OK.
  press(game, "a", 5)
  L.check(Naming.length(nick.text) == 10 and nick:onBottomRow() and nick:bottomTarget() == 3,
    "full: the cursor on OK (%s)", nick.text)
  shot(game, "6-full")
  press(game, "a")

  -- 3. A box, as Bill's PC opens it.
  local box = open(game, { type = "box", boxName = "Box 3", tileColour = { 58, 150, 84 } })
  L.check(Naming.label(Naming.state(box)) == "Box name", "the box's tile")
  press(game, "right", 4) press(game, "a") -- E
  shot(game, "7-box")
  press(game, "start") press(game, "a")

  L.pass("the naming screen: the player, a nickname, a full name, a box")
end
