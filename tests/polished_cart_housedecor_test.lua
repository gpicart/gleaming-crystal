-- The house's decorations (phase 25, PR 3): cart/runtime/HouseDecor.lua's
-- model and painter.  ROM-free: rows hand-built in the registry's shape.
--   luajit tests/polished_cart_housedecor_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart house decor")
local check, eq = S.check, S.eq

local HD = require("cart.runtime.HouseDecor")

local ROWS = {
  [2] = { action = "SET_UP_BED", sprite = 0x83 },
  [3] = { action = "SET_UP_BED", sprite = 0x77 },
  [7] = { action = "SET_UP_CARPET", sprite = 0x74 },
  [12] = { action = "SET_UP_PLANT", sprite = 0x71 },
  [13] = { action = "SET_UP_PLANT", sprite = 0x72 },
  [14] = { action = "SET_UP_PLANT", sprite = 0x73 },
  [16] = { action = "SET_UP_POSTER", sprite = 0x6c },
  [17] = { action = "SET_UP_POSTER", sprite = 0x9c },
  [18] = { action = "SET_UP_POSTER", sprite = 0x6d },
  [25] = { action = "SET_UP_CONSOLE", sprite = 186 },
  [27] = { action = "SET_UP_BIG_DOLL", sprite = 172 },
  [1] = { action = "PUT_AWAY_BED" },
}
for id = 31, 50 do ROWS[id] = { action = "SET_UP_DOLL", sprite = 240 } end
local function attrOf(id) return ROWS[id] end

-- ---------------------------------------------------------------- kinds

eq(HD.kind(ROWS[2]), "furniture", "a bed: furniture since 2026-11-25")
eq(HD.kind(ROWS[12]), "furniture", "a plant too")
eq(HD.kind(ROWS[16]), "poster", "a poster")
eq(HD.kind(ROWS[25]), "floor", "a console stands on the floor")
local k, size = HD.kind(ROWS[27])
check(k == "floor" and size == 2, "a big doll: two cells by two")
eq(HD.kind(ROWS[1]), nil, "a PUT IT AWAY row is not a decoration")

-- ---------------------------------------------------------------- the cells

check(HD.isAllowed(0, 1) and HD.isAllowed(11, 7), "corners of the floor")
check(not HD.isAllowed(2, 2), "not in front of the PC")
check(not HD.isAllowed(2, 6) and not HD.isAllowed(3, 7), "not the door nor above it")
check(HD.isAllowed(0, 4) and HD.isAllowed(1, 5), "the bed's old block is floor like any other (2026-11-25)")
check(not HD.isAllowed(7, 5) and not HD.isAllowed(6, 6) and not HD.isAllowed(8, 7),
  "not the table, its chairs, the row under it")
check(not HD.isAllowed(8, 4), "the visitor's cell beside the table stays free")
check(not HD.isAllowed(5, 0), "not the wall")

