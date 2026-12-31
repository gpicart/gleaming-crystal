-- Polished's own songs (docs/dev/phase3-plan.md, PR 1).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/music.lua
--
-- From a new game in the bedroom:
--
-- 1. The engine's audio tables are the cart's: the programs file with the
--    rewritten drumkits (cart/tests/drivers/sounds.lua checks the rest of
--    it), Polished's song order, and a chip program (a
--    translated blob, with Polished's 13 wave instruments) behind every one
--    of Polished's songs.
-- 2. New Bark's song is playing, and it is that blob.
-- 3. The maps: the house, the lab and Route 29 get Polished's song, and the
--    alternate map music ($FD-$FF) reaches the engine's own rules.
-- 4. `playmusic` with a Polished id plays Polished's song (Route 29's).
-- 5. Every song renders on the engine's synthesizer, from the real
--    programs file, for a second and a half: no error, and sound (the
--    peak), with drums where the song has them.
-- 6. A list of songs is played through Music.play, one after the other, the
--    way the game starts them, and the chip worker stays alive.
--
-- The log lists every song with its peak, for the listening test.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Music = require("src.core.Music")
local ChipSynth = require("src.core.ChipSynth")
local World = require("src.world.gen2.World")

local SECONDS = 1.5

local function peakOf(def, data)
  local engine = ChipSynth.newEngine(data, def)
  local peak, drums = 0, 0
  local samples = math.floor(ChipSynth.SAMPLE_RATE * SECONDS)
  for _ = 1, samples do
    local v = math.abs(engine:sample())
    if v > peak then peak = v end
  end
  for _, channel in ipairs(engine.channels) do
    if channel.noiseSampling then drums = drums + 1 end
  end
  return peak, drums
end

