-- The game's own clock (docs/dev/game-clock-plan.md, PR 1).
--
-- Not Polished's, and not the PC's: the hour, the weekday and the day the
-- game reads are kept in the save and advance on the real time a save is
-- running, one game day every 72 real minutes (one game hour every 3).
--
--   save.gameClock = { day = D, seconds = S }
--
-- D counts the game's days and never wraps; the weekday is D % 7 (SUNDAY
-- 0, as wCurDay counts), so a new game on day 1 starts on a Monday.  S is
-- the second of the game day, 0 .. 86400.
--
-- Where it ticks: a wrap of Game2.update, fed with the frame's real `dt`
-- (never the logic clock, so the speed-up does not change it), only while a
-- world is standing (the overworld, its menus and battles alike) and not on
-- the boot screens (the title, the main menu, the intro).  One frame adds at
-- most MAX_STEP real seconds, so a hitch or a window left in the background
-- cannot jump the hour.  A frame driver steps Game:update(1/60) per step
-- (the engine's main.lua), so under a driver the clock follows the steps.
--
-- Where it is read: the engine's Clock (src/core/gen2/Clock.lua) keeps its
-- host reads in locals, so the cart replaces its public functions (minutes,
-- hour, minute, weekday, setTime, setWeekday, isSet) and BugContest.now,
-- the day number every daily timer of the engine reads (folded to 0..139,
-- the range its timers expect; DAY_WRAP is a multiple of 7, so the folded
-- day keeps the weekday).  The cart's own daily modules read GameClock.day,
-- which does not wrap.
--
-- What stays on real time: the Bug Contest's 20 minutes (its start and its
-- tick read GameClock.realNow, the engine's own host reading) and the
-- Pokegear's random calls (src/core/gen2/Phone.lua reads the host itself).
-- The drivers' pins still win: World.clockHour and clockDay (and the
-- POKEPORT_GOLD_HOUR / _DAY variables behind them) are read before Clock.
--
-- A save from before this clock takes, once, the hour, the weekday and the
-- day it read on the PC's clock (GameClock.seed).
local ROOT = ((...) or "cart.runtime."):match("^(.-runtime%.)")
local Patch = require(ROOT .. "Patch")

local GameClock = {}

