-- The house's decorating mode (phase 25, PR 4): HouseDecor's cursor
-- helpers and cart/runtime/ui/HouseDecorMode.lua driven by its keys.
-- ROM-free: rows hand-built in the registry's shape.
--   luajit tests/polished_cart_housedecor_mode_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart house decor mode")
local check, eq = S.check, S.eq

local HD = require("cart.runtime.HouseDecor")
local Mode = require("cart.runtime.ui.HouseDecorMode")

local ROWS = {
  [2] = { action = "SET_UP_BED", sprite = 0x83, name = "Feathery Bed" },
  [7] = { action = "SET_UP_CARPET", sprite = 0x74, name = "Red Carpet" },
  [12] = { action = "SET_UP_PLANT", sprite = 0x71, name = "Magna Plant" },
  [13] = { action = "SET_UP_PLANT", sprite = 0x72, name = "Tropic Plant" },
  [14] = { action = "SET_UP_PLANT", sprite = 0x73, name = "Jumbo Plant" },
  [16] = { action = "SET_UP_POSTER", sprite = 0x6c, name = "Town Map" },
  [25] = { action = "SET_UP_CONSOLE", sprite = 186, name = "Wii" },
  [27] = { action = "SET_UP_BIG_DOLL", sprite = 172, name = "Big Snorlax" },
}
for id = 31, 50 do ROWS[id] = { action = "SET_UP_DOLL", sprite = 240, name = "Doll " .. id } end
local function attrOf(id) return ROWS[id] end
local CATS = {
  { label = "Bed", members = { 2 } }, { label = "Carpet", members = { 7 } },
  { label = "Plant", members = { 12, 13, 14 } }, { label = "Poster", members = { 16 } },
  { label = "Game Console", members = { 25 } }, { label = "Ornament", members = {} },
  { label = "Big Doll", members = { 27 } },
}
for id = 31, 50 do table.insert(CATS[6].members, id) end
local owned = { [2] = true, [7] = true, [12] = true, [13] = true, [14] = true, [16] = true, [25] = true, [27] = true,
  [31] = true, [32] = true }

-- ---------------------------------------------------------------- helpers