-- The walkway (column 3, row 4) takes pieces since 2026-11-18: the way is
-- kept by the reachability check instead.
check(HD.isAllowed(3, 2) and HD.isAllowed(3, 4) and HD.isAllowed(1, 2), "the old walkway's cells are allowed")
check(not HD.isAllowed(1, 1), "the stairs' cell stays free")
-- Every allowed cell taken would cut the way: the check is what keeps it.
local all = {}
for c in pairs(HD.allowed) do all[c] = true end
check(not HD.reachable(all), "every cell taken: the way is cut")
local _, cut = HD.reachable({ ["3,5"] = true, ["2,5"] = true, ["4,6"] = true, ["2,7"] = true, ["4,7"] = true, ["3,7"] = true, ["1,6"] = true, ["0,6"] = true, ["1,7"] = true, ["0,7"] = true })
check(#cut > 0, "a wall across the door is caught")

-- ---------------------------------------------------------------- placing

local layout = {}
check(HD.place(layout, attrOf, 31, 0, 1), "a doll on a free cell")
local okp, why = HD.place(layout, attrOf, 31, 1, 1)
check(not okp and why == "standing", "the same doll stands once")
okp, why = HD.place(layout, attrOf, 32, 0, 1)
check(not okp and why == "taken", "a cell holds one piece")
okp, why = HD.place(layout, attrOf, 32, 2, 2)
check(not okp and why == "cell", "not in front of the PC")
check(HD.place(layout, attrOf, 27, 4, 1), "a big doll on four free cells")
okp, why = HD.place(layout, attrOf, 33, 5, 2)
check(not okp and why == "taken", "the big doll's other cells are taken")
check(HD.place(layout, attrOf, 25, 10, 1), "the Wii")
eq(HD.at(layout, attrOf, 5, 2), 2, "the big doll answers from any of its cells")
eq(HD.count(layout, attrOf, "floor"), 3, "three floor pieces")

-- no limit but the cells, and the way
local cells = 0
for _ in pairs(HD.allowed) do cells = cells + 1 end
eq(HD.LIMITS.floor, cells + #HD.TABLE_TOP, "the floor's limit is the cells' count and the table's top")
check(HD.LIMITS.floor > 12, "more than the old twelve")
local full = {}
local placed, refused = 0, {}
for id = 31, 50 do
  for y = 1, 7 do
    for _, x in ipairs(HD.ALLOWED_ROWS[y] or {}) do
      if not HD.standing(full, id) then
        local okf, whyf = HD.place(full, attrOf, id, x, y)
        if okf then placed = placed + 1 else refused[whyf] = true end
      end
    end
  end
end
eq(placed, 20, "twenty dolls all stand")
check(not refused.limit, "no limit hit")
check(HD.reachable(HD.solid(full, attrOf)), "and the way is still open")
-- Walling the door in: the last piece is refused.
local wall = {}
for i, c in ipairs({ { 1, 6 }, { 3, 6 }, { 2, 5 }, { 4, 7 } }) do
  check(HD.place(wall, attrOf, 30 + i, c[1], c[2]), "a piece by the door " .. i)
end
okp, why = HD.place(wall, attrOf, 35, 1, 7)
check(not okp and why == "blocked", "the piece that walls the door in: blocked")

-- block pieces: beds and plants on any free floor block (2026-11-25), the
-- posters and the carpet on their anchors
local room = {}
check(HD.place(room, attrOf, 2, 0, 4), "the bed where a new house has it")
okp, why = HD.place(room, attrOf, 3, 0, 4)
check(not okp and why == "taken", "one piece a block")
check(HD.place(room, attrOf, 12, 0, 6), "a plant in the south-west corner")
check(HD.place(room, attrOf, 13, 10, 6), "and the south-east")
check(HD.fits(room, attrOf, 14, 10, 2), "a third plant: no limit but the floor")
check(HD.fits(room, attrOf, 3, 4, 2), "a second bed anywhere free")
okp, why = HD.place(room, attrOf, 16, 0, 0)
check(not okp and why == "anchor", "phase 26: no poster on the staircase")
okp, why = HD.place(room, attrOf, 16, 6, 0)
check(not okp and why == "anchor", "the yard: no poster on the back door")
check(HD.place(room, attrOf, 16, 8, 0) and HD.place(room, attrOf, 17, 10, 0), "two posters on the wall")
check(not HD.isAllowed(6, 1), "the yard: the cell in front of the back door is no floor cell")
check(HD.place(room, attrOf, 7, 4, 0), "the carpet")
check(HD.place(room, attrOf, 31, 5, 2), "a doll stands on the carpet")
okp, why = HD.place(room, attrOf, 32, 1, 6)
check(not okp and why == "taken", "not on the plant's own cell")
check(HD.fits(room, attrOf, 32, 1, 7), "but beside it, on its block's empty cell")
local decorated = { pieces = { { id = 31, x = 11, y = 6 } } }
okp, why = HD.fits(decorated, attrOf, 13, 10, 6)
check(not okp and why == "taken", "a plant not over a doll")
check(HD.fits(decorated, attrOf, 13, 10, 6, nil, nil, "h"), "its copy drawn on the other half is")

-- ------------------------------------------- one-column pieces (2026-11-25)
-- The bed drawn on the block's left column, a cell plant on its top right:
-- from the cursor, the copy drawing it on the cell chosen.
local tx, ty, sw = HD.target(attrOf, 2, 5, 3)
check(tx == 4 and ty == 2 and sw == "h", "a bed from (5, 3): block (4, 2), its halves swapped")
tx, ty, sw = HD.target(attrOf, 2, 4, 3)
check(tx == 4 and ty == 2 and sw == nil, "from (4, 3): the block as it is")
tx, ty, sw = HD.target(attrOf, 12, 4, 3)
check(tx == 4 and ty == 2 and sw == "hv", "a one-cell plant (top right) on (4, 3): bottom left")
tx, ty, sw = HD.target(attrOf, 16, 8, 0)
check(tx == 8 and ty == 0 and sw == "h", "a poster from its left half on the wall: the left half")
eq(HD.target(attrOf, 16, 8, 1), nil, "a poster not from the floor under the wall (2026-12-03)")
eq(HD.target(attrOf, 16, 9, 1), nil, "nor under its right half")
local swapped = { pieces = {} }
check(HD.place(swapped, attrOf, 2, 4, 2, "h"), "the swapped bed")
local HB = require("cart.runtime.HouseBlocks")
eq(HD.blocks(swapped, attrOf)[1].block, HB.VARIANTS[0x83].h, "painted with the swapped copy")
eq(HD.at(swapped, attrOf, 5, 3), 1, "named where it is drawn")
eq(HD.at(swapped, attrOf, 4, 3), nil, "not on the empty half")
local sol = HD.solid(swapped, attrOf)
check(sol["5,2"] and sol["5,3"] and not sol["4,2"], "solid where it is drawn")
check(HD.fits(swapped, attrOf, 31, 4, 3), "a doll beside the bed")
check(HB.swapFor(0x9e, 0, 1) == "h" and HB.swapFor(0x9e, 1, 0) == nil, "the TV on the column chosen")
eq(HD.bed(room, attrOf), 2, "the bed set up")

-- move and remove
local m = { pieces = { { id = 31, x = 0, y = 1 }, { id = 32, x = 0, y = 2 } } }
check(HD.move(m, attrOf, 1, 4, 3), "a doll moved")
eq(m.pieces[1].x * 10 + m.pieces[1].y, 43, "to (4, 3)")
okp, why = HD.move(m, attrOf, 1, 0, 2)
check(not okp and why == "taken", "not onto another")
check(HD.move(m, attrOf, 1, 4, 3), "back onto its own cell")
eq(HD.remove(m, 2).id, 32, "put away")
eq(#m.pieces, 1, "one left")
check(not HD.standing(m, 32), "and it no longer stands")

-- ---------------------------------------------------------------- the painter

local blocks = HD.blocks(room, attrOf)
local byPos = {}
for _, b in ipairs(blocks) do byPos[b.x .. "," .. b.y] = b.block end
eq(byPos["0,2"], 0x83, "the bed's block")
eq(byPos["0,3"], 0x71, "the plant's")
eq(#HB.COPIES, 28, "28 copies")
eq(HB.COPIES[1].id, 0xa6, "from $a6")
local copy = HB.extraBlocks()[1]
check(copy.tiles[1][1] == 0x77 and copy.tiles[1][2] == 3 and copy.tiles[3][2] == 1,
  "a copy's tiles: the halves swapped")
check(copy.coll[1][2] == 2 and copy.coll[2][2] == 1, "and its collision")
-- A one-cell plant's "v" copy: moved down one tile row, so the pot (the
-- base's third row) stays under the leaves, on the copy's last row.
do
  local v
  for _, b in ipairs(HB.extraBlocks()) do if b.id == HB.blockFor(0x71, "v") then v = b end end
  check(v ~= nil, "the plant's v copy")
  for r = 1, 3 do
    eq(v.tiles[r * 4 + 3][2], (r - 1) * 4 + 3, ("the plant's v copy: row %d is the base's row %d"):format(r, r - 1))
  end
  eq(v.tiles[3][2], 3 * 4 + 3, "and its top row the base's last (the floor)")
  check(v.coll[4][2] == 2 and v.coll[2][2] == 4, "its collision: the bottom cell")
end
eq(byPos["5,0"], 0xa5, "a poster on the wall: the cart's block, not the bedroom's with its window")
for sprite, block in pairs({ [0x6c] = 0xa4, [0x6d] = 0xa1, [0x6e] = 0xa2, [0x6f] = 0xa3, [0x9c] = 0xa5 }) do
  local one = HD.blocks({ pieces = { { id = 99, x = 8, y = 0 } } },
    function(id) return id == 99 and { action = "SET_UP_POSTER", sprite = sprite } or nil end)
  eq(one[1] and one[1].block, block, ("poster $%02x painted as $%02x"):format(sprite, block))
end
eq(byPos["2,0"], 0x74, "the carpet's top")
eq(byPos["2,1"], 0x75, "and its row: +1")
eq(byPos["3,1"], 0x75, "+1 again: no TV stand (walkable) in a free room")
eq(byPos["4,1"], 0x75, "+1")

local names = { [186] = "SPRITE_WII", [172] = "SPRITE_BIG_SNORLAX", [240] = "SPRITE_MON_DOLL_1" }
local objs = HD.objects({ pieces = { { id = 25, x = 10, y = 1 }, { id = 27, x = 4, y = 1 }, { id = 31, x = 0, y = 1 }, { id = 2, x = 0, y = 4 } } },
  attrOf, function(b) return names[b] end, function() return "PIKACHU" end)
eq(#objs, 3, "three objects (the bed is a block)")
eq(objs[1].sprite, "SPRITE_WII", "the console's sprite")
check(objs[2].big, "the big doll is big")
check(objs[3].sprite == "SPRITE_MON_ICON" and objs[3].species == "PIKACHU", "a doll from its icon")
eq(objs[3].index, 3, "numbered in the floor list")
eq(HD.lineFor(ROWS[25]), "DecoConsoleText", "a console's line")
eq(HD.lineFor(ROWS[27]), "_LookGiantDecoText", "a big doll's")
eq(HD.lineFor(ROWS[31]), "_LookAdorableDecoText", "a doll's")

local solid = HD.solid(room, attrOf)
check(solid["0,4"] and solid["0,5"] and solid["1,6"] and solid["5,2"],
  "the bed, the plant's cell and the doll are solid")

S.finish()
