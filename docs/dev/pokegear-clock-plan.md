# Plan: the Pokégear's clock card

Written 2026-11-17 from a brainstorm. The clock is the last card of the Pokégear that still looks as Crystal drew it. The brainstorm offered three designs (a home card with a sky and counts, the same without counts, a 24-hour dial); I chose **the home card** (11:12 UTC). No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 3afa265 (gen1recomp v0.4.7, Polished Crystal 3.2.3). It builds on `pokegear-phone-plan.md`, `pokegear-agenda-plan.md` and `pokegear-map-radio-plan.md`: the small font, the pixel-drawn card bodies and the counts it shows exist.

## Where we are

The card is `clockCard` in `cart/runtime/ui/Pokegear.lua`, laid out as Polished's ROM does it, which is Crystal's: the weekday, the period and the clock in a grey box, "Switch▶" at the top and a text box of six tile rows that says "Press any button to exit."

What is wrong with it:

- **It says nothing the game does not say elsewhere.** The day and the clock are on the START menu's bar; the weekday, the clock and the period are the AGENDA's head.
- **Half of it is a text box with one fixed sentence.**
- **It is the card the Pokégear opens on**, so the first thing the player sees of the gear is its emptiest card.

Facts that shape the plan:

- **Polished has four periods**: morning 5 to 9, day 9 to 17, evening 17 to 21, night 21 to 5 (`MapPalettes.HOURS`). Encounters, evolutions, the Bug Contest's prize and the alphas depend on them, and nothing in the game says when the period changes.
- **The daily reset happens when the day changes**, at midnight (the engine restarts `wDailyResetTimer` when the day's number moves; `Daily.lua` clears Polished's flags then): the rematches, the phone's items, the swarms, the daily flags. So "a new day in" is a true countdown.
- **The counts exist already**: what waits on the phone (`PhoneBook.marks`), what is left to do on the AGENDA's You page (`Agenda.head`'s number), today's marks in the region (`DayIcons.collect`, the map's "Today" panel).
- **A, B, START and SELECT leave the card**; left and right change card. That stays.

## What the player gets

