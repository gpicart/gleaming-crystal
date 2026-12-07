-- The Pokegear's phone list, PR 1 (docs/dev/pokegear-phone-plan.md):
-- the flags read by name (PhoneBook), the marks, the second line and its
-- fallback, the scroll for 1, 6, 7 and 35 numbers, the book's size, the
-- small font's glyphs and widths, the rows in view.  Without LOVE.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local PhoneBook = require("cart.runtime.PhoneBook")
local SmallFont = require("cart.runtime.ui.SmallFont")
local PhoneList = require("cart.runtime.ui.PhoneList")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the flags
local p = PhoneBook.parse("ENGINE_JOEY_READY_FOR_REMATCH")
eq(p and p.who, "JOEY", "a rematch flag's trainer")
eq(p and p.kind, "rematch", "a rematch flag")
p = PhoneBook.parse("ENGINE_TIFFANY_HAS_PINK_BOW")
eq(p and p.kind, "item", "an item flag")
eq(p and p.item, "Pink Bow", "its item, in words")
eq(PhoneBook.parse("ENGINE_WADE_HAS_ITEM").item, nil, "HAS_ITEM: an item, not named")
eq(PhoneBook.parse("ENGINE_DANA_HAS_THUNDERSTONE").item, "Thunderstone", "one word")
eq(PhoneBook.parse("ENGINE_DAY_CARE_MAN_HAS_EGG"), nil, "the Day-Care's flags are not a contact's")
p = PhoneBook.parse("ENGINE_JOEY_MONDAY_AFTERNOON")
eq(p and p.kind, "day", "the rematch day's flag")
eq(p and p.weekday, 1, "Monday")
eq(p and p.period, "day", "the afternoon is the day")
eq(PhoneBook.parse("ENGINE_HUEY_WEDNESDAY_NIGHT").period, "nite", "the night")
eq(PhoneBook.parse("ENGINE_JACK_MONDAY_MORNING").period, "morn", "the morning")
eq(PhoneBook.parse("ENGINE_FISH_SWARM"), nil, "a news flag is not parsed")
eq(PhoneBook.parse("ENGINE_GYM_LEADER_REMATCH_2"), nil, "a gym rematch is not a contact's")

local index = PhoneBook.index({ "ENGINE_JOEY_READY_FOR_REMATCH", "ENGINE_JOEY_MONDAY_AFTERNOON",
  "ENGINE_BEVERLY_HAS_NUGGET", "ENGINE_WADE_READY_FOR_REMATCH", "ENGINE_WADE_HAS_ITEM",
  "ENGINE_RALPH_READY_FOR_REMATCH" })
eq(index.JOEY.rematch, "ENGINE_JOEY_READY_FOR_REMATCH", "the index: Joey's rematch")
eq(index.JOEY.day.weekday, 1, "the index: Joey's day")
eq(index.BEVERLY.item.item, "Nugget", "the index: Beverly's Nugget")
eq(index.RALPH.news, "ENGINE_FISH_SWARM", "the index: Ralph's news")
eq(index.TODD.news, "ENGINE_GOLDENROD_DEPT_STORE_SALE_IS_ON", "the index: Todd's sale")