return function(game)
  L.open("music")
  L.U.wait(5)
  local data = game.data
  local audio = data.audio
  local world = game.world
  L.check(world and world.map, "a world is up")

  -- 1. The tables.
  L.check(tostring(audio.programFile):find("mod_cache/gleaming_crystal/", 1, true) ~= nil,
    "the programs file is the cart's (%s)", tostring(audio.programFile))
  L.check(audio.drumkits and audio.drumkits.bank == 0x80 and audio.drumkits.address == 0x4000,
    "the drumkits are the cart's bank $80")
  L.check(audio.bankOrder[1] == 0x80, "and that bank is in the bank order")
  L.check(#audio.musicOrder == 200 and audio.musicOrder[195] == "Music_GleamingCapEncounter",
    "the song order is Polished's 194 and Cap's and Laser's six (%d songs)", #audio.musicOrder)
  local chips, missing = 0, {}
  for i, name in ipairs(audio.musicOrder) do
    local def = audio.songs[name]
    if i > 1 then
      if def and def.chip and def.chip.blob and #def.chip.waves == 13 then
        chips = chips + 1
      else
        missing[#missing + 1] = name
      end
    end
  end
  L.check(#missing == 0, "every song is a program with 13 waves (%d; missing: %s)",
    chips, table.concat(missing, ", "))

  -- 2. New Bark.
  L.check(Music.current() == "Music_NewBarkTown", "New Bark's song is playing (%s)",
    tostring(Music.current()))
  L.check(audio.songs.Music_NewBarkTown.chip ~= nil, "and it is the translated program")

  -- 3. The maps.
  for map, song in pairs({ PLAYERS_HOUSE_2F = "Music_NewBarkTown", ELMS_LAB = "Music_ElmsLab",
      ROUTE_29 = "Music_Route29", CHERRYGROVE_CITY = "Music_CherrygroveCity" }) do
    L.check(audio.mapSongs[map] == song, "%s plays %s (%s)", map, song, tostring(audio.mapSongs[map]))
  end
  -- 2026-11-18: every map the cart makes from a template plays its song.
  local cartMaps, silent = 0, {}
  for name, def in pairs(data.gen2Maps) do
    if type(def) == "table" and def.cartTemplate then
      cartMaps = cartMaps + 1
      if not audio.mapSongs[name] and audio.mapSongs[def.cartTemplate] then silent[#silent + 1] = name end
    end
  end
  table.sort(silent)
  L.say("the cart's maps from a template: %d", cartMaps)
  L.check(cartMaps > 0 and #silent == 0, "each plays its template's song (silent: %s)", table.concat(silent, ", "))
  for _, map in ipairs({ "CART_HOUSE_1F", "CART_TRIAL_ISLE" }) do
    L.say("%s plays %s", map, tostring(audio.mapSongs[map]))
  end
  local alternates = { [0xFF] = 0, [0xFE] = 0, [0xFD] = 0 }
  for name, def in pairs(data.gen2Maps) do
    local byte = type(def) == "table" and def.polishedMusic
    if alternates[byte] then
      alternates[byte] = alternates[byte] + 1
      local label = World.mapMusicLabel(audio, def.music, false, false)
      local rockets = World.mapMusicLabel(audio, def.music, true, true)
      if byte == 0xFF then
        L.check(label == "Music_GoldenrodCity" and rockets == "Music_RocketTheme",
          "%s (Radio Tower music): %s, with rockets %s", name, tostring(label), tostring(rockets))
      elseif byte == 0xFE then
        L.check(label == "Music_CherrygroveCity" and rockets == "Music_RocketHideout",
          "%s (Mahogany mart music): %s, with rockets %s", name, tostring(label), tostring(rockets))
      else
        L.check(label == nil and audio.mapSongs[name] == "Music_LavenderTownFRLG",
          "%s (Lavender music): %s", name, tostring(audio.mapSongs[name]))
      end
    end
  end
  L.say("alternate map music: %d Radio Tower, %d Mahogany mart, %d Lavender",
    alternates[0xFF], alternates[0xFE], alternates[0xFD])
  local collide = 0
  for _, def in pairs(data.gen2Maps) do
    if type(def) == "table" and def.music and not alternates[def.polishedMusic]
        and (def.music >= 0x80 or def.music == 100) then
      collide = collide + 1
    end
  end
  L.check(collide == 0, "no plain song byte hits the engine's special values (%d)", collide)

  -- 4. playmusic with Polished's id.
  local route29
  for i, name in ipairs(audio.musicOrder) do
    if name == "Music_Route29" then route29 = i - 1 end
  end
  world:playMusicId(route29)
  L.U.wait(2)
  L.check(Music.current() == "Music_Route29", "playmusic %d plays Music_Route29 (%s)", route29,
    tostring(Music.current()))

  -- 5. Every song on the synthesizer, on the main thread.
  ChipSynth.invalidateBanks()
  local silent2, failed, withDrums = {}, {}, 0
  local started = love.timer.getTime()
  for i, name in ipairs(audio.musicOrder) do
    if i > 1 then
      local ok, peak, drums = pcall(peakOf, audio.songs[name], data)
      if not ok then
        failed[#failed + 1] = name .. " (" .. tostring(peak) .. ")"
      else
        if drums > 0 then withDrums = withDrums + 1 end
        if peak < 0.01 then silent2[#silent2 + 1] = name end
        L.say("song %3d %-36s peak %.3f%s", i - 1, name, peak, drums > 0 and "  drums" or "")
      end
    end
  end
  L.say("rendered %d songs x %.1f s in %.1f s", #audio.musicOrder - 1, SECONDS,
    love.timer.getTime() - started)
  L.check(#failed == 0, "every song renders (%d failed: %s)", #failed, table.concat(failed, "; "))
  -- A song may open on a rest longer than the window; those are listed.
  L.check(#silent2 <= 10, "almost every song makes sound in its first %.1f s (silent: %s)",
    SECONDS, table.concat(silent2, ", "))
  L.check(withDrums >= 50, "%d songs play drums from the rewritten kits", withDrums)

  -- 6. Through Music.play, the way the game starts them.
  local ChipAudio = require("src.core.ChipAudio")
  local before = ChipAudio.stats().worker
  local list = { "Music_NewBarkTown", "Music_JohtoWildBattle", "Music_JohtoTrainerBattle",
    "Music_RivalBattle", "Music_ProfOak", "Music_LookRival", "Music_Route30",
    "Music_GymLeaderBattleSwSh", "Music_LavenderTownFRLG", "Music_GleamingCapBattle",
    "Music_GleamingLaserBattle" }
  for _, name in ipairs(list) do
    if audio.songs[name] then
      Music.play(data, name, true, { reason = "driver" })
      L.U.wait(20)
      L.check(Music.current() == name, "Music.play %s", name)
    else
      L.fail("no %s in Polished's songs", name)
    end
  end
  local after = ChipAudio.stats()
  L.say("chip audio: %s", after.line)
  L.check(not (before ~= "sync" and after.worker == "sync"),
    "the chip worker did not die (%s, then %s)", before, after.worker)
  L.pass("Polished's own songs play on the engine's synthesizer")
end
