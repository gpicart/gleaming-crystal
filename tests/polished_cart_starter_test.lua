-- Phase 22, PR 3: ANY STARTER (cart/runtime/Starter.lua, the STARTER row,
-- ui/StarterList.lua's steps).  Without LOVE.  With POKEPORT_POLISHED_CACHE
-- set, the list and the lab's rewrite on the cache's own data.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Starter = require("cart.runtime.Starter")
local Options = require("cart.runtime.Options")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the row
eq(Options.default("starter"), "classic", "STARTER is Classic by default")
local save = {}
Options.set(save, "starter", "any")
eq(Options.get(save, "starter"), "any", "Any can be set")
Options.set(save, "randomizer", "all")
eq(Options.get(save, "starter"), "classic", "RANDOMIZER All forces Classic")
check(Options.locked(save, "starter"), "and locks the row")
Options.set(save, "randomizer", "wild")
eq(Options.get(save, "starter"), "any", "Wild leaves it")
save.gleamingStarter = "EEVEE"
eq(Starter.species(save, Options), "EEVEE", "the species in the balls")
Options.set(save, "starter", "classic")
eq(Starter.species(save, Options), nil, "Classic: the ROM's three")
local startKeys = {}
for _, row in ipairs(Options.rowsFor("start")) do startKeys[row.key] = true end
check(startKeys.starter, "a start row")
local pageKeys = {}
for _, row in ipairs(Options.rowsFor("page")) do pageKeys[row.key] = true end
check(not pageKeys.starter, "not on the GLEAMING page (it cannot change mid-game)")

-- ------------------------------------------------------------ the list
local fake = {
  PICHU = { index = 172, baseStats = {}, eggGroups = { "EGG_NONE" }, evolutions = { { into = "PIKACHU" } }, types = { "ELECTRIC" } },
  PIKACHU = { index = 25, baseStats = {}, eggGroups = { "EGG_GROUND" }, evolutions = { { into = "RAICHU" } }, types = { "ELECTRIC" } },
  RAICHU = { index = 26, baseStats = {}, eggGroups = { "EGG_GROUND" }, types = { "ELECTRIC" } },
  TYROGUE = { index = 236, baseStats = {}, eggGroups = { "EGG_NONE" }, evolutions = { { into = "HITMONLEE" } }, types = { "FIGHTING" } },
  HITMONLEE = { index = 106, baseStats = {}, eggGroups = { "EGG_HUMANSHAPE" }, types = { "FIGHTING" } },
  MEWTWO = { index = 150, baseStats = {}, eggGroups = { "EGG_NONE" }, types = { "PSYCHIC" } },
  TAUROS = { index = 128, baseStats = {}, eggGroups = { "EGG_GROUND" }, types = { "NORMAL" } },
  BULBASAUR = { index = 1, baseStats = {}, eggGroups = { "EGG_MONSTER" }, evolutions = { { into = "IVYSAUR" } }, types = { "GRASS", "POISON" } },
  IVYSAUR = { index = 2, baseStats = {}, eggGroups = { "EGG_MONSTER" }, types = { "GRASS", "POISON" } },
}
eq(table.concat(Starter.list(fake), " "), "BULBASAUR PIKACHU HITMONLEE",
  "first stages that evolve, babies dropped for their second stage, no legend, no lone species, by Dex number")

-- ------------------------------------------------------------ the rival
local types = { GRASS = "CYNDAQUIL", BUG = "TOTODILE", FIRE = "TOTODILE", WATER = "CHIKORITA",
  ELECTRIC = "TOTODILE", NORMAL = "TOTODILE" }
for t, want in pairs(types) do
  eq(Starter.rival({ X = { types = { t } } }, "X"), want, "the rival against a " .. t .. " starter")
end
eq(Starter.rival({}, "NOTHING"), "TOTODILE", "no data: Totodile")
for rival, taken in pairs(Starter.TAKEN_FOR_RIVAL) do
  eq(Starter.rival({ T = { types = { ({ CHIKORITA = "GRASS", CYNDAQUIL = "FIRE", TOTODILE = "WATER" })[taken] } } },
    "T"),
    rival, "the ROM's rival for " .. taken)
end

-- ------------------------------------------------------------ the list screen's steps
local SL = require("cart.runtime.ui.StarterList")
local c, o = SL.step(0, 0, 100, "down")
eq(c .. "," .. o, "1,0", "down")
c, o = SL.step(5, 0, 100, "down")
eq(c .. "," .. o, "5,1", "down past the last row scrolls")
c, o = SL.step(0, 0, 100, "up")
eq(c .. "," .. o, "0,0", "up at the top stays")
c, o = SL.step(0, 0, 100, "right")
eq(c .. "," .. o, "0,6", "right: a page down")
c, o = SL.step(5, 94, 100, "right")
eq(c .. "," .. o, "5,94", "right at the end stays")
-- The draw list (extras plan, PR 2).
local labels = SL.pillLabels({ "GRASS", "POISON" }, 56)
eq(labels[1] .. "," .. labels[2], "Gra,Poi", "two long types cut to three letters")
eq(SL.pillLabels({ "FIRE" }, 56)[1], "Fire", "one type whole")
local rows = {
  { id = "CHIKORITA", name = "Chikorita", types = { "GRASS" } },
  { id = "CYNDAQUIL", name = "Cyndaquil", types = { "FIRE" }, ability = "Blaze",
    base = { hp = 39, attack = 52, defense = 43, specialAttack = 60, specialDefense = 50, speed = 120 } },
}
local list = SL.layout({ rows = rows, cursor = 1, offset = 0, typeColours = { FIRE = { 240, 128, 48 } } })
local function find(pred) for _, d in ipairs(list) do if pred(d) then return d end end end
check(find(function(d) return d.tile == "X_STARTER" end) ~= nil, "the starter tile")
check(find(function(d) return d.small == "2/2" end) ~= nil, "the place in the bar")
check(find(function(d) return d.call == "pic" and d.id == "CYNDAQUIL" end) ~= nil, "the picked species' picture")
check(find(function(d) return d.small == "Blaze" end) ~= nil, "its first ability")
check(find(function(d) return d.small == "Fire" end) ~= nil, "its type pill")
check(find(function(d) return d.rect and d.rect == require("cart.runtime.ui.MonCard").COL.gold and d.w == SL.STAT_W end) ~= nil,
  "a stat at 120 fills its bar in gold")
check(find(function(d) return d.call == "mini" and d.id == "CHIKORITA" end) ~= nil, "a mini on each row")

-- ------------------------------------------------------------ the cache
local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/pokemon.lua")
if f then
  f:close()
  local pokemon = dofile(root .. "/data/generated/pokemon.lua")
  pokemon = pokemon.pokemon or pokemon
  local list2 = Starter.list(pokemon)
  check(#list2 >= 90, "about a hundred species (" .. #list2 .. ")")
  local seen = {}
  for _, id in ipairs(list2) do seen[id] = true end
  for _, id in ipairs({ "BULBASAUR", "PIKACHU", "EEVEE", "DRATINI", "LARVITAR", "CHIKORITA", "MAGIKARP" }) do
    check(seen[id], id .. " is offered")
  end
  for _, id in ipairs({ "PICHU", "CLEFFA", "IGGLYBUFF", "TOGEPI", "TYROGUE", "ELEKID", "MAGBY", "SMOOCHUM",
      "MEWTWO", "LUGIA", "UNOWN", "TAUROS", "IVYSAUR", "RAICHU" }) do
    check(not seen[id], id .. " is not offered")
  end
  for _, id in ipairs(list2) do
    local def = pokemon[id]
    for _, g in ipairs(def.eggGroups or {}) do check(not tostring(g):match("NONE"), id .. ": not of the no-eggs group") end
  end
  local s = dofile(root .. "/data/generated/scripts.lua")
  s = s.scripts or s
  local byNumber = {}
  for id, def in pairs(pokemon) do if type(def) == "table" and def.index then byNumber[def.index] = id end end
  local lab = Starter.collectLab(s, function(n) return byNumber[n] end)
  eq(#lab, 3, "three ball scripts in Elm's lab")
  for _, e in ipairs(lab) do
    check(e.ask and e.event and e.lyra and e.nick, e.species .. ": the ask line, the event, Lyra's ball and her line")
  end
  local texts = {}
  check(Starter.applyLab(lab, "BULBASAUR", pokemon, texts), "the lab rewritten for Bulbasaur")
  local chik
  for _, e in ipairs(lab) do if e.species == "CHIKORITA" then chik = e end end
  for _, e in ipairs(lab) do
    eq(e.event.row.event, chik.event.event, e.species .. "'s ball sets Chikorita's event (the rival takes Cyndaquil)")
    eq(e.lyra.row.species, chik.lyra.species, e.species .. "'s ball: Lyra takes Chikorita's partner")
    eq(e.ask.row.text, Starter.ASK_TEXT, e.species .. "'s ball asks for Bulbasaur")
  end
  eq(texts[Starter.ASK_TEXT], "Elm: You'll take\nBulbasaur?{DONE}", "the ask line")
  Starter.applyLab(lab, nil, pokemon, texts)
  for _, e in ipairs(lab) do
    eq(e.event.row.event, e.event.event, e.species .. ": the ROM's event back")
    eq(e.ask.row.text, e.ask.text, e.species .. ": the ROM's line back")
  end
else
  print("no POKEPORT_POLISHED_CACHE: the cache's list and lab skipped")
end

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
