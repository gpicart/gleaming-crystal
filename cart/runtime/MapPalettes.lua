-- Polished's world colours and clock, through the engine's palette module.
--
-- The engine resolves every BG and OBJ palette through two functions of
-- src/world/gen2/Palettes.lua, Palettes.bgSet and Palettes.objectSet, with
-- the world's palette table (game.data.gen2Palettes, Crystal's) as their
-- first argument.  That table also feeds the menus, the battle and the
-- trainer and Pokemon pics, which stay Crystal's for now, so the cart does
-- not replace it: it hangs Polished's table on it as `polished` and wraps
-- the two functions to answer from that table when it is there.  Both are
-- patches of an engine module (docs/dev/cart-seams.md).
--
-- How Polished picks the eight BG palettes of a map (LoadMapPals, from the
-- facts file and the cache's palettes.lua):
--   1. The environment's row for the period: seven indices into the pool.
--      Slot 8 is the text palette, the same in every set.
--   2. SpecialBGPalettes goes over some of those slots, first matching rule
--      wins: by map, by landmark or by tileset.  `single` is one set,
--      `timeOfDay` one per period, `timeWeather` one per period and another
--      four for overcast, `copyOf` another slot of the same map, `routine`
--      the Pokemon Center's, the Mart's, the Magnet Train's or the hidden
--      grottoes' (ROUTINES).
--   3. On TOWN, ROUTE and ISOLATED maps, but for the roofSkipTilesets, the
--      map group's roof pair for the period replaces colours 1 and 2 of the
--      roof slot.
--   4. A map with `usepaletteswap` rows changes some of the eight and gets
--      one more for each rectangle (PaletteSwaps.lua).
-- Overcast: `pal.overcastIndex(mapDef)` (Overcast.lua)
-- answers GetOvercastIndex; on an overcast map the PAL_FOR_OVERCAST rule
-- matches, the roofs come from OvercastRoofPals and the time-of-day sprite
-- palettes from OvercastOBPalette.
-- Darkness: a map header's IN_DARKNESS bit (the cache's
-- `inDarkness`) makes ReplaceTimeOfDayPals pick DARKNESS_PALSET until Flash
-- is used (wStatusFlags bit 2); then the map's own palette (PALETTE_NITE in
-- Dark Cave) applies.  The engine knows darkness only as PALETTE_DARK, so the
-- cart wraps Palettes.daytimeFor to answer "DARK" there; the "darkness"
-- SpecialBGPalettes rule matches in that period, and the time-of-day sprite
-- palettes come from DarknessOBPalette.
--
-- Sprites: Palettes.spritePalette indexes objectSet with a sprite's or an
-- object_event's 0-based palette id.  Polished's ids run over
-- objectPaletteOrder: the time-of-day palettes, then the single ones, then
-- the COPY_BG ones; objectSet lays them out in that order, and the
-- wrapped Palettes.objectPaletteId reads the object's id from the cache.
-- Past them, ids from MON_PALETTES on are a Pokemon icon's two colours
-- (monPaletteId).
--
-- The clock: Polished has four periods (MORN from 5, DAY from 9, EVE from
-- 17, NITE from 21) where Crystal has three (4, 10, 18).  The cart wraps
-- Palettes.clockDaytime, which the whole engine asks, to answer with
-- Polished's hours and the EVE period.  Code that keys a table by the
-- period and does not know EVE falls back to DAY there (encounters,
-- VAR_TIMEOFDAY), which is listed too.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local PaletteSwaps = require((((...) or "cart.runtime."):match("^(.-runtime%.)") or "cart.runtime.") .. "PaletteSwaps")
local MapPalettes = {}

MapPalettes.TEXT_ROW = 8 -- the pool's text row; every period's 8th row is the same
MapPalettes.GREEN_SLOT = 3 -- PAL_BG_GREEN, 1-based
MapPalettes.HOURS = { MORN = 5, DAY = 9, EVE = 17, NITE = 21 }

local function copy4(pal)
  local out = {}
  for i = 1, 4 do
    local c = pal and pal[i] or { 0, 0, 0 }
    out[i] = { c[1], c[2], c[3] }
  end
  return out
end

