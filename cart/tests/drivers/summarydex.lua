-- START on the summary opens the species' Pokédex entry on its Moves tab
-- (pinned: UP/DOWN stay on it), and B there comes back to the summary.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/summarydex.lua
--
-- A Quilava: the three tabs with the START hint, START before the
-- Pokédex (nothing), then with it; an egg and a battle leave START alone.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Screens = require("src.ui.Screens")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("summarydex")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local Summary = runtimeModule("runtime.ui.Summary")
  L.check(Summary, "the cart's summary is loaded")
  local mon = Mon.new(data, "QUILAVA", 30)
  mon.item = "CHARCOAL"
  save.party = { mon, Mon.new(data, "PIDGEY", 12) }
  save.pokedex = save.pokedex or { seen = {}, caught = {} }
  save.pokedex.seen = save.pokedex.seen or {}
  save.pokedex.caught = save.pokedex.caught or {}
  save.pokedex.seen.QUILAVA, save.pokedex.caught.QUILAVA = true, true
  save.pokedexReceived = nil
  local depth = #game.stack.states
  local screen = Screens.push(game, "Gen2SummaryMenu", {
    party = save.party, index = 1, onClose = function() game.stack:pop() end,
  })
  local function shot(name)
    local top = game.stack.states[#game.stack.states]
    top.dirty = true
    L.U.wait(12)
    L.U.still(game, L.out .. "/summarydex-" .. name .. ".png")
  end
  L.U.wait(8)
  shot("info")
  L.check(screen.cartView.dexHint == nil, "no Pokédex yet: no START hint")
  L.U.tap(game, "start") L.U.wait(8)
  L.check(#game.stack.states == depth + 1, "no Pokédex yet: START does nothing")

  save.pokedexReceived = true
  for _, tab in ipairs({ "info", "stats", "moves" }) do
    shot("hint-" .. tab)
    L.check(screen.cartView.dexHint ~= nil, "%s: the START hint", tab)
    L.U.tap(game, "right") L.U.wait(8)
  end
  L.check(screen.polishedPage == Summary.INFO, "back on Info")

  L.U.tap(game, "start") L.U.wait(12)
  local dex = game.stack.states[#game.stack.states]
  L.check(#game.stack.states == depth + 2 and dex ~= screen, "START pushes the Pokédex")
  L.check(dex.pinned and dex.pinned.species == "QUILAVA", "the entry is Quilava's")
  L.check(dex.page == "moves", "on the Moves tab (got %s)", tostring(dex.page))
  shot("dex-moves")
  L.U.tap(game, "down") L.U.wait(8)
  L.check(dex.pinned.species == "QUILAVA" and dex.page == "moves", "DOWN stays on Quilava")
  L.U.tap(game, "left") L.U.wait(8)
  L.check(dex.page == "bio", "LEFT turns to Bio (got %s)", tostring(dex.page))
  shot("dex-bio")
  L.U.tap(game, "b") L.U.wait(12)
  L.check(#game.stack.states == depth + 1 and game.stack.states[#game.stack.states] == screen,
    "B comes back to the summary")
  L.check(screen.mon == mon and screen.polishedPage == Summary.INFO, "same mon, same tab")
  shot("back")

  -- An egg: no hint, START does nothing.
  local egg = Mon.new(data, "TOGEPI", 5)
  egg.isEgg, egg.eggSteps = true, 10
  save.party[2] = egg
  L.U.tap(game, "down") L.U.wait(12)
  L.check(screen.mon == egg, "the egg")
  L.U.tap(game, "start") L.U.wait(8)
  L.check(#game.stack.states == depth + 1, "an egg: START does nothing")
  L.check(not Summary.canOpenDex(game, egg), "canOpenDex: not for an egg")
  L.pass("START opens the Pokédex from the summary")
end
