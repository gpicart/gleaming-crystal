-- The START menu as a phone (docs/dev/phone-menu-plan.md): the grid's
-- cursor and scroll (ui/PhoneGrid.lua) for 1 to 13 rows, and the phone's
-- pure parts (ui/PhoneMenu.lua): the row key, the default tile's letter, the
-- bar's clock and the START MENU option.  Without LOVE.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local PhoneGrid = require("cart.runtime.ui.PhoneGrid")
local PhoneMenu = require("cart.runtime.ui.PhoneMenu")
local Options = require("cart.runtime.Options")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function items(n)
  local out = {}
  for i = 1, n do out[i] = { label = "Row" .. i, value = "r" .. i } end
  return out
end

local function grid(n, index, rows)
  return PhoneGrid.new({ items = items(n), index = index, rows = rows })
end

-- ------------------------------------------------------------ moves
do
  local g = grid(11, 1)
  eq(g:target("right"), 2, "right: the next icon")
  eq(g:target("left"), 11, "left on the first: the last")
  eq(g:target("down"), 4, "down: a row below")
  eq(g:target("up"), 10, "up on the first row: the last row, same column")
  g.index = 3
  eq(g:target("right"), 4, "right at a row's end: the next row's first")
  eq(g:target("up"), 11, "up from column 3: the last row has no column 3, so the last icon")
  g.index = 8
  eq(g:target("down"), 11, "down onto a short last row: the last icon")
  g.index = 10
  eq(g:target("down"), 1, "down on the last row: the first row, same column")
  g.index = 11
  eq(g:target("right"), 1, "right on the last: the first")
  eq(g:target("down"), 2, "down from the last row's column 2: column 2 on top")
end

-- Every count from 1 to 13: every move lands on a row, and from any icon
-- the arrows reach every other one.
for n = 1, 13 do
  local g = grid(n, 1)
  for i = 1, n do
    for _, dir in ipairs({ "up", "down", "left", "right" }) do
      g.index = i
      local to = g:target(dir) or i
      check(to >= 1 and to <= n, ("%d rows: %s from %d lands in range (%s)"):format(n, dir, i, tostring(to)))
    end
  end
  for at = 1, n do
    g.index = 1
    g:ensureVisible()
    local cols = g.cols
    for _ = 1, 40 do
      if g.index == at then break end
      local dr = math.floor((at - 1) / cols) - math.floor((g.index - 1) / cols)
      g:move(dr > 0 and "down" or dr < 0 and "up" or (at > g.index and "right" or "left"))
    end
    check(g.index == at, ("%d rows: the driver walk reaches %d"):format(n, at))
    local row = g:rowOf(g.index)
    check(row >= g.scroll and row < g.scroll + g.rows,
      ("%d rows: %d is in view (scroll %d)"):format(n, at, g.scroll))
  end
end

