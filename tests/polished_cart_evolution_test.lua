-- The cart's evolution methods (cart/runtime/Evolutions.lua) on stand-in mons.
-- The real cache's run is cart/tests/drivers/evolve.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Evolutions = dofile("cart/runtime/Evolutions.lua")
local M = Evolutions.METHODS

local checks = require("tests.polished_harness").new()
local check = checks.check

local function known() return true end
local function row(species, r) return assert(Evolutions.row(species, r, known)) end

-- Rows.
local cord = row("KADABRA", { method = "EVOLVE_TRADE", into = "ALAKAZAM", item = "LINKING_CORD" })
local kings = row("POLIWHIRL", { method = "EVOLVE_TRADE", into = "POLITOED", item = "KINGS_ROCK" })
local up = Evolutions.row("PORYGON", { method = "EVOLVE_TRADE", into = "PORYGON2", item = "UPGRADE" }, known,
  function(id) return id == "UPGRADE" and "UP_GRADE" or id end)
check(up.item == "UP_GRADE", "a row's item is the engine's id")
check(not Evolutions.row("X", { method = "EVOLVE_ITEM", into = "Y", item = "Z" },
  function(kind) return kind ~= "items" end), "a row with an item the engine lacks is dropped")
local umbreon = row("EEVEE", { method = "EVOLVE_HAPPINESS", into = "UMBREON", time = "TR_EVENITE" })
check(umbreon.time == "NITE", "TR_EVENITE is the registry's NITE")
local leafeon = row("EEVEE", { method = "EVOLVE_LOCATION", into = "LEAFEON", landmark = "ILEX_FOREST" })
local mamo = row("PILOSWINE", { method = "EVOLVE_MOVE", into = "MAMOSWINE", move = "ANCIENTPOWER" })
local mantine = row("MANTYKE", { method = "EVOLVE_PARTY", into = "MANTINE", party = "REMORAID" })
local weavile = row("SNEASEL", { method = "EVOLVE_HOLDING", into = "WEAVILE", item = "RAZOR_CLAW", time = "TR_EVENITE" })
check(leafeon.landmark == nil, "the landmark is kept beside the row, not in it")

-- The Linking Cord rows: level 37.
local kadabra = { species = "KADABRA", level = 36 }
check(not M.EVOLVE_TRADE.check(cord, kadabra, {}), "Kadabra at 36 does not evolve")
kadabra.level = 37
check(M.EVOLVE_TRADE.check(cord, kadabra, {}), "Kadabra at 37 evolves")
check(not M.EVOLVE_TRADE.check(cord, kadabra, { force = true, item = "MOON_STONE" }), "not from a stone")
check(not M.EVOLVE_TRADE.check(cord, kadabra, { force = true, item = "LINKING_CORD" }), "nor from the cord")
kadabra.item = "EVERSTONE"
check(not M.EVOLVE_TRADE.check(cord, kadabra, {}), "an Everstone stops it")

-- The item rows: used like a stone, or held on a real trade.
local poliwhirl = { species = "POLIWHIRL", level = 30 }
check(not M.EVOLVE_TRADE.check(kings, poliwhirl, {}), "a King's Rock row does not evolve by level")
check(M.EVOLVE_TRADE.check(kings, poliwhirl, { force = true, item = "KINGS_ROCK" }), "a King's Rock used on it")
check(not M.EVOLVE_TRADE.check(kings, poliwhirl, { force = true, item = "METAL_COAT" }), "not another item")
poliwhirl.item = "KINGS_ROCK"
local ok, _, eats = M.EVOLVE_TRADE.check(kings, poliwhirl, { link = true })
check(ok and eats, "a real trade with it held, and the item is used up")

-- Happiness by period.
local eevee = { species = "EEVEE", happiness = 160 }
check(M.EVOLVE_HAPPINESS.check(umbreon, eevee, { timeOfDay = "EVE" }), "Umbreon in the evening (EVE is night)")
check(not M.EVOLVE_HAPPINESS.check(umbreon, eevee, { timeOfDay = "DAY" }), "not by day")
eevee.happiness = 159
check(not M.EVOLVE_HAPPINESS.check(umbreon, eevee, { timeOfDay = "NITE" }), "159 is not enough")

