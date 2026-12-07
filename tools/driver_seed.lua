-- Runs a cart driver (DRIVER_FILE) with the battle RNG seeded and the host
-- clock pinned (tools/cart_run.sh points POKEPORT_DRIVER here).
--
-- The engine's battles draw from love.math.random, which LOVE seeds from
-- the clock at startup, and the game's clock reads the host's (os.date in
-- src/core/gen2/Clock.lua, and the cart's Boot and MapPalettes): two runs
-- of the same driver start from different rolls at different hours.
--
-- This is not full determinism: LuaJIT orders `pairs` differently in each
-- process, so code that walks a table with it can still take the rolls in
-- another order (two runs of rules.lua with the same seed pick different
-- species, with the same counts).  It takes away the clock and the start
-- of the RNG; tools/drivers.sh's retry with another seed handles the rest.
--
--   DRIVER_SEED   the RNG seed (default 1); "clock" keeps LOVE's own seed
--                 and the real clock.
--   DRIVER_CLOCK  the host time the run starts at, os.time() seconds
--                 (default 1793700000, Tuesday 2026-11-03 10:00 UTC: a
--                 morning, and one of Azalea's rain days).  It advances
--                 1/60 s with every driver step, as the game does.
--   DRIVER_OPTIONS  "on" plays with the cart's own option rows on (see
--                 OPTIONS_ON below) instead of Polished's defaults: the
--                 rows' defaults change, so a save without the field, or a
--                 new game, reads them; a driver that sets a row itself
--                 still wins.  Unset or "off": Polished's defaults.
--   DRIVER_DIFFICULTY  "hard" or "ultra" makes it the DIFFICULTY row's
--                 default (phase 18's report of the story on Hard; run it
--                 with its own CHECKPOINT_DIR).  Unset: Polished's Normal.
--   DRIVER_CASUAL "on" makes CASUAL's row default On (phase 30's second
--                 close batch): the cart's prices at half, double pay, the
--                 Goldenrod pair, the house given.  Drivers that check a
--                 price then fail by design.  Unset or "off": Off.
--   DRIVER_ANNOUNCE "on" lets Lyra's calls (phase 30, Announce.lua) ring in
--                 every driver, and Elm's category prizes (CompletionPrizes.lua)
--                 be paid, and the counters' achievements (Achievements.lua).
--                 Unset or "off": only announce.lua hears Lyra's, only
--                 prizes.lua Elm's, only records.lua gets the achievements.
--   DRIVER_EXTRAS "on" leaves gpicart's extra rivals (phase 15, Rivals.lua) on
--                 for every driver.  Unset or "off": they are off except
--                 for the drivers that play them (EXTRAS_OWN), so the
--                 story drivers written before them walk the ROM's game
--                 and do not meet a battle they were not built to win.
--   DRIVER_WINDOW "off" moves the game's window off the screen when the
--                 driver starts (a run on a desktop, docs/dev/local-drivers.md).
--                 Not minimized: LOVE stops drawing a minimized window and
--                 every screenshot comes out black.  The sound is off
--                 already (cart_run.sh's SDL_AUDIODRIVER).
local file = assert(os.getenv("DRIVER_FILE"), "DRIVER_FILE is not set")
local driver = assert(loadfile(file))()
local seed = os.getenv("DRIVER_SEED") or "1"

if seed ~= "clock" then
  local base = tonumber(os.getenv("DRIVER_CLOCK") or "1793700000")
  local steps = 0
  local realTime, realDate, realYield = os.time, os.date, coroutine.yield
  local function now() return base + math.floor(steps / 60) end
  -- The host clock in UTC, so the zone of the machine does not move it.
  os.time = function(t)
    if t == nil then return now() end
    return realTime(t)
  end
  os.date = function(fmt, t)
    fmt = fmt or "%c"
    if t == nil then
      t = now()
      if fmt:sub(1, 1) ~= "!" then fmt = "!" .. fmt end
    end
    return realDate(fmt, t)
  end
  coroutine.yield = function(...)
    steps = steps + 1
    return realYield(...)
  end
end

-- The phase 12 rows a player is most likely to turn on that leave the
-- story winnable with the drivers' parties.  DIFFICULTY stays Normal and
-- LEVEL SCALING off: Bosses lifts every leader
-- and rival to the strongest of a party the drivers build to win at the
-- ROM's levels (a lone L21 Quilava, an L50 Typhlosion), so ten story
-- drivers lose their boss fight by design (measured 2026-11-09).  The
-- scaling has its own driver, scaling.lua.
local OPTIONS_ON = {
  exp = "new", expShare = "gen6", wildScaling = true, effectiveness = true,
  shinyOdds = 1024,
}
-- options.lua measures the defaults themselves.
local OPTIONS_OWN = { ["options.lua"] = true }
local function cartOptions(why)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#"runtime.Options") == "runtime.Options"
        and type(value) == "table" and value.BY_KEY then
      return value
    end
  end
  error(why .. " but the cart's runtime.Options is not loaded")
end
local function optionsOn()
  local Options = cartOptions("DRIVER_OPTIONS=on")
  local keys = {}
  for key, value in pairs(OPTIONS_ON) do
    local row = assert(Options.BY_KEY[key], "no option row " .. key)
    row.default = value
    keys[#keys + 1] = key .. "=" .. tostring(value)
  end
  table.sort(keys)
  print("[driver-options] on: " .. table.concat(keys, " "))
end

local EXTRAS_OWN = { ["cap.lua"] = true, ["laser.lua"] = true, ["finale.lua"] = true, ["rivalphone.lua"] = true,
  ["retryrival.lua"] = true, ["nicknames.lua"] = true, ["tips.lua"] = true }
-- Lyra's calls (phase 30) ring on map loads the story drivers were not
-- written for: off for every driver but announce.lua, unless
-- DRIVER_ANNOUNCE=on.
local function announceOff()
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#"runtime.Announce") == "runtime.Announce"
        and type(value) == "table" and value.state then
      value.state.off = true
      print("[driver-extras] Lyra's calls off")
    end
  end
end
-- Elm's category prizes (CompletionPrizes.lua: his call on a map load and
-- the hand-over in his lab) would ring and talk in the story drivers that
-- pass a mark: off for every driver but prizes.lua, unless
-- DRIVER_ANNOUNCE=on.
local function prizeRowsOff()
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#"runtime.CompletionPrizes") == "runtime.CompletionPrizes"
        and type(value) == "table" and value.state then
      value.state.rowsOff = true
      print("[driver-extras] Elm's category prizes off")
    end
  end
end
-- The counters' achievements (Achievements.lua) open a box sequence on the
-- map once a counter passes a tier: off for every driver but records.lua,
-- unless DRIVER_ANNOUNCE=on.
local function achievementsOff()
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#"runtime.Achievements") == "runtime.Achievements"
        and type(value) == "table" and value.state then
      value.state.off = true
      print("[driver-extras] the counters' achievements off")
    end
  end
end
local function extrasOff()
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#"runtime.Rivals") == "runtime.Rivals"
        and type(value) == "table" and value.state then
      value.state.off = true
      print("[driver-extras] off (gpicart's extra rivals)")
    end
  end
end
return function(...)
  local extras = os.getenv("DRIVER_EXTRAS") or "off"
  if extras ~= "on" and not EXTRAS_OWN[file:match("[^/]+$")] then extrasOff() end
  if os.getenv("DRIVER_ANNOUNCE") ~= "on" and file:match("[^/]+$") ~= "announce.lua" then announceOff() end
  if os.getenv("DRIVER_ANNOUNCE") ~= "on" and file:match("[^/]+$") ~= "prizes.lua" then prizeRowsOff() end
  if os.getenv("DRIVER_ANNOUNCE") ~= "on" and file:match("[^/]+$") ~= "records.lua" then achievementsOff() end
  local options = os.getenv("DRIVER_OPTIONS") or "off"
  if options ~= "on" and options ~= "off" then error("DRIVER_OPTIONS is on or off, not " .. options) end
  if options == "on" and not OPTIONS_OWN[file:match("[^/]+$")] then optionsOn() end
  if os.getenv("DRIVER_CASUAL") == "on" then
    local row = assert(cartOptions("DRIVER_CASUAL").BY_KEY.casual, "no option row casual")
    row.default = true
    print("[driver-options] casual=true")
  end
  local difficulty = os.getenv("DRIVER_DIFFICULTY")
  if difficulty and difficulty ~= "" then
    local row = assert(cartOptions("DRIVER_DIFFICULTY").BY_KEY.difficulty, "no option row difficulty")
    row.default = difficulty
    print("[driver-options] difficulty=" .. difficulty)
  end
  if seed ~= "clock" then
    local n = assert(tonumber(seed), "DRIVER_SEED is not a number: " .. seed)
    love.math.setRandomSeed(n)
    math.randomseed(n)
    print("[driver-seed] " .. n)
    -- The new game the boot made set its clock before this file pinned the
    -- host's, so its offset carries the real hour in: set again, the game
    -- reads the pinned time (a checkpoint loaded later brings its own).
    local game = ...
    if type(game) == "table" and type(game.save) == "table" and game.save.rtc then
      local Clock = require("src.core.gen2.Clock")
      Clock.setTime(game.save, tonumber(os.date("%H")), tonumber(os.date("%M")))
      print("[driver-seed] clock " .. os.date("%H:%M"))
    end
  end
  if os.getenv("DRIVER_WINDOW") == "off" and love.window and love.window.setPosition then
    pcall(love.window.setPosition, -20000, 0)
    print("[driver-window] off-screen")
  end
  -- lib.lua's free checks read the game from here (L.theGame).
  rawset(_G, "DRIVER_GAME", (...))
  return driver(...)
end
