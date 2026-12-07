-- Phase 11, PR 2: Polished's boot (docs/dev/phase11-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/title.lua
--
-- The boot from the copyright card, as a power-on: the copyright (Polished's
-- three lines), the GAME FREAK splash, the intro movie, Polished's title
-- (the logo, "Polished Crystal", Suicune, the version line), START to the
-- main menu.  Then a reset with A in the movie: straight to the title.
--
-- The driver opens the boot itself (Game2:showCopyright, Reset's way in), so
-- the batch runs it without POKEPORT_BOOT_CINEMA.  Captures of each screen go
-- to SHOT_DIR, to compare with the ROM's.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local P = { shot = function(game, label) L.U.shot(game, L.out .. "/title-" .. label .. ".png") end }

local CopyrightSplash = require("src.ui.gen2.CopyrightSplash")
local CrystalSplash = require("src.ui.gen2.CrystalSplash")
local CrystalIntro = require("src.ui.gen2.CrystalIntro")
local TitleState = require("src.ui.gen2.TitleState")
local MainMenu = require("src.ui.gen2.MainMenu")

local function top(game) return game.stack:top() end
local function is(game, class) local t = top(game) return t ~= nil and getmetatable(t) == class end
local function name(game)
  local t = top(game)
  local mt = t and getmetatable(t)
  for label, class in pairs({ copyright = CopyrightSplash, splash = CrystalSplash, intro = CrystalIntro,
    title = TitleState, menu = MainMenu }) do
    if mt == class then return label end
  end
  return tostring(t and (t.name or t.id) or "nothing")
end

-- Waits up to `frames` for `class`, capturing every `every` frames on the way.
local function waitScreen(game, class, label, frames, every, prefix)
  local n = 0
  for i = 1, frames do
    if is(game, class) then return true end
    if every and prefix and i % every == 0 then
      n = n + 1
      P.shot(game, ("%s-%02d"):format(prefix, n))
    end
    L.U.wait(1)
  end
  L.fail("%s never came (on %s)", label, name(game))
end

return function(game)
  L.open("title")
  L.game = game
  L.U.wait(30)
  local title = game.titleData or {}
  L.check(title.engine == "polished", "the title's data is Polished's (%s)", tostring(title.engine))

  -- 1. Power on: the copyright card.
  game:showCopyright()
  L.check(is(game, CopyrightSplash), "the copyright first (%s)", name(game))
  L.U.wait(40)
  P.shot(game, "1-copyright")

  -- 2. The GAME FREAK splash, then 3. the movie.
  waitScreen(game, CrystalSplash, "the GAME FREAK splash", 900)
  waitScreen(game, CrystalIntro, "the intro movie", 1200, 60, "2-splash")
  L.say("the movie starts")
  waitScreen(game, TitleState, "the title", 6000, 150, "3-intro")

  -- 4. The title.
  L.U.wait(200)
  P.shot(game, "4-title")
  L.U.wait(120)
  P.shot(game, "5-title-later")

  -- 5. START: the main menu.
  L.U.tap(game, "start")
  waitScreen(game, MainMenu, "the main menu", 300)
  L.U.wait(30)
  P.shot(game, "6-main-menu")

  -- 6. A reset, and A in the movie: the title at once (IntroSequence's skip).
  game:softReset()
  waitScreen(game, CrystalIntro, "the movie again", 2400)
  L.U.wait(60)
  L.U.tap(game, "a")
  waitScreen(game, TitleState, "the title after the skip", 300)
  L.say("A in the movie skips to the title")

  L.pass("Polished's boot: copyright, splash, movie, title, main menu")
end
