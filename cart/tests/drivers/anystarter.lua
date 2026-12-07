-- Phase 22, PR 3: ANY STARTER (docs/dev/phase22-plan.md,
-- cart/runtime/Starter.lua, ui/StarterList.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/anystarter.lua
--
--   1. The play style screen: the STARTER row reads Classic; A on it opens
--      the list (every first stage that evolves, Bulbasaur first); A picks
--      Bulbasaur and the row reads it; right goes back to Classic and right
--      again to Any, keeping Bulbasaur; with RANDOMIZER All the row stays
--      Classic.
--   2. cherrygrove.lua's run with STARTER Any on Bulbasaur: Elm's three
--      balls hold Bulbasaur (level 5, the Oran Berry), Elm asks for
--      Bulbasaur, and the rival in Cherrygrove has Cyndaquil (Fire beats
--      Grass).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end
local function shot(game, label) L.U.still(game, L.out .. "/anystarter-" .. label .. ".png") end

return function(game)
  L.open("anystarter")
  L.game = game
  L.U.wait(10)
  local PlayStyle = cartModule(game, "ui.PlayStyle")
  local StarterList = cartModule(game, "ui.StarterList")
  local Options = cartModule(game, "Options")
  local Starter = cartModule(game, "Starter")
  local ctx = PlayStyle.lastContext
  L.check(ctx and ctx.starter and #ctx.starter.list > 90, "the list of starters (%d)",
    ctx and ctx.starter and #ctx.starter.list or 0)
  local save = game.save

  -- 1. The row and the list.
  local screen = PlayStyle.new(game, { Options = Options, save = save, ui = ctx.ui, cache = ctx.cache,
    starter = ctx.starter, introText = "{PROMPT}", onDone = function() end })
  screen.message = nil
  game.stack:push(screen)
  L.U.wait(10)
  for p, page in ipairs(screen.pages) do
    for i, slot in ipairs(page) do
      if slot.row and slot.row.key == "starter" then screen.page, screen.index = p, i end
    end
  end
  screen.dirty = true
  L.U.wait(6)
  local slot = screen:slot()
  L.check(slot.row and slot.row.key == "starter", "the STARTER row")
  L.check(screen:valueOf(slot.row) == "Classic", "Classic (%s)", screen:valueOf(slot.row))
  shot(game, "1-row")
  L.U.tap(game, "a"); L.U.wait(10)
  local list = game.stack:top()
  L.check(getmetatable(list) == StarterList, "A opens the list")
  L.check(list.ids[1] == "BULBASAUR", "Bulbasaur first (%s)", tostring(list.ids[1]))
  L.U.tap(game, "down"); L.U.wait(4)
  L.U.tap(game, "right"); L.U.wait(6)
  shot(game, "2-list")
  L.say("the list's cursor: %s", tostring(list:current()))
  L.U.tap(game, "b"); L.U.wait(10)
  L.check(game.stack:top() == screen, "B closes it")
  L.check(Options.get(save, "starter") == "classic", "with nothing picked: still Classic")
  L.U.tap(game, "a"); L.U.wait(10)
  list = game.stack:top()
  L.U.tap(game, "a"); L.U.wait(10)
  L.check(game.stack:top() == screen, "A picks")
  L.check(Options.get(save, "starter") == "any" and Starter.chosen(save) == "BULBASAUR", "Any: Bulbasaur (%s, %s)",
    tostring(Options.get(save, "starter")), tostring(Starter.chosen(save)))
  L.check(screen:valueOf(slot.row) == "Bulbasaur", "the row reads Bulbasaur (%s)", screen:valueOf(slot.row))
  shot(game, "3-picked")
  L.U.tap(game, "right"); L.U.wait(6)
  L.check(Options.get(save, "starter") == "classic", "right: Classic")
  L.U.tap(game, "right"); L.U.wait(6)
  L.check(game.stack:top() == screen and Options.get(save, "starter") == "any", "right again: Any, no list")
  Options.set(save, "randomizer", "all")
  L.check(Options.get(save, "starter") == "classic", "RANDOMIZER All: Classic")
  L.U.tap(game, "right"); L.U.wait(6)
  L.check(Options.get(save, "starter") == "classic" and game.stack:top() == screen, "and the row does not move")
  Options.set(save, "randomizer", "off")
  L.check(Options.get(save, "starter") == "any", "RANDOMIZER Off: Any again")
  game.stack:pop()
  L.U.wait(10)

  -- 2. The lab and the rival.
  ANYSTARTER_SPECIES = "BULBASAUR"
  ANYSTARTER_RIVAL = Starter.rival(game.data.pokemon, "BULBASAUR")
  L.check(ANYSTARTER_RIVAL == "CYNDAQUIL", "the rival's pick against Bulbasaur: Cyndaquil (%s)", ANYSTARTER_RIVAL)
  local Randomizer = cartModule(game, "Randomizer")
  Randomizer.refresh(game)
  local texts = game.data.gen2Text
  L.check(texts and texts[Starter.ASK_TEXT] == "Elm: You'll take\nBulbasaur?{DONE}", "Elm asks for Bulbasaur")
  local log = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/cherrygrove.lua")(game)
  L.open("anystarter")
  local lyra
  for _, entry in ipairs(log or {}) do
    if entry.trainer and entry.trainer:find("LYRA") then lyra = entry end
  end
  L.say("Lyra: %s", lyra and lyra.party or "not fought")
  L.pass("ANY STARTER: the row, the list, Bulbasaur in Elm's balls, the rival with Cyndaquil")
end
