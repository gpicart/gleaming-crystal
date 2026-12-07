-- Phase 20, PR 1: the Pokedex's evolution page (ui/DexEvolution.lua) and the
-- encounter counter (MetCounter.lua, shown by it and by the DexNav).
-- Without LOVE: the pure parts, on synthetic rows; with
-- POKEPORT_POLISHED_CACHE set, also every species of the cache.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local DexEvolution = require("cart.runtime.ui.DexEvolution")
local MetCounter = require("cart.runtime.MetCounter")
local DexNavMenu = require("cart.runtime.ui.DexNavMenu")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq
local function texts(lines)
  local out = {}
  for _, l in ipairs(lines) do out[#out + 1] = l.text end
  return out
end

-- ------------------------------------------------------------ the conditions
local C = DexEvolution.condition
eq(C({ method = "EVOLVE_LEVEL", level = 16 }), "Lv. 16", "a level row")
eq(C({ method = "EVOLVE_ITEM", item = "WATER_STONE" }), "use WATER STONE", "a stone")
eq(C({ method = "EVOLVE_TRADE", item = "LINKING_CORD" }), "Lv. 37", "the Linking Cord is the cart's level 37")
eq(C({ method = "EVOLVE_TRADE", item = "METAL_COAT" }), "use METAL COAT", "a trade item is used like a stone")
eq(C({ method = "EVOLVE_HAPPINESS", time = "TR_MORNDAY" }), "friendship, morn/day", "friendship by day")
eq(C({ method = "EVOLVE_HAPPINESS", time = "TR_EVENITE" }), "friendship, night", "friendship by night")
eq(C({ method = "EVOLVE_HAPPINESS" }), "friendship", "friendship any time")
eq(C({ method = "EVOLVE_HOLDING", item = "RAZOR_FANG", time = "TR_EVENITE" }), "hold RAZOR FANG, lv up, night",
  "a held item at night")
eq(C({ method = "EVOLVE_LOCATION", landmark = "ILEX_FOREST" }), "at ILEX FOREST", "a place")
eq(C({ method = "EVOLVE_MOVE", move = "ROLLOUT" }), "knows ROLLOUT", "a move")
eq(C({ method = "EVOLVE_PARTY", party = "REMORAID" }), "with REMORAID in party", "a partner")
eq(C({ method = "EVOLVE_STAT", level = 20, comparison = "ATK_GT_DEF" }), "Lv. 20, Atk>Def", "Tyrogue's stat row")
eq(C({ method = "EVOLVE_CRIT" }), "3 crits in a battle", "the crit row")
eq(C({ method = "EVOLVE_ITEM", item = "X" }, { item = function() return "NAMED" end }), "use NAMED",
  "the item's name comes from the game")

-- ------------------------------------------------------------ the wrap
local w = DexEvolution.wrap("hold RAZOR FANG, lv up, night", 2, 18)
eq(#w, 2, "a long condition wraps")
for _, line in ipairs(w) do check(#line <= 18, "every wrapped line fits: " .. line) end
eq(w[1], "  hold RAZOR FANG,", "the first line keeps the indent")
eq(w[2], "  lv up, night", "the second too")

-- ------------------------------------------------------------ the graph
local pokemon = {
  CHARMANDER = { evolutions = { { method = "EVOLVE_LEVEL", level = 16, into = "CHARMELEON" } } },
  CHARMELEON = { evolutions = { { method = "EVOLVE_LEVEL", level = 36, into = "CHARIZARD" } } },
  CHARIZARD = {},
  EEVEE = { evolutions = {
    { method = "EVOLVE_ITEM", item = "WATER_STONE", into = "VAPOREON" },
    { method = "EVOLVE_ITEM", item = "LEAF_STONE", into = "LEAFEON" },
    { method = "EVOLVE_LOCATION", landmark = "ILEX_FOREST", into = "LEAFEON" },
  } },
  VAPOREON = {}, LEAFEON = {},
  MEOWTH = {
    evolutions = { { method = "EVOLVE_LEVEL", level = 28, into = "PERSIAN" } },
    forms = { GALARIAN_FORM = { evolutions = { { method = "EVOLVE_LEVEL", level = 28, into = "PERRSERKER" } } } },
  },
  PERSIAN = {}, PERRSERKER = {},
  PIKACHU = { evolutions = {
    { method = "EVOLVE_ITEM", item = "THUNDERSTONE", into = "RAICHU" },
    { method = "EVOLVE_ITEM", item = "ODD_SOUVENIR", into = "RAICHU", form = 2 },
  } },
  RAICHU = { forms = { ALOLAN_FORM = {} } },
  KADABRA = { evolutions = { { method = "EVOLVE_TRADE", item = "LINKING_CORD", into = "ALAKAZAM" } } },
  ALAKAZAM = {},
  TAUROS = {},
  GHOST = { evolutions = { { method = "EVOLVE_LEVEL", level = 5, into = "NOT_IN_ENGINE" } } },
}
local ctx = {
  formName = function(_, n) return ({ [2] = "ALOLAN_FORM", [3] = "GALARIAN_FORM" })[n] end,
  isVariant = function(species, name)
    local def = pokemon[species]
    return def ~= nil and def.forms ~= nil and def.forms[name] ~= nil
  end,
  known = function(id) return pokemon[id] ~= nil end,
}
local graph = DexEvolution.build(pokemon, ctx)
eq(DexEvolution.base(graph, "CHARIZARD"), "CHARMANDER", "Charizard's base")
eq(DexEvolution.base(graph, "PERRSERKER"), "MEOWTH", "Perrserker's base is Meowth (its Galarian form)")
eq(DexEvolution.base(graph, "TAUROS"), "TAUROS", "a species alone is its own base")
check(graph.edges.GHOST == nil, "a target the engine lacks is dropped")

local lines = DexEvolution.lines(graph, "CHARMELEON")
eq(table.concat(texts(lines), "|"), " CHARMANDER| →CHARMELEON|  Lv. 16|  →CHARIZARD|  Lv. 36",
  "Charmander's line")
check(lines[2].mark and not lines[1].mark and not lines[4].mark, "the entry's species is marked")

lines = DexEvolution.lines(graph, "EEVEE")
eq(table.concat(texts(lines), "|"),
  " EEVEE| →VAPOREON|  use WATER STONE| →LEAFEON|  use LEAF STONE|  or at ILEX|  FOREST",
  "a branch, and two rows into one target joined by or")

lines = DexEvolution.lines(graph, "PERRSERKER")
eq(table.concat(texts(lines), "|"), " MEOWTH| →PERSIAN|  Lv. 28|| MEOWTH G| →PERRSERKER|  Lv. 28",
  "the plain line, then the variant's")
check(lines[6].mark, "Perrserker marked")

lines = DexEvolution.lines(graph, "PIKACHU")
eq(table.concat(texts(lines), "|"), " PIKACHU| →RAICHU|  use THUNDERSTONE| →RAICHU A|  use ODD SOUVENIR",
  "the target's regional form is its own line")
eq(table.concat(texts(DexEvolution.lines(graph, "ALAKAZAM")), "|"), " KADABRA| →ALAKAZAM|  Lv. 37",
  "the Linking Cord at 37")
eq(table.concat(texts(DexEvolution.lines(graph, "TAUROS")), "|"), " TAUROS| " .. DexEvolution.NONE,
  "a species that does not evolve")
for _, l in ipairs(DexEvolution.lines(graph, "EEVEE")) do check(#l.text <= 18 + 2, "fits: " .. l.text) end

eq(DexEvolution.metLine(0), "Met: 0", "the counter at zero")
eq(DexEvolution.metLine(12), "Met: 12", "the counter")
eq(DexEvolution.clampScroll(5, 10), 0, "no scroll for a short line")
eq(DexEvolution.clampScroll(5, 16), 3, "the scroll clamped")

-- ------------------------------------------------------------ the counter
local save = {}
eq(MetCounter.get(save, "PIDGEY"), 0, "never met")
local core = {}
local screen = { battle = core }
eq(MetCounter.onStarted(save, { kind = "wild", species = "PIDGEY", battle = core }), nil,
  "the core's emit is not counted")
eq(MetCounter.onStarted(save, { kind = "wild", species = "PIDGEY", battle = screen }), 1, "the screen's is")
eq(MetCounter.onStarted(save, { kind = "wild", species = "PIDGEY", battle = screen }), nil, "once a battle")
eq(MetCounter.onStarted(save, { kind = "wild", species = "PIDGEY", battle = { battle = {} } }), 2,
  "the next battle counts")
eq(MetCounter.onStarted(save, { kind = "trainer", species = "PIDGEY", battle = { battle = {} } }), nil,
  "a trainer battle never counts")
eq(MetCounter.onStarted(save, { kind = "wild", species = "PIDGEY", battle = { tutorial = true, battle = {} } }), nil,
  "the catching lesson does not count")
eq(MetCounter.get(save, "PIDGEY"), 2, "two met")
local SaveSerializer = require("src.core.SaveSerializer")
local back = SaveSerializer.decode(SaveSerializer.encode(save))
eq(MetCounter.get(back, "PIDGEY"), 2, "the counter survives the serializer")

eq(DexNavMenu.metText(0), nil, "the DexNav prints nothing at 0")
eq(DexNavMenu.metText(7), "Met ×7", "the DexNav's count")
eq(DexNavMenu.metText(4000), "Met ×999", "the DexNav's count capped")

-- ------------------------------------------------------------ the cache
local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/pokemon.lua")
if f then
  f:close()
  local cachePokemon = dofile(root .. "/data/generated/pokemon.lua")
  local constants = dofile(root .. "/data/generated/constants.lua")
  local Forms = require("cart.runtime.Forms")
  Forms.index(cachePokemon, constants)
  local g = DexEvolution.build(cachePokemon, { formName = Forms.nameOf, isVariant = Forms.isVariant })
  local function line(species) return table.concat(texts(DexEvolution.lines(g, species)), "|") end
  local abra = line("ABRA")
  check(abra:find("→KADABRA|  Lv. 16", 1, true) and abra:find("→ALAKAZAM|  Lv. 37", 1, true),
    "Abra: Kadabra at 16, Alakazam at 37 (" .. abra .. ")")
  check(line("ONIX"):find("use METAL COAT", 1, true), "Onix: Metal Coat used like a stone (" .. line("ONIX") .. ")")
  local eevee = line("EEVEE")
  for _, target in ipairs({ "VAPOREON", "JOLTEON", "FLAREON", "ESPEON", "UMBREON", "LEAFEON", "GLACEON", "SYLVEON" }) do
    check(eevee:find("→" .. target, 1, true), "Eevee -> " .. target)
  end
  check(eevee:find("friendship,", 1, true) and eevee:find("morn/day", 1, true) and eevee:find("at ILEX", 1, true),
    "Eevee's rows (" .. eevee .. ")")
  check(line("MANTINE"):find("with REMORAID in|  party", 1, true), "Mantyke's partner (" .. line("MANTINE") .. ")")
  check(line("HITMONTOP"):find("Atk=Def", 1, true), "Tyrogue's three (" .. line("HITMONTOP") .. ")")
  check(line("PERRSERKER"):find("MEOWTH G", 1, true),
    "Perrserker's line names Galarian Meowth (" .. line("PERRSERKER") .. ")")
  local worst, count = 0, 0
  for id, def in pairs(cachePokemon) do
    if type(def) == "table" then
      count = count + 1
      local ls = DexEvolution.lines(g, id)
      if #ls > worst then worst = #ls end
      for _, l in ipairs(ls) do
        -- The marker and arrow are one column each; names are ten at most.
        local cols = #l.text:gsub("→", ">")
        if cols > 18 then check(false, id .. ": a line wider than the frame: " .. l.text) end
      end
    end
  end
  print(("cache: %d species, the longest line %d rows"):format(count, worst))
else
  print("no POKEPORT_POLISHED_CACHE: the cache's lines skipped")
end

-- An unseen stage is "???" (gpicart, 2026-11-10).
do
  local DE = DexEvolution
  check(DE.UNSEEN == "???", "the unseen name is ???")
  check(DE.isSeen({ pokedex = { seen = { EEVEE = true } } }, "EEVEE"), "a seen species is seen")
  check(not DE.isSeen({ pokedex = { seen = { EEVEE = true } } }, "JOLTEON"), "an unseen one is not")
  check(DE.isSeen(nil, "JOLTEON"), "no save: everything seen")
end

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
