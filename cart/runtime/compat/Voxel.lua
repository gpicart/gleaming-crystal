-- The cart beside Gmarc's Gen 2 Voxel Mod (docs/dev/phase23-plan.md).
--
-- OFF in Gleaming 2.0 (docs/dev/voxel-off.md): the shapes, levels and models
-- were made for Polished 3.2.3's tiles and maps and are not redone for 3.3.0.
-- Voxel.ENABLED keeps this module out, and the manifest lists the mod under
-- `conflicts`, so the launcher says so instead of drawing a broken 3D.
--
-- With it on, the voxel mod is optional: the cart lists it in
-- `optional_dependencies`, so when the player has it on it loads first, and
-- this module finds it through the engine's `mod.find`.  Nothing here runs without it, and none
-- of the mod's code or data is in the cart: the cart only calls what the mod
-- exports for other mods (`exports.profileExtensions`, apiVersion 1).
--
-- PR 1: the ids.  The mod keys its hand-made shapes by a tileset record's
-- `id` (`map.tileset.id`) and the tile's number.  Nineteen of Polished's
-- tilesets keep a Crystal name, and the cart renumbers every tile
-- (Tilesets.plan), so Crystal's shapes would land on the wrong tiles.  While
-- the mod is present every record in data.gen2Tilesets gets an id of the
-- cart's own ("GLEAMING_..."); the table's keys and each map's `tileset`,
-- which is what the engine's Gen 2 world looks tilesets up by, stay as they
-- are (the engine reads a record's `id` only in Gen 1 paths: cart-seams.md).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local Voxel = {}

local here = ((...) or "cart.runtime.compat.Voxel"):match("^(.-)[^%.]+$")

-- Whether the cart plays beside the voxel mod (docs/dev/voxel-off.md).
Voxel.ENABLED = false
Voxel.OFF_REASON = "3D is off in Gleaming 2.0"

Voxel.MOD_ID = "gmarcs_gen2_voxel_mod"
Voxel.API_VERSION = 1
-- The extension API's prefix rule: every tileset id an extension registers
-- starts with its prefix, and the prefix ends in "_".
Voxel.PREFIX = "GLEAMING_"
-- The version the shapes were checked on (tools/voxel_mod.sh pins it).
Voxel.TESTED = "1.0.19"

-- What the last `apply` found: { api = profileExtensions, version, ids =
-- { [record key] = voxel id } }, or { reason = "..." } when the cart plays
-- flat.  Drivers and later PRs read it.
Voxel.state = {}

-- "TILESET_JOHTO_MODERN@AZALEA" -> "GLEAMING_JOHTO_MODERN_AZALEA".  Plain
-- upper-case names: the API refuses nothing but a missing prefix, and the
-- mod's own logs read them.
function Voxel.recordId(key)
  local name = tostring(key):gsub("^TILESET_", ""):gsub("[^%w]", "_"):upper()
  return Voxel.PREFIX .. name
end

-- The mod's handle and API, or nil and why not.  `find` is the engine's
-- `mod.find` (a handle {id, version, exports} or nil).
function Voxel.find(find)
  if not Voxel.ENABLED then return nil, Voxel.OFF_REASON end
  if type(find) ~= "function" then return nil, "this engine has no mod.find" end
  local ok, handle = pcall(find, Voxel.MOD_ID)
  if not ok then return nil, "mod.find failed: " .. tostring(handle) end
  if not handle then return nil, "not installed or switched off" end
  local exports = handle.exports
  local api = type(exports) == "table" and exports.profileExtensions or nil
  if type(api) ~= "table" then
    return nil, ("%s has no profileExtensions"):format(tostring(handle.version))
  end
  if api.apiVersion ~= Voxel.API_VERSION then
    return nil, ("%s speaks profileExtensions %s, the cart %d"):format(
      tostring(handle.version), tostring(api.apiVersion), Voxel.API_VERSION)
  end
  return { api = api, version = handle.version, exports = exports }
end

-- Gives every record of `tilesets` its voxel id.  Keys are untouched; the
-- record's own id before is kept as `cartId`.  Returns { [key] = id } and
-- how many records changed.  Two keys that would share an id are an error:
-- the mod would draw one tileset's shapes on the other.
function Voxel.renameRecords(tilesets)
  local ids, owner, count = {}, {}, 0
  local keys = {}
  for key, def in pairs(tilesets or {}) do
    if type(def) == "table" then keys[#keys + 1] = key end
  end
  table.sort(keys)
  for _, key in ipairs(keys) do
    local def = tilesets[key]
    local id = Voxel.recordId(key)
    assert(owner[id] == nil, ("tilesets %s and %s would both be %s"):format(tostring(owner[id]), key, id))
    owner[id] = key
    if def.cartId == nil then def.cartId = def.id end
    if def.id ~= id then
      def.id = id
      count = count + 1
    end
    ids[key] = id
  end
  return ids, count
end

-- Puts the records back as the cart built them (a test's undo; the game
-- itself never needs it).
function Voxel.restoreRecords(tilesets)
  for _, def in pairs(tilesets or {}) do
    if type(def) == "table" and def.cartId ~= nil then
      def.id, def.cartId = def.cartId, nil
    end
  end
end

-- PR 2: the cart's shapes, handed to the mod in one registration.  For each
-- record of `tilesets` whose base tileset has a shape file, an entry under
-- the record's voxel id (roof variants and Trial Isle's copy share their
-- base's file).  `shapes` is compat/VoxelShapes.  Returns the spec and a
-- report { tilesets, pins, over }.
Voxel.EXTENSION_ID = "gleaming_crystal"

-- Playtest (2026-11-16): Gmarc's classes for the tiles Polished draws the
-- same as his, under the cart's own; his profile's classes they name are
-- declared in `spec`.  nil when nothing is inherited.
local function inheritedEntry(spec, shapes, base, def, shape, entryOf, classOf)
  if not (entryOf and shapes.inherited) then return nil end
  local own = {}
  for _, tiles in pairs(shape and shape.pins or {}) do
    for _, tile in ipairs(tiles) do own[tile] = true end
  end
  local inherited, extra = shapes.inherited(base, def, entryOf, nil, own, classOf)
  if not next(inherited) then return nil end
  for alias, class in pairs(extra or {}) do spec.classes[alias] = class end
  return inherited
end

-- The count of class pins in an entry (settings left out).
local function pinCount(shapes, entry)
  local n = 0
  for class, list in pairs(entry) do
    if not shapes.SETTINGS[class] and not (shapes.NOT_PINS and shapes.NOT_PINS[class]) then n = n + #list end
  end
  return n
end

function Voxel.spec(tilesets, shapes, modelsOf, entryOf, classOf)
  local spec = { schema = "voxel.extension.v1", tilesetPrefix = Voxel.PREFIX,
    classPrefix = shapes.CLASS_PREFIX, classes = {}, tilesets = {}, buildings = {} }
  local report = { tilesets = 0, pins = 0, over = 0, models = 0, modelsLeft = 0, high = {} }
  local keys = {}
  for key, def in pairs(tilesets or {}) do
    if type(def) == "table" then keys[#keys + 1] = key end
  end
  table.sort(keys)
  for _, key in ipairs(keys) do
    local def = tilesets[key]
    local base = def.base or key
    local shape = shapes.load(base)
    local models, left
    if modelsOf and shapes.models then
      models, left = shapes.models(base, def, modelsOf, nil, shapes.drawn and shapes.drawn(key, def))
    end
    local inherited = inheritedEntry(spec, shapes, base, def, shape, entryOf, classOf)
    if shape or (models and #models > 0) or inherited then
      local entry, over, high = {}, 0, nil
      if shape then
        for name, class in pairs(shape.classes or {}) do spec.classes[name] = class end
        entry, over, high = shapes.entry(shape, def)
      end
      if high and next(high) then report.high[def.id] = high end
      if inherited then entry = shapes.merge(inherited, entry) end
      spec.tilesets[def.id] = entry
      report.tilesets, report.over = report.tilesets + 1, report.over + over
      report.pins = report.pins + pinCount(shapes, entry)
      if models and #models > 0 then
        spec.buildings[def.id] = models
        report.models = report.models + #models
      end
      report.modelsLeft = report.modelsLeft + (left or 0)
    end
  end
  return spec, report
end

-- Registers the spec through the mod's API, inside a pcall: a refusal is
-- logged with the mod's message and the game plays on with the mod's
-- fallback shapes.
-- The mod's own authored models of a Crystal tileset, read from the
-- installed mod (never copied into the cart): profileExtensions:current().
function Voxel.modelsOf(api)
  local ok, current = pcall(api.current, api)
  local buildings = ok and type(current) == "table" and current.buildings or nil
  return function(crystalId)
    return type(buildings) == "table" and buildings[crystalId] or nil
  end
end

-- Playtest (2026-11-16): the mod's own tileset entry of a Crystal tileset,
-- read the same way, and his profile's own classes (the API takes only the
-- mod's built-in ones by name).
function Voxel.entryOf(api)
  local ok, current = pcall(api.current, api)
  local entries = ok and type(current) == "table" and current.tilesets or nil
  local classes = ok and type(current) == "table" and current.classes or nil
  return function(crystalId)
    return type(entries) == "table" and entries[crystalId] or nil
  end, function(name)
    return type(classes) == "table" and classes[name] or nil
  end
end

function Voxel.register(api, tilesets, shapes, Log)
  local modelsOf = type(api.current) == "function" and Voxel.modelsOf(api) or nil
  local entryOf, classOf
  if type(api.current) == "function" then entryOf, classOf = Voxel.entryOf(api) end
  local spec, report = Voxel.spec(tilesets, shapes, modelsOf, entryOf, classOf)
  if report.tilesets == 0 then return false, report end
  local ok, err = pcall(api.register, api, Voxel.EXTENSION_ID, spec)
  if not ok and entryOf then
    -- What the cart takes over from his entries is the newest part: a mod
    -- version that refuses it still gets the cart's own shapes.
    Log.say("voxel: the mod refused Gmarc's classes on the cart's tiles (%s); the cart's own shapes only",
      tostring(err))
    spec, report = Voxel.spec(tilesets, shapes, modelsOf)
    ok, err = pcall(api.register, api, Voxel.EXTENSION_ID, spec)
  end
  if not ok then
    Log.say("voxel: the mod refused the cart's shapes: %s", tostring(err))
    return false, report
  end
  Log.say("voxel: shapes for %d tileset records, %d tiles pinned, %d of Gmarc's models reused%s", report.tilesets,
    report.pins, report.models, report.over > 0 and (", " .. report.over .. " over 255 kept by the cart") or "")
  return true, report
end

-- PR 4: the cart's overlays over a 3D frame.  The mod's wrap of World.draw
-- draws the voxel world and returns before the engine's own body, which is
-- where the cart's rain (Weather, from drawWorldBody) and the map's name
-- banner (MapNameSign.draw, wrapped by ui/MapSignBanner) are drawn.  The
-- cart wraps World.draw once more, outside the mod's wrap (the cart loads
-- after it): when the frame went by without the engine's sign pass, it was
-- the mod's, and the cart draws the rain and the banner over it in screen
-- space.  Without the mod nothing is wrapped.
function Voxel.patchOverlays(World, MapNameSign, Weather, Playfield, ui)
  if World.cartVoxelOverlays then return false end
  World.cartVoxelOverlays = true
  local signed = false
  local sign = Patch.original(MapNameSign, "draw")
  Patch.wrap(MapNameSign, "draw", function(...)
    signed = true
    return sign(...)
  end)
  local draw = Patch.original(World, "draw")
  Patch.wrap(World, "draw", function(self, ...)
    signed = false
    local results = { draw(self, ...) }
    if not signed and self.mapImage and self.player then
      Voxel.state.overlayFrames = (Voxel.state.overlayFrames or 0) + 1
      local w, h = Playfield.dimensions()
      if Weather and Weather.drawScreen then
        local ok, err = pcall(Weather.drawScreen, self, w, h)
        if not ok and not Voxel.state.rainError then Voxel.state.rainError = tostring(err) end
      end
      MapNameSign.draw(self, w, h, 0)
      local ok, err = pcall(Voxel.drawScreenOverlays, self, w, h, ui or {})
      if not ok and not Voxel.state.overlayError then Voxel.state.overlayError = tostring(err) end
    end
    return unpack(results)
  end)
  return true
end

-- Playtest (2026-11-16): the starter's picture.  The rest of the engine's
-- World:draw tail is skipped by the mod's wrap too: the `pokepic` window
-- (the starters in Elm's lab, the field moves' pic), the poison step's flash
-- and a script's flat fade sheet.  The same draws as the engine's, over the
-- 3D frame: the window at Crystal's PokepicMenuHeader (menu_coords 6, 4,
-- 14, 13) with PadFrontpic's padding, in UI scale.  `ui` holds Font,
-- GbcPalette and Playfield.
Voxel.POKEPIC = { left = 6, top = 4, w = 9, h = 10, pad = { [7] = { 0, 0 }, [6] = { 1, 1 }, [5] = { 1, 2 } } }

function Voxel.drawScreenOverlays(world, w, h, ui)
  local G = love.graphics
  local Font, GbcPalette, Playfield = ui.Font, ui.GbcPalette, ui.Playfield
  if world.pokePic and Font and Playfield then
    local P = Voxel.POKEPIC
    local d = Playfield.ratio and Playfield.ratio() or 1
    local sPic = world:fitScale()
    local picW = world.pokePic:getDimensions()
    local pad = P.pad[math.floor(picW / 8)] or P.pad[7]
    G.push()
    G.translate(Playfield.snap((w - 160 * sPic) / 2, d), Playfield.snap((h - 144 * sPic) / 2, d))
    G.scale(sPic, sPic)
    G.setColor(1, 1, 1, 1)
    local raw = world.pokePicTrueColor and GbcPalette and GbcPalette.mode == "gbc"
    local function pic()
      G.draw(world.pokePic, (P.left + 1 + pad[1]) * 8, (P.top + 1 + pad[2]) * 8)
    end
    local function body()
      Font.drawBox(P.left, P.top, P.w, P.h)
      if not raw then pic() end
    end
    if world.pokePicColors and GbcPalette and GbcPalette.with then
      GbcPalette.with(world.pokePicColors, body)
    else
      body()
    end
    if raw then pic() end
    G.pop()
    G.setColor(1, 1, 1, 1)
    Voxel.state.pokepicFrames = (Voxel.state.pokepicFrames or 0) + 1
  end
  if world.poisonFlash and world.poisonFlash > 0 then
    if GbcPalette and GbcPalette.mode == "gbc" then
      G.setColor(28 / 31, 21 / 31, 1, 0.55)
    else
      G.setColor(0, 0, 0, 0.45)
    end
    G.rectangle("fill", 0, 0, w, h)
    G.setColor(1, 1, 1, 1)
  end
  if world.fade then
    local a = world.fadeLevel or 1
    if world.fade == "white" then G.setColor(1, 1, 1, a) else G.setColor(0, 0, 0, a) end
    G.rectangle("fill", 0, 0, w, h)
    G.setColor(1, 1, 1, 1)
  end
end

-- Playtest (2026-11-16): the 3 key.  The mod walks its VOXEL angle ladder
-- (OFF, 15, 35, 50, 75, 1ST, 3RD) on 3 by wrapping src.core.Game's
-- keypressed, and on SELECT by wrapping src.world.OverworldController: both
-- Gen 1's.  Crystal runs on Game2, whose hotkey answers 3 with TILT before
-- any pipeline is asked, so with the mod on 3 cycled TILT under the diorama
-- and the 3D view could only be changed from OPTIONS (also on Crystal
-- without the cart).  The cart wraps Game2.hotkey to make 3 the mod's step
-- in free roam, as the mod means it: the next rung of its own ladder
-- (VoxelState.nextHotkeyLevel), TILT and GBC FX held off, the options
-- written.  Where the mod's gate refuses (a menu, a warp, no map), 3 stays
-- TILT.  SELECT is left alone: on Crystal it uses the registered item.
-- `nextLevel` is the mod's VoxelState.nextHotkeyLevel.
function Voxel.wrapHotkey(Game2, Pipelines, Input, nextLevel)
  if type(Game2) ~= "table" or Game2.cartVoxelHotkey or type(Game2.hotkey) ~= "function"
      or type(nextLevel) ~= "function" then
    return false
  end
  Game2.cartVoxelHotkey = true
  local hotkey = Game2.hotkey
  Game2.hotkey = function(self, key, ...)
    local hk = Input and Input.hotkeyKey and Input.hotkeyKey(key) or key
    if hk == "3" and Pipelines.get("voxel") and self.pipelineGate then
      local top, world = self:pipelineGate()
      if Pipelines.canToggle("voxel", top, world) then
        local options = self.options or {}
        self.options = options
        Pipelines.setLevel("voxel", nextLevel(Pipelines.level("voxel")))
        Pipelines.syncOptions(options)
        options.tilt, options.gbcfx = 0, 0
        require("src.render.Tilt").setLevel(0)
        if self.save then self.save.options = options end
        if self.persistOptions then self:persistOptions() end
        return true
      end
    end
    return hotkey(self, key, ...)
  end
  return true
end

-- Called last in main.lua, after everything that adds tileset records.  `mod` is the cart's API
-- (`mod.find`, `mod.game.data`).
function Voxel.apply(mod, Log, shapesModule)
  local found, reason = Voxel.find(mod and mod.find)
  if not found then
    Voxel.state = { reason = reason }
    Log.say("voxel: %s; the world draws as before", reason)
    return false
  end
  local data = mod.game and mod.game.data
  local tilesets = data and data.gen2Tilesets
  if type(tilesets) ~= "table" then
    Voxel.state = { reason = "no gen2Tilesets" }
    Log.say("voxel: %s %s found, but there are no tilesets to name", Voxel.MOD_ID, tostring(found.version))
    return false
  end
  local ids, count = Voxel.renameRecords(tilesets)
  Voxel.state = { api = found.api, exports = found.exports, version = found.version, ids = ids }
  Log.say("voxel: %s %s found (profileExtensions %d, tested on %s); %d tilesets named %s*",
    Voxel.MOD_ID, tostring(found.version), Voxel.API_VERSION, Voxel.TESTED, count, Voxel.PREFIX)
  if not shapesModule then
    Voxel.patchOverlays(require("src.world.gen2.World"), require("src.world.gen2.MapNameSign"),
      require(here:gsub("compat%.$", "") .. "Weather"), require("src.render.Playfield"),
      { Font = require("src.render.Font"), GbcPalette = require("src.render.GbcPalette"),
        Playfield = require("src.render.Playfield") })
    local lib = type(found.exports) == "table" and found.exports.lib
    if type(lib) == "table" and type(lib.require) == "function" then
      local ok, err = pcall(function()
        local top = here:gsub("compat%.$", "")
        require(here .. "VoxelBattle").install(lib, found.exports, require(top .. "Options"),
          require(top .. "Forms"), Log)
      end)
      if not ok then Log.say("voxel: the battle fit is off (%s)", tostring(err)) end
      -- The gyms' battlefield (docs/dev/gym-battlefield-plan.md).
      local okField, errField = pcall(function()
        require(here .. "VoxelField").install(lib, data.gen2Maps, require(here:gsub("compat%.$", "") .. "Options"), Log)
      end)
      if not okField then Log.say("voxel: gyms fight on their own floor (%s)", tostring(errField)) end
      local okKey, VoxelState = pcall(lib.require, "VoxelState")
      if okKey and type(VoxelState) == "table" and Voxel.wrapHotkey(require("src.core.Game2"),
          require("src.render.Pipelines"), require("src.core.Input"), VoxelState.nextHotkeyLevel) then
        Log.say("voxel: the 3 key walks the mod's angle ladder")
      end
    end
  end
  -- The snow and ice caves' edges, drawn flat (compat/VoxelEdges.lua).
  local edges = require(here .. "VoxelEdges").install(data.gen2Maps)
  if edges > 0 then Log.say("voxel: %d snow and ice maps flat past their edge", edges) end
  local shapes = shapesModule or require(here .. "VoxelShapes")
  Voxel.state.registered, Voxel.state.report = Voxel.register(found.api, tilesets, shapes, Log)
  -- The pinned tiles past id 255, which the API cannot take
  -- (compat/VoxelHighTiles.lua).
  local lib = type(found.exports) == "table" and found.exports.lib
  if Voxel.state.registered and type(lib) == "table" and type(lib.require) == "function" then
    local okHigh, errHigh = pcall(function()
      require(here .. "VoxelHighTiles").install(lib, Voxel.state.report.high)
    end)
    if not okHigh then Log.say("voxel: tiles past 255 keep the mod's guess (%s)", tostring(errHigh)) end
  end
  return true
end

return Voxel
