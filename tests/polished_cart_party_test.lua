-- The party menu (cart/runtime/ui/Party.lua, ui/PartyView.lua,
-- ui/MonCard.lua; docs/dev/party-summary-plan.md, PR 1).
--
-- Without LOVE: the view Party.view builds from the engine's menu, the
-- draw list PartyView.layout makes of it, MonCard's pieces, the submenu's
-- box, the patch that drops the Cancel row, and the helpers' thresholds
-- against the ROM (GetHPPal: cp 25, cp 10).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

package.loaded["src.battle.gen2.HpBar"] = { pixels = function(hp, max) return math.floor(hp * 48 / max) end }
local Party = require("cart.runtime.ui.Party")
local PartyView = require("cart.runtime.ui.PartyView")
local MonCard = require("cart.runtime.ui.MonCard")
local SmallFont = require("cart.runtime.ui.SmallFont")

local checks = require("tests.polished_harness").new()
local eq = checks.eq

-- ------- helpers
eq(Party.hpPalette(48), "green", "full HP is green")
eq(Party.hpPalette(25), "green", "green from 25 pixels")
eq(Party.hpPalette(24), "yellow", "yellow at 24")
eq(Party.hpPalette(10), "yellow", "yellow from 10")
eq(Party.hpPalette(9), "red", "red under 10")
eq(MonCard.hpColour(25), "green", "the card's bar: the same thresholds")
eq(MonCard.hpColour(9), "red", "red under 10")
eq(Party.statusString("PSN"), "Psn", "poison")
eq(Party.statusString("OK"), nil, "OK is no status")
eq(MonCard.statusKey("poison", 10), "PSN", "the badge's letters")
eq(MonCard.statusKey("paralysis", 10), "PAR", "paralysis by its long name")
eq(MonCard.statusKey("sleep", 0), "FNT", "fainted wins over a status")
eq(MonCard.statusKey(nil, 10), nil, "no status, no badge")
eq(MonCard.statusKey("OK", 10), nil, "OK is no badge")

-- ------- MonCard's pieces
eq(MonCard.typeName("FIRE"), "Fire", "a type in mixed case")
eq(MonCard.typeName("PSYCHIC_TYPE"), "Psychic", "PSYCHIC_TYPE is Psychic")
eq(MonCard.pillWidth("Fire"), SmallFont.width("Fire") + 8, "a pill is the name and four each side")
eq(MonCard.badgeWidth("PSN"), SmallFont.width("PSN") + 4, "a badge is the letters and two each side")
eq(MonCard.inkOn({ 240, 240, 200 }), MonCard.COL.ink, "dark ink on a light colour")
eq(MonCard.inkOn({ 40, 40, 120 }), MonCard.COL.white, "white on a dark one")
eq(MonCard.fit("Butterfree", 200), "Butterfree", "a name that fits is kept")
local cut = MonCard.fit("Butterfree", 30)
checks.check(cut:sub(-2) == ".." and SmallFont.width(cut) <= 30, "a long one is cut with '..' (" .. cut .. ")")
eq(MonCard.labelColour("Able"), MonCard.COL.green, "Able is green")
eq(MonCard.labelColour("Not able"), MonCard.COL.grey, "Not able is grey")
eq(MonCard.labelColour("Learned"), MonCard.COL.blue, "Learned is blue")
eq(MonCard.labelColour("First"), MonCard.COL.bar, "the Battle Tower's own labels are navy")
local out = {}
local below = MonCard.typePills(out, { "BUG", "FLYING" }, {}, 100, 83, 120)
eq(below, 83 + 2 * MonCard.PILL_H, "two pills that do not fit go on two lines")
eq(out[3].y, 83 + MonCard.PILL_H, "the second one under the first")
out = {}
below = MonCard.typePills(out, { "BUG", "FLYING" }, {}, 100, 83, 160)
eq(below, 83 + MonCard.PILL_H, "two that fit share a line")
local pink = { 248, 88, 136 }
out = {}
MonCard.typePills(out, { "PSYCHIC_TYPE" }, { PSYCHIC = pink }, 100, 83, 160)
eq(out[1].rect, pink, "PSYCHIC_TYPE takes the colour kept as PSYCHIC")
eq(MonCard.typeColour(nil, "FIRE"), nil, "no table, no colour")

-- The card's level beside the types, or under a long one.
local function levelY(types, level)
  local list = {}
  MonCard.card(list, { level = level, types = types, moves = {} }, 0, 0, {})
  for _, d in ipairs(list) do
    if d.small == "Lv" .. level then return d.y - MonCard.CARD.types - 2 end
  end
