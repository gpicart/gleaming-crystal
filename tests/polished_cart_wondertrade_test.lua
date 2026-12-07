-- Polished's Wonder Trade (cart/runtime/WonderTrade.lua) without the ROM: the
-- species by level, the trainer, the ball, the personality, the Pokerus, the
-- swap and the egg case.  The real run is cart/tests/drivers/wondertrade.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local WT = require("cart.runtime.WonderTrade")
local Stats = require("cart.runtime.battle.Stats")
local FieldAbilities = require("cart.runtime.battle.FieldAbilities")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- A roller that answers a script of values, in order.
local function script(values)
  local i = 0
  return function(n)
    i = i + 1
    local v = values[i]
    if v == nil then error("the script ran out at " .. i) end
    assert(v < n, ("roll %d: %d is not under %d"):format(i, v, n))
    return v
  end
end

-- ValidPokemonLevels' rule: min <= level <= max, not the given species.
local rows = {
  { species = "BULBASAUR", min = 1, max = 15 },
  { species = "IVYSAUR", min = 16, max = 31 },
  { species = "EGG", min = 255, max = 255 },
  { species = "PIDGEY", min = 1, max = 17 },
}
eq(WT.pickSpecies(rows, 10, "PIDGEY", script({ 1, 2, 3, 0 })), "BULBASAUR",
  "Ivysaur too high, Egg never, Pidgey is the given one, then Bulbasaur")
eq(WT.pickSpecies(rows, 16, "PIDGEY", script({ 1 })), "IVYSAUR", "16 is Ivysaur's min")
eq(WT.pickSpecies(rows, 15, "PIDGEY", script({ 0 })), "BULBASAUR", "15 is Bulbasaur's max")
eq(WT.pickSpecies(rows, 10, "X", script({ 0, 3 }), function(id) return id ~= "BULBASAUR" end), "PIDGEY",
  "a species the engine lacks is rerolled")

-- The trainer: the high byte's parity picks the list, the low byte the row.
local ui = { otNames = { { "Red", "Blue", "Green" }, { "Kris", "Lyra", "Ethan" } } }
local id, name = WT.trainer(ui, script({ 4, 1 }))
eq(id, 4 * 256 + 1, "the ID is big-endian")
eq(name, "Blue", "an even high byte: the first list")
id, name = WT.trainer(ui, script({ 7, 2 }))
eq(name, "Ethan", "an odd one: the second")

-- The ball.
local order = { "NO_ITEM", "POKE_BALL", "GREAT_BALL", "ULTRA_BALL", "MASTER_BALL", "SAFARI_BALL",
  "LEVEL_BALL" }
eq(WT.ball(order, script({ 21 })), "POKE_BALL", "21 and up is a Poke Ball")
eq(WT.ball(order, script({ 43 })), "POKE_BALL", "43 too")
eq(WT.ball(order, script({ 0 })), "GREAT_BALL", "0 is ball 2, the Great Ball")
eq(WT.ball(order, script({ 2, 3, 1 })), "ULTRA_BALL", "the Master and Safari Balls are rerolled")
eq(WT.ball(order, script({ 4 })), "LEVEL_BALL", "4 is ball 6")

-- The personality.
local p = WT.personality(Stats, script({ 3, 2, 0, 0x3f, 1 }))
eq(p.nature, Stats.natureName(3), "RandomRange(NUM_NATURES)")
eq(p.abilitySlot, 3, "RandomRange(3) + 1: the hidden ability")
eq(p.shiny, true, "0 then under $40 is shiny")
eq(p.femaleBit, true, "the gender bit")
p = WT.personality(Stats, script({ 0, 0, 0, 0x40, 0 }))
eq(p.shiny, false, "$40 is not")
eq(p.abilitySlot, 1, "slot 1")
p = WT.personality(Stats, script({ 0, 1, 5, 0 }))
eq(p.shiny, false, "a first byte that is not 0 skips the second")
eq(WT.female(true, "GENDER_F0"), false, "a male-only species stays male")
eq(WT.female(false, "GENDER_F100"), true, "a female-only one female")
eq(WT.female(true, "GENDER_UNKNOWN"), false, "genderless")
eq(WT.female(true, "GENDER_F50"), true, "otherwise the bit")

