-- Phase 12, PR 3c: the summary's IVs and EVs (docs/dev/phase12-plan.md),
-- on the Stats tab since the party-summary plan's PR 2.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/summary12.lua
--
-- A Quilava with a 31 in HP and Speed, Speed Hyper Trained, and EVs: the
-- Stats tab, its values, the total over 510; then with EV GAIN Classic and
-- off, and PERFECT STATS.  Screenshots of each.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Screens = require("src.ui.Screens")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("summary12")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local Options = runtimeModule("runtime.Options")
  local Summary = runtimeModule("runtime.ui.Summary")
  L.check(Options and Summary, "the cart's options and summary are loaded")
  local mon = Mon.new(data, "QUILAVA", 30)
  mon.dvs.hp, mon.dvs.attack, mon.dvs.defense = 15, 0, 8
  mon.dvs.speed, mon.dvs.specialAttack, mon.dvs.specialDefense = 3, 4, 12
  mon.dvs.hyperTrained = { speed = true }
  mon.statExp = { hp = 252, attack = 6, defense = 0, speed = 252, specialAttack = 0, specialDefense = 0 }
  save.party = { mon }
  local closed = false
  local screen = Screens.push(game, "Gen2SummaryMenu", {
    party = save.party, index = 1,
    onClose = function() closed = true; game.stack:pop() end,
  })
  local function tap(key, frames)
    L.U.tap(game, key)
    L.U.wait(frames or 8)
  end
  local function shot(name)
    L.U.wait(12)
    L.U.still(game, L.out .. "/summary12-" .. name .. ".png")
  end
  tap("right")
  L.check(screen.polishedPage == Summary.STATS, "right from Info: the Stats tab")
  shot("modern")
  local v = screen.cartView
  L.check(v.ivs.hp == 31 and v.ivs.attack == 1 and v.ivs.defense == 17, "IVs as DV x 2 + 1 (%d, %d, %d)",
    v.ivs.hp, v.ivs.attack, v.ivs.defense)
  L.check(v.hyper.speed and v.ivs.speed == 31, "Speed trained (stored DV 3) shows 31")
  L.check(v.evs.hp == 252 and v.evTotal == 510, "the EVs and their total (%d)", v.evTotal)
  L.check(v.evMode == "modern", "Modern by default")
  Options.set(save, "evs", "classic")
  screen.dirty = true
  shot("classic")
  L.check(screen.cartView.evMode == "classic", "Classic")
  Options.set(save, "evs", "off")
  screen.dirty = true
  shot("off")
  L.check(screen.cartView.evMode == "off", "EV gain off")
  Options.set(save, "evs", "modern")
  Options.set(save, "perfectStats", true)
  screen.dirty = true
  shot("perfect")
  L.check(screen.cartView.ivs.attack == 31, "PERFECT STATS: 31 everywhere")
  Options.set(save, "perfectStats", false)
  tap("left")
  L.check(screen.polishedPage == Summary.INFO, "left: back to Info")
  tap("b")
  L.check(closed, "B closes it")
  L.pass("the IVs and EVs on the Stats tab")
end
