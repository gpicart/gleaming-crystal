-- The daily objects: the alpha, the wanderer and (PR 5)
-- the challenger stand on a map for a day.
--
-- Not Polished's.  Two parts:
--
--   * the tile rule: a cell is free when it and its eight neighbours can be
--     walked, none of the nine holds a warp, a sign, a coordinate event or
--     an object (or an object's walking range), and it is two cells away
--     from the map's edge, and the player gets to it (reachable, below);
--     the alpha's cell is grass, the wanderer's is not.  So a daily object
--     never blocks a path and never stands where nobody arrives.  `DailyObjects.tiles`
--     lists the free cells of a map (sorted, row by row), and each module
--     picks one by its hash;
--   * the objects: each module registers a provider; World:setMap is
--     wrapped so that, before a map loads, every object a provider added
--     before is taken out of its map, and the providers' objects for the
--     map being loaded are put in (last in the map's list, so no other
--     object's index moves).  An object gone for the day (fought) is not
--     put back.
--
-- Mechanisms: a wrap of World:setMap (cart-seams.md), objects with a
-- one-command script of the cart's (as GoldenrodPeople.lua's).
local GameClock = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".GameClock")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.DailyObjects"):gsub("DailyObjects$", "")

local DailyObjects = {}

DailyObjects.EDGE = 2

local NEIGHBOURS = {
  { -1, -1 }, { 0, -1 }, { 1, -1 }, { -1, 0 }, { 0, 0 }, { 1, 0 }, { -1, 1 }, { 0, 1 }, { 1, 1 },
}

-- The cells taken by the map's own objects (with their walking range),
-- warps, signs and coordinate events: { [y * 1024 + x] = true }.
function DailyObjects.blocked(def)
  local out = {}
  local function mark(x, y, rx, ry)
    if not (x and y) then return end
    rx, ry = rx or 0, ry or 0
    for dy = -ry, ry do
      for dx = -rx, rx do out[(y + dy) * 1024 + (x + dx)] = true end
    end
  end
  for _, obj in ipairs(type(def) == "table" and def.objects or {}) do
    if not obj.cartDaily then
      local r = type(obj.radius) == "table" and obj.radius or {}
      mark(obj.x, obj.y, tonumber(r.x) or 0, tonumber(r.y) or 0)
    end
  end
  for _, list in ipairs({ def and def.warps, def and def.bgEvents, def and def.coordEvents }) do
    for _, e in ipairs(list or {}) do mark(e.x, e.y) end
  end
  return out
end

-- The cells a player can get to: { [y * 1024 + x] = true }, or nil when
-- `map` cannot say (no collision bytes: the unit tests' synthetic maps).
--
-- Polished's maps have cells whose collision walks but that no step leads
-- into (a cave's rock top, a strip of ground behind a ledge's wall, a patch
-- fenced in by trees), so the tile rule alone can stand a daily object
-- where nobody gets to it.  A flood from the map's warps and its connected
-- edges, step by step as the player moves (Map:stepPermitted, the one-way
-- walls), hopping ledges one way (Permissions.ledgeFacings: the jump from
-- a ledge cell lands two cells on), through Cut's trees (HM01 comes with
-- the second badge, as the wanderer does), and over water
-- with Surf when `surf` is true.  Not through whirlpools, waterfalls,
-- Rock Smash rocks or Strength boulders (the last two are objects).

local STEPS = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }
local STEP_ORDER = { "up", "down", "left", "right" }

