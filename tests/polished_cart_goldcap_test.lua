-- Phase 30, PR 1: the Gold Bottle Cap (cart/runtime/GoldCap.lua), its
-- item record and icon, Mr. Hyper's ALL, the house's trainer under CASUAL,
-- the caps owed to an old save.
--   luajit tests/polished_cart_goldcap_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart gold cap")
local check, eq = S.check, S.eq

-- No stat formula here: the restat is a stand-in.
local restats = 0
package.loaded["cart.runtime.battle.Identity"] = { restat = function() restats = restats + 1 end }

local GoldCap = require("cart.runtime.GoldCap")
local Items = require("cart.runtime.Items")
local ItemIcon = require("cart.runtime.ui.ItemIcon")
local Celadon = require("cart.runtime.Celadon")
local People = require("cart.runtime.GoldenrodPeople")
local Services = require("cart.runtime.HouseServices")
local Prizes = require("cart.runtime.CompletionPrizes")

local CASUAL = { gleamingOptions = { casual = true } }
local function bag(t) return function(id) return t[id] or 0 end end

-- ------------------------------------------------------------ the rule
eq(GoldCap.spendFor({}, bag({ BOTTLE_CAP = 5 })), nil, "without CASUAL a Bottle Cap trains no six")
eq(GoldCap.spendFor({}, bag({ GOLD_BOTTLE_CAP = 1 })), "GOLD_BOTTLE_CAP", "a gold cap does")
eq(GoldCap.spendFor(CASUAL, bag({ BOTTLE_CAP = 1, GOLD_BOTTLE_CAP = 1 })), "BOTTLE_CAP",
  "with CASUAL the ordinary cap is spent first")
eq(GoldCap.spendFor(CASUAL, bag({ GOLD_BOTTLE_CAP = 1 })), "GOLD_BOTTLE_CAP", "then the gold one")
eq(GoldCap.spendFor(CASUAL, bag({})), nil, "no cap, nothing")

-- ------------------------------------------------------------ the item
local polished = {
  BOTTLE_CAP = { index = 228, name = "Bottle Cap", price = 100, pocket = "ITEM",
    fieldMenu = "ITEMMENU_NOUSE", battleMenu = "ITEMMENU_NOUSE", description = "A shiny, rare\nbottle cap." },
  POTION = { index = 18, name = "Potion", price = 200, pocket = "MEDICINE" },
}
local records = Items.records(polished, {}, function() return nil end)
local gold, at, capAt
for i, e in ipairs(records) do
  if e.id == "GOLD_BOTTLE_CAP" then gold, at = e.record, i end
  if e.id == "BOTTLE_CAP" then capAt = i end