GameClock.DAY_SECONDS = 24 * 60 * 60
GameClock.REAL_DAY = 72 * 60     -- real seconds a game day lasts
GameClock.MAX_STEP = 0.25        -- real seconds one frame may add
GameClock.START_DAY = 1          -- a new game: Monday (wCurDay's MONDAY)
GameClock.DAY_WRAP = 140         -- BugContest.DAY_WRAP, wCurDay's range

GameClock.state = {}

-- DAY LENGTH (Options.lua's dayLength, PR 4): the real minutes a game day
-- lasts (24, 72, 180), or "pc" for the PC's clock.  72 with no options.
function GameClock.length(save)
  local Options = GameClock.state.options
  local value = Options and Options.get and Options.get(save, "dayLength")
  if value == "pc" then return "pc" end
  value = tonumber(value)
  if not value or value <= 0 then return GameClock.REAL_DAY / 60 end
  return value
end

function GameClock.pcMode(save)
  return GameClock.length(save) == "pc"
end

-- The real seconds a game day lasts now.
function GameClock.realDay(save)
  local length = GameClock.length(save)
  if length == "pc" then return GameClock.DAY_SECONDS end
  return length * 60
end

-- Game seconds per real second.
function GameClock.rate(save)
  local real = tonumber(GameClock.realDay(save)) or GameClock.REAL_DAY
  if real <= 0 then real = GameClock.REAL_DAY end
  return GameClock.DAY_SECONDS / real
end

-- The PC's day number (local days since the epoch, unwrapped) and second
-- of the day.  A test replaces it.
function GameClock.host()
  local t = os.date("*t")
  local midday = os.time({ year = t.year, month = t.month, day = t.day, hour = 12, min = 0, sec = 0 })
  return math.floor(midday / 86400), t.hour * 3600 + t.min * 60 + t.sec
end

-- PC CLOCK: the clock is the PC's plus two offsets kept in the save
-- (st.pc = { day, sec }), so the day keeps counting up from where it was
-- and the bed still moves the hour.  Entering it takes the PC's hour and
-- keeps the day; leaving it keeps both where they are.
local function syncPc(save, st)
  if not GameClock.pcMode(save) then
    st.pc = nil
    return
  end
  local hostDay, hostSec = GameClock.host()
  if type(st.pc) ~= "table" then st.pc = { day = st.day - hostDay, sec = 0 } end
  local total = (hostDay + st.pc.day) * GameClock.DAY_SECONDS + hostSec + st.pc.sec
  st.day = math.floor(total / GameClock.DAY_SECONDS)
  st.seconds = total - st.day * GameClock.DAY_SECONDS
end

-- The engine's own readings, kept before the replace: the host clock
-- through the save's old offset (Clock), and the host's day (BugContest).
local orig = {}

-- A fresh clock at `hour`:`minute` of the first day.
function GameClock.new(hour, minute)
  local h = math.floor(tonumber(hour) or 10) % 24
  local m = math.floor(tonumber(minute) or 0) % 60
  return { day = GameClock.START_DAY, seconds = (h * 60 + m) * 60 }
end

-- A save without the clock takes what the PC's clock read through its
-- offset: the minute of the day, the weekday, and the host's day number
-- (so the stamps the daily modules wrote stay in the past), moved forward
-- to the first day that falls on that weekday.
function GameClock.seed(save)
  local minutes = orig.minutes and orig.minutes(save) or 10 * 60
  local weekday = orig.weekday and orig.weekday(save) or 1
  local host = orig.now and orig.now() or { day = 0 }
  local day = math.floor(tonumber(host.day) or 0)
  day = day + (weekday - day) % 7
  return { day = day, seconds = (math.floor(minutes) % 1440) * 60 }
end

-- The save's clock, seeded once when it has none.
function GameClock.of(save)
  if type(save) ~= "table" then return nil end
  local st = save.gameClock
  if type(st) ~= "table" or type(st.day) ~= "number" or type(st.seconds) ~= "number" then
    st = GameClock.seed(save)
    save.gameClock = st
  end
  if st.pc ~= nil or GameClock.pcMode(save) then syncPc(save, st) end
  return st
end

-- Adds `game` seconds of game time; returns how many midnights it crossed.
function GameClock.advance(save, game)
  local st = GameClock.of(save)
  if not st or not game or game <= 0 then return 0 end
  if st.pc then
    local before = st.day
    st.pc.sec = st.pc.sec + game
    syncPc(save, st)
    return st.day - before
  end
  local s = st.seconds + game
  local days = 0
  while s >= GameClock.DAY_SECONDS do
    s = s - GameClock.DAY_SECONDS
    days = days + 1
  end
  st.seconds, st.day = s, st.day + days
  return days
end

-- The frame's tick: `dt` real seconds, capped.
function GameClock.tick(save, dt)
  dt = tonumber(dt) or 0
  if dt <= 0 or type(save) ~= "table" then return 0 end
  if dt > GameClock.MAX_STEP then dt = GameClock.MAX_STEP end
  local before = type(save.gameClock) == "table" and save.gameClock.day or nil
  local st = GameClock.of(save)
  local crossed
  if st.pc then
    -- The PC's clock moves by itself; of() just read it.
    crossed = st.day - (before or st.day)
  else
    crossed = GameClock.advance(save, dt * GameClock.rate(save))
  end
  if crossed > 0 then GameClock.dayChanged(save) end
  return crossed
end

-- clock.day_changed, as the engine's Clock raises it on its own reads.
function GameClock.dayChanged(save)
  local ok, Runtime = pcall(require, "src.mods.Runtime")
  if not ok or type(Runtime) ~= "table" or not Runtime.wants then return end
  if not Runtime.wants("clock.day_changed") then return end
  local wd = GameClock.weekday(save)
  Runtime.emit("clock.day_changed", { day = wd, previous = (wd - 1) % 7, reason = "rollover" })
end

-- Whether a frame of `game` (Game2) runs the clock: a save and a world
-- standing, not the boot screens.
function GameClock.running(game)
  return type(game) == "table" and game.phase ~= "boot" and type(game.save) == "table"
    and game.world ~= nil and game.world.map ~= nil
end

-- The readings.
function GameClock.minutes(save)
  local st = GameClock.of(save)
  if not st then return nil end
  return math.floor(st.seconds / 60) % 1440
end

function GameClock.hour(save)
  local m = GameClock.minutes(save)
  return m and math.floor(m / 60)
end

function GameClock.minute(save)
  local m = GameClock.minutes(save)
  return m and m % 60
end

function GameClock.weekday(save)
  local st = GameClock.of(save)
  return st and st.day % 7
end

-- The game's day, unwrapped (the cart's daily modules).
function GameClock.day(save)
  local st = GameClock.of(save)
  return st and st.day
end

-- The day the engine's timers read (wCurDay's 0..139).
function GameClock.engineDay(save)
  local st = GameClock.of(save)
  return st and st.day % GameClock.DAY_WRAP
