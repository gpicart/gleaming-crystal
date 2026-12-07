-- The house's furniture (docs/dev/furniture-plan.md, PR 1): the pieces
-- (HouseFurniture.lua), set up on any free floor block (HouseDecor), the
-- catalogue (ui/FurnitureShop.lua).  ROM-free: the engine's rows
-- hand-built.
--   luajit tests/polished_cart_furniture_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart furniture")
local check, eq = S.check, S.eq

local HD = require("cart.runtime.HouseDecor")
local F = require("cart.runtime.HouseFurniture")
local Shop = require("cart.runtime.ui.FurnitureShop")

local ROWS = {
  [2] = { action = "SET_UP_BED", sprite = 0x83 },
  [7] = { action = "SET_UP_CARPET", sprite = 0x74 },
  [12] = { action = "SET_UP_PLANT", sprite = 0x71 },
}
for id = 31, 40 do ROWS[id] = { action = "SET_UP_DOLL", sprite = 240 } end
ROWS[20] = { action = "SET_UP_POSTER", sprite = 0x6d }
local function attrOf(id) return ROWS[id] or HD.CART_PIECES[id] end

-- ---------------------------------------------------------------- the pieces

eq(#F.PIECES, 25, "twenty-five pieces, two of them free (PR 6 of the house life plan)")
for _, p in ipairs(F.PIECES) do
  local a = HD.CART_PIECES[p.id]
  check(a and a.block == p.block and a.name == p.name, p.id .. " is a row of the decorations")
  local kind = HD.kind(a)
  eq(kind, p.rug and "rug" or p.wall and "wall" or "furniture", p.id .. "'s kind")
end
check(HD.CART_PIECES.cart_rug_pink.multi and not HD.CART_PIECES.cart_bed_pink.multi, "rugs stand many times")

-- ---------------------------------------------------------------- on a block

local BED, TABLE, PALM, RUG, RUG2 = "cart_bed_pink", "cart_table", "cart_palm", "cart_rug_blue", "cart_rug_pink"
local room = { pieces = {} }
local ok, why = HD.fits(room, attrOf, TABLE, 9, 2)
check(not ok and why == "cell", "on a block's corner only")
ok, why = HD.fits(room, attrOf, TABLE, 8, 0)
check(not ok and why == "cell", "not on the wall's row")
ok, why = HD.fits(room, attrOf, TABLE, 6, 4)
check(not ok and why == "cell", "not on the room's own table")
check(HD.isFloorBlock(8, 2) and HD.isFloorBlock(4, 4) and HD.isFloorBlock(2, 4), "free floor blocks")
check(HD.place(room, attrOf, TABLE, 8, 2), "the big table on (8, 2)")
local tx, ty = HD.target(attrOf, BED, 5, 5)
check(tx == 4 and ty == 4, "the cursor anywhere on a block: its corner")
check(HD.place(room, attrOf, BED, 4, 4), "a bed on (4, 4)")
ok, why = HD.fits(room, attrOf, 31, 4, 5)
check(not ok and why == "taken", "no doll on a bed's block")
ok, why = HD.fits(room, attrOf, PALM, 4, 4)
check(not ok and why == "taken", "one piece a block")
ok, why = HD.fits({ pieces = { { id = 31, x = 10, y = 6 } } }, attrOf, PALM, 10, 6)
check(not ok and why == "taken", "not over a doll")
-- Rugs: floor pieces on them, many of one colour, one block each.
local rugs = { pieces = {} }
check(HD.place(rugs, attrOf, RUG, 4, 2) and HD.place(rugs, attrOf, RUG, 4, 4), "two blue rugs side by side")
check(HD.place(rugs, attrOf, 31, 4, 2), "a doll on a rug")
ok, why = HD.fits(rugs, attrOf, RUG2, 4, 2)
check(not ok and why == "taken", "two rugs never share a block")
ok, why = HD.fits(rugs, attrOf, TABLE, 4, 4)
check(not ok and why == "taken", "a table never on a rug's block")
eq(HD.at(rugs, attrOf, 4, 2), 3, "the doll answers first on its cell")
eq(HD.at(rugs, attrOf, 5, 3), 1, "the rug on its others")
-- The engine's pieces' blocks.
local mixed = { pieces = { { id = 7, x = 4, y = 0 } } }
ok, why = HD.fits(mixed, attrOf, RUG, 4, 2)
check(not ok and why == "taken", "the carpet's row under it is its own")
check(HD.fits({ pieces = {} }, attrOf, RUG, 10, 2), "the plant's anchor block takes a rug when bare")
ok, why = HD.fits({ pieces = { { id = 12, x = 10, y = 2 } } }, attrOf, RUG, 10, 2)
check(not ok and why == "taken", "not with the plant on it")
ok, why = HD.fits({ pieces = { { id = RUG, x = 10, y = 2 } } }, attrOf, 12, 10, 2)
check(not ok and why == "taken", "nor a plant on a rug")

-- ---------------------------------------------------------------- the way

local solid = HD.solid(room, attrOf)
check(solid["8,2"] and solid["9,3"] and solid["4,4"] and solid["4,5"] and not solid["5,4"], "the masks")
local walled = { pieces = { { id = 31, x = 3, y = 6 }, { id = 32, x = 2, y = 5 }, { id = 33, x = 4, y = 7 } } }
ok, why = HD.fits(walled, attrOf, TABLE, 0, 6)
check(not ok and why == "blocked", "a table that walls the door in: blocked")
check(HD.fits(walled, attrOf, "cart_flowers", 0, 6), "a flower box there leaves its right column free")
check(HD.fits(walled, attrOf, RUG, 0, 6), "a rug there: walked on")

-- ---------------------------------------------------------------- the wall (PR 2)

local TV, SHELF, PIC = "cart_tv", "cart_bookcase", "cart_picture_pikachu"
local wall = { pieces = {} }
ok, why = HD.fits(wall, attrOf, TV, 8, 2)
check(not ok and why == "anchor", "a wall piece only on the wall")
check(HD.place(wall, attrOf, TV, 8, 0), "the TV on the wall's block (4, 0)")
local tx2, ty2 = HD.target(attrOf, TV, 11, 1)
check(tx2 == 10 and ty2 == 0, "the cursor on a slot's floor row: the slot")
-- Playtest (2026-12-03): what only hangs is chosen on the wall's row.
eq(HD.target(attrOf, PIC, 11, 1), nil, "a picture not from the floor row")
eq(HD.target(attrOf, "cart_champion_photo", 10, 1), nil, "nor the champion's photo")
check(HD.target(attrOf, PIC, 11, 0) == 10, "a picture from the wall's row")
check(HD.hangs(attrOf(PIC)) and HD.hangs(attrOf(20)) and not HD.hangs(attrOf(TV))
  and not HD.hangs(attrOf("cart_trophy_case")), "pictures and posters hang; the TV and the case stand")
local okp, whyp = HD.fitsAt({ pieces = {} }, attrOf, PIC, 11, 1)
check(not okp and HD.why(attrOf(PIC), whyp) == "wall", "on the floor row it says it goes on the wall")
ok, why = HD.fits(wall, attrOf, PIC, 8, 0)
check(not ok and why == "taken", "one piece a slot")
ok, why = HD.fits(wall, attrOf, 20, 8, 0)
check(not ok and why == "taken", "nor a poster on it")
check(HD.place(wall, attrOf, 20, 10, 0), "a poster on the next slot")
ok, why = HD.fits(wall, attrOf, PIC, 10, 0)
check(not ok and why == "taken", "the poster's slot is taken too")
check(HD.place(wall, attrOf, PIC, 4, 0), "a picture on the carpet's slot")
ok, why = HD.fits(wall, attrOf, 7, 4, 0)
check(not ok and why == "taken", "and the carpet no longer goes there")
ok, why = HD.fits(wall, attrOf, 31, 9, 1)
check(not ok and why == "taken", "the TV's foot is taken")
check(HD.fits(wall, attrOf, 31, 8, 1), "the cell beside it free")
check(HD.fits(wall, attrOf, 31, 4, 1) and HD.fits(wall, attrOf, 31, 5, 1), "under a picture: free")
local ws = HD.solid(wall, attrOf)
check(ws["9,1"] and not ws["8,1"] and not ws["4,1"] and not ws["5,1"], "the wall pieces' masks")
local shelves = { pieces = {} }
check(HD.place(shelves, attrOf, SHELF, 10, 0), "a bookcase on (5, 0)")
local ss = HD.solid(shelves, attrOf)
check(ss["11,1"] and not ss["10,1"], "its foot solid")
check(HD.target(attrOf, TV, 0, 1) == nil, "no slot over the staircase")
local wb = {}
for _, b in ipairs(HD.blocks(wall, attrOf)) do wb[b.x .. "," .. b.y] = b.block end
check(wb["4,0"] == 0x9e and wb["2,0"] == 0xa1, "the TV's and the picture's blocks")

-- The cart's blocks ($9d the back door, $9e-$a3 the wall's), of the tileset's tiles.
local Tilesets = require("cart.runtime.Tilesets")
local function blockOf(base)
  local b = {}
  for i = 1, 16 do b[i] = base + i end
  return b
