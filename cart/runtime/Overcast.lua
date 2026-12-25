-- Polished's overcast maps: the rainy Azalea Town and Route 33 (and, later
-- in the story, the Lake of Rage, Route 43, Goldenrod under the Rockets and
-- Stormy Beach, and Routes 9 and 10 while Zapdos is there).
--
-- GetOvercastIndex (engine/events/overcast.asm) answers one number for the
-- map standing on screen, and everything else reads it:
--
--   * `special Special_GetOvercastIndex`: the maps' MAPCALLBACK_TILES pick
--     their `Raining` blocks with `changemapblocks` (AzaleaTownRainScript).
--     Polished's blockdata is LZ-compressed, so the cache carries the blocks
--     each `changemapblocks` names, decompressed (src/polished/Scripts.lua),
--     and the cart's wrapped World:blockdataAt answers from them.
--   * LoadMapPals: SpecialBGPalettes' PAL_FOR_OVERCAST row (the overcast
--     colours by period), OvercastRoofPals instead of the map group's roofs,
--     and OvercastOBPalette for the 20 time-of-day sprite palettes
--     (MapPalettes.lua asks `pal.overcastIndex`).
--   * AutomaticBattleWeather (engine/battle/core.asm): rain for 255 turns
--     and DownpourText after the send-outs, before the entry abilities.
--   * SetCurrentWeather (engine/overworld/weather.asm): rain on the
--     overworld or a thunderstorm, fixed for each map (Weather.lua draws it).
--
-- v3.3.0 also draws four random maps a day (CheckGenericOvercast).  That is
-- left out: the cart's own daily weather (DailyWeather.lua) does it.
--
-- The map's music does not change: Polished's overcast music handler is
-- GetMapMusic itself.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local Overcast = {}

Overcast.NOT = 0
Overcast.AZALEA = 1
Overcast.LAKE_OF_RAGE = 2
Overcast.STORMY_BEACH = 3
Overcast.ROUTE_10 = 4

-- constants/event_flags.asm (counted from const_def).
Overcast.EVENTS = {
  AZALEA_TOWN_SLOWPOKES = 1739,
  GOLDENROD_CITY_ROCKET_TAKEOVER = 1691,
  LAKE_OF_RAGE_CIVILIANS = 1805,
  ROUTE_10_ZAPDOS = 2048,
}

-- GetWeekday: SUNDAY is 0.
local MONDAY, WEDNESDAY, FRIDAY = 1, 3, 5

Overcast.MAPS = {
  AZALEA_TOWN = "azalea", ROUTE_33 = "azalea",
  LAKE_OF_RAGE = "lake", ROUTE_43 = "lake",
  STORMY_BEACH = "stormy",
  ROUTE_34_COAST = "goldenrod", ROUTE_34 = "goldenrod",
  MAGNET_TUNNEL_WEST = "goldenrod", GOLDENROD_CITY = "goldenrod",
  ROUTE_9 = "zapdos", ROUTE_10_NORTH = "zapdos",
}

-- wOvercastCurIntensity: the maps where it storms; it only rains on the
-- others of MAPS.
Overcast.STORMS = { LAKE_OF_RAGE = true, ROUTE_43 = true, STORMY_BEACH = true, ROUTE_10_NORTH = true }

-- Each kind's own condition: `isSet(event)` and `weekday`, 0 (Sunday) to 6.
local KINDS = {
  -- Sunday, Tuesday, Thursday and Saturday.
  azalea = function(_, weekday)
    if weekday == MONDAY or weekday == WEDNESDAY or weekday == FRIDAY then return Overcast.NOT end
    return Overcast.AZALEA
  end,
  -- Always until the civilians are back, then on Monday, Wednesday and
  -- Friday.
  lake = function(isSet, weekday)
    if isSet(Overcast.EVENTS.LAKE_OF_RAGE_CIVILIANS) then return Overcast.LAKE_OF_RAGE end
    if weekday == MONDAY or weekday == WEDNESDAY or weekday == FRIDAY then return Overcast.LAKE_OF_RAGE end
    return Overcast.NOT
  end,
  -- Only while the Rockets hold Goldenrod.
  goldenrod = function(isSet)
    if isSet(Overcast.EVENTS.GOLDENROD_CITY_ROCKET_TAKEOVER) then return Overcast.NOT end
    return Overcast.STORMY_BEACH
  end,
  stormy = function() return Overcast.STORMY_BEACH end,
  -- Only while Zapdos is on Route 10.  As in the ROM, the flag is clear until
  -- the first visit there, so Route 9 has rain before it too.
  zapdos = function(isSet)
    if isSet(Overcast.EVENTS.ROUTE_10_ZAPDOS) then return Overcast.NOT end
    return Overcast.ROUTE_10
  end,
}