end

-- The clock set to `hour`:`minute` of the same day (Clock.setTime).
function GameClock.setTime(save, hour, minute)
  local st = GameClock.of(save)
  if not st then return false end
  local h = math.floor(tonumber(hour) or 0) % 24
  local m = math.floor(tonumber(minute) or 0) % 60
  if st.pc then
    st.pc.sec = st.pc.sec + (h * 60 + m) * 60 - st.seconds
    syncPc(save, st)
    return true
  end
  st.seconds = (h * 60 + m) * 60
  return true
end

-- Time moved forward to the next `hour`:00 (the bed): later today, or
-- tomorrow when that hour has passed, so a night's sleep rolls the day.
-- Returns the midnights crossed (0 or 1).
function GameClock.advanceTo(save, hour)
  local st = GameClock.of(save)
  if not st then return 0 end
  local target = (math.floor(tonumber(hour) or 0) % 24) * 3600
  local delta = (target - st.seconds) % GameClock.DAY_SECONDS
  if delta == 0 then return 0 end
  local crossed = GameClock.advance(save, delta)
  if not st.pc then st.seconds = target end -- exact, whatever the float sum left
  if crossed > 0 then GameClock.dayChanged(save) end
  return crossed
end

-- The weekday set to `day` (Clock.setWeekday): the day moves forward to the
-- next one on that weekday (0 .. 6 days), never back, so no stamp is ever
-- in the future.
function GameClock.setWeekday(save, day)
  local st = GameClock.of(save)
  if not st then return false end
  local shift = (math.floor(tonumber(day) or 0) - st.day) % 7
  if st.pc then st.pc.day = st.pc.day + shift end
  st.day = st.day + shift
  return true
end

-- The save of the game being played, or nil.
function GameClock.currentSave()
  local mod = GameClock.state.mod
  local game = mod and mod.game
  return game and game.save or nil
end

-- The day the cart's daily modules read: the current save's unwrapped day,
-- or the engine's wCurDay when no game is running (a test, the title).
function GameClock.today()
  local save = GameClock.currentSave()
  if type(save) == "table" then return GameClock.day(save) end
  local ok, BugContest = pcall(require, "src.core.gen2.BugContest")
  return ok and BugContest.now and BugContest.now().day or 0
end

