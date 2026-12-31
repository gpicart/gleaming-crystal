-- Polished's own songs, sound effects and cries on the engine's synthesizer
--.
--
-- Phase 2 played Crystal's sound of the same label, because Polished's sound
-- engine is another dialect of the command stream that ChipSynth
-- (src/core/ChipSynth.lua) does not decode.  Now the cart translates every
-- program into Crystal's dialect once per cache (audio/Translate.lua, run by
-- Convert.lua):
--
--   * Songs: the `music` registry, one `{ chip = { blob, channels, waves } }`
--     per song.  `override` for the labels Crystal also has, `register`
--     for Polished's own.  Each blob carries Polished's 13 wave instruments
--     (Crystal's ROM path reads 10).  Crystal's songs Polished lacks are
--     removed: they pointed into Crystal's banks.
--   * Effects and cries: `{ bank, address }` headers, the shape the engine
--     reads Crystal's in, so its priority gate, ducking, stereo, pitch and
--     tempo all apply unchanged.  Each of Polished's sound banks is
--     translated whole into a bank of the cart's own (Translate.bank), and
--     the `sfx` and `cries` registries point there.  Six effects Polished
--     renamed also keep Crystal's label (CRYSTAL_LABELS).
--   * The programs file: the cart's own, with no bank of Crystal's: the
--     drum bank (DRUM_BANK: Polished's 7 kits in Crystal's table format and
--     its wave rows), then the translated sound banks.  audio.programFile,
--     bankOrder, drumkits and waveBanks point there through the `audio`
--     registry: deprecated, but "kept working forever" for whole-key swaps
--     like these (Schemas.lua).
--   * Ids: audio.musicOrder becomes Polished's, through `audio`, so a
--     script's `playmusic` and `musicfadeout` operand names the song
--     directly; Cap's and Laser's own songs (audio/RivalSongs.lua) go after
--     Polished's.  audio.sfxOrder stays Crystal's, with Polished's own
--     effects after it (Audio.sfxOrder): the engine plays many effects by
--     Crystal's number.  A script's `playsound` operand is renamed
--     (ScriptLink.sfxId).
--   * Map songs: the `map_songs` registry, from Polished's map music bytes.
--     The engine reads a map's own byte only for two special values
--     (World.mapMusicLabel: 100 for the Mahogany mart, $80 and up for the
--     Radio Tower), and Polished's specials are $FD-$FF (its
--     AlternateMusic): those are given the engine's equivalent, and a
--     plain song id that would collide with the engine's specials is
--     cleared (the song comes from map_songs anyway).
--
-- Anything that does not translate is silence with a line in the log,
-- never Crystal's sound.
local here = (...):match("^(.-)[^%.]+$")
local Translate = require(here .. "audio.Translate")
local RivalSongs = require(here .. "audio.RivalSongs")

local Audio = {}

Audio.NOTHING = 0 -- Music_Nothing, in both games
Audio.DRUM_BANK = 0x80 -- not a ROM bank of either game: a key in the bank table
Audio.KITS = 7         -- Polished's Drumkit0-6
Audio.WAVES = 13       -- Polished's WaveSamples rows (NUM_WAVEFORMS)
Audio.DATA = "cart_audio" -- data/generated/cart_audio.lua in the cart's cache
Audio.SONGS = "assets/generated/audio/cart_songs.bin"
Audio.PROGRAMS = "assets/generated/audio/cart_programs.bin"
Audio.WAVE_ADDRESS = 0x7F00 -- Polished's wave rows, in the drum bank

-- Polished's alternate map music (audio/alternate_music.asm), as the
-- engine's World.mapMusicLabel reads it.
Audio.MAHOGANY_MART = 100 -- the engine's own MUSIC_MAHOGANY_MART
Audio.RADIO_TOWER = 0x80  -- the engine's flag for the Radio Tower rule
Audio.ALTERNATE = {
  [0xFF] = { song = "Music_GoldenrodCity", radioTower = true },     -- MUSIC_RADIO_TOWER
  [0xFE] = { song = "Music_CherrygroveCity", mahoganyMart = true },  -- MUSIC_MAHOGANY_MART
  [0xFD] = { song = "Music_LavenderTownFRLG" },                      -- MUSIC_LAVENDER
}

-- ------------------------------------------------------------- conversion