-- The hour when a caller passes none; GameClock.apply points it at the
-- game's clock.
function MapPalettes.currentHour()
  return tonumber(os.date("%H")) or 12
end

-- Polished's period for an hour of the clock.
function MapPalettes.clockDaytime(hour)
  -- No hour given: the game's own clock (GameClock.lua), not the PC's.
  if not hour then hour = MapPalettes.currentHour() end
  hour = math.floor(hour) % 24
  local h = MapPalettes.HOURS
  if hour < h.MORN then return "NITE" end
  if hour < h.DAY then return "MORN" end
  if hour < h.EVE then return "DAY" end
  if hour < h.NITE then return "EVE" end
  return "NITE"
end

local function baseTileset(mapDef)
  return mapDef.baseTileset or mapDef.tileset
end

-- GetOvercastIndex for the map (0 when nothing answers it).
function MapPalettes.overcast(pal, mapDef)
  return pal.overcastIndex and pal.overcastIndex(mapDef) or 0
end

-- The special rule this map matches, or nil.
function MapPalettes.specialRule(pal, mapDef, daytime)
  for _, rule in ipairs(pal.special or {}) do
    local s = rule.selector
    local hit
    if s == "darkness" then
      hit = daytime == "DARK"
    elseif s == "map" then
      -- A cart map that wears another map's colours (an Elite Four room's
      -- battlefield, compat/VoxelField.lua) names it in paletteGroup/Map.
      hit = rule.group == (mapDef.paletteGroup or mapDef.group) and rule.map == (mapDef.paletteMap or mapDef.map)
    elseif s == "landmark" then
      hit = rule.landmark ~= nil and rule.landmark == mapDef.landmark
    elseif s == "tileset" then
      hit = rule.tileset == baseTileset(mapDef)
    elseif s == "overcast" then
      hit = MapPalettes.overcast(pal, mapDef) ~= 0
    end
    if hit then return rule end
  end
  return nil
end

-- The BG slot whose colours the Pokemon Center's floor (the roof slot) takes
-- on this map, or nil for its own; Region.lua answers it by region.
function MapPalettes.pokeCenterFloor(_mapDef) return nil end

-- The map a hidden grotto was entered from; Grottoes.lua answers it.
function MapPalettes.grottoEntrance() return nil end

-- Copies `palettes` over the slots from `first` on; slot 8 is the text's.
local function lay(set, first, palettes)
  for i, colors in ipairs(palettes or {}) do
    local slot = first + i - 1
    if slot < MapPalettes.TEXT_ROW then set[slot] = copy4(colors) end
  end
end

-- The routines of LoadSpecialMapPalette (engine/tilesets/tileset_palettes.asm),
-- each on the set the environment filled.
local ROUTINES = {}

function ROUTINES.PokeCenterSpecialCase(pal, set, rule, mapDef)
  lay(set, rule.first, pal.pokeCenter)
  local floor = MapPalettes.pokeCenterFloor(mapDef)
  if floor then set[pal.roofSlot] = copy4(set[floor]) end
end

function ROUTINES.MartSpecialCase(pal, set, rule, mapDef)
  lay(set, rule.first, pal.mart)
  local blocks, generic = mapDef.blockdata, pal.genericMartBlocks
  if blocks and generic and blocks.bank == generic.bank and blocks.address == generic.address then
    set[pal.martBlueSlot] = copy4(pal.martBlue)
  end
end

-- The ride's own scene is a TOWN and keeps the environment's colours.
function ROUTINES.MagnetTrainSpecialCase(pal, set, rule, mapDef)
  if mapDef.environment ~= "TOWN" then lay(set, rule.first, pal.mart) end
end

function ROUTINES.HiddenGrottoSpecialCase(pal, set, rule, _mapDef, daytime)
  lay(set, rule.first, daytime == "NITE" and pal.hiddenGrotto.nite or pal.hiddenGrotto.day)
  local from = pal.hiddenGrottoCopies[MapPalettes.grottoEntrance() or ""]
  if not from then return end
  local leaves, roof = copy4(set[from]), set[pal.roofSlot]
  set[MapPalettes.GREEN_SLOT] = leaves
  for color = 2, 4 do roof[color] = leaves[color] end