- **The same Pokégear**: the strip and the frame of the other cards. The weekday is in the strip's free half, where the map has its region and the AGENDA its pages. "Switch▶" and the text box go.
- **A sky that follows the period**: pink in the morning, blue by day, orange in the evening, dark with stars at night. The sun crosses it from 5:00 to 21:00 and the moon the rest of the night.
- **A bar of the day under the sky**: 24 hours with the four periods in their colours, and the hours they change at. The sun stands over its hour, so the sky is the bar's pointer.
- **Now**: the period's name, the clock in large digits, and at the right how long until the next period ("Evening in 7h 00m") and until the new day ("New day in 14h 00m").
- **Three counts, each with its card's icon from the strip**: calls (contacts with a rematch, an item or news waiting), to do (rows left on the AGENDA's You page), today (today's marks on the map of this region). Numbers only; what they are stays on their cards. A count of nothing is a grey dash.
- The 24-hour option is respected: "22:30" with no AM or PM, and the bar's hours as 5, 9, 17, 21.

The mock-ups are at the game's resolution with the cart's small font. The sky's drawing is a first draft.

## Decisions for me

Each has the plan's proposal; say so to change one.

1. **The counts are not a menu.** No cursor on them: left and right already reach every card in one to three presses, and a cursor would take A away from leaving the card.
2. **A count shows only for a card the player owns** (the phone and the map come with their cards; the AGENDA with the gear). The others' places stay empty.
3. **The sky shows the period, not the weather.** The weather is by route and the map says it; rain on this card would read as "it rains everywhere".
4. **"New day in" stays on the card.** It is when rematches, phone gifts, swarms, weather and missions turn over.
5. **No option to get the old card back**, as on the other cards.
6. **One PR.** The card is small and has no input of its own.

## Design

- `ui/GearHome.lua`, pure but for its draw:
  - `GearHome.period(hour)` answers the period and the hour the next one starts, from `MapPalettes.HOURS` (never its own table).
  - `GearHome.view(clock, counts)` answers `{ weekday, period, time, half, next = { name, text }, newDay, x, body = "sun" | "moon", y, bar = { { from, to, period } }, ticks, counts = { { card, n, label } } }`. `x` is the minute of the day on the bar's 144 px (6 px an hour); `y` is the arc's height (the sun's from 5:00 to 21:00, the moon's from 21:00 to 5:00).
  - `GearHome.draw(view)` paints the body in pixels after `screen:render()`, as the phone and the AGENDA paint theirs: the sky's two bands with a dithered seam, the stars and the hills from fixed tables (no random), the body, the bar, the texts, the counts.
- **The large digits** are the game's own digits drawn at twice their size in pixel space, the way `ui/PhoneMenu.lua` draws its text. If they read badly in the game, a table of ten 16-px digits of the cart's replaces them; the look in the mock-up is the target.
- **The counts' icons** are the strip's own 16x16 tiles (the phone's, the AGENDA's, the map's), so no new art.
- `clockCard` lays the frame at tile rows 3 to 17 as the phone's and the AGENDA's cards do, and nothing else on the tile layer. `PG.view` fills `view.home` when the card is the clock: the clock's parts as today, and the counts through three `state` functions so each is the other card's own number:
  - calls: the contacts of `PG.phoneNumbers` with any of `PhoneBook.marks`;
  - to do: the rows not done of `Agenda.rows(info, "you", "all")`, the number the You page's head shows;
  - today: the marks of `DayIcons.forGear` in the region, the number the map's "Today" panel shows.
- **Cost.** The counts are gathered once when the card opens and when the day or the period changes while it is open, not every frame; the clock's part is cheap and follows the minute.
- **Texts** are the cart's, in `ui/GearHome.lua`'s table ("Morning", "Day", "Evening", "Night", "%s in %dh %02dm", "New day in", "calls", "to do", "today"), with the weekday from the ROM's names as today.
- `_PokegearPressButtonText` and "Switch▶" are no longer drawn on this card; the other cards' use of them is not touched.

### Drivers and tests

- Unit tests without the ROM: `GearHome.period` at every edge (4:59, 5:00, 8:59, 9:00, 16:59, 17:00, 20:59, 21:00, 23:59, 0:00); the countdowns (a night before and after midnight both count to 5:00; the new day from 0:00 is 24h 00m, from 23:59 is 0h 01m); the body and its x for each hour; the 12 and 24-hour texts; the counts' rows with a card missing and with zero.
- The counts against their cards: a test that builds one state and asserts the home's three numbers equal the phone list's marked rows, the You head's number and the "Today" panel's rows.
- `cart/tests/drivers/pokegear.lua`: the card logs one line ("home: Tuesday 10:00 AM Day, Evening in 7h 00m, calls 0, to do 2, today 3") that the driver reads in place of the box's text, the screenshot stays, and A still leaves.
- No full battery while I am playtesting: the unit tests and the `pokegear`, `agenda` and `mapmarks` drivers.

## The PR

1. **The home card.** `ui/GearHome.lua`, `clockCard` and `PG.view`, the three counts, the tests and the driver.

## Changes while coding

- **The large digits are the game's own at twice their size.** They read well in the game (the driver's screenshots), so no table of the cart's digits.
- **"Today" counts the map's day icons in the region** (`DayIcons.forGear` through `state.dayIcons`), the number the map card shows; the map's "Today" panel (`pokegear-map-radio-plan.md`, PR 3) reads the same source.
- **The counts are gathered again when the region changes too**, not only the day or the period (the key is weekday, period and region).
- **The driver pins the screen's own clock** (`Pokegear:clockParts` reads `gear.clock`) for a night and an evening screenshot besides the drivers' fixed Tuesday 10:00.
