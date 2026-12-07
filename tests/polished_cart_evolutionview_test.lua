-- The evolution's stage and result card, and the hatch's newborn card
-- (docs/dev/moment-screens-plan.md, PR 2), without LOVE.  The real runs
-- are cart/tests/drivers/evolve.lua and hatch.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local EvolutionView = require("cart.runtime.ui.EvolutionView")
local HatchView = require("cart.runtime.ui.HatchView")
local MomentView = require("cart.runtime.ui.MomentView")
local MonCard = require("cart.runtime.ui.MonCard")
local SmallFont = require("cart.runtime.ui.SmallFont")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function find(list, pred)
  for _, d in ipairs(list) do if pred(d) then return d end end
end

-- ------------------------------------------------------------ the stats
local rows = EvolutionView.statRows(
  { hp = 100, attack = 85, defense = 66, specialAttack = 49, specialDefense = 58, speed = 39 },
  { hp = 123, attack = 107, defense = 73, specialAttack = 60, specialDefense = 77, speed = 36 })
eq(#rows, 6, "six stats")
eq(rows[1].gain, 23, "HP gained")
eq(rows[6].gain, -3, "a stat that went down")
eq(EvolutionView.gainText(23), "+23", "a gain")
eq(EvolutionView.gainText(-3), "-3", "a loss")
eq(EvolutionView.gainText(0), "+0", "no change")
eq(EvolutionView.statRows(nil, { hp = 10 })[1].gain, 0, "no before: no gain")

-- ------------------------------------------------------------ the hint
check(EvolutionView.stopHint("evolving", false), "B Stop before the flash")
check(EvolutionView.stopHint("flash", false), "B Stop during the flash")
check(not EvolutionView.stopHint("reveal", false), "no hint once revealed")
check(not EvolutionView.stopHint("congrats", false), "no hint on the texts")
check(not EvolutionView.stopHint("flash", true), "never on a forced evolution")

-- ------------------------------------------------------------ learned
eq(EvolutionView.learnedLine({}), nil, "nothing learned, no line")
eq(EvolutionView.learnedLine({ "Flamethrower" }), "Learned Flamethrower", "one move")
local long = EvolutionView.learnedLine({ "Flamethrower", "Eruption", "Lava Plume" })
check(long:sub(-2) == ".." and SmallFont.width(long) <= EvolutionView.LEARNED_W, "cut with .. (" .. long .. ")")

-- ------------------------------------------------------------ the card
local card = EvolutionView.card({ name = "Typhlosion", types = { "FIRE" }, typeColours = { FIRE = { 240, 128, 48 } },
  level = 36, ability = "Blaze", stats = rows, learned = { "Flamethrower" } })
check(find(card, function(d) return d.text == "Typhlosion" end), "the new name")
check(find(card, function(d) return d.call == "pic" end), "the picture")
check(find(card, function(d) return d.call == "mini" end), "the old mini")
check(find(card, function(d) return d.small == "Fire" end), "the type pill")
check(find(card, function(d) return d.small == "Blaze" end), "the ability")
check(find(card, function(d) return d.small == "-3" and d.colour == MonCard.COL.red end), "a loss in red")
check(find(card, function(d) return d.small == "+23" and d.colour == MonCard.COL.green end), "a gain in green")
check(find(card, function(d) return d.small == MomentView.NEXT end), "A Next")
check(find(card, function(d) return d.small == "Learned Flamethrower" end), "the move learned")
for _, d in ipairs(card) do
  if d.small then check(d.x >= 0 and d.x + SmallFont.width(d.small) <= 160, "inside: " .. d.small) end
end

-- ------------------------------------------------------------ the screen's flow
-- The engine's EvolutionAnim with the patches, its phases driven by hand.
local EvolutionAnim = require("src.ui.gen2.EvolutionAnim")
check(EvolutionView.apply({}, { root = "", data = function() return {} end }, nil), "the patches go on")
local function anim()
  local done = {}
  local popped = 0
  local stack = { top = function(s) return s.item end, pop = function(s) popped = popped + 1; s.item = nil end }
  local self = setmetatable({
    game = { stack = stack, input = { pressed = {}, wasPressed = function(i, k) return i.pressed[k] end } },
    data = { pokemon = {}, moves = {} }, mon = { species = "QUILAVA", stats = { hp = 1 }, maxHp = 60 },
    learned = {}, full = {}, onDone = function(r) done.result = r end,
  }, EvolutionAnim)
  stack.item = self
  return self, done
end
do
  local a, done = anim()
  a.cartBefore = { hp = 60 }
  a.evolved = { species = "TYPHLOSION", level = 36, stats = { hp = 80 }, maxHp = 80 }
  a.newName = "TYPHLOSION"
  a:setPhase("done")
  eq(a.phase, "card", "the card comes before done")
  check(done.result == nil, "onDone waits for the card")
  eq(a.cartCardView and a.cartCardView.name, "Typhlosion", "the card's name in mixed case")
  eq(a.cartCardView and a.cartCardView.stats[1].gain, 20, "HP +20 from the commit's two reads")
  a:update(1 / 60)
  eq(a.phase, "card", "the card stays without a press")
  a.game.input.pressed = { a = true }
  a:update(1 / 60)
  check(done.result ~= nil, "A closes it and the engine's done runs")
end
do
  local a, done = anim()
  a.canceled = true
  a:setPhase("done")
  check(a.phase == "done" and done.result ~= nil, "a stopped evolution: no card")
end

-- ------------------------------------------------------------ the new Pokédex entry
local function saveWith(caught, extra)
  local save = { pokedexReceived = true, pokedex = { seen = {}, caught = {} } }
  for _, s in ipairs(caught or {}) do save.pokedex.seen[s], save.pokedex.caught[s] = true, true end
  for k, v in pairs(extra or {}) do save[k] = v end
  return save
end
check(EvolutionView.newDexEntry(saveWith(), { species = "TYPHLOSION" }, false), "a species not caught: new")
check(not EvolutionView.newDexEntry(saveWith({ "TYPHLOSION" }), { species = "TYPHLOSION" }, true),
  "a species already caught: no entry")
local noDex = saveWith()
noDex.pokedexReceived = nil
check(not EvolutionView.newDexEntry(noDex, { species = "TYPHLOSION" }, false), "no Pokédex in hand: no entry")
check(not EvolutionView.newDexEntry(saveWith(), nil, false), "nothing evolved: no entry")
-- A variant form: plain Ninetales caught, an Alolan one evolved.
local forms = saveWith({ "NINETALES" }, { gleamingDexFormsFilled = true,
  gleamingDexFormsSeen = { NINETALES = { ["1"] = "caught" } } })
local Forms = require("cart.runtime.Forms")
local regional = Forms.state.regional[2]
Forms.state.regional[2] = "ALOLAN_FORM"
check(EvolutionView.newDexEntry(forms, { species = "NINETALES", form = "ALOLAN_FORM" }, true),
  "a new variant form of a caught species: new")
Forms.state.regional[2] = regional
check(not EvolutionView.newDexEntry(forms, { species = "NINETALES" }, true), "the plain form already caught: no entry")

do
  -- The flow: the card, then the entry over it, then the engine's done.
  local pushed
  package.loaded["src.ui.Screens"] = { push = function(game, name, opts)
    pushed = { name = name, opts = opts }
    game.stack.dex = true
  end }
  local a, done = anim()
  a.game.stack.pop = function(s)
    if s.dex then s.dex = nil else s.item = nil end
  end
  a.cartBefore = { hp = 60 }
  a.evolved = { species = "TYPHLOSION", level = 36, stats = { hp = 80 }, maxHp = 80 }
  a.cartNewDex = true
  a:setPhase("done")
  eq(a.phase, "card", "a new entry: the card first")
  a.game.input.pressed = { a = true }
  a:update(1 / 60)
  eq(pushed and pushed.name, "Gen2PokedexMenu", "the card's A opens the Pokédex")
  eq(pushed and pushed.opts.entrySpecies, "TYPHLOSION", "on the new species")
  check(pushed and pushed.opts.newEntry, "as a new entry")
  check(done.result == nil, "onDone waits for the entry")
  a:update(1 / 60)
  check(done.result == nil, "the screen under the entry does nothing")
  pushed.opts.onClose()
  check(done.result ~= nil and done.result.evolved, "closing the entry runs the engine's done")
  check(a.game.stack.dex == nil, "the entry popped itself")
  package.loaded["src.ui.Screens"] = nil
end
do
  local pushed = false
  package.loaded["src.ui.Screens"] = { push = function() pushed = true end }
  local a, done = anim()
  a.evolved = { species = "TYPHLOSION", level = 36, stats = { hp = 80 }, maxHp = 80 }
  a.cartNewDex = false
  a:setPhase("done")
  a.game.input.pressed = { a = true }
  a:update(1 / 60)
  check(not pushed and done.result ~= nil, "already registered: no Pokédex")
  package.loaded["src.ui.Screens"] = nil
end

-- ------------------------------------------------------------ the hatch
eq(HatchView.eggMoveCount({ "GROWL", "CHARM", "EXTRASENSORY" }, { "EXTRASENSORY", "NASTY_PLOT" }), 1, "one egg move")
eq(HatchView.eggMoveCount({ "GROWL" }, {}), 0, "no egg moves")
local hatch = HatchView.card({ name = "Togepi", gender = "female", shiny = true, place = "Route 34",
  types = { "FAIRY", "FLYING" }, typeColours = {}, level = 1, ability = "Serene Grace", natureName = "MODEST",
  natureUp = "specialAttack", natureDown = "attack", moves = { "Growl", "Charm", "Extrasensory", "Nasty Plot" },
  eggMoves = 2 })
check(find(hatch, function(d) return d.small == "♀" end), "the gender mark")
check(find(hatch, function(d) return d.star end), "the shiny star")
check(find(hatch, function(d) return d.small == "Hatched on Route 34" end), "where it hatched")
local function smallIs(text) return function(d) return d.small == text end end
check(find(hatch, smallIs("Fairy")) and find(hatch, smallIs("Flying")), "two types")
check(find(hatch, function(d) return d.small == "Modest nature" end), "the nature")
check(find(hatch, smallIs("+Sp.Atk")) and find(hatch, smallIs("-Atk")), "raised and lowered")
check(find(hatch, function(d) return d.small == "Nasty Plot" end), "the fourth move")
check(find(hatch, function(d) return d.small == "Egg moves: 2" end), "the egg moves")
local plain = HatchView.card({ name = "Togepi", level = 1, natureName = "HARDY", moves = { "Growl" }, eggMoves = 0 })
check(not find(plain, function(d) return d.small and d.small:find("Egg moves", 1, true) end), "none: no line")
check(not find(plain, function(d) return d.small and d.small:sub(1, 1) == "+" end), "a neutral nature: no +")
check(find(plain, function(d) return d.small == "Hatched from an Egg" end), "no place")

print(("polished cart evolution and hatch views: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