-- GivePokerusToWonderTradeMon.
eq(WT.pokerus(script({ 1 })), nil, "Random not 0: none")
eq(WT.pokerus(script({ 0, 0x20 })), nil, "hRandomAdd $20: none")
eq(WT.pokerus(script({ 0, 0x1f, 3 })), 4 * 16 + 4, "strain 4, four days")

-- The held item: GetScaledItemReward over the trade's own tables.
local base, rare = {}, {}
for i = 1, 18 do base[i] = "B" .. i end
for i = 1, 11 do rare[i] = "R" .. i end
eq(FieldAbilities.scaledItem(5, base, rare, script({ 99 })), "B1", "Lv5, a roll of 99: the first")
eq(FieldAbilities.scaledItem(25, base, rare, script({ 5 })), "B11", "Lv25 starts at 3, +8 under 6")
eq(FieldAbilities.scaledItem(25, base, rare, script({ 1, 200 })), "R3", "the rare table")
eq(FieldAbilities.pickupItem(1, script({ 99 })), FieldAbilities.PICKUP_BASE[1], "Pickup still reads its own")

-- The swap.
local made = {}
local Mon = {
  new = function(_data, species, level, opts)
    local m = { species = species, level = level, dvs = opts.dvs, nickname = opts.nickname, maxHp = 30, hp = 30 }
    made[#made + 1] = m
    return m
  end,
}
local function ctx(party, rolls)
  return {
    data = { pokemon = { PIDGEY = {}, BULBASAUR = {}, RATTATA = {} } },
    save = { party = party },
    ui = { levels = rows, otNames = ui.otNames, baseItems = base, rareItems = rare },
    Mon = Mon, Stats = Stats, itemOrder = order,
    species = function(sp) return ({ BULBASAUR = { gender = "GENDER_F12_5", hatch = "HATCH_MEDIUM_SLOW" },
      PIDGEY = { gender = "GENDER_F50", hatch = "HATCH_MEDIUM_SLOW" } })[sp] end,
    scaledItem = FieldAbilities.scaledItem,
    eggSteps = function(record) return ({ HATCH_MEDIUM_SLOW = 4 })[record.hatch] * 5 + 5 end,
    random = script(rolls),
  }
end
local rattata = { species = "RATTATA", level = 8 }
local pidgey = { species = "PIDGEY", level = 9 }
local party = { pidgey, rattata }
-- species 0 (Bulbasaur), ID 2/0, ball 30, DVs, nature 1, slot 0, not shiny
-- (5), gender 1, item roll 99, no Pokerus (9).
local given, received = WT.make(ctx(party, { 0, 2, 0, 30, 0xab, 0xcd, 0xef, 1, 0, 5, 1, 99, 9 }), 1)
eq(given, pidgey, "the given mon")
eq(received.species, "BULBASAUR", "a Bulbasaur")
eq(received.level, 9, "at the given mon's level")
eq(party[1] == rattata and party[2] == received and #party == 2, true, "the party closes up and it goes on the end")
eq(received.otName, "Red", "the trainer")
eq(received.otId, 512, "and the ID")
eq(received.caught.ball, "POKE_BALL", "the ball")
eq(received.caught.level, 0, "met in a trade")
eq(received.dvs.hp .. received.dvs.attack .. received.dvs.specialDefense, "101115", "the three bytes' DVs")
eq(received.dvs.nature, Stats.natureName(1), "the nature")
eq(received.dvs.female, true, "the gender bit, for a species with both")
eq(received.item, "B1", "the held item")
eq(received.pokerus, nil, "no Pokerus")
eq(received.isEgg, nil, "no egg")
eq(received.hp, 30, "full HP")

-- An Egg for an Egg.
local egg = { species = "PIDGEY", level = 1, isEgg = true }
party = { egg }
given, received = WT.make(ctx(party, { 3, 0, 0, 30, 0, 0, 0, 0, 0, 5, 0, 9 }), 1)
eq(received.species, "PIDGEY", "an egg's own species is not the given one (wCurPartySpecies is EGG)")
eq(received.isEgg, true, "an egg back")
eq(received.nickname, "Egg", "named Egg")
eq(received.hp, 0, "no HP")
eq(received.eggSteps, 25, "(hatch + 1) * 5 cycles")
eq(received.item, nil, "no item")

print(("polished_cart_wondertrade_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