end
check(gold ~= nil, "the Gold Bottle Cap is registered")
check(at > capAt, "after Polished's items, so no index of theirs moves")
eq(gold.name, "Gold Cap", "its name fits the bag's column")
check(#gold.name <= 12, "twelve letters at most")
eq(gold.price, 100, "the Bottle Cap's price")
eq(gold.pocket, "ITEM", "the ITEM pocket")
eq(gold.fieldMenu, "ITEMMENU_NOUSE", "not used from the bag")
eq(gold.polishedId, nil, "not one of Polished's")
for line in gold.description:gmatch("[^\n]+") do check(#line <= 18, "description line fits: " .. line) end
local ui = { itemIcons = { BOTTLE_CAP = "BottleCapIcon" }, itemColors = { BOTTLE_CAP = { { 1, 1, 1 }, { 2, 2, 2 } } } }
local icon = ItemIcon.lookup(ui, {}, gold)
eq(icon and icon.label, "BottleCapIcon", "the Bottle Cap's picture")
eq(icon and icon.colors[2][1], 255, "in gold")

-- ------------------------------------------------------------ Mr. Hyper's ALL
local function mon(level, trained)
  return { species = "QUILAVA", level = level, dvs = { hyperTrained = trained }, statExp = {} }
end
local m = mon(50, { hp = true })
local keys = Celadon.hyperTrainAll(m, "modern", {})
eq(keys and #keys, 5, "level 50, Modern: the five not trained yet")
check(m.dvs.hyperTrained.speed and m.dvs.hyperTrained.specialDefense, "all marked")
local none, why = Celadon.hyperTrainAll(mon(30, {}), "modern", {})
eq(none, nil, "level 30: nothing")
eq(why, "level", "his level rule")
none, why = Celadon.hyperTrainAll(m, "modern", {})
eq(why, "already", "all done: already")
for _, k in ipairs({ "hyperAll", "hyperAllCasual" }) do
  for line in Celadon.TEXT[k]:gsub("\v", "\n"):gmatch("[^\n]+") do check(#line <= 18, k .. " fits: " .. line) end
end

-- His script's item rows become the cart's.
local scripts = {
  ["46:7e21"] = { { op = "checkitem", item = 228 }, { op = "special", special = "Special_HyperTrain" },
    { op = "takeitem", item = 228, quantity = 1 } },
  other = { { op = "checkitem", item = 228 } },
}
eq(GoldCap.patchScripts(scripts), 2, "two rows in his script")
eq(scripts["46:7e21"][1].op, GoldCap.CHECK_OP, "checkitem: the cart's")
eq(scripts["46:7e21"][3].op, GoldCap.TAKE_OP, "takeitem: the cart's")
eq(scripts.other[1].op, "checkitem", "nobody else's")

-- ------------------------------------------------------------ the brother's TRAIN
local shown, taken = {}, {}
local vm = { showRaw = function(_, t) shown[#shown + 1] = t end, setStringBuffer = function() end }
package.loaded["src.script.gen2.Specials"] = { shared = {
  selectMon = function() return 1, mon(5, {}) end,
} }
local function env(save, caps)
  return { save = function() return save end, count = bag(caps), take = function(id) taken[#taken + 1] = id end,
    data = function() return {} end, name = function() return "Q" end }
end
eq(People.hyperTrain(vm, env({}, { BOTTLE_CAP = 2 }), "none"), "nocaps", "no CASUAL, Bottle Caps: no")
eq(People.hyperTrain(vm, env({}, { GOLD_BOTTLE_CAP = 1 })), "trained", "a gold cap: trained")
eq(taken[#taken], "GOLD_BOTTLE_CAP", "the gold cap spent")
eq(People.hyperTrain(vm, env(CASUAL, { BOTTLE_CAP = 1, GOLD_BOTTLE_CAP = 1 })), "trained", "CASUAL: trained")
eq(taken[#taken], "BOTTLE_CAP", "the ordinary cap spent first")

-- ------------------------------------------------------------ the house's trainer
local save = { gleamingHouse = { owned = true }, gleamingOptions = { casual = true } }
check(Services.casualTrainer(save), "CASUAL and a house: the trainer is given")
check(Services.has(save, "trainer"), "and kept")
check(not Services.casualTrainer(save), "only once")
save.gleamingOptions.casual = false
check(Services.has(save, "trainer"), "CASUAL off: he stays")
check(not Services.casualTrainer({ gleamingHouse = { owned = true } }), "no CASUAL: no free trainer")
check(not Services.casualTrainer({ gleamingOptions = { casual = true } }), "no house: no trainer")
for _, k in ipairs({ "trainerNoGold", "agentCasual" }) do
  for line in Services.TEXT[k]:gsub("[\v\f]", "\n"):gmatch("[^\n]+") do check(#line <= 18, k .. " fits: " .. line) end
end

-- ------------------------------------------------------------ old saves
local old = { gleamingCup = { wins = 3 }, gleamingPrizes = { [25] = true, [75] = true }, gleamingFinale = { won = 4 } }
eq(GoldCap.earned(old), 5, "three cups, 75%, the summit: five")
eq(GoldCap.count(old), 5, "owed on the first load")
old.gleamingCup.wins = 4
eq(GoldCap.count(old), 5, "counted once: a cup won after does not count again")
check(Prizes.pending(old, 0), "Elm has something")
local said, got = {}, {}
eq(Prizes.giveOwed(old, { say = function(t) said[#said + 1] = t end,
  giveItem = function(id, n) got[#got + 1] = id .. "x" .. n return "Gold Cap", true end }), 5, "five given")
eq(got[1], "GOLD_BOTTLE_CAPx5", "in one go")
eq(said[1], Prizes.TEXT.owed, "with Elm's line")
eq(GoldCap.owed(old), 0, "nothing owed after")
check(not Prizes.pending(old, 0), "nothing waits")
local fresh = {}
eq(GoldCap.count(fresh), 0, "a new game owes nothing")
for line in Prizes.TEXT.owed:gsub("{PLAYER}", "ABCDEFG"):gsub("[\v\f]", "\n"):gmatch("[^\n]+") do
  check(#line <= 18, "owed line fits: " .. line)
end

S.finish()
