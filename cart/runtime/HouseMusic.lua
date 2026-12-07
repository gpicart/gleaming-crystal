-- The house's music (docs/dev/record-player-plan.md).
--
-- Not Polished's: gpicart's idea (2026-11-18), a record player in the house
-- that picks the song its three floors play.  This file is the model and the
-- A press on the piece; the piece is HouseDecor's (CART_PIECES, owned by the
-- agent's RECORD PLAYER upgrade), the list screen ui/RecordPlayer.lua.
--
--   * the list: "Normal" (the house's own song, its template's: Cherrygrove's)
--     then the 193 songs of Polished's music player, in the ROM's order,
--     with the titles the import reads from SongInfo (cache v34,
--     audio.lua songTitles).  Every song is there from the start;
--   * the titles: the ROM pads them for the music player's two lines of
--     20; here they are one line (a hyphen at a line's end joins the halves);
--   * save.gleamingHouse.song: the label chosen, or nil for "Normal";
--   * the house's three maps play it while a record player stands in the
--     room (HouseMusic.apply writes audio.mapSongs, which the engine reads
--     on every load, warp and restore).
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.HouseMusic"):gsub("HouseMusic$", "")

local HouseMusic = {}

HouseMusic.NORMAL = "Normal"
HouseMusic.LINE = 20

local function House() return require(ROOT .. "House") end

-- One line from the music player's padded title: lines of 20 characters
-- (UTF-8: an accented letter is one), a hyphen ending a padded line joins
-- the word.
function HouseMusic.clean(raw)
  if type(raw) ~= "string" then return nil end
  local chars = {}
  for ch in raw:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = ch end
  local lines = {}
  for i = 1, #chars, HouseMusic.LINE do
    lines[#lines + 1] = table.concat(chars, "", i, math.min(i + HouseMusic.LINE - 1, #chars))
  end
  local out = ""
  for n, line in ipairs(lines) do
    local trimmed = line:gsub("%s+$", "")
    if n == 1 then
      out = trimmed
    elseif out:sub(-1) == "-" and lines[n - 1]:find("%-%s+$") then
      out = out:sub(1, -2) .. trimmed
    else
      out = out .. " " .. trimmed
    end
  end
  return (out:gsub("^%s+", ""):gsub("%s%s+", " "))
end

-- The list: { { label = nil, title = "Normal" }, { label, title }, ... }.
-- `titles` is the cache's songTitles, `order` its musicOrder; `songs`, when
-- given, the registered songs (a label not there is left out).
function HouseMusic.list(titles, order, songs)
  local out = { { label = nil, title = HouseMusic.NORMAL } }
  for i = 2, #(order or {}) do
    local label = order[i]
    local title = titles and HouseMusic.clean(titles[label])
    if title and title ~= "" and (not songs or songs[label]) then
      out[#out + 1] = { label = label, title = title }
    end
  end
  return out
end

-- The song chosen for the house, or nil ("Normal").
function HouseMusic.song(save)
  local rec = type(save) == "table" and type(save[House().KEY]) == "table" and save[House().KEY]
  local s = rec and rec.song
  return type(s) == "string" and s or nil
end

function HouseMusic.choose(save, label)
  if not House().owned(save) then return false end
  House().record(save).song = label
  return true
end

-- Whether the record player plays: it is owned and stands in the room.
-- Put away (or never bought), the house plays "Normal"; the song chosen
-- stays saved for the next time it is set up.
function HouseMusic.playing(save)
  if not House().owned(save) then return false end
  if not require(ROOT .. "HouseServices").has(save, "record") then return false end
  local HouseDecor = require(ROOT .. "HouseDecor")
  return HouseDecor.standing(House().decor(save), HouseDecor.RECORD_PLAYER)
end

-- The house's maps' songs for `save`: the chosen one while the record
-- player plays, else each map's own (kept the first time).  Answers the
-- song the house plays.
HouseMusic.normal = nil
function HouseMusic.apply(audio, save)
  local songs = type(audio) == "table" and audio.mapSongs
  if type(songs) ~= "table" then return nil end
  local maps = { House().ROOM, House().BASEMENT, House().DAYCARE }
  if not HouseMusic.normal then
    HouseMusic.normal = {}
    for _, id in ipairs(maps) do HouseMusic.normal[id] = songs[id] or false end
  end
  local chosen = HouseMusic.playing(save) and HouseMusic.song(save) or nil
  if chosen and audio.songs and not audio.songs[chosen] then chosen = nil end
  for _, id in ipairs(maps) do
    local normal = HouseMusic.normal[id]
    songs[id] = chosen or (normal ~= false and normal or nil)
  end
  return songs[House().ROOM]
end

-- The titles from the cache (read once, when the list is first wanted).
function HouseMusic.rows(cache, audio)
  if not HouseMusic.cached and cache and cache.data then
    local ok, a = pcall(cache.data, cache, "audio")
    if ok and type(a) == "table" then HouseMusic.cached = HouseMusic.list(a.songTitles, a.musicOrder,
      audio and audio.songs) end
  end
  return HouseMusic.cached or { { label = nil, title = HouseMusic.NORMAL } }
end

-- The song a row plays: its label, or the room's own for "Normal".
function HouseMusic.songOf(label)
  if label then return label end
  local normal = HouseMusic.normal and HouseMusic.normal[House().ROOM]
  return normal or nil
end

HouseMusic.state = {}

local function Music() return require("src.core.Music") end

-- A on the record player: the list over the room, the script held until it
-- closes.  The row under the cursor plays (after the screen's pause); A
-- keeps it for the house, B puts back what was playing.
function HouseMusic.open(vm, ctx, next, link)
  local mod = HouseMusic.mod
  local g = mod and mod.game
  if not (vm and g and g.stack and g.save) then return nil end
  local data = g.data
  local world = g.world
  local Screen = require(ROOT .. "ui.RecordPlayer")
  if link and link.call then link.call(next, ctx, "closetext", {}, { op = "closetext" }) end
  local S = require("src.script.gen2.Specials").shared
  local before = Music().current()
  local penv = House().state.penv
  local function play(song)
    if song then
      pcall(Music().play, data, song, nil, { reason = "cart_record_player" })
    else
      pcall(Music().stop)
    end
  end
  HouseMusic.state.last = S.block(vm, function(done)
    local screen = Screen.new(g, {
      rows = HouseMusic.rows(HouseMusic.cache, data and data.audio),
      chosen = HouseMusic.song(g.save),
      sfx = penv and penv.sfx,
      play = function(label) play(HouseMusic.songOf(label)) end,
      onChoose = function(label)
        HouseMusic.choose(g.save, label)
        HouseMusic.apply(data and data.audio, g.save)
        if world and world.playMapMusic then pcall(world.playMapMusic, world) end
      end,
      onCancel = function() play(before) end,
      onClose = function(how)
        HouseMusic.state.screen = nil
        done(how)
      end,
    })
    HouseMusic.state.screen = screen
    g.stack:push(screen)
  end)
  return nil
end

function HouseMusic.install(mod, cache, Log)
  HouseMusic.cache = cache
  HouseMusic.mod = mod
  local HouseDecor = require(ROOT .. "HouseDecor")
  HouseDecor.USE[HouseDecor.RECORD_PLAYER] = HouseMusic.open
  local function refresh()
    local g = mod.game
    local data = g and g.data
    if data then HouseMusic.apply(data.audio, g.save) end
  end
  mod.events:on("save.loaded", refresh)
  mod.events:on("game.ready", refresh)
  HouseMusic.refresh = refresh
  if Log then Log.say("house music: the record player's list from the ROM's SongInfo") end
  return true
end

return HouseMusic
