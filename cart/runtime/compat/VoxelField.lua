-- Gym battles on a battlefield, in 3D (docs/dev/gym-battlefield-plan.md).
--
-- With Gmarc's Gen 2 Voxel Mod and its 3D-BTL on MAP, a battle is staged on
-- the map the player stands on (the mod's lib/BattleArena.lua).  A gym is
-- the worst room for that: the fight lands in whatever corridor is free.
-- The mod lets an entry for a map name ANOTHER map to stage on, and sets
-- one at run time with `BattleArena.setOverride(mapId, entry)`; the cart
-- points every gym map at a battlefield of its own, made from that gym's
-- blocks (GymFieldData.lua).  Nothing of the mod or the engine is changed; only
-- installed when the mod is there (compat/Voxel.lua).
--
--   * The maps.  Each made at boot from its gym's record (its tileset,
--     colours and environment), with the battlefield's blocks and nothing
--     else: no people, scripts, warps or connections, so the player can
--     never walk on one.
--   * The loader.  The mod loads the other map with Gen 1's
--     `src.world.MapLoader.load(Game.data, id)`, and Gen 1's data has no
--     Johto maps: on Crystal the load fails and the mod searches the gym
--     instead (the spike, PR 1).  The cart answers that call for its own
--     battlefields with a Gen 2 map built from the world's records, the way
--     the world builds a neighbour (World:connectionMap); every other id
--     goes to the engine's loader as before.
--   * The overrides.  GYM FIELD (Options, COMFORT, ON by default): before
--     each of the mod's arena searches the cart sets the gyms' entries, or
--     drops them with OFF, so the option takes effect at the next battle.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local VoxelField = {}

VoxelField.Data = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".GymFieldData")

VoxelField.People = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".compat.VoxelFieldPeople")

