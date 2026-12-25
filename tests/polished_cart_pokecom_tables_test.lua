-- The tables where the Judge Machine stood (docs/dev/pokecom-tables-plan.md),
-- without the ROM: Goldenrod's PokeCom Center 1F as Polished 3.2.3 has it
-- (maps/GoldenrodPokecomCenter1F.ablk and .asm, the tileset's collision),
-- then PokecomTables.install over it.  The real run is
-- cart/tests/drivers/pokecom.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local PokecomTables = require("cart.runtime.PokecomTables")
local Rivals = require("cart.runtime.Rivals")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- The map's blocks (16x8), Polished's.
local BLOCKS = {
  0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x1c, 0x1c, 0x1c, 0x1c, 0x1c, 0x1c, 0x2d, 0x2e, 0x2f, 0x1c,
  0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x0d, 0x1d, 0x1e, 0x1f, 0x0d, 0x0d, 0x31, 0x32, 0x33, 0x0d,
  0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x21, 0x22, 0x23, 0x01, 0x01, 0x35, 0x36, 0x37, 0x01,
  0x04, 0x08, 0x09, 0x0a, 0x0b, 0x05, 0x01, 0x25, 0x26, 0x27, 0x01, 0x01, 0x39, 0x3a, 0x3b, 0x01,
  0x01, 0x0c, 0x0d, 0x0e, 0x0f, 0x20, 0x01, 0x29, 0x2a, 0x2b, 0x01, 0x01, 0x3d, 0x3e, 0x3f, 0x01,
  0x19, 0x01, 0x01, 0x10, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x41, 0x42, 0x43, 0x01,
  0x1b, 0x01, 0x11, 0x12, 0x13, 0x19, 0x07, 0x19, 0x07, 0x19, 0x01, 0x01, 0x45, 0x46, 0x47, 0x01,
  0x06, 0x01, 0x01, 0x02, 0x01, 0x1a, 0x18, 0x1a, 0x18, 0x1a, 0x01, 0x14, 0x15, 0x01, 0x15, 0x16,
}

-- data/tilesets/pokecom_center_collision.asm, the blocks the room uses
-- (top left, top right, bottom left, bottom right); W is any wall.
local F, W = "FLOOR", "WALL"
local COLL = {
  [0x00] = { W, W, W, W }, [0x01] = { F, F, F, F }, [0x02] = { F, F, "WARP", "WARP" },
  [0x04] = { W, "DOOR", F, F }, [0x05] = { W, W, F, W }, [0x06] = { F, F, "LADDER", F },
  [0x07] = { W, W, W, W }, [0x08] = { W, W, F, W }, [0x09] = { W, W, W, W },
  [0x0a] = { W, W, W, F }, [0x0b] = { W, W, F, W }, [0x0c] = { F, W, F, F },
  [0x0d] = { W, W, F, F }, [0x0e] = { W, W, F, F }, [0x0f] = { W, W, F, F },
  [0x10] = { F, F, F, F }, [0x11] = { F, F, F, F }, [0x12] = { F, F, F, F }, [0x13] = { F, F, F, F },
  [0x14] = { W, W, W, W }, [0x15] = { F, F, W, W }, [0x16] = { W, W, W, W },
  [0x18] = { F, F, F, F }, [0x19] = { F, F, F, F }, [0x1a] = { F, F, F, F }, [0x1b] = { F, F, F, F },
  [0x1c] = { W, W, W, W }, [0x1d] = { W, W, W, W }, [0x1e] = { W, W, W, W }, [0x1f] = { W, W, W, W },
  [0x20] = { F, F, F, F }, [0x21] = { W, W, W, W }, [0x22] = { W, W, F, W }, [0x23] = { W, W, W, W },
  [0x25] = { W, F, W, F }, [0x26] = { F, F, F, F }, [0x27] = { W, W, W, W },
  [0x29] = { W, W, F, F },
  -- The cart's (Tilesets.EXTRA_BLOCKS): the wall's foot over the palms, the rug.
  [0x100] = { W, W, W, W }, [0x101] = { W, W, F, F }, [0x102] = { W, W, W, W }, [0x103] = { W, W, F, F },
  [0x104] = { F, F, F, F }, [0x105] = { F, F, F, F }, [0x106] = { F, F, F, F },
  [0x2a] = { F, W, F, F }, [0x2b] = { W, W, F, F },
}

local MACHINE = "27:51d9"
local function newDef()
  local blocks = {}
  for i, b in ipairs(BLOCKS) do blocks[i] = b end
  local bgs = {
    { x = 11, y = 7, event = "BGEVENT_READ", scriptKey = "27:5198" },
    { x = 24, y = 3, event = "BGEVENT_ITEM", eventFlag = 195 },
  }
  for y = 5, 10 do
    bgs[#bgs + 1] = { x = 24, y = y, event = "BGEVENT_RIGHT", scriptKey = MACHINE }
    bgs[#bgs + 1] = { x = 29, y = y, event = "BGEVENT_LEFT", scriptKey = MACHINE }
  end
  for x = 25, 28 do bgs[#bgs + 1] = { x = x, y = 11, event = "BGEVENT_UP", scriptKey = MACHINE } end
  return {
    width = 16, height = 8, blocks = blocks, bgEvents = bgs,
    callbacks = { { callback = "MAPCALLBACK_TILES", scriptKey = "27:4db6" } },
    objects = {
      { index = 1, x = 23, y = 10, sprite = "SPRITE_ENGINEER", eventFlag = 1698, scriptKey = "27:52bd",
        script = 21181, type = "OBJECTTYPE_SCRIPT", polishedMovement = "SPRITEMOVEDATA_STANDING_RIGHT" },
      { index = 2, x = 7, y = 7, sprite = "SPRITE_BOWING_NURSE" },
      { index = 3, x = 0, y = 12, sprite = "SPRITE_GAMEBOY_KID" },
      { index = 4, x = 12, y = 14, sprite = "SPRITE_MATRON" },
      { index = 5, x = 16, y = 8, sprite = "SPRITE_LINK_RECEPTIONIST" },
      { index = 6, x = 27, y = 13, sprite = "SPRITE_POKEFAN_F" },
      { index = 7, x = 21, y = 6, sprite = "SPRITE_ROCKER", command = { op = "jumptextfaceplayer", text = "27:54bf" },
        polishedMovement = "SPRITEMOVEDATA_STANDING_LEFT" },
      { index = 8, x = 18, y = 13, sprite = "SPRITE_GRAMPS" },
      { index = 9, x = 18, y = 9, sprite = "SPRITE_CUTE_GIRL" },
      { index = 10, x = 3, y = 9, sprite = "SPRITE_ICE_BOULDER" },
      { index = 11, x = 23, y = 3, sprite = "SPRITE_ICE_BOULDER", polishedMovement = "SPRITEMOVEDATA_POKECOM_NEWS" },
      -- Mr. Hyper's brother and Mr. Efficient (GoldenrodPeople, CASUAL).
      { index = 12, x = 31, y = 8, sprite = "SPRITE_POKEFAN_M" },
      { index = 13, x = 31, y = 6, sprite = "SPRITE_GENTLEMAN" },
    },
  }
end

local def = newDef()
local scripts = {
  [MACHINE] = { { op = "opentext" }, { op = "special", special = "JudgeMachine" }, { op = "waitendtext" } },
  ["27:5198"] = { { op = "jumpthistext" } },
}
local text = {}
local maps = { [PokecomTables.MAP] = def }
local n = PokecomTables.install(maps, scripts, text, {})
eq(n, 6, "the engineer and the Rocker moved, four sat down")
eq(PokecomTables.install(maps, scripts, text, {}), 0, "a second install adds nobody")

-- The blocks.
local function block(bx, by) return def.blocks[by * 16 + bx + 1] end
local want = {
  { 0x1c, 0x1c, 0x1c, 0x1c, 0x1c, 0x1c },
  { 0x0d, 0x100, 0x0d, 0x100, 0x0d, 0x102 },
  { 0x01, 0x101, 0x01, 0x101, 0x01, 0x103 },
  { 0x01, 0x19, 0x07, 0x19, 0x07, 0x19 },
  { 0x01, 0x1a, 0x18, 0x1a, 0x18, 0x1a },
  { 0x01, 0x01, 0x104, 0x105, 0x106, 0x01 },
  { 0x01, 0x01, 0x01, 0x01, 0x01, 0x01 },
}
local same = true
for row, ids in ipairs(want) do
  for col, id in ipairs(ids) do
    if block(9 + col, row - 1) ~= id then same = false end
  end
end
check(same, "columns 10 to 15, rows 0 to 6: the wall with palms, the two tables from column 11, one wide rug")
eq(block(10, 7), 0x01, "row 7 is Polished's")
eq(block(11, 7), 0x14, "and so is the bottom wall's first palm")
eq(block(12, 7), 0x14, "its small palms are big ones now")
eq(block(14, 7), 0x16, "the right one too")
eq(block(15, 7), 0x16, "and its last palm is Polished's")
eq(BLOCKS[7 * 16 + 13], 0x15, "the shared bottom row is left alone")
check(BLOCKS[13] == 0x2d, "the shared block list is left alone")
local machineBlocks = 0
for _, b in ipairs(def.blocks) do
  if b >= 0x2d and b <= 0x4e and b ~= 0x2a and b ~= 0x2b then machineBlocks = machineBlocks + 1 end
end
eq(machineBlocks, 0, "no block of the machine or its screen")

-- The events.
local journal, candy, machine = false, false, 0
for _, bg in ipairs(def.bgEvents) do
  if bg.scriptKey == MACHINE then machine = machine + 1 end
  if bg.x == 11 and bg.y == 7 then journal = true end
  if bg.x == 24 and bg.y == 3 and bg.event == "BGEVENT_ITEM" then candy = true end
end
eq(machine, 0, "no bg event runs the machine")
check(journal and candy, "the Journal and the hidden Rare Candy stay")
eq(#def.callbacks, 0, "no callback lights the screen")

-- The people.
local by = {}
for _, o in ipairs(def.objects) do
  if o.cartPokecom then by[o.cartPokecom] = o end
end
local engineer = by.engineer
check(engineer and engineer.eventFlag == nil and engineer.script == nil, "the engineer stays for good")
eq(engineer and engineer.scriptKey, PokecomTables.key("engineer"), "with his line")
eq(by.rocker and by.rocker.x, 22, "the Rocker on the stool at (22, 6)")
eq(by.rocker and by.rocker.polishedMovement, "SPRITEMOVEDATA_STANDING_RIGHT", "facing the table")
eq(by.rocker and by.rocker.command and by.rocker.command.text, "27:54bf", "his line is Polished's")
local news = 0
for i, o in ipairs(def.objects) do
  if o.polishedMovement == "SPRITEMOVEDATA_POKECOM_NEWS" then news = news + 1 end
  eq(o.index, i, "object " .. i .. " keeps its place in the list")
end
eq(news, 0, "the floating news ball is gone")
eq(#def.objects, 16, "the others kept, four new")
eq(by.cap and by.cap.sprite, "SPRITE_SILPH_EMPLOYEE", "Cap on the Silph employee")
eq(by.cap and by.cap.palette, "PAL_OW_AZURE", "in an azure coat, not the employees' grey")

local stools = PokecomTables.stoolCells(def)
local seated = 0
for who, o in pairs(by) do
  check(stools[o.y * 4096 + o.x], who .. " sits on a stool")
  seated = seated + 1
end
eq(seated, 6, "six people at the tables")
local cells = {}
for _, o in ipairs(def.objects) do
  local k = o.y * 4096 + o.x
  check(not cells[k], ("one person a cell (%d, %d)"):format(o.x, o.y))
  cells[k] = true
end

-- The lines: in the text table, a script each, 18 glyphs a line, no Rangi.
for who in pairs(PokecomTables.LINES) do
  local key = PokecomTables.key(who)
  check(text[key] and text[key]:find("{DONE}$"), who .. "'s line in the text table")
  eq(scripts[key] and scripts[key][1].op, "jumptextfaceplayer", who .. "'s script")
  local errors = Rivals.lineErrors(PokecomTables.LINES[who])
  eq(#errors, 0, who .. "'s lines fit (" .. table.concat(errors, "; ") .. ")")
  check(not PokecomTables.LINES[who]:lower():find("rangi", 1, true), who .. " does not name Rangi")
end
check(PokecomTables.LINES.cap:find("I'm the coder", 1, true), "Cap is the coder")

-- The walk from the door, around the people: every cell the player reached
-- in Polished's room still reached (but the seats and the tables), and every free cell of
-- the new corner (behind the counters stays out of reach, as in Polished).
local function walk(d, occupied)
  local function coll(x, y)
    if x < 0 or y < 0 or x >= 32 or y >= 16 then return W end
    local q = COLL[d.blocks[math.floor(y / 2) * 16 + math.floor(x / 2) + 1]]
    return q and q[(y % 2) * 2 + (x % 2) + 1] or W
  end
  local function free(x, y)
    local c = coll(x, y)
    return (c == F or c == "WARP") and not occupied[y * 4096 + x]
  end
  local reached = { [14 * 4096 + 6] = true }
  local queue = { { 6, 14 } }
  while #queue > 0 do
    local p = table.remove(queue)
    for _, step in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
      local x, y = p[1] + step[1], p[2] + step[2]
      local k = y * 4096 + x
      if not reached[k] and free(x, y) then
        reached[k] = true
        queue[#queue + 1] = { x, y }
      end
    end
  end
  return reached, free
end
local before = newDef()
local beforeCells = {}
for _, o in ipairs(before.objects) do beforeCells[o.y * 4096 + o.x] = true end
local was = walk(before, beforeCells)
local seen, free = walk(def, cells)
local lost = {}
for k in pairs(was) do
  local x, y = k % 4096, math.floor(k / 4096)
  if not seen[k] and free(x, y) then lost[#lost + 1] = ("(%d,%d)"):format(x, y) end
end
for y = 0, 13 do
  for x = 20, 31 do
    if free(x, y) and not seen[y * 4096 + x] then lost[#lost + 1] = ("(%d,%d)"):format(x, y) end
  end
end
eq(#lost, 0, "every cell is still reachable, and the new corner too (" .. table.concat(lost, " ") .. ")")
local function talkable(x, y)
  for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
    if seen[(y + d[2]) * 4096 + x + d[1]] then return true end
  end
  return false
end
for who, o in pairs(by) do check(talkable(o.x, o.y), who .. " can be talked to") end
check(talkable(31, 8) and talkable(31, 6), "Mr. Hyper's brother and Mr. Efficient can be talked to")
check(talkable(24, 3), "the hidden Rare Candy can be faced")

-- The seven blocks the cart adds to the tileset, from tiles of its own.
local Tilesets = require("cart.runtime.Tilesets")
local function blockOf(base)
  local b = {}
  for i = 1, 16 do b[i] = base + i end
  return b
end
local ts = { blocks = {}, attributes = {}, collision = {} }
for b = 0, 0x57 do
  ts.blocks[b + 1] = blockOf(b * 16)
  ts.attributes[b + 1] = blockOf(b * 16 + 1000)
  ts.collision[b + 1] = { b * 4 + 1, b * 4 + 2, b * 4 + 3, b * 4 + 4 }
end
ts.collision[0x01 + 1] = { 0, 0, 0, 0 }
eq(Tilesets.addBlocks({ TILESET_POKECOM_CENTER = ts }), 7, "seven blocks added")
eq(Tilesets.addBlocks({ TILESET_POKECOM_CENTER = ts }), 0, "once")
local leaves, pots = ts.blocks[0x100 + 1], ts.blocks[0x101 + 1]
eq(leaves[1], 0x0d * 16 + 1, "the palms: the wall's foot on top")
eq(leaves[9], 0x14 * 16 + 1, "over the big palm's leaves")
eq(ts.attributes[0x100 + 1][16], 0x14 * 16 + 1008, "with their attributes")
eq(table.concat(ts.collision[0x100 + 1], ","),
  table.concat({ 0x0d * 4 + 1, 0x0d * 4 + 2, 0x14 * 4 + 1, 0x14 * 4 + 2 }, ","),
  "and their collision")
eq(pots[1], 0x14 * 16 + 9, "then the pots")
eq(pots[9], 0x01 * 16 + 9, "over plain floor")
eq(table.concat(ts.collision[0x101 + 1], ","), table.concat({ 0x14 * 4 + 3, 0x14 * 4 + 4, 0, 0 }, ","),
  "the pots are walls, the floor under them floor")
eq(ts.blocks[0x102 + 1][9], 0x16 * 16 + 1, "the right end is the other big palm")
local left, mid, right = ts.blocks[0x104 + 1], ts.blocks[0x105 + 1], ts.blocks[0x106 + 1]
eq(left[1], 0x02 * 16 + 9, "the rug's left: the mat's corner")
eq(left[2], 0x02 * 16 + 10, "then its middle")
eq(mid[1], 0x02 * 16 + 10, "the middle: the mat's middle all across")
eq(mid[4], 0x02 * 16 + 10, "to the edge")
eq(right[4], 0x02 * 16 + 12, "the right: the mat's other corner")
eq(left[13], 0x02 * 16 + 13, "the mat's bottom row last")
eq(right[16], 0x02 * 16 + 16, "its other corner too")
check(left[5] >= Tilesets.COMPOSED_BASE and left[9] >= Tilesets.COMPOSED_BASE, "a field of composed tiles between")
check(left[5] ~= left[9], "its upper and lower rows differ")
eq(mid[6], mid[5], "the middle's field is one tile repeated")
check(left[5] ~= mid[5], "the corner's field has the border")
eq(ts.attributes[0x106 + 1][8], 0x02 * 16 + 1016 - 8,
  "the right end's field takes the corner's attributes, bank bit off")
local rows = ts.composed[left[5]]
eq(rows[1][1], 0x02 * 16 + 13, "the field starts with the bottom tile's rows")
eq(rows[1][2], 0, "from its first row")
eq(rows[8][2], 3, "and ends plain")
local lower = ts.composed[left[9]]
eq(lower[8][1], 0x02 * 16 + 9, "the lower row ends with the top tile's checks")
eq(lower[8][2], 7, "its last row")
eq(Tilesets.plan(ts).composed, ts.composed, "the plan carries the composed tiles")
for b = 0x104, 0x106 do
  eq(table.concat(ts.collision[b + 1], ","), "0,0,0,0", ("rug block $%02x walked as floor"):format(b))
end

print(("pokecom tables: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
