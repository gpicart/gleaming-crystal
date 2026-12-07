-- The news station.
--
-- Not Polished's: the cart's.  One more row on the dial in every region,
-- 17.5 GLEAMING NEWS (knob 68, between Places and People and Let's All
-- Sing; the plan's 20.5 is the Evolution Radio's knob near the Lake of
-- Rage), once the player has the radio card.  It is a talk station: one
-- calm song (Oak's talk's) and, in the card's box, the day's news two rows
-- at a time, in a fixed order that repeats:
--
--   the day and the period; the outbreak (this counts as "told", as Oak's
--   talk does, so the AGENDA and the map show it); the weather's routes;
--   what the Underground market sells today, once it is open; where the
--   alpha is; where the wanderer is; whether a challenger is waiting;
--   Cap and Laser beating Red, for three days.
--
-- A piece whose event does not exist for this save is left out.  Like the
-- ROM's talk stations it does not keep playing across maps.
--
-- Mechanisms: wraps on Pokegear.stations, Pokegear.tuneRadio and
-- Pokegear.tickRadio; ui/Pokegear.lua's stationLines (the card's box).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.radio.News"):gsub("radio%.News$", "")

local News = {}

News.ROW = { knob = 68, frequency = "17.5", station = "GLEAMING_NEWS", name = "GLEAMING NEWS", cart = "news" }
News.SONG = "Music_ProfOaksPokemonTalk"
News.FRAMES = 150
News.WEEKDAYS = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
News.PERIODS = { MORN = "morning", DAY = "day", EVE = "evening", NITE = "night", DARK = "night" }
News.WEATHER = { rain = "Rain", sun = "Sunshine", hail = "Hail" }

-- Cuts a row to the box's 18 glyphs.
local function fit(s)
  s = tostring(s or "")
  if #s > 18 then s = s:sub(1, 18) end
  return s
end

local function safe(f, ...)
  local ok, v, w = pcall(f, ...)
  if ok then return v, w end
  return nil
end

