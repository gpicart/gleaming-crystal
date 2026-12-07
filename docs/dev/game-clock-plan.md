# Plan: a clock of the game's own

Written 2026-11-26. I asked what it would cost to make the day and night cycle depend on the game instead of on the PC's clock, with the speed-up not changing it. The answer was an estimate with three decisions and an optional PR; I said yes to everything recommended and asked for the optional PR too. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

Four PRs. The plan is written on `main` at eb9c774, engine v0.4.7, voxel mod v1.0.19.

## What was checked before planning

**The hour and the weekday** come from `src/core/gen2/Clock.lua`: the host clock (`os.date`) plus an offset kept in the save (`save.rtc.startMinute`, `startDay`). `Clock.setTime` only moves the offset; the bed (`cart/runtime/Bed.lua`) does exactly that, and `Boot.lua` seeds it from the PC's hour on a new game. The two host reads are locals inside the module, so the cart cannot wrap them; it replaces the public functions instead (`minutes`, `hour`, `minute`, `weekday`, `setTime`, `setWeekday`, six in all).

**The day number** comes from somewhere else: `BugContest.now()` reads the PC's date directly, without the offset, and folds it to 0..139 (`DAY_WRAP`). The engine's daily reset (`Apricorns.checkDailyResetTimer`), Buena, Pokérus and the Lucky Number read it; so do the cart's Garden, HouseVisitors, DailyObjects, DailyWeather, Outbreaks, Grottoes, Missions, UndergroundMarket, MysteryGift, LuckyNumber and the Agenda. That is why the bed changes the hour today and never the day.

**Stopwatches** use real minutes: the Bug Contest's 20 minutes (`BugContest.now` again, through `elapsedSince`) and the Pokégear's random calls (`Phone.lua`'s own `os.date` read; delays 10/5/3/2 minutes since #611).

**The speed-up** scales only the logic clock (`Game:update`, `FixedStep:update(dt, speed)`); `dt` itself is real time. Nothing above moves with it today.

**The world's period** (`world.tod`) is re-read once a second by `World:pollTimeOfDay`, which re-bakes the map images when the period changes. Object hour windows (`Objects.patchClock`) and wild tables follow it. So a period that changes while I stand on a map already works; it only pops instead of fading.

**The 3D mod** already follows the game's hour: its DAYTIME row on SYNC reads `world:hour()` and `world:minute()` and moves the sun and moon continuously. Nothing to add there. Its other values (DAY, NIGHT, DUSK, DAWN, CYCLE) pin the look only and never touch `world.tod` on Gen 2.

**Real-time stamps** (`save.savedAt`, autosave and snapshot labels, Nuzlocke) are labels of when I played. They stay on the PC's clock.

**Readers counted**: about 9 in the engine and 16 in the cart.

## The decisions

1. **A day lasts 72 real minutes**: one game hour every 3 minutes. The clock lives in the save as a day number that never wraps and a minute of the day.
2. **It advances on real time while a save is running**, in the overworld, menus and battles alike, and not on the title screen or with the game closed. It is fed with the frame's real `dt`, so the speed-up does not change it. A single frame adds at most a quarter of a second, so a hitch or a paused window cannot jump the hour.
3. **Stopwatches stay in real minutes**: the phone's call delays and the Bug Contest's timer. Scaled, the phone would ring every ten seconds and the contest would last one minute.
4. **Sleeping moves time forward** to the next start of the chosen period, and crossing midnight is a new day: Kurt, trees, the garden, visitors and the rest renew. Sleeping twice repeats the dailies; I accept that.
5. **The clock runs in menus and battles** (decision 2); only the title screen stops it.
6. **Mom's weekday and daylight-saving questions go away.** The opening's hour card stays: it sets the starting hour. A new game starts on a Monday.
7. **My current save keeps its place**: a save without the new clock takes the hour and the day it reads today, once, on load. No other compatibility.
8. **The engine sees the folded day** (0..139, what its timers expect); the cart's own modules read the unwrapped day, because at 72 minutes a day the fold comes around in 168 hours of play and `today > plot.day` (Garden) would break there.
9. **Period changes fade** in 2D: a short fade of the map's colours instead of the pop. In 3D the mod's SYNC light already moves by itself.
10. **An option, DAY LENGTH**: 24 MIN, 72 MIN (default), 3 H, and PC CLOCK, which is today's behaviour. Changing it keeps the hour and the day where they are.
11. **Real-time stamps stay real** (saves, autosave, snapshots, Nuzlocke).

## The PRs

**PR 1: the clock.** `cart/runtime/GameClock.lua`: the state in the save, the tick from the frame's real `dt` (a wrap of the engine's update, capped per frame), `Patch.replace` of `Clock`'s six functions and of `BugContest.now`, a real-time source kept for the Bug Contest's timer, the one-time seed for an old save (decision 7), and `World.clockHour` / `clockDay` / `POKEPORT_GOLD_HOUR` still winning for drivers. Unit tests: the hour advances by `dt` and not by logic speed; the cap; midnight rolls the day and the weekday; the engine's daily reset fires once per game day; the contest still lasts 20 real minutes; the phone's delays are untouched. Driver: New Bark across a period change and a midnight.

