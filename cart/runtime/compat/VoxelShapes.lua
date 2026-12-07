-- The cart's own 3D shapes for Polished's tilesets, in the
-- format of Gmarc's Gen 2 Voxel Mod's extension API
-- (docs/dev/phase23-plan.md, "PR 2, the numbers and the format").
--
-- One file per tileset in runtime/voxel/, written by us from Polished's
-- sheets and 3D screenshots (none of the mod's data).  A file is keyed by
-- the SOURCE tile of Polished's sheet (bank * 256 + VRAM tile, as
-- Tilesets.sheetIndex), which does not move when the cart renumbers:
--
--   return {
--     classes = { gleaming_tall_roof = { base = "roof", height = 28, art = "top" } },
--     pins = { tree = { 0x21, 0x22 }, fence = { 0x4a }, gleaming_tall_roof = { 0x0a } },
--     settings = { heights = { wall = 16 } },   -- optional, class-keyed only
--   }
--
-- `pins` names the mod's own classes (tree, roof, wall, fence, sign,
-- ledge, cliff, water, ...) or the file's `classes`, which must start with
-- "gleaming_".  A source tile is in one class at most.  The conversion
-- (Tilesets.plan) gives the pinned tiles the low ids; Voxel.register turns
-- the source tiles into those ids per tileset record and its roof variants.
local VoxelShapes = {}

local here = ((...) or "cart.runtime.compat.VoxelShapes"):match("^(.-)[^%.]+$")
local root = here:gsub("compat%.$", "") .. "voxel."

VoxelShapes.CLASS_PREFIX = "gleaming_"
-- Class-keyed settings the API takes on a tileset entry and that need no
-- tile translation.  Tile-keyed ones (when_above, prop_ground...) are left
-- out until a tileset needs them.
-- (`border_blocks`: map id -> false, a map that takes no border block)
VoxelShapes.SETTINGS = { heights = true, art = true, planter_spray = true,
  bookcase_relief = true, bookcase_backfill = true, border_blocks = true,
  when_above = true, when_below = true }

-- Tileset id -> file in runtime/voxel/.  A tileset not listed keeps the
-- mod's fallback (collision: flat, water, 16 px blocks).
VoxelShapes.FILES = {
  TILESET_JOHTO_TRADITIONAL = "johto_traditional",
  TILESET_JOHTO_HOUSE = "johto_house",
  TILESET_LAB = "lab",
  -- PR 3: the other outdoor tilesets and the common interiors.
  TILESET_JOHTO_MODERN = "johto_modern",
  TILESET_JOHTO_OVERCAST = "johto_overcast",
  TILESET_ECRUTEAK_SHRINE = "ecruteak_shrine",
  TILESET_BATTLE_TOWER_OUTSIDE = "battle_tower_outside",
  TILESET_KANTO = "kanto",
  TILESET_INDIGO_PLATEAU = "indigo_plateau",
  TILESET_FOREST = "forest",
  TILESET_PARK = "park",
  TILESET_SHAMOUTI_ISLAND = "shamouti_island",
  TILESET_SAFARI_ZONE = "safari_zone",
  TILESET_POKECENTER = "pokecenter",
  TILESET_POKECOM_CENTER = "pokecom_center",
  TILESET_MART = "mart",
  TILESET_KANTO_HOUSE = "kanto_house",
  TILESET_GATE = "gate",
  TILESET_TRADITIONAL_HOUSE = "traditional_house",
  -- Playtest (2026-11-17): staircases his pairing does not reach.
  TILESET_FACILITY = "facility",
  TILESET_GAME_CORNER = "game_corner",
  TILESET_CELADON_MANSION = "celadon_mansion",
  -- Playtest (2026-11-18): the Battle Tower's and Battle Factory's lobbies.
  TILESET_BATTLE_TOWER_INSIDE = "battle_tower_inside",
  TILESET_BATTLE_FACTORY = "battle_factory",
  TILESET_HOTEL = "hotel",
  -- Playtest (2026-11-18): the ports' sea rocks and dock planks.
  TILESET_PORT = "port",
  -- Auto audits PR 3: Fuchsia Gym's invisible walls.
  TILESET_UNDERGROUND = "underground",
  -- 3D suspects review (2026-11-19): Snowtop's snow, Fire Island's lava.
  TILESET_SNOWTOP_MOUNTAIN = "snowtop_mountain",
  TILESET_QUIET_CAVE = "quiet_cave",
  -- 3D shape audit (2026-11-20): Ice Island's snow.
  TILESET_ICE_PATH = "ice_path",
  -- The pools' water (2026-11-20).
  TILESET_GYM = "gym",
  -- Tall grass the mod drew flat (playtest 2026-11-27).
  TILESET_FARAWAY_ISLAND = "faraway_island",
  TILESET_VALENCIA_ISLAND = "valencia_island",
  -- 2D vs 3D audit (2026-12-01): Cinnabar Volcano's lava.
  TILESET_CAVE = "cave",
  TILESET_SPROUT_TOWER = "sprout_tower",
  -- 2D vs 3D audit of Celadon University (2026-12-02).
  TILESET_MUSEUM = "museum",
  -- Playtest (2026-12-03): the Pokemon Mansion's walls and statues.
  TILESET_POKEMON_MANSION = "pokemon_mansion",
}

-- The shape file of `tilesetId` (a base id: "TILESET_LAB"), or nil.
local loaded = {}
function VoxelShapes.load(tilesetId, loader)
  local file = VoxelShapes.FILES[tilesetId]
  if not file then return nil end
  if loaded[tilesetId] == nil then
    loaded[tilesetId] = (loader or require)(root .. file)
  end
  return loaded[tilesetId]
end

