-- The game's own clock (docs/dev/game-clock-plan.md, PR 1), without LOVE:
-- cart/runtime/GameClock.lua, read through the engine's entry points
-- (Clock, BugContest, Apricorns, World:hour, Game2.update), not the cart's.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Clock = require("src.core.gen2.Clock")
local BugContest = require("src.core.gen2.BugContest")
local Apricorns = require("src.core.gen2.Apricorns")
local Game2 = require("src.core.Game2")
local World = require("src.world.gen2.World")
local GameClock = require("cart.runtime.GameClock")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- What the engine read before the replace, for the seed's check.
local hostNow = BugContest.now()

local mod = { game = nil }
GameClock.state.mod = mod
check(GameClock.install(), "installed")
check(not GameClock.install(), "installed once")

-- A new game: day 1, a Monday, at the hour given.
local save = { gameClock = GameClock.new(10, 0) }
mod.game = { save = save }
eq(Clock.hour(save), 10, "Clock.hour reads the game's clock")
eq(Clock.minute(save), 0, "and the minute")
eq(Clock.weekday(save), 1, "a new game starts on a Monday")
check(Clock.isSet(save), "a save with the clock is set")

-- The tick: real dt, 20 game seconds a real second at 72 minutes a day.
eq(GameClock.rate(), 20, "72 real minutes a day: 20x")
for _ = 1, 180 * 60 do GameClock.tick(save, 1 / 60) end -- 3 real minutes
eq(Clock.hour(save), 11, "3 real minutes: one game hour")
eq(Clock.minute(save), 0, "on the hour")

-- The cap: a 10-second hitch adds a quarter of a second.
local before = save.gameClock.seconds
GameClock.tick(save, 10)
eq(save.gameClock.seconds - before, GameClock.MAX_STEP * 20, "a hitch adds at most MAX_STEP")

-- Game2.update: the speed-up does not change it, and the boot screens stop it.
local function fakeGame(phase, speed)
  return setmetatable({ phase = phase, save = save, world = { map = {} },
    logicSpeed = function() return speed end }, { __index = Game2 })
end
local FixedStep = require("src.core.FixedStep")
local fsUpdate = FixedStep.update
FixedStep.update = function() end -- the logic itself is not under test
before = save.gameClock.seconds
local g = fakeGame("play", 4)
g.audioAccum = 0
pcall(Game2.update, g, 1 / 60)
local fast = save.gameClock.seconds - before
check(math.abs(fast - 20 / 60) < 1e-9, "one frame at 4x speed adds one real frame's time (" .. fast .. ")")
before = save.gameClock.seconds
pcall(Game2.update, fakeGame("boot", 1), 1 / 60)
eq(save.gameClock.seconds, before, "the boot screens (title, main menu) stop it")
local noWorld = fakeGame("play", 1)
noWorld.world = nil
pcall(Game2.update, noWorld, 1 / 60)
eq(save.gameClock.seconds, before, "no world, no tick")
FixedStep.update = fsUpdate

-- Midnight rolls the day and the weekday.
Clock.setTime(save, 23, 59)
eq(Clock.hour(save), 23, "setTime moves the hour")
local crossed = 0
for _ = 1, 60 * 4 do crossed = crossed + GameClock.tick(save, 1 / 60) end -- 4 s = 80 game s
eq(crossed, 1, "midnight crossed once")
eq(Clock.hour(save), 0, "past midnight")
eq(Clock.weekday(save), 2, "Tuesday now")
eq(GameClock.day(save), 2, "day 2")
eq(BugContest.now().day, 2, "the engine's wCurDay follows")
eq(BugContest.weekday(), Clock.weekday(save), "BugContest's weekday and Clock's agree")

-- The engine's daily reset fires once per game day.
save.dailyReset = nil
local resets = 0
local realReset = Apricorns.dailyReset
Apricorns.dailyReset = function() resets = resets + 1 end -- the flags are not under test
Apricorns.checkDailyResetTimer(save, nil)
check(not Apricorns.checkDailyResetTimer(save, nil), "same day: no reset")
GameClock.advance(save, 12 * 3600)
check(not Apricorns.checkDailyResetTimer(save, nil), "still the same day: no reset")
GameClock.advance(save, 12 * 3600)
check(Apricorns.checkDailyResetTimer(save, nil), "next game day: the reset")
check(not Apricorns.checkDailyResetTimer(save, nil), "and only once")
eq(resets, 1, "one reset in all")
Apricorns.dailyReset = realReset

-- The folded day keeps counting the weekday past the wrap.
save.gameClock.day = 139
eq(BugContest.now().day, 139, "the last folded day")
save.gameClock.day = 140
eq(BugContest.now().day, 0, "folds to 0")
eq(BugContest.weekday(), Clock.weekday(save), "and the weekday still agrees")
eq(GameClock.day(save), 140, "the cart's day does not wrap")

