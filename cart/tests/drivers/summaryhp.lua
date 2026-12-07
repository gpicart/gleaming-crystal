-- The Stats tab's Hidden Power line: the mon's Hidden Power type whether it
-- knows the move or not, "???" before the Type Prism.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/summaryhp.lua
--
-- A Quilava without Hidden Power: no prism, then the prism, then the Stat
-- Scope too.  Screenshots of each.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Screens = require("src.ui.Screens")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("summaryhp")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local Summary = runtimeModule("runtime.ui.Summary")
  local Stats = runtimeModule("runtime.battle.Stats")
  L.check(Summary and Stats, "the cart's summary and stats are loaded")
  local mon = Mon.new(data, "QUILAVA", 30)
  mon.statExp = { hp = 6, attack = 0, defense = 0, speed = 0, specialAttack = 252, specialDefense = 252 }
  -- Even DVs: Hidden Power Fighting, one of the longest names, beside a
  -- full "EV total 510/510".
  for _, key in ipairs({ "hp", "attack", "defense", "speed", "specialAttack", "specialDefense" }) do
    mon.dvs[key] = 14
  end
  save.party = { mon }
  save.inventory = save.inventory or {}
  save.inventory.TYPE_PRISM, save.inventory.STAT_SCOPE = nil, nil
  local screen = Screens.push(game, "Gen2SummaryMenu", {
    party = save.party, index = 1, onClose = function() game.stack:pop() end,
  })
  local function shot(name)
    screen.dirty = true
    L.U.wait(12)
    L.U.still(game, L.out .. "/summaryhp-" .. name .. ".png")
  end
  L.U.tap(game, "right") L.U.wait(8)
  L.check(screen.polishedPage == Summary.STATS, "the Stats tab")
  shot("no-prism")
  L.check(screen.cartView.hiddenPower == "UNKNOWN_T", "no Type Prism: ???")
  save.inventory.TYPE_PRISM = 1
  shot("prism")
  local want = Stats.hiddenPowerType(mon.dvs)
  L.check(screen.cartView.hiddenPower == want, "with the Type Prism: %s", tostring(want))
  save.inventory.STAT_SCOPE = 1
  shot("prism-scope")
  L.pass("Hidden Power's type on the Stats tab")
end