end
eq(levelY({ "FIRE" }, 100), 0, "a short type: the level beside it")
eq(levelY({ "PSYCHIC_TYPE" }, 20), 0, "Psychic at Lv20 fits")
eq(levelY({ "ELECTRIC" }, 100), MonCard.PILL_H, "Electric at Lv100: the level under it")
eq(levelY({ "ELECTRIC", "STEEL" }, 100), MonCard.PILL_H, "beside a short second type")

-- ------- the draw list
local function find(list, pred)
  for _, d in ipairs(list) do if pred(d) then return d end end
end
local function smalls(list, text)
  local n = 0
  for _, d in ipairs(list) do if d.small == text then n = n + 1 end end
  return n
end
local function view(extra)
  local v = {
    cursor = 1, prompt = "Choose a Pokémon.",
    rows = {
      { name = "Cyndaquil", hp = 45, maxHp = 88, hpPixels = 24, level = 30, gender = "male", canEvolve = true },
      { name = "Charmeleon", hp = 30, maxHp = 34, hpPixels = 42, level = 12, gender = "female", status = "PSN" },
      { name = "Egg", egg = true },
      { name = "Sentret", hp = 0, maxHp = 25, hpPixels = 0, level = 8, gender = "male", status = "FNT",
        fainted = true },
    },
    card = { level = 30, shiny = true, types = { "FIRE" }, itemName = "Leftovers",
      moves = { "Ember", "Quick Attack", "Smokescreen", "Flame Charge" } },
    typeColours = { FIRE = { 240, 128, 48 } },
  }
  for k, val in pairs(extra or {}) do v[k] = val end
  return v
end

local list = PartyView.layout(view())
eq(smalls(list, "Choose a Pokémon"), 1, "the prompt in the bar, without its period")
local prompt = find(list, function(d) return d.small == "Choose a Pokémon" end)
eq(prompt.x + SmallFont.width(prompt.small), PartyView.PROMPT_RIGHT, "right-aligned")
checks.check(find(list, function(d) return d.tile == "PARTY" end) ~= nil, "the Party tile")
eq(smalls(list, "Cancel"), 0, "no Cancel row")
local lit = find(list, function(d) return d.rect == MonCard.COL.picked end)
eq(lit and lit.y, PartyView.rowY(1), "the picked row's highlight")
eq(lit and lit.w, PartyView.LIST_W, "over the list's width")
eq(smalls(list, "45/88"), 1, "the HP in numbers")
local hp = find(list, function(d) return d.small == "45/88" end)
eq(hp.x + SmallFont.width("45/88"), PartyView.RIGHT, "right-aligned on the row")
checks.check(find(list, function(d) return d.glyph == MonCard.EVOLVE end) ~= nil, "the can-evolve mark")
eq(smalls(list, "Charmeleon"), 1, "a ten-letter name fits beside the gender and a badge")
local badge = find(list, function(d) return d.small == "PSN" end)
local name = find(list, function(d) return d.small == "Charmeleon" end)
checks.check(name.x + SmallFont.width("Charmeleon") + 1 + SmallFont.width("♀") < badge.x,
  "and does not touch the badge")
eq(smalls(list, "Egg"), 1, "an egg's row is its name")
eq(smalls(list, "FNT"), 1, "a fainted row has FNT on its badge")
local faint = find(list, function(d) return d.small == "Sentret" end)
eq(faint.colour, MonCard.COL.grey, "and its name in grey")
local icons = 0
for _, d in ipairs(list) do if d.call == "icon" then icons = icons + 1 end end
eq(icons, 4, "an icon a row")
-- The card.
checks.check(find(list, function(d) return d.call == "pic" end) ~= nil, "the card's picture")
checks.check(find(list, function(d) return d.star end) ~= nil, "the shiny star")
eq(smalls(list, "Fire"), 1, "one pill for one type")
eq(smalls(list, "Lv30"), 1, "the level on the types' line")
eq(smalls(list, "Leftovers"), 1, "the held item by name")
checks.check(find(list, function(d) return d.glyph == MonCard.POUCH end) ~= nil, "after the pouch")
eq(smalls(list, "Quick Attack"), 1, "the moves")
local fourth = find(list, function(d) return d.small == "Flame Charge" end)
eq(fourth.y, PartyView.MOVES_Y + 3 * PartyView.MOVE_H, "four lines of moves")

-- Two types, no item, no star.
list = PartyView.layout(view({ card = { level = 12, types = { "BUG", "FLYING" }, moves = {} } }))
eq(smalls(list, "Bug") + smalls(list, "Flying"), 2, "two pills")
checks.check(find(list, function(d) return d.star end) == nil, "no star")
checks.check(find(list, function(d) return d.glyph == MonCard.POUCH end) == nil, "no item, no pouch")

