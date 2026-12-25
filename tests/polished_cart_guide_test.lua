-- Phase 27, PR 4: the GUIDE (cart/runtime/Guide.lua, cart/runtime/ui/Guide.lua):
-- every entry names a module and a function that exist, every player-facing
-- module has an entry, the titles and the pages fit, the marks, EXTRAS'
-- entries hidden, the PC's row, the screen's cursor; the categories' grid and
-- the three levels (docs/dev/guide-pages-plan.md, PR 1).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Guide = require("cart.runtime.Guide")
local Screen = require("cart.runtime.ui.Guide")
local SmallFont = require("cart.runtime.ui.SmallFont")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- The cart's player-facing modules: a later phase that adds one adds it here
-- and gives it an entry.
local PLAYER_FACING = {
  "Options", "battle.AiSharp", "battle.Scaling", "LevelCap", "battle.Experience", "Autosave",
  "Nuzlocke", "Randomizer", "challenge.Runs", "Starter", "Rivals", "Alpha", "Wanderer", "Challenger",
  "LeaderRematches", "Heist", "battle.QuickItem", "OrangeGyms", "Rogue", "Annex", "GoldenrodPeople",
  "EggTutor", "UndergroundMarket", "Missions", "Outbreaks", "DailyWeather", "MysteryGift", "Bed",
  "House", "HouseDecor", "Garden", "HoneyTree", "GardenPen", "HouseLot", "HouseDummy", "HouseServices",
  "HouseVisitors", "ui.Agenda", "RadioTexts", "MapMarks", "DexNav", "Relearn", "battle.Stats",
  "ui.DexEvolution", "ui.PackSort", "Records", "Evolutions",
  -- Phase 28.
  "RivalsFinale", "Cup", "Completion",
  -- Phase 29.
  "HouseDayCare", "CompletionPrizes",
  -- The category prizes, PR 2.
  "Achievements",
  -- The new TMs and move tutors.
  "TmPlaces", "NewTutors",
  -- The hidden events' hints.
  "KurtGsBall",
}

-- ------------------------------------------------------------ the entries
local cats, byModule = {}, {}
local OptionsView = require("cart.runtime.ui.OptionsView")
for _, c in ipairs(Guide.CATEGORIES) do
  cats[c.name] = true
  check(OptionsView.footer(c.desc).fits, c.name .. ": its description fits the footer")
