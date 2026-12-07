-- Polished's Apricorn Box, fruit trees and Kurt's menu (cart/runtime/
-- ApricornBox.lua), without the ROM.  The real run is
-- cart/tests/drivers/azalea.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Box = dofile("cart/runtime/ApricornBox.lua")

local checks = require("tests.polished_harness").new()
local check = checks.check

-- The box: seven counts, at most 99 each (Script_giveapricorn).
local save = {}
check(not Box.any(save), "a new box is empty")
check(Box.add(save, 5, 3), "three White Apricorns go in")
check(save.polishedApricorns[5] == 3 and #save.polishedApricorns == 7, "the box keeps seven counts")
check(Box.any(save), "and holds some")
save.polishedApricorns[2] = 97
check(not Box.add(save, 2, 3), "97 + 3 is past 99: refused")
check(save.polishedApricorns[2] == 97, "and nothing is added")
check(Box.add(save, 2, 2), "97 + 2 is 99: taken")
local list = Box.list(save)
check(#list == 2 and list[1].n == 2 and list[2].n == 5, "the menu lists Blu then Wht (number order)")

-- The plural table (data/text/plural_table.asm).
check(Box.plural("Oran Berry", 2) == "Oran Berries", "Berry -> Berries")
check(Box.plural("Oran Berry", 1) == "Oran Berry", "one stays one")
check(Box.plural("Sweet Honey", 3) == "Sweet Honey", "Honey stays")
check(Box.plural("Mulch", 2) == "Mulches", "Mulch -> Mulches")
check(Box.plural("Leftovers", 2) == "Leftovers", "Leftovers stay")
check(Box.plural("Leaf", 2) == "Leaves", "f -> ves")
check(Box.plural("Potion", 2) == "Potions", "everything else takes an s")

-- FruitTreeScript, with a fake VM.
local T = {
  _FruitBearingTreeText = "tree", _NothingHereText = "nothing", _WantToUseMulchText = "mulch?",
  _UsedMulchText = "mulched", _NoApricornBoxText = "nobox", _HeyItsFruitText = "hey {STRBUF}",
  _ApricornBoxIsFullText = "boxfull", _PutAwayTheApricornText = "putaway {STRBUF}",
  _FruitPackIsFullText = "bagfull", _ObtainedOneFruitText = "one {STRBUF}",
  _ObtainedTwoFruitText = "two {STRBUF}", _ObtainedThreeFruitText = "three {STRBUF}",
}
local function fake(opts)
  local io = { text = T, save = opts.save or {}, shown = {}, picked_ = opts.picked or false,
    bag = opts.bag or {} }
  io.show = function(body) io.shown[#io.shown + 1] = body:gsub("{STRBUF}", io.buf or "") end
  io.buffer = function(name) io.buf = name end
  io.yesNo = function() return opts.yes end
  io.picked = function() return io.picked_ end
  io.pick = function() io.picked_ = true end
  io.unpick = function() io.picked_ = false end
  io.hasBox = function() return opts.box end
  io.hasMulch = function() return (io.bag.MULCH or 0) > 0 end
  io.takeMulch = function() io.bag.MULCH = io.bag.MULCH - 1 end
  io.apricornName = function(n) return ({ [5] = "Wht Apricorn" })[n] or "?" end
  io.fruitName = function() return "Oran Berry" end
  io.giveItem = function(q)
    if (opts.room or 99) < q then return false end
    io.bag.ORAN = (io.bag.ORAN or 0) + q
    return true
  end
  io.sound = function() io.sounded = true end
  io.notify = function() io.notified = true end
  io.random = function() return opts.roll or 2 end
  return io
end
local function said(io) return table.concat(io.shown, " / ") end

local io = fake({ box = false })
local result = Box.fruitTree(io, 1, 5)
check(result == "nobox" and said(io) == "tree / nobox", "an Apricorn without the box: nothing to put it in")
check(not io.picked_, "and the tree keeps its fruit")

io = fake({ box = true, roll = 3 })
local got
result, got = Box.fruitTree(io, 1, 5)
check(result == "apricorn" and got == 3, "three Apricorns into the box")
check(said(io) == "tree / hey Wht Apricorn / three Wht Apricorn / putaway Wht Apricorn",
  "Polished's lines, with no plural for Apricorns: " .. said(io))
check(io.save.polishedApricorns[5] == 3 and io.picked_ and io.sounded, "counted, picked, the jingle")

io = fake({ box = true, roll = 3, save = { polishedApricorns = { 0, 0, 0, 0, 97, 0, 0 } } })
result, got = Box.fruitTree(io, 1, 5)
check(got == 2 and io.save.polishedApricorns[5] == 99, "a box near full takes two of three")

io = fake({ box = true, roll = 1, save = { polishedApricorns = { 0, 0, 0, 0, 99, 0, 0 } } })
result = Box.fruitTree(io, 1, 5)
check(result == "full" and not io.picked_, "a full box: the tree keeps its fruit")

io = fake({ roll = 2 })
result, got = Box.fruitTree(io, 3, 120)
check(result == "berry" and got == 2 and io.bag.ORAN == 2, "two Berries into the bag")
check(said(io) == "tree / hey Oran Berry / two Oran Berries", "pluralized after the Hey line: " .. said(io))
check(io.notified, "and the pocket line")

io = fake({ roll = 3, room = 1 })
result, got = Box.fruitTree(io, 3, 120)
check(got == 1 and said(io):find("one Oran Berries", 1, true),
  "a bag with room for one: Polished pluralizes by the roll: " .. said(io))

io = fake({ picked = true, bag = { MULCH = 1 }, yes = true })
result = Box.fruitTree(io, 3, 120)
check(result == "mulch" and io.bag.MULCH == 0 and not io.picked_, "Mulch on a picked tree: used, the fruit back")
check(said(io) == "tree / nothing / mulch? / mulched", "the Mulch lines")
io = fake({ picked = true })
result = Box.fruitTree(io, 3, 120)
check(result == "nothing" and said(io) == "tree / nothing", "a picked tree without Mulch: nothing here")

-- Kurt's menu.
save = { polishedApricorns = { 0, 4, 0, 0, 2, 0, 0 } }
local names = { "Red Apricorn", "Blu Apricorn", "Ylw Apricorn", "Grn Apricorn", "Wht Apricorn" }
local rowsSeen
local n, q = Box.selectForKurt(save, names, function(rows) rowsSeen = rows return 2 end,
  function(max) return max end)
check(n == 5 and q == 2, "the second row is the White Apricorn, all of them")
check(rowsSeen[1].n == 2 and rowsSeen[1].name == "Blu Apricorn" and rowsSeen[1].count == 4 and #rowsSeen == 2,
  "the rows: numbers, names and counts")
check(save.polishedApricorns[5] == 0, "and they leave the box")
n, q = Box.selectForKurt(save, names, function() return 1 end, function() return 3 end)
check(n == 2 and q == 3 and save.polishedApricorns[2] == 1, "three of four Blu Apricorns")
n, q = Box.selectForKurt(save, names, function() return nil end, function() return 1 end)
check(n == 0 and q == 0 and save.polishedApricorns[2] == 1, "B on the menu: nothing")
n = Box.selectForKurt({}, names, function() return 1 end, function() return 1 end)
check(n == 0, "an empty box: FALSE")
-- B on the quantity box goes back to the menu, the cursor on that row.
save = { polishedApricorns = { 2, 0, 0, 0, 3, 0, 0 } }
local cursors, asks = {}, 0
n, q = Box.selectForKurt(save, names, function(_, cursor)
  cursors[#cursors + 1] = cursor
  return 2
end, function()
  asks = asks + 1
  if asks == 1 then return nil end
  return 1
end)
check(n == 5 and q == 1 and save.polishedApricorns[5] == 2, "B on how many, then one White Apricorn")
check(cursors[1] == 1 and cursors[2] == 2, "the menu again, on the same row")

-- The scrolling menu (ui/ApricornMenu.lua): three rows in view, Cancel last.
local Menu = dofile("cart/runtime/ui/ApricornMenu.lua")
local rows = {}
for i = 1, 6 do rows[i] = { n = (i - 1) % 5 + 1, name = names[(i - 1) % 5 + 1], count = i } end
local menu = Menu.new(nil, { rows = rows })
local function press(key) return Menu.step(menu, function(k) return k == key end) end
local view = Menu.view(menu)
check(#view == 3 and view[1].picked and view[1].y == 1 and view[3].y == 7, "three rows from row 1, three apart")
check(view[2].count == 2 and view[2].n == 2 and not view[1].cancel, "with their numbers and counts")
press("up")
check(menu.index == 1 and menu.scroll == 0, "no wrap at the top")
for _ = 1, 3 do press("down") end
check(menu.index == 4 and menu.scroll == 1, "the fourth row scrolls the list by one")
press("down"); press("down"); press("down")
view = Menu.view(menu)
check(menu.index == 7 and menu.scroll == 4 and view[3].cancel and view[3].name == "Cancel", "Cancel is the last row")
check(press("a") == 0, "A on Cancel: 0")
menu.index = 3
check(press("a") == 3, "A on a row: that row")
check(press("b") == 0, "B: 0")
menu = Menu.new(nil, { rows = { rows[1] } , cursor = 9 })
check(menu.index == 2 and menu.scroll == 0 and #Menu.view(menu) == 2, "one kind: the row and Cancel, cursor clamped")

-- The box from the bag (ui/ApricornBoxView.lua): all seven, two rows.
local View = dofile("cart/runtime/ui/ApricornBoxView.lua")
check(#View.CELLS == 7 and View.CELLS[1].y == 25 and View.CELLS[5].y == 63, "seven cells: four, then three")
check(View.CELLS[4].x + View.CELL_W <= 160 and View.CELLS[5].x > View.CELLS[1].x
  and View.CELLS[7].y + View.CELL_H < View.FOOT_Y, "on the screen, the second row set between the first's")
check(View.move(1, "left") == 1 and View.move(7, "right") == 7, "no wrap at either end")
check(View.move(4, "right") == 5 and View.move(5, "left") == 4, "left and right run through all seven")
check(View.move(1, "down") == 5 and View.move(4, "down") == 7 and View.move(7, "up") == 3,
  "up and down between the rows")
check(View.move(2, "up") == 2 and View.move(6, "down") == 6, "and stop at the top and bottom rows")
local counts = { 0, 0, 12, 0, 99, 0, 1 }
check(View.firstHeld(counts) == 3 and View.firstHeld({}) == 1, "opens on the first Apricorn held, else Red")
check(View.total(counts) == 112, "the total in the bar")
check(View.countInk(0) == "grey" and View.countInk(12) == "ink" and View.countInk(99) == "gold",
  "grey at 0, gold at 99")
local g = View.grey({ 248, 0, 0 })
check(g[1] == g[2] and g[2] == g[3] and g[1] > 140, "an empty slot's icon in pale grey")
local boxView = View.new(nil, { counts = counts })
local function pressBox(key) return View.step(boxView, function(k) return k == key end) end
check(boxView.index == 3, "the screen opens on Ylw")
check(not pressBox("a") and boxView.index == 3, "A does nothing")
check(not pressBox("down") and boxView.index == 7, "down moves the cursor")
check(pressBox("b"), "B closes it")
check(Box.SHORT[7] == "Pnk" and Box.BALLS[3] == "MOON_BALL", "Ylw makes Moon Balls")

print(("polished_cart_apricorn_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
