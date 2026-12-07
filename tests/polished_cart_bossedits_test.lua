-- Hand edits to Polished's boss rows (cart/runtime/battle/BossEdits.lua).
package.path = "./?.lua;./?/init.lua;" .. package.path
local BossEdits = require("cart.runtime.battle.BossEdits")
local checks = require("tests.polished_harness").new()
local eq = checks.eq

local function trainers()
  local function r(species, item, moves) return { species = species, item = item, moves = moves } end
  return { classes = {
    KOGA = { trainers = {
      [1] = { party = { r("VENOMOTH"), r("CLODSIRE"), r("FORRETRESS", "SILK_SCARF", { "PROTECT", "EXPLOSION" }) } },
      [2] = { party = { r("TENTACRUEL"), r("FORRETRESS", "SILK_SCARF", { "PROTECT", "EXPLOSION" }) } },
    } },
    CHAMPION = { trainers = { [1] = { party = {
      r("GYARADOS"), r("DRAGONITE", nil, { "HYPER_BEAM" }),
      r("KINGDRA", nil, { "FOCUS_ENERGY", "DRAGON_PULSE", "SURF", "HYPER_BEAM" }),
      r("AERODACTYL", nil, { "AERIAL_ACE", "ANCIENTPOWER", "ROCK_SLIDE", "GIGA_IMPACT" }),
      r("CHARIZARD", nil, { "FLAMETHROWER", "HYPER_BEAM", "FOCUS_BLAST", "DRAGON_PULSE" }),
    } } } },
    RED = { trainers = { [1] = { party = {
      r("PIKACHU"), r("ESPEON"), r("SNORLAX"),
      { level = 87, species = "OMASTAR", item = "WISE_GLASSES", evs = { hp = 1 }, formId = 0,
        personality = { nature = "MODEST", abilitySlot = 2, raw = 15 } },
      { level = 87, species = "GYARADOS", item = "QUICK_CLAW", evs = { hp = 2 }, formId = 0,
        personality = { nature = "ADAMANT", abilitySlot = 3, raw = 131 } },
      r("CHARIZARD"),
    } } } },
    LEAF = { trainers = { [1] = { party = {
      { level = 96, species = "LAPRAS" }, { level = 100, species = "VENUSAUR" },
      { level = 98, species = "MOLTRES" }, { level = 95, species = "SYLVEON" },
      { level = 98, species = "AERODACTYL" }, { level = 99, species = "MEW" },
    } } } },
  } }
end

local t = trainers()
eq(BossEdits.prepare(t), 13, "thirteen edits")
eq(t.classes.KOGA.trainers[1].party[3].item, "LEFTOVERS", "Koga 1 Forretress: Leftovers")
eq(t.classes.KOGA.trainers[2].party[2].item, "LEFTOVERS", "Koga 2 Forretress: Leftovers")
local p = t.classes.CHAMPION.trainers[1].party
eq(p[3].moves[4], "ICE_BEAM", "Kingdra: Ice Beam")
eq(p[4].moves[4], "EARTHQUAKE", "Aerodactyl: Earthquake")
eq(p[5].moves[2], "AIR_SLASH", "Charizard: Air Slash")
eq(p[2].moves[1], "HYPER_BEAM", "Dragonite keeps Hyper Beam")
-- Red has the three Kanto starters (gpicart, 2026-12-04).
local red = t.classes.RED.trainers[1].party
local species = {}
for i, row in ipairs(red) do species[i] = row.species end
eq(table.concat(species, " "), "PIKACHU ESPEON SNORLAX VENUSAUR BLASTOISE CHARIZARD", "Red's six")
eq(red[4].level, 87, "Venusaur: Omastar's level")
eq(red[4].evs.hp, 1, "Venusaur: Omastar's EVs")
eq(red[4].item, "MIRACLE_SEED", "Venusaur: its item")
eq(red[4].moves[1], "GIGA_DRAIN", "Venusaur: its moves")
eq(red[4].personality.abilitySlot, 3, "Venusaur: Thick Fat")
eq(red[5].personality.raw, 0, "Blastoise: not shiny")
eq(red[5].personality.nature, "MODEST", "Blastoise: Modest")
eq(red[5].evs.hp, 2, "Blastoise: Gyarados's EVs")
-- Leaf takes Red's levels, her Venusaur at his ace's 90 (gpicart, 2026-12-07).
local lv = {}
for i, row in ipairs(t.classes.LEAF.trainers[1].party) do lv[i] = row.level end
eq(table.concat(lv, " "), "85 90 87 84 87 88", "Leaf: Red's levels")
eq(BossEdits.prepare(t), 13, "a second call finds them done")
eq(red[4].species, "VENUSAUR", "a second call leaves Venusaur")
t = trainers()
t.classes.KOGA.trainers[1].party[3].species = "PINECO"
eq(BossEdits.prepare(t), 12, "a row that moved is left alone")
eq(BossEdits.prepare({}), 0, "no table: nothing")

print(("polished_cart_bossedits_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
