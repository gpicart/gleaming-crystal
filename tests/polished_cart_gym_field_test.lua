-- Gym battles on a battlefield, in 3D (docs/dev/gym-battlefield-plan.md;
-- cart/runtime/compat/VoxelField.lua, cart/runtime/GymFieldData.lua): the
-- battlefield's data, its map record, the overrides with GYM FIELD on and
-- off, the loader's answer for the cart's map, nothing without the mod's
-- setOverride.  With POKEPORT_POLISHED_CACHE set, the gym ids, the blocks
-- and the map's number are checked against the cache's maps and tilesets,
-- when the 3D is on: the fields are drawn with 3.2.3's blocks
-- (docs/dev/voxel-off.md).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local VoxelField = dofile("cart/runtime/compat/VoxelField.lua")
local Data = VoxelField.Data

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- The data: rectangles of block numbers, the shared court inside them.
eq(Data.id, "CART_GYM_FIELD", "the first version's battlefield, the default")
eq(#Data.fields, 29, "the first version's, Johto's eight, Kanto's eight, Orange's five, the Elite Four's five, Mt. Silver's and Trial Isle's")
local function checkFields()
  local bad, ids, numbers, twice = 0, {}, {}, 0
  for _, f in ipairs(Data.fields) do
    if #f.blocks ~= Data.width * Data.height then bad = bad + 1 end
    for _, b in ipairs(f.blocks) do
      if type(b) ~= "number" or b < 0 or b > 255 or b % 1 ~= 0 then bad = bad + 1 end
    end
    if ids[f.id] or numbers[f.number] then twice = twice + 1 end
    ids[f.id], numbers[f.number] = true, true
    if f.arena ~= Data.court or f.group ~= Data.group or Data.byId[f.id] ~= f then bad = bad + 1 end
  end
  eq(bad, 0, "every field a rectangle of bytes, on the shared court, by its id")
  eq(twice, 0, "no id or map number twice")
end
checkFields()
local a = Data.court
eq(a.shape, "wide", "the wide court")
eq(a.x >= 0 and a.y >= 0 and a.x + 3 <= Data.width * 2 and a.y + 6 <= Data.height * 2, true,
  "the 3 by 6 court is inside the map's cells")

-- The gyms: no id twice.
local seen, twice = {}, 0
for _, g in ipairs(VoxelField.GYMS) do
  if seen[g.id] then twice = twice + 1 end
  seen[g.id] = true
end
eq(twice, 0, "no gym twice")
eq(#VoxelField.GYMS, 31, "Johto's nine gym maps, Kanto's eight, Orange's five, the Elite Four's five, Red's summit and Trial Isle's three rooms")
eq(seen.SILVER_CAVE_ROOM_3, true, "Red's summit, where Cap and Laser fight too")
eq(seen.BLACKTHORN_GYM_1F and seen.BLACKTHORN_GYM_2F and seen.SEAFOAM_GYM, true,
  "both of Blackthorn's floors, Blaine's gym in the Seafoam Islands")
eq(seen.WILLS_ROOM and seen.KOGAS_ROOM and seen.BRUNOS_ROOM and seen.KARENS_ROOM and seen.LANCES_ROOM, true,
  "the Elite Four's five rooms")
eq(seen.FIGHTING_DOJO or seen.BATTLE_TOWER_BATTLE_ROOM, nil, "not the Dojo or the Battle Tower itself")
-- Trial Isle's room and the annex's two, on the tower's own field
-- (docs/dev/trial-isle-entrance-plan.md, decision 4).
for _, g in ipairs(VoxelField.GYMS) do
  if g.id == "CART_TRIAL_ISLE_ROOM" or g.id == "CART_HALL_ROOM" or g.id == "CART_ARCADE_ROOM" then
    eq(g.field .. " " .. tostring(g.template), "CART_GYM_FIELD_TRIAL BATTLE_TOWER_BATTLE_ROOM",
      g.id .. " on the tower's field")
  end
end
eq(seen.CART_TRIAL_ISLE_ROOM and seen.CART_HALL_ROOM and seen.CART_ARCADE_ROOM, true, "Trial Isle's three battle rooms")
local function checkGymFields()
  local unknown, owned = 0, 0
  for _, g in ipairs(VoxelField.GYMS) do
    if g.field and not Data.byId[g.field] then unknown = unknown + 1 end
    if g.field then owned = owned + 1 end
  end
  eq(unknown, 0, "every gym's field is one of the data's")
  eq(owned, 31, "every gym map on its own field")
end
checkGymFields()

-- The map record, from a template.
local template = { id = "GOLDENROD_GYM", tileset = "TILESET_GYM", palette = "PALETTE_DAY", environment = "INDOOR",
  width = 10, height = 9, blocks = { 1, 2, 3 }, objects = { { x = 1 } }, warps = { { x = 2 } },
  bgEvents = { 1 }, coordEvents = { 1 }, scripts = { 1 }, callbacks = { 1 }, connections = { north = {} },
  group = 11, map = 7, objectEventsAddr = 123 }
local maps = { GOLDENROD_GYM = template }
eq(VoxelField.makeMaps(maps), 2, "Goldenrod's two battlefields made (the others' templates are missing)")
eq(VoxelField.makeMaps(maps), 0, "once")
eq(maps.CART_GYM_FIELD_GOLDENROD and maps.CART_GYM_FIELD_GOLDENROD.map, 43, "Whitney's, with its number")
local First = Data.byId.CART_GYM_FIELD
local def = maps.CART_GYM_FIELD
eq(def.id, "CART_GYM_FIELD", "its id")
eq(def.tileset, "TILESET_GYM", "the template's tileset")
eq(def.palette, "PALETTE_DAY", "the template's colours")
eq(def.width .. "x" .. def.height, First.width .. "x" .. First.height, "the battlefield's size")
eq(#def.blocks, #First.blocks, "the battlefield's blocks")
eq(def.blocks[1], First.blocks[1], "the first block")
eq(def.blocks ~= First.blocks, true, "a copy of the data's blocks")
eq(#def.objects + #def.warps + #def.bgEvents + #def.coordEvents + #def.scripts + #def.callbacks, 0,
  "nobody, no warp, no event, no script")
eq(next(def.connections), nil, "no connection")
eq(def.group .. ":" .. def.map, "11:40", "a number of its own")
eq(def.objectEventsAddr, nil, "no ROM object address")
eq(#template.objects, 1, "the template untouched")
eq(VoxelField.makeMaps({}), 0, "no template, no map")

-- The Elite Four's fields wear their room's special colours (Polished picks
-- them by map number); the gyms' keep their field's number.
eq(def.paletteGroup, nil, "a field without roomColours: no other map's colours")
local coloured = {}
for _, f in ipairs(Data.fields) do if f.roomColours then coloured[#coloured + 1] = f.template end end
eq(table.concat(coloured, ","), "BLACKTHORN_GYM_1F,CERULEAN_GYM,FUCHSIA_GYM,SAFFRON_GYM,VIRIDIAN_GYM,"
  .. "WILLS_ROOM,KOGAS_ROOM,BRUNOS_ROOM,KARENS_ROOM,LANCES_ROOM,SILVER_CAVE_ROOM_3",
  "the maps Polished colours by number, and Mt. Silver's cave colours")
local will = VoxelField.newMap({ WILLS_ROOM = { id = "WILLS_ROOM", tileset = "TILESET_GYM", group = 16, map = 4,
  blocks = {} } }, Data.byId.CART_GYM_FIELD_WILL)
eq(will and (will.paletteGroup .. ":" .. will.paletteMap .. " " .. will.group .. ":" .. will.map), "16:4 11:61",
  "Will's field: his room's colours, its own number")
local MapPalettes = dofile("cart/runtime/MapPalettes.lua")
local rule = { selector = "map", group = 16, map = 4, type = "single", source = "x" }
eq(MapPalettes.specialRule({ special = { rule } }, will, "DAY"), rule, "the room's special rule matches the field")

-- The overrides: on, every gym to the battlefield; off, dropped.
local set = {}
local function setOverride(id, entry) set[id] = entry end
eq(VoxelField.sync(setOverride, true), 31, "thirty-one entries set")
eq(set.SILVER_CAVE_ROOM_3 and set.SILVER_CAVE_ROOM_3.map, "CART_GYM_FIELD_SILVER", "Red's summit on its own")
local e = set.VIOLET_GYM
eq(e and e.map, "CART_GYM_FIELD_VIOLET", "Violet's gym fights on its own battlefield")
eq(set.BLACKTHORN_GYM_2F and set.BLACKTHORN_GYM_2F.map, "CART_GYM_FIELD_BLACKTHORN", "Clair's floors share one")
eq(set.PEWTER_GYM and set.PEWTER_GYM.map, "CART_GYM_FIELD_PEWTER", "Brock's on his own")
eq(e and (e.x .. "," .. e.y .. "," .. e.shape .. "," .. e.turn .. "," .. tostring(e.cam)),
  a.x .. "," .. a.y .. ",wide," .. a.turn .. "," .. tostring(a.cam), "on the data's court")
eq(set.SEAFOAM_GYM and set.SEAFOAM_GYM.map, "CART_GYM_FIELD_SEAFOAM", "Blaine's too")
eq(set.SHAMOUTI_GYM and set.SHAMOUTI_GYM.map, "CART_GYM_FIELD_SHAMOUTI", "Rudy's cart gym on its own")
eq(set.LIGHTNING_ISLAND_ROOF and set.LIGHTNING_ISLAND_ROOF.map, "CART_GYM_FIELD_LIGHTNING_ISLAND",
  "Cissy's roof on its own")
eq(set.ICE_ISLAND_ROOF and set.ICE_ISLAND_ROOF.map, "CART_GYM_FIELD_ICE_ISLAND",
  "Drake's roof on its own (his trainers too)")
eq(VoxelField.sync(setOverride, false), 0, "none set with OFF")
eq(next(set), nil, "every entry dropped")

-- The loader: the cart's id is built, every other goes to the engine's.
local engine = {}
local MapLoader = { load = function(_, id) engine[#engine + 1] = id return "engine:" .. id end }
local builds = 0
local built = { id = "CART_GYM_FIELD" }
local function build(id)
  builds = builds + 1
  return id == "CART_GYM_FIELD" and built or nil
end
eq(VoxelField.wrapLoader(MapLoader, build), true, "the loader wrapped")
eq(VoxelField.wrapLoader(MapLoader, build), false, "once")
eq(MapLoader.load({}, "CART_GYM_FIELD"), built, "the battlefield is the cart's map")
eq(MapLoader.load({}, "PALLET_TOWN"), "engine:PALLET_TOWN", "another id is the engine's")
eq(#engine, 1, "the engine asked once")
eq(builds, 1, "the builder only asked for the battlefield")
MapLoader.load({}, "CART_GYM_FIELD_VIOLET")
eq(builds .. "," .. #engine, "2,2", "a field the builder cannot make goes to the engine")

-- The builder: one map per record, built again when the record changes.
local news = 0
local GMap = { new = function(d, t) news = news + 1 return { def = d, tileset = t } end }
local world = { maps = { CART_GYM_FIELD = def }, tilesets = { TILESET_GYM = { id = "T" } } }
local game = { world = world }
local b = VoxelField.builder(function() return game end, GMap)
local m1 = b("CART_GYM_FIELD")
eq(m1 and m1.def, def, "built from the world's record")
eq(m1.tileset, world.tilesets.TILESET_GYM, "with the world's tileset")
eq(b("CART_GYM_FIELD"), m1, "kept")
eq(news, 1, "built once")
world.maps.CART_GYM_FIELD = VoxelField.newMap({ GOLDENROD_GYM = template }, First)
eq(b("CART_GYM_FIELD") ~= m1, true, "built again for a new record")
eq(b("NOWHERE"), nil, "nothing for a map the world has not")
game.world = nil
eq(b("CART_GYM_FIELD"), nil, "nothing without a world")

-- The search: the option read before each one.
local option = true
local finds = {}
local BA = { setOverride = setOverride }
BA.find = function() finds[#finds + 1] = set.VIOLET_GYM ~= nil return "arena" end
eq(VoxelField.wrapFind(BA, function() return option end), true, "the search wrapped")
eq(VoxelField.wrapFind(BA, function() return option end), false, "once")
eq(BA.find({ id = "VIOLET_GYM" }), "arena", "the mod's answer")
eq(finds[1], true, "GYM FIELD on: the entry is there for the search")
option = false
BA.find({ id = "VIOLET_GYM" })
eq(finds[2], false, "OFF: the entry is gone at the next battle")
local BA2 = { setOverride = setOverride, find = function() return set.VIOLET_GYM ~= nil end }
VoxelField.wrapFind(BA2, function() error("no save") end)
eq(BA2.find(), true, "an option that cannot be read is the default, ON")
eq(VoxelField.wrapFind({ find = function() end }, function() return true end), false,
  "nothing without setOverride")

-- install: nothing but the map without the mod's setOverride.
local said = {}
local Log = { say = function(fmt, ...) said[#said + 1] = fmt:format(...) end }
local V = { require = function() return { find = function() end } end }
eq(VoxelField.install(V, {}, {}, Log), false, "not installed without setOverride")
eq(VoxelField.state.reason ~= nil and said[1]:find("own floor", 1, true) ~= nil, true, "said once, with why")

-- Against the cache: the ids are maps, the blocks the tileset's, the
-- number free.
-- The gyms whose field is not made from their own record (Clair's 2F
-- shares her 1F's).
local function notOwn()
  local own = {}
  for _, g in ipairs(VoxelField.GYMS) do
    local f = g.field and VoxelField.Data.byId[g.field]
    if f and f.template ~= (g.template or g.id) and f.template ~= "BLACKTHORN_GYM_1F" then own[#own + 1] = g.id end
  end
  return own
end
local function againstCache(root)
  local cmaps = dofile(root .. "/data/generated/maps.lua")
  local missing = {}
  for _, g in ipairs(VoxelField.GYMS) do
    if not cmaps[g.template or g.id] then missing[#missing + 1] = g.id end
  end
  eq(table.concat(missing, ","), "", "every gym id (or its cart map's template) is a map of the ROM")
  local tpl = cmaps[First.template]
  eq(tpl and tpl.tileset, "TILESET_GYM", "the first version's template is on the gym tileset")
  eq(tpl and tpl.palette, "PALETTE_DAY", "in day colours")
  local tilesets = dofile(root .. "/data/generated/tilesets.lua")
  -- The cart's added blocks go in as the conversion adds them (the balls).
  local Tilesets = dofile("cart/runtime/Tilesets.lua")
  Tilesets.addBlocks(tilesets)
  local noBall = {}
  for _, f in ipairs(VoxelField.Data.fields) do
    local ts = cmaps[f.template] and tilesets[cmaps[f.template].tileset]
    local top, bottom = f.blocks[4 * f.width + 5], f.blocks[5 * f.width + 5]
    local gymBall = (top == 0x40 and bottom == 0x41) or (top == 0x42 and bottom == 0x43)
    local added = false
    for _, spec in ipairs(Tilesets.EXTRA_BLOCKS[cmaps[f.template].tileset] or {}) do
      if spec.id == top and spec.tiles[1].ball and spec.tiles[1].ball[1] == Tilesets.BALL.top then added = true end
    end
    -- Trial Isle's: the Battle Tower room's own big ball, its four blocks.
    local towerBall = cmaps[f.template].tileset == "TILESET_BATTLE_TOWER_INSIDE" and top == 0x16
      and bottom == 0x1a and f.blocks[4 * f.width + 6] == 0x17 and f.blocks[5 * f.width + 6] == 0x1b
    if not ((gymBall and cmaps[f.template].tileset == "TILESET_GYM") or (added and ts.blocks[bottom + 1])
        or towerBall) then
      noBall[#noBall + 1] = f.id
    end
  end
  eq(table.concat(noBall, ","), "", "a Poke Ball in the middle of every field (gpicart 2026-11-20)")
  local over, blocked, taken = {}, {}, {}
  for _, f in ipairs(VoxelField.Data.fields) do
    local t = cmaps[f.template]
    local ts = t and tilesets[t.tileset]
    local count = ts and #ts.blocks or 0
    for _, blk in ipairs(f.blocks) do
      if blk >= count then over[#over + 1] = f.id break end
    end
    -- the court's cells: floor (collision 0) or ice (0x23) in every quarter
    for cy = a.y, a.y + 5 do
      for cx = a.x, a.x + 2 do
        local blk = f.blocks[math.floor(cy / 2) * f.width + math.floor(cx / 2) + 1]
        local quad = ts and blk and ts.collision[blk + 1]
        local c = quad and quad[(cy % 2) * 2 + cx % 2 + 1]
        if c ~= 0 and c ~= 0x23 then blocked[f.id] = true end
      end
    end
    for id, d in pairs(cmaps) do
      if d.group == f.group and d.map == f.number then taken[#taken + 1] = f.id .. ":" .. id end
    end
  end
  local own = notOwn()
  eq(table.concat(over, ","), "", "every block is one of its tileset's")
  eq(next(blocked), nil, "the court is floor or ice in every field")
  eq(table.concat(taken, ","), "", "no ROM map has a battlefield's number")
  eq(table.concat(own, ","), "", "each field made from its own gym's record")
end
local root = os.getenv("POKEPORT_POLISHED_CACHE")
local shipped = dofile("cart/runtime/compat/Voxel.lua").ENABLED
if root and shipped then againstCache(root)
else print("no POKEPORT_POLISHED_CACHE, or the 3D off: the cache's maps skipped") end

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
