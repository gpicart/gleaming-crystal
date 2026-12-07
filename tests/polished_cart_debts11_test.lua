-- Phase 11, PR 1: the visual leftovers, without the ROM.  The real run is
-- cart/tests/drivers/debts11.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Mart = dofile("cart/runtime/ui/Mart.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- A TM counter: every row a TM.
local items = { TM_PROTECT = { pocket = "TM_HM" }, TM_REFLECT = { pocket = "TM_HM" }, POTION = { pocket = "MEDICINE" } }
eq(Mart.isTmMart({ { id = "TM_PROTECT" }, { id = "TM_REFLECT" } }, items), true, "a TM counter")
eq(Mart.isTmMart({ { id = "TM_PROTECT" }, { id = "POTION" } }, items), false, "a mart with a Potion is not")
eq(Mart.isTmMart({}, items), false, "an empty list is not")

-- The pokepic window (ui/Pokepic.lua): up for the cry's length at least.
local Pokepic = dofile("cart/runtime/ui/Pokepic.lua")
eq(Pokepic.done(5, false, 0), false, "not before eight frames")
eq(Pokepic.done(8, false, 0), true, "eight frames and a silent channel")
eq(Pokepic.done(20, false, 40), false, "not before the cry's length")
eq(Pokepic.done(40, true, 40), false, "nor while the cry plays")
eq(Pokepic.done(300, true, 40), true, "never past 300 frames")
eq(Pokepic.AFTER_TEXT.surf and Pokepic.AFTER_TEXT.cut and not Pokepic.AFTER_TEXT.flash, true,
  "Surf and Cut show it after their line, Flash before")

-- The Hall of Fame keeps a mon's form (Forms.patchHallOfFame).
local Forms = dofile("cart/runtime/Forms.lua")
local Core = require("src.core.gen2.HallOfFame")
local Screen = { monColors = function() return { "w", "base1", "base2", "k" } end }
local formColors = Forms.colors
Forms.colors = function(_, mon, base)
  return { base[1], mon.form .. "1", mon.form .. "2", base[4] }
end
Forms.patchHallOfFame(Screen, function() return {} end)
local save = {}
local red = { species = "GYARADOS", level = 50, dvs = { atk = 15 }, form = "GYARADOS_RED_FORM", nickname = "GYARADOS" }
local egg = { species = "TOGEPI", isEgg = true }
local plain = { species = "PIDGEOT", level = 50, dvs = { atk = 1 }, nickname = "PIDGEOT" }
local entry = Core.buildParty(save, { egg, red, plain })
eq(#entry.mons, 2, "two rows, the egg skipped")
eq(entry.mons[1].form, "GYARADOS_RED_FORM", "the red Gyarados keeps its form")
eq(entry.mons[1].dvs.form, "GYARADOS_RED_FORM", "on its DVs too")
eq(red.dvs.form, nil, "the party mon's own DVs are untouched")
eq(entry.mons[2].form, nil, "Pidgeot has none")
eq(Screen.monColors(Screen, entry.mons[1])[2], "GYARADOS_RED_FORM1", "the form's colours on the screen")
eq(Screen.monColors(Screen, entry.mons[2])[2], "base1", "a mon with no form keeps the species' colours")
Forms.colors = formColors

-- The credits' heading spells Pokémon out (Credits.spellPokemon), on the
-- engine's own roll.
local Credits = dofile("cart/runtime/Credits.lua")
eq(Credits.spelled("      #MON"), "      POK\xc3\xa9MON", "#MON spelled")
local okC, C = pcall(require, "src.ui.gen2.Credits")
if okC then
  Credits.patch(C)
  local staff = C.STRINGS[C.ID.STAFF]
  eq(type(staff), "table", "the heading is three lines")
  eq(staff and staff[1], "      POK\xc3\xa9MON", "its first line")
  eq(staff and staff[2] ~= nil and not staff[2]:find("#", 1, true), true, "no # left")
  eq(C.STRINGS[C.ID.DIRECTOR], "      DIRECTOR", "the other strings unchanged")
else
  print("engine Credits did not load: " .. tostring(C))
  eq(okC, true, "the engine's Credits loads")
end

-- The clerks' lines: Polished's first, then the world's text (v0.4.7).
do
  local lines = { labels = { _MartThanksText = "_MartThanksText" }, _MartThanksText = "Thanks!" }
  local world = { text = { labels = { _HerbalLadyHowManyText = "71:4ca3", _MartThanksText = "1:1" },
    ["71:4ca3"] = "How many?", ["1:1"] = "Thank you!" } }
  local t = Mart.withWorld(lines, world)
  eq(t[t.labels._MartThanksText], "Thanks!", "a Polished line wins")
  eq(t[t.labels._HerbalLadyHowManyText], "How many?", "a missing label reads the world's")
  eq(t.labels._Nope, nil, "an unknown label stays unknown")
  eq(Mart.withWorld(lines, nil), lines, "no world: Polished's lines")
end

print(("polished_cart_debts11_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