-- GetOvercastIndex for the map `mapId`.  Nowhere until the Slowpokes are
-- back in Azalea (the well is clear).
function Overcast.index(mapId, isSet, weekday)
  local kind = KINDS[Overcast.MAPS[mapId or ""] or ""]
  if not kind or isSet(Overcast.EVENTS.AZALEA_TOWN_SLOWPOKES) then return Overcast.NOT end
  return kind(isSet, weekday)
end

-- Whether the rain of `mapId` is a thunderstorm; nil on a map that is not
-- one of these (the daily weather's), which rolls for it.
function Overcast.storm(mapId)
  if not Overcast.MAPS[mapId or ""] then return nil end
  return Overcast.STORMS[mapId] == true
end

-- The index for a world's map (or `mapDef`'s, when given).
function Overcast.forWorld(world, mapDef)
  if not world then return Overcast.NOT end
  local def = mapDef or (world.map and world.map.def)
  local id = def and def.id
  if not id or not Overcast.MAPS[id] then return Overcast.NOT end
  local events = world.events
  local function isSet(n) return events and events:get(n) and true or false end
  local ok, day = pcall(world.weekday, world)
  return Overcast.index(id, isSet, ok and day or 0)
end

-- The blocks `changemapblocks` names, by bank * 0x10000 + address.
Overcast.blocks = {}

function Overcast.registerBlocks(cmd)
  local t = cmd and cmd.target
  if t and t.bank and t.address and type(cmd.blocks) == "table" then
    Overcast.blocks[t.bank * 0x10000 + t.address] = cmd.blocks
  end
end

-- World:blockdataAt, answering first from the blocks the cache carries.
function Overcast.patchBlocks(World)
  if World.cartOvercastBlocks then return end
  World.cartOvercastBlocks = true
  local blockdataAt = Patch.original(World, "blockdataAt")
  Patch.wrap(World, "blockdataAt", function(self, bank, address, ...)
    local blocks = bank and address and Overcast.blocks[bank * 0x10000 + address]
    if blocks then return blocks, 0 end
    return blockdataAt(self, bank, address, ...)
  end)
end

-- SpriteRenderer.setObjPalette: the engine keys a sprite's colour bake by
-- the period and the palette id ("gen2:DAY:0"), so the overcast colours of
-- the same id would get the clear bake; the colours join the key.
function Overcast.patchSpriteBakes(SpriteRenderer)
  if SpriteRenderer.cartOvercastBakes then return end
  SpriteRenderer.cartOvercastBakes = true
  local setObjPalette = Patch.original(SpriteRenderer, "setObjPalette")
  Patch.wrap(SpriteRenderer, "setObjPalette", function(self, colors, group, ...)
    if type(colors) == "table" and type(group) == "string" then
      local parts = {}
      for i = 1, 4 do
        local c = colors[i]
        if type(c) == "table" then parts[#parts + 1] = (c[1] or 0) .. "." .. (c[2] or 0) .. "." .. (c[3] or 0) end
      end
      group = group .. ":" .. table.concat(parts, "/")
    end
    return setObjPalette(self, colors, group, ...)
  end)
end

-- AutomaticBattleWeather's rain, on the engine's battle `b`.  Answers true
-- when it rains.
function Overcast.battleWeather(b, index)
  if (index or 0) == 0 then return false end
  b.weather = "rain"
  b.weatherTurns = 255
  local text = b.romText and b:romText("DownpourText") or "It started\nto rain!"
  b:emit({ kind = "weather", weather = "rain", text = text })
  return true
end

-- Installs everything.  `cache` is the cart's Cache; its palette table is
-- the one MapPalettes.apply hung on the engine's.
function Overcast.apply(mod, cache, Log)
  local runtime = mod.path:gsub("[/\\]", ".") .. ".runtime."
  local function world() return mod.game and mod.game.world end
  local function index() return Overcast.forWorld(world()) end
  Overcast.patchBlocks(require("src.world.gen2.World"))
  Overcast.patchSpriteBakes(require("src.render.SpriteRenderer"))
  local palettes = cache:data("palettes")
  palettes.overcastIndex = function(mapDef) return Overcast.forWorld(world(), mapDef) end
  require(runtime .. "battle.Abilities").automaticWeather = function(b)
    return Overcast.battleWeather(b, index())
  end
  local function storm()
    local w = world()
    return Overcast.storm(w and w.map and w.map.id)
  end
  require(runtime .. "Weather").apply(mod, cache, index, Log, storm)
  return true
end

return Overcast