-- The news as { { top, bottom } }.  `info`: weekday (1-7), period, outbreak
-- = { name, place } or nil, weather = { { weather, place } }, market =
-- { names }, alpha = place or nil, wanderer = place or nil, challenger =
-- bool.
function News.pages(info)
  local out = {}
  local function add(top, bottom) out[#out + 1] = { fit(top), fit(bottom) } end
  local day = News.WEEKDAYS[info.weekday or 1] or ""
  add("GLEAMING NEWS!", day .. " " .. (News.PERIODS[info.period] or "day") .. ".")
  if info.outbreak then add(info.outbreak.name .. " swarm", "on " .. info.outbreak.place .. "!") end
  for _, w in ipairs(info.weather or {}) do
    add((News.WEATHER[w.weather] or w.weather) .. " today on", w.place .. ".")
  end
  for _, name in ipairs(info.market or {}) do add("Market today:", name .. ".") end
  if info.alpha then add("An alpha was seen", "on " .. info.alpha .. "!") end
  if info.wanderer then add("A trainer waits on", info.wanderer .. ".") end
  if info.rocket then add("Team Rocket seen", "at " .. info.rocket .. "!") end
  if info.challenger then add("A challenger waits", "at Indigo Plateau.") end
  for _, row in ipairs(info.summit or {}) do add(row[1], row[2]) end
  return out
end

-- The info for a Pokegear `gear`; `tell` marks the outbreak as told.
function News.info(gear, tell)
  local game = gear.game
  local save = gear.save or (game and game.save) or {}
  local data = game and game.data or {}
  local world = game and game.world
  local rd = gear.radioData and safe(gear.radioData, gear)
  local DailyObjects = require(ROOT .. "DailyObjects")
  local function place(m) return DailyObjects.placeName(rd, m) end
  local info = {}
  local hour, _, weekday = 12, 0, 1
  if gear.clockParts then
    local ok, h, m, w = pcall(gear.clockParts, gear)
    if ok then hour, weekday = h, w end
    local _ = m
  end
  info.weekday = weekday
  local MapPalettes = require(ROOT .. "MapPalettes")
  info.period = safe(MapPalettes.clockDaytime, hour) or "DAY"
  local Outbreaks = require(ROOT .. "Outbreaks")
  local o = safe(Outbreaks.today, save)
  if o then
    local def = data.pokemon and data.pokemon[o.met]
    info.outbreak = { name = (def and def.name) or o.met, place = place(o.map) }
    if tell then Outbreaks.record(save).told = o.day end
  end
  local DailyWeather = require(ROOT .. "DailyWeather")
  info.weather = {}
  for _, r in ipairs(safe(DailyWeather.agenda, save) or {}) do
    info.weather[#info.weather + 1] = { weather = r.weather, place = place(r.map) }
  end
  local Market = require(ROOT .. "UndergroundMarket")
  local open = world and world.events and safe(world.events.get, world.events, Market.EVENT_CLEARED_RADIO_TOWER)
  if open then
    info.market = {}
    for _, row in ipairs(safe(Market.rowsFor, save, data, DailyObjects.today()) or {}) do
      local def = data.items and data.items[row.item]
      info.market[#info.market + 1] = (def and def.name) or tostring(row.item)
    end
  end
  local Alpha = require(ROOT .. "Alpha")
  local waiting, a = Alpha.waiting(save, world)
  if waiting then info.alpha = place(a.map) end
  local Wanderer = require(ROOT .. "Wanderer")
  local w
  waiting, w = Wanderer.waiting(save, world)
  if waiting then info.wanderer = place(w.map) end
  local Heist = require(ROOT .. "Heist")
  local h
  waiting, h = Heist.active(save, world)
  if waiting then info.rocket = h.place.name end
  local Challenger = require(ROOT .. "Challenger")
  info.challenger = Challenger.waiting(save) and true or false
  -- Cap and Laser beating Red, for three days.
  local okF, Finale = pcall(require, ROOT .. "RivalsFinale")
  if okF and game and Finale.on(game) then
    local rec, day = Finale.now(game)
    info.summit = Finale.newsRows(rec, day)
  end
  return info
end

News.state = { on = false, page = 1, timer = 0, pages = nil }
local S = News.state

-- The box's two rows now.
function News.lines()
  local p = S.pages and S.pages[S.page]
  if not p then return "", "" end
  return p[1], p[2]
end

-- One frame: the next page after News.FRAMES.
function News.tick()
  if not (S.on and S.pages and #S.pages > 0) then return end
  S.timer = S.timer + 1
  if S.timer >= News.FRAMES then
    S.timer = 0
    S.page = S.page % #S.pages + 1
  end
end

function News.apply(mod, Log, gearState)
  local Pokegear = require("src.ui.gen2.Pokegear")
  local Stations = require(ROOT .. "radio.Stations")
  local stations = Patch.original(Pokegear, "stations")
  Patch.wrap(Pokegear, "stations", function(self, ...)
    local out = stations(self, ...)
    local row = {}
    for k, v in pairs(News.ROW) do row[k] = v end
    out[#out + 1] = row
    return out
  end)
  local tuneRadio = Patch.original(Pokegear, "tuneRadio")
  Patch.wrap(Pokegear, "tuneRadio", function(self, ...)
    local row = self:currentStation()
    if not (row and row.station == News.ROW.station) then
      S.on = false
      return tuneRadio(self, ...)
    end
    Stations.stop(false)
    if self.game then
      self.game.radioTuningKnob = self.tuningKnob
      self.game.radioTuningSave = self.save
    end
    if type(self.save) == "table" then self.save.radioTuningKnob = self.tuningKnob end
    self.radioTuned = true
    self.radioShow = row.station
    self.radio = nil
    self.radioOn = true
    S.on, S.page, S.timer = true, 1, 0
    -- Lyra's radio tip is found (Tips.lua).
    pcall(function() require(ROOT .. "Tips").use(self.save, "radio") end)
    S.pages = News.pages(News.info(self, true))
    local data = self.game and self.game.data
    if data and self.radioSong ~= News.SONG then
      pcall(require("src.core.Music").play, data, News.SONG)
    end
    self.radioSong = News.SONG
    self.radioMusicPlaying = News.SONG
  end)
  local tickRadio = Patch.original(Pokegear, "tickRadio")
  Patch.wrap(Pokegear, "tickRadio", function(self, ...)
    if S.on then
      local row = self:currentStation()
      if row and row.station == News.ROW.station then return News.tick() end
      S.on = false
    end
    return tickRadio(self, ...)
  end)
  if gearState then
    local stationLines = gearState.stationLines
    gearState.stationLines = function(gear, ...)
      local row = gear and gear.currentStation and gear:currentStation()
      if S.on and row and row.station == News.ROW.station then return News.lines() end
      if stationLines then return stationLines(gear, ...) end
      return "", ""
    end
  end
  if mod.events then
    mod.events:on("save.loaded", function() S.on = false end)
  end
  if Log then Log.say("news station: %s %s", News.ROW.frequency, News.ROW.name) end
  return true
end

return News