-- Location, move, party, holding.
check(M.EVOLVE_LOCATION.check(leafeon, { species = "EEVEE" }, { landmark = "ILEX_FOREST" }), "Leafeon in Ilex Forest")
check(not M.EVOLVE_LOCATION.check(leafeon, { species = "EEVEE" }, { landmark = "ROUTE_34" }), "not on Route 34")
-- Two rows of one method into one species (data/pokemon/evos_attacks.asm:
-- Magneton evolves in Magnet Tunnel and in Dim Cave): both landmarks hold.
local magnezone = row("MAGNETON", { method = "EVOLVE_LOCATION", into = "MAGNEZONE", landmark = "MAGNET_TUNNEL" })
row("MAGNETON", { method = "EVOLVE_LOCATION", into = "MAGNEZONE", landmark = "DIM_CAVE" })
local magneton = { species = "MAGNETON" }
check(M.EVOLVE_LOCATION.check(magnezone, magneton, { landmark = "MAGNET_TUNNEL" }), "Magnezone in Magnet Tunnel")
check(M.EVOLVE_LOCATION.check(magnezone, magneton, { landmark = "DIM_CAVE" }), "Magnezone in Dim Cave")
check(not M.EVOLVE_LOCATION.check(magnezone, magneton, { landmark = "ROUTE_10" }), "not on Route 10")
check(M.EVOLVE_MOVE.check(mamo, { species = "PILOSWINE", moves = { { id = "ANCIENTPOWER" } } }),
  "Mamoswine knowing the move")
check(not M.EVOLVE_MOVE.check(mamo, { species = "PILOSWINE", moves = { { id = "TACKLE" } } }), "not without it")
local mantyke = { species = "MANTYKE" }
check(M.EVOLVE_PARTY.check(mantine, mantyke, { party = { mantyke, { species = "REMORAID" } } }),
  "Mantine with a Remoraid")
check(not M.EVOLVE_PARTY.check(mantine, mantyke, { party = { mantyke } }), "not alone")
local sneasel = { species = "SNEASEL", item = "RAZOR_CLAW" }
ok, _, eats = M.EVOLVE_HOLDING.check(weavile, sneasel, { timeOfDay = "NITE" })
check(ok and eats, "Weavile holding the claw at night, the claw used up")
check(not M.EVOLVE_HOLDING.check(weavile, sneasel, { timeOfDay = "MORN" }), "not in the morning")

-- Evolution.apply: a trade row not traded keeps the held item; the
-- evolution move comes first.
local calls = {}
local Fake = {
  apply = function(_, mon, entry) calls[#calls + 1] = entry.method; return { species = entry.into, item = mon.item } end,
  learnedOnEvolve = function() return { "LEVEL_MOVE" } end,
}
Evolutions.patch(Fake)
local evolved = Fake.apply({}, { item = "LEFTOVERS" }, kings)
check(calls[1] == "EVOLVE_ITEM" and evolved.item == "LEFTOVERS", "a used King's Rock leaves the held item")
evolved = Fake.apply({}, { item = "RAZOR_CLAW" }, weavile)
check(evolved.item == nil, "EVOLVE_HOLDING eats the item")
Evolutions.state.evolutionMoves.RAICHU = "THUNDERBOLT"
local learned = Fake.learnedOnEvolve({}, "RAICHU", 20, { moves = {} })
check(learned[1] == "THUNDERBOLT" and learned[2] == "LEVEL_MOVE", "the evolution move first")
learned = Fake.learnedOnEvolve({}, "RAICHU", 20, { moves = { { id = "THUNDERBOLT" } } })
check(#learned == 1, "not when it is known")

-- A row's form (evo_data's fourth byte): the Odd Souvenir's Alolan Raichu;
-- the Thunderstone's plain one keeps the mon's.
local souvenir = row("PIKACHU", { method = "EVOLVE_ITEM", into = "RAICHU", item = "ODD_SOUVENIR",
  form = 2, formName = "ALOLAN_FORM" })
local thunder = row("PIKACHU", { method = "EVOLVE_ITEM", into = "RAICHU", item = "THUNDERSTONE", form = 1 })
check(Evolutions.formOf("PIKACHU", souvenir) == "ALOLAN_FORM", "the Odd Souvenir's row names the Alolan form")
check(Evolutions.formOf("PIKACHU", thunder) == nil, "the Thunderstone's does not")
evolved = Fake.apply({}, { species = "PIKACHU" }, souvenir)
check(evolved.form == "ALOLAN_FORM", "the evolved Raichu is Alolan")
evolved = Fake.apply({}, { species = "PIKACHU" }, thunder)
check(evolved.form == nil, "the Thunderstone's Raichu is plain")
check(require("cart.runtime.Forms").take("RAICHU") == false, "no form is left pending")

print(("polished_cart_evolution_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