**PR 2: every reader.** One pass over the 25 readers, each marked calendar or stopwatch in `docs/dev/cart-seams.md`. The cart's daily modules move to the unwrapped day (decision 8). The bed moves forward and rolls the day (decision 4). The opening loses Mom's two questions and `Boot.lua` stops seeding from the PC (decision 6). The Agenda's "today" and week follow the game's days. Driver updates wherever a driver pinned the PC's hour.

**PR 3: period changes in view.** The 2D fade (decision 9), and a check, with shots, of what a period change does while standing still: hour-window NPCs appearing and leaving, the Pokégear home's sky, the 3D light on SYNC. Pictures to me before coding the fade.

**PR 4: the option.** DAY LENGTH in the cart's options (decision 10), with PC CLOCK re-anchoring the day number so it keeps counting up. Unit tests for each value and for switching.

## Risks

- **Economy**: everything daily yields about 20 times more per hour played. Accepted; if a reward turns out too generous it is retuned on its own.
- **Weekly content** rotates in hours: Bug Contest days, the weekday siblings, the Lucky Number.
- **The engine's own readers** may be missed by the replace if one captured a function before the cart loaded; PR 1's tests read through the engine's entry points, not the cart's, to catch that.

## Changes while coding

- **PR 1**: the weekday is the day number mod 7 (no separate offset), so the engine's folded day (`day % 140`) and `Clock.weekday` always agree. `Clock.setWeekday` therefore moves the day forward to the next day on that weekday (0 to 6 days), never back, so no daily stamp ends up in the future. An old save is seeded on the host's day number moved forward the same way. `Clock.setTime` and `setWeekday` still move the old `save.rtc` offset too, for PR 4's PC CLOCK. `Clock.isSet` is replaced as well (a save with the clock counts as set), seven functions in all.
- **PR 2**: the opening's hour card starts at InitClock's 10:00, not the PC's hour. Mom's questions are taken out of the cached script by a module of their own (`MomClockQuestions.lua`), which also trims her two lines; the Running Shoes question stays. The engine's weekday wheel (`InitClock` day mode) is left in place, unreached. The phone bar's AM/PM icon (a side fix found while planning) ships here: a sun before an AM time, a moon before a PM one, 7 pixels wide, 5 when the gap is narrow ("12:59" beside "Wed"). The `dst.lua` driver now checks that Mom asks no clock question.
- **PR 4**: DAY LENGTH lives on the Modes page (after REMATCH; it changes the economy, so not a comfort) and cycles 72 MIN, 3 H, 24 MIN, PC CLOCK. PC CLOCK takes the PC's hour on entry (that is what the option means) and keeps the day; the bed still works there through an offset over the PC's time.
- **PR 3**: I picked the slow dusk over a 1-second fade: the map's colours move to the next period's over the last 30 game minutes before it (90 real seconds at 72 MIN), in 8 steps, instead of a short fade at the hour. Only the map's BG colours blend; people and objects change at the hour, as before. Pinned interiors and dark caves do not blend. Shipped after PR 4 (the option was ready first).
