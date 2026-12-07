-- The service screens (docs/dev/services-plan.md): the views' pure
-- parts, without LOVE.  The real run is cart/tests/drivers/servicescreens.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local ElevatorView = require("cart.runtime.ui.ElevatorView")
local BankView = require("cart.runtime.ui.BankView")
local Floors = require("cart.runtime.Floors")
local BagIcons = require("cart.runtime.ui.BagIcons")
local SmallFont = require("cart.runtime.ui.SmallFont")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function smallFontHas(text, label)
  for c in SmallFont.chars(text) do check(SmallFont.GLYPHS[c] or c == " ", label .. ": the small font has " .. c) end
end

-- ---------------------------------------------------------------- PR 1: the elevator

local NAMES = { "B4F", "B3F", "B2F", "B1F", "1F", "2F", "3F", "4F", "5F", "6F" }
local function store(prefix, from, to, base)
  local floors = {}
  for i = from, to do
    floors[#floors + 1] = { floorId = base + i, destMap = prefix .. NAMES[base + i + 1] }
  end
  return floors
end

local seven = store("GOLDENROD_DEPT_STORE_", 0, 6, 3)
eq(#seven, 7, "Goldenrod: seven floors")
local menu = { floors = seven, floorNames = NAMES, origin = 2, index = 6 }
local rows = ElevatorView.rows(menu)
eq(#rows, 7, "one row per floor")
eq(rows[1].floor, "B1F", "the script's order: B1F first")
eq(rows[1].label, "Storage", "B1F: Storage")
eq(rows[2].here and rows[2].floor, "1F", "the current floor is marked")
check(not rows[3].here, "only one current floor")
eq(rows[6].floor, "5F", "the picked row")
check(rows[6].picked and not rows[5].picked, "only the picked row")
eq(rows[6].label, "TMs", "5F: TMs")
eq(ElevatorView.nowOn(menu), "Now on 1F", "the bar's Now on")
eq(ElevatorView.nowOn({ floors = seven, floorNames = NAMES }), nil, "no current floor: nothing in the bar")
for map, label in pairs(Floors.LABELS) do
  smallFontHas(label, map)
  check(ElevatorView.LABEL_X + SmallFont.width(label) < 156 - SmallFont.width("Here") - 4,
    map .. ": the label clears Here")
end
eq(Floors.label("ROCKET_HIDEOUT_B1F"), nil, "a floor with no entry: no label")
eq(ElevatorView.rows({ floors = { { floorId = 3, destMap = "ROCKET_HIDEOUT_B1F" } }, floorNames = NAMES })[1].label,
  nil,
  "the hideout's row has only its number")
local three = store("CELADON_DEPT_STORE_", 0, 2, 4)
eq(#ElevatorView.rows({ floors = three, floorNames = NAMES, index = 1 }), 3, "a three-floor list")
check(BagIcons.valid(BagIcons.lookup("LIFT").rows), "the lift's tile: a 10x10 drawing")
smallFontHas("Elevator Now on Here", "the bar")

-- The scroll: none while every row fits, the picked row whole otherwise.
eq(ElevatorView.scroll(7, 7, 0), 0, "seven floors fit")
eq(ElevatorView.scroll(1, 9, 0), 0, "nine floors, the first picked: no scroll")
local s = ElevatorView.scroll(9, 9, 0)
eq(s, 9 * 17 - (144 - 22), "the last of nine: scrolled to its bottom")
eq(ElevatorView.scroll(8, 9, s), s, "one up: still in view, no change")
eq(ElevatorView.scroll(1, 9, s), 0, "back to the first: the top")

-- ---------------------------------------------------------------- PR 1: the bank

eq(BankView.limit("deposit", 12300, 3000), 3000, "a deposit: what you hold")
eq(BankView.limit("deposit", 998000, 3000), 1999, "a deposit: what the account can still take")
eq(BankView.limit("deposit", 0, 0), 0, "a deposit with no money: nothing")
eq(BankView.limit("withdraw", 5000, 1000), 5000, "a withdrawal: what is saved")
eq(BankView.limit("withdraw", 5000, 999000), 999, "a withdrawal: what you can still carry")
eq(BankView.limit("withdraw", 0, 0), 0, "nothing saved: nothing")
eq(BankView.limit("withdraw", 999999, 999999), 0, "both at the ceiling: nothing")

local m = BankView.model({ kind = "deposit", saved = 12300, held = 3000, amount = 2000, position = 2 })
eq(m.digits, "002000", "six digits")
eq(m.position, 2, "the picked digit")
eq(m.afterSaved, 14300, "after: saved")
eq(m.afterHeld, 1000, "after: held")
eq(m.label, "Deposit", "the kind's pill")
m = BankView.model({ kind = "withdraw", saved = 12300, held = 3000, amount = 300, position = 5 })
eq(m.afterSaved, 12000, "a withdrawal: saved goes down")
eq(m.afterHeld, 3300, "a withdrawal: held goes up")
eq(m.label, "Withdraw", "Withdraw")

local bank = { kind = "deposit", saved = 0, held = 500, amount = 1000 }
BankView.clamp(bank)
eq(bank.amount, 500, "the cap after the engine's step")
bank.amount = 200
BankView.clamp(bank)
eq(bank.amount, 200, "under the cap: untouched")
smallFontHas("Mom's savings Deposit Withdraw Saved Held After \xc2\xa50123456789", "the bank")

-- ---------------------------------------------------------------- PR 2: the contest

local ContestView = require("cart.runtime.ui.ContestView")
local DecorView = require("cart.runtime.ui.DecorView")
local DayCareCard = require("cart.runtime.ui.DayCareCard")
local Patch = require("cart.runtime.Patch")

local DATA = { pokemon = { PINSIR = { name = "Pinsir" }, SCYTHER = { name = "Scyther" }, MARILL = { name = "Marill" },
  TOGEPI = { name = "Togepi" } } }
local pinsir = { species = "PINSIR", level = 14, gender = "male", maxHp = 41 }
local scyther = { species = "SCYTHER", level = 15, gender = "female", stats = { hp = 46 }, nickname = "Scyth" }
local cm = { stock = pinsir, caught = scyther, choice = 1 }
local cards = ContestView.cards(cm, DATA)
eq(cards[1].header, "In stock", "the stock's card first")
eq(cards[1].name, "Pinsir", "a species' name")
eq(cards[1].maxHp, 41, "max HP")
eq(cards[2].header, "Just caught", "the catch's card")
eq(cards[2].name, "Scyth", "a nickname")
eq(cards[2].maxHp, 46, "max HP from the stats")
eq(cards[2].level, 15, "the level")
local b = ContestView.buttons(cm)
check(b[1].label == "Switch" and b[1].picked and not b[2].picked, "choice 1: Switch (the ROM's YES)")
cm.choice = 2
b = ContestView.buttons(cm)
check(b[2].label == "Keep" and b[2].picked, "choice 2: Keep")
eq(ContestView.balls({ bugContest = { balls = 14 } }), 14, "the Park Balls left")
eq(ContestView.balls({}), nil, "outside a contest: none")
check(BagIcons.valid(BagIcons.lookup("NET").rows), "the net's tile")
smallFontHas("Bug Contest Park Balls In stock Just caught Max HP Switch Keep Lv", "the contest")

-- ---------------------------------------------------------------- PR 2: the decorations

local CATS = {
  { id = 1, members = { 2, 3 } },        -- beds
  { id = 15, members = { 16, 17, 18 } }, -- posters
  { id = 29, members = { 30, 31 } },     -- ornaments
}
local NAMES2 = { [1] = "Put it away", [2] = "Feathery Bed", [3] = "Pink Bed", [15] = "Put it away", [16] = "Town Map",
  [17] = "Diploma", [18] = "Pikachu Poster", [29] = "Put it away", [30] = "Clefairy Doll", [31] = "Pikachu Doll" }
local ACTIONS = { BED = { slot = "bed" }, PBED = { slot = "bed", put = true }, POSTER = { slot = "poster" },
  PPOSTER = { slot = "poster", put = true }, DOLL = { ornament = true }, PDOLL = { ornament = true, put = true } }
local ACT = { [1] = "PBED", [2] = "BED", [3] = "BED", [15] = "PPOSTER", [16] = "POSTER", [17] = "POSTER",
  [18] = "POSTER", [29] = "PDOLL", [30] = "DOLL", [31] = "DOLL" }
local OWNED = { [2] = true, [16] = true, [17] = true, [30] = true, [31] = true }
local FakeDeco = {
  CATEGORIES = CATS, ACTIONS = ACTIONS,
  attributes = function(id) return ACT[id] and { action = ACT[id] } or nil end,
  name = function(id) return NAMES2[id] or "?" end,
  rows = function(_, c)
    local out = {}
    for _, id in ipairs(c.members) do if OWNED[id] then out[#out + 1] = id end end
    if #out == 0 then return out end
    out[#out + 1] = c.id
    out[#out + 1] = 0
    return out
  end,
}
local KD = { Decorations = FakeDeco, label = function(c) return ({ [1] = "Bed", [15] = "Poster", [29] = "Ornament" })[c.id] end }
local state = { bed = 2, poster = 16, leftOrnament = 30, rightOrnament = 31 }
local dm = { categories = CATS, state = state, index = 2, mode = "category" }
local kinds = DecorView.kinds(dm, KD)
eq(#kinds, 3, "one row per kind")
eq(kinds[2].label, "Poster", "the kind's name")
eq(kinds[2].owned, 2, "how many posters are owned")
eq(kinds[2].placed, "Town Map", "the poster in the room")
eq(kinds[3].placed, "Clefairy Doll and Pikachu Doll", "both ornaments")
check(kinds[2].picked and not kinds[1].picked, "the picked kind")
state.poster = 0
eq(DecorView.kinds(dm, KD)[2].placed, nil, "no poster up: nothing")
state.poster = 16
dm.mode, dm.category, dm.rows, dm.index = "items", CATS[2], { 16, 17, 15 }, 2
local items = DecorView.items(dm, KD)
eq(#items, 3, "the list: two posters and Put it away")
check(items[1].inRoom and not items[2].inRoom, "In room on the Town Map")
check(items[3].putAway, "Put it away last")
eq(DecorView.footer(dm, KD, items[2]), "Replaces the Town Map.", "picking another poster replaces")
eq(DecorView.footer(dm, KD, items[1]), "It's in the room already.", "the one up already")
eq(DecorView.footer(dm, KD, items[3]), "Puts away the Town Map.", "putting away")
state.poster = 0
items = DecorView.items(dm, KD)
eq(DecorView.footer(dm, KD, items[1]), "Sets it up in the room.", "an empty slot")
eq(DecorView.footer(dm, KD, items[3]), "Nothing to put away.", "nothing to put away")
dm.category, dm.rows = CATS[3], { 30, 31, 29 }
eq(DecorView.footer(dm, KD, DecorView.items(dm, KD)[1]), "Asks which side it goes on.", "an ornament asks the side")
eq(DecorView.items({ category = CATS[2], rows = { 16, 15, 0 }, state = {} }, KD)[3], nil, "a Cancel row is never shown")
eq(DecorView.scroll(1, 5, 0), 0, "five rows: no scroll")
eq(DecorView.scroll(9, 10, 0), 2, "the ninth of ten: scrolled by two")

-- The model's patches on a stand-in of the engine's menu.
local Menu = {}
Menu.__index = Menu
function Menu:openCategory(category)
  self.category, self.rows, self.mode, self.index = category, FakeDeco.rows(nil, category), "items", 1
end
function Menu:update(key)
  if self.mode == "items" then
    if key == "b" then self.mode = "category" end
    return
  end
  local total = #self.categories + 1
  if key == "up" then self.index = self.index > 1 and self.index - 1 or total
  elseif key == "down" then self.index = self.index < total and self.index + 1 or 1 end
end
DecorView.patchModel(Menu, Patch)
local menu2 = setmetatable({ categories = CATS, index = 1, mode = "category" }, Menu)
menu2:update("up")
eq(menu2.index, 3, "up from the first kind: the last, not Exit")
menu2:update("down")
eq(menu2.index, 1, "down from the last: the first")
menu2.index = 2
menu2:openCategory(CATS[2])
eq(menu2.rows[#menu2.rows], 15, "the list ends on Put it away (no Cancel)")
menu2.index = 2
menu2:update("b")
eq(menu2.index, 2, "back on the kind it came from")
check(BagIcons.valid(BagIcons.lookup("LAMP").rows), "the lamp's tile")
smallFontHas("Decoration In the room In room Nothing \xe2\x80\xba " .. DecorView.REPLACES .. DecorView.PUTS_AWAY
  .. DecorView.NOTHING_OUT .. DecorView.ALREADY .. DecorView.SIDE .. DecorView.SETS_UP, "the decorations")

-- ---------------------------------------------------------------- PR 2: the Day-Care's card

local sides = {}
local FakeBreeding = {
  side = function(_, which) return sides[which] end,
  levelGrowth = function(_, slot) return slot.mon.level, slot.mon.level + (slot.grow or 0), slot.grow or 0 end,
  retrievePrice = function(grown) return 100 * grown + 100 end,
}
local KC = { Breeding = FakeBreeding, name = function(mon) return ContestView.monName(DATA, mon) end,
  bond = function() return 2 end }
eq(DayCareCard.model({}, DATA, KC), nil, "nobody in: no card")
sides.man = { mon = { species = "MARILL", level = 18, gender = "female" }, grow = 3 }
local dcm = DayCareCard.model({}, DATA, KC)
check(dcm.man and not dcm.lady, "one in: the man's side")
eq(dcm.man.name, "Marill", "the name")
eq(dcm.man.grown, 3, "the levels gained")
eq(dcm.man.fee, 400, "the fee")
eq(dcm.man.who, "Man", "who holds it")
eq(dcm.bond, nil, "one in: no bond")
sides.lady = { mon = { species = "TOGEPI", level = 12 } }
dcm = DayCareCard.model({}, DATA, KC)
eq(dcm.lady.fee, 100, "no growth: the flat fee")
eq(dcm.bond, "They get along", "two in: the bond")
for v = 0, 3 do
  KC.bond = function() return v end
  local text = DayCareCard.model({}, DATA, KC).bond
  check(text ~= nil, "a bond's words for " .. v)
  local words = 0
  for _ in text:gmatch("%S+") do words = words + 1 end
  check(words <= 3, "three words at most: " .. text)
  smallFontHas("\xe2\x99\xa5 " .. text, "the bond")
  check(SmallFont.width("\xe2\x99\xa5 " .. text) + 8 < 154 - 17 - SmallFont.width("Day-Care") - 8,
    "the pill fits: " .. text)
end
check(DayCareCard.shown({ side = "man" }) and DayCareCard.shown({ side = "lady" }), "the card while they talk")
check(not DayCareCard.shown({ side = "outside" }), "no card at the egg handover")
smallFontHas("Day-Care Man Lady Empty Lv +0123456789 \xc2\xa5", "the card")

-- ---------------------------------------------------------------- PR 3: reading mail

local MailView = require("cart.runtime.ui.MailView")
local ITEMS = { FLOWER_MAIL = { name = "Flower Mail" } }
local function lines(entry)
  local a, b2 = tostring(entry.message or ""):match("^([^\n]*)\n?(.*)$")
  return a, b2
end
local one = MailView.sheet({ type = "FLOWER_MAIL", author = "KENJI", message = "Hello!" }, { lines = lines, items = ITEMS,
  holder = { species = "BUTTERFREE" } })
eq(#one.lines, 1, "one line: one line on the sheet")
eq(one.name, "Flower Mail", "the stationery's name")
eq(one.author, "KENJI", "the author")
check(one.paper == MailView.PAPER.FLOWER_MAIL, "the stationery's paper")
check(one.holder and one.holder.species == "BUTTERFREE", "the holder")
local two = MailView.sheet({ type = "SURF_MAIL", message = "Thanks for the\ntrade. Take care" }, { lines = lines })
eq(#two.lines, 2, "two lines")
eq(two.lines[2], "trade. Take care", "the bottom line")
eq(two.author, "", "no author: nothing")
eq(two.name, "Surf Mail", "no item: the id in words")
check(MailView.sheet({ type = "WHATEVER" }).paper == MailView.DEFAULT_PAPER, "an unknown stationery: the default paper")
eq(MailView.plain("a\nb  c\f d "), "a b c d", "a preview on one line")

local function box(n)
  local out = {}
  for i = 1, n do
    out[i] = { author = "P" .. i, type = "FLOWER_MAIL",
      message = i == 1 and "A long letter that cannot\npossibly fit on one card row" or "Hi" }
  end
  return out
end
local mb = { index = 1, scroll = 0 }
local c1 = MailView.cards(mb, box(1))
eq(#c1, 1, "one letter: one card")
check(c1[1].picked, "the first card picked")
check(c1[1].preview:sub(-1) == "." and #c1[1].preview < 50, "a long preview is cut")
check(SmallFont.width(c1[1].preview) <= MailView.PREVIEW_W, "the cut preview fits")
eq(#MailView.cards(mb, box(5)), 5, "five letters: five cards")
local ten = box(10)
mb = { index = 9, scroll = 0 }
MailView.clampIndex(mb, #ten)
eq(mb.scroll, 4, "the ninth letter scrolls the list")
local c10 = MailView.cards(mb, ten)
eq(#c10, 5, "ten letters: five cards in view")
eq(c10[1].index, 5, "the first card in view")
check(c10[5].picked, "the picked card is the fifth in view")
mb = { index = 12, scroll = 9 }
MailView.clampIndex(mb, #ten)
eq(mb.index, 10, "the index clamped to the last letter")
eq(mb.scroll, 5, "the scroll clamped")
mb = { index = 3, scroll = 2 }
MailView.clampIndex(mb, 0)
check(mb.index == 1 and mb.scroll == 0, "an empty box: the top")
eq(MailView.count(6), "6/10", "the count")
check(BagIcons.valid(BagIcons.lookup("MAIL").rows), "the mail's tile")
smallFontHas("Mail Mailbox From Held by Flower Surf 0123456789/..", "the mail")

-- ---------------------------------------------------------------- PR 4: writing mail

local function chars(text)
  local out = {}
  for c in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do out[#out + 1] = c end
  return out
end
local board = {}
for r = 1, 5 do
  board[r] = {}
  for c = 1, 10 do board[r][c] = (r == 5 and c > 7) and " " or string.char(64 + ((r - 1) * 10 + c - 1) % 26 + 1) end
end
local compose = { text = "HELLO", lower = false, row = 1, col = 4,
  rows = function() return board end, bottomTarget = function(self) return self.col < 3 and 1 or self.col < 6 and 2 or 3 end }
local ws = MailView.writeState(compose, chars)
eq(#ws.chars, 5, "the state's letters")
eq(ws.bottom, nil, "on a letter row: no button")
local wl = MailView.writeLayout(ws)
local keys, empty, entries, nexts, picked, buttons = 0, 0, 0, 0, nil, {}
for _, d in ipairs(wl) do
  if d.key then keys = keys + 1 end
  if d.entry then entries = entries + 1 end
  if d.next then nexts = nexts + 1; eq(d.next, 6, "the next slot") end
  if d.button then buttons[#buttons + 1] = d.button end
  if d.rect == require("cart.runtime.ui.Naming").COLOURS.picked and d.w == MailView.WRITE.keyW - 2 then picked = d end
  if d.space then empty = empty + 1 end
end
eq(keys, 47, "a glyph on every key but the blanks")
eq(empty, 0, "the blanks are empty keys, not space bars")
eq(entries, 5, "the typed letters")
eq(nexts, 1, "one orange underline")
check(picked and picked.x == MailView.keyRect(4, 1).x + 1 and picked.y == MailView.keyRect(4, 1).y + 1,
  "the picked key")
eq(table.concat(buttons, ","), "lower,Del,End", "the buttons")
local last = MailView.keyRect(9, 4)
check(last.x + last.w <= 156 and last.y + last.h < MailView.WRITE.buttonY, "the board fits above the buttons")
local W = MailView.WRITE
check(W.lineX + W.lineLength * W.cell <= W.card.x + W.card.w - 1, "sixteen cells fit in the card")
check(W.buttonX[3] + W.buttonW <= 160, "the buttons fit")
compose.text, compose.row, compose.col, compose.lower = ("A"):rep(16) .. "B", 5, 9, true
ws = MailView.writeState(compose, chars)
eq(ws.bottom, 3, "the strip: End")
wl = MailView.writeLayout(ws)
local second, labels = nil, {}
for _, d in ipairs(wl) do
  if d.entry == 17 then second = d end
  if d.button then labels[#labels + 1] = d.button end
end
check(second and second.y == W.lineY[2] and second.x == W.lineX, "the seventeenth letter starts the second line")
eq(labels[1], "UPPER", "lower case: SEL says UPPER")
smallFontHas("SEL lower UPPER B Del START End Mail", "the writing screen")

print(("polished_cart_services_test: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