-- setWeekday moves forward to that weekday, never back.
save.gameClock.day = 10 -- a Wednesday
Clock.setWeekday(save, 1)
eq(Clock.weekday(save), 1, "set to Monday")
eq(save.gameClock.day, 15, "the next Monday, five days on")
Clock.setWeekday(save, 1)
eq(save.gameClock.day, 15, "already Monday: no move")

-- The Bug Contest's 20 minutes are real minutes, however fast the game day.
local cs = { bugContest = {} }
mod.game = { save = cs }
cs.gameClock = GameClock.new(12, 0)
local st = BugContest.start(cs)
check(st and st.active, "the contest started")
local startStamp = st.startTime
local realStart = GameClock.realNow()
eq(startStamp.minute, realStart.minute, "the contest's stamp is the host's minute")
GameClock.advance(cs, 6 * 3600) -- six game hours pass at once
check(not BugContest.tickTimer(cs), "game hours do not end the contest")

-- The phone's random calls keep their own host reading.
local phoneSrc = io.open(".upstream/src/core/gen2/Phone.lua"):read("*a")
check(phoneSrc:find('os.date%("%%H"%)') ~= nil, "the phone reads the host's hour itself (untouched)")

-- A save from before the clock: seeded once from what the PC's clock read.
local old = { rtc = { startMinute = 0, startDay = 0 } }
local hostMinutes = Clock.hostMinutes()
local seeded = GameClock.of(old)
check(seeded ~= nil, "seeded")
check(math.abs(math.floor(seeded.seconds / 60) - hostMinutes) <= 1, "the minute it read on the PC")
eq(seeded.day % 7, Clock.hostWeekday(), "the weekday it read on the PC")
check(seeded.day >= hostNow.day and seeded.day < hostNow.day + 7, "the host's day, moved to that weekday")
local again = GameClock.of(old)
check(again == seeded, "only once")

-- The drivers' pin still wins over the clock.
local w = setmetatable({ clockHour = 7, game = { save = save } }, { __index = World })
eq(w:hour(), 7, "World.clockHour wins")
w.clockHour = nil
eq(w:hour(), Clock.hour(save), "unpinned, World:hour is the game's clock")

-- No save: the host's, as before.
eq(Clock.minutes(nil), Clock.hostMinutes(), "no save reads the host")
mod.game = nil
check(BugContest.now().day == hostNow.day or BugContest.now().day == (hostNow.day + 1) % 140,
  "no game: BugContest.now is the host's")

-- PR 2: the bed moves forward, and past midnight it is a new day.
local bed = { gameClock = GameClock.new(12, 0) }
bed.gameClock.day = 20
eq(GameClock.advanceTo(bed, 21), 0, "noon to night: the same day")
eq(Clock.hour(bed), 21, "21:00")
eq(GameClock.advanceTo(bed, 6), 1, "night to morning: past midnight")
eq(Clock.hour(bed), 6, "6:00")
eq(GameClock.day(bed), 21, "the next day")
eq(bed.gameClock.seconds, 6 * 3600, "on the hour exactly")
eq(GameClock.advanceTo(bed, 6), 0, "already 6:00: nothing moves")
eq(GameClock.day(bed), 21, "still the same day")

-- PR 2: the cart's daily modules read the unwrapped day.
mod.game = { save = { gameClock = { day = 300, seconds = 0 } } }
eq(GameClock.today(), 300, "today: the save's unwrapped day")
eq(require("cart.runtime.DailyObjects").today(), 300, "DailyObjects.today")
eq(require("cart.runtime.Missions").today(), 300, "Missions.today")
mod.game = nil

-- PR 2: a palette read with no hour is the game's, not the PC's.
local MapPalettes = require("cart.runtime.MapPalettes")
MapPalettes.currentHour = GameClock.currentHour
mod.game = { save = { gameClock = GameClock.new(22, 0) } }
eq(MapPalettes.clockDaytime(), "NITE", "no hour: the game's 22:00")
mod.game.save.gameClock = GameClock.new(10, 0)
eq(MapPalettes.clockDaytime(), "DAY", "no hour: the game's 10:00")
mod.game = nil

