-- The cart's tileset conversion and palette resolution (phase 2, PR 3):
-- cart/runtime/Tilesets.lua and cart/runtime/MapPalettes.lua.  ROM-free: the
-- tilesets, maps and palettes are hand-built in the cache's shapes, with
-- made-up numbers.
--   luajit tests/polished_cart_tilesets_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart tilesets")
local check, eq = S.check, S.eq

local Tilesets = dofile("cart/runtime/Tilesets.lua")
local MapPalettes = dofile("cart/runtime/MapPalettes.lua")

-- ---------------------------------------------------------------- plan

-- Two blocks.  Tile $05 appears with palette 2, then with palette 5, then
-- flipped with palette 2; tile $05 in bank 1 is a different tile; $0a is a
-- roof tile.
local BANK1, XFLIP, YFLIP, PRIORITY = 0x08, 0x20, 0x40, 0x80
local def = {
  id = "TILESET_TEST", index = 3,
  blocks = {
    { 0x05, 0x05, 0x05, 0x05, 0x0a, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
    { 0x05, 0x05, 0x05, 0x7f, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  },
  attributes = {
    { 0x02, 0x05, 0x02 + XFLIP, 0x02 + BANK1, 0x06, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
    { 0x02, 0x02 + XFLIP + YFLIP + PRIORITY, 0x05, 0x01 + BANK1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  },
  collision = { { 0, 0, 0, 0 }, { 1, 1, 1, 1 } },
  roofTiles = { first = 0x0a, count = 9 },
}

eq(Tilesets.sheetIndex(0x05, 0x02), 0x05, "bank 0 tile keeps its id")
eq(Tilesets.sheetIndex(0x05, 0x02 + BANK1), 0x105, "bank 1 tile is 256 further")

local plan = Tilesets.plan(def)
local b1, b2 = plan.blocks[1], plan.blocks[2]
eq(b1[1], 0, "first pair gets id 0")
check(b1[2] ~= b1[1], "same tile, other palette: another id")
check(b1[3] ~= b1[1], "same tile, flipped: another id")
check(b1[4] ~= b1[1], "same id in bank 1: another id")
eq(b2[1], b1[1], "the same pair in another block reuses its id")
eq(b2[3], b1[2], "tile $05 palette 5 reused across blocks")
eq(plan.tilePalettes[b1[1] + 1], 3, "palette 2 is slot 3 (1-based)")
eq(plan.tilePalettes[b1[2] + 1], 6, "palette 5 is slot 6")
eq(plan.tileAttrs[b1[3] + 1].xFlip, true, "x flip kept")
eq(plan.tileAttrs[b1[3] + 1].yFlip, false, "no y flip")
local flipped = plan.tileAttrs[b2[2] + 1]
check(flipped.xFlip and flipped.yFlip and flipped.priority, "both flips and priority kept")
eq(plan.tileAttrs[b1[4] + 1].vramBank, 0, "every new tile is in bank 0 of the new sheet")
eq(plan.sources[b1[4] + 1], 0x105, "the bank 1 tile comes from sheet index $105")
eq(plan.sources[b2[4] + 1], 0x17f, "and $7f in bank 1 from $17f")
eq(plan.sources[b1[5] + 1], 0x0a, "the roof tile keeps its source index")
-- the unused zeros: tile 0 palette 0, one id for all of them
eq(b1[6], b2[5], "tile 0 with attribute 0 is one id everywhere")
eq(#plan.sources, 8, "eight distinct (tile, attributes) pairs")
check(Tilesets.isRoofTile(def, 0x0a) and Tilesets.isRoofTile(def, 0x12), "$0a-$12 are roof tiles")
check(not Tilesets.isRoofTile(def, 0x13) and not Tilesets.isRoofTile(def, 0x09), "and only those")

local converted = Tilesets.definition(def, plan, "assets/generated/cart/tilesets/test.png")
eq(converted.id, "TILESET_TEST", "no roof: the tileset's own id")
eq(converted.imageHeight, 8, "8 tiles fit one 16-tile row")
eq(converted.collision, def.collision, "collision passes through")
local variant = Tilesets.definition(def, plan, "x.png", "NEW_BARK")
eq(variant.id, "TILESET_TEST@NEW_BARK", "a roof variant is named <tileset>@<roof>")
eq(variant.base, "TILESET_TEST", "and remembers its base")

-- ---------------------------------------------------------------- pixels

-- A fake ImageData: pixels in a table, paste copies rectangles.
local function image(w, h, fill)
  local px = {}
  local self = {}
  function self:getWidth() return w end
  function self:getHeight() return h end
  function self:getPixel(x, y) return px[y * w + x] or (fill and fill(x, y)) or 0 end
  function self:setPixel(x, y, v) px[y * w + x] = v end
  function self:paste(src, dx, dy, sx, sy, sw, sh)
    for y = 0, sh - 1 do
      for x = 0, sw - 1 do self:setPixel(dx + x, dy + y, src:getPixel(sx + x, sy + y)) end
    end
  end
  return self
end
-- Each source tile is filled with its own index; roof tiles with 1000 + i.
local source = image(128, 256, function(x, y) return math.floor(y / 8) * 16 + math.floor(x / 8) end)
local roof = image(72, 8, function(x) return 1000 + math.floor(x / 8) end)
local out = Tilesets.build(variant, plan, source, roof, image)
local function tileValue(img, id) return img:getPixel((id % 16) * 8 + 3, math.floor(id / 16) * 8 + 5) end
eq(tileValue(out, b1[1]), 0x05, "new tile 0 is sheet tile $05")
eq(tileValue(out, b1[4]), 0x105, "the bank 1 tile is sheet tile $105")
eq(tileValue(out, b1[5]), 1000, "roof tile $0a comes from the roof strip")
local plain = Tilesets.build(converted, plan, source, nil, image)
eq(tileValue(plain, b1[5]), 0x0a, "without a roof it stays the sheet's")

-- The battlefields' ball (Tilesets.BALL): the ring and what it encloses,
-- found in the gym's 4 by 8 tile area, pasted over the floor tile where the
-- floor's flips show it.
do
  -- Area tile n (1-32) is sheet tile n - 1.  Light ground 9; a court square
  -- (5) at 1-3, 1-3; the ball: a ring (5) around 8-23 x 16-47, its left
  -- half dark (1), its right half light (9).
  local function value(ax, ay)
    if ax >= 1 and ax <= 3 and ay >= 1 and ay <= 3 then return 5 end
    if ax >= 8 and ax <= 23 and ay >= 16 and ay <= 47 then
      if ax == 8 or ax == 23 or ay == 16 or ay == 47 then return 5 end
      return ax < 16 and 1 or 9
    end
    return 9
  end
  local gym = image(128, 256, function(x, y)
    local tile = math.floor(y / 8) * 16 + math.floor(x / 8)
    if tile >= 32 then return 9 end
    return value((tile % 4) * 8 + x % 8, math.floor(tile / 4) * 8 + y % 8)
  end)
  local area = {}
  for n = 1, 32 do area[n] = { n - 1, false, false } end
  local floorSheet = image(128, 256, function() return 3 end)
  local function paste(pos, floorFlipY)
    local ballOut = image(8, 8)
    Tilesets.pasteBall(ballOut, 0, 0, floorSheet, { image = "gym", floor = { 40, false, floorFlipY },
      area = area, pos = pos, areaKey = "test" }, gym)
    return ballOut
  end
  -- Tile 9 (area 0-7, 16-23): the ring's corner at 0, 0 of the tile.
  local corner = paste(10)
  eq(corner:getPixel(0, 0), 5, "the ring's pixel")
  eq(corner:getPixel(3, 3), 1, "the dark half inside it")
  local light = paste(11)
  eq(light:getPixel(3, 3), 9, "the light half inside it, pasted too")
  eq(paste(1):getPixel(2, 2), 3, "a court square outside the ball: the floor's")
  eq(paste(9):getPixel(2, 2), 3, "the light ground outside the ball: the floor's")
  eq(paste(10, true):getPixel(0, 7), 5, "on a y-flipped floor tile the ring is stored flipped")
  local darkOut = image(8, 8)
  Tilesets.pasteBall(darkOut, 0, 0, floorSheet, { image = "gym", floor = { 40, false, false },
    area = area, pos = 11, areaKey = "test", darker = true }, gym)
  eq(darkOut:getPixel(3, 3), 6, "darker: the light half one shade (9 / 3) down")
  local fields = Tilesets.ballBlocks(0x09, 0x95, 0x10, 0x97)
  eq(#fields .. " " .. fields[4].id .. " " .. fields[4].tiles[16].ball[1], "4 152 65",
    "two floors, two blocks each, the bottom one the gym's $41")
end

-- ---------------------------------------------------------------- roofs

local maps = {
  TOWN = { tileset = "TILESET_TEST", group = 24 },
  HOUSE = { tileset = "TILESET_INSIDE", group = 24 },
  CAVE = { tileset = "TILESET_TEST", group = 3 },
}
local tilesets = { TILESET_TEST = def, TILESET_INSIDE = { id = "TILESET_INSIDE", blocks = {} } }
local roofs = { mapGroupRoofs = { [24] = "NEW_BARK" }, roofs = { NEW_BARK = { image = "r.png" } } }
local wanted = Tilesets.variantsUsed(maps, tilesets, roofs)
check(wanted["TILESET_TEST@NEW_BARK"] ~= nil, "the town's (tileset, roof) pair is baked")
local n = 0
for _ in pairs(wanted) do n = n + 1 end
eq(n, 1, "only that one: indoor tilesets have no roof tiles, group 3 has no roof")
local all = { TILESET_TEST = def, ["TILESET_TEST@NEW_BARK"] = variant, TILESET_INSIDE = tilesets.TILESET_INSIDE }
eq(Tilesets.retarget(maps, all, roofs), 1, "one map retargeted")
eq(maps.TOWN.tileset, "TILESET_TEST@NEW_BARK", "the town draws the variant")
eq(maps.TOWN.baseTileset, "TILESET_TEST", "and keeps its base tileset's name")
eq(maps.HOUSE.tileset, "TILESET_INSIDE", "the house is left alone")
eq(Tilesets.retarget(maps, all, roofs), 0, "retargeting twice changes nothing")

-- Playtest (2026-11-17): a map's own copy (Tilesets.SPLITS) and the shaped
-- tiles of the blocks a record's maps draw first.
do
  local splits = Tilesets.SPLITS
  Tilesets.SPLITS = { OWN = "OWN" }
  local m = {
    TOWN = { id = "TOWN", tileset = "TILESET_TEST", group = 24, blocks = { 0 } },
    OWN = { id = "OWN", tileset = "TILESET_TEST", group = 3, blocks = { 1 }, borderBlock = 1 },
    CAVE = { id = "CAVE", tileset = "TILESET_TEST", group = 3, blocks = { 0 } },
  }
  eq(Tilesets.recordFor(m.OWN, tilesets, roofs), "TILESET_TEST@OWN", "the split map draws its own copy")
  eq(Tilesets.recordFor(m.TOWN, tilesets, roofs), "TILESET_TEST@NEW_BARK", "a roofed town its roof variant")
  eq(Tilesets.recordFor(m.CAVE, tilesets, roofs), "TILESET_TEST", "the rest the base")
  local used = Tilesets.usedBlocks(m, tilesets, roofs)
  check(used["TILESET_TEST@OWN"][1] and not used["TILESET_TEST@OWN"][0], "the copy's blocks are its map's")
  check(used.TILESET_TEST[0] and not used.TILESET_TEST[1], "the base's are the others'")
  local withOwn = { TILESET_TEST = def, ["TILESET_TEST@OWN"] = variant }
  Tilesets.retarget(m, withOwn, roofs)
  eq(m.OWN.tileset, "TILESET_TEST@OWN", "retargeted to its copy")
  eq(m.CAVE.tileset, "TILESET_TEST", "the others left alone")
  local ownDef = Tilesets.definition(def, Tilesets.plan(def), "x.png", nil, "OWN")
  eq(ownDef.id, "TILESET_TEST@OWN", "the copy's id")
  eq(ownDef.base, "TILESET_TEST", "its base")
  Tilesets.SPLITS = splits

  -- Over the cap: the tiles of the drawn blocks come first.
  local max = Tilesets.MAX_SHAPED
  Tilesets.MAX_SHAPED = 4
  local shaped = { [0x02] = true, [0x05] = true, [0x105] = true, [0x17f] = true }
  local flat = Tilesets.plan(def, shaped)
  eq(flat.shaped, 0, "over the cap with no blocks named: no shapes")
  check((flat.overShaped or 0) > 4, "and the plan says how many it had")
  local p2 = Tilesets.plan(def, shaped, { [1] = true })
  eq(p2.shaped, 4, "the cap")
  local block2 = {}
  for _, id in ipairs(p2.blocks[2]) do block2[id] = true end
  local drawnFirst = true
  for id = 0, 3 do
    local s = p2.sources[id + 1]
    if not shaped[s] then drawnFirst = false end
  end
  check(drawnFirst, "the first ids are shaped")
  local inBlock2 = 0
  for id = 0, 3 do if block2[id] then inBlock2 = inBlock2 + 1 end end
  eq(inBlock2, 4, "and drawn in the used block")
  Tilesets.MAX_SHAPED = max
end

-- ---------------------------------------------------------------- clock

eq(MapPalettes.clockDaytime(4), "NITE", "4:00 is still night")
eq(MapPalettes.clockDaytime(5), "MORN", "morning from 5")
eq(MapPalettes.clockDaytime(9), "DAY", "day from 9")
eq(MapPalettes.clockDaytime(17), "EVE", "evening from 17")
eq(MapPalettes.clockDaytime(21), "NITE", "night from 21")
eq(MapPalettes.clockDaytime(24 + 10), "DAY", "hours wrap")

-- The clock's period word (playtest bug: InitClock crashed on 17:00-20:59).
-- A Clock like gen1recomp v0.4.7's: a MORN/DAY/NITE table and nothing else.
do
  local LABELS = { MORN = "MORN", DAY = "DAY", NITE = "NITE" }
  local Clock = { daytimeLabel = function(hour)
    local word = LABELS[MapPalettes.clockDaytime(hour)]
    if not word then error("ROM text nil is not in the cache") end
    return word
  end }
  check(MapPalettes.wrapClockLabel(Clock), "the clock label is wrapped")
  for hour = 0, 23 do
    local ok, word = pcall(Clock.daytimeLabel, hour, { text = {} })
    check(ok, ("hour %d has a word (%s)"):format(hour, tostring(word)))
  end
  eq(Clock.daytimeLabel(18, { text = {} }), "EVE", "Polished's EVE_String at 18:00")
  eq(Clock.daytimeLabel(18, { text = { [MapPalettes.EVE_LABEL] = "TARDE" } }), "TARDE", "a cache line wins")
  eq(Clock.daytimeLabel(10, nil), "DAY", "the other periods stay the engine's")
  eq(MapPalettes.wrapClockLabel({}), false, "an engine without the label is left alone")
end

-- ---------------------------------------------------------------- palettes

local function pal(n2) return { { n2, 0, 0 }, { n2, 1, 0 }, { n2, 2, 0 }, { n2, 3, 0 } } end
local bg = {}
for i = 1, 44 do bg[i] = pal(i) end
local seven = {}
for i = 1, 7 do seven[i] = pal(100 + i) end
local polished = {
  bg = bg, roofSlot = 7,
  environments = {
    TOWN = { MORN = { 1, 2, 3, 41, 5, 6, 7 }, DAY = { 9, 10, 11, 42, 13, 14, 15 },
      EVE = { 25, 26, 27, 44, 29, 30, 31 }, NITE = { 17, 18, 19, 43, 21, 22, 23 } },
    INDOOR = { DAY = { 33, 34, 35, 36, 37, 38, 39 } },
  },
  roofs = { [24] = { mornDay = { { 1, 1, 1 }, { 2, 2, 2 } }, nite = { { 3, 3, 3 }, { 4, 4, 4 } },
    eve = { { 5, 5, 5 }, { 6, 6, 6 } } } },
  roofEnvironments = { "TOWN", "ROUTE", "ISOLATED" },
  roofSkipTilesets = { TILESET_SNOWTOP = true },
  special = {
    { selector = "darkness", type = "single", first = 1, count = 7, source = "s" },
    { selector = "map", group = 3, map = 9, type = "single", first = 1, count = 7, source = "s" },
    { selector = "map", group = 3, map = 10, type = "single", first = 5, count = 1, copyOf = 3 },
    { selector = "tileset", tileset = "TILESET_POKECENTER", type = "routine", first = 4, count = 4,
      routine = "PokeCenterSpecialCase" },
    { selector = "tileset", tileset = "TILESET_HIDDEN_GROTTO", type = "routine", first = 1, count = 7,
      routine = "HiddenGrottoSpecialCase" },
  },
  specialSources = { s = seven },
  pokeCenter = { pal(104), pal(105), pal(106), pal(107) },
  hiddenGrotto = { day = seven, nite = seven },
  hiddenGrottoCopies = { YELLOW_FOREST = 4 },
  objects = { DAY = { pal(200), pal(201) }, EVE = { pal(210), pal(211) } },
  singleObjects = { pal(250) },
}
local town = { environment = "TOWN", group = 24, map = 4, tileset = "TILESET_TEST@NEW_BARK",
  baseTileset = "TILESET_TEST" }
local set = MapPalettes.bgSet(polished, town, "EVE")
eq(set[1][1][1], 25, "EVE slot 1 is pool row 25")
eq(set[4][1][1], 44, "EVE water is row 44")
eq(set[8][1][1], 8, "slot 8 is the text row")
eq(set[7][2][1], 5, "the roof slot takes the group's evening pair (colour 1)")
eq(set[7][3][1], 6, "and colour 2")
eq(set[7][1][1], 31, "colour 0 stays the pool's")
eq(MapPalettes.bgSet(polished, town, "NITE")[7][2][1], 3, "night pair at night")
eq(MapPalettes.bgSet(polished, town, "MORN")[7][2][1], 1, "morning/day pair in the morning")
eq(polished.bg[31][2][1], 31, "the pool is not written to")
local house = { environment = "INDOOR", group = 24, map = 6, tileset = "TILESET_INSIDE" }
local inside = MapPalettes.bgSet(polished, house, "DAY")
eq(inside[1][1][1], 33, "indoor rows")
eq(inside[7][2][1], 39, "no roof pair indoors")
local snow = { environment = "TOWN", group = 24, tileset = "TILESET_SNOWTOP" }
eq(MapPalettes.bgSet(polished, snow, "DAY")[7][2][1], 15, "never on the snowtop tileset")
local special = MapPalettes.bgSet(polished, { environment = "INDOOR", group = 3, map = 9 }, "DAY")
eq(special[1][1][1], 101, "a map rule wins over the environment")
eq(special[8][1][1], 8, "and slot 8 is still text")
local center = MapPalettes.bgSet(polished, { environment = "INDOOR", tileset = "TILESET_POKECENTER" }, "DAY")
eq(center[3][1][1], 35, "the Pokemon Center keeps the environment's first three")
eq(center[4][1][1], 104, "and loads its own four from the water's slot")
eq(center[7][1][1], 107, "up to the floor's")
MapPalettes.pokeCenterFloor = function() return 5 end
center = MapPalettes.bgSet(polished, { environment = "INDOOR", tileset = "TILESET_POKECENTER" }, "DAY")
eq(center[7][1][1], 105, "which takes another slot's colours by region")
MapPalettes.pokeCenterFloor = function() return nil end
local copied = MapPalettes.bgSet(polished, { environment = "INDOOR", group = 3, map = 10 }, "DAY")
eq(copied[5][1][1], 35, "a rule may copy another slot of the map")
eq(copied[4][1][1], 36, "and touches only its own")
MapPalettes.grottoEntrance = function() return "YELLOW_FOREST" end
local grotto = MapPalettes.bgSet(polished, { environment = "DUNGEON", tileset = "TILESET_HIDDEN_GROTTO" }, "DAY")
eq(grotto[MapPalettes.GREEN_SLOT][1][1], 104, "a grotto's leaves are those of the map outside")
eq(grotto[7][2][2] .. "," .. grotto[7][1][1], "1,107", "and so are the roof slot's last three colours")
MapPalettes.grottoEntrance = function() return nil end
eq(MapPalettes.specialRule(polished, town), nil, "the town matches no rule (darkness is not checked yet)")

local objs = MapPalettes.objectSet(polished, "EVE")
eq(#objs, 13, "two time-of-day OBJ palettes, the single one, the eight COPY_BG, WHITE and GRASS")
eq(objs[13][2], polished.currentBg[3][1], "GRASS is the green one with its lightest colour twice")
eq(objs[13][4], polished.currentBg[3][3], "and without its darkest")
local icon = objs[MapPalettes.monPaletteId(0, 1) + 1]
eq(icon[3], objs[1][3], "a Pokemon icon's palette: its dark colour")
eq(icon[2], objs[2][3], "and its light one from the other's")
eq(objs[1][1][1], 210, "evening's own")
eq(objs[3][1][1], 250, "singles after them")
eq(objs[3 + 3], polished.currentBg[3], "COPY_BG_GREEN is the last map's green BG palette")
MapPalettes.bgSet(polished, { environment = "INDOOR", tileset = "TILESET_POKECENTER" }, "DAY")
local before = MapPalettes.objectSet(polished, "EVE")
MapPalettes.bgSet(polished, { environment = "INDOOR", tileset = "TILESET_POKECENTER" }, "DAY")
check(MapPalettes.objectSet(polished, "EVE") == before, "the same colours again keep the same set")
MapPalettes.bgSet(polished, town, "DAY")
check(MapPalettes.objectSet(polished, "EVE") ~= before, "another map's colours make a new one")
eq(MapPalettes.objectSet(polished, "NITE")[1][1][1], 200, "a missing period falls back to DAY")

-- ------------------------------------------------- redrawn tiles (2026-12-02)

-- Cerulean's and Celadon's fountain: the cart draws over Polished's six
-- tiles wherever a TILESET_KANTO block holds them, and moves them.
local TownArt = dofile("cart/runtime/TownArt.lua")
for _, frame in ipairs(TownArt.KANTO_FOUNTAIN) do
  eq(#frame, 16, "a fountain frame is 16 rows")
  local ok = true
  for _, line in ipairs(frame) do ok = ok and #line == 24 and line:match("^[0-3]+$") ~= nil end
  check(ok, "each row 24 shades")
end
local picks = Tilesets.REDRAWN.TILESET_KANTO
eq(picks[0x6b].name, "kfountain:1:1", "the top left tile is named for its 3D model")
eq(picks[0x7d].name, "kfountain:2:3", "and the bottom right")
eq(#picks[0x6c].anim, 8, "a row per timer value")
check(picks[0x6c].anim[1][1] ~= picks[0x6c].anim[2][1] or picks[0x6c].anim[1][2] ~= picks[0x6c].anim[2][2],
  "the jet moves from one timer value to the next")
local kanto = {
  id = "TILESET_KANTO",
  blocks = { { 0, 0x6b, 0x6c, 0x6d, 0, 0x7b, 0x7c, 0x7d, 0x6b, 0, 0, 0, 0, 0, 0, 0 } },
  -- (the last $6b is bank 1: another tile, left alone)
  attributes = { { 0, 1, 1, 1, 0, 1, 1, 1, 1 + BANK1, 0, 0, 0, 0, 0, 0, 0 } },
  collision = { { 0, 0, 0, 0 } },
}
eq(Tilesets.redraw({ TILESET_KANTO = kanto }), 6, "the six tiles redrawn")
eq(Tilesets.redraw({ TILESET_KANTO = kanto }), 0, "once")
check(kanto.blocks[1][2] >= Tilesets.COMPOSED_BASE, "a drawn tile in the block")
eq(kanto.attributes[1][2], TownArt.KANTO_FOUNTAIN_PALETTE, "in the water's palette")
eq(kanto.blocks[1][9], 0x6b, "bank 1's tile is not the fountain's")
local entry = kanto.composed[kanto.blocks[1][3]]
eq(entry.name, "kfountain:1:2", "the drawn tile keeps its name")
check(entry.anim ~= nil, "and its frames")
local kplan = Tilesets.plan(kanto, {})
check(Tilesets.artClass(kplan.composed, kplan.sources[kplan.blocks[1][2] + 1]) == "model",
  "the drawn tiles are shaped (the prop's)")
local strip = Tilesets.artStrip(entry, function(w, h)
  local px = {}
  return { w = w, h = h, setPixel = function(_, x, y, v) px[y * w + x] = v end, px = px }
end)
eq(strip.w * 100 + strip.h, 8 * 100 + 64, "its strip: eight 8 by 8 rows")

-- Rudy's lagoon: a block redrawn in another palette (Tilesets.repaletted).
-- Only the tiles drawn in palette 6 move to 5; flips, bank and collision
-- stay the block's.
do
  local gym = { blocks = {}, attributes = {}, collision = {} }
  for i = 1, 0x54 do gym.blocks[i] = {}; gym.attributes[i] = {}; gym.collision[i] = { 0, 0, 0, 0 } end
  for i = 1, 16 do gym.blocks[0x1d + 1][i] = i; gym.attributes[0x1d + 1][i] = (i <= 2) and 1 or (6 + XFLIP) end
  gym.collision[0x1d + 1] = { 7, 0, 7, 0 }
  local spec = Tilesets.repaletted(0x54, 0x1d, 6, 5)
  local saved = Tilesets.EXTRA_BLOCKS
  Tilesets.EXTRA_BLOCKS = { TILESET_GYM = { spec } }
  eq(Tilesets.addBlocks({ TILESET_GYM = gym }), 1, "the repaletted block added")
  Tilesets.EXTRA_BLOCKS = saved
  local attrs = gym.attributes[0x54 + 1]
  eq(attrs[1], 1, "a tile in another palette kept")
  eq(attrs[3], 5 + XFLIP, "palette 6 drawn in 5, the flip kept")
  eq(gym.blocks[0x54 + 1][3], 3, "the same tile")
  eq(table.concat(gym.collision[0x54 + 1], ","), "7,0,7,0", "the block's collision")
end

-- The cart's ids start past the ROM's last block, so a new Polished version
-- can add blocks without running into them: the ids between are padded.
do
  local yard = { blocks = {}, attributes = {}, collision = {} }
  for i = 1, 0xfe do yard.blocks[i] = { i }; yard.attributes[i] = { 0 }; yard.collision[i] = { 0, 0, 0, 0 } end
  local saved = Tilesets.EXTRA_BLOCKS
  Tilesets.EXTRA_BLOCKS = { TILESET_JOHTO_TRADITIONAL = Tilesets.FENCE_CORNERS }
  eq(Tilesets.addBlocks({ TILESET_JOHTO_TRADITIONAL = yard }), 2, "the two fence corners added")
  Tilesets.EXTRA_BLOCKS = saved
  eq(#yard.blocks, Tilesets.FENCE_CORNERS[2].id + 1, "their ids kept, the ids before them filled")
  eq(yard.blocks[0xfe][1], 0xfe, "the ROM's last block kept")
  eq(yard.blocks[0xfe + 1], yard.blocks[1], "a filler is the first block")
end

S.finish()