-- An egg's card.
list = PartyView.layout(view({ cursor = 3, card = { egg = true, eggText = "It's making sounds inside." } }))
local call = find(list, function(d) return d.call == "pic" end)
checks.check(call and call.egg, "the egg's picture")
checks.check(find(list, function(d) return d.small == "Lv30" end) == nil, "no level for an egg")
checks.check(smalls(list, "It's making") + smalls(list, "It's making sounds") >= 1, "the hatch line")

-- The switch's held row, labels in place of the numbers.
list = PartyView.layout(view({ cursor = 2, held = 1 }))
local held = find(list, function(d) return d.outline end)
eq(held and held.y, PartyView.rowY(1), "the held row is outlined")
local rows = view().rows
rows[1].tmhm, rows[2].tmhm = "Learned", "Not able"
list = PartyView.layout(view({ rows = rows }))
eq(smalls(list, "45/88"), 0, "a label replaces the numbers")
eq(smalls(list, "Learned") + smalls(list, "Not able"), 2, "the labels")
local able = find(list, function(d) return d.rect == MonCard.COL.grey and d.h == MonCard.BADGE_H end)
local bar
for _, d in ipairs(list) do if d.hp and d.y == PartyView.rowY(2) + 12 then bar = d end end
checks.check(able and bar and bar.x + bar.w < able.x, "the HP bar stops short of a long label")

-- A prompt longer than the bar is cut; one line; the ROM's <PK><MN>.
eq(PartyView.prompt("Use on which <PK><MN>?"), "Use on which Pokémon?", "<PK><MN> spelled out")
eq(PartyView.prompt("Choose a\nPokémon."), "Choose a Pokémon", "one line, no period")
local logged
list = PartyView.layout(view({ prompt = "A very long prompt that the bar cannot hold at all" }),
  function() logged = true end)
local long = find(list, function(d) return d.small and d.y == PartyView.PROMPT_Y end)
checks.check(long and SmallFont.width(long.small) <= PartyView.PROMPT_W, "cut to the bar")
checks.check(logged, "and logged")

-- One Pokémon, none.
list = PartyView.layout(view({ rows = { view().rows[1] } }))
icons = 0
for _, d in ipairs(list) do if d.call == "icon" then icons = icons + 1 end end
eq(icons, 1, "one row for one Pokémon")
list = PartyView.layout(view({ rows = {}, card = nil, prompt = "You have no <PK><MN>!" }))
eq(smalls(list, "You have no Pokémon!"), 1, "the empty party's prompt")

