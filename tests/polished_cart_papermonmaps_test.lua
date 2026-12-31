-- Papermon's map in 3D on Polished's maps (cart/runtime/compat/PapermonMaps.lua
-- and compat/papermon/, docs/dev/papermon.md): the edits, all or nothing, on a
-- stand-in of its loader.  With PAPERMON_DIR=<its mods/papermon>, also that
-- every edit fits that copy.
package.path = "./?.lua;./?/init.lua;" .. package.path

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local Maps = require("cart.runtime.compat.PapermonMaps")
local edits = require("cart.runtime.compat.papermon.edits")

local function slurp(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local text = f:read("*a")
  f:close()
  return text
end
local function ours(file) return slurp("cart/" .. file) end

-- ------------------------------------------------------------ the edits

eq(Maps.edited("a\nb\nc\n", { { "a\n", "A\n" }, { "c\n", "C\n" } }), "A\nb\nC\n", "two lines changed")
local text, at = Maps.edited("a\nb\n", { { "a\n", "A\n" }, { "z\n", "Z\n" } })
eq(text, nil, "a missing line stops it")
eq(at, 2, "and says which")
eq(Maps.edited("a\na\n", { { "a\n", "A\n" } }), nil, "a line found twice is not a place")
eq(Maps.edited("b\na\n", { { "a\n", "A\n" }, { "b\n", "B\n" } }), nil, "out of order is another version")

-- A Papermon module that has just the lines the edits look for.
local function standIn(name)
  local lines = {}
  for _, pair in ipairs(edits[name]) do lines[#lines + 1] = pair[1] end
  return table.concat(lines, "-- between\n")
end
local function theirs(file)
  local name = file:gsub("%.lua$", "")
  return edits[name] and standIn(name)
end

-- ------------------------------------------------------------ the loader

-- Papermon's main.lua, as far as the cart reaches into it.
local function fakePapermon(read)
  local mod = { read = function(_, file) return read(file) end }
  local imports, released = {}, 0
  local function module(name)
    imports[name] = imports[name] or mod:read(name .. ".lua")
    return imports[name]
  end
  local function johto(ctx) return module("johto"), ctx end
  local function crystal(ctx) return johto(ctx) end
  imports.johto = { disposeField = function(release) release({ release = function() released = released + 1 end }) end }
  return { draw = function(ctx) return crystal(ctx) end, imports = imports, module = module,
    released = function() return released end }
end
local cart = { read = function(_, file) return ours(file) end }

local fake = fakePapermon(theirs)
eq(Maps.loader(fake.draw), fake.module, "its loader, from what it draws")
eq(Maps.attach(fake.draw, cart), true, "attached")
eq(next(fake.imports), nil, "what it had read is forgotten")
eq(fake.released(), 1, "and let go")
eq(fake.module("crystal_rooms"), Maps.edited(standIn("crystal_rooms"), edits.crystal_rooms), "its module, edited")
for _, name in ipairs(Maps.MODULES) do
  eq(fake.module(name), ours(Maps.FOLDER .. name .. ".lua"), name .. " is the cart's")
end

local older = fakePapermon(function(file) return file == "crystal_land.lua" and "-- another\n" or theirs(file) end)
local kept = older.imports.johto
local ok, why = Maps.attach(older.draw, cart)
eq(ok, nil, "another version is left alone")
eq(why, "crystal_land.lua is another version's (edit 1)", "and named")
eq(older.imports.johto, kept, "with what it had read")
eq(Maps.attach(function() end, cart), nil, "no loader, nothing done")

-- ------------------------------------------------------------ the cart's modules

for _, name in ipairs(Maps.MODULES) do
  eq(type(loadstring(ours(Maps.FOLDER .. name .. ".lua"))), "function", name .. " compiles")
end
local kinds, unknown = {}, 0
for kind in slurp("cart/" .. Maps.FOLDER .. "gleaming_facades.lua"):gmatch("[%w_]+") do kinds[kind] = true end
local buildings = dofile("cart/" .. Maps.FOLDER .. "gleaming_buildings.lua")
local count = 0
for _, list in pairs(buildings) do
  for _, b in ipairs(list) do
    count = count + 1
    if not kinds[b[6]] then unknown = unknown + 1 end
  end
end
eq(count, 354, "Polished's buildings")
eq(unknown, 0, "each of a kind it can draw")

-- What Papermon's own modules give ours, as far as these two ask.
local stubs = { mesh = { indoorRise = 0.6, indoorDepth = 0.8 } }
local function run(name)
  local chunk = assert(loadstring(ours(Maps.FOLDER .. name .. ".lua"), name))
  return chunk({}, function(other) return stubs[other] or {} end)
end

-- People are drawn without the tiles the game paints over them.
local Gleaming = run("gleaming")
local painted, seen = 0, nil
local world = setmetatable({}, { __index = {
  drawBgPriorityOver = function() painted = painted + 1 end,
  drawPeople = function(self, scale) seen = scale; self:drawBgPriorityOver() end,
} })
Gleaming.people(world, 2, function() end)
eq(seen, 2, "the people are drawn")
eq(painted, 0, "with nothing painted over them")
world:drawBgPriorityOver()
eq(painted, 1, "and the 2D paints again afterwards")
world.drawPeople = function() error("stop", 0) end
eq(select(2, pcall(Gleaming.people, world, 1)), "stop", "an error goes on up")
eq(rawget(world, "drawBgPriorityOver"), nil, "and leaves nothing behind")

-- A shrine's gate: its beam and its posts are its own, the path is not.
local field = { w = 12, h = 8, g = { w = 6 }, tile = function(x, z) return x == 2 and z == 0 and 90015 or 0 end }
local claims, items = 0, {}
run("gleaming_props").gates(field, function(_, _, w, h) claims = claims + w * h return true end,
  function(o) items[#items + 1] = o end)
eq(#items, 1, "one gate")
eq(items[1] and items[1].foot, 48, "standing on the third row of cells")
eq(claims, 28, "sixteen tiles of beam, twelve of posts")
eq(field.path[2] and field.path[3] and not field.path[1], true, "the path goes on under it")

-- The Bell Tower's roof is laid out as the 2D draws it; no other place is.
stubs.crystal_grid = { fallback = function(g) return "drawing of " .. g.id end }
local Props = run("gleaming_props")
eq(Props.picture({ gleaming = true, id = "TIN_TOWER_ROOF" }), "drawing of TIN_TOWER_ROOF", "the roof, as drawn")
eq(Props.picture({ id = "TIN_TOWER_ROOF" }), nil, "not in Crystal's own")
eq(Props.picture({ gleaming = true, id = "ROUTE_29" }), nil, "nor anywhere else")

-- Beyond the summit there is sky, and the map keeps its own border.
local summit = { borderBlock = 123 }
local maps, border = { maps = { SILVER_CAVE_ROOM_3 = summit } }, nil
local g = { gleaming = true, id = "SILVER_CAVE_ROOM_3" }
eq(Gleaming.border(function() border = summit.borderBlock return "image" end, maps, g), "image", "the border is made")
eq(border, 81, "of sky")
eq(summit.borderBlock, 123, "and the map's stays")
eq(select(2, pcall(Gleaming.border, function() error("stop", 0) end, maps, g)), "stop", "an error goes on up")
eq(summit.borderBlock, 123, "with the border back")

-- A big ice stone between two heights stands on the lower one, all of it.
stubs.mesh.new = function() return { vertices = { { 0, 0, 0 } } } end
stubs.crystal_rocks = { outcrop = function() return true end }
local height
stubs.gleaming_terraces = { append = function(_, rock) height = rock.vertices[1][2] end }
local Machines = run("gleaming_machines")
local cave = { tilesetId = 29, w = 4, blocks = { 0x19, 0 }, border = 0, def = { width = 2 } }
function cave.cell(_, x, z)
  return x >= 0 and x < 4 and z >= 0 and z < 2 and { x = x, z = z, tiles = {}, walkable = x > 1 } or nil
end
local heights = {}
for x = 0, 3 do heights[x], heights[4 + x] = 16, 32 end
local function stone(x, z) Machines.outcrop({}, {}, cave, cave:cell(x, z), heights) return height end
eq(stone(1, 0), 1, "the stone's back cell, on the lower ground")
eq(stone(1, 1), 1, "and its front cell, beside the higher, on the same")
cave.tilesetId = 1
eq(stone(1, 1), 2, "a small rock stands on the ground beside it")

-- Crystal's maps are read one a frame, once each, while the 3D is on.
local asked = {}
local function registry(kind)
  return { get = function(_, id) asked[#asked + 1] = kind .. id return { tileset = "T" } end }
end
stubs.crystal_rules = { venues = function(sample) sample("A") sample("B") sample("A") end }
stubs.catalogue_patterns = function(sample) sample("C") sample("B") end
local crystal = { content = { maps = registry("map "), tilesets = registry("set ") } }
local reading = assert(loadstring(ours(Maps.FOLDER .. "gleaming.lua"), "gleaming"))(
  { datasets = { open = function() return crystal end } }, function(name) return stubs[name] or {} end)
local shown, updates = false, 0
local game = { update = function() updates = updates + 1 end }
Maps.warm(game, reading.ahead(), function() return shown end)
game:update()
eq(#asked, 0, "nothing is read with the 3D off")
shown = true
for _ = 1, 5 do game:update() end
eq(table.concat(asked, ","), "map A,set T,map B,map C", "each map once, and its tileset")
eq(updates, 6, "and the game goes on")

-- Indoors: plants by Polished's own tiles, wherever they start; the short
-- counter only where it ends; the sky of a roof stays down.
stubs.catalogue_geometry = { pixel = function(x, y) return { x, y, 0, 0 } end }
stubs.crystal_mask = {}
local cut = { 0, 0, 16, 23, {} }
stubs.catalogue_cutouts = { palm_floor = { 0, 0, 16, 32, {} }, bedroom_plant = { cut, cut, cut } }
stubs.gleaming = { of = function() return true end }
stubs.gleaming_tall = run("gleaming_tall")
stubs.gleaming_lab = run("gleaming_lab")
local Rooms = run("gleaming_rooms")
local function room(base, columns, w, h)
  local sources, blocks, tiles = {}, {}, {}
  for z = 0, h * 2 - 1 do for x = 0, w * 2 - 1 do tiles[z * w * 2 + x] = columns[x] and columns[x][z + 1] or 1 end end
  for i = 0, 0x160 do sources[i + 1] = i end
  for bz = 0, h / 2 - 1 do for bx = 0, w / 2 - 1 do
    local block = {}
    for i = 0, 15 do block[i + 1] = tiles[(bz * 4 + math.floor(i / 4)) * w * 2 + bx * 4 + i % 4] end
    blocks[#blocks + 1] = block
  end end
  local index, cells = {}, {}
  for i = 1, #blocks do index[i] = i - 1 end
  return { w = w, h = h, def = { width = w / 2 }, blocks = index,
    ts = { base = base, sources = sources, blocks = blocks },
    cell = function(_, x, z)
      if x < 0 or z < 0 or x >= w or z >= h then return end
      cells[z * w + x] = cells[z * w + x] or { x = x, z = z, coll = 7, walkable = z == h - 1 }
      return cells[z * w + x]
    end }
end
local house = room("TILESET_JOHTO_HOUSE", { [0] = { 1, 0x135, 0x137, 0x5c }, [2] = { 0x130, 0x132, 0x4e, 0x5e } }, 4, 2)
local found = Rooms.list(house, {})
eq(#found, 2, "two plants")
eq(found[1].key .. found[1].x .. found[1].z .. found[1].art[2], "gleaming_bush008", "the bush, half a cell lower")
eq(found[2].key .. found[2].x .. found[2].z .. found[2].h, "gleaming_palm102", "the palm, two cells tall")
-- A fridge, stove or dresser stands whole, its top half over the wall's row.
local builders = {}
Rooms.install(builders)
local kitchen = Rooms.list(room("TILESET_JOHTO_HOUSE", { [0] = { 0x06, 0x16, 0x26, 0x36 } }, 2, 2), {})
eq(#kitchen, 1, "one fridge")
eq(kitchen[1].key .. kitchen[1].x .. kitchen[1].z .. kitchen[1].h, "gleaming_tall002", "two cells tall")
eq(#Rooms.list(room("TILESET_MUSEUM", { [0] = { 0x06, 0x16, 0x26, 0x36 } }, 2, 2), {}), 0, "by its tileset's tiles")
eq(type(builders[kitchen[1].builder]), "function", "with a builder of its own")
local bank = room("TILESET_HIDEOUT", { [0] = { 0x26, 0x16, 0x26, 0x36 } }, 2, 2)
eq(#Rooms.list(bank, {}), 0, "a bank of machines along a side wall stays in one piece")
local stub = { key = "gate_stub", x = 0, z = 0, w = 1, h = 2 }
eq(#Rooms.list(room("TILESET_GATE", {}, 2, 4), { stub }), 0, "a counter that goes on is one piece")
eq(#Rooms.list(room("TILESET_GATE", {}, 2, 2), { stub }), 1, "a short one stays")
local roof = room("TILESET_CELADON_MANSION", { [0] = { 0x47, 0x47 }, [1] = { 0x47, 0x47 } }, 2, 2)
Rooms.list(roof, {})
eq(roof:cell(0, 0).sky, true, "open sky")
eq(roof:cell(1, 0).sky or false, false, "beside the floor of the roof")
local martStub = { key = "mart_counter_stub_l", x = 0, z = 0, w = 1, h = 2 }
eq(#Rooms.list(room("TILESET_MART", {}, 2, 4), { martStub }), 0, "nor is the Dept. Store's cut in two")

-- One row of a map: Crystal's numbers, and whether it can be walked on.
local function row(cells)
  local grid = { w = #cells, h = 1, gleaming = true, tilesetId = 1 }
  for i, c in ipairs(cells) do c.x, c.z = i - 1, 0 end
  grid.cell = function(_, x, z) return z == 0 and cells[x + 1] or nil end
  return grid
end
local port, plain = { 2, 3, 18, 18 }, { 0, 0, 18, 18 }
local cabin = row({ { tiles = { 0, 0, 9, 10 } }, { tiles = port }, { tiles = plain }, { tiles = { 2, 3, 9, 10 } } })
local walls = { [1] = { sx = 1 }, [2] = { sx = 2 } }
eq(Rooms.twin(cabin, walls, 0, 0), 2, "plain wall over a table")
eq(Rooms.twin(cabin, walls, 3, 0), 1, "a porthole over a table")
cabin.gleaming = nil
eq(Rooms.twin(cabin, walls, 0, 0), nil, "Crystal's rooms as they are")

-- The buoys stand in their water; the cart's fountain is known by its name.
local pushed = {}
local sea = { w = 6, h = 2, g = { tileset = "TILESET_KANTO", w = 3 },
  tile = function(x, z) return z == 0 and (x == 0 and 90051 or x == 3 and 90052) or 1 end }
Props.groves(sea, function() return true end, function(o) pushed[#pushed + 1] = o.kind .. o.x end)
eq(table.concat(pushed, " "), "buoy0 fountain3", "a buoy and the fountain")

-- What Polished adds outdoors stands: berry trees, mailboxes, street lamps.
stubs.gleaming_rooms = Rooms
stubs.crystal_shores = { low = -3, kind = function(_, _, z) return z > 1 and "water" or nil end }
stubs.gleaming_works = run("gleaming_works")
local Things = run("gleaming_things")
local function things(base, columns)
  local grid, list = room(base, columns, 4, 2), {}
  Things.place({ g = grid, w = 8, h = 4 }, function(_, _, w, h) return w * h <= 8 end,
    function(o) list[#list + 1] = o.kind .. o.x .. o.z .. "/" .. o.foot end)
  return table.concat(list, " ")
end
eq(things("TILESET_JOHTO_MODERN", { [2] = { 1, 1, 0x4c, 0x5c }, [3] = { 1, 1, 0x4d, 0x5d } }),
  "berry22/32", "a berry tree")
eq(things("TILESET_KANTO", { [0] = { 0x10a, 0x11a }, [1] = { 0x10a, 0x11b } }), "thing00/16", "a mailbox")
eq(things("TILESET_JOHTO_COAST", { [4] = { 0x109, 0x11d, 0x10e, 0x11e } }), "thing40/32", "a street lamp")
eq(things("TILESET_HOTEL", { [0] = { 0x4c, 0x5c }, [1] = { 0x4d, 0x5d } }), "", "not indoors")


-- Boats lie on the water; the long roofs of Route 23 come in slices.
local works = { [2] = { 1, 1, 0x150 }, [3] = { 1, 1, 0x151 }, [4] = { 1, 1, 0x152 }, [5] = { 1, 1, 0x153 } }
local harbor, made = { g = room("TILESET_JOHTO_COAST", works, 4, 2), w = 8, h = 4 }, {}
local function yes() return true end
local function keep(o) made[#made + 1] = o end
Things.place(harbor, yes, keep)
eq(made[1].kind .. made[1].x .. made[1].z .. tostring(made[1].pier), "boat22true", "a boat at a pier")
eq(harbor.boats[2 * 8 + 5] and harbor.boats[3 * 8 + 2] and not harbor.boats[2 * 8 + 6], true, "its water")
local pillar, slabs = { 0x102, 0x112 }, { 0x109, 0x109 }
for z = 3, 8 do pillar[z], slabs[z] = 0x112, 0x109 end
for z, t in ipairs({ 0x122, 0x122, 0x132, 0x142 }) do pillar[z + 8], slabs[z + 8] = t, z < 4 and 0x109 or 0x139 end
made = {}
local road = room("TILESET_INDIGO_PLATEAU", { [0] = pillar, pillar, slabs, slabs }, 4, 6)
Things.place({ g = road, w = 8, h = 12 }, yes, keep)
eq(#made, 3, "a gallery in three slices")
eq(made[1].w .. "/" .. made[3].foot .. "/" .. made[3].face, "4/96/64", "in one piece, its wall last")

-- What is on a table comes after the table; what is ridden lies lower than
-- the row the cart sorts it by.
local shelf = { x = 10, z = 0, entry = { w = 4, h = 4, scene = { rests = { [6] = "table", [10] = "pit" } } } }
local on, range = Gleaming.rest({ shelf }, 12 * 16 + 8, 2 * 16)
eq(on, shelf, "the map under a ball")
eq(range, "table", "and the table it lies on")
eq(Gleaming.rest({ shelf }, 8, 16), nil, "nothing off the map")
local ride = { npcs = { { px = 12 * 16, py = 15, spriteYOffset = 17 } } }
ride.drawPeople = function() range = select(2, Gleaming.rest({ shelf }, 12 * 16 + 8, 31)) end
Gleaming.people(ride, 1)
eq(range, "pit", "a ride's own row")

-- A drop of several levels shows the rock's drawing once a level.
local Cliffs = run("gleaming_cliffs")
local planes = {}
local pen = { pt = function(_, x, y, z) return { x, y, z } end,
  plane = function(_, a, _, c, _, u, v, w, h) planes[#planes + 1] = { a[2], c[2], u, v, w, h } end }
Cliffs.side(pen, 0, 8, 8, 8, -48, { 0, 4, 8, 4 }, 0, 0, 1)
eq(#planes .. "/" .. planes[3][1] .. "/" .. planes[3][2], "3/-32/-48", "three levels, three times")
eq(planes[1][6], 8, "with the whole tile")
planes = {}
Cliffs.side(pen, 0, 8, 8, 8, -16, { 0, 4, 8, 4 }, 0, 0, 1)
eq(#planes .. "/" .. planes[1][4], "1/4", "a side of one level has its own strip")
eq(Cliffs.rock(pen, 0, 0, 16, 16, 0, 0), false, "rock as high as it is drawn stays as it was")
planes = {}
eq(Cliffs.rock(pen, 0, 0, 64, 64, 0, 0) and #planes, 4, "a wall of four levels")

-- Outdoors on a grid of letters: rock, ground, water, stairs and planks.
stubs.gleaming_cliffs = Cliffs
stubs.crystal_shores = { low = -3, beyond = function() return false end, kind = function() return nil end }
stubs.crystal_caves = { sample = function() return function() return 0 end end }
local Terraces = run("gleaming_terraces")
local letters = { ["#"] = { 7, 75 }, ["."] = { 0, 1, true }, ["~"] = { 0x29, 2, nil, true }, ["S"] = { 0,
    Terraces.stair, true },
  ["="] = { 0, Terraces.planks, true }, ["-"] = { 0x29, Terraces.planks, nil, true } }
local function land(id, rows)
  local yard = { id = id, gleaming = true, tileset = "T", w = #rows[1], h = #rows }
  local cells = {}
  for z, line in ipairs(rows) do for x = 1, yard.w do
    local k = letters[line:sub(x, x)]
    cells[#cells + 1] = { x = x - 1, z = z - 1, coll = k[1], tiles = { k[2], k[2], k[2], k[2] },
        walkable = k[3], water = k[4] }
  end end
  yard.cell = function(_, x, z) return x >= 0 and z >= 0 and x < yard.w and z < yard.h and
      cells[z * yard.w + x + 1] or nil end
  local f = { g = yard, w = yard.w * 2, h = yard.h * 2, tiles = {} }
  f.cell = function(x, z) return yard:cell(math.floor(x / 2), math.floor(z / 2)) end
  f.tile = function(x, z) local c = f.cell(x, z) return c and c.tiles[1] end
  local rim = {}
  for i = 0, f.w * f.h - 1 do rim[i] = f.tile(i % f.w, math.floor(i / f.w)) == 75 or nil end
  return f, rim
end
local function levels(id, rows)
  local f, rim = land(id, rows)
  return Terraces.build(f, { mouth = {}, height = 16 }, rim, {}), f, rim
end
local hill, field2, rim2 = levels("HILL", { "......", "##S###", "......", "~~~~~~" })
eq(hill and hill.level(0, 0), 16, "ground above a flight")
eq(hill and hill.level(0, 4), 0, "and the ground at its foot")
planes = {}
Terraces.edges(pen, hill, rim2, field2, 0, 0)
eq(#planes, 2, "raised ground is closed where the map ends: behind and to its west")
local rows = { "..####..", "..~~~~..", "..KKKK..", "..~~~~..", "########", "..S.....", "~~~~~~~~" }
for plank, state in pairs({ ["="] = "walked on", ["-"] = "sailed under" }) do
  for i, line in ipairs(rows) do rows[i] = line:gsub("K", plank) end
  local f = land("BRIDGE", rows)
  Terraces.build(f, { mouth = {}, height = 16 }, {}, {})
  eq(Terraces.hung(f)(8, 4), true, "a bridge " .. state .. " has the river under it")
  eq(Terraces.hung(f)(8, 2), false, "and the river is no bridge")
  for i, line in ipairs(rows) do rows[i] = line:gsub("[=-]", "K") end
end

-- In caves: a run of stairs climbs evenly, and loose stones share a level.
local Ledges = run("gleaming_ledges")
local run3 = { gleaming = true, w = 1 }
local top, bottom = Ledges.flight(run3, { [1] = true, [2] = true, [3] = true }, { [0] = 48, [4] = 0 }, 2)
eq(top .. "/" .. bottom, "32/16", "the middle one of three flights")
eq(Ledges.flight(run3, { [1] = true }, { [0] = 16, [2] = 0 }, 1), 16, "one alone, from its top")
stubs.crystal_rocks.boulder = function(m) m.vertices[#m.vertices + 1] = { 0, 0, 0 } end
stubs.mesh.new = function() return { vertices = { { 0, 0, 0 } } } end
local pebbles = { tilesetId = 1, w = 3, blocks = { 0, 0 }, border = 0, def = { width = 2 } }
local line = { { tiles = { 12 } }, { tiles = { 12 } }, { tiles = { 1 }, walkable = true } }
for i, c in ipairs(line) do c.x, c.z = i - 1, 0 end
pebbles.cell = function(_, x, z) return z == 0 and line[x + 1] or nil end
Machines.outcrop({}, {}, pebbles, line[1], { [2] = 32 })
eq(height, 2, "a rock on the level of the field it belongs to")

-- The laboratory: its machines by the tiles of its own sheet.
local Lab = stubs.gleaming_lab
eq(Lab.sheet({ sources = { 9, 0x130 } }).tiles[1], 0x130, "its tiles keep the sheet's numbers")
local lab = room(Lab.base, { [0] = { 0x130, 0x68, 0x78, 1 } }, 4, 2)
local machines = Rooms.list(lab, {})
eq(#machines, 1, "one tank")
eq(machines[1].key .. machines[1].w .. machines[1].h, "gleaming_tank33", "three cells wide")
eq(#machines[1].art[5] >= machines[1].art[4], true, "with a run for every row of its drawing")
eq(type(builders["gleaming.tank"]), "function", "and its builder")

-- Goldenrod Harbor's stalls: the keeper's place between the posts is free.
local stall = {}
for x, t in ipairs({ 0x126, 0x127, 0x128, 0x127, 0x128, 0x127, 0x128, 0x129 }) do stall[x - 1] = { t } end
local claimed = {}
made = {}
stubs.gleaming_works.place({ g = room("TILESET_JOHTO_COAST", stall, 4, 4), w = 8, h = 8 },
  function(x, z) return stall[x] and stall[x][z + 1] or 0 end,
  function(x, z, w, h) claimed[#claimed + 1] = x .. z .. w .. h return true end, keep)
eq(made[1] and made[1].kind, "stall", "a stall")
eq(table.concat(claimed, " "), "0084 0423 6423", "its roof and its two posts")
local props = {}
stubs.gleaming_works.install(props, nil, nil, nil)
eq(props.bench, nil, "Papermon's own bench stays its own")

local dir = os.getenv("PAPERMON_DIR")
if dir then
  local sources, missing = Maps.sources(function(file) return slurp(dir .. "/" .. file) end, ours)
  eq(missing, nil, "every edit fits " .. dir)
  for file, source in pairs(sources or {}) do
    eq(type(loadstring(source, file)), "function", file .. " compiles edited")
  end
end

print(("polished_cart_papermonmaps_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
