-- The differential test of the translator (phase 3, PRs 1 and 2), on a real
-- cache: every one of Polished's songs, sound effects and cries is played
-- twice through the engine's synthesizer (gen1recomp src/core/ChipSynth.lua,
-- from .upstream/):
--
--   A. from Polished's own bytes, decoded by tests/polished_audio_reference.lua
--      (Polished's dialect, written from its audio/engine.asm), with
--      Polished's relative-pointer drumkits;
--   B. from the blob cart/runtime/audio/Translate.lua makes, decoded by
--      ChipSynth's own Crystal decoder, with the translated drumkit bank.
--      Effects and cries are read the way the game reads them: by header,
--      from the cart's own banks (cart/runtime/Audio.lua: Audio.effects,
--      Audio.drumBank), with the engine's own wave table read from there,
--      and each cry with its species' pitch and length.
--
-- The two must give the same events, channel by channel and in the same
-- order: notes, rests and drums with their timing, registers, envelopes,
-- duty, wave, vibrato, slides, panning and drum rows.  Loops are followed
-- for a bounded stretch of song time.
--
-- Needs a cache the player's ROM produced, so it skips without one:
--   POKEPORT_POLISHED_CACHE=<save dir>/mod_cache/gleaming_crystal/polished-v18 \
--     luajit tests/polished_cart_audio_diff_test.lua
-- (scripts/test.sh sets LUA_PATH so ChipSynth comes from .upstream/.)
package.path = "./?.lua;./?/init.lua;" .. package.path

local dir = os.getenv("POKEPORT_POLISHED_CACHE")
local audioFile = dir and dir ~= "" and io.open(dir .. "/data/generated/audio.lua", "r")
if not audioFile then
  print("polished_cart_audio_diff_test: skipped (set POKEPORT_POLISHED_CACHE to a Polished cache)")
  return
end
audioFile:close()

local S = require("tests.harness").suite("polished cart audio, differential")
local check, eq = S.check, S.eq

local ChipSynth = require("src.core.ChipSynth")
local Translate = dofile("cart/runtime/audio/Translate.lua")
local Audio = require("cart.runtime.Audio")
local Reference = dofile("tests/polished_audio_reference.lua")

local audio = assert(loadfile(dir .. "/data/generated/audio.lua"))()
local raw = assert(io.open(dir .. "/assets/generated/audio/programs.bin", "rb")):read("*a")
local banks = Translate.bankReader(raw, audio.bankOrder)
local function bankBytes(bank)
  for index, b in ipairs(audio.bankOrder) do
    if b == bank then return raw:sub((index - 1) * 0x4000 + 1, index * 0x4000) end
  end
end

ChipSynth.setStereo(true)

local SECONDS = tonumber(os.getenv("DIFF_SECONDS")) or 90
local MAX_EVENTS = 40000
local TICKS_PER_SECOND = 15360

local drums = audio.drumkits
local drumRead = banks(drums.bank)
local DRUM_BANK = 0x80
local drumImage = assert(Translate.drumkits(drumRead, drums.address, 7))
local waveSpec = audio.waveBanks["1"]
local waves = Translate.waves(banks(waveSpec.bank), waveSpec.address, 13)