local layout = { pieces = {} }
local tx, ty = HD.target(attrOf, 12, 1, 7)
check(tx == 0 and ty == 6, "a plant from any cell of its anchor's block")
eq(HD.target(attrOf, 16, 3, 3), nil, "no poster's anchor there")
check(HD.target(attrOf, 12, 3, 3) == 2, "a plant: any floor block (2026-11-25)")
local ok, why = HD.fitsAt(layout, attrOf, 31, 4, 3, nil, { 4, 3 })
check(not ok and why == "player", "not on the player's cell")
ok, why = HD.fitsAt(layout, attrOf, 27, 4, 2, nil, { 5, 3 })
check(not ok and why == "player", "a big doll's other cells neither")
eq(HD.tint(layout, attrOf, 4, 3), "free", "a free floor cell")
eq(HD.tint(layout, attrOf, 8, 0), "free", "a poster's anchor on the wall")
eq(HD.tint(layout, attrOf, 1, 1), "no", "phase 26: the cell in front of the stairs")
eq(HD.tint(layout, attrOf, 3, 2), "free", "the old walkway takes pieces now")
eq(HD.tint(layout, attrOf, 2, 2), "no", "not in front of the PC")
local groups = HD.candidates(layout, attrOf, CATS, function(id) return owned[id] end, 0, 6)
local labels = {}
for _, g in ipairs(groups) do labels[#labels + 1] = g.label end
eq(table.concat(labels, ","), "Bed,Plant,Game Console,Ornament,Big Doll", "a corner: beds, plants and floor pieces")
groups = HD.candidates(layout, attrOf, CATS, function(id) return owned[id] end, 9, 0)
eq(#groups == 1 and groups[1].label, "Poster", "the wall: posters only")
-- Playtest (2026-12-03): on the floor cell under the wall the poster is
-- listed grey ("Goes on the wall"), not set up there.
local under = HD.offers(layout, attrOf, CATS, function(id) return owned[id] end, 8, 1)
local poster
for _, g in ipairs(under) do if g.label == "Poster" then poster = g end end
check(poster and not poster.ok and poster.rows[1].why == "wall", "under the wall: the poster grey, it goes on the wall")
local floorOnly = HD.candidates(layout, attrOf, CATS, function(id) return owned[id] end, 8, 1)
for _, g in ipairs(floorOnly) do check(g.label ~= "Poster", "under the wall: no poster to pick") end
local g2, why2 = HD.candidates(layout, attrOf, CATS, function(id) return owned[id] end, 2, 2)
check(#g2 == 0 and why2 == "nothing", "nothing in front of the PC")

-- ---------------------------------------------------------------- the mode

local sounds = {}
local closed
local function env(lay)
  return { layout = lay, attrOf = attrOf, name = function(id) return ROWS[id].name end,
    owns = function(id) return owned[id] end, categories = CATS, player = { 7, 4 }, cursor = { 7, 5 },
    sfx = function(n) sounds[#sounds + 1] = n end, onClose = function(c) closed = c end }
end
local room = { pieces = {} }
local m = Mode.new(nil, env(room))
check(m.x == 7 and m.y == 5, "the cursor starts on the table")
-- (7, 5) holds the guest book (House.BOOK, playtest 2026-11-25); the
-- table's other cells take dolls (furniture, PR 3).
eq(m:tint(), "no", "the guest book's cell: no doll")
eq(HD.tint(room, attrOf, 8, 5), "free", "the table's (8, 5): a doll may stand on it")
local function keys(list) for k in list:gmatch("%S+") do m:press(k) end end
keys("up")
check(m.x == 7 and m.y == 3, "over the player's own cell")
keys("right right")
check(m.x == 9 and m.y == 3, "to (9, 3)")
eq(m:status(), "", "nothing there")
keys("a")
-- Everything owned (playtest 2026-11-27): what won't go here greyed, why
-- at the bottom.
eq(table.concat(m.menu.labels, ","), "Bed,Carpet,Plant,Poster,Game Console,Ornament,Big Doll,Cancel",
  "several groups: every category owned")
check(m.menu.notes[2] and m.menu.notes[4] == "wall" and not m.menu.notes[1] and not m.menu.notes[6],
  "the carpet and the poster greyed (%s, %s)", tostring(m.menu.notes[2]), tostring(m.menu.notes[4]))
keys("down down down")
eq(m:status(), "Goes on the wall", "a greyed group: why at the bottom")
keys("a")
eq(table.concat(m.menu.labels, ","), "Town Map,Cancel", "its rows all the same")
check(m.menu.notes[1] == "wall", "greyed")
keys("a")
eq(m.message, "That goes on\nthe wall.", "chosen: why, nothing set up")
eq(#HD.pieces(room), 0, "nothing set up")
keys("a b")
check(m.menu and m.menu.labels[1] == "Bed", "back to the categories")
keys("down down down down down a")
eq(m.menu.labels[1], "Doll 31", "the ornaments by name")
keys("a")
eq(m.message, "Set up the\nDoll 31.", "set up")
keys("a")
check(m.message == nil and HD.at(room, attrOf, 9, 3) == 1, "the doll stands at (9, 3)")
eq(m:status(), "Doll 31", "named")
eq(m:tint(), "taken", "taken")
-- Move it.
keys("a")
eq(table.concat(m.menu.labels, ","), "Move,Put Away,Cancel", "a piece's menu")
keys("a")
check(m.moving, "picked up")
keys("left left left left left left left up")
check(m.x == 2 and m.y == 2, "the cursor at (2, 2)")
eq(m:tint(), "no", "in front of the PC: not there")
keys("a")
eq(m.message, "It won't fit\nthere.", "refused")
keys("a down a")
check(not m.moving and room.pieces[1].x == 2 and room.pieces[1].y == 3, "dropped at (2, 3)")
-- B puts a moved piece back.
keys("a a right right b")
check(not m.moving and room.pieces[1].x == 2, "B: back where it was")
-- The carpet, and a doll on it.
m.x, m.y = 4, 1
keys("a")
eq(m.menu.labels[2], "Carpet", "on the carpet's anchor: the carpet among the rest")
check(m.menu.notes[1] and not m.menu.notes[2], "the beds greyed there, not the carpet")
keys("down a a")
check(m.message and HD.count(room, attrOf, "carpet") == 1, "the carpet set up")
keys("a a")
eq(table.concat(m.menu.labels, ","), "Set Up,Move,Put Away,Cancel", "the carpet offers a floor piece over it")
keys("a")
check(m.menu, "the floor list")
-- Leave without one.
keys("b")
check(not m.menu or m.menu.labels[1] ~= "Set Up", "B backs out")
while m.menu do m:press("b") end
-- Put away.
m.x, m.y = 2, 3
keys("a down a")
eq(m.message, "Put away the\nDoll 31.", "put away")
keys("a")
check(not HD.standing(room, 31), "gone")
-- SELECT: everything, after a yes/no (NO first).
keys("select")
check(m.ask and m.ask.index == 2, "asked, the cursor on NO")
keys("a")
eq(#room.pieces, 1, "NO: the carpet stays")
keys("select up a")
eq(m.message, "Everything was\nput away.", "YES: everything")
eq(#room.pieces, 0, "the room is empty")
keys("a b")
check(m.done, "B leaves")
check(m.changed, "and the room changed")

-- No limit but the cells; a piece that would wall the door in is refused.
local walled = { pieces = { { id = 41, x = 1, y = 6 }, { id = 42, x = 3, y = 6 }, { id = 43, x = 2, y = 5 },
  { id = 44, x = 4, y = 7 } } }
m = Mode.new(nil, env(walled))
m.x, m.y = 1, 7
keys("a")
eq(m.message, Mode.TEXT.blocked, "the piece that walls the door in: it would block the way")
keys("a")
m.x, m.y = 2, 2
keys("a")
eq(m.message, Mode.TEXT.nothing, "nothing goes in front of the PC")

-- Playtest (2026-11-25): the feathery bed put away leaves a floor block
-- like any other: nothing named there, and A offers what any block offers.
local bedroom = { pieces = { { id = 2, x = 0, y = 4 } } }
m = Mode.new(nil, env(bedroom))
m.x, m.y = 0, 5
eq(m:status(), "Feathery Bed", "the bed named on its cells")
m.x, m.y = 1, 5
eq(m:status(), "", "not on its block's empty half")
m.x, m.y = 0, 5
keys("a down a")
eq(m.message, "Put away the\nFeathery Bed.", "put away")
keys("a right left")
eq(m:status(), "", "gone: nothing named there")
eq(m:tint(), "free", "a free cell")
keys("a")
check(m.menu and #m.menu.labels > 2 and m.menu.labels[1] == "Bed", "the categories, as on any block")
while m.menu do m:press("b") end
-- A bed set up from the block's right column is drawn there.
m.x, m.y = 1, 4
keys("a a a")
eq(bedroom.pieces[1] and bedroom.pieces[1].swap, "h", "set up from (1, 4): the swapped copy")
keys("a")
eq(m:status(), "Feathery Bed", "named on (1, 4)")
m.x = 0
eq(m:status(), "", "and not on (0, 4)")
-- Moving it shows where it would be drawn: one column.
m.x = 1
keys("a a")
check(m.moving, "picked up")
m.x, m.y = 4, 3
local w, h, fx, fy = m:footprint()
check(w == 1 and h == 2 and fx == 4 and fy == 2, ("the footprint: one column (%d,%d %dx%d)"):format(fx, fy, w, h))

-- Playtest (gpicart, 2026-12-06): in 3D the flat square stood a cell
-- below the cell chosen.  The mode leaves its footprint on the world for
-- the 3D frame (compat/VoxelDecorCursor.lua), which projects its corners.
do
  local VDC = require("cart.runtime.compat.VoxelDecorCursor")
  local pts = VDC.corners({ x = 2, y = 3, w = 1, h = 2 }, function(wx, wz, hh) return wx + hh, wz end, 5)
  eq(table.concat(pts, ","), "37,48,53,48,53,80,37,80", "the footprint's four corners, through the projector")
  eq(VDC.corners({ x = 0, y = 0, w = 1, h = 1 }, function() return nil end), nil, "none behind the camera")
  local hadLove = love
  love = love or { graphics = {} }
  local world = {}
  local room2 = { pieces = {} }
  local mm = Mode.new({ world = world }, { layout = room2, attrOf = attrOf, name = function() return "" end,
    owns = function() return true end, categories = {}, player = { 2, 6 }, cursor = { 4, 3 } })
  local drew = 0
  local cellRect = mm.cellRect
  mm.cellRect = function() drew = drew + 1 return nil end
  mm:drawCursor()
  local c = world.cartDecorCursor
  check(c and c.x == 4 and c.y == 3 and c.w == 1 and c.h == 1 and not c.top, "the footprint left on the world")
  eq(drew, 1, "2D: the flat square")
  c.drawn = true
  mm:drawCursor()
  eq(drew, 1, "3D: the frame drew it, no flat square")
  check(mm.perspective, "and says so")
  mm.cellRect = cellRect
  mm:exit()
  eq(world.cartDecorCursor, nil, "taken off on the way out")
  love = hadLove
end

S.finish()
