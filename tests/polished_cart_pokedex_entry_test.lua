-- The Pokedex's entry, redrawn (docs/dev/pokedex-restyle-plan.md, PR 2):
-- cart/runtime/ui/pokedex/EntryView.lua's draw lists, the straight
-- evolution line (DexEvolution.stages), the abilities A walks, and the
-- views ui/Pokedex.lua builds.  Without LOVE.  With POKEPORT_POLISHED_CACHE
-- set, every entry of the ROM is checked to fit the Info tab (decision 2).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local EntryView = require("cart.runtime.ui.pokedex.EntryView")
local DexEvolution = require("cart.runtime.ui.DexEvolution")
local SmallFont = require("cart.runtime.ui.SmallFont")
local Pokedex = require("cart.runtime.ui.Pokedex")

local passed, total = 0, 0
local function check(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end
local function eq(a, b, label)
  check(a == b, label .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")")
end
local function find(list, pred)
  local out = {}
  for _, d in ipairs(list) do if pred(d) then out[#out + 1] = d end end
  return out
end
local function small(list, text)
  return find(list, function(d) return d.small == text end)[1]
end

-- ------------------------------------------------------------ pure parts

local lines = EntryView.textLines("It loves to bask in\nthe sunlight. It",
  "uses the leaf on its\nhead to seek out warm places.")
check(#lines <= 4, "Chikorita's entry on four lines (" .. #lines .. ")")
for _, l in ipairs(lines) do check(SmallFont.width(l) <= EntryView.TEXT_W, "a line fits: " .. l) end
eq(lines[1]:sub(1, 8), "It loves", "the text starts with the first page")
eq(EntryView.maleShare("GENDER_F12_5"), 0.875, "7:1")
check(EntryView.maleShare("GENDER_UNKNOWN") == nil, "genderless")
eq(EntryView.maleShare("GENDER_F100"), 0, "all female")
eq(EntryView.categoryShort("SPECIAL"), "Spec", "special")
eq(EntryView.categoryShort("STATUS"), "Stat", "status")
eq(EntryView.statColour(80), EntryView.COLOURS.green, "80 green")
eq(EntryView.statColour(60), EntryView.COLOURS.yellow, "60 yellow")
eq(EntryView.statColour(59), EntryView.COLOURS.orange, "59 orange")
local cond = EntryView.conditionLines("Lv. 16", 32)
eq(cond[1], "Lv16", "Lv. 16 is Lv16")
cond = EntryView.conditionLines("use Thunderstone or at Ilex Forest", 32)
check(#cond == 2, "a long condition on two lines")
for _, l in ipairs(cond) do check(SmallFont.width(l) <= 32, "a condition line fits: " .. l) end

local bar = EntryView.barLayout("bio", function(p) return p ~= "stats" end)
eq(#bar, 5, "five tabs")
check(bar[3].open and bar[3].w == EntryView.OPEN_W, "Bio open")
check(not bar[2].shown, "Stats dimmed for a seen species")
check(bar[5].x + bar[5].w <= 120, "the tabs end before the number")

-- ------------------------------------------------------------ the tabs
local stats = { hp = 45, attack = 49, defense = 65, specialAttack = 49, specialDefense = 65, speed = 45 }
local function tabs()

local colours = { GRASS = { 120, 200, 80 }, FIRE = { 240, 128, 48 } }
local base = { species = "CHIKORITA", name = "Chikorita", number = 1, caught = true, mini = "m.png",
  miniColors = {}, picColors = {} }
local function view(extra)
  local v = {}
  for k, val in pairs(base) do v[k] = val end
  for k, val in pairs(extra) do v[k] = val end
  return v
end

local list = EntryView.list(view({ page = "info", kind = "Leaf", types = { "GRASS" }, height = "0.9 m",
  weight = "6.4 kg", lines = { "One", "Two" }, footprint = "f.png", charm = true, otherForms = true }), colours)
check(find(list, function(d) return d.tile == "S_INFO" and d.open end)[1], "the Info tab open")
check(find(list, function(d) return d.text == "Chikorita" end)[1], "the name in the game's font")
check(small(list, "Leaf Pok\xc3\xa9mon"), "the category")
check(small(list, "Grass"), "the type pill")
check(find(list, function(d) return d.call == "footprint" end)[1], "the footprint")
check(small(list, "0.9 m") and small(list, "6.4 kg"), "height and weight")
check(small(list, "One") and small(list, "Two"), "the text")
check(small(list, "SEL Shiny") and small(list, "START Form"), "the keys")
check(small(list, "001"), "the number in the bar")
check(find(list, function(d) return d.call == "mini" and d.x == 141 end)[1], "the mini in the bar")

-- Two types too wide for one line beside the footprint: the second pill
-- drops to the next line and Height/Weight move under it.
list = EntryView.list(view({ page = "info", kind = "Rage Monkey", types = { "FIGHTING", "GHOST" },
  height = "1.2 m", weight = "56.0 kg", footprint = "f.png", lines = {} }), colours)
local ghost = find(list, function(d) return d.rect and d.y == 45 + 11 end)[1]
check(ghost, "Fighting/Ghost: the second pill on its own line")
eq(small(list, "Height").y, EntryView.HEIGHT_Y_LOW, "Fighting/Ghost: Height under the pills")
check(small(list, "Height").y >= 45 + 2 * 11, "Fighting/Ghost: Height clear of the second pill")
eq(small(list, "Weight").y, EntryView.HEIGHT_Y_LOW + 9, "Fighting/Ghost: Weight under Height")
check(small(list, "Weight").y + 7 <= EntryView.RULE_Y, "Fighting/Ghost: Weight above the rule")
list = EntryView.list(view({ page = "info", kind = "Iron Snake", types = { "STEEL", "GROUND" },
  height = "9.2 m", weight = "400.0 kg", footprint = "f.png", lines = {} }), colours)
eq(small(list, "Height").y, EntryView.HEIGHT_Y, "Steel/Ground: one line, Height where it was")

list = EntryView.list(view({ page = "info", caught = false, kind = "Leaf", types = { "GRASS" }, lines = { "One" },
  height = "0.9 m" }), colours)
check(not small(list, "Grass") and not small(list, "One"), "seen: no pills, no text")
check(small(list, "?????"), "seen: ?????")
check(not find(list, function(d) return d.glyph == EntryView.BALL end)[1], "seen: no ball")

list = EntryView.list(view({ page = "info", newEntry = true, lines = {} }), colours)
check(small(list, "New") and not small(list, "001"), "the new entry: New in place of the number")

-- Stats: three abilities, the hidden one tagged.
list = EntryView.list(view({ page = "stats", stats = stats, evs = { specialDefense = 1 },
  abilities = { "Overgrow", "Overgrow", "Leaf Guard" }, abilitySlot = 0, abilityDesc = "One\nTwo" }), colours)
check(small(list, "Total 318"), "the total")
check(small(list, "+1"), "the EV yield")
local pills = EntryView.abilityPills({ abilities = { "Overgrow", "Overgrow", "Leaf Guard" }, abilitySlot = 2 })
eq(#pills, 3, "two abilities and the Hidden tag")
eq(pills[2].colour, EntryView.COLOURS.navy, "the picked hidden ability navy")
check(pills[3].tag, "the tag after the hidden one")
check(small(list, "A Next ability"), "A Next ability")
local long, under = EntryView.abilityPills({ abilities = { "Swift Swim", "Water Absorb", "Hydration" },
  abilitySlot = 0 })
check(under > 91 + 11 and long[#long].y > long[1].y, "long names wrap to a second line")
for _, p in ipairs(long) do check(p.x + p.w <= EntryView.RIGHT, "a pill inside the page: " .. p.label) end
list = EntryView.list(view({ page = "stats", stats = stats, abilities = { "Levitate", "Levitate", "Levitate" },
  abilitySlot = 0 }), colours)
check(not small(list, "A Next ability"), "one ability: no A")

-- Bio: a straight line and a branched one, genderless.
local stages = {
  { species = "CHIKORITA", label = "Chikorita", seen = true, current = true },
  { species = "BAYLEEF", label = "Bayleef", seen = true, condition = "Lv. 16" },
  { species = "MEGANIUM", label = "???", seen = false, condition = "Lv. 32" },
}
list = EntryView.list(view({ page = "bio", catchRate = 45, baseExp = 64, growth = "Medium-Slow",
  eggGroups = "Monster, Grass", hatch = "Fast", gender = "GENDER_F12_5", met = 3,
  evolution = { stages = stages } }), colours)
check(small(list, "45") and small(list, "Monster, Grass"), "the facts")
check(small(list, "87.5% \xe2\x99\x82"), "the gender ratio")
check(small(list, "Lv16") and small(list, "Lv32"), "the conditions")
eq(#find(list, function(d) return d.call == "mini" and d.y == 86 end), 2, "minis for the seen stages")
check(find(list, function(d) return d.rect == EntryView.COLOURS.picked end)[1], "the current stage picked")
check(small(list, "\xc3\x973"), "Met")
list = EntryView.list(view({ page = "bio", caught = false, gender = "GENDER_UNKNOWN",
  evolution = { lines = { { text = "Eevee", mark = true }, { text = "→Jolteon" } }, more = true } }), colours)
check(small(list, "→Jolteon") and small(list, "A More"), "a branched line pages")
eq(#find(list, function(d) return d.small == "?????" end), 6, "seen: ????? for the facts and the gender")
list = EntryView.list(view({ page = "bio", gender = "GENDER_UNKNOWN", evolution = { stages = { stages[1] } } }),
  colours)
check(small(list, "Unknown") and small(list, "Does not evolve."), "genderless; no evolution")

-- Moves: a page and the count.
local moves = {}
for i = 1, 11 do moves[i] = { level = i, name = "Move" .. i, type = "FIRE", category = "SPECIAL", power = 40 } end
moves[2].power = 0
list = EntryView.list(view({ page = "moves", moves = moves, moveCount = 14, moveFirst = 1, moreMoves = true }), colours)
check(small(list, "Level-up moves 1-11 of 14") and small(list, "A More"), "the footer")
check(small(list, "Lv11") and small(list, "Move11"), "eleven rows")
check(small(list, "---"), "no power: ---")
eq(#find(list, function(d) return d.rect == colours.FIRE and d.x == 0 end), 11, "the type's stripe on each row")
list = EntryView.list(view({ page = "moves", moves = {}, moveCount = 0 }), colours)
check(small(list, "No level-up moves"), "no moves")

end
tabs()

-- ------------------------------------------------------------ the model
local function model()

local graph = DexEvolution.build({
  A = { evolutions = { { into = "B", method = "EVOLVE_LEVEL", level = 16 } } },
  B = { evolutions = { { into = "C", method = "EVOLVE_LEVEL", level = 32 } } },
  C = {},
  E = { evolutions = { { into = "F", method = "EVOLVE_ITEM", item = "X" }, { into = "G", method = "EVOLVE_ITEM" } } },
  F = {}, G = {}, H = {},
})
local st = DexEvolution.stages(graph, "B")
check(st and #st == 3 and st[1].species == "A" and st[3].rows[1].level == 32, "a straight line of three")
check(DexEvolution.stages(graph, "F") == nil, "a branched line is not straight")
st = DexEvolution.stages(graph, "H")
check(st and #st == 1, "no evolution: one stage")
eq(DexEvolution.conditionOf({ { method = "EVOLVE_LEVEL", level = 5 }, { method = "EVOLVE_LEVEL", level = 5 } }),
  "Lv. 5", "a condition joined once")

eq(Pokedex.nextAbility({ "A", "A", "B" }, 0), 2, "A: from the first to the hidden one")
eq(Pokedex.nextAbility({ "A", "A", "B" }, 2), 0, "and back")
eq(Pokedex.nextAbility({ "A", "B", "C" }, 1), 2, "three abilities in turn")
eq(Pokedex.nextAbility({ "A", "A", "A" }, 0), 0, "one ability: stays")
eq(Pokedex.turn("info", 1, false), "bio", "a seen species skips Stats")

-- The views from a small context.
local ctx = Pokedex.index({
  constants = { speciesOrder = { "AAA" }, types = {}, abilityOrder = { "OVERGROW" } },
  names = { abilities = { [0] = "Overgrow" } },
  dex = { newOrder = { "AAA" }, entries = { AAA = { kind = "Kind", height = 9, weight = 64, text = "Aa\nbb",
    text2 = "cc" } } },
  pokemon = { AAA = { name = "Aaa", types = { "FIRE" }, abilities = { "OVERGROW", "OVERGROW", "OVERGROW" },
    baseStats = stats, evYield = {}, levelMoves = { { level = 1, move = "TACKLE" } } } },
  moves = { TACKLE = { name = "Tackle", type = "NORMAL", category = "PHYSICAL", power = 40 } },
  icons = { species = {} }, ui = { strings = {} },
})
local mon = { species = "AAA", form = 1, caught = true }
local v = Pokedex.entryView(ctx, { page = "info", mode = "regional", metric = true }, mon)
eq(v.height, "0.9 m", "Info's height, metric")
eq(table.concat(v.lines, "|"), "Aa bb cc", "both pages joined")
v = Pokedex.entryView(ctx, { page = "stats", mode = "regional" }, mon)
eq(v.abilities[1], "Overgrow", "the ability's name")
v = Pokedex.entryView(ctx, { page = "moves", mode = "regional" }, mon)
check(v.moves[1] and v.moves[1].type == "NORMAL" and v.moves[1].power == 40, "a move's type and power")
eq(v.moveCount, 1, "the count")

end
model()

-- Every entry of the ROM fits the Info tab (decision 2).
local cacheDir = os.getenv("POKEPORT_POLISHED_CACHE")
local f = cacheDir and io.open(cacheDir .. "/data/generated/pokedex.lua")
if f then
  f:close()
  local dex = dofile(cacheDir .. "/data/generated/pokedex.lua")
  local worst, count = 0, 0
  local function each(e)
    local n = #EntryView.textLines(e.text, e.text2)
    count = count + 1
    if n > worst then worst = n end
  end
  for _, e in pairs(dex.entries or {}) do each(e) end
  for _, forms in pairs(dex.forms or {}) do for _, e in pairs(forms) do each(e) end end
  check(worst <= EntryView.TEXT_LINES, ("every entry on four lines (%d entries, the longest %d)"):format(count, worst))
  for c in pairs(SmallFont.missing) do check(false, "the small font has " .. c) end
else
  print("the ROM's entries: skipped (set POKEPORT_POLISHED_CACHE)")
end

-- The summary's entry (Pokedex.new's opts.pinned): one species on the
-- page asked for, UP/DOWN and START left alone, B closes.
do
  local function pinned(page, closed)
    return Pokedex.new({ dex = {}, formsOf = {}, constants = {}, pokemon = {} }, nil, {
      save = { pokedex = { seen = {}, caught = {} } },
      pinned = { species = "QUILAVA", form = 2, page = page },
      onClose = closed,
    })
  end
  local function input(key)
    return { wasPressed = function(_, k) return k == key end, isDown = function() return false end }
  end
  local dex = pinned("moves")
  eq(dex.page, "moves", "opens on Moves")
  eq(Pokedex.entryMon(dex).species, "QUILAVA", "the summary's species")
  eq(Pokedex.entryMon(dex).form, 2, "in the mon's form")
  check(Pokedex.entryMon(dex).caught, "owned: every tab opens")
  eq(pinned("area").page, "info", "Area is not a page to open on")
  eq(pinned(nil).page, "info", "no page: Info")
  dex:updateInfo(input("start"))
  eq(Pokedex.entryMon(dex).form, 2, "START keeps the form")
  local closed = false
  dex = pinned("moves", function() closed = true end)
  dex:updateInfo(input("b"))
  check(closed, "B closes the Pokédex")
  eq(dex.page, "moves", "not back to the list")
end

print(("%d/%d checks passed"):format(passed, total))
os.exit(passed == total and 0 or 1)