function DailyObjects.reachable(map, surf)
  if not (map and map.cellCollision and map.stepPermitted and map.widthCells and map.heightCells) then
    return nil
  end
  local okP, Permissions = pcall(require, "src.world.gen2.Permissions")
  if not okP then return nil end
  local w, h = map.widthCells, map.heightCells
  local function inside(x, y) return x >= 0 and y >= 0 and x < w and y < h end
  local function coll(x, y) return map:cellCollision(x, y) end
  local function land(x, y)
    return inside(x, y) and (map:isWalkableCell(x, y) or Permissions.isCutTree(coll(x, y)))
  end
  local function water(x, y)
    return surf and inside(x, y) and Permissions.isWater(coll(x, y))
      and not Permissions.isWhirlpool(coll(x, y)) and not Permissions.isWaterfall(coll(x, y))
  end
  local function open(x, y) return land(x, y) or water(x, y) end
  local reach, queue = {}, {}
  local function add(x, y)
    local k = y * 1024 + x
    if not reach[k] then
      reach[k] = true
      queue[#queue + 1] = { x, y }
    end
  end
  local def = map.def or {}
  for _, wp in ipairs(def.warps or {}) do
    if wp.x and wp.y and inside(wp.x, wp.y) then add(wp.x, wp.y) end
  end
  local conns = map.connections
  local function edge(dir)
    return type(conns) ~= "table" or conns[dir] ~= nil
  end
  for x = 0, w - 1 do
    if edge("north") and open(x, 0) then add(x, 0) end
    if edge("south") and open(x, h - 1) then add(x, h - 1) end
  end
  for y = 0, h - 1 do
    if edge("west") and open(0, y) then add(0, y) end
    if edge("east") and open(w - 1, y) then add(w - 1, y) end
  end
  local qi = 1
  while queue[qi] do
    local x, y = queue[qi][1], queue[qi][2]
    qi = qi + 1
    local here = coll(x, y)
    local hops = Permissions.ledgeFacings(here)
    for _, dir in ipairs(STEP_ORDER) do
      local d = STEPS[dir]
      local nx, ny = x + d[1], y + d[2]
      local stepped = false
      if map:stepPermitted(x, y, dir) and open(nx, ny) then
        add(nx, ny)
        stepped = true
      end
      if hops and hops[dir] and not stepped and land(x + 2 * d[1], y + 2 * d[2]) then
        add(x + 2 * d[1], y + 2 * d[2])
      end
    end
  end
  return reach
end

-- The free cells of `map` (the engine's Map, or anything with
-- isWalkableCell, isGrassCell, widthCells, heightCells and def): `grass`
-- true for grass cells only, false for cells that are not grass.  Only
-- cells DailyObjects.reachable reaches, when the map can say: on foot
-- first, so a route walked into before Surf (HM03 comes with the fourth
-- badge) never puts one across the water; with Surf only when no cell of
-- the kind is reached on foot (an island, a coast's far shore).
local function freeCells(map, grass, reach)
  local out = {}
  local blocked = DailyObjects.blocked(map.def)
  local e = DailyObjects.EDGE
  for y = e, map.heightCells - 1 - e do
    for x = e, map.widthCells - 1 - e do
      local isGrass = map.isGrassCell and map:isGrassCell(x, y) or false
      if isGrass == (grass and true or false) and (not reach or reach[y * 1024 + x]) then
        local ok = true
        for _, d in ipairs(NEIGHBOURS) do
          local nx, ny = x + d[1], y + d[2]
          if blocked[ny * 1024 + nx] or not map:isWalkableCell(nx, ny)
              or (map.isWarpTileCell and map:isWarpTileCell(nx, ny)) then
            ok = false
            break
          end
        end
        if ok then out[#out + 1] = { x = x, y = y } end
      end
    end
  end
  return out
end

function DailyObjects.tiles(map, grass)
  if not (map and map.isWalkableCell and map.widthCells and map.heightCells) then return {} end
  local reach = DailyObjects.reachable(map, false)
  local out = freeCells(map, grass, reach)
  if reach and #out == 0 then out = freeCells(map, grass, DailyObjects.reachable(map, true)) end
  return out
end

-- The free cells of the map `mapId` in `world` (built from its def and
-- tileset; kept per map and kind for the session).
DailyObjects.cache = {}
function DailyObjects.tilesOf(world, mapId, grass)
  local key = tostring(mapId) .. (grass and ":grass" or ":ground")
  local hit = DailyObjects.cache[key]
  if hit then return hit end
  local def = world and world.maps and world.maps[mapId]
  local tileset = def and world.tilesets and world.tilesets[def.tileset]
  if not (def and tileset) then return {} end
  local ok, Map = pcall(require, "src.world.gen2.Map")
  if not ok then return {} end
  local okM, map = pcall(Map.new, def, tileset)
  if not okM then return {} end
  local list = DailyObjects.tiles(map, grass)
  DailyObjects.cache[key] = list
  return list
end

-- An object of the cart's: Polished's object_event shape after
-- Objects.normalize, standing, with a script of the cart's.
function DailyObjects.object(fields, sprites)
  local Objects = require(ROOT .. "Objects")
  local sprite = sprites and sprites[fields.sprite]
  local movement = fields.movement or "STANDING_DOWN"
  return {
    x = fields.x, y = fields.y,
    sprite = fields.sprite,
    spriteId = sprite and sprite.index or nil,
    palette = fields.palette or (sprite and sprite.palette) or "PAL_OW_RED",
    paletteId = fields.paletteId or (sprite and sprite.paletteId) or 0,
    movement = Objects.CRYSTAL_MOVEMENT[movement],
    polishedMovement = "SPRITEMOVEDATA_" .. movement,
    hours = { -1, -1 },
    timeOfDay = 255,
    polishedTimeOfDay = 255,
    radius = { x = 0, y = 0 },
    sight = 0,
    type = "OBJECTTYPE_SCRIPT", typeId = 0,
    scriptKey = fields.scriptKey,
    monIcon = fields.monIcon,
    cartDaily = fields.tag,
  }
end

-- The providers: function(world, mapId) -> object, a list of objects, or nil.
DailyObjects.providers = {}
DailyObjects.placed = {}

function DailyObjects.register(name, provider)
  DailyObjects.providers[#DailyObjects.providers + 1] = { name = name, fn = provider }
end

-- Takes out every object placed before, then puts in the objects for
-- `mapId` (`cx, cy`, when known, the player's arrival cell).  Returns how
-- many were put in.
function DailyObjects.sync(world, mapId, cx, cy)
  for i = #DailyObjects.placed, 1, -1 do
    local p = DailyObjects.placed[i]
    local list = p.def.objects or {}
    for j = #list, 1, -1 do
      if list[j] == p.obj then table.remove(list, j) end
    end
    DailyObjects.placed[i] = nil
  end
  local def = world and world.maps and world.maps[mapId]
  if type(def) ~= "table" then return 0 end
  local n = 0
  for _, provider in ipairs(DailyObjects.providers) do
    -- `cx, cy`: the cell the player arrives on (the heist keeps a post
    -- off it).
    local ok, obj = pcall(provider.fn, world, mapId, cx, cy)
    -- One object, or (the heist's squad) a list of them.
    local list = (ok and type(obj) == "table") and (obj.x == nil and obj or { obj }) or {}
    for _, o in ipairs(list) do
      def.objects = def.objects or {}
      o.index = #def.objects + 1
      def.objects[#def.objects + 1] = o
      DailyObjects.placed[#DailyObjects.placed + 1] = { def = def, obj = o }
      n = n + 1
    end
  end
  return n
end

DailyObjects.installed = false
function DailyObjects.install()
  if DailyObjects.installed then return end
  DailyObjects.installed = true
  local World = require("src.world.gen2.World")
  local setMap = Patch.original(World, "setMap")
  Patch.wrap(World, "setMap", function(self, mapId, cx, cy, ...)
    DailyObjects.sync(self, mapId, cx, cy)
    return setMap(self, mapId, cx, cy, ...)
  end)
end

-- The day (the engine's wCurDay) and the trainer ID, the daily draws' inputs.
function DailyObjects.today()
  return GameClock.today()
end

function DailyObjects.trainerId(save)
  local player = type(save) == "table" and save.player or {}
  return tonumber(player.id) or 0
end

function DailyObjects.hofEntered(save)
  local ok, HallOfFame = pcall(require, "src.core.gen2.HallOfFame")
  return ok and HallOfFame.hasEntered and HallOfFame.hasEntered(save) and true or false
end

-- save.gleamingDaily (Daily.lua clears it on a new day).
function DailyObjects.daily(save)
  if type(save) ~= "table" then return {} end
  if type(save.gleamingDaily) ~= "table" then save.gleamingDaily = {} end
  return save.gleamingDaily
end

-- A map's landmark name ("Route 32") from the radio's tables (`rd`:
-- mapLandmark, landmarks; Pokegear's radioData), or the id made readable.
function DailyObjects.placeName(rd, mapId)
  local mark = rd and rd.mapLandmark and rd.mapLandmark[mapId]
  local entry = mark ~= nil and rd.landmarks and rd.landmarks[mark]
  if entry and entry.name then return (tostring(entry.name):gsub("\n", " ")) end
  local name = tostring(mapId):gsub("_", " "):lower()
  return (name:gsub("(%a)(%w*)", function(a, b) return a:upper() .. b end))
end

-- How a daily visitor leaves (the house's visitors, the wanderer): the
-- talked-to object warps out as Lance leaves the Lake of Rage
-- (pokecrystal maps/LakeOfRage.asm: playsound SFX_WARP_FROM, applymovement
-- with teleport_from, disappear) instead of blinking out.  `run(op, row)`
-- is the scene's; the movement goes in the VM's own movements table, as
-- Rivals.lua's walks do.  Without a world (unit tests) only the disappear.
DailyObjects.TELEPORT_OUT = "cart:daily:teleport_out"
DailyObjects.TELEPORT_OUT_BYTES = { 0x4c, 0x47 } -- teleport_from, step_end
DailyObjects.SFX_WARP_FROM = 20 -- SFX_WARP_FROM, World.lua's own fallback

function DailyObjects.teleportOut(vm, run, world)
  if world and world.sfxIdNamed and vm.lastTalked then
    vm.movements = vm.movements or {}
    vm.movements[DailyObjects.TELEPORT_OUT] = DailyObjects.TELEPORT_OUT_BYTES
    run("playsound", { id = world:sfxIdNamed("Sfx_WarpFrom", DailyObjects.SFX_WARP_FROM) })
    run("applymovementlasttalked", { movement = DailyObjects.TELEPORT_OUT })
  end
  run("disappear", { object = 0xfe })
end

return DailyObjects
