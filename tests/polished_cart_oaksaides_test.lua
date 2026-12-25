-- Prof. Oak's Route 38 aide gives a Soothe Bell in place of the Linking Cord
-- (cart/runtime/OaksAides.lua), Celadon 4F no longer sells the Cord
-- (Items.NOT_SOLD), and the Pokedex's 50% prize gives a Dusk Stone in its
-- place and its 100% prize suits the post-game (CompletionPrizes.lua).  Without the ROM.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local PLACE = require("cart.runtime.RomPlaces").keys
local EXPLAIN = PLACE["ProfOaksAide2Script.Explain#1"]

local OaksAides = require("cart.runtime.OaksAides")
local Items = require("cart.runtime.Items")
local Prizes = require("cart.runtime.CompletionPrizes")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ---------------------------------------------------------------- the aide
-- Polished's numbers (constants/item_constants.asm): Soothe Bell $95,
-- Linking Cord $e0, Exp. Share $78.
local items = { SOOTHE_BELL = { index = 0x95 }, LINKING_CORD = { index = 0xe0 }, EXP_SHARE = { index = 0x78 } }
local give = { op = "verbosegiveitem", item = 0xe0, quantity = 1, args = { 0xe0, 1 } }
local other = { op = "verbosegiveitem", item = 0x78, quantity = 1, args = { 0x78, 1 } }
local scripts = {
  ["1e:5504"] = { { op = "writetext", text = "1e:5602" }, give, { op = "iffalse", script = "1e:5513" } },
  ["2a:561f"] = { other },
}
local texts = {
  -- A stand-in for the ROM's line: it names the Linking Cord.
  [EXPLAIN] = "A stand-in line\nabout the\fLinking Cord.{DONE}",
  ["1e:5602"] = "Let's see…\nGreat job!{DONE}",
}
local rows, lines = OaksAides.apply(scripts, texts, items)
eq(rows, 1, "one gift row changed")
eq(lines, 1, "one line changed")
eq(give.item, 0x95, "the aide gives the Soothe Bell")
eq(give.args[1], 0x95, "in the row's operands too")
eq(give.quantity, 1, "one of it")
eq(other.item, 0x78, "the Ilex aide's Exp. Share stays")
check(texts[EXPLAIN]:find("Soothe Bell", 1, true) and not texts[EXPLAIN]:find("Linking", 1, true),
  "the explanation names the Soothe Bell")
check(texts[EXPLAIN]:sub(-6) == "{DONE}", "and ends as the ROM's line did")
for line in texts[EXPLAIN]:gsub("{DONE}", ""):gmatch("[^\n\f]+") do
  check(#(line:gsub("[\128-\191]", "")) <= 18, "a line fits the box: " .. line)
end
eq(texts["1e:5602"], "Let's see…\nGreat job!{DONE}", "the other lines stay")
rows, lines = OaksAides.apply(scripts, texts, items)
eq(rows + lines, 0, "twice changes nothing")
eq(select(1, OaksAides.apply(nil, texts, items)), 0, "no scripts, nothing")

-- ---------------------------------------------------------------- the mart
local lists = Items.martLists({ lists = {
  { id = "MART_CELADON_4F", items = { { item = "POKE_DOLL" }, { item = "ICE_STONE" },
    { item = "LINKING_CORD" }, { item = "EXP_SHARE" } } },
} })
eq(#lists[0], 3, "Celadon 4F sells three of its four")
for _, id in ipairs(lists[0]) do check(id ~= "LINKING_CORD", "no Linking Cord: " .. id) end
eq(lists[0][3], "EXP_SHARE", "the rest in their order")

-- ---------------------------------------------------------------- the prize
local half = {}
for _, row in ipairs(Prizes.ROWS.dex[50].items) do half[row[1]] = row[2] end
check(half.LINKING_CORD == nil, "the 50% prize has no Linking Cord")
eq(half.DUSK_STONE, 1, "a Dusk Stone in its place")
check(half.SUN_STONE and half.MOON_STONE and half.LUCKY_EGG, "beside the Sun Stone, the Moon Stone and the Lucky Egg")

-- The 100% prize: for the post-game, not for catching.
local full = { bp = Prizes.ROWS.dex[100].bp }
for _, row in ipairs(Prizes.ROWS.dex[100].items) do full[row[1]] = row[2] end
check(full.MASTER_BALL == nil, "100%: no Master Ball, nothing is left to catch")
eq(full.GOLD_BOTTLE_CAP, 3, "100%: three Gold Bottle Caps")
eq(full.ABILITYPATCH, 3, "100%: three Ability Patches")
eq(full.bp, 100, "100%: 100 BP")

print(("oak's aides: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