end

-- What a rule's `source` gives for the period, the overcast one if it has it.
local function rulePalettes(pal, rule, mapDef, daytime)
  local source = pal.specialSources[rule.source]
  if not source or rule.type == "single" then return source end
  if source.overcast and MapPalettes.overcast(pal, mapDef) ~= 0 then source = source.overcast end
  return source[daytime] or source.DAY
end

-- Lays the first special rule that matches over the environment's colours.
function MapPalettes.applySpecial(pal, set, mapDef, daytime)
  local rule = MapPalettes.specialRule(pal, mapDef, daytime)
  if not rule then return end
  if rule.routine then
    local routine = ROUTINES[rule.routine]
    if routine then routine(pal, set, rule, mapDef, daytime) end
  elseif rule.copyOf then
    set[rule.first] = copy4(set[rule.copyOf])
  else
    lay(set, rule.first, rulePalettes(pal, rule, mapDef, daytime))
  end
end

local function roofApplies(pal, mapDef)
  if (pal.roofSkipTilesets or {})[baseTileset(mapDef)] then return false end
  for _, env in ipairs(pal.roofEnvironments or {}) do
    if env == mapDef.environment then return true end
  end
  return false
end

-- A map group's two roof colours for the period.
local function roofPair(pal, mapDef, daytime, group)
  local roofs = MapPalettes.overcast(pal, mapDef) ~= 0 and pal.overcastRoofs or pal.roofs
  local roof = roofs and roofs[group]
  return roof and ((daytime == "EVE" and roof.eve)
    or (daytime == "NITE" and roof.nite) or roof.mornDay)
end

-- The map group's roof colours for the period, over the roof slot's two.
function MapPalettes.applyRoof(pal, set, mapDef, daytime)
  if daytime == "DARK" or not roofApplies(pal, mapDef) then return end
  local pair = roofPair(pal, mapDef, daytime, mapDef.group)
  local slot = set[pal.roofSlot]
  if not (pair and pair[1] and pair[2] and slot) then return end
  slot[2] = { pair[1][1], pair[1][2], pair[1][3] }
  slot[3] = { pair[2][1], pair[2][2], pair[2][3] }
end