-- An event as text: every field, nested tables included, keys sorted.
local function serialize(value, _seen)
  if type(value) ~= "table" then return tostring(value) end
  local keys = {}
  for k in pairs(value) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local parts = {}
  for _, k in ipairs(keys) do parts[#parts + 1] = tostring(k) .. "=" .. serialize(value[k]) end
  return "{" .. table.concat(parts, ",") .. "}"
end

-- Steps every channel in time order (the channel furthest behind next; ties
-- by channel order) until all end or the bound is reached.  Tempo is shared
-- by the engine's channels, so both runs must interleave the same way.
local function run(engine)
  local events = {}
  local limit = SECONDS * TICKS_PER_SECOND
  for _ = 1, MAX_EVENTS do
    local pick
    for _, channel in ipairs(engine.channels) do
      if not channel.ended and channel.timeTicks < limit
          and (not pick or channel.timeTicks < pick.timeTicks) then
        pick = channel
      end
    end
    if not pick then break end
    local event = pick:nextEvent()
    if event then
      events[#events + 1] = pick.number .. ":" .. serialize(event)
    end
  end
  return events
end

-- A: Polished's bank as the program, Polished's decoder and drums.
local function polishedEngine(song, options)
  local read = banks(song.bank)
  local entries = Translate.header(read, song.address)
  local channels = {}
  for i, e in ipairs(entries) do channels[i] = { number = e.number, address = e.address } end
  local data = { audio = { generation = 2 } }
  local engine = ChipSynth.newEngine(data, { chip = { blob = bankBytes(song.bank),
    channels = channels, waves = waves } }, options)
  local Channel = getmetatable(engine.channels[1])
  local P = Reference.channelClass(Channel)
  for _, channel in ipairs(engine.channels) do setmetatable(channel, P) end
  -- Polished's drums, handed to the engine's own row reader through a
  -- one-instrument table, so the rows become segments the same way.
  local Engine = getmetatable(engine)
  function engine:drumInstrumentGen2(kit, pitch)
    local rows = Reference.drumRows(drumRead, drums.address, kit, pitch)
    local tableAt = 0x4002
    local instrumentAt = 0x4040
    local bytes = { string.char(0x02, 0x40) }
    for _ = 0, 15 do bytes[#bytes + 1] = string.char(0x40, 0x40) end
    local head = table.concat(bytes)
    local bank = head .. string.rep("\0", instrumentAt - 0x4000 - #head) .. rows
    local temp = setmetatable({ banks = { [0x81] = bank }, drumkits = { bank = 0x81, address = 0x4000 },
      noiseInstruments = {} }, Engine)
    local key = kit * 256 + pitch
    if not self.noiseInstruments[key] then
      self.noiseInstruments[key] = Engine.drumInstrumentGen2(temp, 0, pitch)
    end
    return self.noiseInstruments[key]
  end
  return engine
end

-- B: the translated blob, ChipSynth as it is, the translated drum bank.
local function translatedEngine(result)
  local data = { audio = { generation = 2, programBytes = drumImage, bankOrder = { DRUM_BANK },
    drumkits = { bank = DRUM_BANK, address = 0x4000 } } }
  return ChipSynth.newEngine(data, { chip = { blob = result.blob, channels = result.channels,
    waves = waves } })
end

local translated, differing, events, unknown = 0, 0, 0, 0
local firstDiff
for _, name in ipairs(audio.musicOrder) do
  local song = audio.songs[name]
  local result, err = Translate.song(banks(song.bank), song.address)
  if not result then
    unknown = unknown + 1
    S.check(false, "%s translates (%s)", name, tostring(err))
  else
    translated = translated + 1
    local okA, a = pcall(function() return run(polishedEngine(song)) end)
    local okB, b = pcall(function() return run(translatedEngine(result)) end)
    if not okA then a = { "polished side failed: " .. tostring(a) } end
    if not okB then b = { "translated side failed: " .. tostring(b) } end
    events = events + #a
    local same = #a == #b
    local at
    for i = 1, math.max(#a, #b) do
      if a[i] ~= b[i] then same, at = false, i break end
    end
    if not same then
      differing = differing + 1
      if os.getenv("DIFF_ALL") then
        print(("DIFF %s, event %d:\n  polished:   %s\n  translated: %s"):format(name, at or 0,
          tostring(a[at or 1]), tostring(b[at or 1])))
      end
      if not firstDiff then
        firstDiff = ("%s, event %d:\n  polished:   %s\n  translated: %s"):format(name, at or 0,
          tostring(a[at or 1]), tostring(b[at or 1]))
      end
    end
  end
end

print(("songs: %d translated, %d not; %d events compared (%d s of each song); %d differ")
  :format(translated, unknown, events, SECONDS, differing))
if firstDiff then print("first difference: " .. firstDiff) end
eq(translated, #audio.musicOrder, "every song translates")
eq(differing, 0, "every song plays the same from the translation as from Polished's bytes")
check(events > 100000, "the comparison covered a real stretch of music (%d events)", events)

-- ------------------------------------------------- sound effects and cries

local outs, effects = Audio.effects(banks, { audio.sfx, audio.cryHeaders })
local effectBanks = { DRUM_BANK }
for _, bank in ipairs(effects.banks) do effectBanks[#effectBanks + 1] = bank end
local effectData = { audio = { generation = 2,
  programBytes = Audio.drumBank(banks, audio) .. table.concat(effects.images),
  bankOrder = effectBanks, drumkits = { bank = DRUM_BANK, address = 0x4000 },
  waveBanks = { ["1"] = { bank = DRUM_BANK, address = Audio.WAVE_ADDRESS } } } }

-- The events name a wave by number; the samples come from the engine's own
-- table, which effects read from audio.waveBanks (10 rows, readWavesGen2).
-- They must be Polished's, and no effect may use a row past them.
local highestWave = -1
local effectWaves = ChipSynth.newEngine(effectData, { chip = { blob = "\255",
  channels = { { number = 3, address = 0x4000 } } } }).waves
local wavesMatch = #effectWaves == 10
for w = 1, #effectWaves do
  for i = 1, 32 do
    if effectWaves[w][i] ~= waves[w][i] then wavesMatch = false end
  end
end
check(wavesMatch, "the effects' 10 wave rows are Polished's")

-- renderEffectData's options (ChipSynth.lua), fresh for each engine
local function sfxOptions() return { sfx = true, allowLoops = false, frequencyOffset = 0, frameTicks = 0x100 } end

local function compare(label, source, header, options)
  local okA, a = pcall(function() return run(polishedEngine(source, options())) end)
  local okB, b = pcall(function()
    return run(ChipSynth.newEngine(effectData, header, options()))
  end)
  if not (okA and okB) then
    return false, 0, ("%s failed to play: polished %s, translated %s"):format(label,
      okA and "ok" or tostring(a), okB and "ok" or tostring(b))
  end
  for _, event in ipairs(a) do
    local instrument = event:find("wave=true", 1, true) and event:match("waveInstrument=(%d+)")
    if instrument then highestWave = math.max(highestWave, tonumber(instrument)) end
  end
  for i = 1, math.max(#a, #b) do
    if a[i] ~= b[i] then
      return false, #a, ("%s, event %d:\n  polished:   %s\n  translated: %s"):format(label, i,
        tostring(a[i]), tostring(b[i]))
    end
  end
  return true, #a
end

local sfxCount, sfxDiffer, sfxEvents, sfxFirst = 0, 0, 0, nil
for _, name in ipairs(audio.sfxOrder) do
  local at = outs[1][name]
  if not at then
    check(false, "%s translates (%s)", name, tostring(effects.failed[name]))
  else
    sfxCount = sfxCount + 1
    local same, n, why = compare(name, audio.sfx[name],
      { bank = at.bank, address = at.address, generation = 2 }, sfxOptions)
    sfxEvents = sfxEvents + n
    if not same then
      sfxDiffer = sfxDiffer + 1
      sfxFirst = sfxFirst or why
      if os.getenv("DIFF_ALL") then print("DIFF " .. why) end
    end
  end
end
print(("sound effects: %d translated, %d events compared; %d differ"):format(sfxCount, sfxEvents, sfxDiffer))
if sfxFirst then print("first difference: " .. sfxFirst) end
eq(sfxCount, #audio.sfxOrder, "every sound effect translates")
eq(sfxDiffer, 0, "every sound effect plays the same from the cart's bank as from Polished's")

-- Every species' cry, with its own pitch and length.
local species = {}
for name in pairs(audio.cries) do species[#species + 1] = name end
table.sort(species)
local cryCount, cryDiffer, cryEvents, cryFirst = 0, 0, 0, nil
for _, name in ipairs(species) do
  local cry = audio.cries[name]
  local at = outs[2][cry.cry]
  if not at then
    check(false, "%s's cry %s translates (%s)", name, tostring(cry.cry), tostring(effects.failed[cry.cry]))
  else
    cryCount = cryCount + 1
    local function options()
      return { sfx = true, allowLoops = false, frequencyOffset = Audio.cryPitch(cry.pitch),
        cryLength = cry.length }
    end
    local same, n, why = compare(name, audio.cryHeaders[cry.cry],
      { bank = at.bank, address = at.address, generation = 2 }, options)
    cryEvents = cryEvents + n
    if not same then cryDiffer = cryDiffer + 1 cryFirst = cryFirst or why end
  end
end
print(("cries: %d species, %d events compared; %d differ"):format(cryCount, cryEvents, cryDiffer))
if cryFirst then print("first difference: " .. cryFirst) end
eq(cryCount, #species, "every species' cry translates")
eq(cryDiffer, 0, "every cry plays the same from the cart's bank as from Polished's")
print(("highest wave an effect or cry uses: %d"):format(highestWave))
check(highestWave >= 0 and highestWave < #effectWaves, "every wave they use is in the engine's table")
check(sfxEvents + cryEvents > 5000, "the comparison covered real effects (%d events)", sfxEvents + cryEvents)

S.finish()
