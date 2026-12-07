-- Polished's own sound effects and cries (docs/dev/phase3-plan.md, PR 2).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/sounds.lua
--
-- From a new game in the bedroom:
--
-- 1. The engine's audio tables are the cart's: a programs file with no bank
--    of Crystal's (the drum bank, then the translated sound banks),
--    Polished's effect order and wave rows.
-- 2. Every one of Polished's 215 effects, and the six Crystal labels the
--    engine plays by name, is a Gen 2 header in the cart's banks; every
--    species' cry is a header there with its pitch and length.
-- 3. Every effect and every cry renders on the engine's synthesizer, from
--    the real programs file: no error, it ends, and it makes sound.
-- 4. Through the engine's own players (Sound.play, Sound.playCry): the
--    A-press alias, the priority gate and the music ducking still work.
--
-- The log lists every effect and cry with its length and peak, for the
-- listening test.  With SOUNDS_WAV_DIR set, each is also written there as a
-- WAV (mono, 16-bit), to compare by ear against the real game.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local ChipSynth = require("src.core.ChipSynth")
local Sound = require("src.core.Sound")

local MAX_SECONDS = 12 -- renderEffectData's own bound

local wavDir = os.getenv("SOUNDS_WAV_DIR")
if wavDir == "" then wavDir = nil end

local function u16(n) return string.char(n % 256, math.floor(n / 256) % 256) end
local function u32(n) return u16(n % 65536) .. u16(math.floor(n / 65536)) end