-- The COPY_BG object palettes follow the map's (objectSet); the table
-- only changes when a colour does, so sprite images baked from it stay.
local function rememberBg(pal, set)
  local parts = {}
  for _, row in ipairs(set) do
    for _, c in ipairs(row) do parts[#parts + 1] = table.concat(c, ",") end
  end
  local sig = table.concat(parts, ";")
  if sig ~= pal.currentBgSig then pal.currentBg, pal.currentBgSig = set, sig end
end

-- The eight BG palettes for this map and period, { {r,g,b} x4 } x8.
function MapPalettes.bgSet(pal, mapDef, daytime)
  mapDef = mapDef or {}
  local row = pal.environments[mapDef.environment] or pal.environments.TOWN
  local indices = row and (row[daytime] or row.DAY)
  if not indices then return nil end
  local set = {}
  for slot = 1, 7 do set[slot] = copy4(pal.bg[indices[slot]]) end
  set[8] = copy4(pal.bg[MapPalettes.TEXT_ROW])
  MapPalettes.applySpecial(pal, set, mapDef, daytime)
  MapPalettes.applyRoof(pal, set, mapDef, daytime)
  local look = mapDef.cartSwaps and { set = set, daytime = daytime,
    overcast = MapPalettes.overcast(pal, mapDef) ~= 0,
    roofPair = function(group) return roofPair(pal, mapDef, daytime, group) end }
  if look then PaletteSwaps.base(mapDef.cartSwaps, look) end
  rememberBg(pal, set)
  if look then PaletteSwaps.extend(mapDef.cartSwaps, look) end
  return set
end

-- A Pokemon's icon on the map has two colours (OverworldMonIconColors): the
-- palette `dark`, with colour 1 from colour 2 of the palette `light`
-- (CopyMonIconLightColor).  Its id is past every PAL_OW_* one.
MapPalettes.MON_PALETTES = 256
function MapPalettes.monPaletteId(dark, light)
  if not light then return dark end
  return MapPalettes.MON_PALETTES + light * 16 + dark
end

-- An object set's missing index: a monPaletteId's palette, kept once made.
local MON_PALETTE_ROWS = {
  __index = function(set, index)
    local pair = type(index) == "number" and index - 1 - MapPalettes.MON_PALETTES or -1
    if pair < 0 then return nil end
    local dark, light = rawget(set, pair % 16 + 1), rawget(set, math.floor(pair / 16) + 1)
    if not (dark and light) then return nil end
    local row = { dark[1], light[3], dark[3], dark[4] }
    rawset(set, index, row)
    return row
  end,
}

-- The PAL_OW_COPY_BG_* palettes: the map's own BG palettes in slot order
-- (GRAY, RED, GREEN, WATER, YELLOW, BROWN, ROOF, TEXT), from the last bgSet,
-- so a cut tree (COPY_BG_GREEN) wears the trees' colours; then WHITE and
-- GRASS, GRAY's and GREEN's with the lightest colour twice.
-- `copied` tells applySpritePalette that the colours are this map's
-- (patchCopies).
local function addCopies(set, bg)
  if not bg then return end
  for slot = 1, 8 do
    bg[slot].copied = true
    set[#set + 1] = bg[slot]
  end
  for _, slot in ipairs({ 1, MapPalettes.GREEN_SLOT }) do
    local c = bg[slot]
    set[#set + 1] = { c[1], c[1], c[2], c[3], copied = true }
  end
end

-- A copied palette in a few letters: its own colours.
function MapPalettes.copyKey(colors)
  local parts = {}
  for i = 1, 4 do parts[i] = ("%x.%x.%x"):format(unpack(colors[i])) end
  return table.concat(parts, "-")
end

-- The engine keeps a sprite's baked image by period and palette id.  A
-- copied palette's colours are the map's, so a cut tree baked in a cave kept
-- the cave's colours in Violet City: those are kept by their colours too.
-- And the copies follow the last map baked, which can be a neighbour, or the
-- map before when this one was baked already: `ownBg` puts the map the
-- player is on back.
function MapPalettes.ownBg(world)
  local pal, def = world.palettes and world.palettes.polished, world.map and world.map.def
  if not (pal and def) then return end
  local key = ("%s:%s:%s"):format(world.map.id, tostring(world.daytime), MapPalettes.overcast(pal, def))
  local own = pal.ownBg
  if not (own and own.key == key) then
    if not MapPalettes.bgSet(pal, def, world.daytime or "DAY") then return end
    own = { key = key, bg = pal.currentBg, sig = pal.currentBgSig }
    pal.ownBg = own
  end
  pal.currentBg, pal.currentBgSig = own.bg, own.sig
end

function MapPalettes.patchCopies(World)
  local paint = Patch.original(World, "applySpritePalette")
  Patch.wrap(World, "applySpritePalette", function(self, entity, ...)
    MapPalettes.ownBg(self)
    local out = paint(self, entity, ...)
    local sprite = entity and entity.sprite
    local colors = sprite and sprite.objColors
    if colors and colors.copied then
      sprite:setObjPalette(colors, sprite.objGroup .. ":" .. MapPalettes.copyKey(colors))
    end
    return out
  end)
end

-- The time-of-day object palettes: in the dark, under an overcast sky, or
-- the period's.
local function timedObjects(pal, period, overcast)
  if period == "DARK" and pal.darknessObjects then return pal.darknessObjects end
  local source = overcast and pal.overcastObjects or pal.objects
  return source and (source[period] or source.DAY)
end

-- The OBJ palettes for the period, in the id order sprites' paletteId uses
-- (objectPaletteOrder): the time-of-day ones, the single ones, the copies.
function MapPalettes.objectSet(pal, daytime)
  pal.objectSets = pal.objectSets or {}
  local period = daytime or "DAY"
  local overcast = MapPalettes.overcast(pal, nil) ~= 0
  local key = overcast and (period .. "/overcast") or period
  local set = pal.objectSets[key]
  if set and set.bg == pal.currentBg then return set end
  local timed = timedObjects(pal, period, overcast)
  if not timed then return nil end
  set = setmetatable({ bg = pal.currentBg }, MON_PALETTE_ROWS)
  for i, p in ipairs(timed) do set[i] = p end
  for _, p in ipairs(pal.singleObjects or {}) do set[#set + 1] = p end
  addCopies(set, pal.currentBg)
  pal.objectSets[key] = set
  return set
end

-- ReplaceTimeOfDayPals' IN_DARKNESS arm: "DARK" until Flash, else nil.
function MapPalettes.darkness(mapDef, flashUsed)
  if mapDef and mapDef.inDarkness and not flashUsed then return "DARK" end
  return nil
end

-- The clock's word for EVE.  gen1recomp v0.4.7's Clock.daytimeLabel (which
-- InitClock prints as "<word> <hour> o'clock") looks the period up in a
-- MORN/DAY/NITE table, so with the wrapped clockDaytime below it got nil for
-- 17:00-20:59 and RomText raised "ROM text nil is not in the cache": setting
-- the clock at new game crashed on those hours (gpicart's playtest, 2026-11-16).
-- Polished prints EVE_String there (engine/rtc/timeset.asm GetTimeOfDayString,
-- ROM $24:490f "EVE@"); its cache has no label for it, so the word is ours.
MapPalettes.EVE_LABEL = "GetTimeOfDayString.eve_string"
MapPalettes.EVE_STRING = "EVE"

-- Wraps Clock.daytimeLabel to answer EVE; the other periods stay the engine's.
function MapPalettes.wrapClockLabel(Clock)
  local daytimeLabel = Clock and Clock.daytimeLabel
  if type(daytimeLabel) ~= "function" then return false end
  Patch.wrap(Clock, "daytimeLabel", function(hour, data, ...)
    if MapPalettes.clockDaytime(hour) == "EVE" then
      local text = data and data.text and data.text[MapPalettes.EVE_LABEL]
      return text or MapPalettes.EVE_STRING
    end
    return daytimeLabel(hour, data, ...)
  end)
  return true
end

-- Installs everything.  `polished` is the cache's palettes table.
function MapPalettes.apply(mod, polished)
  local Palettes = require("src.world.gen2.Palettes")
  local data = mod.game and mod.game.data
  local crystal = data and data.gen2Palettes
  if not crystal then return false, "no game.data.gen2Palettes" end
  crystal.polished = polished

  local bgSet = Patch.original(Palettes, "bgSet")
  local objectSet = Patch.original(Palettes, "objectSet")
  Patch.wrap(Palettes, "bgSet", function(set, mapDef, daytime, ...)
    local pal = type(set) == "table" and set.polished
    if pal then return MapPalettes.bgSet(pal, mapDef, daytime) end
    return bgSet(set, mapDef, daytime, ...)
  end)
  Patch.wrap(Palettes, "objectSet", function(set, daytime, ...)
    local pal = type(set) == "table" and set.polished
    if pal then return MapPalettes.objectSet(pal, daytime) end
    return objectSet(set, daytime, ...)
  end)
  -- An object_event's own palette: Crystal stores the PAL_NPC_* number and
  -- keeps its low three bits; the cart's cache stores Polished's name and
  -- its 0-based id in objectPaletteOrder, which is the index objectSet uses.
  local objectPaletteId = Patch.original(Palettes, "objectPaletteId")
  Patch.wrap(Palettes, "objectPaletteId", function(objDef, ...)
    local p = objDef and objDef.palette
    if type(p) == "string" then return objDef.paletteId end
    return objectPaletteId(objDef, ...)
  end)
  Patch.replace(Palettes, "clockDaytime", MapPalettes.clockDaytime)
  local okClock, Clock = Patch.require("src.core.gen2.Clock")
  if okClock then MapPalettes.wrapClockLabel(Clock) end
  local daytimeFor = Patch.original(Palettes, "daytimeFor")
  Patch.wrap(Palettes, "daytimeFor", function(mapDef, hour, flashUsed, ...)
    local dark = MapPalettes.darkness(mapDef, flashUsed)
    if dark then return dark end
    return daytimeFor(mapDef, hour, flashUsed, ...)
  end)
  return true
end

return MapPalettes