-- A shape file's problems, as a list of strings (empty when it is fine).
-- `builtin(name)` says whether the mod has a class of that name; without it
-- only the file's own classes are checked by name.
function VoxelShapes.check(shape, builtin)
  local problems = {}
  local function bad(fmt, ...) problems[#problems + 1] = fmt:format(...) end
  if type(shape) ~= "table" then bad("not a table") return problems end
  local classes = shape.classes or {}
  for name, def in pairs(classes) do
    if type(name) ~= "string" or name:sub(1, #VoxelShapes.CLASS_PREFIX) ~= VoxelShapes.CLASS_PREFIX then
      bad("class %s does not start with %s", tostring(name), VoxelShapes.CLASS_PREFIX)
    end
    if type(def) ~= "table" or type(def.base) ~= "string" or type(def.height) ~= "number" then
      bad("class %s needs a base and a height", tostring(name))
    end
  end
  local seen = {}
  for class, tiles in pairs(shape.pins or {}) do
    if not classes[class] and builtin and not builtin(class) then bad("unknown class %s", tostring(class)) end
    if type(tiles) ~= "table" then bad("pins of %s are not a list", tostring(class)) else
      for _, tile in ipairs(tiles) do
        local plain = type(tile) == "number" and tile % 0x1000 or nil
        -- (PALETTE * (palette + 1) + source: that tile in one palette only)
        local rest = type(tile) == "number" and tile % VoxelShapes.PALETTE or nil
        if type(tile) ~= "number" or tile % 1 ~= 0 or tile < 0 or tile > VoxelShapes.PALETTE * 9
          or rest > 0x1000 + 511 or plain > 511 then
          bad("%s: %s is not a source tile", tostring(class), tostring(tile))
        elseif seen[tile] then
          bad("source tile 0x%03x is in %s and %s", tile, seen[tile], tostring(class))
        else
          seen[tile] = class
        end
      end
    end
  end
  for key in pairs(shape.settings or {}) do
    if not VoxelShapes.SETTINGS[key] then bad("setting %s is not taken", tostring(key)) end
  end
  return problems
end

-- PR 6: Gmarc's authored models, reused where Polished draws the same
-- (runtime/voxel/reuse.lua, written by tools/voxel_reuse.py): Polished
-- tileset -> { { from = Crystal tileset, tiles = { [Crystal tile] = source
-- tile } } }.  The models themselves are read from the installed mod.
-- An entry may also carry `only` (the one model of his it
-- takes) and `suffix` (added to that model's id), so one model of his can
-- stand on a second drawing of the same tileset (Viridian Forest's tree
-- beside Ilex's), `anyMap` (his model's `map` dropped, so it stands
-- on every map that draws it), `drawn` (the model, in each colour, only
-- on the records whose maps draw it: VoxelShapes.models' `drawnSet`) and
-- `topGrid` (reusedModels).
VoxelShapes.MIRRORED = 0x1000
-- A pin of PALETTE * (palette + 1) + source names that tile drawn in that
-- palette only, over the tile's plain pin (2D vs 3D audit, 2026-12-01:
-- Johto modern's $1b is the inside of the big flat roofs in the roof
-- palette and the middle of Stormy Beach's puddles in another; pinned
-- `roof`, each puddle stood as a 32 px pillar in the sand).
VoxelShapes.PALETTE = 0x10000
local reuse
function VoxelShapes.reuse(loader)
  if reuse == nil then
    local ok, t = pcall(loader or require, root .. "reuse")
    reuse = ok and type(t) == "table" and t or {}
  end
  return reuse
end

-- PR 7: the house drawings the cart builds its own models of.  They are
-- the ROM's, so they are not in the repository (the audit's M5): Convert.lua
-- finds them in the cache at every boot (voxel/HouseScan.lua) and sets them
-- here before anything reads them.  A test passes a loader for a module
-- named "...houses" instead.
local houses
-- Playtest (2026-11-18): record id -> the maps drawing that record, as
-- grids of HouseScan's keys (Convert.drawnMaps, set at boot from the
-- cache's maps); nil before.  VoxelShapes.drawn gives, for a record, a test
-- of whether one of its maps draws a grid of the record's tile ids.
local drawnMaps
-- `keys` (rows of keys) stands somewhere in the map grid `g`.
local function at(g, keys, x, y)
  local gw = g.w
  for r = 1, #keys do
    local base = (y + r - 1) * gw + x
    for c = 1, #keys[r] do
      if g[base + c] ~= keys[r][c] then return false end
    end
  end
  return true
end
local function findGrid(g, keys)
  local gw, h, w, first = g.w, #keys, #keys[1], keys[1][1]
  for y = 0, math.floor(#g / gw) - h do
    for x = 0, gw - w do
      if g[y * gw + x + 1] == first and at(g, keys, x, y) then return true end
    end
  end
  return false
end
function VoxelShapes.setDrawn(t)
  drawnMaps = type(t) == "table" and t or nil
end
-- `top` (rows of keys) stands just above (x, y), its palettes aside: a
-- roof is often coloured apart from its front.
local function under(g, top, x, y)
  local gw = g.w
  if y - #top < 0 then return false end
  for r = 1, #top do
    local base = (y - #top + r - 1) * gw + x
    for c = 1, #top[r] do
      local k = g[base + c]
      if not k or k - k % 8 ~= top[r][c] - top[r][c] % 8 then return false end
    end
  end
  return true
end
-- Playtest (2026-11-18): whether a map is one for a model whose drawing
-- has `top` above it (his gatehouse: a front, its roof as topRows): a
-- front stands under that roof or on the map's top edge (the roof on the
-- map above), or the roof alone ends on its bottom edge (the front on the
-- map below).  The mod matches the front alone, and Goldenrod draws that
-- front again on a house under its own roof: VoxelShapes.models puts that
-- house before these copies (guardHouses), so it claims its front first.
local function roofedOn(g, keys, top)
  local gw, h, w, first = g.w, #keys, #keys[1], keys[1][1]
  local gh = math.floor(#g / gw)
  for y = 0, gh - h do
    for x = 0, gw - w do
      if g[y * gw + x + 1] == first and at(g, keys, x, y) and (y == 0 or under(g, top, x, y)) then return true end
    end
  end
  for x = 0, gw - w do
    if under(g, top, x, gh) then return true end
  end
  return false
end
function VoxelShapes.drawn(recordId, record)
  local maps = drawnMaps and drawnMaps[recordId]
  if not (type(record) == "table" and record.sources) then return nil end
  maps = maps or {}
  local function keyOf(id)
    local a = record.tileAttrs and record.tileAttrs[id + 1] or {}
    local source = record.sources[id + 1]
    return source and source * 256 + ((a.palette or 1) - 1) + (a.xFlip and 0x20 or 0) + (a.yFlip and 0x40 or 0)
      + (a.priority and 0x80 or 0)
  end
  local function keysOf(rows)
    local keys = {}
    for r, row in ipairs(rows) do
      keys[r] = {}
      for c, id in ipairs(row) do
        keys[r][c] = keyOf(id)
        if keys[r][c] == nil then return nil end
      end
    end
    return keys
  end
  -- Without `top`: whether a map draws `rows`.  With it: the ids of the
  -- maps `roofedOn` takes (a list, maybe empty).
  return function(rows, top)
    local keys, topKeys = keysOf(rows), top and keysOf(top)
    if top then
      local ids = {}
      for _, g in ipairs(maps) do
        if keys and topKeys and g.id and roofedOn(g, keys, topKeys) then ids[#ids + 1] = g.id end
      end
      table.sort(ids)
      return ids
    end
    if not keys then return false end
    for _, g in ipairs(maps) do
      if findGrid(g, keys) then return true end
    end
    return false
  end
end

function VoxelShapes.setHouses(t)
  houses = type(t) == "table" and t or {}
end
function VoxelShapes.houses(loader)
  if houses == nil then
    if not loader then return {} end
    local ok, t = pcall(loader, root .. "houses")
    houses = ok and type(t) == "table" and t or {}
  end
  return houses
end

-- Playtest (2026-11-16): the cart's own models of a few drawings no model
-- of Gmarc's fits (runtime/voxel/props.lua, compat/VoxelProps.lua).
-- Playtest (2026-11-17): a prop's `tilesets` names the other tilesets that
-- draw the same drawing with the same source tiles; it is added to their
-- lists too (after their own), so one entry fixes it everywhere.
function VoxelShapes.expandProps(t)
  local out = {}
  for id, list in pairs(t) do
    out[id] = {}
    for _, prop in ipairs(list) do out[id][#out[id] + 1] = prop end
  end
  local ids = {}
  for id in pairs(t) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    for _, prop in ipairs(t[id]) do
      for _, other in ipairs(prop.tilesets or {}) do
        out[other] = out[other] or {}
        table.insert(out[other], prop)
      end
    end
  end
  return out
end

local props
function VoxelShapes.props(loader)
  if props == nil then
    local ok, t = pcall(loader or require, root .. "props")
    props = ok and type(t) == "table" and VoxelShapes.expandProps(t) or {}
  end
  return props
end

-- The maps each prop is never stamped on (props.lua's `notOn`), by the
-- model's id: { ["gleaming_prop_" .. id] = { [map id] = true } }.
-- And where a prop stands on a map of voxel/mountain_levels.lua
-- (props.lua's `foot`): "front", on the floor in front of its grid, for a
-- piece of a face (compat/VoxelLevels.lift; by default the floor under its
-- middle): { ["gleaming_prop_" .. id] = foot }.
local notOn, feet, openFloors
function VoxelShapes.feet(loader)
  VoxelShapes.notOn(loader)
  return feet
end
-- The props whose floor is the ground at their feet, water included
-- (`openFloor`, compat/VoxelTreeGround.open): model id -> true.
function VoxelShapes.openFloors(loader)
  VoxelShapes.notOn(loader)
  return openFloors
end
function VoxelShapes.notOn(loader)
  if notOn == nil then
    notOn, feet, openFloors = {}, {}, {}
    local ok, t = pcall(loader or require, root .. "props")
    for _, list in pairs(ok and type(t) == "table" and t or {}) do
      for _, prop in ipairs(type(list) == "table" and list or {}) do
        if type(prop) == "table" and prop.notOn then
          local set = {}
          for _, m in ipairs(prop.notOn) do set[m] = true end
          notOn["gleaming_prop_" .. tostring(prop.id)] = set
        end
        if type(prop) == "table" and prop.foot then feet["gleaming_prop_" .. tostring(prop.id)] = prop.foot end
        if type(prop) == "table" and prop.openFloor then openFloors["gleaming_prop_" .. tostring(prop.id)] = true end
      end
    end
  end
  return notOn
end

-- Playtest (2026-11-16): Gmarc's per-tile classes, for the Polished tiles
-- that draw the same as the Crystal tiles he pinned (runtime/voxel/
-- inherit.lua, written by tools/voxel_reuse.py): Polished tileset -> { {
-- from = Crystal tileset, tiles = { [source tile] = Crystal tile } } }.  His
-- classes and tile-keyed settings are read from the installed mod
-- (VoxelShapes.inherited); the cart's own pins win over them.
local inherit
function VoxelShapes.inherit(loader)
  if inherit == nil then
    local ok, t = pcall(loader or require, root .. "inherit")
    inherit = ok and type(t) == "table" and t or {}
  end
  return inherit
end

local function addGrids(set, list, toSource)
  for _, item in ipairs(list or {}) do
    for _, row in ipairs(item.tiles or {}) do
      -- (A name: a drawn tile, HouseArt.lua; Tilesets.plan shapes it.)
      for _, t in ipairs(row) do
        if type(t) == "number" then set[toSource(t)] = true end
      end
    end
  end
end
local function plainSource(t) return t % VoxelShapes.MIRRORED end
local function keySource(key) return math.floor(key / 256) end

-- The set of source tiles of `tilesetId` that have a shape or are in a
-- reused or generated model, for Tilesets.plan; nil when there is none.
function VoxelShapes.sourcesFor(tilesetId, loader)
  local shape = VoxelShapes.load(tilesetId, loader)
  local reused = VoxelShapes.reuse(loader)[tilesetId]
  local drawn = VoxelShapes.houses(loader)[tilesetId]
  local inherited = VoxelShapes.inherit(loader)[tilesetId]
  local own = VoxelShapes.props(loader)[tilesetId]
  if not (shape or reused or drawn or inherited or own) then return nil end
  local set = {}
  addGrids(set, own, plainSource)
  for _, from in ipairs(inherited or {}) do
    for source in pairs(from.tiles or {}) do set[source] = true end
  end
  for _, tiles in pairs(shape and shape.pins or {}) do
    for _, tile in ipairs(tiles) do set[plainSource(tile)] = true end
  end
  for _, from in ipairs(reused or {}) do
    for _, source in pairs(from.tiles or {}) do set[plainSource(source)] = true end
    for _, row in ipairs(from.grid or {}) do
      for _, source in ipairs(row) do set[plainSource(source)] = true end
    end
  end
  addGrids(set, drawn, keySource)
  return set
end

-- The tilesets with a shape file or reused models, sorted.
function VoxelShapes.ids(loader)
  local seen, ids = {}, {}
  for id in pairs(VoxelShapes.FILES) do seen[id] = true end
  for id in pairs(VoxelShapes.reuse(loader)) do seen[id] = true end
  for id in pairs(VoxelShapes.houses(loader)) do seen[id] = true end
  for id in pairs(VoxelShapes.inherit(loader)) do seen[id] = true end
  for id in pairs(VoxelShapes.props(loader)) do seen[id] = true end
  for id in pairs(seen) do ids[#ids + 1] = id end
  table.sort(ids)
  return ids
end

-- Gmarc's models of the Crystal tilesets `record`'s tileset reuses, with
-- the record's tile numbers in them.  `modelsOf(crystalId)` gives the mod's
-- list (profileExtensions:current().buildings).  A model with a tile the
-- table has no number for, or whose number is over 255, is left out.
-- Returns the list and how many were left out.
-- The fields the API takes on a model (ProfileExtensions' validateAsset),
-- and the mod's own ones that can be dropped without changing the model.
VoxelShapes.MODEL_FIELDS = { id = true, tiles = true, topRows = true, map = true, groundTile = true,
  surfaces = true, voxelEdits = true, cutFloor = true, support = true, border = true, lodTree = true }
VoxelShapes.MODEL_IGNORED = { sourceAsset = true }
local function copy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = copy(x) end
  return t
end
-- Playtest (2026-11-24): a model's surfaces and voxel edits are shared, not
-- copied.  Nothing in the cart changes them, and the mod copies what it is
-- given (ProfileExtensions' register).  Copying them for every reused model
-- and every colour and map copy of it took seconds of each boot.
VoxelShapes.SHARED_FIELDS = { surfaces = true, voxelEdits = true }
local function copyFields(m)
  local t = {}
  for k, x in pairs(m) do
    if VoxelShapes.SHARED_FIELDS[k] then t[k] = x else t[k] = copy(x) end
  end
  return t
end
-- Gmarc's models one reuse entry names, numbered for the record: appended
-- to `out`; returns how many were left out.
-- The palettes other than each source's first that a model's tiles are
-- also drawn in (sorted): Polished draws one tile in two colours (the
-- Centers' blue and yellow cushions), each its own id.
local function otherPalettes(rows, from, ids)
  local set, list = {}, {}
  -- Playtest (2026-11-18): a positional row's grid holds the sources
  -- themselves (Polished's gym statue: its head drawn in a second palette,
  -- its pedestal in the first; a tile with no copy in that palette keeps
  -- its first one).
  local positional = from.grid ~= nil
  for _, row in ipairs((positional and from.grid) or rows or {}) do
    for _, cid in ipairs(row) do
      local source
      if positional then source = cid < VoxelShapes.MIRRORED and cid or nil else source = from.tiles[cid] end
      for palette in pairs(source and ids.byPalette[source] or {}) do
        if not set[palette] then set[palette] = true; list[#list + 1] = palette end
      end
    end
  end
  table.sort(list)
  return list
end

-- `m` again under "<id>_pal<p>" for each palette p whose grid `gridIn(p)`
-- gives.
local function paletteVariants(m, model, palettes, gridIn, out)
  for _, p in ipairs(palettes) do
    local tiles = gridIn(p)
    if tiles then
      local v = copyFields(m)
      v.id, v.tiles = tostring(m.id) .. "_pal" .. p, tiles
      if model.groundTile ~= nil then v.groundTile = m.groundTile end
      out[#out + 1] = v
    end
  end
end

-- A model with topRows under a `drawn` entry: a copy, in each colour, for
-- each map `drawn` takes for it, tied to that map ("<id>[_pal<p>]@<map>").
local function onRoofedMaps(m, model, palettes, gridIn, drawn, out, roofed)
  local function place(id, tiles, top)
    for _, map in ipairs(drawn(tiles, top) or {}) do
      local v = copyFields(m)
      v.id, v.map, v.tiles, v.topRows = id .. "@" .. map, map, tiles, top
      if model.groundTile ~= nil then v.groundTile = m.groundTile end
      out[#out + 1] = v
      roofed[#roofed + 1] = v
    end
  end
  place(tostring(m.id), m.tiles, m.topRows)
  for _, p in ipairs(palettes) do
    local tiles, top = gridIn(p)
    if tiles and top then place(tostring(m.id) .. "_pal" .. p, tiles, top) end
  end
end

-- His model's API fields, under the entry's suffix.
local function copyModel(model, from)
  local m = {}
  for key in pairs(VoxelShapes.MODEL_FIELDS) do
    m[key] = VoxelShapes.SHARED_FIELDS[key] and model[key] or copy(model[key])
  end
  if from.suffix and m.id ~= nil then m.id = tostring(m.id) .. from.suffix end
  -- Playtest (2026-11-18): `anyMap` drops his model's map (his Route
  -- 29/46 gate is tied to Route 29; Polished draws it at every gate).
  if from.anyMap then m.map = nil end
  return m
end

-- A model that leans on the mod's own passes (a roof it reshapes, a claim
-- with nothing drawn) or has no surface is the mod's alone.
local function takes(model)
  if not (type(model.surfaces) == "table" and #model.surfaces > 0) then return false end
  for key in pairs(model) do
    if not VoxelShapes.MODEL_FIELDS[key] and not VoxelShapes.MODEL_IGNORED[key] then return false end
  end
  return true
end

-- `rows` of source tiles as ids (`idOf`), or nil when one has none.
local function bySource(rows, idOf)
  local g = {}
  for r, row in ipairs(rows) do
    g[r] = {}
    for c, source in ipairs(row) do
      g[r][c] = idOf(source)
      if not g[r][c] then return nil end
    end
  end
  return g
end

local function reusedModels(from, models, ids, out, seen, drawn, roofed)
  local palette
  local function idOf(source)
    local id
    -- Phase 32, PR 11: a source over MIRRORED is that tile drawn
    -- X-flipped (Shamouti's trees).
    if source and source >= VoxelShapes.MIRRORED then
      id = ids.mirrored[source - VoxelShapes.MIRRORED]
    else
      id = source and (palette and ids.byPalette[source] and ids.byPalette[source][palette] or ids.newId[source])
    end
    if id == nil or id > 255 then return nil end
    return id
  end
  local function number(cid) return idOf((from.tiles or {})[cid]) end
  -- `from.grid` (optional): his model's grid as Polished draws it, source
  -- tile by position, where one of his tiles is two of Polished's (the
  -- Centers' healing machine repeats a tile Polished mirrors).
  local function grid(rows)
    local g = {}
    local positional = from.grid ~= nil
    if positional then
      if #from.grid ~= #rows then return nil end
      rows = from.grid
    end
    for r, row in ipairs(rows) do
      g[r] = {}
      for c, cid in ipairs(row) do
        local id
        if positional then id = idOf(cid) else id = number(cid) end
        if not id then return nil end
        g[r][c] = id
      end
    end
    return g
  end
  -- `from.topGrid` (optional): the drawing above his model's tiles as
  -- Polished draws it there, sources by position, in place of his topRows
  -- (his gatehouse under the Pokemon League gates' own roof).
  local function top(model)
    return from.topGrid and bySource(from.topGrid, idOf) or grid(model.topRows)
  end
  local left = 0
  for _, model in ipairs(models or {}) do
    if from.only and model.id ~= from.only then goto next end
    local m = copyModel(model, from)
    m.tiles = type(model.tiles) == "table" and grid(model.tiles) or nil
    local ok = m.tiles ~= nil and takes(model)
    if ok and model.topRows then
      m.topRows = top(model)
      ok = m.topRows ~= nil
    end
    if ok and model.groundTile ~= nil then m.groundTile = number(model.groundTile) end
    -- `drawn` entries: only the copies (this colour, the others below)
    -- the record's maps draw.
    local wanted = (from.drawn and drawn) or function() return true end
    if ok and not seen[tostring(m.id)] and m.topRows and from.drawn and drawn then
      seen[tostring(m.id)] = true
      onRoofedMaps(m, model, otherPalettes(model.tiles, from, ids), function(p)
        palette = p
        local tiles, above = grid(model.tiles), top(model)
        palette = nil
        return tiles, above
      end, drawn, out, roofed)
    elseif ok and not seen[tostring(m.id)] then
      seen[tostring(m.id)] = true
      if wanted(m.tiles) then out[#out + 1] = m end
      -- the same model in each other colour its tiles are drawn in
      if not m.topRows then
        paletteVariants(m, model, otherPalettes(model.tiles, from, ids), function(p)
          palette = p
          local tiles = grid(model.tiles)
          palette = nil
          return tiles and wanted(tiles) and tiles or nil
        end, out)
      end
    else
      left = left + 1
    end
    ::next::
  end
  return left
end

-- The record's ids a prop's tiles are looked up in, by source tile: the
-- plain ones, by palette, drawn over the people, Y-flipped, and (2026-12-02)
-- `turned`, flipped both ways (Celadon Mansion's back door draws its
-- bottom-left corner as its top-left one turned over).
local function propIndex(record)
  local plain, inPalette, inFront, upsideDown, turned = {}, {}, {}, {}, {}
  for n, source in ipairs(record.sources or {}) do
    local a = record.tileAttrs and record.tileAttrs[n]
    local flips = a and a.yFlip and (a.xFlip and turned or upsideDown)
    if flips and flips[source] == nil then flips[source] = n - 1 end
    if not (a and (a.xFlip or a.yFlip)) then
      if plain[source] == nil then plain[source] = n - 1 end
      if a and a.priority and inFront[source] == nil then inFront[source] = n - 1 end
      local key = source * 16 + (a and a.palette or 0)
      if inPalette[key] == nil then inPalette[key] = n - 1 end
    end
  end
  return plain, inPalette, inFront, upsideDown, turned
end

-- Playtest (2026-11-16): the cart's props of a tileset (VoxelProps), with
-- the record's plain or X-flipped ids; returns the models and how many
-- were left out.
local function propModels(own, record, ids)
  local Props = require(here .. "VoxelProps")
  -- A prop's `palette` (optional, 1-based) picks the tiles drawn in it,
  -- when Polished draws the same tile in more than one.
  -- A prop's `priority` (a list of source tiles) takes those tiles' copy
  -- drawn over the people (Ecruteak's south torii: its posts).
  local plain, inPalette, inFront, upsideDown, turned = propIndex(record)
  local function flippedId(source, flip, flipY)
    if not flipY then return ids.mirrored[source] end
    return (flip and turned or upsideDown)[source]
  end
  -- The drawn tiles by name (Tilesets.definition's artNames).
  local named = {}
  for n, name in pairs(record.artNames or {}) do
    if named[name] == nil then named[name] = n - 1 end
  end
  local list, left = {}, 0
  for _, prop in ipairs(own) do
    local front = {}
    for _, t in ipairs(prop.priority or {}) do front[t] = true end
    local function number(source, flip, flipY, r, c)
      local id
      -- `palettes`: a palette for each cell of the grid (row by row), when
      -- Polished draws one drawing in several (the Great Tree's edges).
      local pal = prop.palettes and prop.palettes[r] and prop.palettes[r][c] or prop.palette
      if type(source) == "string" then id = named[source]
      elseif flip or flipY then id = flippedId(source, flip, flipY)
      elseif front[source] then id = inFront[source]
      elseif pal then id = inPalette[source * 16 + pal]
      else id = plain[source] end
      if id == nil or id > 255 then return nil end
      return id
    end
    local m = Props.model(prop, number)
    if m then list[#list + 1] = m else left = left + 1 end
  end
  return list, left
end

-- PR 7: the cart's own models of the houses Polished drew.
local function houseModels(drawn, record, out)
  local Houses = require(here .. "VoxelHouses")
  local byKey = Houses.keys(record)
  local number = function(key)
    local id = byKey[key]
    if id == nil or id > 255 then return nil end
    return id
  end
  local left = 0
  for i, drawing in ipairs(drawn) do
    local m, parts = Houses.model(drawing, i, number)
    if parts then
      for _, part in ipairs(parts) do out[#out + 1] = part end
    elseif m then out[#out + 1] = m else left = left + 1 end
    if m and drawing.pagoda then m.first = true end
  end
  return left
end

-- The record's ids a model's tiles take, by source tile: `newId` (plain),
-- `mirrored` (X-flipped) and `byPalette` (plain, in another palette).
-- Playtest (2026-11-17): the atlas holds each id flipped as the map draws
-- it (compat/VoxelAtlas.lua), so a plain tile is an unflipped id and a
-- mirrored one is flipped in X only; a source drawn only flipped falls
-- back to its first id.
local function modelIds(record)
  local ids = { newId = {}, mirrored = {}, byPalette = {} }
  local firstPalette = {}
  local fallback, mirroredAny = {}, {}
  for n, source in ipairs(record.sources or {}) do
    local a = record.tileAttrs and record.tileAttrs[n]
    local xf, yf = a and a.xFlip, a and a.yFlip
    if fallback[source] == nil then fallback[source] = n - 1 end
    if not xf and not yf then
      if ids.newId[source] == nil then
        ids.newId[source], firstPalette[source] = n - 1, a and a.palette
      elseif a and a.palette and a.palette ~= firstPalette[source] then
        ids.byPalette[source] = ids.byPalette[source] or {}
        if ids.byPalette[source][a.palette] == nil then ids.byPalette[source][a.palette] = n - 1 end
      end
    end
    if xf and not yf and ids.mirrored[source] == nil then ids.mirrored[source] = n - 1 end
    if xf and mirroredAny[source] == nil then mirroredAny[source] = n - 1 end
  end
  for source, first in pairs(fallback) do
    if ids.newId[source] == nil then ids.newId[source] = first end
    if ids.mirrored[source] == nil then ids.mirrored[source] = mirroredAny[source] end
  end
  return ids
end

-- Playtest (2026-11-18): the cart's houses drawing a roofed model's front
-- (his gatehouse's, see `roofedOn`) under a roof of their own (Goldenrod's,
-- Mahogany's), and the rest.  The mod matches the gatehouse by its front
-- alone, so these houses go before it and claim their fronts first; a
-- house drawing that front with nothing or the gatehouse's roof above (the
-- gatehouse itself, as the house scan found it) still comes after.
-- Whether `tiles` draws `front` under a roof other than `top`'s (true),
-- under `top` (false), or not under anything (nil).
local function foreignRoof(tiles, front, top, sources)
  local h, w = #front, #front[1]
  local last = top[#top]
  local function src(id) return id and sources[id + 1] end
  local found = nil
  for y = 2, #tiles - h + 1 do
    for x = 1, #tiles[y] - w + 1 do
      local same = true
      for r = 1, h do
        for c = 1, w do
          if (tiles[y + r - 1] or {})[x + c - 1] ~= front[r][c] then same = false; break end
        end
        if not same then break end
      end
      if same then
        local own = true
        for c = 1, w do
          if src(tiles[y - 1][x + c - 1]) ~= src(last[c]) then own = false; break end
        end
        if own then return false end
        found = true
      end
    end
  end
  return found
end
-- A house is a guard when some roofed copy's front stands in it under a
-- roof none of them has (a Pokemon League gate's roof is one of theirs).
local function guardHouses(houseList, roofed, sources)
  local guards, rest = {}, {}
  for _, m in ipairs(houseList) do
    local guard = false
    for _, r in ipairs(type(m.tiles) == "table" and roofed or {}) do
      local foreign = foreignRoof(m.tiles, r.tiles, r.topRows, sources)
      if foreign == false then guard = false; break end
      if foreign then guard = true end
    end
    if guard then guards[#guards + 1] = m else rest[#rest + 1] = m end
  end
  return guards, rest
end

-- `drawnSet` (optional): drawnSet(rows) is true when one of the record's
-- maps draws that grid of its tile ids (VoxelShapes.drawn), for the reuse
-- entries marked `drawn`.
function VoxelShapes.models(tilesetId, record, modelsOf, loader, drawnSet)
  local reused = VoxelShapes.reuse(loader)[tilesetId]
  local drawn = VoxelShapes.houses(loader)[tilesetId]
  local own = VoxelShapes.props(loader)[tilesetId]
  if not reused and not drawn and not own then return nil, 0 end
  local ids = modelIds(record)
  -- The cart's props first: each is a drawing his models were found not
  -- to fit, and the first model to claim tiles wins.  Then his, then the
  -- cart's houses (his are the better ones where they fit).  A prop marked
  -- `late` comes last: a piece of a drawing his models take whole (half a
  -- round tree that a gate cut off), for where they found none.
  local early, late = {}, {}
  for _, prop in ipairs(own or {}) do
    if prop.late then late[#late + 1] = prop else early[#early + 1] = prop end
  end
  local out, left = propModels(early, record, ids)
  local seen, roofed = {}, {}
  for _, from in ipairs(reused or {}) do
    left = left + reusedModels(from, modelsOf(from.from), ids, out, seen, drawnSet, roofed)
  end
  local houseList = {}
  if drawn then left = left + houseModels(drawn, record, houseList) end
  -- Playtest (2026-11-30): a pagoda (voxel/big.lua) goes before every
  -- other model: his gatehouses fit the Bell Tower's ground storey and
  -- took it, and its whole box is drawn only where the tower stands.
  local firsts = {}
  for i = #houseList, 1, -1 do
    if houseList[i].first then table.insert(firsts, 1, table.remove(houseList, i)) end
  end
  for k = #firsts, 1, -1 do firsts[k].first = nil; table.insert(out, 1, firsts[k]) end
  local guards, rest = guardHouses(houseList, roofed, record.sources or {})
  if #guards > 0 then
    local first = #out + 1
    for i, m in ipairs(out) do
      if m == roofed[1] then first = i; break end
    end
    for k = #guards, 1, -1 do table.insert(out, first, guards[k]) end
  end
  for _, m in ipairs(rest) do out[#out + 1] = m end
  local tail, lateLeft = propModels(late, record, ids)
  for _, m in ipairs(tail) do out[#out + 1] = m end
  return out, left + lateLeft
end

-- A short text that changes when any file's pinned tiles change, for the
-- conversion's marker (Convert.lua): the tile order follows the pins, so
-- new pins mean converting the tilesets again.
function VoxelShapes.signature(loader)
  local ids = VoxelShapes.ids(loader)
  local hash = 0
  for _, id in ipairs(ids) do
    local tiles = {}
    for tile in pairs(VoxelShapes.sourcesFor(id, loader) or {}) do tiles[#tiles + 1] = tile end
    table.sort(tiles)
    for _, b in ipairs({ id:byte(1, -1) }) do hash = (hash * 31 + b) % 4294967291 end
    for _, tile in ipairs(tiles) do hash = (hash * 31 + tile + 1) % 4294967291 end
  end
  return ("%d:%08x"):format(#ids, hash)
end

-- The API's tileset entry for one converted record: class -> sorted new
-- ids, plus the file's settings.  `record.sources` maps new id + 1 to the
-- source tile.  Returns the entry and how many pinned ids were left out for
-- being over 255, and those ids' classes ({ [id] = class }): the API takes
-- ids 0..255 only, but a record with more than 256 tiles (Olivine's
-- variant of Johto modern) has maps drawing past 255, and those keep their
-- class through compat/VoxelHighTiles.lua.
-- The 2D vs 3D audit of Celadon University (2026-12-02): a shape file's
-- own `when_above` / `when_below` (the mod's contextual pins: a tile takes
-- another class where the tile above or below it is one of a list), keyed
-- by source tiles like its pins and translated here to the record's ids.
-- The museum sheet draws its tables' middle with the wall's face ($01).
local OWN_TILE_SETTINGS
local function ownTranslator(record)
  local ids = {}
  for n, source in ipairs(record.sources or {}) do
    if n - 1 <= 255 then
      ids[source] = ids[source] or {}
      table.insert(ids[source], n - 1)
    end
  end
  local function list(tiles)
    local out = {}
    for _, t in ipairs(tiles or {}) do
      for _, id in ipairs(ids[t] or {}) do out[#out + 1] = id end
    end
    table.sort(out)
    return out
  end
  return { ids = ids, list = list, name = function(c) return c end }
end
function VoxelShapes.entry(shape, record)
  local classOf = {}
  for class, tiles in pairs(shape.pins or {}) do
    for _, tile in ipairs(tiles) do classOf[tile] = class end
  end
  local entry, over, high = {}, 0, {}
  for n, source in ipairs(record.sources or {}) do
    -- A pin of MIRRORED + source names that tile drawn X-flipped only,
    -- over the plain tile's own pin (playtest 2026-11-25: the pink bed's
    -- quilt is the dressers' $3b flipped; as a dresser it stood as a tall
    -- pink column on the bed).
    local a = record.tileAttrs and record.tileAttrs[n]
    local class = (a and a.palette and classOf[VoxelShapes.PALETTE * (a.palette + 1) + source])
      or (a and a.xFlip and classOf[VoxelShapes.MIRRORED + source]) or classOf[source]
    -- The cart's drawn tiles (HouseArt.lua) carry their own class.
    if record.artClasses and record.artClasses[n] then class = record.artClasses[n] end
    if class then
      local id = n - 1
      if id > 255 then over, high[id] = over + 1, class else
        entry[class] = entry[class] or {}
        table.insert(entry[class], id)
      end
    end
  end
  for _, list in pairs(entry) do table.sort(list) end
  for key, value in pairs(shape.settings or {}) do
    if OWN_TILE_SETTINGS[key] then value = OWN_TILE_SETTINGS[key](value, ownTranslator(record)) end
    entry[key] = value
  end
  return entry, over, high
end

-- The fields of Gmarc's tileset entries that are not class pins.  Of those,
-- INHERITED_SETTINGS are taken over (their tiles translated); the rest
-- (blocks, drawings, masks) name his tilesets' own layout and are left.
VoxelShapes.NOT_PINS = { heights = true, art = true, when_above = true, when_below = true,
  terrain_edges = true, mountain = true, border_blocks = true, prop_ground = true, prop_bg = true,
  planter_spray = true, bookcase_relief = true, bookcase_backfill = true, figures = true, mounted = true,
  doc = true, can_height = true, sapling_squash = true, cylinder_depth = true }
-- gpicart (2026-11-27): Johto's mountains taller than his (2 px per tile
-- from the edge, up to 48), so the big cave mouths (VoxelProps.cavemouth)
-- do not stand over the rock around them.  Maps with floors of their own
-- (voxel/mountain_levels.lua) take their heights from there instead.
VoxelShapes.MOUNTAIN_HEIGHTS = {
  TILESET_JOHTO_TRADITIONAL = { rise = 8, maxHeight = 80 },
  TILESET_JOHTO_MODERN = { rise = 8, maxHeight = 80 },
  TILESET_JOHTO_OVERCAST = { rise = 8, maxHeight = 80 },
  -- Playtest (2026-12-06): Kanto's scenery rock (Route 22 beside Viridian,
  -- Route 3, Mt. Moon's square...) rises like Johto's.  At his 2 px per
  -- tile it stood as low stairs (compat/VoxelWalkRock.lua).
  TILESET_KANTO = { rise = 8, maxHeight = 80 },
}
VoxelShapes.INHERITED_SETTINGS = { heights = true, art = true, when_above = true, when_below = true,
  terrain_edges = true, mountain = true, prop_ground = true, planter_spray = true,
  bookcase_relief = true, bookcase_backfill = true }

-- Each inherited setting, translated: `tr.ids[crystalTile]` lists the
-- record's ids drawing it, `tr.list(tiles)` maps a list, `tr.name(class)`
-- names a class.  nil drops the setting.
local function first(tr, tile) return tile ~= nil and tr.ids[tile] and tr.ids[tile][1] or nil end
local function nearRules(side)
  return function(v, tr)
    local out = {}
    for tile, rules in pairs(v) do
      for _, id in ipairs(tr.ids[tile] or {}) do
        local kept = {}
        for _, rule in ipairs(rules) do
          local near = tr.list(rule[side])
          if #near > 0 then kept[#kept + 1] = { class = tr.name(rule.class), [side] = near } end
        end
        if #kept > 0 then out[id] = kept end
      end
    end
    return next(out) and out or nil
  end
end
local function byClass(v, tr)
  local m = {}
  for c, x in pairs(v) do m[tr.name(c)] = x end
  return m
end
local TRANSLATE = {
  terrain_edges = function(v, tr)
    local top = first(tr, v.topTile)
    local te = { tiles = tr.list(v.tiles), ledgeTiles = tr.list(v.ledgeTiles), capTiles = tr.list(v.capTiles),
      shoreClass = tr.name(v.shoreClass), shoreHeight = v.shoreHeight, lipHeight = v.lipHeight, topTile = top }
    return top and #te.tiles > 0 and te or nil
  end,
  -- Playtest (2026-11-27): his side tile (Crystal 54, a rock wall) is not
  -- drawn in most of the cart's Johto records, and dropping the setting
  -- left all Johto rock flat at 16 px.  Without it the side wears the first
  -- drawn tile of his mountain classes.
  mountain = function(v, tr, his)
    local side = first(tr, v.sideTile)
    for _, class in ipairs(v.classes or {}) do
      for _, tile in ipairs(type(his) == "table" and his[class] or {}) do side = side or first(tr, tile) end
    end
    if not side then return nil end
    local m = copy(v)
    m.sideTile = side
    for j, c in ipairs(m.classes or {}) do m.classes[j] = tr.name(c) end
    m.topTile = first(tr, v.topTile)
    return m
  end,
  when_above = nearRules("above"),
  when_below = nearRules("below"),
  prop_ground = function(v, tr)
    local out = {}
    for tile, ground in pairs(v) do
      local g = first(tr, ground)
      for _, id in ipairs(tr.ids[tile] or {}) do
        if g then out[id] = g end
      end
    end
    return next(out) and out or nil
  end,
  heights = byClass,
  art = byClass,
}
OWN_TILE_SETTINGS = { when_above = TRANSLATE.when_above, when_below = TRANSLATE.when_below }

-- The record's ids of each Crystal tile one inherit row pairs (the cart's
-- own pins left out), and the list translator over them.
local function translator(row, record, own, name)
  local ids = {}
  for n, source in ipairs(record.sources or {}) do
    local cid = row.tiles[source]
    if cid and n - 1 <= 255 and not own[source] then
      ids[cid] = ids[cid] or {}
      table.insert(ids[cid], n - 1)
    end
  end
  local function list(tiles)
    local out = {}
    for _, t in ipairs(tiles or {}) do
      for _, id in ipairs(ids[t] or {}) do out[#out + 1] = id end
    end
    table.sort(out)
    return out
  end
  return { ids = ids, list = list, name = name }
end

-- His class pins of one entry into `entry` (a tile in two of his classes
-- keeps the first met).  Stair classes are kept: compat/VoxelStairs.lua
-- answers floor level on them, which his ground height does not.
-- Playtest (2026-11-17): his classes the cart does not take.  `flower`
-- stands the flower tile up as a cutout of its dark pixels; Polished's
-- flower is drawn red on a pale ground, all of it "dark" to his cut, so
-- every flower stood as a whole 8x8 card, a red pill from the camera.
-- Left out, the tile is ground and drawn flat, as on the 2D map.
VoxelShapes.DROPPED_CLASSES = { flower = true }

local function addPins(entry, his, tr, pinnedAt)
  for class, tiles in pairs(his) do
    if not VoxelShapes.NOT_PINS[class] and not VoxelShapes.DROPPED_CLASSES[class] and type(tiles) == "table"
        and type(tiles[1]) == "number" then
      local got = tr.list(tiles)
      local cls = #got > 0 and tr.name(class)
      for _, id in ipairs(got) do
        if not pinnedAt[id] then
          pinnedAt[id] = cls
          entry[cls] = entry[cls] or {}
          table.insert(entry[cls], id)
        end
      end
    end
  end
end

-- The API's tileset entry `record` takes from Gmarc's entries for the Crystal
-- tilesets inherit.lua pairs `tilesetId` with.  `entryOf(crystalId)` gives
-- his entry (profileExtensions:current().tilesets).  `own` (optional) is the
-- set of source tiles the cart's file pins: those keep the cart's class.
-- Class pins come from every paired tileset (a tile from the first that
-- draws it); the tile-keyed settings from the first one only, with every
-- tile translated to the record's ids (a rule or list that loses all its
-- tiles is dropped).  A class of his profile's own (not one of the mod's
-- built-in ones, which the API takes by name) is only his: `classOf(name)`
-- gives its definition, and the cart declares a copy of it as
-- gleaming_<name>.  Returns the entry (empty when nothing translates) and
-- those classes.
function VoxelShapes.inherited(tilesetId, record, entryOf, loader, own, classOf)
  local rows = VoxelShapes.inherit(loader)[tilesetId]
  local entry, classes = {}, {}
  if not rows or type(entryOf) ~= "function" then return entry, classes end
  local function name(class)
    local def = classOf and classOf(class)
    if type(def) ~= "table" then return class end
    local alias = VoxelShapes.CLASS_PREFIX .. class
    classes[alias] = { base = def.base, height = def.height, art = def.art }
    return alias
  end
  local pinnedAt = {}
  for i, row in ipairs(rows) do
    local his = entryOf(row.from)
    if type(his) == "table" then
      local tr = translator(row, record, own or {}, name)
      addPins(entry, his, tr, pinnedAt)
      for key in pairs(i == 1 and VoxelShapes.INHERITED_SETTINGS or {}) do
        if his[key] ~= nil then
          local f = TRANSLATE[key]
          if f then entry[key] = f(his[key], tr, his) else entry[key] = copy(his[key]) end
        end
      end
    end
  end
  local heights = VoxelShapes.MOUNTAIN_HEIGHTS[tilesetId]
  if heights and type(entry.mountain) == "table" then
    entry.mountain.rise, entry.mountain.maxHeight = heights.rise, heights.maxHeight
  end
  for class, l in pairs(entry) do
    if not VoxelShapes.NOT_PINS[class] then table.sort(l) end
  end
  return entry, classes
end

local function unpin(out, ownEntry)
  local pinned = {}
  for class, l in pairs(ownEntry or {}) do
    if not VoxelShapes.SETTINGS[class] and not VoxelShapes.NOT_PINS[class] then
      for _, id in ipairs(l) do pinned[id] = true end
    end
  end
  for class, l in pairs(out) do
    if not VoxelShapes.NOT_PINS[class] then
      local kept = {}
      for _, id in ipairs(l) do if not pinned[id] then kept[#kept + 1] = id end end
      out[class] = #kept > 0 and kept or nil
    end
  end
end

-- The cart's entry over the inherited one: the cart's classes keep their
-- tiles (an id the cart pins leaves the inherited class it was in), its
-- settings replace inherited ones of the same key, heights and art class by
-- class.
function VoxelShapes.merge(inherited, ownEntry)
  local out = {}
  for k, v in pairs(inherited or {}) do out[k] = v end
  unpin(out, ownEntry)
  for k, v in pairs(ownEntry or {}) do
    if (k == "heights" or k == "art") and type(out[k]) == "table" then
      local m = {}
      for c, x in pairs(out[k]) do m[c] = x end
      for c, x in pairs(v) do m[c] = x end
      out[k] = m
    elseif VoxelShapes.SETTINGS[k] or VoxelShapes.NOT_PINS[k] then
      out[k] = v
    elseif out[k] then
      local m = {}
      for _, id in ipairs(out[k]) do m[#m + 1] = id end
      for _, id in ipairs(v) do m[#m + 1] = id end
      table.sort(m)
      out[k] = m
    else
      out[k] = v
    end
  end
  return out
end

return VoxelShapes
