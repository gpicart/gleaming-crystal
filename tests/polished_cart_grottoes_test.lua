-- Polished's hidden grottoes (cart/runtime/Grottoes.lua) on stand-in data in
-- encounters.lua's shape: the weighted tables, the roll's three kinds, the
-- first grotto's Pokemon, the rare item, the daily reset and a kept roll.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Grottoes = dofile("cart/runtime/Grottoes.lua")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- data/events/hidden_grottoes/probabilities.asm and the Route 32 row.
local data = {
  grottoes = {
    { id = "HIDDENGROTTO_ROUTE_32", warp = 5, item = "EVERSTONE", level = 5, mons = {
      { species = "MAREEP" }, { species = "WOOPER" }, { species = "EKANS", form = "ARBOK_JOHTO_FORM" },
      { species = "GASTLY" } } },
  },
  mons = { total = 40, rows = { { chance = 15, value = 0 }, { chance = 15, value = 1 },
    { chance = 8, value = 2 }, { chance = 2, value = 3 } } },
  items = { total = 160, rows = { { chance = 50, value = "POKE_BALL" }, { chance = 20, value = "GREAT_BALL" },
    { chance = 8, value = "ULTRA_BALL" }, { chance = 25, value = "POTION" }, { chance = 10, value = "SUPER_POTION" },
    { chance = 4, value = "HYPER_POTION" }, { chance = 25, value = "REPEL" }, { chance = 10, value = "SUPER_REPEL" },
    { chance = 4, value = "MAX_REPEL" }, { chance = 4, value = "ITEM_FROM_MEM" } } },
  hiddenItems = { total = 160, rows = { { chance = 99, value = "MULCH" }, { chance = 30, value = "TINYMUSHROOM" },
    { chance = 10, value = "BIG_MUSHROOM" }, { chance = 1, value = "BALMMUSHROOM" }, { chance = 8, value = "SILVER_LEAF" },
    { chance = 8, value = "GOLD_LEAF" }, { chance = 1, value = "RARE_CANDY" }, { chance = 2, value = "PP_UP" },
    { chance = 1, value = "PP_MAX" } } },
}

-- A random that answers a queue, then 0.
local function queue(...)
  local list = { ... }
  return function(n)
    local v = table.remove(list, 1) or 0
    assert(v < n, ("roll %d out of range %d"):format(v, n))
    return v
  end
end

-- The weighted tables.
eq(Grottoes.entry(data.mons, queue(0)), 0, "roll 0: the first common mon")
eq(Grottoes.entry(data.mons, queue(14)), 0, "roll 14: still the first")
eq(Grottoes.entry(data.mons, queue(15)), 1, "roll 15: the second")
eq(Grottoes.entry(data.mons, queue(37)), 2, "roll 37: the uncommon one")
eq(Grottoes.entry(data.mons, queue(38)), 3, "roll 38: the rare one")
eq(Grottoes.entry(data.items, queue(156)), "ITEM_FROM_MEM", "the last item row")
eq(Grottoes.entry(data.hiddenItems, queue(159)), "PP_MAX", "the last hidden item row")

-- The roll.
local saw = false
local function sawFirst() return saw end
local function setSaw() saw = true end
local first = Grottoes.roll(data, 1, queue(38), sawFirst, setSaw)
eq(first.type, Grottoes.POKEMON, "the first grotto ever is a Pokemon")
eq(first.species, "GASTLY", "the rare slot on a roll of 38")
eq(first.form, nil, "Gastly has no form")
check(saw, "and the first grotto is now seen")
eq(Grottoes.roll(data, 1, queue(0, 15), sawFirst, setSaw).species, "WOOPER", "a 0 in 5: a Pokemon")
eq(Grottoes.roll(data, 1, queue(0, 29), sawFirst, setSaw).species, "WOOPER", "roll 29: the last of the second slot")
local ekans = Grottoes.roll(data, 1, queue(0, 37), sawFirst, setSaw)
eq(ekans.form, "ARBOK_JOHTO_FORM", "the uncommon slot keeps its form in the save")
local item = Grottoes.roll(data, 1, queue(1, 0), sawFirst, setSaw)
eq(item.type, Grottoes.ITEM, "1 in 5 (odd): an item ball")
eq(item.item, "POKE_BALL", "the first item row")
eq(Grottoes.roll(data, 1, queue(3, 157), sawFirst, setSaw).item, "EVERSTONE", "ITEM_FROM_MEM is the grotto's rare item")
local hidden = Grottoes.roll(data, 1, queue(2, 100), sawFirst, setSaw)
eq(hidden.type, Grottoes.HIDDEN_ITEM, "2 in 5 (even): a hidden item")
eq(hidden.item, "TINYMUSHROOM", "roll 100: past the Mulch")
eq(Grottoes.roll(data, 1, queue(4, 0), sawFirst, setSaw).type, Grottoes.HIDDEN_ITEM, "4 in 5: a hidden item")
eq(Grottoes.roll(data, 9, queue(0), sawFirst, setSaw), nil, "no such grotto")

-- The special: a kept roll, the daily reset, an emptied grotto.
local st = { contents = {}, current = 1 }
local kind, grotto = Grottoes.initialize(st, data, 100, queue(1, 0), sawFirst, setSaw)
eq(kind, Grottoes.ITEM, "the first visit rolls")
eq(grotto and grotto.warp, 5, "and gives the warp back")
eq(Grottoes.initialize(st, data, 100, queue(0, 0), sawFirst, setSaw), Grottoes.ITEM, "the same day keeps it")
st.contents[1] = { type = Grottoes.EMPTY }
eq(Grottoes.initialize(st, data, 100, queue(0, 0), sawFirst, setSaw), Grottoes.EMPTY,
  "an emptied grotto stays empty that day")
eq(Grottoes.initialize(st, data, 101, queue(0, 0), sawFirst, setSaw), Grottoes.POKEMON, "a new day rolls again")
eq(st.day, 101, "the day is kept")
eq(Grottoes.current(st).species, "MAREEP", "the content")
st.current = nil
eq(Grottoes.initialize(st, data, 101, queue(), sawFirst, setSaw), Grottoes.UNDEFINED, "no grotto chosen: undefined")

-- The save's state.
local save = {}
local s = Grottoes.state(save)
check(save.cartGrottoes == s and type(s.contents) == "table", "the state lives in the save")
eq(Grottoes.state(save), s, "and is the same table again")
eq(Grottoes.state(nil), nil, "no save, no state")

print(("polished cart grottoes: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