-- ------------------------------------------------------------ the marks
eq(PhoneBook.key({ class = "YOUNGSTER", member = "JOEY1" }), "JOEY", "a contact's trainer")
eq(PhoneBook.key({ number = 1 }), nil, "Mom is no trainer")
local on = {}
local function isSet(name) return on[name] == true end
local joey = { class = "YOUNGSTER", member = "JOEY1" }
eq(#PhoneBook.marks(joey, index, isSet), 0, "nothing waits")
on.ENGINE_JOEY_READY_FOR_REMATCH = true
local m = PhoneBook.marks(joey, index, isSet)
eq(#m == 1 and m[1].kind, "rematch", "a rematch waits")
local wade = { class = "BUG_CATCHER", member = "WADE1" }
on.ENGINE_WADE_READY_FOR_REMATCH, on.ENGINE_WADE_HAS_ITEM = true, true
m = PhoneBook.marks(wade, index, isSet)
eq(#m, 2, "a rematch and an item")
eq(m[1].kind .. "," .. m[2].kind, "rematch,item", "the rematch first")
local ralph = { class = "FISHER", member = "RALPH1" }
on.ENGINE_FISH_SWARM = true
m = PhoneBook.marks(ralph, index, isSet)
eq(m[1] and m[1].kind, "news", "Ralph's swarm")
eq(m[1] and m[1].text, "Qwilfish swarm", "its words")
eq(#PhoneBook.marks({ number = 1 }, index, isSet), 0, "Mom: no marks")

-- ------------------------------------------------------------ the second line
local w = SmallFont.width
eq(PhoneBook.second("Youngster", "Route 30", 116, w), "Youngster - Route 30", "class - place")
eq(PhoneBook.second("Bug Catcher", "Lake of Rage", 60, w), "Lake of Rage", "the place alone when both do not fit")
eq(PhoneBook.second("Pokémaniac", nil, 116, w), "Pokémaniac", "Bill: the class alone")
eq(PhoneBook.second(nil, "New Bark Town", 116, w), "New Bark Town", "Mom: the place alone")
eq(PhoneBook.second(nil, nil, 116, w), "", "nothing")

-- ------------------------------------------------------------ the scroll
local function walk(count, steps, delta)
  local c, s = 0, 0
  for _ = 1, steps do c, s = PhoneBook.step(c, s, delta or 1, count) end
  return c, s
end
local c, s = walk(1, 3)
eq(c .. "," .. s, "0,0", "one number: the cursor stays")
c, s = walk(6, 10)
eq(c .. "," .. s, "5,0", "six: the last row, no scroll")
c, s = walk(7, 10)
eq(c .. "," .. s, "5,1", "seven: the list scrolls once")
c, s = walk(35, 40)
eq(c .. "," .. s, "5,29", "35: down to the last")
c, s = PhoneBook.step(5, 29, -1, 35)
eq(c .. "," .. s, "4,29", "up moves the cursor first")
c, s = PhoneBook.step(0, 29, -1, 35)
eq(c .. "," .. s, "0,28", "up on the top row scrolls")
c, s = PhoneBook.step(0, 0, -1, 35)
eq(c .. "," .. s, "0,0", "no wrap at the top")
c, s = PhoneBook.clamp(5, 29, 30)
eq(c .. "," .. s, "5,24", "a list that shrank: the last number")
c, s = PhoneBook.clamp(3, 0, 0)
eq(c .. "," .. s, "0,0", "an empty book")

-- ------------------------------------------------------------ the book
local list = PhoneBook.compact({ 1, 0, 4, 0, 0, 15, 0, 0, 0, 0 })
eq(table.concat(list, ","), "1,4,15", "the numbers held, no holes, in order")
local contacts = {}
for i = 0, 37 do contacts[i] = {} end
eq(PhoneBook.size(contacts), 37, "every contact has a slot")
eq(PhoneBook.size({ [1] = {}, [4] = {} }), 10, "never less than the engine's ten")
contacts[60] = {}
eq(PhoneBook.size(contacts), 60, "a mod's contact past Polished's")

-- ------------------------------------------------------------ the font
for ch, g in pairs(SmallFont.GLYPHS) do
  local ok = #g == SmallFont.HEIGHT
  for y = 1, #g do ok = ok and #g[y] == #g[1] and #g[1] <= 5 end
  check(ok, "glyph " .. ch .. ": seven rows of one width, five at most")
end
for _, ch in ipairs({ "A", "Z", "a", "z", "0", "9", "é", ".", "-", ":", "'", "/" }) do
  check(SmallFont.GLYPHS[ch] ~= nil, "a glyph for " .. ch)
end
eq(SmallFont.width(""), 0, "nothing is no width")
eq(SmallFont.width("A"), 4, "one glyph, no space after")
eq(SmallFont.width("AB"), 9, "a pixel between letters")
eq(SmallFont.width("i"), 1, "i is one pixel")
eq(SmallFont.width("a b"), 4 + 1 + 2 + 1 + 4, "a space is two pixels")
eq(SmallFont.width("é"), 4, "é is one glyph")
eq(SmallFont.width("Pokémon"), SmallFont.width("Pokemon"), "é as wide as e")
local rows = SmallFont.render("Hi")
eq(#rows, 7, "rendered: seven rows")
eq(rows[1], "#..#.#", "H then i's dot")
local fit = SmallFont.fit("Bug Catcher - Ruins of Alph", 60)
check(SmallFont.width(fit) <= 60 and fit:sub(-1) == ".", "cut to fit, with a stop (" .. fit .. ")")
eq(SmallFont.fit("Route 30", 60), "Route 30", "a line that fits is not cut")
eq(SmallFont.width("\1"), 2, "a character with no glyph is a space")
check(SmallFont.missing["\1"], "and it is noted once")

-- ------------------------------------------------------------ the rows
local book = { 1, 15, 16, 17, 7, 26, 36 }
local infos = {
  [1] = { name = "Mom", place = "New Bark Town", sprite = { name = "SPRITE_MOM" } },
  [15] = { name = "Joey", className = "Youngster", place = "Route 30", marks = { { kind = "rematch" } } },
  [16] = { name = "Wade", className = "Bug Catcher", place = "Route 31" },
  [17] = { name = "Ralph", className = "Fisherman", place = "Route 32" },
  [7] = { name = "Beverly", className = "Pokéfan", place = "National Park" },
  [26] = { name = "Dana", className = "Lass", place = "Route 38" },
  [36] = { name = "Erin", className = "Picnicker", place = "Route 46" },
}
local view = PhoneList.rows(book, 0, function(id) return infos[id] end)
eq(#view, 6, "six rows in view")
eq(view[1].second, "New Bark Town", "Mom's second line")
eq(view[2].second, "Youngster - Route 30", "Joey's")
eq(view[2].marks[1].kind, "rematch", "Joey's mark")
eq(view[1].sprite.name, "SPRITE_MOM", "Mom's sprite")
view = PhoneList.rows(book, 1, function(id) return infos[id] end)
eq(view[1].name, "Joey", "scrolled by one")
eq(view[6].name, "Erin", "the seventh number in view")
eq(#PhoneList.rows({}, 0, function() return nil end), 0, "an empty book, no rows")
check(PhoneList.rowY(6) + PhoneList.ROW_H <= 17 * 8, "six rows fit the box")
for kind, mark in pairs(PhoneList.MARKS) do
  local n = #mark.rows
  local ok = n == 11
  for _, r in ipairs(mark.rows) do ok = ok and #r == n end
  check(ok, "the " .. kind .. " mark is 11x11, as the others")
  eq(PhoneList.markWidth(kind), n, "the " .. kind .. " mark's width")
end
check(#PhoneList.MARKS.rematch.rows == 11, "the rematch's swords have room for guards")

-- ------------------------------------------------------------ PR 2: the page
local PhoneInfo = require("cart.runtime.ui.PhoneInfo")
local function pageChecks()
eq(PhoneBook.fightCountAddress("JACK"), 0xda3e, "wJackFightCount")
eq(PhoneBook.fightCountAddress("JOEY"), 0xda45, "wJoeyFightCount")
eq(PhoneBook.fightCountAddress("ERIN"), 0xda59, "wErinFightCount")
eq(PhoneBook.fightCount({ scriptMem = { [0xda45] = 3 } }, "JOEY"), 3, "Joey's count from the VM's store")
eq(PhoneBook.fightCount({ scriptMem = { ["55877"] = 2 } }, "JOEY"), 2, "a key the serializer made a string")
eq(PhoneBook.fightCount({}, "JOEY"), 0, "never written: 0")
eq(PhoneBook.fightCount({ scriptMem = {} }, "MOM"), 0, "not a phone trainer: 0")
eq(PhoneInfo.dayText({ weekday = 1, period = "day" }), "Mon day", "the rematch day")
eq(PhoneInfo.dayText({ weekday = 0, period = "nite" }), "Sun night", "Sunday night")
eq(PhoneInfo.dayText(nil), nil, "no day")
local tally = {}
eq(PhoneBook.countBattle(tally, "JOEY1"), 1, "a battle with Joey's first team")
eq(PhoneBook.countBattle(tally, "JOEY3"), 2, "a rematch counts for the same Joey")
eq(PhoneBook.battles(tally, "JOEY"), 2, "Joey's battles")
eq(PhoneBook.battles(tally, "WADE"), 0, "never fought: 0")
eq(PhoneBook.battles({}, "JOEY"), 0, "a save from before: 0")
eq(PhoneBook.countBattle(tally, nil), nil, "no member, nothing counted")
local Counters = require("cart.runtime.Counters")
local saveB = {}
local function ended(core, result)
  Counters.onEnded(saveB, { battle = { battle = core }, result = result })
end
ended({ trainer = { memberId = "JOEY2" } }, "win")
ended({ trainer = { memberId = "JOEY2" } }, "lose")
ended({ wild = true, enemy = {} }, "win")
eq(PhoneBook.battles(saveB, "JOEY"), 2, "the battle's end counts Joey's battles, won or lost")
local joeys = { { id = "JOEY1" }, { id = "JOEY2" }, { id = "JOEY3" }, { id = "JOEY4" }, { id = "JOEY5" },
  { id = "MIKEY1" } }
local id, at, total = PhoneInfo.teamOf("JOEY1", 0, joeys)
eq(id .. " " .. at .. "/" .. total, "JOEY1 1/5", "count 0: the first team")
id, at = PhoneInfo.teamOf("JOEY1", 2, joeys)
eq(id .. " " .. at, "JOEY3 3", "count 2: the third")
id, at = PhoneInfo.teamOf("JOEY1", 9, joeys)
eq(id .. " " .. at, "JOEY5 5", "capped at the last team")
local page = PhoneInfo.page({ name = "Joey", className = "Youngster", place = "Route 30", member = "JOEY1",
  count = 1, teamRows = joeys, flags = index.JOEY, marks = { { kind = "rematch" } } })
local texts = {}
for _, r in ipairs(page.rows) do texts[#texts + 1] = r.text end
eq(table.concat(texts, "|"), "Youngster|Route 30|Rematch: Mon day|Battles: 0|Team 2 of 5", "Joey's page rows")
check(page.rows[1].grey and not page.rows[2].grey, "the class grey, as the mock-up")
eq(page.team.id, "JOEY2", "the team last fought")
eq(page.marks[1].text, "Wants a rematch!", "what waits")
page = PhoneInfo.page({ name = "Beverly", member = "BEVERLY1", flags = index.BEVERLY, marks = {} })
eq(page.marks[1].text, "Nothing waiting", "a trainer with nothing waiting")
eq(page.marks[2] and page.marks[2].text, "Can give: Nugget", "and what she can give, grey")
check(page.marks[2] and page.marks[2].grey, "grey")
page = PhoneInfo.page({ name = "Beverly", member = "BEVERLY1", flags = index.BEVERLY,
  marks = { { kind = "item", item = "Nugget" } } })
eq(page.marks[1].text, "Has a Nugget for you!", "the item waiting")
eq(#page.marks, 1, "no grey line while it waits")
page = PhoneInfo.page({ name = "Mom", place = "New Bark Town", number = 1, about = "Saving your money: ¥500" })
eq(page.team, nil, "Mom: no team")
eq(#page.marks, 0, "Mom: no marks line")
eq(page.about, "Saving your money: ¥500", "Mom: what calling her does")
eq(PhoneInfo.page({ name = "Bill", number = 3 }).about, PhoneInfo.ABOUT[3], "Bill's line")
local three = PhoneInfo.teamSlots({ 21, 22, 23 }, SmallFont.width)
check(three.label and three.text[1] == "Lv21", "three mons: the label and Lv")
local four = PhoneInfo.teamSlots({ 21, 22, 23, 24 }, SmallFont.width)
check(four.label and four.text[4] == "24", "four mons: the label and bare levels")
check(four.x[4] + 16 + SmallFont.width("24") <= PhoneList.X + PhoneList.W - 2, "four mons fit the row")
local six = PhoneInfo.teamSlots({ 25, 30, 28, 99, 30, 30 }, SmallFont.width)
check(not six.label and six.range and six.range.text == "Lv25-99", "six mons: icons, then the levels' range")
check(six.range.x + SmallFont.width(six.range.text) <= PhoneList.X + PhoneList.W - 2, "six mons fit the row")
eq(PhoneInfo.teamSlots({ 30, 30, 30, 30, 30 }, SmallFont.width).range.text, "Lv30", "one level: no range")
for n, line in pairs(PhoneInfo.ABOUT) do
  check(SmallFont.width(line) <= PhoneList.W - 8, "the line for number " .. n .. " fits")
end
end
pageChecks()

print(("polished cart phonebook: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