-- The hour a reader with no hour at hand gets (Palettes.clockDaytime()
-- with no argument: the battle's time of day, the Magnet Train): the
-- world's (its driver pin first), else the save's, else the host's.
function GameClock.currentHour()
  local mod = GameClock.state.mod
  local game = mod and mod.game
  local world = game and game.world
  if world and world.hour then
    local ok, h = pcall(world.hour, world)
    if ok and type(h) == "number" then return h end
  end
  local save = game and game.save
  if type(save) == "table" then return GameClock.hour(save) end
  return tonumber(os.date("%H")) or 12
end

-- The host reading BugContest.now gave before: the Bug Contest's stopwatch.
function GameClock.realNow(stamp)
  return orig.now(stamp)
end

-- BugContest.now on the game's clock: the folded day, the game's hour and
-- minute.  With a stamp (a test pinning os.time) or no save, the host's.
function GameClock.now(stamp)
  local save = GameClock.currentSave()
  if stamp ~= nil or type(save) ~= "table" then return orig.now(stamp) end
  local st = GameClock.of(save)
  local s = math.floor(st.seconds)
  return { day = st.day % GameClock.DAY_WRAP, hour = math.floor(s / 3600) % 24,
    minute = math.floor(s / 60) % 60, second = s % 60 }
end

-- The engine's patches.  `engine` (optional, for tests): Clock, BugContest,
-- Game2.
function GameClock.install(engine)
  engine = engine or {}
  local Clock = engine.Clock or require("src.core.gen2.Clock")
  local Contest = engine.BugContest or require("src.core.gen2.BugContest")
  if orig.installed then return false end
  orig.minutes = Patch.original(Clock, "minutes")
  orig.weekday = Patch.original(Clock, "weekday")
  orig.setTime = Patch.original(Clock, "setTime")
  orig.setWeekday = Patch.original(Clock, "setWeekday")
  orig.isSet = Patch.original(Clock, "isSet")
  orig.now = Patch.original(Contest, "now")

  Patch.replace(Clock, "minutes", function(save)
    if type(save) ~= "table" then return orig.minutes(save) end
    return GameClock.minutes(save)
  end)
  Patch.replace(Clock, "hour", function(save)
    return math.floor(Clock.minutes(save) / 60)
  end)
  Patch.replace(Clock, "minute", function(save)
    return Clock.minutes(save) % 60
  end)
  Patch.replace(Clock, "weekday", function(save)
    if type(save) ~= "table" then return orig.weekday(save) end
    return GameClock.weekday(save)
  end)
  -- The old offset is kept moving too, so a PC CLOCK day (PR 4) and a
  -- reader of save.rtc agree with what was set.
  Patch.replace(Clock, "setTime", function(save, hour, minute)
    if type(save) ~= "table" then return false end
    orig.setTime(save, hour, minute)
    return GameClock.setTime(save, hour, minute)
  end)
  Patch.replace(Clock, "setWeekday", function(save, day)
    if type(save) ~= "table" then return false end
    orig.setWeekday(save, day)
    return GameClock.setWeekday(save, day)
  end)
  Patch.replace(Clock, "isSet", function(save)
    return (type(save) == "table" and type(save.gameClock) == "table") or orig.isSet(save)
  end)
  Patch.replace(Contest, "now", GameClock.now)

  -- The contest's stopwatch on real time: its start stamp and every tick.
  local start = Patch.original(Contest, "start")
  Patch.wrap(Contest, "start", function(save, now)
    return start(save, now or GameClock.realNow())
  end)
  local tickTimer = Patch.original(Contest, "tickTimer")
  Patch.wrap(Contest, "tickTimer", function(save, now)
    return tickTimer(save, now or GameClock.realNow())
  end)

  local Game2 = engine.Game2 or require("src.core.Game2")
  local update = Patch.original(Game2, "update")
  Patch.wrap(Game2, "update", function(self, dt, ...)
    if GameClock.running(self) then GameClock.tick(self.save, dt) end
    return update(self, dt, ...)
  end)
  orig.installed = true
  return true
end

function GameClock.apply(mod, Log)
  GameClock.state.mod = mod
  GameClock.install()
  local okO, Options = pcall(require, ROOT .. "Options")
  if okO and type(Options) == "table" then GameClock.state.options = Options end
  local okP, MapPalettes = pcall(require, ROOT .. "MapPalettes")
  if okP and type(MapPalettes) == "table" then MapPalettes.currentHour = GameClock.currentHour end
  if Log then
    Log.say("game clock: a day every %d real minutes by default, on the save (DAY LENGTH: 24 min, 3 h, PC clock)",
      math.floor(GameClock.REAL_DAY / 60))
  end
  return true
end

return GameClock
