-- The daily weather.
--
-- Not Polished's: the cart's, on Polished's overcast seams (Overcast.lua).
-- Every day three routes have a weather of the day:
--
--   * the routes: the outbreaks' routes (a route with grass of Johto, and
--     of Kanto once the player has entered the Hall of Fame; the Orange
--     Islands never), plus Mt. Silver's outside after the Hall of Fame,
--     less the maps Polished already makes rain on (Overcast.MAPS: Azalea
--     and Route 33, the Lake of Rage and Route 43, Goldenrod's coast,
--     Routes 9 and 10 with Zapdos) and Route 3 (NEVER);
--   * the weather: rain or harsh sunlight on any of them, and hail too on
--     Route 44, Route 45 and Mt. Silver's outside (around the Ice Path and
--     the mountain);
--   * both from a hash of the day and the trainer ID (Outbreaks.hash), so
--     the day's weather is the same all day and differs between players.
--
-- What it does on the map:
--
--   * rain: the route answers Overcast.AZALEA to GetOvercastIndex, so it
--     gets Polished's overcast palettes and the overworld rain (and its
--     thunderstorm one time in four) as Azalea does;
--   * every battle on the route starts with the weather for 255 turns
--     (AutomaticBattleWeather, as Polished's overcast rain): rain with
--     DownpourText, sun with SunGotBrightText, hail with HailStartedText.
--     An entry ability (Drizzle and the rest) replaces it.
--   * sun and hail have no overworld drawing (Polished has none to reuse).
--
-- The map sign's second line says it (ui/SongBanner.lua), the AGENDA lists
-- it and the Pokegear's map shows it (ui/DayIcons.lua).
--
-- Mechanisms: Overcast.forWorld and Abilities.automaticWeather wrapped
-- (cart-seams.md).
local GameClock = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".GameClock")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.DailyWeather"):gsub("DailyWeather$", "")

local DailyWeather = {}

-- EXTRAS (Options.extrasOn) takes it away with the rest of the extras.
local function extrasOn(save)
  local ok, Options = pcall(require, ROOT .. "Options")
  return not ok or Options.extrasOn(save)
end

