-- The two stations of the cart's own on the Pokegear's radio (phase 21,
-- PR 1).
--
-- Not Polished's: Polished's dial is Crystal's.  Two more knob positions,
-- free in every region, carry a playlist each instead of a show:
--
--   knob 44 = 11.5  CHILL CHANNEL   the game's calm themes
--   knob 56 = 14.5  BATTLE CHANNEL  the game's battle themes
--
-- A station plays its list (radio/Playlists.lua) in a random order with no
-- repeat until the list is used up, then shuffles again; the order is
-- rolled when the station is tuned.  Each song is played once
-- (Music.play(data, song, false): the chip synthesizer stops at the song's
-- `sound_loop 0` instead of jumping back), and the next one starts when it
-- ends; A on the radio card skips to the next one.
--
-- The station outlives the Pokegear (the engine's own behaviour for a
-- station's song: ExitPokegearRadio_HandleMusic leaves it as the map's
-- music) and, unlike the ROM's stations, the map: while a station is on,
-- the engine's `music.select` hook answers the station's song for every
-- map cue (a map entered, a building, a cave, the bike, the water, a
-- battle's restore), so the song goes on.  On the battle station the battle
-- cues (the trainer's encounter theme, the battle theme) are answered the
-- same way, so battles sound with the station; the victory and capture
-- jingles still play.  A cue that finds the station's song no longer
-- playing (after a jingle, a script's music, a battle on the chill station)
-- is silenced and the station's next song starts instead.
--
-- Off: the knob on dead air or on another station, the title screen, the
-- Hall of Fame and the credits, a save loaded.  The station is not stored:
-- after a load the knob is where it was and the station starts again when
-- the radio card opens on it.
--
-- Mechanisms: wraps on Pokegear.stations, Pokegear.tuneRadio (the engine's
-- RADIO_CHANNELS is a local table), Music.update (the per-frame tick, which
-- runs whatever screen is on top) and Music.duckForFanfare (a fanfare holds
-- the song, which must not read as ended); the `music.select` hook; the
-- `save.loaded` and `game.ready` events.  ui/Pokegear.lua reads the card's
-- lines and sends A here.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.radio.Stations"):gsub("radio%.Stations$", "")
local Playlists = require(ROOT .. "radio.Playlists")

local Stations = {}

Stations.ROWS = {
  { knob = 44, frequency = "11.5", station = "GLEAMING_CHILL", id = "chill", name = "CHILL CHANNEL" },
  { knob = 56, frequency = "14.5", station = "GLEAMING_BATTLE", id = "battle", name = "BATTLE CHANNEL" },
}
Stations.BY_STATION = {}
for _, row in ipairs(Stations.ROWS) do Stations.BY_STATION[row.station] = row end

-- A song whose source has stopped for this many frames (not paused by a
-- fanfare, not waiting on its first buffer) is over.  The engine restarts an
-- underrun within a frame, so a short gap is never mistaken for the end.
Stations.QUIET_FRAMES = 20

-- The cues the station answers: the map's (and the bike's), and on the
-- battle station the battle's.
Stations.MAP_REASONS = { map = true, bike = true }
Stations.BATTLE_REASONS = { battle = true, trainer_encounter = true }
-- The cues that end it.
Stations.OFF_REASONS = { title = true, halloffame = true, credits = true, oak_speech = true }

Stations.LINE_NEXT = "A: next song"
Stations.NOTE = "♪"

local S = { on = false }
Stations.state = S

-- ------------------------------------------------------------ pure parts

-- A shuffled copy of 1..n (Fisher-Yates) with `rand(m)` answering 1..m.
-- When `avoidFirst` is given and n > 1, the first entry is not it, so a
-- reshuffle never repeats the song that just ended.
function Stations.shuffle(n, rand, avoidFirst)
  local order = {}
  for i = 1, n do order[i] = i end
  for i = n, 2, -1 do
    local j = rand(i)
    order[i], order[j] = order[j], order[i]
  end
  if avoidFirst and n > 1 and order[1] == avoidFirst then
    local j = 1 + rand(n - 1)
    order[1], order[j] = order[j], order[1]
  end
  return order
end

-- The music.select answer for a station that is on: the song to play
-- instead of `song`, and whether the station's next song is due.
--   station  { id, song }, current = the song playing now
function Stations.select(station, song, reason, current)
  if not station then return song, false end
  local claims = Stations.MAP_REASONS[reason]
    or (station.id == "battle" and Stations.BATTLE_REASONS[reason])
  if not claims then return song, false end
  if current == station.song then return station.song, false end
  -- The station's song was replaced (a jingle, a script, a battle theme):
  -- silence this cue and start the song again.
  return nil, true
end

-- The card's two box lines.
function Stations.lines(title)
  return Stations.NOTE .. " " .. (title or ""), Stations.LINE_NEXT
end

-- ------------------------------------------------------------ the player

local function rand(m)
  if love and love.math and love.math.random then return love.math.random(m) end
  return math.random(m)
end

local function Music() return require("src.core.Music") end

function Stations.current()
  if not S.on then return nil end
  return { id = S.id, song = S.song, title = S.title }
end

-- Start the next song of the list (reshuffling when it is used up).
function Stations.next(data)
  if not S.on then return end
  data = data or (S.game and S.game.data)
  local list = Playlists.of(S.id)
  if not (list and data) then return end
  S.pos = (S.pos or 0) + 1
  if not S.order or S.pos > #S.order then
    local last
    if S.order and S.order[#S.order] then last = S.order[#S.order] end
    S.order = Stations.shuffle(#list, rand, last)
    S.pos = 1
  end
  local row = list[S.order[S.pos]]
  S.song, S.title = row[1], row[2]
  S.quiet, S.pending, S.heard = 0, false, false
  pcall(Music().play, data, S.song, false, { reason = "cart_station", selected = true })
  pcall(Music().setMapSong, S.song)
  S.played = (S.played or 0) + 1
  if Stations.onSong then pcall(Stations.onSong, S.song, S.title, S.id) end
end

-- The station's song again, from its start.
function Stations.replay(data)
  if not (S.on and S.song) then return end
  data = data or (S.game and S.game.data)
  if not data then return end
  S.quiet, S.pending, S.heard = 0, false, false
  pcall(Music().play, data, S.song, false, { reason = "cart_station", selected = true })
  pcall(Music().setMapSong, S.song)
end

-- Tune a station: start it, or keep it going when it is already on.
function Stations.tune(id, data)
  if S.on and S.id == id then return false end
  S.on, S.id = true, id
  S.order, S.pos, S.song, S.title = nil, 0, nil, nil
  Stations.next(data)
  return true
end

-- Turn it off.  With `restore`, the map's own music comes back if the
-- station's song is what plays.
function Stations.stop(restore)
  if not S.on then return end
  local song = S.song
  S.on, S.id, S.song, S.title, S.order, S.pos, S.pending = false, nil, nil, nil, nil, 0, false
  if not restore then return end
  local game = S.game
  local world = game and game.world
  if not (world and world.map) then return end
  if Music().current() ~= song and Music().current() ~= nil then return end
  pcall(function()
    local FieldMoves = require("src.world.gen2.FieldMoves")
    -- playBikeMusic answers false with RIDE MUSIC off: the map's music then.
    local bike = FieldMoves.isBiking and FieldMoves.isBiking(world.playerState) and world.playBikeMusic
      and world:playBikeMusic()
    if not bike and world.playMapMusic then
      world:playMapMusic()
    end
  end)
end

-- Is the station's song over?  Its source has stopped and nothing holds it.
-- Answers nil while the source is playing, true once it has stopped, false
-- when it cannot tell (no source, waiting on its first buffer).
local function sourceQuiet()
  local ChipAudio = package.loaded["src.core.ChipAudio"]
  if not ChipAudio then return false end
  if ChipAudio.isSuspended and ChipAudio.isSuspended() then return false end
  if ChipAudio.awaitingFirstBuffer and ChipAudio.awaitingFirstBuffer() then return false end
  local src = ChipAudio.currentSource and ChipAudio.currentSource()
  if not src then return false end
  local ok, playing = pcall(src.isPlaying, src)
  if not ok then return false end
  if playing then return nil end
  return true
end

local function fanfarePlaying()
  local src = S.fanfare
  if not src then return false end
  local ok, playing = pcall(src.isPlaying, src)
  if ok and playing then return true end
  S.fanfare = nil
  return false
end

-- Once per frame (Music.update's step).
function Stations.tick(data)
  if not S.on then return end
  if S.pending then
    -- The song a battle or a jingle cut off starts again, so the station
    -- does not skip it (playtest, 2026-11-16); A or its end moves on.
    if S.song then Stations.replay(data) else Stations.next(data) end
    return
  end
  local M = Music()
  if M.current() ~= S.song then S.quiet = 0 return end
  if M.fadeLevel() ~= nil or fanfarePlaying() then S.quiet = 0 return end
  if Stations.ended then
    -- tests and drivers: an injected "the song is over" read
    if Stations.ended(S.song) then Stations.next(data) end
    return
  end
  -- A song counts as over only once it was heard playing: a device that
  -- never starts a source (a headless run's) never skips one.
  local quiet = sourceQuiet()
  if quiet == nil then S.heard = true end
  if quiet and S.heard then S.quiet = (S.quiet or 0) + 1 else S.quiet = 0 end
  if S.quiet >= Stations.QUIET_FRAMES then Stations.next(data) end
end

-- ------------------------------------------------------------ apply

function Stations.apply(mod, Log, gearState)
  S.game = mod.game
  local Pokegear = require("src.ui.gen2.Pokegear")
  local M = Music()

  local stations = Patch.original(Pokegear, "stations")
  Patch.wrap(Pokegear, "stations", function(self, ...)
    local out = stations(self, ...)
    for _, row in ipairs(Stations.ROWS) do
      out[#out + 1] = { knob = row.knob, frequency = row.frequency,
        station = row.station, name = row.name, cart = row.id }
    end
    return out
  end)

  local tuneRadio = Patch.original(Pokegear, "tuneRadio")
  Patch.wrap(Pokegear, "tuneRadio", function(self, ...)
    local row = self:currentStation()
    local mine = row and Stations.BY_STATION[row.station]
    if not mine then
      -- Another station or dead air: the engine's own path plays (or
      -- silences) the music, so nothing is restored here.
      Stations.stop(false)
      return tuneRadio(self, ...)
    end
    if self.game then
      self.game.radioTuningKnob = self.tuningKnob
      self.game.radioTuningSave = self.save
    end
    if type(self.save) == "table" then self.save.radioTuningKnob = self.tuningKnob end
    -- Lyra's radio tip is found (Tips.lua).
    pcall(function() require(ROOT .. "Tips").use(self.save, "radio") end)
    S.game = self.game or S.game
    self.radioTuned = true
    self.radioShow = row.station
    self.radio = nil
    self.radioOn = true
    Stations.tune(mine.id, self.game and self.game.data)
    -- ExitPokegearRadio_HandleMusic's song arm: closing the gear leaves the
    -- station's song as the map's music.
    self.radioSong = S.song
    self.radioMusicPlaying = S.song
  end)

  -- ExitPokegearRadio_HandleMusic's ENTER_MAP_MUSIC arm (dead air) and
  -- RESTART_MAP_MUSIC arm: the engine plays the map header's music byte as
  -- a label, which Polished's maps do not have (their songs are
  -- data.audio.mapSongs'), so leaving the radio on dead air was silent.  The
  -- world's own PlayMapMusic plays the map's song.
  local exitRadioMusic = Patch.original(Pokegear, "exitRadioMusic")
  Patch.wrap(Pokegear, "exitRadioMusic", function(game, playing, ...)
    local world = game and game.world
    if (playing == "enterMap" or playing == "restartMap") and world and world.map and world.playMapMusic then
      local ok = pcall(world.playMapMusic, world)
      if ok then return end
    end
    return exitRadioMusic(game, playing, ...)
  end)

  -- The card's view: is the knob on one of the cart's stations?
  Patch.add(Pokegear, "cartStation", function(self)
    local row = self:currentStation()
    local mine = row and Stations.BY_STATION[row.station]
    if mine and S.on and S.id == mine.id then return mine end
    return nil
  end)

  -- ui/Pokegear.lua's card: the song's line, and A.
  if gearState then
    gearState.stationLines = function()
      if not S.on then return "", "" end
      return Stations.lines(S.title)
    end
    gearState.nextSong = function(gear)
      Stations.next(gear.game and gear.game.data)
      gear.radioSong = S.song
      gear.radioMusicPlaying = S.song
    end
  end

  if mod.hooks then
    mod.hooks:wrap("music.select", function(nextFn, song, ctx)
      local reason = ctx and ctx.reason
      if S.on and Stations.OFF_REASONS[reason] then Stations.stop(false) end
      if S.on then
        local answer, due = Stations.select({ id = S.id, song = S.song }, song, reason, M.current())
        if due then S.pending = true end
        if answer ~= song then return answer end
      end
      return nextFn(song, ctx)
    end, HookOrder.of("music.select", "Stations"))
  end

  local update = Patch.original(M, "update")
  Patch.wrap(M, "update", function(data, ...)
    local r = update(data, ...)
    if S.on then
      local ok, err = pcall(Stations.tick, data)
      if not ok and Log and not S.tickError then
        S.tickError = true
        Log.say("radio stations: %s", tostring(err))
      end
    end
    return r
  end)

  local duck = Patch.original(M, "duckForFanfare")
  Patch.wrap(M, "duckForFanfare", function(src, ...)
    if src then S.fanfare = src end
    return duck(src, ...)
  end)

  if mod.events then
    mod.events:on("save.loaded", function()
      S.game = mod.game
      Stations.stop(true)
    end)
    mod.events:on("game.ready", function() S.game = mod.game end)
  end
  if Log then
    Log.say("radio stations: %s %d songs, %s %d songs", Stations.ROWS[1].name, #Playlists.CHILL,
      Stations.ROWS[2].name, #Playlists.BATTLE)
  end
  return true
end

return Stations
