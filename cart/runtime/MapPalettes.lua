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
--   1. SpecialBGPalettes, first matching rule wins: by map, by landmark or by
--      tileset.  `single` is seven palettes, `timeOfDay` seven per period,
--      `routine` the Pokemon Center's or the Mart's seven.
--   2. Otherwise the environment's row for the period: seven indices into
--      the 44-row pool.
--   3. Slot 8 is the text palette, the same in every set.
--   4. On TOWN, ROUTE and ISOLATED maps (never on the snowtop tileset) the
--      map group's roof pair for the period replaces colours 1 and 2 of the
--      roof slot.
-- Overcast: `pal.overcastIndex(mapDef)` (Overcast.lua)
-- answers GetOvercastIndex; on an overcast map the PAL_FOR_OVERCAST rule
-- matches, the roofs come from OvercastRoofPals (by the index, on any
-- environment) and the 20 time-of-day sprite palettes from
-- OvercastOBPalette.
-- Darkness: a map header's IN_DARKNESS bit (the cache's
-- `inDarkness`) makes ReplaceTimeOfDayPals pick DARKNESS_PALSET until Flash
-- is used (wStatusFlags bit 2); then the map's own palette (PALETTE_NITE in
-- Dark Cave) applies.  The engine knows darkness only as PALETTE_DARK, so the
-- cart wraps Palettes.daytimeFor to answer "DARK" there; the "darkness"
-- SpecialBGPalettes rule matches in that period, and the sprites take
-- DarknessOBPalette (the cache's darknessObjects, the 20 time-of-day and the
-- 16 single palettes in one block).
-- Not done yet, and listed in cart-seams.md: the Pokemon
-- Center's region floor colour and the Mart's blue palette (none is on the
-- New Bark maps).  The eight PAL_OW_COPY_BG_*
-- object palettes copy the map's BG palettes (objectSet).
--
-- Sprites: Palettes.spritePalette indexes objectSet with a sprite's or an
-- object_event's 0-based palette id.  Polished's ids run over
-- objectPaletteOrder: the 20 time-of-day palettes, then the 16 single ones,
-- then the COPY_BG ones; objectSet lays them out in that order, and the
-- wrapped Palettes.objectPaletteId reads the object's id from the cache.
--
-- The clock: Polished has four periods (MORN from 5, DAY from 9, EVE from
-- 17, NITE from 21) where Crystal has three (4, 10, 18).  The cart wraps
-- Palettes.clockDaytime, which the whole engine asks, to answer with
-- Polished's hours and the EVE period.  Code that keys a table by the
-- period and does not know EVE falls back to DAY there (encounters,
-- VAR_TIMEOFDAY), which is listed too.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MapPalettes = {}

MapPalettes.TEXT_ROW = 8 -- the pool's text row; every period's 8th row is the same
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

-- The seven palettes a special rule loads, or nil.
local function specialSeven(pal, rule, daytime)
  if rule.type == "single" then
    return pal.specialSources[rule.source]
  elseif rule.type == "timeOfDay" then
    local byTime = pal.specialSources[rule.source]
    return byTime and (byTime[daytime] or byTime.DAY)
  elseif rule.type == "routine" then
    if rule.routine == "PokeCenterSpecialCase" then return pal.pokeCenter end
    if rule.routine == "MartSpecialCase" then return pal.mart end
  end
  return nil
end

local function roofApplies(pal, mapDef)
  if baseTileset(mapDef) == pal.roofSkipTileset then return false end
  for _, env in ipairs(pal.roofEnvironments or {}) do
    if env == mapDef.environment then return true end
  end
  return false
end

-- The eight BG palettes for this map and period, { {r,g,b} x4 } x8.
function MapPalettes.bgSet(pal, mapDef, daytime)
  mapDef = mapDef or {}
  local set = {}
  local rule = MapPalettes.specialRule(pal, mapDef, daytime)
  local seven = rule and specialSeven(pal, rule, daytime)
  if seven then
    for slot = 1, 7 do set[slot] = copy4(seven[slot]) end
  else
    local row = pal.environments[mapDef.environment] or pal.environments.TOWN
    local indices = row and (row[daytime] or row.DAY)
    if not indices then return nil end
    for slot = 1, 7 do set[slot] = copy4(pal.bg[indices[slot]]) end
  end
  set[8] = copy4(pal.bg[MapPalettes.TEXT_ROW])

  -- Overcast maps have their own roof table, on any environment (but not
  -- on the snowtop tileset, which keeps no roof at all).
  local overcast = MapPalettes.overcast(pal, mapDef)
  local overcastRoof = overcast ~= 0 and daytime ~= "DARK" and baseTileset(mapDef) ~= pal.roofSkipTileset
    and pal.overcastRoofs and pal.overcastRoofs[overcast - 1]
  if daytime ~= "DARK" and (overcastRoof or roofApplies(pal, mapDef)) then
    local roof = overcastRoof or (pal.roofs and pal.roofs[mapDef.group])
    local pair = roof and ((daytime == "EVE" and roof.eve)
      or (daytime == "NITE" and roof.nite) or roof.mornDay)
    local slot = set[pal.roofSlot or 7]
    if pair and pair[1] and pair[2] and slot then
      slot[2] = { pair[1][1], pair[1][2], pair[1][3] }
      slot[3] = { pair[2][1], pair[2][2], pair[2][3] }
    end
  end
  -- The COPY_BG object palettes follow the map's (objectSet); the table
  -- only changes when a colour does, so sprite images baked from it stay.
  local parts = {}
  for _, row in ipairs(set) do
    for _, c in ipairs(row) do parts[#parts + 1] = table.concat(c, ",") end
  end
  local sig = table.concat(parts, ";")
  if sig ~= pal.currentBgSig then pal.currentBg, pal.currentBgSig = set, sig end
  return set
end

-- The OBJ palettes for the period: the time-of-day ones, then the single
-- ones, in the id order sprites' paletteId uses (objectPaletteOrder).
-- Then the eight PAL_OW_COPY_BG_* ones: the map's own BG palettes in slot
-- order (GRAY, RED, GREEN, WATER, YELLOW, BROWN, ROOF, TEXT), from the last
-- bgSet, so a cut tree (COPY_BG_GREEN) wears the trees' colours.
function MapPalettes.objectSet(pal, daytime)
  pal.objectSets = pal.objectSets or {}
  local period = daytime or "DAY"
  -- On an overcast map the 20 time-of-day palettes are OvercastOBPalette's.
  local overcast = MapPalettes.overcast(pal, nil) ~= 0 and pal.overcastObjects
  local key = overcast and (period .. "/overcast") or period
  local set = pal.objectSets[key]
  if set and set.bg == pal.currentBg then return set end
  local dark = period == "DARK" and pal.darknessObjects
  local source = overcast or pal.objects
  local timed = dark or (source and (source[period] or source.DAY))
  if not timed then return nil end
  set = { bg = pal.currentBg }
  for i, p in ipairs(timed) do set[i] = p end
  if not dark then
    for _, p in ipairs(pal.singleObjects or {}) do set[#set + 1] = p end
  end
  for slot = 1, 8 do
    if not (pal.currentBg and pal.currentBg[slot]) then break end
    set[#set + 1] = pal.currentBg[slot]
  end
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