local function writeWav(path, samples, count)
  local rate = ChipSynth.SAMPLE_RATE
  local out = assert(io.open(path, "wb"))
  out:write("RIFF", u32(36 + count * 2), "WAVEfmt ", u32(16), u16(1), u16(1), u32(rate),
    u32(rate * 2), u16(2), u16(16), "data", u32(count * 2))
  local chunk = {}
  for i = 1, count do
    local v = math.floor(math.max(-1, math.min(1, samples[i])) * 32767 + 0.5)
    if v < 0 then v = v + 65536 end
    chunk[#chunk + 1] = u16(v)
    if #chunk == 4096 then out:write(table.concat(chunk)) chunk = {} end
  end
  out:write(table.concat(chunk))
  out:close()
end

-- Renders one effect the way ChipSynth's renderEffectData does; returns
-- seconds, peak and whether it ended.
local function render(data, header, options, wavName)
  options.sfx = true
  options.allowLoops = false
  local engine = ChipSynth.newEngine(data, header, options)
  local rate = ChipSynth.SAMPLE_RATE
  local maximum = rate * MAX_SECONDS
  local peak, count = 0, 0
  local samples = wavName and {} or nil
  while count < maximum and not engine:finished() do
    local v = engine:sample()
    count = count + 1
    if samples then samples[count] = v end
    v = math.abs(v)
    if v > peak then peak = v end
  end
  if samples then writeWav(wavDir .. "/" .. wavName .. ".wav", samples, count) end
  return count / rate, peak, engine:finished()
end

return function(game)
  L.open("sounds")
  L.U.wait(5)
  local data = game.data
  local audio = data.audio
  L.check(game.world and game.world.map, "a world is up")
  if wavDir then os.execute("mkdir -p '" .. wavDir .. "/sfx' '" .. wavDir .. "/cries'") end

  -- 1. The tables.
  L.check(tostring(audio.programFile):find("mod_cache/gleaming_crystal/", 1, true) ~= nil,
    "the programs file is the cart's (%s)", tostring(audio.programFile))
  local crystalBanks = { [7] = true, [51] = true, [58] = true, [59] = true, [61] = true, [94] = true }
  local order = {}
  for _, bank in ipairs(audio.bankOrder) do
    order[#order + 1] = ("$%02X"):format(bank)
    if crystalBanks[bank] then L.fail("Crystal's bank $%02X is still in the bank order", bank) end
  end
  L.check(audio.bankOrder[1] == 0x80, "the drum bank first, then the sound banks (%s)",
    table.concat(order, " "))
  -- The effect order is Crystal's, then Polished's own effects: the engine
  -- plays many effects by Crystal's number (SaveMenu's SFX_SAVE = $25,
  -- World's SFX table, the battle animations).
  local CRYSTAL_IDS = { [0x01] = "Sfx_Item", [0x02] = "Sfx_CaughtMon", [0x1f] = "Sfx_EnterDoor",
    [0x23] = "Sfx_ExitBuilding", [0x24] = "Sfx_Bump", [0x25] = "Sfx_Save", [0x9b] = "Sfx_GetTm" }
  local wrong = {}
  for id, name in pairs(CRYSTAL_IDS) do
    if audio.sfxOrder[id + 1] ~= name then
      wrong[#wrong + 1] = ("$%02X=%s"):format(id, tostring(audio.sfxOrder[id + 1]))
    end
  end
  L.check(#wrong == 0, "Crystal's effect ids keep their sound (%d effects; wrong: %s)", #audio.sfxOrder,
    table.concat(wrong, ", "))
  local sawSave = false
  for _, name in ipairs(audio.sfxOrder) do sawSave = sawSave or name == "Sfx_Save" end
  L.check(#audio.sfxOrder > 215 and sawSave, "and Polished's own come after (%d)", #audio.sfxOrder)
  local wave = audio.waveBanks and audio.waveBanks["1"]
  L.check(wave and wave.bank == 0x80, "the wave rows are the cart's")

  -- 2. The defs.
  local banks = {}
  for _, bank in ipairs(audio.bankOrder) do banks[bank] = true end
  local function isHeader(def)
    return type(def) == "table" and def.generation == 2 and banks[def.bank] and def.address ~= nil
  end
  -- Crystal's effects Polished does not have stay in the order (their
  -- ids) with no def: silence.
  local bad, gone = {}, {}
  for _, name in ipairs(audio.sfxOrder) do
    if audio.sfx[name] == nil then gone[#gone + 1] = name
    elseif not isHeader(audio.sfx[name]) then bad[#bad + 1] = name end
  end
  L.say("Crystal's effects with no sound in Polished: %s", table.concat(gone, ", "))
  for _, name in ipairs({ "Sfx_3rdPlace", "Sfx_BallWobble", "Sfx_Bubblebeam", "Sfx_Doubleslap",
      "Sfx_GetEgg", "Sfx_IntroWhoosh" }) do
    if not isHeader(audio.sfx[name]) then bad[#bad + 1] = name end
  end
  L.check(#bad == 0, "every effect is a header in the cart's banks (bad: %s)", table.concat(bad, ", "))
  local species, badCries = {}, {}
  for name, def in pairs(audio.cries) do
    species[#species + 1] = name
    if not (type(def) == "table" and isHeader(def.header) and def.pitch and def.length) then
      badCries[#badCries + 1] = name
    end
  end
  table.sort(species)
  L.check(#species >= 251, "%d species have a cry", #species)
  L.check(#badCries == 0, "every cry is a header in the cart's banks (bad: %s)",
    table.concat(badCries, ", "))

  -- 3. Every effect and cry on the synthesizer, on the main thread.
  ChipSynth.invalidateBanks()
  local failed, silent, endless = {}, {}, {}
  local started = love.timer.getTime()
  for i, name in ipairs(audio.sfxOrder) do
    local ok, seconds, peak, ended = true, 0, 1, true
    if audio.sfx[name] ~= nil then ok, seconds, peak, ended = pcall(render, data, audio.sfx[name],
      { frequencyOffset = 0, frameTicks = 0x100 }, wavDir and ("sfx/%03d_%s"):format(i - 1, name)) end
    if not ok then
      failed[#failed + 1] = name .. " (" .. tostring(seconds) .. ")"
    else
      if peak < 0.01 then silent[#silent + 1] = name end
      if not ended then endless[#endless + 1] = name end
      L.say("sfx %3d %-32s %5.2f s  peak %.3f%s", i - 1, name, seconds, peak, ended and "" or "  (cut)")
    end
  end
  for _, name in ipairs(species) do
    local def = audio.cries[name]
    local ok, seconds, peak, ended = pcall(render, data, def.header,
      { frequencyOffset = def.pitch, cryLength = def.length }, wavDir and ("cries/" .. name))
    if not ok then
      failed[#failed + 1] = name .. " (" .. tostring(seconds) .. ")"
    else
      if peak < 0.01 then silent[#silent + 1] = name end
      if not ended then endless[#endless + 1] = name end
      L.say("cry %-14s %5.2f s  peak %.3f%s", name, seconds, peak, ended and "" or "  (cut)")
    end
  end
  L.say("rendered %d effects and %d cries in %.1f s", #audio.sfxOrder, #species,
    love.timer.getTime() - started)
  L.check(#failed == 0, "every effect and cry renders (%d failed: %s)", #failed,
    table.concat(failed, "; "))
  L.check(#silent == 0, "and makes sound (silent: %s)", table.concat(silent, ", "))
  -- A few effects loop on purpose (the elevator, the Pokeflute in battle...);
  -- the engine cuts them at its own bound, as it would Crystal's.
  L.say("effects cut at %d s: %s", MAX_SECONDS, table.concat(endless, ", "))
  L.check(#endless <= 10, "almost every effect ends on its own (%d cut)", #endless)

  -- 4. The engine's players.
  L.check(Sound.resolve(data, "Press_AB") == "Sfx_ReadText2", "the A-press beep still resolves")
  L.check(Sound.ducksMusic(data, "Sfx_3rdPlace") and Sound.ducksMusic(data, "Sfx_3RdPlace"),
    "the third-place jingle ducks the music under either label")
  L.check(not Sound.ducksMusic(data, "Sfx_ReadText2"), "and the A-press beep does not")
  Sound.sfxChannelsOff()
  local first = Sound.play(data, "Sfx_Save")
  L.check(first ~= nil, "Sound.play plays Polished's Sfx_Save")
  local cry = Sound.playCry(data, "CYNDAQUIL")
  L.check(cry ~= nil, "Sound.playCry plays Cyndaquil's cry")
  L.U.wait(90)
  L.pass("Polished's own effects and cries play on the engine's synthesizer")
end
