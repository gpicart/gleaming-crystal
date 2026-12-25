-- Phase 23, PR 1: the cart beside Gmarc's Gen 2 Voxel Mod
-- (cart/runtime/compat/Voxel.lua).  No mod and no LOVE: `mod.find` and the
-- mod's exports are stand-ins with the shapes the engine and the mod give.
--   luajit tests/polished_cart_voxel_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart voxel")
local check, eq = S.check, S.eq

local Voxel = dofile("cart/runtime/compat/Voxel.lua")
local lines = {}
local Log = { say = function(fmt, ...) lines[#lines + 1] = fmt:format(...) end }

-- ---------------------------------------------------------------- names

eq(Voxel.recordId("TILESET_LAB"), "GLEAMING_LAB", "a plain tileset")
eq(Voxel.recordId("TILESET_JOHTO_MODERN@AZALEA"), "GLEAMING_JOHTO_MODERN_AZALEA", "a roof variant")
eq(Voxel.recordId("TILESET_BATTLE_TOWER_INSIDE@cart_rogue"), "GLEAMING_BATTLE_TOWER_INSIDE_CART_ROGUE",
  "Trial Isle's variant, upper-cased")

-- ---------------------------------------------------------------- find

local function api(version) return { apiVersion = version, register = function() end } end
local function finder(handle) return function(id)
  assert(id == Voxel.MOD_ID, "asks for the voxel mod by its id")
  return handle
end end

-- Gleaming 2.0 plays in 2D (docs/dev/voxel-off.md): the switch is off, and
-- with it off the mod is not even looked for.  The rest is tested with it on.
eq(Voxel.ENABLED, false, "3D is off")
local found2D, why2D = Voxel.find(function() error("asked for the mod with the 3D off") end)
check(found2D == nil and why2D == Voxel.OFF_REASON, "off: " .. tostring(why2D))
Voxel.ENABLED = true

check(Voxel.find(nil) == nil, "no mod.find: nothing")
local found, why = Voxel.find(finder(nil))
check(found == nil and why:find("not installed"), "absent or off: " .. tostring(why))
found, why = Voxel.find(finder({ version = "0.9", exports = {} }))
check(found == nil and why:find("no profileExtensions"), "too old: " .. tostring(why))
found, why = Voxel.find(finder({ version = "2.0", exports = { profileExtensions = api(2) } }))
check(found == nil and why:find("speaks profileExtensions 2"), "another API: " .. tostring(why))
found, why = Voxel.find(function() error("boom") end)
check(found == nil and why:find("boom"), "a failing find is a reason, not an error")
found = Voxel.find(finder({ version = "1.0.19", exports = { profileExtensions = api(1) } }))
check(found and found.api.apiVersion == 1 and found.version == "1.0.19", "the tested API is found")

-- ---------------------------------------------------------------- records

local function tilesets()
  return {
    TILESET_LAB = { id = "TILESET_LAB" },
    ["TILESET_JOHTO_MODERN@AZALEA"] = { id = "TILESET_JOHTO_MODERN@AZALEA", base = "TILESET_JOHTO_MODERN" },
    note = "not a record",
  }
end

local t = tilesets()
local ids, count = Voxel.renameRecords(t)
eq(count, 2, "both records renamed")
eq(t.TILESET_LAB.id, "GLEAMING_LAB", "the record's id")
eq(t["TILESET_JOHTO_MODERN@AZALEA"].id, "GLEAMING_JOHTO_MODERN_AZALEA", "the variant's id")
eq(t.TILESET_LAB.cartId, "TILESET_LAB", "the cart's id kept beside it")
eq(t["TILESET_JOHTO_MODERN@AZALEA"].base, "TILESET_JOHTO_MODERN", "other fields untouched")
eq(ids.TILESET_LAB, "GLEAMING_LAB", "the key-to-id table")
check(t.TILESET_LAB ~= nil and t.GLEAMING_LAB == nil, "the keys stay as they were")
local _, again = Voxel.renameRecords(t)
eq(again, 0, "naming twice changes nothing")
eq(t.TILESET_LAB.cartId, "TILESET_LAB", "and keeps the first id")
Voxel.restoreRecords(t)
eq(t.TILESET_LAB.id, "TILESET_LAB", "restored")
check(t.TILESET_LAB.cartId == nil, "restored without the extra field")

-- Two keys that would collide are refused.
local ok, err = pcall(Voxel.renameRecords, { ["TILESET_A@B"] = { id = "x" }, TILESET_A_B = { id = "y" } })
check(not ok and tostring(err):find("would both be GLEAMING_A_B"), "a collision is an error: " .. tostring(err))

-- ---------------------------------------------------------------- apply

lines = {}
t = tilesets()
local cart = { find = finder(nil), game = { data = { gen2Tilesets = t } } }
eq(Voxel.apply(cart, Log), false, "no mod: off")
eq(t.TILESET_LAB.id, "TILESET_LAB", "no mod: the records keep their ids")
check(lines[1] and lines[1]:find("draws as before"), "no mod: one log line: " .. tostring(lines[1]))
check(Voxel.state.api == nil and Voxel.state.reason, "no mod: the state says why")

lines = {}
cart.find = finder({ version = "1.0.19", exports = { profileExtensions = api(1) } })
eq(Voxel.apply(cart, Log, { CLASS_PREFIX = "gleaming_", SETTINGS = {}, load = function() end }), true,
  "with the mod: on")
eq(t.TILESET_LAB.id, "GLEAMING_LAB", "with the mod: named")
check(Voxel.state.api and Voxel.state.ids.TILESET_LAB == "GLEAMING_LAB", "with the mod: the state")
check(lines[1]:find("2 tilesets named GLEAMING_"), "with the mod: logged: " .. lines[1])

-- ---------------------------------------------------------------- PR 2: tile order

local Tilesets = dofile("cart/runtime/Tilesets.lua")
local def = {
  id = "TILESET_TEST",
  blocks = { { 0x01, 0x02, 0x03, 0x04, 0x05, 0x02, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 } },
  attributes = { { 0, 0, 0, 0, 0, 0x01, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 } },
}
local flat = Tilesets.plan(def)
eq(flat.shaped, 0, "no shapes: nothing moved")
eq(flat.sources[1], 0x01, "no shapes: first met first")
local shaped = Tilesets.plan(def, { [0x04] = true, [0x02] = true })
eq(shaped.shaped, 3, "three new ids have a shaped source (0x02 twice, two palettes)")
eq(shaped.sources[1], 0x02, "the shaped ones first, in first-met order")
eq(shaped.sources[2], 0x04, "then the next shaped")
eq(shaped.sources[3], 0x02, "0x02 with palette 1 is its own id, shaped too")
eq(shaped.sources[4], 0x01, "then the rest, in order")
eq(#shaped.sources, #flat.sources, "the same tiles")
local b = shaped.blocks[1]
eq(shaped.sources[b[1] + 1], 0x01, "the blocks follow: 0x01")
eq(shaped.sources[b[4] + 1], 0x04, "the blocks follow: 0x04")
eq(shaped.tilePalettes[b[6] + 1], 2, "and the attributes with their tile")
local many = { id = "TILESET_BIG", blocks = {}, attributes = {} }
for n = 0, 16 * 17 - 1, 16 do
  local blk, attr = {}, {}
  for i = 1, 16 do blk[i] = (n + i - 1) % 256; attr[i] = (n + i - 1) >= 256 and 0x08 or 0 end
  many.blocks[#many.blocks + 1], many.attributes[#many.attributes + 1] = blk, attr
end
local all = {}
for tile = 0, 271 do all[tile] = true end
local crowded = Tilesets.plan(many, all)
eq(crowded.shaped .. "/" .. tostring(crowded.overShaped), "0/272", "over 256 shaped tiles the tileset stays flat")

-- ---------------------------------------------------------------- PR 2: shape files

local VoxelShapes = dofile("cart/runtime/compat/VoxelShapes.lua")
-- The mod's built-in class names (1.0.19, lib/TileShape.lua): names only,
-- to check the files' pins against.
local BUILTIN = {}
for name in ("ground water void ledge fence sign wall tree cliff roof cylinder canopy stump can sapling "
  .. "planter billboard signpost post grass flower bed stool counter backrest table desk prop cutout bike "
  .. "console relief bookcase stair_e stair_w stair_n stair_down_n stair_down_e stair_down_w"):gmatch("%S+") do
  BUILTIN[name] = true
end
local files = 0
for id in pairs(VoxelShapes.FILES) do
  local shape = VoxelShapes.load(id,
    function(mod) return dofile("cart/runtime/voxel/" .. mod:match("[^%.]+$") .. ".lua") end)
  local problems = VoxelShapes.check(shape, function(n) return BUILTIN[n] end)
  check(#problems == 0, id .. ": " .. table.concat(problems, "; "))
  files = files + 1
end
check(files >= 3, "the first three tilesets have shapes (" .. files .. ")")
-- Playtest (2026-11-27): Polished's tall grass that the mod's profile does not
-- name was drawn flat; each tileset pins it as grass (driver voxelgrass.lua).
do
  local GRASS = {
    johto_overcast = { 0x180, 0x181, 0x182, 0x183 },
    forest = { 0x001, 0x010, 0x011 },
    safari_zone = { 0x006, 0x00a, 0x00b, 0x01a, 0x01b },
    shamouti_island = { 0x032, 0x033, 0x042, 0x043 },
    faraway_island = { 0x024, 0x025, 0x034, 0x035 },
    valencia_island = { 0x001 },
    park = { 0x006, 0x015, 0x016, 0x042, 0x052 },
  }
  for file, tiles in pairs(GRASS) do
    local pins = dofile("cart/runtime/voxel/" .. file .. ".lua").pins.grass or {}
    local set = {}
    for _, n in ipairs(pins) do set[n] = true end
    for _, n in ipairs(tiles) do check(set[n], ("%s: tall grass $%03x is pinned as grass"):format(file, n)) end
  end
  -- the park's $14 also draws its fence (wall): pinning it would flatten the fence
  for _, n in ipairs(dofile("cart/runtime/voxel/park.lua").pins.grass) do
    check(n ~= 0x014, "park fence $014 stays a wall")
  end
end
-- Playtest (2026-11-30): the League gate's back wall and doors and Route 23's
-- badge-check walls stood 16 px; they are drawn 32 px tall.
do
  local function pinned(file, class)
    local shape = dofile("cart/runtime/voxel/" .. file .. ".lua")
    local set = {}
    for _, n in ipairs(shape.pins[class] or {}) do set[n] = true end
    return set, shape.classes and shape.classes[class]
  end
  local gate, gateClass = pinned("gate", "gleaming_tall_wall")
  check(gateClass and gateClass.base == "wall" and gateClass.height == 32, "League gate wall class: a 32 px wall")
  for _, n in ipairs({ 0x07, 0x4c, 0x62, 0x63, 0x72, 0x73 }) do
    check(gate[n], ("League gate $%02x stands 32 px"):format(n))
  end
  local r23, r23Class = pinned("indigo_plateau", "gleaming_tall_wall")
  check(r23Class and r23Class.base == "wall" and r23Class.height == 32, "Route 23 wall class: a 32 px wall")
  for _, n in ipairs({ 0x102, 0x103, 0x112, 0x113, 0x122, 0x132, 0x142, 0x109, 0x119, 0x129, 0x139 }) do
    check(r23[n], ("Route 23 badge wall $%03x stands 32 px"):format(n))
  end
  local pillars, pillarClass = pinned("indigo_plateau", "gleaming_tall_cylinder")
  check(pillarClass and pillarClass.base == "cylinder" and pillarClass.height == 32, "Plateau pillars: 32 px")
  for _, n in ipairs({ 0x127, 0x128, 0x137, 0x138 }) do check(pillars[n], ("pillar $%03x is 32 px"):format(n)) end
  -- the Plateau's path climbs its terraces (voxel/Levels.lua)
  local ML = dofile("cart/runtime/voxel/mountain_levels.lua")
  local sheet = ML.tilesets.TILESET_INDIGO_PLATEAU
  check(sheet and #sheet.stair == 2 and #sheet.face == 3, "Indigo Plateau: its faces and stairs are read")
  local grouped = false
  for _, g in ipairs(ML.groups) do if g[1] == "INDIGO_PLATEAU" then grouped = true end end
  check(grouped and ML.maps.INDIGO_PLATEAU and ML.maps.INDIGO_PLATEAU.floor0,
    "Indigo Plateau: solved, lowest floor at 0")
end
-- Playtest (2026-11-18): beside the Centers' healing machine, the counter's
-- left arm and the red-cross box stood as wall boxes taller than the wall.
do
  local pc = dofile("cart/runtime/voxel/pokecenter.lua").pins
  local function has(list, n) for _, v in ipairs(list) do if v == n then return true end end return false end
  for _, n in ipairs({ 0x60, 0x64, 0x72, 0x66, 0x6a, 0x78 }) do
    check(has(pc.counter, n), ("Center counter arm $%02x is a counter"):format(n))
  end
  for _, n in ipairs({ 0x18, 0x19, 0x28, 0x29 }) do
    check(has(pc.console, n), ("red-cross box $%02x is a console"):format(n))
  end
end
-- Playtest (2026-11-18): in the houses, the back wall rose in steps over the
-- furniture (the radio a tower four tiles tall) and the kitchen counter's
-- back row stood as boxes; the table with a bowl and every Kanto table
-- stood as one block.
do
  local function has(list, n) for _, v in ipairs(list or {}) do if v == n then return true end end return false end
  local jh = dofile("cart/runtime/voxel/johto_house.lua").pins
  local kh = dofile("cart/runtime/voxel/kanto_house.lua").pins
  for _, n in ipairs({ 0x02, 0x12, 0x08, 0x09, 0x0e, 0x0f, 0x1e, 0x1f }) do
    check(has(jh.wall, n), ("Johto house back wall $%02x is a wall"):format(n))
    check(has(kh.wall, n), ("Kanto house back wall $%02x is a wall"):format(n))
  end
  for _, n in ipairs({ 0x18, 0x19, 0x1a, 0x1b, 0x2a, 0x2b }) do
    check(has(jh.counter, n), ("Johto kitchen $%02x is a counter"):format(n))
    check(has(kh.counter, n), ("Kanto kitchen $%02x is a counter"):format(n))
  end
  check(not has(kh.counter, 0x0e), "Kanto's picture is not a counter")
  local reuse = dofile("cart/runtime/voxel/reuse.lua")
  local function row(ts, only, suffix)
    for _, r in ipairs(reuse[ts]) do if r.only == only and r.suffix == suffix then return r end end
  end
  local bowl = row("TILESET_JOHTO_HOUSE", "house_medium_table", "_bowl")
  check(bowl and bowl.grid[2][2] == 0x31, "the table with a bowl is his medium table")
  check(row("TILESET_KANTO_HOUSE", "house_medium_table", "_kanto"), "Kanto's table is his medium table")
  check(row("TILESET_KANTO_HOUSE", "house_medium_table", "_kanto_bowl"), "and Kanto's with a bowl")
  for _, ts in ipairs({ "TILESET_JOHTO_HOUSE", "TILESET_KANTO_HOUSE" }) do
    local radio = row(ts, "common_house_radio", "_polished")
    check(radio and radio.grid[3][2] == 0x1104, ts .. ": the radio on its cabinet is his radio")
    check(reuse[ts][1].grid, ts .. ": the rows by position come first")
  end
  -- Playtest (2026-11-18): the top of Olivine's lighthouse.
  local lt = row("TILESET_LIGHTHOUSE", "lighthouse_table", "_polished")
  check(lt and #lt.grid == 6 and lt.grid[2][4] == 0x1019 and lt.grid[6][2] == 0x060,
    "the lighthouse table with the medicine is his lighthouse table")
  local lb = row("TILESET_LIGHTHOUSE", "lighthouse_bed", "_polished")
  check(lb and #lb.grid == 4 and lb.grid[4][1] == 0x00d, "the lighthouse bed is his lighthouse bed")
  check(reuse.TILESET_LIGHTHOUSE[1].grid and reuse.TILESET_LIGHTHOUSE[2].grid, "and both come first")
end
local bad = VoxelShapes.check({ classes = { tall = { base = "roof", height = 2 } },
  pins = { tree = { 1, 2 }, wall = { 2 }, nonsense = { 3 } }, settings = { prop_ground = {} } },
  function(n) return BUILTIN[n] end)
eq(#bad, 4, "a bad file: the prefix, a tile twice, an unknown class, a setting not taken (" .. table.concat(bad,
  "; ") .. ")")

local record = { sources = { 0x21, 0x05, 0x21, 0x4a, 0x99 } }
local entry, over = VoxelShapes.entry({ pins = { tree = { 0x21 }, fence = { 0x4a } },
  settings = { heights = { tree = 20 } } }, record)
eq(table.concat(entry.tree, ","), "0,2", "a source tile in two palettes: both ids")
eq(table.concat(entry.fence, ","), "3", "fence")
eq(entry.heights.tree, 20, "settings carried over")
eq(over, 0, "none over 255")
-- 2D vs 3D audit of Celadon University (2026-12-02): a file's own
-- contextual pins, keyed by source tiles, reach the API as the record's ids
-- (the museum's $01 is the wall's face and the tables' middle).
do
  local rec = { sources = { 0x01, 0x66, 0x01, 0x11, 0x76 } }
  local e = VoxelShapes.entry({ pins = { wall = { 0x01, 0x11 }, counter = { 0x66, 0x76 } },
    settings = { when_above = { [0x01] = { { above = { 0x66, 0x01 }, class = "counter" } } },
      when_below = { [0x11] = { { below = { 0x99 }, class = "counter" } } } } }, rec)
  local r0, r2 = e.when_above[0], e.when_above[2]
  check(r0 and r2 and r0[1].class == "counter", "the rule is on every id drawing the source tile")
  eq(table.concat(r0[1].above, ","), "0,1,2", "its neighbours are the ids drawing them")
  check(e.when_below == nil, "a rule whose neighbours no id draws is dropped")
  eq(#VoxelShapes.check({ pins = {}, settings = { when_above = {}, when_below = {} } }), 0,
    "a file may carry contextual pins")
end
-- 2D vs 3D audit round 2 (2026-12-01): a pin for one palette of a tile
-- (Johto modern's $1b: the big roofs' inside, and Stormy Beach's puddles).
do
  local rec = { sources = { 0x1b, 0x1b }, tileAttrs = { { palette = 7 }, { palette = 4 } } }
  local shape = { pins = { roof = { 0x1b }, ground = { VoxelShapes.PALETTE * 5 + 0x1b } } }
  local e = VoxelShapes.entry(shape, rec)
  eq(table.concat(e.roof, ","), "0", "the roof palette's $1b stays a roof")
  eq(table.concat(e.ground, ","), "1", "palette 4's $1b is ground")
  eq(#VoxelShapes.check(shape), 0, "a palette pin is a valid pin")
  local modern = dofile("cart/runtime/voxel/johto_modern.lua")
  local puddle = false
  for _, pin in ipairs(modern.pins.ground) do puddle = puddle or pin == VoxelShapes.PALETTE * 5 + 0x1b end
  check(puddle, "Stormy Beach's puddle middle is pinned ground in its palette")
end

-- Playtest (2026-12-01): a record past 256 tiles (Olivine's variant) keeps
-- the class of its pinned ids over 255 for compat/VoxelHighTiles.lua.
do
  local big = { sources = {} }
  for n = 1, 300 do big.sources[n] = 0x10 end
  big.sources[290] = 0x12f
  big.sources[291] = 0x70
  local e2, over2, high2 = VoxelShapes.entry({ pins = { ground = { 0x12f }, gleaming_sea_rock = { 0x70 } } }, big)
  eq(over2, 2, "two pinned ids past 255")
  eq(high2[289], "ground", "the pier plank past 255 keeps ground")
  eq(high2[290], "gleaming_sea_rock", "the sea rock past 255 keeps its class")
  eq(e2.ground, nil, "the API entry has no id past 255")
  local VoxelHighTiles = require("cart.runtime.compat.VoxelHighTiles")
  local shapes = { classes = { ground = { class = "ground", base = "ground", h = 0, flat = true },
    gleaming_sea_rock = { class = "gleaming_sea_rock", base = "wall", h = 8 } },
    [289] = { class = "wall", h = 16 }, [290] = { class = "wall", h = 16 } }
  eq(VoxelHighTiles.apply(shapes, { [289] = "ground", [290] = "gleaming_sea_rock", [291] = "nonsense" }), 2,
    "two ids take a class, an unknown class is left out")
  eq(shapes[289].h, 0, "the plank lies flat")
  eq(shapes[289].authored, true, "and counts as authored")
  eq(shapes[290].h, 8, "the sea rock stands 8 px")
  check(shapes[289] ~= shapes.classes.ground, "a copy, not the canonical shape")
  -- install wraps forMap once and applies by the map's tileset id
  local fakeTS = { forMap = function() return { classes = shapes.classes, [289] = { class = "wall", h = 16 } } end }
  local V = { require = function() return fakeTS end }
  check(VoxelHighTiles.install(V, { T_BIG = { [289] = "ground" } }), "installed")
  eq(fakeTS.forMap({ tileset = { id = "T_BIG" } })[289].h, 0, "the wrap pins the tileset's high id")
  eq(fakeTS.forMap({ tileset = { id = "T_OTHER" } })[289].h, 16, "another tileset keeps the mod's guess")
end

-- ---------------------------------------------------------------- PR 2: the registration

local fakeShapes = {
  CLASS_PREFIX = "gleaming_", SETTINGS = VoxelShapes.SETTINGS, entry = VoxelShapes.entry,
  load = function(id)
    if id == "TILESET_LAB" then
      return { classes = { gleaming_low = { base = "wall", height = 8, art = "top" } }, pins = { gleaming_low = { 7 },
        bookcase = { 3 } } }
    end
  end,
}
local recs = {
  TILESET_LAB = { id = "GLEAMING_LAB", sources = { 3, 7, 9 } },
  ["TILESET_LAB@X"] = { id = "GLEAMING_LAB_X", base = "TILESET_LAB", sources = { 7, 3 } },
  TILESET_CAVE = { id = "GLEAMING_CAVE", sources = { 1 } },
}
local spec, rep = Voxel.spec(recs, fakeShapes)
eq(spec.schema, "voxel.extension.v1", "the schema")
eq(spec.tilesetPrefix, "GLEAMING_", "the tileset prefix")
eq(spec.classPrefix, "gleaming_", "the class prefix")
check(spec.classes.gleaming_low ~= nil, "the file's class")
eq(spec.tilesets.GLEAMING_LAB.bookcase[1], 0, "the lab: bookcase is id 0")
eq(spec.tilesets.GLEAMING_LAB_X.bookcase[1], 1, "the variant: bookcase is id 1 there")
check(spec.tilesets.GLEAMING_CAVE == nil, "no file: no entry")
eq(rep.tilesets, 2, "two records")
eq(rep.pins, 4, "four pins")
local calls = {}
local fakeApi = { register = function(self, id, _sp) calls[#calls + 1] = id; return true end }
lines = {}
check(Voxel.register(fakeApi, recs, fakeShapes, Log) == true, "registered")
eq(calls[1], "gleaming_crystal", "under the cart's id")
fakeApi.register = function() error("tileset ownership conflict: GLEAMING_LAB") end
lines = {}
check(Voxel.register(fakeApi, recs, fakeShapes, Log) == false, "a refusal is not an error")
check(lines[1]:find("refused the cart.s shapes: .*tileset ownership conflict"), "and is logged: " .. tostring(lines[1]))

-- ---------------------------------------------------------------- PR 5: battles

local VB = dofile("cart/runtime/compat/VoxelBattle.lua")
eq(VB.national("CYNDAQUIL", { index = 155 }, nil), 155, "Johto: the index is the national number")
eq(VB.national("AZURILL", { index = 252 }, nil), 298, "past Celebi: the cart's table")
eq(VB.national("PORYGON_Z", { index = 277 }, nil), 474, "Porygon-Z")
check(VB.national("SYLVEON", { index = 278 }, nil) == nil, "newer than Black/White: Polished's picture")
check(VB.national("CLODSIRE", { index = 290 }, nil) == nil, "Clodsire too")
check(VB.national("RATTATA", { index = 19 }, "ALOLAN_FORM") == nil, "a regional form: Polished's picture")
check(VB.national("MAGIKARP", { index = 129 }, "MAGIKARP_SKELLY_FORM") == nil, "a cosmetic form too")
check(VB.national("NOBODY", nil, nil) == nil, "no record: nothing")

local asked = {}
local inner = { apiVersion = 2, capabilities = { contract = "national-dex-battle-sprites" },
  frame = function(r) asked[#asked + 1] = r.dex; return { image = "img", width = 96, height = 96 } end,
  status = function() return { ready = true } end }
local game = { data = { pokemon = { AZURILL = { index = 252 }, SYLVEON = { index = 278 }, RATTATA = { index = 19 } } } }
local p = VB.provider(inner, function(mon) return mon.form end)
eq(p.apiVersion, 2, "the same contract version")
eq(p.capabilities.contract, "national-dex-battle-sprites", "the same contract")
local f = p.frame({ dex = 252, mon = { species = "AZURILL" }, battleId = { game = game } })
eq(f and f.image, "img", "Azurill: the inner provider's frame")
eq(asked[1], 298, "asked by its national number")
check(p.frame({ dex = 278, mon = { species = "SYLVEON" }, battleId = { game = game } }) == nil, "Sylveon: nil")
check(p.frame({ dex = 19, mon = { species = "RATTATA", form = "ALOLAN_FORM" }, battleId = { game = game } }) == nil,
  "Alolan Rattata: nil")
eq(#asked, 1, "the inner provider was asked once")
eq(p.status().ready, true, "status passes through")

local registered
local V = { require = function(name) assert(name == "ImportedBattleSprites") return inner end }
check(VB.installSprites(V, function(source, label, prov) registered = { source, label, prov } return true end,
  function() return nil end), "the provider is registered")
eq(registered[1], "gen5_bw", "under the mod's Black/White source")
check(registered[3].cart, "the cart's provider")

-- The player's HUD a column left, only when the mod stages the battle.
local drawn = {}
local fakeState = { drawPlayerHud = function(self) drawn[#drawn + 1] = self.mode end,
  bgMode = function(self) return self.mode end }
_G.love = _G.love or {}
local moved = 0
love.graphics = { push = function() end, pop = function() end, translate = function(dx) moved = moved + dx end }
check(VB.installHud(fakeState), "the HUD shift goes in")
check(not VB.installHud(fakeState), "once")
fakeState.drawPlayerHud({ mode = "map", bgMode = fakeState.bgMode })
eq(moved, 0, "flat: where it was")
fakeState.drawPlayerHud({ mode = "voxel", bgMode = fakeState.bgMode })
eq(moved, -8, "on the map: a column left")
eq(#drawn, 2, "drawn both times")

-- The back picture while the mod captures the player's side.
local BS = { PLAYER_PIC_TILE_X = 2, PLAYER_PIC_TILES = 6 }
local seen = {}
BS.pic = function(self, _mon, back) return "pic-" .. tostring(back), false, "path" end
BS.picScale = function() return 1 end
BS.drawPic = function(self, mon, back) seen[#seen + 1] = (self:pic(mon, back)) .. "@" .. self:picScale() end
BS.bgMode = function(self) return self.mode end
local backOn = true
local cutV = { require = function(name) assert(name == "BattleCutout") return { image = function(i) return "cut-" .. i end } end }
local flips = {}
love.graphics.scale = function(x) flips[#flips + 1] = x end
moved = 0
check(VB.installBackPic(BS, cutV, function() return backOn end), "the back view goes in")
local function screen(mode)
  local o = setmetatable({ mode = mode }, { __index = BS })
  o.pic = function(self, _m, _isBack) return "modfront", false, "path" end -- the mod's override
  o.picScale = function() return 0.5 end
  return o
end
local mon = {}
BS.drawPic(screen("voxel"), mon, true)
eq(seen[1], "cut-pic-true@1", "staged, player's side: the back picture, cut out, the battle's scale")
eq(moved, 80, "mirrored about x = 40")
eq(flips[1], -1, "flipped")
BS.drawPic(screen("voxel"), mon, false)
eq(seen[2], "modfront@0.5", "the foe's side: the mod's")
backOn = false
BS.drawPic(screen("voxel"), mon, true)
eq(seen[3], "modfront@0.5", "option off: the mod's front")
backOn = true
local flat3 = setmetatable({ mode = "map" }, { __index = BS })
BS.drawPic(flat3, mon, true)
eq(seen[4], "pic-true@1", "flat: untouched")

-- The player's back picture in the intro: its white is keyed clear; the
-- clear pixels the outline encloses become solid, the page around stays.
-- A 5x5 ring of ink with a clear middle, clear outside it.
local ring = {}
for y = 0, 4 do
  for x = 0, 4 do
    local edge = x == 0 or y == 0 or x == 4 or y == 4
    local inkRing = (x >= 1 and x <= 3 and y >= 1 and y <= 3) and not (x == 2 and y == 2)
    ring[y * 5 + x] = (inkRing and not edge) and 1 or 0
  end
end
local function ringPixel(x, y) return 0, 0, 0, ring[y * 5 + x] end
local function flood(w, h, pixel) -- the mod's cutout flood, edge-connected clear or white
  local mask, queue = {}, {}
  local function visit(x, y)
    if x < 0 or y < 0 or x >= w or y >= h or mask[y * w + x] then return end
    local r, g, bl, a = pixel(x, y)
    if a == 0 or (r > .83 and g > .83 and bl > .83) then mask[y * w + x] = true; queue[#queue + 1] = y * w + x end
  end
  for x = 0, w - 1 do visit(x, 0); visit(x, h - 1) end
  for y = 0, h - 1 do visit(0, y); visit(w - 1, y) end
  local i = 1
  while i <= #queue do
    local k = queue[i]; i = i + 1
    local x, y = k % w, math.floor(k / w)
    visit(x - 1, y); visit(x + 1, y); visit(x, y - 1); visit(x, y + 1)
  end
  return mask
end
local fill = VB.enclosedClear(5, 5, ringPixel, flood)
eq(#fill, 1, "one enclosed clear pixel")
eq(fill[1], 12, "the ring's middle (2, 2)")
eq(#VB.enclosedClear(5, 5, function() return 0, 0, 0, 0 end, flood), 0, "an all-clear page: nothing filled")
eq(VB.solidBack({}, nil, "p"), nil, "no picture, nothing")

-- ---------------------------------------------------------------- PR 6: Gmarc's models reused

local VS = dofile("cart/runtime/compat/VoxelShapes.lua")
local fakeReuse = { TILESET_X = { { from = "TILESET_C", tiles = { [1] = 0x10, [2] = 0x11, [3] = 0x12 } } } }
local loader = function(name)
  if name:match("reuse$") then return fakeReuse end
  error("no " .. name)
end
local rec = { sources = { 0x11, 0x10, 0x12, 0x40 } } -- new ids: 0x11 -> 0, 0x10 -> 1, 0x12 -> 2
local gm = {
  { id = "tree", tiles = { { 1, 2 } }, surfaces = { { rect = { 0, 0, 1, 1 } } }, groundTile = 3, sourceAsset = "x" },
  { id = "far", tiles = { { 1, 9 } }, surfaces = { { rect = { 0, 0, 1, 1 } } } },
  { id = "roofed", tiles = { { 1 } }, surfaces = { { rect = { 0, 0, 1, 1 } } }, spriteRoof = true },
  { id = "bare", tiles = { { 1 } }, surfaces = {} },
}
local got, left = VS.models("TILESET_X", rec, function(c) return c == "TILESET_C" and gm or nil end, loader)
eq(#got, 1, "one model reused")
eq(left, 3, "three left out: an unmapped tile, the mod's roof pass, no surface")
eq(got[1].tiles[1][1], 1, "Crystal tile 1 is source 0x10, the cart's id 1")
eq(got[1].tiles[1][2], 0, "Crystal tile 2 is source 0x11, id 0")
eq(got[1].groundTile, 2, "the ground tile too")
check(got[1].sourceAsset == nil, "only the API's fields")
check(gm[1].tiles[1][1] == 1, "the mod's table is untouched")
check(got[1].surfaces == gm[1].surfaces, "the surfaces are shared, not copied (boot time, 2026-11-24)")
check(got[1].tiles ~= gm[1].tiles, "the tiles are the cart's own")
check(VS.models("TILESET_Y", rec, function() return gm end, loader) == nil, "no reuse: nothing")
local set = VS.sourcesFor("TILESET_X", loader)
check(set and set[0x10] and set[0x12], "the reused tiles are numbered first like the pinned ones")

-- Phase 32, PR 11: one of his models on a second drawing (only, suffix) and
-- a tile drawn mirrored (MIRRORED + source: the record's X-flipped id).
do
  local VS3 = dofile("cart/runtime/compat/VoxelShapes.lua")
  local M = VS3.MIRRORED
  local reuse3 = { TILESET_Z = {
    { from = "TILESET_C", tiles = { [1] = 0x10, [2] = 0x11 } },
    { from = "TILESET_C", only = "tree", suffix = "_b", tiles = { [1] = 0x20, [2] = M + 0x20 } },
  } }
  local loader3 = function(name)
    if name:match("reuse$") then return reuse3 end
    error("no " .. name)
  end
  -- ids: 0x10 -> 0, 0x11 -> 1, 0x20 -> 2, 0x20 flipped -> 3
  local rec3 = { sources = { 0x10, 0x11, 0x20, 0x20 }, tileAttrs = { {}, {}, {}, { xFlip = true } } }
  local gm3 = {
    { id = "tree", tiles = { { 1, 2 } }, surfaces = { { rect = { 0, 0, 1, 1 } } } },
    { id = "bush", tiles = { { 2, 1 } }, surfaces = { { rect = { 0, 0, 1, 1 } } } },
  }
  local got3 = VS3.models("TILESET_Z", rec3, function() return gm3 end, loader3)
  local byId = {}
  for _, m in ipairs(got3 or {}) do byId[m.id] = m end
  check(byId.tree and byId.bush, "the first drawing takes both of his models")
  check(byId.tree_b and not byId.bush_b, "the second takes only the one named, under its own id")
  eq(byId.tree_b and byId.tree_b.tiles[1][1], 2, "its left tile is the plain one")
  eq(byId.tree_b and byId.tree_b.tiles[1][2], 3, "its right tile is the mirrored one")
  local set3 = VS3.sourcesFor("TILESET_Z", loader3)
  check(set3 and set3[0x20] and not set3[M + 0x20], "a mirrored tile counts as its source")
end

-- Playtest (2026-11-18): the gatehouses.  `anyMap` drops his model's map;
-- `drawn` puts a model (in each colour) only on records whose maps draw it,
-- found by VoxelShapes.drawn in the cache's maps (Convert.drawnMaps' keys:
-- source * 256 + palette - 1, + 0x20 when X-flipped).
do
  local VS5 = dofile("cart/runtime/compat/VoxelShapes.lua")
  local reuse5 = { TILESET_G = {
    { from = "TILESET_C", only = "gate", suffix = "_a", anyMap = true, drawn = true,
      tiles = { [1] = 0x10, [2] = 0x11 } },
    { from = "TILESET_C", only = "gate", suffix = "_b", drawn = true, tiles = { [1] = 0x11, [2] = 0x10 } },
  } }
  local loader5 = function(name)
    if name:match("reuse$") then return reuse5 end
    error("no " .. name)
  end
  -- ids: 0x10 -> 0, 0x11 -> 1
  local rec5 = { sources = { 0x10, 0x11 }, tileAttrs = { {}, {} } }
  local gm5 = { { id = "gate", map = "ROUTE_29", tiles = { { 1, 2 } }, surfaces = { { rect = { 0, 0, 1, 1 } } } } }
  -- one map, 4 tiles wide: 0x10 0x11 then two others
  VS5.setDrawn({ TILESET_G = { { w = 4, 0x10 * 256, 0x11 * 256, 0x30 * 256, 0x31 * 256 } } })
  local has = VS5.drawn("TILESET_G", rec5)
  check(has({ { 0, 1 } }) and not has({ { 1, 0 } }), "a grid the map draws is found, its mirror is not")
  check(not VS5.drawn("TILESET_H", rec5)({ { 0, 1 } }), "a record no map draws has nothing")
  local got5 = VS5.models("TILESET_G", rec5, function() return gm5 end, loader5, has)
  local byId = {}
  for _, m in ipairs(got5 or {}) do byId[m.id] = m end
  check(byId.gate_a and byId.gate_a.map == nil, "anyMap: on every map that draws it")
  check(not byId.gate_b, "drawn: left off the record whose maps never draw that grid")
  local every = VS5.models("TILESET_G", rec5, function() return gm5 end, loader5)
  local n = 0
  for _ in ipairs(every or {}) do n = n + 1 end
  eq(n, 2, "without the maps (no drawn test) both stay")
  VS5.setDrawn(nil)
end

-- A model with topRows (his Route 29/46 gate: the front, its roof above)
-- goes on a map only where its front stands under that roof or on the top
-- edge, or the roof alone ends on the bottom edge (a house drawing that
-- front under its own roof, as Goldenrod does, claims it first).
do
  local VS6 = dofile("cart/runtime/compat/VoxelShapes.lua")
  local reuse6 = { TILESET_G = {
    { from = "TILESET_C", only = "gatens", suffix = "_c", anyMap = true, drawn = true,
      tiles = { [1] = 0x10, [2] = 0x11 } },
  } }
  local loader6 = function(name)
    if name:match("reuse$") then return reuse6 end
    error("no " .. name)
  end
  -- ids: 0x10 (front) -> 0, 0x11 (roof) -> 1, 0x12 (a house's roof) -> 2
  local rec6 = { sources = { 0x10, 0x11, 0x12 }, tileAttrs = { {}, {}, { palette = 3 } } }
  local gm6 = { { id = "gatens", map = "ROUTE_29", tiles = { { 1 } }, topRows = { { 2 } },
    surfaces = { { rect = { 0, 0, 1, 1 } } } } }
  local F, R, H, X = 0x10 * 256, 0x11 * 256, 0x12 * 256 + 2, 0x30 * 256
  VS6.setDrawn({ TILESET_G = {
    { w = 1, id = "UNDER", R + 4, F },        -- under its roof (another palette)
    { w = 1, id = "TOP", F, X },              -- on the top edge
    { w = 1, id = "HOUSE", H, F },            -- only under a house's roof
    { w = 1, id = "BOTTOM", X, R },           -- the roof on the bottom edge
    { w = 1, id = "NONE", X, X },
  } })
  local got6 = VS6.models("TILESET_G", rec6, function() return gm6 end, loader6, VS6.drawn("TILESET_G", rec6))
  local maps = {}
  for _, m in ipairs(got6 or {}) do maps[#maps + 1] = m.map .. "=" .. m.id end
  table.sort(maps)
  eq(table.concat(maps, " "), "BOTTOM=gatens_c@BOTTOM TOP=gatens_c@TOP UNDER=gatens_c@UNDER",
    "a front under its roof, on the top edge, or the roof on the bottom edge; not a house's front")
  VS6.setDrawn(nil)
end

-- Playtest (2026-11-17): the atlas holds each id flipped as the map draws
-- it (VoxelAtlas), so a model's plain tile is an unflipped id even when a
-- flipped one comes first, and its mirrored tile is flipped in X only.
do
  local VS4 = dofile("cart/runtime/compat/VoxelShapes.lua")
  local M = VS4.MIRRORED
  local reuse4 = { TILESET_F = { { from = "TILESET_C", tiles = { [1] = 0x20, [2] = M + 0x20, [3] = 0x30 } } } }
  local loader4 = function(name)
    if name:match("reuse$") then return reuse4 end
    error("no " .. name)
  end
  -- ids: 0x20 Y-flipped -> 0, 0x20 X+Y -> 1, 0x20 X -> 2, 0x20 -> 3, 0x30 X+Y -> 4 (only flipped)
  local rec4 = { sources = { 0x20, 0x20, 0x20, 0x20, 0x30 }, tileAttrs = {
    { yFlip = true }, { xFlip = true, yFlip = true }, { xFlip = true }, {}, { xFlip = true, yFlip = true } } }
  local gm4 = { { id = "rug", tiles = { { 1, 2, 3 } }, surfaces = { { rect = { 0, 0, 1, 1 } } } } }
  local got4 = VS4.models("TILESET_F", rec4, function() return gm4 end, loader4)
  local row = got4 and got4[1] and got4[1].tiles[1] or {}
  eq(table.concat(row, ","), "3,2,4", "plain = unflipped id, mirrored = X only, a flipped-only source its first id")
end

-- Playtest (2026-11-17): his flower class is not inherited (Polished's
-- flower stood as a whole 8x8 card); the tile stays ground, drawn flat.
do
  local VSF = dofile("cart/runtime/compat/VoxelShapes.lua")
  local inheritF = { TILESET_F = { { from = "TILESET_C", tiles = { [0x03] = 0x03, [0x05] = 0x05 } } } }
  local loaderF = function(name)
    if name:match("inherit$") then return inheritF end
    error("no " .. name)
  end
  local recF = { sources = { 0x03, 0x05 } }
  local e = VSF.inherited("TILESET_F", recF, function() return { flower = { 0x03 }, ground = { 0x05 } } end, loaderF)
  check(e.flower == nil, "no flower class")
  eq(table.concat(e.ground or {}, ","), "1", "the other classes still come")
end

-- Playtest (2026-11-17): every fruit tree is the cart's round tree prop.
do
  local props = dofile("cart/runtime/voxel/props.lua")
  local function has(tileset, id)
    for _, p3 in ipairs(props[tileset] or {}) do if p3.id == id then return true end end
    return false
  end
  for _, t3 in ipairs({ "TILESET_JOHTO_TRADITIONAL", "TILESET_JOHTO_OVERCAST", "TILESET_JOHTO_MODERN",
      "TILESET_KANTO", "TILESET_INDIGO_PLATEAU" }) do
    check(has(t3, "fruit_tree"), t3 .. " has the fruit tree prop")
  end
  check(has("TILESET_JOHTO_TRADITIONAL", "apricorn_tree") and has("TILESET_JOHTO_OVERCAST", "apricorn_tree"),
    "the apricorn trees too")
  check(has("TILESET_SHAMOUTI_ISLAND", "shamouti_fruit_tree"), "and Shamouti's")
end

-- Playtest (2026-11-18): the PokeCom Center office's desks and palms.
do
  local props = dofile("cart/runtime/voxel/props.lua")
  local office = {}
  for _, prop in ipairs(props.TILESET_POKECOM_CENTER or {}) do office[prop.id] = prop end
  check(office.pokecom_computer_desk and office.pokecom_computer_desk.frontOut, "the office's computer desk")
  check(office.pokecom_computer_desk_end ~= nil, "and the one at the partition's end")
  check(office.pokecom_palm_mid ~= nil and #office.pokecom_palm_mid.tiles == 3, "the office's three-row palm")
  local shapes = dofile("cart/runtime/voxel/pokecom_center.lua")
  local function pinned(class, tile)
    for _, x in ipairs(shapes.pins[class] or {}) do if x == tile then return true end end
  end
  check(pinned("wall", 0x56) and pinned("wall", 0x57), "the office's windows pinned")
  check(not pinned("wall", 0x11), "the floor's shadow downstairs is not a wall")
  check(pinned("counter", 0x59), "the partition's end pinned counter")
end

-- Playtest (2026-11-17): the flowers stand as a low relief of their mask.
do
  local VP = dofile("cart/runtime/compat/VoxelProps.lua")
  local m = VP.model({ id = "f", kind = "relief", tiles = { { 0x03 } },
    mask = { "3.......", "........", "........", "........", "........", "........", "........", ".......2" } },
    function() return 7 end)
  local cols, top = {}, {}
  for _, c in ipairs(m and m.voxelEdits or {}) do
    local k = c.x .. "," .. c.z
    cols[k] = (cols[k] or 0) + 1
    top[k] = c.i
  end
  eq(m and m.tiles[1][1], 7, "a relief takes the record's id")
  eq(cols["0,0"], 3, "a 3 stands three voxels")
  eq(cols["7,7"], 2, "a 2 two")
  eq(cols["1,0"], nil, "a dot none")
  eq(top["7,7"], 63, "each column wears its own pixel")
  local props = dofile("cart/runtime/voxel/props.lua")
  local VSX = dofile("cart/runtime/compat/VoxelShapes.lua")
  local all2 = VSX.expandProps(props)
  local function has(t2, id) for _, p2 in ipairs(all2[t2] or {}) do if p2.id == id then return true end end end
  check(has("TILESET_JOHTO_TRADITIONAL", "flower") and has("TILESET_FOREST", "flower")
    and has("TILESET_KANTO", "kanto_flower"), "every flower tileset has its relief")
end

-- PR 7: the cart's own models of the houses Polished drew.
local VH = dofile("cart/runtime/compat/VoxelHouses.lua")
local surf, cells = VH.shape(2, 2, 1)
eq(#surf, 1, "a house model has its one surface")
local maxY, front, gableEnd = 0, 0, 0
for _, c in ipairs(cells) do
  maxY = math.max(maxY, c.y)
  if c.z == 15 and c.y < 8 then front = front + 1 end
  check(c.i >= 0 and c.i < 16 * 16, "every voxel takes a pixel of the drawing")
end
eq(front, 16 * 8, "the facade stands at the front, as drawn")
eq(maxY, 8 + 4, "the ridge rises half the roof over the walls")
local keysRec = { sources = { 0x31, 0x31, 0x40 }, tileAttrs = { { palette = 7 }, { palette = 7, xFlip = true },
  { palette = 2 } } }
local keys = VH.keys(keysRec)
eq(keys[0x3106], 0, "a source tile in palette 7 is its own id")
eq(keys[0x3126], 1, "flipped, another id")
eq(keys[0x4001], 2, "the palette is in the key")
local m = VH.model({ roofRows = 1, tiles = { { 0x3106, 0x3126 }, { 0x4001, 0x4001 } } }, 3,
  function(k) return keys[k] end)
check(m and m.id == "gleaming_house_3" and m.tiles[1][2] == 1 and m.tiles[2][1] == 2,
  "the model's grid in the record's ids")
check(VH.model({ roofRows = 1, tiles = { { 0x3106, 0x9999 }, { 0x4001, 0x4001 } } }, 1,
  function(k) return keys[k] end) == nil,
  "a tile the record does not have: no model")
local houseLoader = function(name)
  if name:match("houses$") then return { TILESET_H = { { roofRows = 1, tiles = { { 0x3106, 0x3126 }, { 0x4001,
    0x4001 } } } } } end
  error("no " .. name)
end
local VS2 = dofile("cart/runtime/compat/VoxelShapes.lua") -- the houses table is read once
local hm = VS2.models("TILESET_H", keysRec, function() return nil end, houseLoader)
check(hm and #hm == 1 and hm[1].id == "gleaming_house_1", "the tileset's houses come with its models")
local hs = VS2.sourcesFor("TILESET_H", houseLoader)
check(hs and hs[0x31] and hs[0x40], "a house's tiles are numbered first")

local _, signCells = VH.sign()
local tallest, ground = 0, 0
for _, c in ipairs(signCells) do
  tallest = math.max(tallest, c.y)
  if c.y < 3 and not ((c.x >= 2 and c.x <= 5) or (c.x >= 10 and c.x <= 13)) then ground = ground + 1 end
end
eq(tallest, 15, "a sign stands its drawing's height")
eq(ground, 0, "below the board only the posts stand")
local sm = VH.model({ sign = true, tiles = { { 0x3106, 0x3126 }, { 0x4001, 0x4001 } } }, 2,
  function(k) return keys[k] end)
check(sm and sm.id == "gleaming_sign_2", "a sign's model")

-- Playtest (2026-12-02): the other boards (voxel/signs.lua) stand as their
-- mask, `depth` voxels thick, instead of the mod's 12 px sign cube.
local signList = dofile("cart/runtime/voxel/signs.lua")
local VSF = dofile("cart/runtime/compat/VoxelShapes.lua")
local names = {}
for _, e in ipairs(signList) do
  check(not names[e.name], "sign " .. e.name .. ": one entry per name")
  names[e.name] = true
  eq(#e.tiles, 4, "sign " .. e.name .. ": a 2 x 2 drawing")
  eq(#e.mask, 16, "sign " .. e.name .. ": 16 mask rows")
  for _, row in ipairs(e.mask) do
    check(#row == 16 and not row:find("[^#.]"), "sign " .. e.name .. ": a row of 16 '#' or '.'")
  end
  for _, id in ipairs(e.tilesets) do
    check(VSF.FILES[id] ~= nil, "sign " .. e.name .. ": " .. id .. " has a shape file")
  end
end
local spec2 = VH.signSpec("route_board")
check(spec2 and spec2.tilesets[1] == "TILESET_KANTO", "a board's spec by its name")
check(VH.signSpec(true) == nil, "Polished's common board has no spec")
local _, mailbox = VH.sign(VH.signSpec("mailbox"))
local solid, depths = 0, {}
for _, c in ipairs(mailbox) do
  depths[c.z] = true
  if c.z == 8 then solid = solid + 1 end
end
local want = 0
for _, row in ipairs(VH.signSpec("mailbox").mask) do want = want + select(2, row:gsub("#", "")) end
eq(solid, want, "a board stands its mask's pixels")
local layers = 0
for _ in pairs(depths) do layers = layers + 1 end
eq(layers, VH.signSpec("mailbox").depth, "as deep as its spec says")
local bm = VH.model({ sign = "route_board", tiles = { { 0x3106, 0x3126 }, { 0x4001, 0x4001 } } }, 4,
  function(k) return keys[k] end)
check(bm and bm.id == "gleaming_sign_4", "a named board's model")

local _, doorCells = VH.shape(4, 4, 2, { { 1, 2 } })
local set2 = {}
for _, c in ipairs(doorCells) do set2[c.x .. "," .. c.y .. "," .. c.z] = true end
check(set2["12,6,29"] and not set2["12,6,31"], "a door's panel is set back from the facade")
check(set2["0,6,31"] and set2["9,1,31"], "the wall and the door's step stay at the front")

-- Phase 28: a drawing whose gabled model would pass the mod's 65536 cells
-- (Goldenrod's and Celadon's Dept. Stores, 12 x 16 tiles, 4 rows of roof)
-- gets a tall body with a flat roof instead of no model at all.
do
  local _, gable = VH.shape(12, 16, 4, { { 4, 2 } })
  check(#gable > VH.MAX_CELLS, "the Dept. Store's gable is over the limit (" .. #gable .. ")")
  local _, flat2 = VH.shape(12, 16, 4, { { 4, 2 } }, true)
  check(#flat2 <= VH.MAX_CELLS, "its flat body fits (" .. #flat2 .. ")")
  local top = 0
  for _, c in ipairs(flat2) do top = math.max(top, c.y) end
  eq(top, 12 * 8, "the flat roof lies at the facade's top")
  local row = {}
  for c = 1, 12 do row[c] = 0x100 + c end
  local tiles = {}
  for r = 1, 16 do tiles[r] = row end
  local model = VH.model({ tiles = tiles, roofRows = 4, doors = { { 4, 2 } } }, 1, function(k) return k % 256 end)
  check(model ~= nil and #model.voxelEdits == #flat2, "the model takes the flat body")
  local _, small = VH.shape(4, 4, 2, {})
  local stop = 0
  for _, c in ipairs(small) do stop = math.max(stop, c.y) end
  check(stop > 2 * 8, "a small house keeps its gable")
end

-- Phase 28: the towers by hand (voxel/big.lua): the drawing stands up
-- as a shallow body; a surface's z stays within the API's 128.
do
  local surfaces, cells2 = VH.tower(4, 24, 1, 4, { { 2, 2 } })
  check(#cells2 <= VH.MAX_CELLS, "the Radio Tower's body fits (" .. #cells2 .. ")")
  local top, zmin, removed = 0, math.huge, 0
  for _, c in ipairs(cells2) do
    if c.remove then removed = removed + 1 else
      top = math.max(top, c.y)
      zmin = math.min(zmin, c.z)
    end
  end
  eq(top, 23 * 8, "its roof lies on the drawing's 23 standing rows")
  eq(zmin, 24 * 8 - 4 * 8, "its body is four tiles deep, at the front of its box")
  check(surfaces[1].z <= VH.SURFACE_Z_MAX, "the surface's z is one the API takes")
  eq(removed, 1, "the surface's stray cell behind the body is removed")
  local _, lh = VH.tower(8, 24, 4, 4, { { 2, 2 } })
  check(#lh <= VH.MAX_CELLS, "the lighthouse fits (" .. #lh .. ")")
  -- Playtest (2026-12-02): "every tall building leaves that gap behind that
  -- looks walkable but isn't".  A block fills its box; a slender tower
  -- keeps its depth over a low base to the box's back.
  do
    local function extent(cells3)
      local zmin2, top2, baseTop = math.huge, 0, 0
      for _, c in ipairs(cells3) do
        if not c.remove then
          zmin2 = math.min(zmin2, c.z)
          top2 = math.max(top2, c.y)
          if c.z < 24 * 8 - 4 * 8 then baseTop = math.max(baseTop, c.y) end
        end
      end
      return zmin2, top2, baseTop
    end
    local _, lav = VH.tower(12, 16, 4, 4, {}, nil, true)
    eq((extent(lav)), 0, "a block (Lavender's Radio Tower) fills its box to the back")
    -- gpicart (2026-12-02): "it looks horribly stretched": the roof keeps
    -- its drawing's scale over the front, closes with its back edge and
    -- repeats its middle rows between.
    eq(VH.roofRow(127, 128, 32, 32), 31, "the front row is the roof's eave")
    eq(VH.roofRow(96, 128, 32, 32), 0, "the drawing starts where it always did")
    eq(VH.roofRow(0, 128, 32, 32), 0, "the back edge closes the back")
    local band = true
    for z = 8, 95 do
      local r = VH.roofRow(z, 128, 32, 32)
      if r < 8 or r >= 24 then band = false end
    end
    check(band, "between, the middle rows repeat at their own scale")
    local _, slim = VH.tower(4, 24, 1, 4, {}, true)
    local zmin3, top3, baseTop = extent(slim)
    eq(zmin3, 0, "a slender tower's base reaches the back of its box")
    eq(top3, 23 * 8, "the shaft still stands its height")
    eq(baseTop, VH.BASE - 1, "the base behind it is BASE high")
    local big = dofile("cart/runtime/voxel/big.lua")
    local kind = {}
    for _, b3 in ipairs(big) do kind[b3.name] = b3 end
    check(kind["radio tower"].slim and kind["lighthouse"].slim and not kind["silph co"].slim
      and not kind["lavender radio tower"].slim, "the shafts are slim, the blocks are not")
    -- Silph Co. filling its 16 x 24 box passes one model: two parts, each
    -- matched by its own rows, the rows above carried as topRows.
    local rows = {}
    for r = 1, 24 do
      rows[r] = {}
      for c = 1, 16 do rows[r][c] = r * 16 + c end
    end
    local first, parts = VH.model({ tiles = rows, roofRows = 7, tower = 7 }, 3, function(k) return k % 256 end)
    check(parts and #parts >= 2 and first == parts[1],
      "Silph Co. is cut into parts (" .. (parts and #parts or 0) .. ")")
    local claimed, ok2 = 0, true
    for k, part in ipairs(parts or {}) do
      claimed = claimed + #part.tiles
      local texels = 16 * 8 * (#part.tiles + (part.topRows and #part.topRows or 0)) * 8
      check(#part.voxelEdits <= VH.MAX_CELLS, ("part %d fits (%d)"):format(k, #part.voxelEdits))
      for _, e in ipairs(part.voxelEdits) do
        if e.i >= texels or e.z < -128 or e.z > 383 then ok2 = false end
      end
      local above = part.topRows and #part.topRows or 0
      if k > 1 then check(above + #part.tiles == #parts[k - 1].topRows, "a part sits right behind the one before") end
    end
    eq(claimed, 24, "the parts claim the whole box between them")
    check(ok2, "every part's cells wear its own texels, within the API's range")
    eq(parts and parts[#parts].topRows, nil, "the back part has no rows above it")
  end
  -- gpicart (2026-11-30): the League's entrance arch stands out of its
  -- flat front, taller than the facade, open for the door, with columns.
  do
    local league
    for _, b4 in ipairs(dofile("cart/runtime/voxel/big.lua")) do
      if b4.name == "indigo league" then league = b4 end
    end
    check(league and league.porch, "the League has its porch")
    local _, lc = VH.tower(20, 10, 5, 5, {})
    local before = #lc
    VH.porch(20, 10, league.porch, lc)
    check(#lc > before and #lc <= VH.MAX_CELLS, "the arch adds to the League and it still fits (" .. #lc .. ")")
    local p4 = league.porch
    local archTop, inOpening, columnTop, front2 = 0, false, 0, 0
    for n = before + 1, #lc do
      local c = lc[n]
      front2 = math.max(front2, c.z)
      if c.x >= 60 and c.x <= 100 then archTop = math.max(archTop, c.y) end
      if math.abs(c.x - p4.cx) < 10 and c.y > 0 and c.y < p4.innerTop - 4 and c.z > 79 then inOpening = true end
      if c.x == p4.columns[1][1] then columnTop = math.max(columnTop, c.y) end
    end
    check(archTop > 40, "the arch rises over the 40 px facade (" .. archTop .. ")")
    eq(front2, 79 + p4.out, "it stands out before the front")
    check(not inOpening, "the doorway under it stays open")
    eq(columnTop, p4.columns[1][5] - 1, "the columns stand their height")
  end
  -- Playtest (2026-11-30): the Bell Tower and the Sprout Tower stand as
  -- pagodas: square, as tall as their drawing, eaves flaring past the
  -- storeys' walls, the door set in; the Sprout Tower's top part (drawn on
  -- Violet Outskirts) stands over its storeys, centred on the maps' seam.
  do
    local bell, sprout, top4
    for _, b5 in ipairs(dofile("cart/runtime/voxel/big.lua")) do
      if b5.name == "bell tower" then bell = b5 end
      if b5.name == "sprout tower" then sprout = b5 end
      if b5.name == "sprout tower top" then top4 = b5 end
    end
    check(bell and bell.pagoda and sprout and sprout.pagoda and top4 and top4.pagoda, "the towers are pagodas")
    local function measure(b6)
      local _, cells4 = VH.pagoda(b6.box[3], b6.box[4], b6.pagoda)
      local m3 = { n = #cells4, ymax = 0, xmin = 1e9, xmax = -1e9, zmin = 1e9, zmax = -1e9, widthAt = {}, doorSet = false }
      for _, c in ipairs(cells4) do
        if not c.remove then
          m3.ymax = math.max(m3.ymax, c.y)
          if c.y >= VH.BASE then
            m3.xmin, m3.xmax = math.min(m3.xmin, c.x), math.max(m3.xmax, c.x)
            m3.zmin, m3.zmax = math.min(m3.zmin, c.z), math.max(m3.zmax, c.z)
          else
            m3.baseBack = math.min(m3.baseBack or 1e9, c.z)
            m3.baseTop = math.max(m3.baseTop or 0, c.y)
          end
          m3.widthAt[c.y] = math.max(m3.widthAt[c.y] or 0, c.x)
          if c.y == 4 and c.x == 24 and c.z == b6.box[4] * 8 - 1 - 1 - VH.DOOR_DEPTH + 1 then m3.doorSet = true end
        end
      end
      return m3
    end
    local m4 = measure(bell)
    check(m4.n <= VH.MAX_CELLS, "the Bell Tower fits (" .. m4.n .. ")")
    eq(m4.ymax, 19 * 8 - 1, "it stands as tall as its drawing")
    eq(m4.xmax - m4.xmin + 1, 64, "its eaves span the drawing's width")
    eq(m4.zmax - m4.zmin + 1, 64, "and as deep: a square tower")
    eq(m4.zmax, 19 * 8 - 1, "at the front of its box")
    check(m4.widthAt[44] < m4.widthAt[48], "a storey's wall stands in from the eave under it")
    -- Playtest (2026-12-02): the box's rows behind the square are a low base.
    eq(m4.baseBack, 0, "the Bell Tower's base reaches the back of its box")
    eq(m4.baseTop, VH.BASE - 1, "and stands BASE high")
    local s, t4 = measure(sprout), measure(top4)
    eq(s.zmin + s.zmax, -1, "the Sprout Tower's storeys are centred on Violet's top edge")
    eq(t4.zmin + t4.zmax, 2 * 56 - 1, "its top on Violet Outskirts' bottom edge")
    eq(t4.ymax, 32 + 7 * 8 - 1, "the top part stands on the storeys")
  end
  -- Playtest (2026-11-18): the Dance Theatre's gable roof, not its front
  -- pushed back: the ridge in the middle, the eaves low at the sides, the
  -- open back corners left as ground, the door set in.
  local open = { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 5, 0 }, { 6, 0 }, { 7, 0 }, { 0, 1 }, { 7, 1 },
    { 0, 6 }, { 7, 6 }, { 0, 7 }, { 7, 7 } }
  local gs, gc = VH.gable(8, 8, 6, { { 3, 2 } }, open, 24)
  check(#gc <= VH.MAX_CELLS, "the theatre's gable fits (" .. #gc .. ")")
  local topAt, backCorner, doorSet = {}, false, true
  for _, c in ipairs(gc) do
    if not c.remove then
      topAt[c.x] = math.max(topAt[c.x] or 0, c.y)
      if c.x < 8 and c.z == 16 then backCorner = true end
      if c.x == 30 and c.y == 6 and c.z == 63 then doorSet = false end
    end
  end
  eq(topAt[31], 16 + 24, "the ridge stands 24 over the 16 px facade")
  check(topAt[1] and topAt[1] < topAt[16] and topAt[16] < topAt[31], "the roof falls from the ridge to the eaves")
  check(not backCorner, "an open back corner stays ground")
  check(doorSet, "the door is set in from the front")
  check(gs[1].z <= VH.SURFACE_Z_MAX, "the gable's surface z is one the API takes")
  local gableModel = VH.model({ tiles = { { 1, 1 }, { 1, 1 } }, roofRows = 1, gable = 4, tower = 1, open = {} }, 1,
    function() return 5 end)
  check(gableModel and #gableModel.voxelEdits > 0, "a drawing with `gable` builds a gable model")
  -- The drawings are the ROM's and are found in a cache (phase 38, M5):
  -- checked when POKEPORT_POLISHED_CACHE names one, and only with the 3D
  -- on: the hand-made buildings are 3.2.3's (docs/dev/voxel-off.md).
  local shipped = dofile("cart/runtime/compat/Voxel.lua").ENABLED
  local dir = shipped and os.getenv("POKEPORT_POLISHED_CACHE")
  local tf = dir and io.open(dir .. "/data/generated/tilesets.lua")
  if tf then
    tf:close()
    local HouseScan = dofile("cart/runtime/voxel/HouseScan.lua")
    local function loader2(name) return dofile("cart/runtime/voxel/" .. name:match("([^%.]+)$") .. ".lua") end
    local big = dofile("cart/runtime/voxel/big.lua")
    local houses = HouseScan.build({ tilesets = dofile(dir .. "/data/generated/tilesets.lua"),
      maps = dofile(dir .. "/data/generated/maps.lua") }, dofile("cart/runtime/compat/VoxelShapes.lua"), loader2, big)
    local towers, drawings = 0, 0
    for _, list in pairs(houses) do
      for _, d in pairs(list) do
        drawings = drawings + 1
        if d.tower then towers = towers + 1 end
      end
    end
    -- (a building with `changed` is found twice: as drawn and as its map
    -- script redraws it)
    local wantTowers = #big
    for _, b7 in ipairs(big) do if b7.changed then wantTowers = wantTowers + 1 end end
    eq(towers, wantTowers, "every big building of the hand table is found")
    -- Playtest (2026-12-02): Route 10's Power Plant (a roof over a front
    -- of windows) was skipped because the cliffs beside it, taken as its
    -- edges, have ground on top; it lay flat between them and no audit
    -- said so.  Every box with a roof over a facade is a house or a big
    -- building.
    local lostNames = {}
    for _, l in ipairs(HouseScan.lost) do
      lostNames[#lostNames + 1] = ("%s %d,%d %dx%d"):format(l.map, l.box[1], l.box[2], l.box[3], l.box[4])
    end
    eq(#HouseScan.lost, 0, "no building is left without a model (" .. table.concat(lostNames, "; ") .. ")")
    -- Playtest (2026-12-03): Route 12's gate (its roof on a map of another
    -- tileset), the Safari Zone's gate and Oak's lab (their roofs unpinned)
    -- lay flat, and the photo audits passed them from far-off shots.  A
    -- wall-tile group on an outdoor map that no house takes in is either
    -- listed with a reason in tools/voxel_facades_allow.txt or a bug.
    local allowed = {}
    for line in io.lines("tools/voxel_facades_allow.txt") do
      local key = line:match("^([^#\t][^\t]*)\t")
      if key then allowed[key] = true end
    end
    local loose = {}
    for _, o in ipairs(HouseScan.orphans) do
      local key = ("%s %d,%d %dx%d"):format(o.map, o.box[1], o.box[2], o.box[3], o.box[4])
      if not allowed[key] then loose[#loose + 1] = key end
    end
    eq(#loose, 0, "every building front is in a house or allowed (" .. table.concat(loose, "; ") .. ")")
    -- Playtest (2026-12-03): Valencia Island's houses stood as Gmarc's
    -- fallback boxes; its shape file pinned no wall, so the check above had
    -- nothing to count.  A front door into a roofed map with no house over
    -- it is either listed in tools/voxel_doors_allow.txt or a bug.
    local doorsOk = {}
    for line in io.lines("tools/voxel_doors_allow.txt") do
      local key = line:match("^([^#\t][^\t]*)\t")
      if key then doorsOk[key] = true end
    end
    local bare = {}
    for _, d in ipairs(HouseScan.doorless) do
      local key = ("%s %d,%d"):format(d.map, d.x, d.y)
      if not doorsOk[key] then bare[#bare + 1] = key .. " -> " .. d.dest end
    end
    eq(#bare, 0, "every front door has a house over it or is allowed (" .. table.concat(bare, "; ") .. ")")
    local valencia = 0
    for _, d in pairs(houses.TILESET_VALENCIA_ISLAND or {}) do
      if d.map == "VALENCIA_ISLAND" and not d.sign then valencia = valencia + 1 end
    end
    eq(valencia, 4, "Valencia Island's gym, lab and two house drawings are houses of the scan")
    -- Playtest (2026-12-07): Azalea's Charcoal Kiln, its chimney ($18c) on
    -- the roof unpinned, was cut into a 6-wide house and a tower.
    local kiln = false
    for _, d in pairs(houses.TILESET_JOHTO_OVERCAST or {}) do
      if d.map == "AZALEA_TOWN" and d.box and d.box[3] - d.box[1] + 1 == 8 and d.box[2] == 24 then kiln = true end
    end
    check(kiln, "the Charcoal Kiln is one house 8 tiles wide, its chimney on the roof")
    local plant = false
    for _, d in pairs(houses.TILESET_KANTO or {}) do
      if d.map == "ROUTE_10_NORTH" and d.box and d.box[3] - d.box[1] + 1 == 20 then plant = true end
    end
    check(plant, "the Power Plant is a house 20 tiles wide, without the cliffs beside it")
    check(drawings > 100, "the scan finds the houses (" .. drawings .. ")")
    check(HouseScan.encode(houses):find("^%-%- Generated by voxel/HouseScan.lua") ~= nil, "and writes them as a module")
    -- Playtest (2026-11-16): what Convert hands VoxelShapes is the list
    -- form; the scan's own table (keyed by drawing) gave no house a model.
    local listed = HouseScan.list(houses)
    local firstList = listed.TILESET_JOHTO_TRADITIONAL or {}
    check(#firstList > 0 and firstList[1].tiles and (firstList[1].roofRows or firstList[1].sign),
      "the list form is the drawings in order, with their tiles and roof rows")
    -- Playtest (2026-12-01): Kanto's Mart and Center (their Poke Ball roof
    -- starts on $62) are houses of their own, eight tiles wide, also where
    -- one is drawn right against a house (Vermilion's Center, Cerulean's).
    local domes, wide = 0, 0
    for _, d in ipairs(listed.TILESET_KANTO or {}) do
      local first = d.tiles and d.tiles[1] and d.tiles[1][1]
      if first and math.floor(first / 256) == 0x62 then
        domes = domes + 1
        if #d.tiles[1] ~= 8 then wide = wide + 1 end
      end
    end
    check(domes >= 2, "Kanto's Mart and Center are found as houses (" .. domes .. ")")
    eq(wide, 0, "each of them alone, eight tiles wide")
    -- Playtest (2026-12-01): Saffron's south row (the plain flat-roofed
    -- house, 8x8) was dropped as a piece of the north row's 24-tile unit;
    -- the gates drawn over two maps (roof on the town, front on the route).
    local plain, splits = 0, {}
    for _, d in ipairs(listed.TILESET_KANTO or {}) do
      local first = d.tiles and d.tiles[1] and d.tiles[1][1]
      if first and math.floor(first / 256) == 0x0c and #d.tiles[1] == 8 and not d.top then plain = plain + 1 end
      if d.top then splits[d.map] = d end
    end
    check(plain >= 1, "Kanto's flat-roofed house is a house of its own")
    for _, id in ipairs({ "ROUTE_6", "ROUTE_1", "ROUTE_19", "SAFFRON_CITY" }) do
      local d = splits[id]
      check(d ~= nil, id .. "'s gate over the seam is found")
      if d then
        eq(#d.tiles, 4, id .. ": its front is four rows on its own map")
        eq(#d.top, 4, id .. ": its roof four rows on the map to the north")
        check(d.roofMap and d.roofAt and d.roofAt[3] == #d.tiles[1] and d.roofAt[4] == 4,
          id .. ": with where the roof lies there")
        check(d.doors and #d.doors == 1, id .. ": and one door")
      end
    end
    local r6 = splits.ROUTE_6
    if r6 then
      eq(r6.roofMap, "SAFFRON_CITY", "Route 6's gate has its roof on Saffron City")
      -- the model: the whole house, set back over the seam by the roof
      local n = 0
      local model = VH.model(r6, 1, function() n = n + 1 return n end)
      check(model and model.id == "gleaming_split_1" and model.map == "ROUTE_6", "its model is tied to Route 6")
      eq(model and #model.tiles, 4, "matched by its front rows")
      eq(model and #model.topRows, 4, "the roof rows composited above")
      local minZ, maxZ = math.huge, -math.huge
      for _, e in ipairs(model and model.voxelEdits or {}) do
        if e.z < minZ then minZ = e.z end
        if e.z > maxZ then maxZ = e.z end
      end
      check(minZ < 0 and minZ >= -32, "the house reaches back over the seam (" .. minZ .. ")")
      check(maxZ <= 31, "its front on the front's last row (" .. maxZ .. ")")
      local Split = dofile("cart/runtime/compat/VoxelSplit.lua")
      Split.read(listed)
      local at = r6.roofAt
      check(Split.covered("SAFFRON_CITY", at[1], at[2]), "the roof's tiles on Saffron lie flat under it")
      check(Split.covered("SAFFRON_CITY", at[1] + at[3] - 1, at[2] + at[4] - 1), "to their last corner")
      check(not Split.covered("SAFFRON_CITY", at[1] - 1, at[2]), "and no tile beside them")
      check(not Split.covered("ROUTE_6", at[1], at[2]), "nor on another map")
    end
    -- Playtest (2026-12-03): Route 12's gate, its roof on Route 12 North
    -- (Kanto's sheet) over its front on Route 12 South (the Indigo sheet,
    -- `sharesSheet`), is one house.
    local gate12 = false
    for _, d in ipairs(listed.TILESET_INDIGO_PLATEAU or {}) do
      if d.map == "ROUTE_12_SOUTH" and d.roofMap == "ROUTE_12_NORTH" then gate12 = true end
    end
    check(gate12, "Route 12's gate is built over the seam of two tilesets")
    -- Playtest (2026-12-01): Fuchsia's east gate, four tiles on the city and
    -- eight on Route 15 (another tileset): one house, each map its part.
    local function seamOf(tileset, id)
      for _, d in ipairs(listed[tileset] or {}) do
        if d.full and d.map == id then return d end
      end
    end
    -- Playtest (2026-12-01): Kanto's two-storey houses (Fuchsia's pink
    -- ones, Saffron's rows) were cut on the band between the storeys.
    local storeys, halves = 0, 0
    for _, d in pairs(houses.TILESET_KANTO or {}) do
      if d.rows and #d.rows == 6 and #d.rows[1] == 8 and d.roofRows == 2 and d.doors and #d.doors == 1 then
        storeys = storeys + 1
      end
      if d.rows and #d.rows == 3 and #d.rows[1] == 8 and d.doors and #d.doors == 0 then halves = halves + 1 end
    end
    check(storeys >= 1, "Kanto's two-storey houses are one drawing, door and all (" .. storeys .. ")")
    eq(halves, 0, "none is left as an upper storey alone")
    local seamL = seamOf("TILESET_KANTO", "FUCHSIA_CITY")
    local seamR
    for tileset in pairs(listed) do seamR = seamR or seamOf(tileset, "ROUTE_15") end
    check(seamL ~= nil and seamR ~= nil, "Fuchsia's east gate is found over the seam, on both maps")
    if seamL and seamR then
      eq(#seamL.full[1], 12, "the whole gate is twelve tiles wide")
      eq(seamL.part[1], 0, "Fuchsia has its first columns")
      eq(seamL.part[2], 4, "four of them")
      eq(seamR.part[1], 4, "Route 15 the rest")
      eq(seamR.part[2], 8, "eight")
      local nl, nr = 0, 0
      local leftPart = VH.model(seamL, 1, function() nl = nl + 1 return nl end)
      local rightPart = VH.model(seamR, 2, function() nr = nr + 1 return nr end)
      check(leftPart and leftPart.map == "FUCHSIA_CITY" and rightPart and rightPart.map == "ROUTE_15",
        "each part tied to its map")
      eq(leftPart and #leftPart.tiles[1], 4, "the leftPart part matched by its own four columns")
      local whole = select(2, VH.shape(12, #seamL.full, seamL.roofRows, seamL.doors))
      eq((leftPart and #leftPart.voxelEdits or 0) + (rightPart and #rightPart.voxelEdits or 0), #whole,
        "the two parts are the whole house's voxels, none twice")
      local inside = true
      for _, e in ipairs(leftPart and leftPart.voxelEdits or {}) do
        if e.i < 0 or e.i >= 32 * #seamL.full * 8 then inside = false end
      end
      for _, e in ipairs(rightPart and rightPart.voxelEdits or {}) do
        if e.i < 0 or e.i >= 64 * #seamR.full * 8 then inside = false end
      end
      check(inside, "each wearing pixels of its own drawing")
    end
  else
    print("  (no POKEPORT_POLISHED_CACHE, or the 3D off: the house scan is not checked)")
  end
  -- Playtest (2026-12-01): the shapes behind those, with no cache.
  local kanto = dofile("cart/runtime/voxel/kanto.lua")
  local function has(list, tile)
    for _, pinned in ipairs(list or {}) do if pinned == tile then return true end end
    return false
  end
  for _, roofTile in ipairs({ 0x62, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x72, 0x73 }) do
    check(has(kanto.pins.roof, roofTile), ("Kanto's Poke Ball roof tile $%02x is a roof"):format(roofTile))
  end
  check(has(kanto.houseStarts, 0x62), "and its left corner starts a house")
  check(has(kanto.houseStarts, 0x0c) and has(kanto.houseStarts, 0x31), "so do the flat roof's and the gym roof's")
  check(has(kanto.pins.ground, 0x09), "Kanto's gap in a ledge is ground, not Gmarc's ledge")
  local gate = dofile("cart/runtime/voxel/gate.lua")
  check(has(gate.pins.ground, 0x78), "the gates' carpet edge is ground, not Gmarc's counter")
  check(not has(gate.pins.ground, 0x18), "and the gold bench beside it keeps its counter")
end

-- ------------------------------------------------- the 3 key (playtest)

do
  local tiltLevel
  package.loaded["src.render.Tilt"] = { setLevel = function(level) tiltLevel = level end }
  local level, allowed = 0, true
  local Pipelines = {
    get = function(id) return id == "voxel" and {} or nil end,
    canToggle = function() return allowed end,
    level = function() return level end,
    setLevel = function(_, l) level = l end,
    syncOptions = function(options) options.pipelines = { voxel = level } end,
  }
  local Input = { hotkeyKey = function(key) return key end }
  local engineKeys = {}
  local Game2 = { hotkey = function(_, key) engineKeys[#engineKeys + 1] = key return true end }
  local next = function(l) return ({ [0] = 2, [2] = 3, [3] = 0 })[l] or 0 end
  check(Voxel.wrapHotkey(Game2, Pipelines, Input, next), "Game2.hotkey wrapped")
  check(not Voxel.wrapHotkey(Game2, Pipelines, Input, next), "only once")
  local persisted = 0
  local game2 = { options = { tilt = 2, gbcfx = 1 }, save = {},
    pipelineGate = function() return "world", "world" end,
    persistOptions = function() persisted = persisted + 1 end }
  check(Game2.hotkey(game2, "3"), "3 is taken")
  eq(level, 2, "3 steps the mod's ladder")
  eq(game2.options.tilt, 0, "TILT held off")
  eq(game2.options.gbcfx, 0, "GBC FX held off")
  eq(tiltLevel, 0, "the tilt pass is set off")
  eq(game2.save.options, game2.options, "the save carries the options")
  eq(persisted, 1, "the options are written")
  eq(#engineKeys, 0, "the engine never saw it")
  Game2.hotkey(game2, "3")
  eq(level, 3, "the next rung")
  allowed = false
  Game2.hotkey(game2, "3")
  eq(level, 3, "a refused gate leaves the ladder")
  eq(engineKeys[1], "3", "and 3 is the engine's TILT again")
  Game2.hotkey(game2, "2")
  eq(engineKeys[2], "2", "other keys stay the engine's")
  package.loaded["src.render.Tilt"] = nil
end

-- ---------------------------------------------------------------- playtest: Gmarc's per-tile classes
-- (runtime/voxel/inherit.lua): a Polished tile drawn like one he pinned
-- takes his class and his tile-keyed settings, translated to the record's ids.
do
  local inheritT = { TILESET_I = {
    { from = "TILESET_C", tiles = { [0x20] = 0x4c, [0x21] = 0x05, [0x22] = 0x2b, [0x23] = 0x14 } },
    { from = "TILESET_D", tiles = { [0x24] = 0x01 } },
  } }
  local VSI = dofile("cart/runtime/compat/VoxelShapes.lua")
  local loaderI = function(name)
    if name:match("inherit$") then return inheritT end
    error("no " .. name)
  end
  -- ids: 0x21 -> 0, 0x20 -> 1, 0x20 flipped -> 2, 0x22 -> 3, 0x23 -> 4, 0x24 -> 5, 0x30 -> 6
  local recI = { sources = { 0x21, 0x20, 0x20, 0x22, 0x23, 0x24, 0x30 } }
  local his = {
    TILESET_C = { ledge = { 0x4c }, ground = { 0x05, 0x99 }, johto_cliff = { 0x2b }, water = { 0x14 },
      terrain_edges = { tiles = { 0x2b, 0x4c }, ledgeTiles = { 0x4c }, capTiles = {}, topTile = 0x4c,
        shoreClass = "johto_shore", shoreHeight = 1, lipHeight = 2 },
      when_below = { [0x2b] = { { class = "johto_shore", below = { 0x14, 0x77 } } } },
      prop_ground = { [0x4c] = 0x05 }, heights = { ledge = 3 }, border_blocks = { X = 1 } },
    TILESET_D = { counter = { 0x01 }, terrain_edges = { tiles = { 0x01 }, ledgeTiles = {}, capTiles = {},
      topTile = 0x01, shoreClass = "x", shoreHeight = 1, lipHeight = 2 } },
  }
  local profileClasses = { johto_cliff = { base = "wall", height = 16, art = "flat" },
    johto_shore = { base = "ledge", height = 1, art = "top" } }
  local e, classes = VSI.inherited("TILESET_I", recI, function(c) return his[c] end, loaderI, nil,
    function(n) return profileClasses[n] end)
  eq(table.concat(e.ledge, ","), "1,2", "the lip, both flips")
  eq(table.concat(e.ground, ","), "0", "the grass; his tile with no Polished twin is left out")
  eq(table.concat(e.gleaming_johto_cliff, ","), "3", "his profile's own class under the cart's name")
  eq(classes.gleaming_johto_cliff.height, 16, "and its definition copied from the mod")
  eq(table.concat(e.counter, ","), "5", "the second paired tileset's classes too")
  eq(e.terrain_edges.topTile, 1, "terrain_edges: the top tile translated")
  eq(table.concat(e.terrain_edges.tiles, ","), "1,2,3", "terrain_edges: its tiles")
  eq(e.terrain_edges.shoreClass, "gleaming_johto_shore", "terrain_edges: the shore class renamed")
  eq(e.when_below[3][1].class, "gleaming_johto_shore", "when_below: keyed by the record's id")
  eq(table.concat(e.when_below[3][1].below, ","), "4", "when_below: the neighbours translated")
  eq(e.prop_ground[1], 0, "prop_ground translated")
  eq(e.heights.ledge, 3, "heights kept")
  check(e.border_blocks == nil, "his block numbers are not taken")
  local own = VSI.inherited("TILESET_I", recI, function(c) return his[c] end, loaderI, { [0x21] = true })
  check(own.ground == nil, "a tile the cart pins keeps the cart's class")
  local mI = VSI.merge(e, { ledge = { 6 }, counter = { 5 }, heights = { roof = 32 } })
  eq(table.concat(mI.ledge, ","), "1,2,6", "merge: both lists")
  eq(table.concat(mI.counter, ","), "5", "merge: the cart's pin once")
  eq(mI.heights.ledge, 3, "merge: his height")
  eq(mI.heights.roof, 32, "merge: and the cart's")
  local m2 = VSI.merge({ ground = { 0, 1 } }, { wall = { 1 } })
  eq(table.concat(m2.ground, ","), "0", "merge: an id the cart pins leaves his class")
  local setI = VSI.sourcesFor("TILESET_I", loaderI)
  check(setI and setI[0x20] and setI[0x24] and not setI[0x30], "inherited tiles are numbered first")
  eq(next((VSI.inherited("TILESET_Z", recI, function(c) return his[c] end, loaderI))), nil, "no pairing: nothing")
  local stairs = VSI.inherited("TILESET_I", recI, function(c)
    return c == "TILESET_C" and { stair_down_n = { 0x14 }, water = { 0x2b } } or nil
  end, loaderI)
  check(stairs.stair_down_n ~= nil and stairs.water ~= nil, "his stair pins are kept (VoxelStairs answers floor level)")
  -- Voxel.spec: an inherited-only tileset gets an entry, the classes are declared.
  local fake = setmetatable({ load = function() return nil end, models = function() return nil, 0 end },
    { __index = VSI })
  local specI = Voxel.spec({ TILESET_I = { id = "GLEAMING_I", base = "TILESET_I", sources = recI.sources } },
    fake, nil, function(c) return his[c] end, function(n) return profileClasses[n] end)
  check(specI.tilesets.GLEAMING_I and specI.tilesets.GLEAMING_I.ledge, "spec: the inherited entry")
  check(specI.classes.gleaming_johto_cliff ~= nil, "spec: his class declared")
end

-- Playtest: the cart's own props (runtime/voxel/props.lua, VoxelProps).
do
  local VP = dofile("cart/runtime/compat/VoxelProps.lua")
  local M = VP.MIRRORED
  local desk = { id = "d", kind = "desk", standRows = 1, topRows = 2, frontRows = 1, height = 8, floor = { 0x10 },
    tiles = { { 0x10, 0x64 }, { 0x60, M + 0x60 }, { 0x70, 0x71 }, { 0x80, 0x81 } } }
  local deskIds = { [0x10] = 1, [0x64] = 2, [0x60] = 3, [0x70] = 5, [0x71] = 6, [0x80] = 7, [0x81] = 8 }
  local function number(source, flip)
    if flip then return source == 0x60 and 4 or nil end
    return deskIds[source]
  end
  local dm = VP.model(desk, number)
  check(m ~= nil, "a desk builds")
  eq(dm and dm.id, "gleaming_prop_d", "under the cart's prefix")
  eq(dm and table.concat(dm.tiles[2], ","), "3,4", "a mirrored tile takes the record's X-flipped id")
  local maxZ, minZ, onFloor, mirroredOk = -1, 99, false, false
  for _, c in ipairs(dm and dm.voxelEdits or {}) do
    if c.z > maxZ then maxZ = c.z end
    if c.z < minZ then minZ = c.z end
    local sx, sy = c.i % 16, math.floor(c.i / 16)
    if sy < 8 and sx < 8 then onFloor = true end
    -- the top's voxel over the mirrored tile's left column wears that
    -- column: the atlas holds the X-flipped id mirrored (VoxelAtlas)
    if c.y == 7 and c.x == 8 and c.z == 16 then mirroredOk = (sx == 8 and sy == 8) end
  end
  eq(minZ, 16, "the body stands on the blocked rows only")
  eq(maxZ, 31, "and reaches the front")
  check(not onFloor, "nothing is coloured by the floor tile")
  check(mirroredOk, "a mirrored tile's voxel takes its own pixel, the atlas mirrors it")
  check(VP.model(desk, function() return nil end) == nil, "a tile the record lacks: no model")
  -- Playtest (2026-11-18): the PokeCom Center office's computer desks.
  -- `frontOut`: the front row's cells (where the admin sits) stay floor;
  -- `backFill`: the partition behind is a low box with the stripe's top.
  local od = VP.model({ id = "o", kind = "desk", standRows = 1, topRows = 1, frontRows = 1, height = 8,
    standDepth = 5, floor = { 0x34 }, frontOut = true, backFill = 8,
    tiles = { { 0x49, 0x34 }, { 0x28, 0x2a }, { 0x38, 0x3a } } }, function() return 9 end)
  local oMaxZ, monitorUp, backTop, backOnStripe = -1, false, -1, true
  for _, c in ipairs(od and od.voxelEdits or {}) do
    local sx, sy = c.i % 16, math.floor(c.i / 16)
    if c.z > oMaxZ then oMaxZ = c.z end
    if c.y >= 8 and sx < 8 and sy < 8 and c.z >= 8 then monitorUp = true end
    if c.z < 8 then
      backTop = math.max(backTop, c.y)
      if sx < 8 or sy >= 8 then backOnStripe = false end
    end
  end
  eq(oMaxZ, 15, "frontOut: the desk ends at the blocked cells")
  check(monitorUp, "the monitor stands up from the desk's back edge")
  eq(backTop, 7, "backFill: the partition is a counter-high box")
  check(backOnStripe, "and wears the stripe's pixels, under the monitor too")
  check(VP.model({ id = "x", kind = "sofa", tiles = { { 0x10 } } }, number) == nil, "an unknown kind: no model")
  local tree = VP.model({ id = "t", kind = "tree", radius = 13, trunk = 6, art = { 15.5, 13, 9 },
    tiles = { { 1, 1, 1, 1 }, { 1, 1, 1, 1 }, { 1, 1, 1, 1 }, { 1, 1, 1, 1 } } }, function() return 9 end)
  check(tree and tree.border == true and #tree.voxelEdits > 0, "a tree builds, placed on the border too")
  local inside = true
  for _, c in ipairs(tree and tree.voxelEdits or {}) do
    local sx, sy = c.i % 32, math.floor(c.i / 32)
    if c.y > 8 and ((sx - 15.5) ^ 2 + (sy - 13) ^ 2) > 10.5 ^ 2 then inside = false end
  end
  check(inside, "the canopy takes pixels inside the drawn disc only")
  -- Playtest (2026-12-01): a potted palm (the hotels'): a round pot wearing
  -- the drawn one, a thin stem, fronds out and down; a tree in a pot (the
  -- gates'); the stations' flower beds, low boxes.
  do
    local palm = VP.model({ id = "p", kind = "palm", z = 22, pot = 11, potRadius = 5, stem = 20, radius = 8,
      art = { 7.5, 7.5, 6 }, stemTexel = { 7, 18 }, tiles = { { 1, 2 }, { 3, 4 }, { 5, 6 }, { 7, 8 } } },
      function(source) return source end)
    check(palm and palm.id == "gleaming_prop_p" and palm.border == true, "a palm is a model")
    local potW, stemW, top, low, outside = 0, 0, 0, 99, 0
    for _, e in ipairs(palm and palm.voxelEdits or {}) do
      if e.y == 0 and e.z == 22 then potW = potW + 1 end
      if e.y == 13 then stemW = stemW + 1 end
      if e.y > top then top = e.y end
      if e.y > 11 and e.y < low and (e.x < 4 or e.x > 11) then low = e.y end
      if e.x < 0 or e.x > 15 or e.i < 0 or e.i >= 16 * 32 then outside = outside + 1 end
      if e.y == 0 and e.z == 22 and e.i ~= 31 * 16 + e.x then outside = outside + 1 end
    end
    check(potW >= 9 and potW <= 11, "its pot is round, about ten voxels across (" .. potW .. ")")
    eq(stemW, 4, "its stem two voxels thick")
    check(top >= 20 and top <= 23, "its fronds rise a little over the stem (" .. top .. ")")
    check(low < 18, "and droop at their tips (" .. low .. ")")
    eq(outside, 0, "every voxel inside the drawing, the pot wearing its own pixels")
    local potted = VP.model({ id = "g", kind = "tree", radius = 8, trunk = 12, top = 30, z = 15.5, pot = 6,
      potHeight = 11, trunkHalf = 1, tiles = { { 1, 2 }, { 3, 4 }, { 5, 6 }, { 7, 8 } } },
      function(source) return source end)
    local wide = 0
    for _, e in ipairs(potted and potted.voxelEdits or {}) do
      if e.y == 5 and e.z == 15 then wide = wide + 1 end
    end
    check(wide >= 11, "a tree's pot is a cylinder under its crown (" .. wide .. ")")
    local props = dofile("cart/runtime/voxel/props.lua")
    local function prop(tileset, id)
      for _, own in ipairs(props[tileset] or {}) do if own.id == id then return own end end
    end
    for _, id in ipairs({ "hotel_palm", "hotel_palm_dark", "hotel_palm_corner" }) do
      check(prop("TILESET_HOTEL", id) and prop("TILESET_HOTEL", id).kind == "palm", id .. " is a palm")
    end
    local gp = prop("TILESET_GATE", "gate_plant")
    check(gp and gp.kind == "tree" and gp.pot ~= nil, "the gates' potted tree is a tree in a pot")
    eq(gp and gp.tiles[4][2], VP.MIRRORED + 0x7b, "its pot's last tile drawn mirrored")
    local mp = prop("TILESET_MUSEUM", "museum_plant")
    check(mp and mp.kind == "tree" and mp.pot ~= nil, "so is the museum tileset's (Celadon University)")
    eq(mp and mp.tiles[4][2], VP.MIRRORED + 0x1e, "its pot's last tile drawn mirrored too")
    for _, id in ipairs({ "kanto_palm", "kanto_palm_checked" }) do
      check(prop("TILESET_KANTO_HOUSE", id) and prop("TILESET_KANTO_HOUSE", id).kind == "palm",
        id .. " is a palm with fronds")
    end
    -- Celadon Mansion's roof: the building's front and the sky lie flat,
    -- the railing is a low parapet, the penthouse a building by hand.
    local mansion = dofile("cart/runtime/voxel/celadon_mansion.lua")
    local function pinned(class, tile)
      for _, own in ipairs(mansion.pins[class] or {}) do if own == tile then return true end end
      return false
    end
    for _, tile in ipairs({ 0x02, 0x5d, 0x70, 0x71, 0x72 }) do
      check(pinned("ground", tile), ("Celadon Mansion's $%02x lies flat"):format(tile))
    end
    check(pinned("gleaming_parapet", 0x69) and mansion.classes.gleaming_parapet.height == 8,
      "its roof's railing is a low parapet")
    check(pinned("stair_down_e", 0x10), "and the stairwell keeps its stairs")
    local penthouse
    for _, tower in ipairs(dofile("cart/runtime/voxel/big.lua")) do
      if tower.map == "CELADON_MANSION_ROOF" then penthouse = tower end
    end
    check(penthouse and penthouse.roofRows == 3 and penthouse.depth == 6, "the roof's penthouse is a big building")
    local Edges = dofile("cart/runtime/compat/VoxelEdges.lua")
    local flatEdge = {}
    for _, id in ipairs(Edges.MAPS) do flatEdge[id] = true end
    check(flatEdge.CELADON_MANSION_1F and flatEdge.CELADON_MANSION_3F, "the mansion's floors are flat past their walls")
    -- Playtest (2026-12-02): Cerulean's and Celadon's fountain stood as two
    -- flat discs and the benches beside it lay on the ground.
    local fountain = prop("TILESET_KANTO", "kanto_fountain")
    check(fountain and fountain.kind == "tiered", "the Kanto fountain is a round fountain")
    local fm = fountain and VP.model(fountain, function(name) return type(name) == "string" and 1 or nil end)
    local fTop, fWater, fRim = 0, nil, nil
    for _, e in ipairs(fm and fm.voxelEdits or {}) do
      if e.y > fTop then fTop = e.y end
      if e.x == 6 and e.z == 8 then fWater = math.max(fWater or 0, e.y) end
      if e.x == 2 and e.z == 8 then fRim = math.max(fRim or 0, e.y) end
    end
    eq(fRim, fountain and fountain.rim, "its basin's wall stands rim high")
    eq(fWater, fountain and fountain.water, "the water lower inside it")
    check(fTop >= fountain.bowlY + fountain.jet, "the jet rises over the bowl (" .. fTop .. ")")
    local bench = prop("TILESET_KANTO", "kanto_bench")
    check(bench and bench.kind == "desk" and bench.height == 7 and bench.legSpans ~= nil,
      "the park bench is a seat on legs")
    -- (gpicart 2026-12-07: the Battle Tower lobby's cushions lay flat.)
    -- A low pad people stand on, whose every texel is in its 16 px grid
    -- (one out of it and the mod refuses all of the cart's shapes).
    local cushion = prop("TILESET_BATTLE_TOWER_INSIDE", "tower_cushion")
    local cm = cushion and VP.model(cushion, function(id) return type(id) == "number" and id or nil end)
    local cTop, cMaxI = 0, 0
    for _, e in ipairs(cm and cm.voxelEdits or {}) do
      cTop, cMaxI = math.max(cTop, e.y), math.max(cMaxI, e.i)
    end
    check(cm ~= nil and cm.support == cushion.support and cTop + 1 == cushion.support,
      "the tower's cushion is a pad people stand on (" .. cTop .. ")")
    check(cMaxI < 16 * 16, "the cushion's texels are all in its grid")
    local sack = prop("TILESET_JOHTO_OVERCAST", "charcoal_sack")
    check(sack and sack.kind == "tree" and sack.trunk == 0 and sack.ground == 0x04,
      "the kiln's charcoal sacks are round lumps on the path")
    -- (gpicart 2026-12-07: Magnet Tunnel's machines lay flat.)
    local console, drill = prop("TILESET_TUNNEL", "tunnel_console"), prop("TILESET_TUNNEL", "tunnel_drill")
    check(console and console.kind == "cabinet" and #console.tiles == 4 and #console.tiles[1] == 4,
      "Magnet Tunnel's console stands as a 4x4 machine (its shadow row stays floor)")
    check(drill and drill.kind == "cabinet" and #drill.tiles == 4, "Magnet Tunnel's drill stands as a machine")
    for _, id in ipairs({ "station_bed_tall", "station_bed_mid", "station_bed" }) do
      local bed = prop("TILESET_MAGNET_TRAIN", id)
      check(bed and bed.kind == "cabinet" and bed.height == 8, id .. " is a low box")
      eq(bed and bed.topRows, bed and #bed.tiles - 1, id .. ": the bed on its top, its last row the front")
    end
  end
  local fr = VP.model({ id = "f", kind = "front", depth = 4, tiles = { { 1 }, { 1 } } }, function() return 9 end)
  local frontOk = fr ~= nil
  for _, c in ipairs(fr and fr.voxelEdits or {}) do
    -- the drawing's top row is the highest, its bottom row on the floor
    if c.z < 12 or c.y ~= 15 - math.floor(c.i / 8) then frontOk = false end
  end
  check(frontOk and #fr.voxelEdits == 8 * 16 * 4, "a front prop stands face-on at the front of its cells")
  -- Playtest (2026-11-25): the switch room's wall switch, on a wall taller
  -- than its drawing (`height`), its top one pixel (`topTexel`); the
  -- double door alone (`wallCols = 0`), `depth` voxels thin at the back.
  local sw = VP.model({ id = "s", kind = "wallpicture", height = 32, topTexel = { 1, 2 },
    tiles = { { 1, 1, 2, 2 }, { 1, 1, 1, 1 } } }, function() return 9 end)
  local swTall, swTop, swPic = 0, true, true
  for _, c in ipairs(sw and sw.voxelEdits or {}) do
    if c.y > swTall then swTall = c.y end
    if c.y == 31 and c.z < 15 and c.i ~= 2 * 32 + 1 then swTop = false end
    -- the picture's pixels (the top tile row of columns 16-31) only on the
    -- front of the bottom copy
    if c.x >= 16 and (c.i % 32) >= 16 and math.floor(c.i / 32) < 8 and (c.z ~= 15 or c.y >= 16) then swPic = false end
  end
  check(sw ~= nil and swTall == 31 and swTop and swPic,
    "a tall wall picture: 32 high, a plain top, the picture on the bottom copy's front only")
  local dr = VP.model({ id = "d", kind = "door", wallCols = 0, inset = 2, frame = 2, depth = 4,
    tiles = { { 1, 2 }, { 3, 3 } } }, function() return 9 end)
  local drOk = dr ~= nil and #dr.voxelEdits > 0
  for _, c in ipairs(dr and dr.voxelEdits or {}) do
    if c.z < 0 or c.z > 3 or c.i ~= c.i then drOk = false end
  end
  check(drOk and dr.surfaces[1].z == 3, "a thin door alone stands 4 voxels deep at the back of its cells")
  -- Playtest (2026-11-18): a prop's `ground` is the floor the mod lays
  -- under it (Ecruteak's south torii on the grass).
  local fg = VP.model({ id = "g", kind = "front", depth = 4, ground = 0x02, tiles = { { 1 }, { 1 } } },
    function(src) return src == 0x02 and 7 or 9 end)
  eq(fg and fg.groundTile, 7, "a prop's ground takes the record's id of its tile")
  eq(fr and fr.groundTile, nil, "without one, the mod's vote")
  -- VoxelShapes: props are numbered first and come first among the models.
  local VSP = dofile("cart/runtime/compat/VoxelShapes.lua")
  local loaderP = function(name)
    if name:match("props$") then return { TILESET_P = { desk } } end
    error("no " .. name)
  end
  local recP = { sources = { 0x00, 0x10, 0x64, 0x60, 0x60, 0x70, 0x71, 0x80, 0x81 },
    tileAttrs = { {}, {}, {}, {}, { xFlip = true }, {}, {}, {}, {} } }
  local gotP = VSP.models("TILESET_P", recP, function() return nil end, loaderP)
  eq(gotP and gotP[1] and gotP[1].id, "gleaming_prop_d", "the prop is a model of its tileset")
  local setP = VSP.sourcesFor("TILESET_P", loaderP)
  check(setP and setP[0x64] and setP[0x81] and setP[0x60] and not setP[M + 0x60], "its tiles are numbered first")
  -- Playtest (2026-12-02): Goldenrod Game Corner's display case draws a
  -- tile upside down; FLIPPED_Y + source takes the record's Y-flipped id.
  local Y = VP.FLIPPED_Y
  local caseY = { id = "y", kind = "front", tiles = { { 0x7d }, { Y + 0x7d } } }
  local recY = { sources = { 0x7d, 0x7d }, tileAttrs = { {}, { yFlip = true } } }
  local VSY = dofile("cart/runtime/compat/VoxelShapes.lua")
  local gotY = VSY.models("TILESET_Y", recY, function() return nil end,
    function(name) if name:match("props$") then return { TILESET_Y = { caseY } } end error("no " .. name) end)
  eq(gotY and gotY[1] and table.concat(gotY[1].tiles[1], ",") .. "/" .. table.concat(gotY[1].tiles[2], ","), "0/1",
    "a Y-flipped tile takes the record's Y-flipped id")
  local setY = VSY.sourcesFor("TILESET_Y",
    function(name) if name:match("props$") then return { TILESET_Y = { caseY } } end error("no " .. name) end)
  check(setY and setY[0x7d] and not setY[Y + 0x7d], "numbered as its plain source")
  -- `topTexel`: a front's top behind its face wears one pixel.
  local ft = VP.model({ id = "t", kind = "front", depth = 4, topTexel = { 3, 0 }, tiles = { { 1 } } },
    function(t5) return t5 end)
  local topOk, faceOk = true, false
  for _, c in ipairs(ft and ft.voxelEdits or {}) do
    if c.y == 7 and c.z < 7 and c.i ~= 3 then topOk = false end
    if c.y == 7 and c.z == 7 and c.x == 5 and c.i == 5 then faceOk = true end
  end
  check(topOk, "a front's top wears its topTexel")
  check(faceOk, "its face keeps the drawing")
  -- Playtest (2026-12-02): Celadon Mansion's back door draws a corner
  -- flipped both ways; FLIPPED_Y + MIRRORED + source takes that id.
  local doorXY = { id = "xy", kind = "front", tiles = { { M + 0x21 }, { Y + M + 0x21 } } }
  local recXY = { sources = { 0x21, 0x21, 0x21 },
    tileAttrs = { {}, { xFlip = true }, { xFlip = true, yFlip = true } } }
  local VSXY = dofile("cart/runtime/compat/VoxelShapes.lua")
  local gotXY = VSXY.models("TILESET_XY", recXY, function() return nil end,
    function(name) if name:match("props$") then return { TILESET_XY = { doorXY } } end error("no " .. name) end)
  eq(gotXY and gotXY[1] and gotXY[1].tiles[1][1] .. "/" .. gotXY[1].tiles[2][1], "1/2",
    "a tile flipped both ways takes the record's id flipped both ways")
  -- Playtest (2026-12-02): a cabinet whose drawing starts in the wall's
  -- rows (the Kanto homes' sideboards) fills the cells behind it.
  local sb = VP.model({ id = "sb", kind = "cabinet", topRows = 2, backFill = { 0, 0 },
    tiles = { { 1 }, { 2 }, { 3 }, { 4 } } }, function(id) return id end)
  local sbNo = VP.model({ id = "sb0", kind = "cabinet", topRows = 2,
    tiles = { { 1 }, { 2 }, { 3 }, { 4 } } }, function(id) return id end)
  local back, backNo = false, false
  for _, c in ipairs(sb and sb.voxelEdits or {}) do if c.z == 0 and c.y == 15 then back = true end end
  for _, c in ipairs(sbNo and sbNo.voxelEdits or {}) do if c.z == 0 then backNo = true end end
  check(back and not backNo, "backFill: a box behind the cabinet up to its top")
  -- Playtest (2026-12-02): a sign on one of his flat walls (Celadon
  -- Mansion's name plate) is drawn once, on the face's top band.
  local fw = VP.model({ id = "fw", kind = "flatwall",
    tiles = { { 1, 1, 1, 1 }, { 2, 2, 3, 3 } } }, function(id) return id end)
  local fwTop, signLow, signHigh, signTop = -1, false, false, false
  for _, c in ipairs(fw and fw.voxelEdits or {}) do
    local sx, sy = c.i % 32, math.floor(c.i / 32)
    if c.y > fwTop then fwTop = c.y end
    if sx >= 16 and sy >= 8 then
      if c.y == 15 then signTop = true elseif c.y >= 8 then signHigh = true else signLow = true end
    end
  end
  eq(fwTop, 15, "flatwall: as high as his wall")
  check(signHigh and not signLow and not signTop, "flatwall: the sign on the top band only")
end

-- Playtest (2026-11-16, the Centers' cushions): a tile Polished draws in two
-- palettes is two ids; his model is reused once per palette.
do
  local VSC = dofile("cart/runtime/compat/VoxelShapes.lua")
  local loaderC = function(name)
    if name:match("reuse$") then
      return { TILESET_Q = { { from = "TILESET_C", tiles = { [1] = 0x10, [2] = 0x11 } } } }
    end
    error("no " .. name)
  end
  -- ids: 0x10 blue -> 0, 0x11 blue -> 1, 0x10 yellow -> 2, 0x11 yellow -> 3
  local recC = { sources = { 0x10, 0x11, 0x10, 0x11 },
    tileAttrs = { { palette = 4 }, { palette = 4 }, { palette = 5 }, { palette = 5 } } }
  local gmC = { { id = "seat", tiles = { { 1, 2 } }, surfaces = { { rect = { 0, 0, 1, 1 } } } } }
  local gotC = VSC.models("TILESET_Q", recC, function() return gmC end, loaderC)
  local byC = {}
  for _, mc in ipairs(gotC or {}) do byC[mc.id] = mc end
  eq(byC.seat and byC.seat.tiles[1][2], 1, "the first palette keeps the model's own id")
  eq(byC.seat_pal5 and byC.seat_pal5.tiles[1][1], 2, "the second palette's copy takes its tiles")
  eq(byC.seat_pal5 and byC.seat_pal5.tiles[1][2], 3, "both of them")
end

-- Playtest (2026-11-16): a battle's forced wireframe follows the V-GRID row.
do
  local VBG = dofile("cart/runtime/compat/VoxelBattle.lua")
  local row = false
  local grid = { setting = { get = function() return row end } }
  grid.enabled = function()
    if grid.override ~= nil then return grid.override end
    return grid.setting:get() and true or false
  end
  check(VBG.installGrid({ require = function() return grid end }), "the grid wrap installs")
  grid.override = true
  eq(grid.enabled(), false, "a battle with the row OFF draws no wireframe")
  row = true
  eq(grid.enabled(), true, "with the row ON it does")
  grid.override = false
  eq(grid.enabled(), false, "an override that turns it off is kept")
  grid.override = nil
  eq(grid.enabled(), true, "outside a battle the row as before")
  check(not VBG.installGrid({ require = function() return grid end }), "once")
end

-- Playtest (2026-11-16): an arena on another level of the ground moves to the
-- player's level.
do
  local VBA = dofile("cart/runtime/compat/VoxelBattle.lua")
  -- a 3x18 map: rows 0-5 a terrace (16), the left column of rows 6-11 a
  -- step (16), rows 12-17 the player's ground (0); row 9 col 2 a mixed cell
  local map = { widthCells = 3, heightCells = 18, def = { environment = "CAVE" } }
  local mixed = { [9 * 3 + 2] = true }
  local heightAt = function(_, cx, cy)
    if mixed[cy * 3 + cx] then return nil end
    if cy < 6 or (cx == 0 and cy < 12) then return 16 end
    return 0
  end
  local BA = {
    SHAPES = { { id = "wide", w = 3, h = 6, enemy = { 1, 1 }, player = { 1, 4 } } },
    openCell = function() return true end,
    clearance = function() return true end,
  }
  BA.at = function(x, y, id)
    return { shape = id, x = x, y = y, w = 3, h = 6, playerCell = { x + 1, y + 4 }, enemyCell = { x + 1, y + 1 } }
  end
  local pick = { x = 0, y = 0 }
  BA.search = function() return BA.at(pick.x, pick.y, "wide") end
  local Vs = { require = function() return BA end }
  eq(VBA.level(map, BA.at(0, 0), heightAt), 16, "the terrace is level, at 16")
  eq(VBA.level(map, BA.at(0, 6), heightAt), nil, "a patch over the step is not level")
  eq(VBA.level(map, BA.at(0, 12), heightAt), 0, "the player's ground is level, at 0")
  check(VBA.installArena(Vs, heightAt), "the arena wrap installs")
  local a = BA.search(map, 1, 14, false)
  eq(a and a.y, 12, "a terrace pick moves to the player's ground")
  eq(a and a.cam, "wide", "with the mod's camera for a cave")
  pick.y = 12
  eq(BA.search(map, 1, 14, false).y, 12, "a pick on the player's ground is kept")
  pick.y = 0
  eq(BA.search(map, 1, 2, false).y, 0, "a pick on the player's own terrace is kept")
  pick.y = 6
  eq(BA.search(map, 1, 9, false).y, 12, "from a mixed cell, the nearest level patch")
  check(not VBA.installArena(Vs, heightAt), "once")
end

-- Playtest (2026-11-18): Black/White frames bigger than the 56-pixel box
-- are drawn one to one on a canvas scaled to them, not squeezed onto the
-- mod's 160x144 one.
do
  local VBS = dofile("cart/runtime/compat/VoxelBattle.lua")
  -- The mod's fit-the-box scale (TRUE SIZE off, the driver's "before").
  VBS.TRUE_SIZE = false
  check(VBS.sharpSize(56, 56) == nil, "a frame that fits the box: the mod's canvas")
  check(VBS.sharpSize(40, 48) == nil, "a smaller one too")
  local cw, ch, sx, sy = VBS.sharpSize(96, 96)
  eq(cw, 275, "a 96-pixel frame: 160 * 96 / 56 rounded up")
  eq(ch, 247, "and 144 * 96 / 56")
  check(math.abs(sx * 56 / 96 - 1) < 0.003 and math.abs(sy * 56 / 96 - 1) < 0.003,
    "one frame pixel to one canvas pixel: " .. sx .. ", " .. sy)
  cw, ch = VBS.sharpSize(112, 80)
  eq(cw, 320, "the longer side decides: 112 is twice the box")
  eq(ch, 288, "both ways")

  -- A stand-in for LOVE's graphics and for the mod's capture and BattleSprites.
  local calls2 = {}
  local function canvasOf(w, h)
    return { w = w, h = h, getWidth = function(c) return c.w end, getHeight = function(c) return c.h end,
      setFilter = function(c, a, b2) c.filter = a .. "/" .. b2 end, release = function(c) c.released = true end }
  end
  local G = { bound = nil }
  G.newCanvas = function(w, h) calls2[#calls2 + 1] = "new " .. w .. "x" .. h; return canvasOf(w, h) end
  G.setCanvas = function(c) G.bound = c end
  G.getCanvas = function() return G.bound end
  G.origin = function() calls2[#calls2 + 1] = "origin" end
  G.scale = function(x, y) calls2[#calls2 + 1] = ("scale %.4f %.4f"):format(x, y) end
  G.push = function() end
  G.pop = function() end
  G.clear = function() calls2[#calls2 + 1] = "clear" end
  local modCanvas = canvasOf(160, 144)
  local drewOn
  local function capture()
    local previous = G.getCanvas()
    G.push("all"); G.setCanvas(modCanvas); G.origin(); G.clear()
    drewOn = G.bound
    G.pop(); G.setCanvas(previous)
    return modCanvas
  end
  local size = { width = 96, height = 96 }
  local Sprites = {}
  Sprites.frame = function() return size and { image = "img", width = size.width, height = size.height } end
  Sprites.withFrame = function(state, side, draw)
    Sprites.frame(state, side)
    return draw()
  end
  local back = false
  _G.love = { graphics = G }
  check(VBS.installSharpFrames({ require = function() return Sprites end }, function() return back end),
    "the sharp frames install")
  check(not VBS.installSharpFrames({ require = function() return Sprites end }, function() return back end), "once")
  local state = {}
  local out = Sprites.withFrame(state, "enemy", capture)
  check(out ~= modCanvas and out.w == 275 and out.h == 247, "a 96-pixel frame: the cart's bigger canvas")
  check(drewOn == out, "the side was drawn on it")
  eq(out.filter, "nearest/nearest", "nearest filtered, like the mod's")
  eq(table.concat(calls2, ","), "new 275x247,origin,scale 1.7188 1.7153,clear", "GB coordinates scaled once")
  check(G.bound == nil, "the previous canvas is bound again")
  check(G.setCanvas ~= nil and G.origin ~= nil, "LOVE's own functions are back")
  calls2 = {}
  G.origin()
  eq(table.concat(calls2, ","), "origin", "no scale outside the capture")
  calls2 = {}
  check(Sprites.withFrame(state, "enemy", capture) == out and #calls2 == 3, "the canvas is kept from frame to frame")
  size = { width = 48, height = 50 }
  check(Sprites.withFrame(state, "enemy", capture) == modCanvas and drewOn == modCanvas,
    "a frame that fits: the mod's canvas")
  size = nil
  check(Sprites.withFrame(state, "player", capture) == modCanvas, "no frame (Polished's picture): the mod's canvas")
  size = { width = 96, height = 96 }
  back = true
  check(Sprites.withFrame(state, "player", capture) == modCanvas,
    "3D BACK PIC: the player's side keeps the mod's canvas")
  check(Sprites.withFrame(state, "enemy", capture) ~= modCanvas, "the foe's frame stays sharp")
  back = false
  local failing = function() G.setCanvas(modCanvas); G.origin(); error("boom") end
  local okErr, err2 = pcall(Sprites.withFrame, state, "enemy", failing)
  check(not okErr and tostring(err2):find("boom"), "an error in the capture is passed on")
  calls2 = {}
  G.origin()
  eq(table.concat(calls2, ","), "origin", "and LOVE's functions are put back")
  _G.love = nil
end

-- Playtest (2026-12-07): Lugia tiny next to Vaporeon with BLACK/WHITE
-- sprites.  A Black/White frame is fitted by its height alone, its side
-- moved on the canvas so its width fits, and the card told the new anchor.
do
  local VBT = dofile("cart/runtime/compat/VoxelBattle.lua")
  check(math.abs(VBT.frameScale(153, 92) - 56 / 92) < 1e-9,
    "Lugia's 153x92 frame fitted by its 92 rows, not its 153 columns")
  eq(VBT.frameScale(50, 56), 1, "a frame 56 tall at its own size")
  eq(VBT.frameScale(103, 50), 1, "a wide flat one too: the width never shrinks it")
  local cw, ch = VBT.sharpSize(153, 92)
  eq(cw, 263, "Lugia drawn one to one on a bigger canvas") eq(ch, 237, "both ways")
  local dx, dy = VBT.trueShift("enemy")
  eq(dx, -44, "the foe moves 44 left") eq(dy, 56, "and 56 down")
  dx, dy = VBT.trueShift("player")
  eq(dx, 40, "the player's side 40 right") eq(dy, 16, "and 16 down")
  -- Room on the 160x144 canvas for every frame of the pack's extremes.
  local ax, ay = VBT.TRUE_ANCHOR[1], VBT.TRUE_ANCHOR[2]
  check(ax - 77 >= 0 and ax + 77 <= VBT.GB_W, "Lugia's 153 fit across")
  check(ay - 104 >= 0 and ay <= VBT.GB_H, "Moltres' 104 fit above the feet")
  VBT.TRUE_HEIGHT = nil
  eq(VBT.frameScale(153, 92), 1, "no height: every frame at its own size")
  VBT.TRUE_SIZE = false
  eq(VBT.frameScale(153, 92), 56 / 153, "off: the mod's fit-the-box scale")
  VBT.TRUE_SIZE, VBT.TRUE_HEIGHT = true, 56

  local calls3 = {}
  local function canvasOf(w, h)
    return { w = w, h = h, getWidth = function(c) return c.w end, getHeight = function(c) return c.h end,
      setFilter = function() end, release = function() end }
  end
  local G = { bound = nil }
  G.newCanvas = function(w, h) calls3[#calls3 + 1] = "new " .. w .. "x" .. h; return canvasOf(w, h) end
  G.setCanvas = function(c) G.bound = c end
  G.getCanvas = function() return G.bound end
  G.origin = function() calls3[#calls3 + 1] = "origin" end
  G.scale = function(x, y) calls3[#calls3 + 1] = ("scale %.4f %.4f"):format(x, y) end
  G.translate = function(x, y) calls3[#calls3 + 1] = ("translate %d %d"):format(x, y) end
  G.push = function() end
  G.pop = function() end
  G.clear = function() end
  local modCanvas = canvasOf(160, 144)
  local lugia, vaporeon = { species = "LUGIA" }, { species = "VAPOREON" }
  local scaleSeen
  local state = { activeMon = function(_, side) return side == "enemy" and lugia or vaporeon end }
  local function capture()
    local previous = G.getCanvas()
    G.push("all"); G.setCanvas(modCanvas); G.origin(); G.clear()
    scaleSeen = state.picScale and state:picScale("p", lugia, false)
    G.pop(); G.setCanvas(previous)
    return modCanvas
  end
  local size = { width = 100, height = 56 }
  local Sprites = {}
  Sprites.frame = function() return size and { image = "img", width = size.width, height = size.height } end
  Sprites.withFrame = function(st, side, draw)
    local f2 = Sprites.frame(st, side)
    if not f2 then return draw() end
    local own = st.picScale
    st.picScale = function(self, path, m5, back)
      if m5 == st:activeMon(side) then return math.min(1, 56 / f2.width, 56 / f2.height) end
      return own and own(self, path, m5, back) or 1
    end
    local ok3, r = pcall(draw)
    st.picScale = own
    if not ok3 then error(r, 0) end
    return r
  end
  _G.love = { graphics = G }
  check(VBT.installSharpFrames({ require = function() return Sprites end }, function() return false end),
    "the frames install")
  local out = Sprites.withFrame(state, "enemy", capture)
  check(out == modCanvas, "drawn on the mod's own canvas")
  eq(scaleSeen, 1, "a 100x56 frame at its own size, not the mod's 0.56")
  eq(table.concat(calls3, ","), "origin,translate -44 56", "moved once, no new canvas")
  size = { width = 153, height = 92 }
  calls3 = {}
  out = Sprites.withFrame(state, "enemy", capture)
  check(out ~= modCanvas and out.w == 263, "Lugia: the bigger canvas")
  check(math.abs(scaleSeen - 56 / 92) < 1e-9, "fitted by its height")
  eq(table.concat(calls3, ","), "new 263x237,origin,scale 1.6438 1.6458,translate -44 56",
    "scaled, then moved in GB pixels")
  eq(VBT.trueAnchor.enemy[1], 80, "the foe's anchor column") eq(VBT.trueAnchor.enemy[2], 112, "and row")
  check(state.picScale == nil, "the mod's scale is put back")
  size = nil
  Sprites.withFrame(state, "enemy", capture)
  check(VBT.trueAnchor.enemy == nil, "no Black/White frame (a trainer, Polished's picture): not moved")

  local Scene = { render = function(_, _, textures) return textures end }
  check(VBT.installTrueSize({ require = function() return Scene end }), "the card anchors install")
  check(not VBT.installTrueSize({ require = function() return Scene end }), "once")
  size = { width = 153, height = 92 }
  Sprites.withFrame(state, "enemy", capture)
  local textures = { enemy = { canvas = modCanvas, ax = 124, ay = 56 }, player = { canvas = modCanvas, ax = 40, ay = 96 } }
  Scene.render(nil, nil, textures)
  eq(textures.enemy.ax, 80, "the card stands on the moved feet") eq(textures.enemy.ay, 112, "row too")
  eq(textures.player.ax, 40, "a side not moved keeps the mod's anchor")
  _G.love = nil
end

-- Hidden people stay hidden in 3D (compat/VoxelHidden.lua)
do
  local VoxelHidden = dofile("cart/runtime/compat/VoxelHidden.lua")
  local player, npc, gone = { name = "player" }, { name = "npc" }, { name = "gone", hiddenByMovement = true }
  local world = { player = player, entities = { player, npc, gone } }
  local v = VoxelHidden.visible(world)
  eq(#v, 2, "an NPC its movement hid is left out")
  world.playerHidden = true
  v = VoxelHidden.visible(world)
  eq(#v, 1, "and the player while hide_object holds")
  eq(v[1], npc, "the rest stay")
  world.playerHidden, gone.hiddenByMovement = nil, nil
  eq(VoxelHidden.visible(world), nil, "nothing hidden: the list is used as is")
  local seen2
  local Scene = { render = function(state) seen2 = #state.entities; return "canvas" end }
  VoxelHidden.install({ require = function() return Scene end })
  world.playerMasked = true
  eq(Scene.render(world), "canvas", "render's result comes back")
  eq(seen2, 2, "render saw the list without the masked player")
  eq(#world.entities, 3, "and world.entities is put back")
end

-- gpicart (2026-11-27): Johto's cave mouths and mountains.
do
  -- His mountain setting survives a record that does not draw his side
  -- tile: the side wears a tile of his mountain classes.
  local VSM = dofile("cart/runtime/compat/VoxelShapes.lua")
  local inheritM = { TILESET_JOHTO_TRADITIONAL = {
    { from = "TILESET_JOHTO", tiles = { [0x3a] = 0x37, [0x4a] = 0x3c } } } }
  local function loaderM(name)
    if name:match("inherit$") then return inheritM end
    error("no " .. name)
  end
  local recM = { sources = { 0x4a, 0x3a } }
  local hisM = { TILESET_JOHTO = { johto_cliff = { 0x2b, 0x3c }, johto_plateau = { 0x37 },
    mountain = { classes = { "johto_cliff", "johto_plateau" }, rise = 2, maxHeight = 48, sideTile = 54 } } }
  local classesM = { johto_cliff = { base = "wall", height = 16, art = "flat" },
    johto_plateau = { base = "wall", height = 16, art = "flat" } }
  local eM = VSM.inherited("TILESET_JOHTO_TRADITIONAL", recM, function(c) return hisM[c] end, loaderM, nil,
    function(n) return classesM[n] end)
  check(eM.mountain ~= nil, "mountain: kept when his side tile is not drawn")
  eq(eM.mountain and eM.mountain.sideTile, 0, "mountain: the side wears his cliff's tile")
  eq(eM.mountain and eM.mountain.classes[1], "gleaming_johto_cliff", "mountain: classes renamed")
  eq(eM.mountain and eM.mountain.rise, VSM.MOUNTAIN_HEIGHTS.TILESET_JOHTO_TRADITIONAL.rise,
    "mountain: Johto's own rise")
  eq(eM.mountain and eM.mountain.maxHeight, 80, "mountain: and height")
  eq(hisM.TILESET_JOHTO.mountain.rise, 2, "his setting is not written into")

  -- The cave mouth: wider and taller than its cell, an open arch at the
  -- mouth, inside the API's limits.
  local VP = dofile("cart/runtime/compat/VoxelProps.lua")
  local props = dofile("cart/runtime/voxel/props.lua")
  local mouth
  for _, prop in ipairs(props.TILESET_JOHTO_TRADITIONAL) do if prop.id == "cave_mouth" then mouth = prop end end
  check(mouth ~= nil and mouth.tilesets and #mouth.tilesets == 2, "cave mouth: on the three Johto sheets")
  local seenIds = {}
  local mm = VP.model(mouth, function(source)
    if seenIds[source] == nil then
      local n = 0
      for _ in pairs(seenIds) do n = n + 1 end
      seenIds[source] = n
    end
    return seenIds[source]
  end)
  check(mm ~= nil, "cave mouth: builds")
  local at, minX, maxX, topY, nCells = {}, 99, -99, -99, 0
  local W, H = 48, 32
  local inside = true
  for _, c in ipairs(mm.voxelEdits) do
    at[(c.y * 512 + c.z) * 512 + c.x] = true
    minX, maxX, topY = math.min(minX, c.x), math.max(maxX, c.x), math.max(topY, c.y)
    if c.x < -128 or c.x > 383 or c.y > 383 or c.z < -128 or c.i < 0 or c.i >= W * H then inside = false end
    nCells = nCells + 1
  end
  check(inside and nCells <= 65536, "cave mouth: voxels within the API's limits")
  check(minX <= 0 and maxX >= W - 1, "cave mouth: as wide as its grid")
  check(topY >= 40, "cave mouth: taller than the face")
  local function solid2(x, y, z) return at[(y * 512 + z) * 512 + x] == true end
  check(not solid2(23, 20, H - 1) and not solid2(12, 10, H - 1), "cave mouth: the arch is open, wider than the cell")
  check(solid2(23, 40, H - 1), "cave mouth: rock over the arch")
  check(solid2(23, 0, H - 1), "cave mouth: a floor in the opening")

  -- The Orange Islands' mouths: the same arch over their own tiles.
  local orange = {}
  for _, prop in ipairs(props.TILESET_SHAMOUTI_ISLAND) do
    if prop.kind == "cavemouth" then orange[prop.id] = prop end
  end
  local sm2, smc = orange.shamouti_cave_mouth, orange.shamouti_cave_mouth_corner
  check(sm2 ~= nil and smc ~= nil, "orange cave mouth: both grids")
  eq(sm2 and sm2.tiles[3][3], 0x6d, "orange cave mouth: their own mouth tiles")
  eq(smc and smc.tiles[4][1], 0x3b, "orange cave mouth: Shamouti Tunnel's corner")
  check(sm2 and VP.model(sm2, function(source) return source % 256 end) ~= nil, "orange cave mouth: builds")
  -- Not on the islands' roofs: the rock over the mouth is a terrace there.
  local VS7 = dofile("cart/runtime/compat/VoxelShapes.lua")
  local off = VS7.notOn(function() return props end)
  for _, id in ipairs({ "gleaming_prop_shamouti_cave_mouth", "gleaming_prop_shamouti_cave_mouth_corner" }) do
    check(off[id] and off[id].FIRE_ISLAND_ROOF and off[id].ICE_ISLAND_ROOF and off[id].LIGHTNING_ISLAND_ROOF,
      "orange cave mouth: not on the roofs (%s)", id)
    check(off[id] and not off[id].SHAMOUTI_TUNNEL, "orange cave mouth: still on the tunnel's map (%s)", id)
  end
end

-- Playtest (2026-12-03): Cinnabar's gray stone blocks take the place's own
-- shapes over the tileset's.
do
  local Split = dofile("cart/runtime/compat/VoxelSplit.lua")
  local TS = { at = function() return { class = "orig", h = 99 } end }
  check(Split.install({ require = function() return TS end }), "the place's cells install")
  local map = { id = "CINNABAR_ISLAND" }
  local block = TS.at(map, nil, 0, 29, 5)
  eq(block.class, "wall", "a gray stone block is a block")
  eq(block.h, Split.BLOCK, "standing a block over the floor (no levels here: floor 0)")
  eq(TS.at(map, nil, 0, 9, 9).class, "orig", "the burnt mansion is its ruin's model, not cells")
  eq(TS.at(map, nil, 0, 20, 20).class, "orig", "the rest keeps the tileset's shapes")
  eq(TS.at({ id = "ROUTE_1" }, nil, 0, 29, 5).class, "orig", "and other maps too")
end

-- gpicart (2026-12-03): the burnt mansion as a house half fallen down
-- (VoxelHouses.ruin, voxel/big.lua).
do
  local Ruin = dofile("cart/runtime/compat/VoxelHouses.lua")
  local mansion
  for _, big in ipairs(dofile("cart/runtime/voxel/big.lua")) do
    if big.name == "burnt mansion" then mansion = big end
  end
  check(mansion and mansion.ruin, "the burnt mansion is a ruin in big.lua")
  if mansion then
    local w, h = mansion.box[3], mansion.box[4]
    local W = w * 8
    local _, edits = Ruin.ruin(w, h, mansion.ruin)
    local tops, at, n = {}, {}, 0
    for _, c in ipairs(edits) do
      if not c.remove then
        n = n + 1
        at[(c.y * 512 + c.z) * 512 + c.x] = c
        local k = c.z * W + c.x
        if not tops[k] or c.y > tops[k].y then tops[k] = c end
      end
    end
    check(n <= Ruin.MAX_CELLS, "the ruin fits (" .. n .. ")")
    local facade = mansion.ruin.facade
    local own = true
    for k, c in pairs(tops) do
      local x, z = k % W, math.floor(k / W)
      local inFacade = x >= facade[1] and x <= facade[2] and z >= facade[3] and z <= facade[4]
      if not inFacade and c.i ~= k then own = false end
    end
    check(own, "every column's top wears its own pixel, as the map draws it")
    check(tops[2 * W + 2].y >= 24 and tops[40 * W + 40].y == 0, "walls stand, the burnt floor lies flat")
    local function filled(x, y, z) return at[(y * 512 + z) * 512 + x] ~= nil end
    local dx, dz = math.floor((facade.door[1] + facade.door[2]) / 2), facade[4]
    check(not filled(dx, 8, dz) and filled(dx, 8, dz - Ruin.DOOR_DEPTH), "the door's panel is set back in the facade")
    check(filled(facade.door[1], 8, dz), "inside its frame")
    check(filled(dx, 17, dz), "under a lintel")
  end
end

S.finish()