-- ------------------------------------------------------------ scroll
do
  local g = grid(11, 1)
  eq(#g:visible(), 9, "nine in view")
  check(g:moreBelow() and not g:moreAbove(), "more below, none above")
  g:move("up")
  eq(g.index, 10, "up from the top wraps to the last row")
  eq(g.scroll, 1, "and scrolls one row")
  eq(#g:visible(), 8, "rows 2 to 4 in view: 8 icons")
  eq(g:visible()[1].index, 4, "the first in view is the fourth")
  check(g:moreAbove() and not g:moreBelow(), "more above now")
  g:move("down")
  eq(g.index, 1, "down from the last row: back on top")
  eq(g.scroll, 0, "and the view with it")
  local nine = grid(9, 9)
  check(not nine:moreBelow() and not nine:moreAbove(), "nine fit: no arrows")
  local remembered = grid(11, 11)
  eq(remembered.scroll, 1, "a remembered cursor on the last row opens scrolled")
  local contest = grid(8, 7, 2)
  eq(contest.scroll, 1, "two rows in view (the contest): row 3 scrolls one")
  eq(grid(3, 9).index, 3, "an index past the end is clamped")
end

-- ------------------------------------------------------------ input
do
  local pressed
  local input = { wasPressed = function(_, k) return k == pressed end }
  local chosen, cancelled
  local g = PhoneGrid.new({ items = items(5), index = 2,
    onChoose = function(value, index) chosen = { value, index } end,
    onCancel = function() cancelled = true end })
  pressed = "right"; g:update(input)
  eq(g.index, 3, "RIGHT moves")
  pressed = "a"; g:update(input)
  check(chosen and chosen[1] == "r3" and chosen[2] == 3, "A chooses the icon by value and index")
  pressed = "b"; g:update(input)
  check(cancelled, "B cancels")
  pressed = "select"
  check(not g:update(input), "SELECT is not the grid's")
  eq(g:current().value, "r3", "current()")
end

-- ------------------------------------------------------------ phone parts
eq(PhoneMenu.keyOf({ value = "pokedex", label = "Pokédex" }), "pokedex", "a row's key: its id")
eq(PhoneMenu.keyOf({ label = "DexNav" }), "DexNav", "a row without one: its label")
eq(PhoneMenu.initial("follower"), "F", "the default tile: the first letter, upper case")
eq(PhoneMenu.initial("\xc3\xa9t\xc3\xa9"), "\xc3\xa9", "a UTF-8 first letter kept whole")
eq(PhoneMenu.initial("<PO><KE>gear"), "P", "the ligature reads as P")
eq(PhoneMenu.initial(""), "?", "an empty label")
local day, clock, extra = PhoneMenu.clockText(3, 10, 44)
eq(day, "Tue", "the bar's day")
eq(clock, "10:44", "the clock")
eq(extra, nil, "no AM/PM icon: the clock is 24-hour")
eq(select(2, PhoneMenu.clockText(1, 0, 5)), "0:05", "midnight is 0")
eq(select(2, PhoneMenu.clockText(1, 13, 5)), "13:05", "afternoon")
eq(select(2, PhoneMenu.clockText(3, 21, 7)), "21:07", "night")
eq(PhoneMenu.clockText(7, 0, 0), "Sat", "Saturday")
check(PhoneMenu.isStartMenu({ isPhoneMenu = true }) and not PhoneMenu.isStartMenu({}), "isStartMenu")
eq(#PhoneMenu.LIST_POKEGEAR:gsub("<PO><KE>", "PK"), 6, "the LIST's Pokégear: six tiles")

-- ------------------------------------------------------------ the option
eq(Options.get({}, "startMenu"), "phone", "START MENU: the phone by default")
eq(Options.get({ gleamingOptions = { startMenu = "list" } }, "startMenu"), "list", "LIST kept")
eq(Options.get({ gleamingOptions = { startMenu = "grid" } }, "startMenu"), "phone", "a bad value reads the default")
eq(Options.BY_KEY.startMenu.group, "comfort", "on the COMFORT page")


-- ------------------------------------------------------------ icons (PR 2)
local PhoneIcons = require("cart.runtime.ui.PhoneIcons")
local function icons()
for key, def in pairs(PhoneIcons.ICONS) do
  check(PhoneIcons.valid(def.rows), key .. ": 16 rows of 16")
  check(#def.colour == 3, key .. ": a colour")
end
for _, id in ipairs({ "pokedex", "pokemon", "pack", "pokegear", "status", "save", "option", "mods", "quit",
    "quitContest" }) do
  eq(PhoneIcons.lookup({ value = id, label = "x" }).rows, PhoneIcons.ICONS[id].rows, id .. " by its id")
end
eq(PhoneIcons.lookup({ label = "DexNav", icon = "dexnav" }).key, "dexnav", "DexNav by its icon field")
eq(PhoneIcons.lookup({ label = "Box", icon = "box" }).key, "box", "Box by its icon field")
local plain = PhoneIcons.lookup({ label = "Follower" })
check(plain.rows == nil and plain.colour == PhoneIcons.DEFAULT_COLOUR, "a mod row with none: the default")
check(PhoneIcons.lookup({ label = "X", icon = "nope" }).rows == nil, "an unknown icon key: the default")
local art = {}
for y = 1, 16 do art[y] = ("#."):rep(8) end
local own = PhoneIcons.lookup({ label = "Gem", icon = { rows = art, colour = { 1, 2, 3 } } })
check(own.rows == art and own.colour[3] == 3, "a mod's drawing and colour")
check(PhoneIcons.lookup({ label = "Gem", icon = art }).rows == art, "the 16 rows alone")
eq(PhoneIcons.lookup({ label = "Gem", icon = art }).colour, PhoneIcons.DEFAULT_COLOUR, "on grey")
art[3] = "#"
check(PhoneIcons.lookup({ label = "Bad", icon = art }).rows == nil, "a broken drawing: the default")
end
icons()


-- ------------------------------------------------------------ order (PR 3)
local function order()
  local function rows(...)
    local out = {}
    for _, k in ipairs({ ... }) do out[#out + 1] = { value = k, label = k:upper() } end
    return out
  end
  local function keys(list)
    local out = {}
    for i, item in ipairs(list) do out[i] = PhoneMenu.keyOf(item) end
    return table.concat(out, ",")
  end
  local base = rows("pokedex", "pokemon", "pack", "save", "quit")
  eq(keys(PhoneMenu.applyOrder(base, nil)), "pokedex,pokemon,pack,save,quit", "no order: the hook's")
  eq(keys(PhoneMenu.applyOrder(base, { "save", "pack" })), "save,pack,pokedex,pokemon,quit",
    "the named rows first, the rest in the hook's order")
  eq(keys(PhoneMenu.applyOrder(base, { "save", "gone", "save", 3, "pack" })), "save,pack,pokedex,pokemon,quit",
    "unknown, repeated and odd keys skipped")
  local mod = rows("pokedex", "pokemon")
  mod[#mod + 1] = { label = "Follower" }
  eq(keys(PhoneMenu.applyOrder(mod, { "pokemon", "pokedex" })), "pokemon,pokedex,Follower",
    "a new row (a mod's, by label) lands at the end")
  -- Saving: the shown rows take the shown places; the others stay put.
  eq(table.concat(PhoneMenu.mergeOrder(nil, rows("b", "a", "c")), ","), "b,a,c", "a first save: the rows as shown")
  eq(table.concat(PhoneMenu.mergeOrder({ "a", "pack", "b", "c", "quit" }, rows("c", "a", "b")), ","),
    "c,pack,a,b,quit", "the contest (no Bag, no Quit): they keep their places")
  eq(table.concat(PhoneMenu.mergeOrder({ "a", "b" }, rows("b", "a", "new")), ","), "b,a,new",
    "a row not saved yet goes on the end")
  local list = rows("a", "b", "c", "d")
  PhoneMenu.moveItem(list, 1, 3)
  eq(keys(list), "b,c,a,d", "moving an icon shifts the others")
  PhoneMenu.moveItem(list, 4, 1)
  eq(keys(list), "d,b,c,a", "and back to the front")
  PhoneMenu.moveItem(list, 2, 9)
  eq(keys(list), "d,b,c,a", "out of range: nothing moves")
end
order()

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