DailyWeather.COUNT = 3
DailyWeather.SALT = 700
DailyWeather.HAIL_MAPS = { ROUTE_44 = true, ROUTE_45 = true, SILVER_CAVE_OUTSIDE = true }
-- Reachable after the Hall of Fame only (its region is Johto's).
DailyWeather.LATE_MAPS = { "SILVER_CAVE_OUTSIDE" }
-- The cable car's ride crosses Route 3, and Polished keeps weather off it.
DailyWeather.NEVER = { ROUTE_3 = true }
DailyWeather.TEXTS = { rain = "DownpourText", sun = "SunGotBrightText", hail = "HailStartedText" }
DailyWeather.FALLBACK = { rain = "It started\nto rain!", sun = "The sunlight\nturned harsh!",
  hail = "It started to\nhail!" }
-- The sign's second line.
DailyWeather.LINES = { rain = "Raining", sun = "Harsh sunlight", hail = "Hailing" }

local function hash(...)
  return require(ROOT .. "Outbreaks").hash(...)
end

-- The candidate maps, sorted: `pools` as Outbreaks.build answers, `skip`
-- a set of maps left out.
function DailyWeather.candidates(pools, kanto, skip)
  skip = skip or {}
  local list, seen = {}, {}
  local function add(m)
    if not seen[m] and not skip[m] and not DailyWeather.NEVER[m] then
      seen[m] = true
      list[#list + 1] = m
    end
  end
  for _, m in ipairs((pools and pools.routes and pools.routes.johto) or {}) do add(m) end
  if kanto then
    for _, m in ipairs((pools and pools.routes and pools.routes.kanto) or {}) do add(m) end
    for _, m in ipairs(DailyWeather.LATE_MAPS) do add(m) end
  end
  table.sort(list)
  return list
end

-- The day's weather: { [map] = "rain" | "sun" | "hail" } on COUNT distinct
-- maps of `list` (fewer when the list is shorter).
function DailyWeather.draw(list, day, trainerId)
  local out, order = {}, {}
  if type(list) ~= "table" or #list == 0 then return out, order end
  local n = math.min(DailyWeather.COUNT, #list)
  for i = 1, n do
    local h = hash(day, trainerId, DailyWeather.SALT + i)
    local idx = h % #list + 1
    while out[list[idx]] do idx = idx % #list + 1 end
    local map = list[idx]
    local kinds = { "rain", "sun" }
    -- Hail where it may, as often as rain and sun together.
    if DailyWeather.HAIL_MAPS[map] then kinds = { "rain", "sun", "hail", "hail" } end
    out[map] = kinds[hash(h, day, i) % #kinds + 1]
    order[#order + 1] = map
  end
  return out, order
end

-- ------------------------------------------------------------ the game

DailyWeather.state = { pools = nil, memo = nil }

local function today()
  return GameClock.today()
end

local function hofEntered(save)
  local ok, HallOfFame = pcall(require, "src.core.gen2.HallOfFame")
  return ok and HallOfFame.hasEntered and HallOfFame.hasEntered(save) and true or false
end

-- The day's weather for `save`: the map table and the maps in draw order.
function DailyWeather.today(save, day)
  if type(save) ~= "table" or not extrasOn(save) then return {}, {} end
  day = day or today()
  local tid = tonumber((save.player or {}).id) or 0
  local kanto = hofEntered(save)
  local m = DailyWeather.state.memo
  if m and m.day == day and m.tid == tid and m.kanto == kanto and m.pools == DailyWeather.state.pools then
    return m.map, m.order
  end
  local Overcast = require(ROOT .. "Overcast")
  local list = DailyWeather.candidates(DailyWeather.state.pools, kanto, Overcast.MAPS)
  local map, order = DailyWeather.draw(list, day, tid)
  DailyWeather.state.memo = { day = day, tid = tid, kanto = kanto, pools = DailyWeather.state.pools,
    map = map, order = order }
  return map, order
end

-- The weather of `mapId` today, or nil.
function DailyWeather.of(save, mapId)
  if not mapId then return nil end
  local map = DailyWeather.today(save)
  return map[mapId]
end

function DailyWeather.line(weather)
  return weather and DailyWeather.LINES[weather] or nil
end

-- AutomaticBattleWeather for the day's weather `weather` on battle `b`.
function DailyWeather.battleWeather(b, weather)
  if not (b and DailyWeather.TEXTS[weather]) then return false end
  b.weather = weather
  b.weatherTurns = 255
  local key = DailyWeather.TEXTS[weather]
  local ok, text = false, nil
  if b.romText then ok, text = pcall(b.romText, b, key) end
  if not (ok and text) then text = DailyWeather.FALLBACK[weather] end
  b:emit({ kind = "weather", weather = weather, text = text })
  return true
end

-- The AGENDA's rows' words: { { map, weather } } in draw order.
function DailyWeather.agenda(save)
  local map, order = DailyWeather.today(save)
  local out = {}
  for _, m in ipairs(order) do out[#out + 1] = { map = m, weather = map[m] } end
  return out
end

function DailyWeather.apply(mod, Log)
  local Outbreaks = require(ROOT .. "Outbreaks")
  DailyWeather.state.pools = Outbreaks.state.pools
  if not DailyWeather.state.pools then
    if Log then Log.say("daily weather: off (no routes)") end
    return false
  end
  local function save() return mod.game and mod.game.save end

  local Overcast = require(ROOT .. "Overcast")
  local forWorld = Patch.original(Overcast, "forWorld")
  Patch.wrap(Overcast, "forWorld", function(world, mapDef, ...)
    local index = forWorld(world, mapDef, ...)
    if index ~= Overcast.NOT or not world then return index end
    local def = mapDef or (world.map and world.map.def)
    local id = def and def.id
    if id and DailyWeather.of(save(), id) == "rain" then return Overcast.AZALEA end
    return index
  end)

  local Abilities = require(ROOT .. "battle.Abilities")
  local automatic = Abilities.automaticWeather
  Abilities.automaticWeather = function(b, ...)
    if automatic and automatic(b, ...) then return true end
    local world = mod.game and mod.game.world
    local id = world and world.map and world.map.id
    local weather = DailyWeather.of(save(), id)
    if weather then return DailyWeather.battleWeather(b, weather) end
    return false
  end

  local okS, SongBanner = pcall(require, ROOT .. "ui.SongBanner")
  if okS and SongBanner.followers then
    SongBanner.followers[#SongBanner.followers + 1] = function(world, game)
      local id = world and world.map and world.map.id
      return DailyWeather.line(DailyWeather.of(game and game.save, id))
    end
  end
  if Log then
    Log.say("daily weather: %d routes before the Hall of Fame",
      #DailyWeather.candidates(DailyWeather.state.pools, false, Overcast.MAPS))
  end
  return true
end

return DailyWeather