-- Sound effects and cries: every header Polished's tables name, grouped by
-- the bank it sits in, each bank translated whole (Translate.bank).  A bank
-- that does not translate is retried one header at a time, so only the
-- headers that fail are lost.  `tables` is a list of { name -> { bank,
-- address } }; returns, per table, { name -> { bank, address } } in the
-- translated banks, plus the images, their bank numbers and the failures.
function Audio.effects(banks, tables)
  local byBank, bankList = {}, {}
  for _, defs in ipairs(tables) do
    local names = {}
    for name in pairs(defs) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
      local def = defs[name]
      local group = byBank[def.bank]
      if not group then
        group = { addresses = {}, seen = {} }
        byBank[def.bank] = group
        bankList[#bankList + 1] = def.bank
      end
      if not group.seen[def.address] then
        group.seen[def.address] = true
        group.addresses[#group.addresses + 1] = def.address
      end
    end
  end
  table.sort(bankList)
  for _, group in pairs(byBank) do table.sort(group.addresses) end

  local images, order, failedAt, stats = {}, {}, {}, { commands = 0, bytes = 0 }
  local moved = {}
  for _, bank in ipairs(bankList) do
    local read = banks(bank)
    local addresses = byBank[bank].addresses
    local result = Translate.bank(read, addresses)
    if not result then
      local good = {}
      for _, address in ipairs(addresses) do
        local alone, err = Translate.bank(read, { address })
        if alone then good[#good + 1] = address else failedAt[bank * 0x10000 + address] = err end
      end
      local err
      result, err = Translate.bank(read, good)
      if not result then
        for _, address in ipairs(good) do failedAt[bank * 0x10000 + address] = err end
      end
    end
    if result then
      assert(bank ~= Audio.DRUM_BANK, "a sound bank is numbered like the drum bank")
      images[#images + 1] = result.image
      order[#order + 1] = bank
      moved[bank] = result.headers
      stats.commands = stats.commands + result.commands
      stats.bytes = stats.bytes + result.bytes
    end
  end

  local outs, failed = {}, {}
  for i, defs in ipairs(tables) do
    local out = {}
    for name, def in pairs(defs) do
      local at = moved[def.bank] and moved[def.bank][def.address]
      if at then
        out[name] = { bank = def.bank, address = at }
      else
        failed[name] = failedAt[def.bank * 0x10000 + def.address] or "its bank did not translate"
      end
    end
    outs[i] = out
  end
  return outs, { images = images, banks = order, failed = failed, stats = stats }
end

-- The drum bank: the kits in Crystal's table format, and Polished's wave
-- rows at WAVE_ADDRESS for the effects (audio.waveBanks; a song carries its
-- own waves).  `banks` is Translate.bankReader over Polished's programs.
function Audio.drumBank(banks, polished)
  local drums = polished.drumkits
  local image = assert(Translate.drumkits(banks(drums.bank), drums.address, Audio.KITS,
    Audio.WAVE_ADDRESS - 0x4000))
  local wave = polished.waveBanks["1"]
  local read = banks(wave.bank)
  local rows = {}
  for i = 0, Audio.WAVES * 16 - 1 do rows[#rows + 1] = string.char(read(wave.address + i)) end
  local bytes = table.concat(rows)
  return image .. bytes .. string.rep("\0", 0x8000 - Audio.WAVE_ADDRESS - #bytes)
end

-- Translates every song, sound effect and cry, rewrites the drumkits, and
-- builds the cart's programs file.  `cache` is the cart's Cache; `encode`
-- turns a table into a Lua module (LuaWriter.encode).  Writes three files
-- and returns the counts.  No LOVE here: the test runs it on a stand-in
-- cache.
function Audio.convert(cache, encode)
  local polished = cache:data("audio")
  local raw = assert(cache:read("assets/generated/audio/programs.bin"),
    "no programs.bin in the cart's cache")
  local banks = Translate.bankReader(raw, polished.bankOrder)

  local blobs, songs, order, failed = {}, {}, {}, {}
  local offset, commands, failures = 0, 0, 0
  for _, name in ipairs(polished.musicOrder) do
    local song = polished.songs[name]
    if name ~= "Music_Nothing" and song then
      local result, err = Translate.song(banks(song.bank), song.address)
      if result then
        blobs[#blobs + 1] = result.blob
        songs[name] = { offset = offset, length = #result.blob, channels = result.channels }
        order[#order + 1] = name
        offset = offset + #result.blob
        commands = commands + result.commands
      else
        failed[name] = tostring(err)
        failures = failures + 1
      end
    end
  end

  local drumBank = Audio.drumBank(banks, polished)
  local wave = polished.waveBanks["1"]
  local waves = Translate.waves(banks(wave.bank), wave.address, Audio.WAVES)

  local outs, effects = Audio.effects(banks, { polished.sfx, polished.cryHeaders })
  local bankOrder = { Audio.DRUM_BANK }
  for _, bank in ipairs(effects.banks) do bankOrder[#bankOrder + 1] = bank end
  local sfxFailed, criesFailed = {}, {}
  for name, err in pairs(effects.failed) do
    if polished.sfx[name] then sfxFailed[name] = err else criesFailed[name] = err end
  end
  local sfxCount, cryCount = 0, 0
  for _ in pairs(outs[1]) do sfxCount = sfxCount + 1 end
  for _ in pairs(outs[2]) do cryCount = cryCount + 1 end

  cache:write(Audio.SONGS, table.concat(blobs))
  cache:write(Audio.PROGRAMS, drumBank .. table.concat(effects.images))
  cache:write("data/generated/" .. Audio.DATA .. ".lua", encode({
    songs = songs, order = order, failed = failed, waves = waves, bankOrder = bankOrder,
    sfx = outs[1], cryHeaders = outs[2], sfxFailed = sfxFailed, criesFailed = criesFailed,
  }))
  return { songs = #order, failed = failures, bytes = offset, commands = commands,
    sfx = sfxCount, cries = cryCount, effectBanks = #effects.banks,
    effectBytes = effects.stats.bytes, effectCommands = effects.stats.commands }
end

-- ---------------------------------------------------------------- loading

-- The `music` defs, from the converted cache.  Returns { name -> def }, the
-- order, and the failures.
function Audio.songDefs(index, blob)
  local defs = {}
  for _, name in ipairs(index.order) do
    local s = index.songs[name]
    local channels = {}
    for i, c in ipairs(s.channels) do channels[i] = { number = c.number, address = c.address } end
    defs[name] = { chip = { blob = blob:sub(s.offset + 1, s.offset + s.length),
      channels = channels, waves = index.waves } }
  end
  return defs
end

-- A map's music byte where the engine reads it (see the header), and the
-- song map_songs gets for it: Polished's label, an alternate's default, or
-- nil for silence.
function Audio.mapMusic(byte, musicOrder)
  local alternate = Audio.ALTERNATE[byte]
  if alternate then
    local engineByte = 0
    if alternate.mahoganyMart then engineByte = Audio.MAHOGANY_MART end
    if alternate.radioTower then
      for i, name in ipairs(musicOrder) do
        if name == alternate.song then engineByte = Audio.RADIO_TOWER + i - 1 end
      end
    end
    return engineByte, alternate.song
  end
  local label = musicOrder[byte + 1]
  if byte >= Audio.RADIO_TOWER or byte == Audio.MAHOGANY_MART then byte = 0 end
  if not label or label == "Music_Nothing" then return byte, nil end
  return byte, label
end

-- Writes each routed map's engine byte, and returns { map -> song or false }
-- for map_songs plus the counts.  `false` is a map Polished leaves silent.
function Audio.mapSongs(maps, musicOrder, songs)
  local out = {}
  local counts = { song = 0, silent = 0, alternate = 0, missing = 0 }
  for id, def in pairs(maps or {}) do
    if type(def) == "table" and def.music ~= nil then
      if def.polishedMusic == nil then def.polishedMusic = def.music end
      local byte, song = Audio.mapMusic(def.polishedMusic, musicOrder)
      def.music = byte
      if song and not songs[song] then
        counts.missing = counts.missing + 1
        song = nil
      end
      if Audio.ALTERNATE[def.polishedMusic] then counts.alternate = counts.alternate + 1 end
      if song then counts.song = counts.song + 1 else counts.silent = counts.silent + 1 end
      out[id] = song or false
    end
  end
  return out, counts
end

-- The maps the cart makes from a template (OrangeGyms.newMap: the house,
-- the Orange gyms, Trial Isle, the annex) are made after Audio.apply has
-- written the map songs, so they had none and played nothing on a load
-- inside them (2026-11-18).  Each gets its template's song, unless it
-- already has one (false: silent on purpose).  `audio` is data.audio, `registry` mod.content.map_songs
-- or nil.  Answers the ids given a song, sorted.
function Audio.cartMapSongs(maps, audio, registry)
  local songs = type(audio) == "table" and audio.mapSongs
  local out = {}
  if type(maps) ~= "table" or type(songs) ~= "table" then return out end
  -- The registry first: Audio.apply's songs reach audio.mapSongs only
  -- when the loader merges, after the cart's rows (a map only Polished has,
  -- Lucky Island, is in the registry alone here).
  local function current(id)
    local s = registry and registry.get and registry:get(id)
    if s == nil then s = songs[id] end
    return s
  end
  local function songOf(id, depth)
    local s = current(id)
    if s ~= nil or depth > 4 then return s end
    local def = maps[id]
    return type(def) == "table" and def.cartTemplate and songOf(def.cartTemplate, depth + 1) or nil
  end
  for id, def in pairs(maps) do
    if type(def) == "table" and def.cartTemplate and current(id) == nil then
      local song = songOf(def.cartTemplate, 0)
      if song then
        if registry and registry.override then
          local ok, err = pcall(registry.override, registry, id, song)
          if not ok and Audio.log then Audio.log("audio: %s's song not registered: %s", id, tostring(err)) end
        end
        songs[id] = song
        out[#out + 1] = id
      end
    end
  end
  table.sort(out)
  return out
end

-- Crystal's labels for six effects Polished renamed (pokecrystal and
-- polishedcrystal audio/sfx_pointers.asm, same slot).  The engine plays some
-- of them by Crystal's label (the slot machine, the contest places, the day
-- care, the intro), so each gets Polished's effect under that label too.
Audio.CRYSTAL_LABELS = {
  Sfx_3rdPlace = "Sfx_3RdPlace",
  Sfx_BallWobble = "Sfx_BallWiggle",
  Sfx_Bubblebeam = "Sfx_BubbleBeam",
  Sfx_Doubleslap = "Sfx_DoubleSlap",
  Sfx_GetEgg = "Sfx_GetEggFromDayCareMan",
  Sfx_IntroWhoosh = "Sfx_TitleScreenIntro",
}

-- Polished's effects that the engine ducks the music for under Crystal's
-- label (Sound.lua GEN2_JINGLES); under Polished's label they need the
-- def's own `fanfare` flag.
Audio.FANFARES = { Sfx_3RdPlace = true }

-- A cry's pitch is a signed word in Polished's table and an unsigned one in
-- the engine's (Crystal's cache has 65455 where Polished's has -81).
function Audio.cryPitch(pitch)
  if pitch < 0 then return pitch + 0x10000 end
  return pitch
end

-- The sfx and cries defs: { name -> def } for each, Crystal's labels and
-- the counts.
function Audio.effectDefs(index, polished)
  local sfx = {}
  for name, at in pairs(index.sfx or {}) do
    sfx[name] = { bank = at.bank, address = at.address, generation = 2,
      fanfare = Audio.FANFARES[name] }
  end
  for crystalName, polishedName in pairs(Audio.CRYSTAL_LABELS) do
    local def = sfx[polishedName]
    if def then
      sfx[crystalName] = { bank = def.bank, address = def.address, generation = 2 }
    end
  end
  local cries, silent = {}, {}
  for species, cry in pairs(polished.cries or {}) do
    local at = type(cry) == "table" and index.cryHeaders and index.cryHeaders[cry.cry]
    if at then
      cries[species] = { header = { bank = at.bank, address = at.address, generation = 2 },
        pitch = Audio.cryPitch(cry.pitch), length = cry.length }
    else
      silent[#silent + 1] = species
    end
  end
  table.sort(silent)
  return sfx, cries, silent
end

-- The engine's sfxOrder: Crystal's, so its numeric effect ids keep their
-- sound, then each of Polished's labels Crystal lacks, in Polished's order.
function Audio.sfxOrder(crystalOrder, polishedOrder)
  local order, listed = {}, {}
  for i, name in ipairs(crystalOrder or {}) do order[i] = name listed[name] = true end
  for _, name in ipairs(polishedOrder or {}) do
    if not listed[name] then order[#order + 1] = name listed[name] = true end
  end
  return order
end

-- Plugs it all in.  Returns the counts for the log.
function Audio.apply(mod, cache)
  local data = mod.game.data
  local crystal = data.audio
  local polished = cache:data("audio")
  local index = cache:data(Audio.DATA)
  local blob = assert(cache:read(Audio.SONGS), "no translated songs in the cart's cache")

  local defs = Audio.songDefs(index, blob)
  local music = mod.content.music
  local replaced, added = 0, 0
  for _, name in ipairs(index.order) do
    if crystal.songs and crystal.songs[name] then
      music:override(name, defs[name])
      replaced = replaced + 1
    else
      music:register(name, defs[name])
      added = added + 1
    end
  end
  for label, def in pairs(RivalSongs.defs(index.waves)) do music:register(label, def) end

  local audio = mod.content.audio
  audio:override("programFile", cache:assetPath(Audio.PROGRAMS))
  audio:override("bankOrder", index.bankOrder)
  audio:override("drumkits", { bank = Audio.DRUM_BANK, address = 0x4000,
    name = "Polished's Drumkits in Crystal's format" })
  audio:override("musicOrder", RivalSongs.order(polished.musicOrder))

  local mapSongs, maps = Audio.mapSongs(data.gen2Maps, polished.musicOrder, defs)
  local mapRegistry = mod.content.map_songs
  local removed = 0
  for id, song in pairs(mapSongs) do
    if song then
      mapRegistry:override(id, song)
    elseif crystal.mapSongs and crystal.mapSongs[id] then
      mapRegistry:remove(id)
      removed = removed + 1
    end
  end

  -- Crystal's songs Polished does not have (the Gold/Silver opening, the
  -- mobile ones, Route 2's) still point into Crystal's banks, which are gone.
  local dropped = {}
  for name, def in pairs(crystal.songs or {}) do
    if type(def) == "table" and def.bank and not defs[name] then dropped[#dropped + 1] = name end
  end
  table.sort(dropped)
  local droppedSet = {}
  for _, name in ipairs(dropped) do
    music:remove(name)
    droppedSet[name] = true
  end
  -- and a map Polished does not have (Crystal's ROUTE_2, which Polished
  -- splits) may still name one of them
  for id, song in pairs(crystal.mapSongs or {}) do
    if droppedSet[song] and mapSongs[id] == nil then
      mapRegistry:remove(id)
      removed = removed + 1
    end
  end

  -- Effects and cries, from the cart's own banks.
  audio:override("waveBanks", { ["1"] = { bank = Audio.DRUM_BANK, address = Audio.WAVE_ADDRESS } })
  local sfxDefs, cryDefs, silentCries = Audio.effectDefs(index, polished)
  -- Effect ids stay Crystal's: the engine plays many effects by Crystal's
  -- number (the save, the battle animations, World's SFX table), so the
  -- order is Crystal's with Polished's own effects after it, and a script's
  -- `playsound` operand is renamed through Polished's order (ScriptLink).
  audio:override("sfxOrder", Audio.sfxOrder(crystal.sfxOrder, polished.sfxOrder))
  local sfxRegistry, sfxCount, sfxAdded, sfxRemoved = mod.content.sfx, 0, 0, 0
  for name, def in pairs(sfxDefs) do
    if crystal.sfx and crystal.sfx[name] then sfxRegistry:override(name, def)
    else sfxRegistry:register(name, def) sfxAdded = sfxAdded + 1 end
    sfxCount = sfxCount + 1
  end
  for name in pairs(crystal.sfx or {}) do
    if not sfxDefs[name] then sfxRegistry:remove(name) sfxRemoved = sfxRemoved + 1 end
  end
  local cryRegistry, cryCount, criesRemoved = mod.content.cries, 0, 0
  for species, def in pairs(cryDefs) do
    if crystal.cries and crystal.cries[species] then cryRegistry:override(species, def)
    else cryRegistry:register(species, def) end
    cryCount = cryCount + 1
  end
  for species in pairs(crystal.cries or {}) do
    if not cryDefs[species] then cryRegistry:remove(species) criesRemoved = criesRemoved + 1 end
  end

  local function sorted(map)
    local out = {}
    for name in pairs(map or {}) do out[#out + 1] = name end
    table.sort(out)
    return out
  end
  return {
    songs = #index.order, replaced = replaced, added = added, failed = sorted(index.failed),
    failures = index.failed or {}, crystalSongsRemoved = dropped,
    mapsWithSong = maps.song, mapsSilent = maps.silent, mapsAlternate = maps.alternate,
    mapsMissing = maps.missing, crystalMapSongsRemoved = removed,
    sfx = sfxCount, sfxAdded = sfxAdded, sfxRemoved = sfxRemoved,
    sfxFailed = sorted(index.sfxFailed), cries = cryCount, criesRemoved = criesRemoved,
    criesSilent = silentCries, criesFailed = sorted(index.criesFailed),
    effectFailures = index.sfxFailed or {}, cryFailures = index.criesFailed or {},
  }
end

return Audio