-- The card on its own (meant for Bill's PC): at any (x, y), with a name line.
out = {}
local bottom = MonCard.card(out, { name = "Cyndaquil", gender = "male", level = 30, types = { "FIRE" }, moves = {} },
  10, 30, {}, { name = true })
local nm = find(out, function(d) return d.small == "Cyndaquil" end)
eq(nm and nm.x, 10 + MonCard.CARD.inset, "the name line at the card's left")
local pic = find(out, function(d) return d.call == "pic" end)
eq(pic.y, 30 + MonCard.CARD.nameH + MonCard.CARD.inset, "the picture under the name line")
eq(bottom, 30 + MonCard.CARD.nameH + MonCard.CARD.moves + 4 * MonCard.CARD.moveH, "the y under the card")
out = {}
MonCard.card(out, { name = "Cyndaquil", types = {}, moves = {} }, 0, 0, {})
eq(smalls(out, "Cyndaquil"), 0, "no name line unless asked")

-- ------- the submenu's box
local box = PartyView.submenuBox({ items = { { label = "Summary" }, { label = "Switch" }, { label = "Item" },
  { label = "Cancel" } } })
eq(box.left, 19 - 2 - 7, "the field's box is as narrow as Summary lets it")
eq(box.top, 1 + 17 - 2 * 5, "bottom-aligned at row 17 (.GetTopCoord)")
eq(box.left + box.w - 1, 19, "to column 19")
eq(box.firstY, box.top + 2, "labels two rows in")
box = PartyView.submenuBox({ items = { { label = "Item" } } })
eq(box.left, PartyView.CARD_COLUMN, "never narrower than the card")
box = PartyView.submenuBox({ items = { {}, {}, {} }, battle = true })
eq(box.left, 10, "the battle's at (10, 11)")
eq(box.firstY, 12, "its labels one row in")
box = PartyView.submenuBox({ items = { {}, {} }, battle = true, left = 14, top = 13 })
eq(box.left, 14, "a header of its own (the Battle Tower's)")

-- ------- the view
local menu = {
  party = { { species = "CYNDAQUIL", nickname = "Cyndaquil", level = 30, maxHp = 88, hp = 45, item = "LEFTOVERS",
    types = { "FIRE", "FIRE" }, moves = { { id = "EMBER" }, { id = "TACKLE" } }, shiny = true } },
  index = 1, prompt = "x", promptIsBuiltin = true,
  items = { LEFTOVERS = { name = "Leftovers" } }, moves = { TACKLE = { name = "TACKLE" } },
  shownHpFor = function(_, _, mon) return mon.hp end,
  itemResultClimbing = function() return false end,
  submenu = { items = { { id = "STATS", label = "STATS" }, { id = "CANCEL", label = "CANCEL" } }, index = 1 },
}
local ctx = { battleUi = { types = { FIRE = { 1, 2, 3 } } }, moves = { EMBER = { name = "Ember" } } }
local v = Party.view(ctx, menu)
eq(v.cursor, 1, "the picked row stays lit under the submenu")
eq(v.hollow, true, "and says the submenu is up")
eq(v.submenu.items[1].label, "Summary", "STATS is Summary")
eq(v.rows[1].hpPixels, 24, "the row's HP pixels")
eq(#v.card.types, 1, "a single type listed twice is one")
eq(v.card.itemName, "Leftovers", "the item's name")
eq(v.card.moves[1], "Ember", "Polished's move name first")
eq(v.card.moves[2], "TACKLE", "the engine's when Polished has none")
eq(v.card.moveColours, nil, "no move colours out of battle")
-- EFFECTIVENESS in battle: the card's moves in the mark's colour, no arrows.
local green, red = { 0, 168, 0 }, { 216, 0, 0 }
ctx.Chevrons = { COLORS = { up = green, down = red },
  forParty = function(_, _, id) if id == "EMBER" then return "▲▲", "up" end end }
v = Party.view(ctx, menu)
eq(v.card.moveColours[1], green, "a super effective move: green")
eq(v.card.moveColours[2], nil, "a neutral one: the plain ink")
out = {}
MonCard.card(out, v.card, 0, 0, {})
eq(find(out, function(d) return d.small == "Ember" end).colour, green, "painted on the card")
eq(find(out, function(d) return d.small == "TACKLE" end).colour, MonCard.COL.ink, "the others in ink")
checks.check(find(out, function(d) return d.mark end) == nil, "and no arrows on the card")
ctx.Chevrons = nil
v = Party.view(ctx, menu)
eq(v.typeColours.FIRE[1], 1, "the types' colours from battle_ui")
menu.submenu = nil
v = Party.view(ctx, menu)
eq(v.hollow, nil, "nothing hollow without the submenu")
eq(v.prompt, Party.PROMPTS.choose, "the builtin prompt is Polished's")
menu.submenu = { items = {}, index = 1, battle = true, prompt = "Enter battle?" }
eq(Party.view(ctx, menu).prompt, "Enter battle?", "the box's question takes the bar")
menu.submenu = nil
menu.party[1] = { isEgg = true, species = "EGG", eggSteps = 3 }
v = Party.view({ summaryUi = { eggStatus = { "It's making sounds\ninside." } } }, menu)
eq(v.card.egg, true, "an egg's card")
eq(v.card.eggText, "It's making sounds inside.", "its hatch line on one line")

-- ------- no Cancel row
local FakeMenu = {}
function FakeMenu.count() return 99 end
function FakeMenu.isCancel() return true end
Party.patchCancel(FakeMenu)
eq(FakeMenu.count({ party = { 1, 2, 3 } }), 3, "the count is the party's")
eq(FakeMenu.count({ party = {} }), 1, "at least one place for the cursor")
eq(FakeMenu.isCancel({ party = { 1 } }), false, "no row is Cancel")
eq(FakeMenu.isCancel({ party = {} }), true, "A on an empty party leaves")

-- Phase 7, PR 1b: an egg's icon speed by the cycles left.
eq(Party.eggBand(0), "green", "an egg about to hatch moves at the full-HP speed")
eq(Party.eggBand(5), "green", "5 cycles: still the fast one")
eq(Party.eggBand(6), "yellow", "6 cycles: the yellow one")
eq(Party.eggBand(10), "yellow", "10 cycles: still yellow")
eq(Party.eggBand(11), "red", "11 cycles: the slow one")
FakeMenu = { iconHpBand = function() return "hp" end }
Party.patchEggSpeed(FakeMenu)
eq(FakeMenu.iconHpBand({ isEgg = true, eggSteps = 3 }), "green", "the patch reads an egg's cycles")
eq(FakeMenu.iconHpBand({ species = "PIDGEY" }), "hp", "and leaves a mon to its HP")

print(("polished_cart_party_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