-- Every map a gym's trainers battle on, Johto's and Kanto's, and the
-- battlefield each uses (`field`, GymFieldData's id; none is the first
-- version's, CART_GYM_FIELD).  The
-- leaders' rematches are fought on the same maps.  The Elite Four too (their
-- own plan); not the Fighting Dojo or the Battle Tower (decision 3).  A unit test checks each
-- id against the ROM's maps when the cache is there.
VoxelField.GYMS = {
  -- Johto
  { id = "VIOLET_GYM", field = "CART_GYM_FIELD_VIOLET" },
  { id = "AZALEA_GYM", field = "CART_GYM_FIELD_AZALEA" },
  { id = "GOLDENROD_GYM", field = "CART_GYM_FIELD_GOLDENROD" },
  { id = "ECRUTEAK_GYM", field = "CART_GYM_FIELD_ECRUTEAK" },
  { id = "CIANWOOD_GYM", field = "CART_GYM_FIELD_CIANWOOD" },
  { id = "OLIVINE_GYM", field = "CART_GYM_FIELD_OLIVINE" },
  { id = "MAHOGANY_GYM", field = "CART_GYM_FIELD_MAHOGANY" },
  -- Clair's two floors share one.
  { id = "BLACKTHORN_GYM_1F", field = "CART_GYM_FIELD_BLACKTHORN" },
  { id = "BLACKTHORN_GYM_2F", field = "CART_GYM_FIELD_BLACKTHORN" },
  -- Kanto (Polished's Blaine keeps his gym in the Seafoam Islands)
  { id = "PEWTER_GYM", field = "CART_GYM_FIELD_PEWTER" },
  { id = "CERULEAN_GYM", field = "CART_GYM_FIELD_CERULEAN" },
  { id = "VERMILION_GYM", field = "CART_GYM_FIELD_VERMILION" },
  { id = "CELADON_GYM", field = "CART_GYM_FIELD_CELADON" },
  { id = "FUCHSIA_GYM", field = "CART_GYM_FIELD_FUCHSIA" },
  { id = "SAFFRON_GYM", field = "CART_GYM_FIELD_SAFFRON" },
  { id = "SEAFOAM_GYM", field = "CART_GYM_FIELD_SEAFOAM" },
  { id = "VIRIDIAN_GYM", field = "CART_GYM_FIELD_VIRIDIAN" },
  -- The Orange Islands: Rudy's and Luana's are cart maps made from a ROM
  -- gym's (`template`); Danny and Cissy wait on their shrines' roofs, and
  -- Drake, the Orange League's champion, and his trainers on Ice Island's.
  { id = "SHAMOUTI_GYM", template = "AZALEA_GYM", field = "CART_GYM_FIELD_SHAMOUTI" },
  { id = "VALENCIA_GYM", template = "VIOLET_GYM", field = "CART_GYM_FIELD_VALENCIA" },
  { id = "FIRE_ISLAND_ROOF", field = "CART_GYM_FIELD_FIRE_ISLAND" },
  { id = "LIGHTNING_ISLAND_ROOF", field = "CART_GYM_FIELD_LIGHTNING_ISLAND" },
  { id = "ICE_ISLAND_ROOF", field = "CART_GYM_FIELD_ICE_ISLAND" },
  -- The Elite Four's rooms (docs/dev/elite-four-battlefield-plan.md), the
  -- rematches too.
  { id = "WILLS_ROOM", field = "CART_GYM_FIELD_WILL" },
  { id = "KOGAS_ROOM", field = "CART_GYM_FIELD_KOGA" },
  { id = "BRUNOS_ROOM", field = "CART_GYM_FIELD_BRUNO" },
  { id = "KARENS_ROOM", field = "CART_GYM_FIELD_KAREN" },
  { id = "LANCES_ROOM", field = "CART_GYM_FIELD_LANCE" },
  -- Mt. Silver's summit: Red, and Cap and Laser's finale.
  { id = "SILVER_CAVE_ROOM_3", field = "CART_GYM_FIELD_SILVER" },
  -- Trial Isle's battle room and its annex's two (cart maps made from the
  -- Battle Tower's battle room, `template`): the tower's own field
  -- (docs/dev/trial-isle-entrance-plan.md, decision 4).
  { id = "CART_TRIAL_ISLE_ROOM", template = "BATTLE_TOWER_BATTLE_ROOM", field = "CART_GYM_FIELD_TRIAL" },
  { id = "CART_HALL_ROOM", template = "BATTLE_TOWER_BATTLE_ROOM", field = "CART_GYM_FIELD_TRIAL" },
  { id = "CART_ARCADE_ROOM", template = "BATTLE_TOWER_BATTLE_ROOM", field = "CART_GYM_FIELD_TRIAL" },
}

-- What the last install did, for drivers: { maps = n, loader = bool,
-- arena = bool, reason = "..." }.
VoxelField.state = {}

local function deepcopy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = deepcopy(x) end
  return out
end

-- The battlefields the cart makes: id -> field (GymFieldData's shape).
function VoxelField.fields()
  return VoxelField.Data.byId
end

-- The map record of a battlefield, from its template's (a copy) or nil when
-- the template is not there.
function VoxelField.newMap(maps, spec)
  local template = maps and maps[spec.template]
  if type(template) ~= "table" then return nil end
  local def = deepcopy(template)
  def.id = spec.id
  def.group, def.map = spec.group, spec.number
  def.source = "cart:" .. spec.template
  -- The room's own special colours (Polished picks them by map number).
  if spec.roomColours then def.paletteGroup, def.paletteMap = template.group, template.map end
  def.width, def.height = spec.width, spec.height
  def.blocks = {}
  for i, b in ipairs(spec.blocks) do def.blocks[i] = b end
  def.objects, def.bgEvents, def.coordEvents, def.warps = {}, {}, {}, {}
  def.scripts, def.sceneScripts, def.callbacks, def.events = {}, {}, {}, {}
  def.connections = {}
  def.objectEventsAddr = nil
  return def
end

-- Adds every battlefield to `maps` (data.gen2Maps), once.  Returns how
-- many were made.
function VoxelField.makeMaps(maps)
  if type(maps) ~= "table" then return 0 end
  local made = 0
  for id, spec in pairs(VoxelField.fields()) do
    if maps[id] == nil then
      local def = VoxelField.newMap(maps, spec)
      if def then
        maps[id] = def
        made = made + 1
      end
    end
  end
  return made
end

-- The mod's entry for a gym's map: the battlefield and its court.
function VoxelField.entry(gym)
  local field = VoxelField.fields()[gym.field or VoxelField.Data.id]
  if not field then return nil end
  local a = field.arena
  return { map = field.id, x = a.x, y = a.y, shape = a.shape, turn = a.turn, cam = a.cam }
end

-- Sets (on) or drops (off) every gym's entry through `setOverride`.
-- Returns how many were set.
function VoxelField.sync(setOverride, on)
  local n = 0
  for _, gym in ipairs(VoxelField.GYMS) do
    local entry = on and VoxelField.entry(gym) or nil
    setOverride(gym.id, entry)
    if entry then n = n + 1 end
  end
  return n
end

-- The engine's MapLoader.load, answered for the cart's battlefields with
-- a Gen 2 map.  `build(id)` makes it (nil when it cannot); built maps are
-- kept per record, so a battle after the first costs nothing.
function VoxelField.wrapLoader(MapLoader, build)
  if type(MapLoader) ~= "table" or MapLoader.cartGymField then return false end
  MapLoader.cartGymField = true
  local load = Patch.original(MapLoader, "load")
  local fields = VoxelField.fields()
  Patch.wrap(MapLoader, "load", function(data, mapId, ...)
    if fields[mapId] then
      local map = build(mapId)
      if map then return map end
    end
    return load(data, mapId, ...)
  end)
  return true
end

-- A builder over the running game's Gen 2 world: its map records and
-- tilesets, and the engine's Gen 2 Map.
function VoxelField.builder(gameOf, GMap)
  local built = {}
  return function(id)
    local game = gameOf()
    local world = game and game.world
    local maps = world and world.maps
    local def = maps and maps[id]
    local tileset = def and world.tilesets and world.tilesets[def.tileset]
    if not (def and tileset) then return nil end
    local hit = built[id]
    if hit and hit.def == def and hit.tileset == tileset then return hit.map end
    local map = GMap.new(def, tileset)
    built[id] = { def = def, tileset = tileset, map = map }
    VoxelField.state.built = (VoxelField.state.built or 0) + 1
    return map
  end
end

-- Puts the sync in front of the mod's arena search (BattleArena.find):
-- `on()` reads GYM FIELD.
function VoxelField.wrapFind(BA, on)
  if type(BA) ~= "table" or type(BA.find) ~= "function" or type(BA.setOverride) ~= "function" then
    return false
  end
  if BA.cartGymField then return false end
  BA.cartGymField = true
  local find = Patch.original(BA, "find")
  Patch.wrap(BA, "find", function(...)
    local ok, value = pcall(on)
    VoxelField.sync(BA.setOverride, not ok or value ~= false)
    return find(...)
  end)
  return true
end

-- Everything, once the mod is found.  `V` is the mod's library
-- (exports.lib), `maps` data.gen2Maps, `Options` the cart's.
function VoxelField.install(V, maps, Options, Log)
  VoxelField.state = { maps = VoxelField.makeMaps(maps) }
  local okA, BA = pcall(V.require, "BattleArena")
  if not (okA and type(BA) == "table" and type(BA.setOverride) == "function") then
    VoxelField.state.reason = "the mod has no BattleArena.setOverride"
    if Log then Log.say("voxel: gyms fight on their own floor (%s)", VoxelField.state.reason) end
    return false
  end
  VoxelField.state.loader = VoxelField.wrapLoader(require("src.world.MapLoader"),
    VoxelField.builder(function() return require("src.core.Game") end, require("src.world.gen2.Map")))
  VoxelField.state.arena = VoxelField.wrapFind(BA, function()
    return Options.current("gymField")
  end)
  if Log then
    Log.say("voxel: %d gym maps battle on %d battlefields (GYM FIELD)", #VoxelField.GYMS,
      #VoxelField.Data.fields)
  end
  -- The trainers standing on it (docs/dev/gym-battlefield-v2-plan.md).
  -- Off (gpicart's choice): installed only when a switch is on.
  local fields = VoxelField.fields()
  local People = VoxelField.People
  VoxelField.state.people = (People.FOE or People.PLAYER)
    and People.install(V, function(id) return fields[id] ~= nil end, Log) or false
  return true
end

return VoxelField