-- PR 2: Mom's weekday and DST questions out (the shape of Polished's
-- PlayersHouse1F script as the cache holds it).
local Mom = require("cart.runtime.MomClockQuestions")
local scripts = {
  ["2a:40c7"] = {
    { op = "opentext" }, { op = "writetext", text = "2a:41f4" }, { op = "promptbutton" },
    { op = "givespecialitem" }, { op = "setflag" }, { op = "setflag" }, { op = "addcellnum" },
    { op = "setscene" }, { op = "setevent" }, { op = "clearevent" },
    { op = "writetext", text = "2a:426f" }, { op = "promptbutton" },
    { op = "special", special = "Special_SetDayOfWeek" },
    { op = "writetext", text = "2a:42bf" }, { op = "yesorno" }, { op = "iffalsefwd" },
    { op = "special", special = "Special_InitialSetDSTFlag" }, { op = "yesorno" }, { op = "iffalse" },
    { op = "sjumpfwd", target = "2a:40f8" },
  },
  ["2a:40f8"] = { { op = "writetext", text = "2a:42d6" }, { op = "yesorno" } },
}
local texts = {
  ["2a:426f"] = "Pok\195\169mon Gear, or\njust Pok\195\169gear.\fIt's essential if\nyou want to be a\ngood trainer."
    .. "\fOh, the day of the\nweek isn't set.\fYou mustn't forget\nthat!{DONE}",
  ["2a:42bf"] = "Is it Daylight\nSaving Time now?{DONE}",
  ["2a:42d6"] = "Come home to\nadjust your clock\ffor Daylight\nSaving Time.\fBy the way, do you\nknow how to use"
    .. "\fyour new Running\nShoes?{DONE}",
}
local rows, lines = Mom.apply(scripts, texts)
eq(rows, 7, "the weekday special to the jump: seven rows out")
local main = scripts["2a:40c7"]
eq(main[#main].op, "sjumpfwd", "the jump to the Running Shoes stays")
eq(main[#main - 1].op, "promptbutton", "right after the Pokegear's lines")
eq(#main, 13, "the gift, the flags, the number and the scene stay")
eq(texts["2a:426f"],
  "Pok\195\169mon Gear, or\njust Pok\195\169gear.\fIt's essential if\nyou want to be a\ngood trainer.{DONE}",
  "no weekday sentence")
eq(texts["2a:42d6"], "By the way, do you\nknow how to use\fyour new Running\nShoes?{DONE}", "the shoes question alone")
eq(texts["2a:42bf"], "Is it Daylight\nSaving Time now?{DONE}", "the unreached DST question untouched")
eq(lines, 2, "two lines changed")
rows, lines = Mom.apply(scripts, texts)
check(rows == 0 and lines == 0, "a second run changes nothing")

-- PR 4: DAY LENGTH.
local Options = require("cart.runtime.Options")
GameClock.state.options = Options
local opt = { gameClock = GameClock.new(8, 0) }
opt.gameClock.day = 50
eq(Options.get(opt, "dayLength"), 72, "DAY LENGTH: 72 minutes by default")
eq(GameClock.rate(opt), 20, "72 MIN: 20x")
Options.set(opt, "dayLength", 24)
eq(GameClock.rate(opt), 60, "24 MIN: 60x")
eq(Clock.hour(opt), 8, "switching keeps the hour")
eq(GameClock.day(opt), 50, "and the day")
GameClock.tick(opt, 0.25)
eq(opt.gameClock.seconds, 8 * 3600 + 15, "a quarter second at 60x: 15 game seconds")
Options.set(opt, "dayLength", 180)
eq(GameClock.rate(opt), 8, "3 H: 8x")

-- PC CLOCK: the PC's hour, the day counting on from where it was.
local realHost = GameClock.host
local hostDay, hostSec = 20000, 15 * 3600
GameClock.host = function() return hostDay, hostSec end
Options.set(opt, "dayLength", "pc")
eq(Clock.hour(opt), 15, "PC CLOCK: the PC's hour")
eq(GameClock.day(opt), 50, "the day where it was")
hostSec = 15 * 3600 + 600
eq(Clock.minute(opt), 10, "it follows the PC")
GameClock.tick(opt, 0.25)
eq(Clock.minute(opt), 10, "the tick adds nothing of its own")
hostDay, hostSec = 20001, 60
local crossedPc = GameClock.tick(opt, 1 / 60)
eq(GameClock.day(opt), 51, "the PC's midnight is the game's")
eq(crossedPc, 1, "and the tick reports it")
eq(BugContest.now().day ~= nil, true, "wCurDay still reads")
eq(GameClock.advanceTo(opt, 21), 0, "the bed on the PC's clock: tonight")
eq(Clock.hour(opt), 21, "21:00")
hostSec = 120
eq(Clock.hour(opt), 21, "the bed's offset holds as the PC moves")
eq(GameClock.advanceTo(opt, 6), 1, "the morning after: a new day")
eq(GameClock.day(opt), 52, "day 52")
Clock.setTime(opt, 12, 0)
eq(Clock.hour(opt), 12, "setTime on the PC's clock")
eq(GameClock.day(opt), 52, "the same day")
-- Back to the game's clock: everything stays where it is.
Options.set(opt, "dayLength", 72)
eq(Clock.hour(opt), 12, "back to 72 MIN: the hour stays")
eq(GameClock.day(opt), 52, "the day stays")
check(opt.gameClock.pc == nil, "the PC's offsets dropped")
hostSec = 5 * 3600
eq(Clock.hour(opt), 12, "and the PC no longer moves it")
GameClock.host = realHost
GameClock.state.options = nil

print(("polished cart gameclock: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