end
local ts = { blocks = {}, attributes = {}, collision = {} }
for b = 0, 0x9c do
  ts.blocks[b + 1] = blockOf(b * 16)
  ts.attributes[b + 1] = blockOf(b * 16 + 5000)
  ts.collision[b + 1] = { b * 4 + 1, b * 4 + 2, b * 4 + 3, b * 4 + 4 }
end
eq(Tilesets.addBlocks({ TILESET_JOHTO_HOUSE = ts }), 11 + 28 + 5 + 42,
  "the back door, six wall blocks, two posters, the crib's two ($c2, $c3), the 28 swapped copies, the photo, " ..
  "the trophy case with its copy ($c4-$c6), against the wall ($c7 $c8) and the 42 wall pairs ($c9-$f2) added")
-- 2026-12-07: two tall wall pieces in one slot, one a column.
do
  local HB = require("cart.runtime.HouseBlocks")
  eq(#HB.PAIR_LIST, 42, "every ordered pair of the seven tall wall pieces")
  eq(HB.PAIR_LIST[1].id, 0xc9, "from $c9")
  eq(HB.PAIR_LIST[42].id, 0xf2, "to $f2")
  local id = HB.PAIR[0x9e][HB.CASE_WALL]
  check(id and ts.blocks[id + 1] ~= nil, "the TV + case pair is in the tileset")
  local tv, case = ts.blocks[HB.onColumn(0x9e, 0) + 1], ts.blocks[HB.onColumn(HB.CASE_WALL, 1) + 1]
  local pair = ts.blocks[id + 1]
  check(pair[1] == tv[1] and pair[2] == tv[2] and pair[3] == case[3] and pair[4] == case[4]
    and pair[13] == tv[13] and pair[16] == case[16], "its left half the TV's, its right half the case's")
  local coll = ts.collision[id + 1]
  check(coll[1] == ts.collision[HB.onColumn(0x9e, 0) + 1][1] and coll[2] == ts.collision[HB.onColumn(HB.CASE_WALL, 1) + 1][2],
    "and each half's collision")
  check(HB.pairFor(0x9e, nil, 0x9e, "h") == nil, "two TVs: no pair")
  check(HB.pairFor(0x9e, nil, 0x39, nil) == nil, "the same column: no pair")
end
-- PR 6 of the house life plan: the drawn pieces.
do
  local photo, case, copy = ts.blocks[0xc4 + 1], ts.blocks[0xc5 + 1], ts.blocks[0xc6 + 1]
  check(photo[1] >= Tilesets.COMPOSED_BASE and photo[8] >= Tilesets.COMPOSED_BASE, "the photo's top two rows drawn")
  eq(photo[9], 0x04 * 16 + 9, "the wall's own tiles under it")
  eq(ts.attributes[0xc4 + 1][1], 5, "the photo in the wall's brown")
  check(ts.composed[photo[1]].art
  and ts.composed[photo[1]].base == Tilesets.sheetIndex(ts.blocks[0x04 + 1][1], ts.attributes[0x04 + 1][1]),
  "on the wall's tile")
  check(case[1] >= Tilesets.COMPOSED_BASE and case[14] >= Tilesets.COMPOSED_BASE, "the case's left column drawn")
  eq(case[3], 0x01 * 16 + 3, "the floor in its right column")
  eq(table.concat({ ts.attributes[0xc5 + 1][1], ts.attributes[0xc5 + 1][5], ts.attributes[0xc5 + 1][9],
    ts.attributes[0xc5 + 1][13] }, ","), "4,1,0,3", "a palette a shelf: gold, the ball, silver, crystal")
  eq(copy[3], case[1], "the copy: the case on the right")
  eq(copy[1], case[3], "the floor on the left")
  -- (2026-11-30) The case against the north wall: its tiles, the wall's
  -- right half beside it; solid on its foot.
  local wall2, wcopy = ts.blocks[0xc7 + 1], ts.blocks[0xc8 + 1]
  eq(wall2[1], case[1], "against the wall: the case's own tiles")
  eq(wall2[14], case[14], "down to its foot")
  eq(wall2[3], 0x04 * 16 + 3, "the plain wall beside it")
  eq(wall2[15], 0x04 * 16 + 15, "and the wall's floor row")
  eq(ts.collision[0xc7 + 1][3], ts.collision[0x02 + 1][3], "solid on its foot")
  eq(wcopy[3], case[1], "its copy: the case on the right")
  eq(ts.collision[0xc5 + 1][1], 0x02 * 4 + 1, "solid where it stands, as the palm")
  eq(ts.collision[0xc5 + 1][2], ts.collision[0x01 + 1][1], "the floor beside it")
end
-- Playtest (2026-11-25): the copies (HouseBlocks.lua), the halves swapped.
local HB = require("cart.runtime.HouseBlocks")
local tvLeft = ts.blocks[HB.VARIANTS[0x9e].h + 1]
eq(table.concat({ tvLeft[1], tvLeft[2], tvLeft[3], tvLeft[4] }, ","),
  table.concat({ 0x2f * 16 + 3, 0x2f * 16 + 4, 0x04 * 16 + 1, 0x04 * 16 + 2 }, ","),
  "the TV's copy: $2f's right on the left, the wall on the right")
eq(ts.collision[HB.VARIANTS[0x9e].h + 1][3], 0x2f * 4 + 4, "its foot's collision on the left")
local potLow = ts.blocks[HB.VARIANTS[0x90].hv + 1]
-- vShift 1 (#693): the copy's third tile row is the base's second, so
-- the pot stays under the leaves.
eq(potLow[9], 0x90 * 16 + 7, "the pot's bottom-left copy: the base's second row there, halves swapped")
local tv, pika = ts.blocks[0x9e + 1], ts.blocks[0xa1 + 1]
eq(table.concat({ tv[1], tv[2], tv[3], tv[4] }, ","),
  table.concat({ 0x04 * 16 + 1, 0x04 * 16 + 2, 0x2f * 16 + 3, 0x2f * 16 + 4 }, ","),
  "the TV: the wall, then $2f's right")
eq(tv[16], 0x2f * 16 + 16, "down to its foot")
eq(ts.attributes[0x9e + 1][16], 0x2f * 16 + 5016, "with its attributes")
eq(ts.collision[0x9e + 1][4], 0x2f * 4 + 4, "its foot's collision")
eq(ts.blocks[0x9f + 1][7], 0x2d * 16 + 5, "the dresser: $2d's left half on the right")
eq(ts.collision[0xa0 + 1][4], 0x04 * 4 + 1, "the stove's foot: a wall's")
eq(table.concat({ pika[3], pika[7], pika[11] }, ","),
  table.concat({ 0x6d * 16 + 1, 0x6d * 16 + 5, 0x04 * 16 + 11 }, ","),
  "the picture on the wall's two rows, the floor under it")
local townMap = ts.blocks[0xa4 + 1]
eq(table.concat({ townMap[2], townMap[3], townMap[7] }, ","),
  table.concat({ 0x04 * 16 + 2, 0x6c * 16 + 1, 0x6c * 16 + 5 }, ","),
  "the Town Map poster: its left half on the wall's right, no window")
for _, p in ipairs(F.PIECES) do
  check(p.block < 0x9e or ts.blocks[p.block + 1], p.id .. "'s block exists")
end

-- ---------------------------------------------------------------- the painter

local blocks = {}
for _, b in ipairs(HD.blocks(room, attrOf)) do blocks[b.x .. "," .. b.y] = b.block end
check(blocks["4,1"] == 0x68 and blocks["2,2"] == 0x77, "the table's and the bed's blocks")
eq(#HD.objects(room, attrOf, function() end, function() end), 0, "no objects")

-- ---------------------------------------------------------------- the mode's lists

local cats = HD.categories({ { label = "Bed", members = { 2 } } })
local labels = {}
for _, c in ipairs(cats) do labels[#labels + 1] = c.label end
eq(table.concat(labels, ","), "Bed,Beds,Tables,Plants,Rugs,Furniture,Pictures,Music", "the cart's categories in order")
eq(cats[2].members[1], "cart_bed_pink", "in the table's order")
local save = { gleamingHouse = { owned = true, furniture = { cart_rug_blue = true } } }
local groups = HD.candidates({ pieces = { { id = RUG, x = 4, y = 2 } } }, attrOf, cats,
  function(id) return HD.owns(nil, save, id) end, 10, 4)
check(#groups == 2 and groups[1].label == "Rugs" and groups[2].label == "Furniture"
  and groups[2].ids[1] == "cart_trophy_case", "a rug owned and standing: offered again (and the free trophy case)")

-- Playtest 2026-11-27: on the wall's row the trophy case went missing
-- (only what fit there was listed); now it is there, greyed, "floor".
-- (2026-11-30: on a wall slot it fits, as the TV; in front of the back
-- door, no slot, greyed.)
local owner = { gleamingHouse = { owned = true, furniture = { cart_tv = true } } }
local function furnitureRows(x, y)
  local offers = HD.offers({ pieces = {} }, attrOf, cats, function(id) return HD.owns(nil, owner, id) end, x, y)
  local furn
  for _, g in ipairs(offers) do if g.label == "Furniture" then furn = g end end
  local tv2, case
  for _, r in ipairs(furn and furn.rows or {}) do
    if r.id == "cart_tv" then tv2 = r elseif r.id == "cart_trophy_case" then case = r end
  end
  return furn, tv2, case
end
local furn, tv3, case = furnitureRows(4, 0)
check(furn and furn.ok and tv3 and tv3.ok, "the wall's row: the TV fits")
check(case and case.ok, "the wall's row: the trophy case fits too, on the slot")
furn, tv3, case = furnitureRows(7, 1)
check(tv3 and not tv3.ok and tv3.why == "wall", "before the back door: no slot for the TV")
check(case and not case.ok and case.why == "floor", "the trophy case listed, greyed: it goes on the floor")
eq(HD.why(HD.CART_PIECES.cart_tv, "anchor"), "wall", "a wall piece: on the wall")

-- Playtest 2026-11-30 (gpicart: "I have the cursor there and it still
-- says it goes on the floor"): the case against the north wall, on a free
-- wall slot, painted with its wall block; one piece a slot.
do
  local CASE = "cart_trophy_case"
  local tx3, ty3, swap = HD.target(attrOf, CASE, 9, 1)
  check(tx3 == 8 and ty3 == 0 and swap == "h", "the cursor on (9, 1): the slot (8, 0), the case on the right column")
  local room2 = { pieces = { { id = "cart_champion_photo", x = 4, y = 0 } } }
  check(HD.place(room2, attrOf, CASE, tx3, ty3, swap), "the case on the free slot beside the photo")
  local painted
  for _, b in ipairs(HD.blocks(room2, attrOf)) do
    if b.x == 4 and b.y == 0 then painted = b.block end
  end
  eq(painted, 0xc8, "painted with the wall block's right-column copy")
  check(HD.at(room2, attrOf, 9, 1) == 2 and HD.at(room2, attrOf, 8, 1) == nil, "the case drawn on its column only")
  local solid2 = HD.solid(room2, attrOf)
  check(solid2["9,1"] and not solid2["8,1"], "solid on its foot; the cell beside it free")
  ok, why = HD.fits(room2, attrOf, "cart_tv", 8, 0)
  check(not ok and why == "taken", "no TV on the case's column")
  -- 2026-12-06: the load's put-away pass (House.clearStairs) took the
  -- case off the wall every time the save loaded.
  eq(#HD.putAway(room2, attrOf), 0, "a load leaves the case on its wall slot")
  check(HD.standing(room2, CASE), "the case still stands after the load")
  ok, why = HD.fits({ pieces = { { id = "cart_champion_photo", x = 4, y = 0 } } }, attrOf, CASE, 4, 0, nil, nil, nil)
  check(not ok and why == "taken", "not on the photo's slot")
  ok, why = HD.fits({ pieces = {} }, attrOf, CASE, 6, 0)
  check(not ok and why == "cell", "not on the back door")
  check(HD.place({ pieces = {} }, attrOf, CASE, 8, 2), "on a floor block as before")
  eq(HD.blocks({ pieces = { { id = CASE, x = 8, y = 2 } } }, attrOf)[1].block, 0xc5, "painted with its own block there")
end

-- ---------------------------------------------------------------- the catalogue

local money = 10000
local env = { money = function() return money end, spend = function(n) money = money - n end }
check(not F.buy({}, BED, env), "no house: nothing")
local fresh = { gleamingHouse = { owned = true } }
check(F.buy(fresh, BED, env), "a bed bought")
eq(money, 7000, "¥3,000")
check(F.owned(fresh, BED) and HD.owns(nil, fresh, BED), "owned")
ok, why = F.buy(fresh, BED, env)
check(not ok and why == "owned", "once")
money = 500
ok, why = F.buy(fresh, TABLE, env)
check(not ok and why == "poor" and money == 500, "short of money")
eq(F.price({ gleamingOptions = { casual = true } }, BED), 1500, "half with CASUAL")
local rows = F.rows(fresh)
check(rows[1].owned and not rows[2].owned and rows[2].price == 3000, "the rows")
-- ---------------------------------------------------------------- on top (PR 3)

local tops = { pieces = {} }
check(HD.place(tops, attrOf, 31, 8, 5), "a doll on the room's table")
check(not HD.place({ pieces = {} }, attrOf, 31, 7, 5), "not on the guest book's cell (House.BOOK)")
check(HD.place(tops, attrOf, TABLE, 10, 4), "the big table")
check(HD.place(tops, attrOf, 32, 11, 5), "a doll on it")
ok, why = HD.fits(tops, attrOf, 33, 11, 5)
check(not ok and why == "taken", "one doll a cell of it")
check(HD.place(tops, attrOf, "cart_bookcase", 10, 0), "a bookcase")
check(HD.place(tops, attrOf, 33, 11, 1), "a doll on its top")
eq(#HD.riders(tops, attrOf, 2), 1, "the big table carries one")
eq(#HD.riders(tops, attrOf, 4), 1, "the bookcase one")
eq(#HD.riders(tops, attrOf, 1), 0, "a doll carries none")
local specs = HD.objects(tops, attrOf, function() return "SPRITE_DOLL" end, function() end)
check(specs[1].onTop and specs[2].onTop and specs[3].onTop, "all three drawn on top")
local soli = HD.solid(tops, attrOf)
check(HD.reachable(soli), "the way untouched")
-- The furniture stands on floor cells: without it a doll is on the floor.
local lone = { pieces = { { id = 32, x = 11, y = 5 } } }
eq(#HD.putAway(lone, attrOf), 0, "a doll whose table went stands on the floor")
check(not HD.objects(lone, attrOf, function() return "SPRITE_DOLL" end, function() end)[1].onTop, "drawn on it")
local kept = { pieces = { { id = 31, x = 8, y = 5 } } }
eq(#HD.putAway(kept, attrOf), 0, "on the room's table it stays")
eq(#HD.putAway({ pieces = { { id = 31, x = 7, y = 5 } } }, attrOf), 1, "on the guest book's cell it is put away")
ok, why = HD.fits({ pieces = { { id = 31, x = 10, y = 4 } } }, attrOf, TABLE, 10, 4)
check(not ok and why == "taken", "no table over a doll on the floor")
eq(HD.tint({ pieces = {} }, attrOf, 8, 5), "free", "the room's table: green")
-- The mode: a doll set up on the big table from the table's own menu;
-- the table does not move with something on it; put away, it takes the
-- doll with it.
local Mode = require("cart.runtime.ui.HouseDecorMode")
local board = { pieces = { { id = TABLE, x = 10, y = 4 } } }
local m = Mode.new(nil, { layout = board, attrOf = attrOf, name = function(id) return tostring(id) end,
  owns = function(id) return id == 31 end, categories = { { label = "Doll", members = { 31 } } },
  player = { 7, 3 }, cursor = { 11, 5 } })
m:press("a")
eq(m.menu and m.menu.labels[1], Mode.ACTIONS.setup, "on the table's top: Set Up first")
for _ = 1, 4 do
  if HD.standing(board, 31) then break end
  m.message = nil
  m:press("a")
end
check(HD.standing(board, 31), "the doll on the big table")
m.message, m.menu = nil, nil
m.x, m.y = 10, 4
m:press("a")
eq(m.menu and table.concat(m.menu.labels, ","), table.concat({ Mode.ACTIONS.setup, Mode.ACTIONS.move, Mode.ACTIONS.away,
  Mode.ACTIONS.cancel }, ","), "the table's menu, its free top cell")
m:press("down") m:press("a")
eq(m.message, Mode.TEXT.riders, "not moved with the doll on it")
check(not m.moving, "it stays")
m.message, m.menu = nil, nil
m:press("a")
m:press("down") m:press("down") m:press("a")
eq(#board.pieces, 0, "put away, the doll with it")

-- The bed to sleep in.
local layout = { pieces = { { id = BED, x = 4, y = 4 } } }
eq(F.bedAt(layout, 4, 5), BED, "its left column is the bed")
eq(F.bedAt(layout, 5, 5), nil, "not its right")

-- The screen.
money = 4000
local last
local shop = Shop.new(nil, { rows = function() return F.rows(fresh) end, money = function() return money end,
  buy = function(id) return F.buy(fresh, id, env) end, sfx = function(n) last = n end })
shop:press("a")
eq(shop.line, Shop.FOOTER.owned, "the bed: owned already")
shop:press("down") shop:press("a")
eq(shop.line, Shop.FOOTER.bought:format("Blue Bed"), "the blue bed bought")
eq(last, "Sfx_Transaction", "the till")
shop:press("down") shop:press("down") shop:press("a")
eq(shop.line, Shop.FOOTER.poor, "the big table: short")
shop:press("up") shop:press("up") shop:press("up") shop:press("up")
eq(shop.index, #F.rows(fresh), "up from the top: the last row")
check(shop.offset > 0, "scrolled to it")
local list = Shop.layout({ rows = F.rows(fresh), index = 1, offset = 0, money = 1234 })
local texts = {}
for _, d in ipairs(list) do if d.small then texts[#texts + 1] = d.small end end
local all = table.concat(texts, "|")
check(all:find("Owned", 1, true) and all:find("\xc2\xa51,234", 1, true) and all:find("\xc2\xa53,000", 1, true),
  "owned, the money, a price")
shop:press("b")
check(shop.done, "B leaves")

-- ---------------------------------------------------------------- the free pieces (house life, PR 6)

local Art = require("cart.runtime.HouseArt")
eq(#Art.CASE, 32, "the case: 32 rows")
eq(#Art.PHOTO, 16, "the photo: 16 rows")
local okRows = true
for _, l in ipairs(Art.CASE) do okRows = okRows and #l == 16 and not l:find("[^0-3]") end
for _, l in ipairs(Art.PHOTO) do okRows = okRows and #l == 32 and not l:find("[^0-3%.]") end
check(okRows, "every row its width, shades 0-3 (and the photo's wall)")
eq(#Art.CASE_PALETTES, 4, "a palette a shelf")
eq(table.concat(Art.tile(Art.PHOTO, 1, 0), "/"), table.concat({ "........", "22222222", "11111111", "00000000",
  "30000000", "30000333", "30003333", "00000333" }, "/"), "a tile cut out of the drawing")
eq(Art.shade("."), nil, "the wall shows through")
eq(Art.shade("2"), 2, "a shade")
-- In 3D: the cart's props name the drawn tiles (voxel/props.lua).
do
  local props = require("cart.runtime.voxel.props").TILESET_JOHTO_HOUSE
  local Props = require("cart.runtime.compat.VoxelProps")
  local byId = {}
  for _, p in ipairs(props) do byId[p.id] = p end
  check(byId.trophy_case and byId.champion_photo, "the case's and the photo's props")
  local asked = {}
  local m2 = Props.model(byId.trophy_case, function(t) asked[#asked + 1] = t return #asked end)
  check(m2 ~= nil and #m2.voxelEdits > 0, "the case's model is built")
  eq(asked[1], "case:1:1", "by the drawn tiles' names")
  check(Props.model(byId.champion_photo, function() return 1 end) ~= nil, "the photo's model is built")
  check(Props.model(byId.trophy_case, function() return nil end) == nil, "none without its tiles")
end

eq(#F.rows(fresh), 23, "the catalogue sells the 23 others")
for _, r in ipairs(F.rows(fresh)) do check(not F.BY_ID[r.id].free, r.id .. " is sold") end
local CASE, PHOTO = "cart_trophy_case", "cart_champion_photo"
local noHouse = {}
check(not F.owned(noHouse, CASE), "no trophy case without the house")
local home = { gleamingHouse = { owned = true } }
check(F.owned(home, CASE), "the trophy case comes with the house")
check(not F.owned(home, PHOTO), "no photo before the Hall of Fame")
local ok2, why2 = F.buy(home, CASE, env)
check(not ok2 and why2 == "none", "a free piece is not bought")
eq(HD.kind(HD.CART_PIECES[CASE]), "furniture", "the case stands on the floor")
eq(HD.kind(HD.CART_PIECES[PHOTO]), "wall", "the photo hangs on the wall")
-- A on them.
-- Playtest 2026-12-07 (gpicart: "with the trophy case here, no furniture
-- like the TV fits beside it"): a slot takes two tall wall pieces, one a
-- column; never a third, never a picture.
do
  local CASE2 = "cart_trophy_case"
  local L = { pieces = {} }
  local ok22, _, tx4, ty4, sw = HD.fitsAt(L, attrOf, CASE2, 11, 1)
  check(ok22 and tx4 == 10 and ty4 == 0 and sw == "h", "the case on (11, 1): slot (10, 0), right column")
  HD.place(L, attrOf, CASE2, tx4, ty4, sw)
  local ok3, _, tx22, ty22, sw2 = HD.fitsAt(L, attrOf, "cart_tv", 10, 1)
  check(ok3 and tx22 == 10 and ty22 == 0, "the TV beside it, on the same slot")
  check(HD.place(L, attrOf, "cart_tv", tx22, ty22, sw2), "placed")
  local painted, count = nil, 0
  for _, b in ipairs(HD.blocks(L, attrOf)) do
    if b.x == 5 and b.y == 0 then painted = b.block count = count + 1 end
  end
  local HB2 = require("cart.runtime.HouseBlocks")
  eq(count, 1, "the slot painted once")
  eq(painted, HB2.PAIR[0x9e][HB2.CASE_WALL], "with the TV + case pair block")
  eq(L.pieces[HD.at(L, attrOf, 10, 1)].id, "cart_tv", "the TV on the left cell")
  eq(L.pieces[HD.at(L, attrOf, 11, 1)].id, CASE2, "the case on the right one")
  local solid3 = HD.solid(L, attrOf)
  check(solid3["10,1"] and solid3["11,1"], "both solid")
  check(not HD.fitsAt(L, attrOf, "cart_radio", 10, 1), "no third piece")
  check(not HD.fitsAt(L, attrOf, "cart_champion_photo", 10, 0), "no picture over them")
  eq(#HD.putAway(L, attrOf), 0, "a load leaves both")
  local moved, mwhy = HD.move(L, attrOf, 2, 10, 0, nil)
  check(not moved and mwhy == "taken", "the TV not moved onto the case's column")
  check(HD.move(L, attrOf, 2, 10, 0, "h"), "but back onto its own")
  local single = { pieces = { { id = CASE2, x = 10, y = 0, swap = "h" } } }
  check(not HD.fits(single, attrOf, "cart_tv", 10, 0), "not on the case's own column")
  check(HD.fits(single, attrOf, "cart_tv", 10, 0, nil, nil, "h"), "on the other one")
end
local room6 = { pieces = { { id = CASE, x = 4, y = 4 }, { id = PHOTO, x = 8, y = 0 } } }
eq(F.opensAt(room6, 4, 5), "trophies", "A on the case's lower cell")
eq(F.opensAt(room6, 4, 4), "trophies", "and its upper one")
eq(F.opensAt(room6, 5, 5), nil, "not beside it")
eq(F.opensAt(room6, 8, 0), "photo", "A on the photo's left cell")
eq(F.opensAt(room6, 9, 0), "photo", "and its right one")
eq(F.bedAt(room6, 4, 5), nil, "the case is no bed")
local right = { pieces = { { id = CASE, x = 4, y = 4, swap = "h" } } }
eq(F.opensAt(right, 5, 4), "trophies", "the case's copy in the right column")
eq(F.opensAt(right, 4, 4), nil, "its left column free")

S.finish()