end
local titles = {}
for i, e in ipairs(Guide.ENTRIES) do
  local label = ("entry %d (%s)"):format(i, tostring(e.title))
  check(cats[e.cat], label .. ": a category")
  check(type(e.title) == "string" and #e.title > 0 and #e.title <= 16, label .. ": title of 16 at most")
  check(not titles[e.title], label .. ": a title of its own")
  titles[e.title] = true
  for _, k in ipairs({ "text", "where", "opens" }) do
    check(type(e[k]) == "string" and #e[k] > 0, label .. ": " .. k)
  end
  local polished = e.polished or e.cat == "Special trainers" or e.cat == "Legendaries"
  check(polished or e.module, label .. ": a module, unless it is Polished's own")
  if e.module then
    local ok, m = pcall(require, "cart.runtime." .. e.module)
    check(ok and type(m) == "table", label .. ": module " .. e.module .. " exists")
    if ok and e.fn then check(type(m[e.fn]) == "function", label .. ": " .. e.module .. "." .. e.fn .. " exists") end
    byModule[e.module] = true
  else
    check(not e.fn, label .. ": no fn without a module")
  end
  if e.species then
    check(e.cat == "Legendaries" and type(e.species) == "table" and #e.species > 0, label .. ": species in Legendaries")
  end
  for _, line in ipairs(Screen.pageLines(e)) do
    check(SmallFont.width(line) <= Screen.PAGE_W, ("%s: %q fits"):format(label, line))
  end
end
for _, name in ipairs(PLAYER_FACING) do check(byModule[name], name .. " has an entry") end
for _, c in ipairs(Guide.CATEGORIES) do
  local any = false
  for _, e in ipairs(Guide.ENTRIES) do any = any or e.cat == c.name end
  check(any, c.name .. " has entries")
end

-- ------------------------------------------------------------ the marks
local fresh = { player = { name = "KRIS" } }
local catsOn = Guide.categories(fresh, true, { badges = 0, hof = false })
eq(#catsOn, #Guide.CATEGORIES, "every category with EXTRAS on")
eq(catsOn[1].name, Guide.CATEGORIES[1].name, "in the grid's order")
local function catOf(list, name)
  for _, c in ipairs(list) do if c.name == name then return c end end
end
local function rowOf(list, title)
  for _, c in ipairs(list) do
    for _, r in ipairs(c.rows) do if r.entry.title == title then return r end end
  end
end
check(rowOf(catsOn, "Gleaming page").mark, "an always-open entry is marked")
local lot = rowOf(catsOn, "The lot")
check(lot and not lot.mark, "the lot is not marked without a house")
local dummy = rowOf(catsOn, "Practice dummy")
check(dummy and not dummy.mark, "the dummy is not marked without the upgrade")
local function count(list)
  local n = 0
  for _, c in ipairs(list) do
    eq(c.count, #c.rows, c.name .. ": its count")
    n = n + c.count
  end
  return n
end
eq(count(catsOn), #Guide.ENTRIES, "every entry listed with EXTRAS on")
local garden = catOf(catsOn, "Garden")
eq(garden and garden.count, 5, "Garden has its five entries")
check(rowOf({ garden }, "The honey tree") and not rowOf({ catOf(catsOn, "House") }, "The garden"), "split from House")
local off = Guide.categories(fresh, false, { badges = 0, hof = false })
local hidden = 0
for _, e in ipairs(Guide.ENTRIES) do if e.extras then hidden = hidden + 1 end end
check(hidden > 0, "some entries are EXTRAS'")
eq(count(off), #Guide.ENTRIES - hidden, "EXTRAS' entries hidden with EXTRAS Off")
check(not rowOf(off, "Your house"), "the house hidden with EXTRAS Off")
check(not catOf(off, "House") and not catOf(off, "Garden"), "House and Garden not shown with EXTRAS Off")
check(Guide.meets({}, { badges = 3 }, { badges = 3 }), "three badges meet three")
check(not Guide.meets({}, { badges = 3 }, { badges = 2 }), "two do not")
check(not Guide.meets({}, { hof = true }, { hof = false }), "the Hall of Fame not entered")

-- ------------------------------------------------------------ the PC's row
local pc = Guide.pcRows({ { id = "withdraw" }, { id = "cart_gift" }, { id = "turnoff" } })
eq(pc[3].id, "cart_guide", "the GUIDE before TURN OFF")
eq(#Guide.pcRows(pc), 4, "added once")
local pc2 = Guide.pcRows({ { id = "withdraw" } })
eq(pc2[2].id, "cart_guide", "last without TURN OFF")

-- ------------------------------------------------------------ PR 2
local special, legend = catOf(catsOn, "Special trainers"), catOf(catsOn, "Legendaries")
eq(special and special.count, 13, "thirteen special trainers")
eq(legend and legend.count, 10, "ten Legendaries entries")
eq(catOf(catsOn, "Places").count, 15, "Places: twelve, and three that came with 3.3.0")
check(not rowOf(catsOn, "Johto trainers") and not rowOf(catsOn, "Kanto trainers"), "the two trainers' entries are gone")
for _, t in ipairs({ "Steven", "Lorelei", "Valerie", "Rei", "Cynthia", "Agatha", "Kukui", "Bill", "Maylene",
  "Flannery", "Victor", "Imakuni", "Larry" }) do
  check(rowOf({ special }, t), t .. " has an entry")
end
check(not rowOf(catsOn, "Suicune").caught, "Suicune not caught on a fresh save")
local withSuicune = { pokedex = { caught = { SUICUNE = true, RAIKOU = true } } }
local cs = Guide.categories(withSuicune, true, { badges = 8, hof = false })
check(rowOf(cs, "Suicune").caught, "Suicune caught")
check(not rowOf(cs, "Raikou and Entei").caught, "Raikou alone is not both")
check(rowOf(cs, "Valerie").mark, "Valerie marked once Suicune is caught")
check(not rowOf(cs, "Bill").mark, "Bill not marked without Entei")
withSuicune.pokedex.caught.ENTEI = true
cs = Guide.categories(withSuicune, true, { badges = 8, hof = false })
check(rowOf(cs, "Raikou and Entei").caught and rowOf(cs, "Bill").mark, "both beasts: Caught, and Bill marked")
check(not rowOf(cs, "Ho-Oh").mark, "Ho-Oh waits for the Hall of Fame too")
local sr = Screen.model(catOf(cs, "Legendaries").rows, 2, 0)
eq(sr.items[2].text, "Caught", "a caught legendary's row says Caught")
check(not sr.footer.lines[1]:find("^Not available"), "and its footer is its text")
eq(Screen.cardLabel(special), "Sp. trainers", "Special trainers shortened on its card")

-- ------------------------------------------------------------ the grid
local n = #catsOn
local places = Screen.gridPlaces(n)
for i, p in ipairs(places) do
  check(p.y >= OptionsView.LIST_Y and p.y + p.h <= OptionsView.FOOT_Y and p.x + p.w <= OptionsView.W,
    catsOn[i].name .. ": its card on screen")
  check(SmallFont.width(Screen.cardLabel(catsOn[i])) <= p.w - 14, catsOn[i].name .. ": its name fits the card")
end
for rowsN = 1, 6 do
  local ps = Screen.gridPlaces(rowsN * 2)
  local last = ps[#ps]
  check(last.y + last.h <= OptionsView.FOOT_Y and last.h >= SmallFont.HEIGHT + 4, rowsN .. " rows of cards fit")
end
eq(Screen.cardLabel({ name = "Special trainers", short = "Sp. trainers", count = 13 }), "Sp. trainers",
  "a long name shortened on the card")
eq(Screen.gridMove(n, 1, "right"), 2, "right to the second column")
eq(Screen.gridMove(n, 2, "right"), 2, "right from the second stays")
eq(Screen.gridMove(n, 2, "left"), 1, "left back")
eq(Screen.gridMove(n, 1, "left"), 1, "left from the first column stays")
eq(Screen.gridMove(n, 1, "down"), 3, "down a row")
eq(Screen.gridMove(n, 3, "up"), 1, "up a row")
eq(Screen.gridMove(n, 1, "up"), 1, "up from the top stays")
eq(Screen.gridMove(9, 8, "down"), 9, "down from the right onto a short last row")
eq(Screen.gridMove(9, 9, "down"), 9, "down from the last stays")
eq(Screen.gridMove(9, 9, "right"), 9, "right from a lone last card stays")
eq(Screen.gridMove(8, 7, "down"), 7, "down from the last row stays")
local gm = Screen.gridModel(catsOn, 3)
eq(#gm.cards, n, "a card a category")
check(gm.cards[3].hot and not gm.cards[1].hot, "the picked card")
eq(gm.right, ("%d entries"):format(#Guide.ENTRIES), "the bar counts every entry")
check(gm.footer.lines[1] and gm.footer.fits, "the category's description in the footer")
eq(#Screen.gridModel(off, 1).cards, #off, "the grid closes up with EXTRAS Off")

-- ------------------------------------------------------------ a category
local rows = catsOn[1].rows
local first = Screen.firstEntry(rows)
eq(first, 1, "the cursor starts on the first entry")
local c = Screen.move(rows, first, "up")
eq(c, first, "up from the first stays")
c = first
local seen = 0
repeat
  local nx = Screen.move(rows, c, "down")
  if nx == c then break end
  check(rows[nx].entry, "down lands on an entry")
  c, seen = nx, seen + 1
until false
eq(seen + 1, #rows, "down walks every entry")
local o = Screen.scrollFor(rows, c, 0)
local model = Screen.model(rows, c, o, catsOn[1].name)
local hot
for _, item in ipairs(model.items) do if item.hot then hot = item end end
check(hot and hot.y >= OptionsView.LIST_Y and hot.y + hot.h <= OptionsView.FOOT_Y, "the last entry whole on screen")
eq(model.index, #rows, "the bar counts it last")
eq(model.count, #rows, "of the category's entries")
eq(model.crumb, catsOn[1].name, "the bar names the category")
model = Screen.model(rows, first, 0)
for _, item in ipairs(model.items) do check(not item.header, "no headings in a category") end
check(model.items[1].hot and model.items[1].kind == "page", "the picked entry first, a row that opens a page")
check(#model.footer.lines >= 1, "the entry's first words in the footer")
local house = catOf(catsOn, "House").rows
local li
for i, r in ipairs(house) do if r == lot then li = i end end
model = Screen.model(house, li, Screen.scrollFor(house, li, 0))
for _, item in ipairs(model.items) do if item.hot then hot = item end end
eq(hot.text, "Not yet", "an entry the save has not opened says Not yet")
eq(hot.kind, "link", "and still opens its page")
check(model.footer.lines[1]:find("^Not available yet%."), "its footer says it is not available yet and what opens it")
local lines = Screen.pageLines(Guide.ENTRIES[1])
local fits = true
for _, l in ipairs(lines) do if SmallFont.width(l) > Screen.PAGE_W then fits = false end end
check(fits and #lines > 2, "a page in lines of the small font")
check(Screen.move(house, 1, "right") > 1, "right moves a screenful")
eq(Screen.scroll(0, 30, "a"), Screen.ROWS, "A turns a page")
eq(Screen.scroll(0, 5, "down"), 0, "a short page does not scroll")

-- ------------------------------------------------------------ the levels
local pressed
local game = { input = { wasPressed = function(_, k) return k == pressed end } }
local closed = false
local scr = Screen.new(nil, game, { categories = catsOn, onClose = function() closed = true end })
local function press(k) pressed = k scr:update(0) pressed = nil end
eq(scr.level, "grid", "the guide opens on the categories")
press("down") press("right")
eq(scr.catCursor, 4, "the grid's cursor moves")
press("a")
eq(scr.level, "list", "A opens the category")
eq(scr.rowsList, catsOn[4].rows, "its entries")
press("down") press("down")
eq(scr.cursor, 3, "the category's cursor moves")
press("a")
check(scr.page and scr.pageTitle == catsOn[4].rows[3].entry.title, "A opens the entry's page")
press("b")
check(not scr.page and scr.level == "list" and scr.cursor == 3, "B from a page lands on its entry")
press("b")
check(scr.level == "grid" and scr.catCursor == 4, "B from a category lands on it")
press("left") press("a")
eq(scr.cursor, 1, "another category opens on its first entry")
press("b") press("right") press("a")
eq(scr.cursor, 3, "a category opened again keeps its cursor")
press("b")
check(not closed, "not closed yet")
press("b")
check(closed and scr.done, "B from the categories closes the guide")

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
