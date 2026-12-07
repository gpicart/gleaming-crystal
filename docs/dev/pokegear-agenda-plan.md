# Plan: the Pokégear's AGENDA card

Written 2026-11-17 from a brainstorm. I liked the phone card's new list and asked for the same care on the AGENDA. The brainstorm offered a list like the phone's with a Week page, the list alone, or a board of tiles; I chose **the list with icons and the Week page** (10:34 UTC). No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 4904fd9 (gen1recomp v0.4.7, Polished Crystal 3.2.3). It builds on the phone card's plan (`pokegear-phone-plan.md`) and is coded after that plan's first PR, which brings the small font.

## Where we are

`cart/runtime/ui/Agenda.lua` gathers what is on today and answers rows of plain text, 18 tiles wide; `agendaCard` in `ui/Pokegear.lua` prints them on the tile layer. Two pages, WORLD and YOU, turned with left and right; up and down scroll; A switches ALL and TO DO.

What is wrong with it:

- **Everything weighs the same.** A row is a line of text; the only help is a label in the title colour.
- **Eighteen letters a row.** "Outbreak: Yanma, Route 35" takes two or three rows, lists end in "+2".
- **The day and the clock take rows** of the first page that content could use.
- **It only knows today.** The game has a week (the contest's days, each contact's rematch day, the seven siblings, the ships), and the card says nothing about tomorrow.

Facts that shape the plan:

- **Rows are strings.** Eleven modules add theirs through `Agenda.sources` (Alpha, Wanderer, Heist, Cup, Challenger, Garden, HoneyTree, HouseDayCare, HouseVisitors, CompletionPrizes, RivalsFinale), and TO DO hides a finished row by matching its text against `Agenda.DONE`. A row with an icon, a detail and a state needs a record, not a string.
- **Icons exist.** `ui/DayIcons.lua` draws 8x8 icons on the map card for the outbreak, the weather, the contest, the gym rematches, the missions' facilities, the alpha, the wanderer and the Rockets. The AGENDA uses the same drawings, so the map and the agenda mark a thing the same way.
- **The week is in the scripts.** Polished 3.2.3's weekday checks, read from its source at the v3.2.3 tag: the Bug Contest (Tuesday, Thursday, Saturday); the seven siblings (Monica, Route 40, Monday; Tuscany, Route 29, Tuesday; Wesley, Lake of Rage, Wednesday; Arthur, Route 36, Thursday; Frieda, Route 32, Friday; Santos, Blackthorn, Saturday; Sunny, Route 37, Sunday); Lapras in Union Cave on Friday; the Clefairy at Mt. Moon Square on Monday night; the Underground's sellers and barbers; the Dept. Store's Sunday event on 5F; the rival and Lyra at the Indigo Plateau; the rival in the Dragon's Den; the ships of Olivine and Vermilion; and 23 phone contacts' own day and period, carried in their engine flags' names (`ENGINE_JOEY_MONDAY_AFTERNOON`). The cart adds the Dojo's leaders by weekday and the weekly Cup.

## What the player gets

- **The same Pokégear**: the strip and the frame stay.
- **Three pages, named in the strip's free half**: Today, You and Week, the open one highlighted. Left and right turn them; left on Today goes back to the RADIO as now.
- **A head on Today and You**: the weekday and the clock in the game's font, and under them the period and one more fact in the small font (the Lucky Number on Today, how many rows are still to do on You).
- **Rows like the phone's**, five in view: an icon tile, a title in the game's font, a detail under it in the small font. No row wraps; a detail that does not fit ends in "+2" as now.
- **A state at the right**: a green tick and a greyed row for a thing done today, a count ("4" rematches), or the mission's "2/5" over a progress bar.
- **A cursor.** Up and down move a highlighted row and the list scrolls under it.
- **A on a row that has a place opens the map card on that place.** On a row with none, nothing.
- **SELECT switches ALL and TO DO**, as A does today. TO DO hides the done rows.

- **Week is a strip of the seven days**, today filled, and under each day a dot for each thing on it (four at most). Left and right move the chosen day; left on Monday goes back to You.
- **Under the strip, the chosen day**: its name, "today" / "tomorrow" / "in 2 days", and one line for each thing fixed to that weekday: an 8x8 icon, the name, the place and the period. Seven in view, up and down scroll.
- **Only what the player can already use.** A sibling shows once met; a contact's rematch day once the number is in the book; the Dojo once it is open; the ships after the S.S. Ticket. Nothing on the page spoils a thing not found yet.
- **Today's column shows the fixed things only**; what changes each day (the outbreak, the weather, the alpha) stays on Today, because the game does not know tomorrow's yet.
- **The WEEK section at the end of WORLD goes**: its rows (the Rockets' days left, the Cup, the prizes waiting, the rivals' finale) move to Today or You with their own icons, and the Cup's end day shows on Week.

The mock-ups are at the game's resolution. They use a stand-in for the small font; the icons with no drawing in `DayIcons` are first drafts.

## Decisions for me

Each has the plan's proposal; say so to change one.

1. **The small font is for details only.** Titles stay in the game's font, as on the phone.
2. **A opens the map, SELECT filters.** It moves the filter off the button it has today. The other way round keeps the habit and makes the map one button further.
3. **Week lists every kind of weekly thing the scripts have** (the list under "The week" below), each behind its own "can the player use it" check. Shorter is possible: the contest, the contacts, the siblings, the Dojo and the Cup alone.
4. **Week does not guess the changing things.** No outbreak or weather for other days, even though the cart could compute them: knowing tomorrow's alpha today would change how the game plays.
5. **No option to get the old card back**, as on the phone.
6. **The page names are Today, You and Week** (WORLD becomes Today).

## Design

### Rows

`Agenda.rows(info, page, filter)` answers records instead of strings:

```lua
{ icon = "outbreak", title = "Outbreak", detail = "Yanma - Route 35",
  map = "ROUTE_35",          -- optional: A opens the map here
  done = false,              -- optional: done for today
  count = 4,                 -- optional: shown at the right
  progress = { 2, 5 } }      -- optional: "2/5" and a bar
```

- The built-in rows (the lucky number moves to the head; the contest, the outbreak, the weather as one row a kind, the market, the Dojo, the rematches, the gifts, the gyms left, the missions one row each, the gift, the Day-Care) are built from the same `info` `Agenda.gather` fills today.
- `Agenda.sources` keep their shape, `{ world = {...}, you = {...} }`, with records in place of strings (`week` goes: nothing is left for it). The eleven modules' `agendaRow(s)` functions change with their unit tests. `Agenda.DONE` goes: a row says `done` itself.
- A source that still answers a string gets a plain row (the text before the colon as the title, the rest as the detail, a default icon), so a mod's row is not lost.
- `Agenda.text(row)` gives the old one-line form ("Outbreak: Yanma, Route 35") for the log line the drivers read, so the drivers' checks change little.
- The rematch and gift rows read `PhoneBook` (the phone plan's module) and are not built twice: the phone's PR adds "Gifts:" as a string row, this plan turns it into a record with the others.

### Icons

`cart/runtime/ui/AgendaIcons.lua`: the 8x8 drawings by name, `DayIcons.ART` first and the new ones after it (swords, present, market stall, lucky ball, egg, sprout, honey, dojo, cup, visitor, prize, house, scissors, ship, sibling), each with one of `DayIcons`' four palettes or a grey one. `AgendaIcons.tile(name)` gives the 16x16 tile for a row (a rounded square in the palette's light colour with the icon in it), `AgendaIcons.small(name)` the bare 8x8 for Week. Built into one image at boot. The swords and the present are the phone's marks, drawn once and used by both cards.

### Drawing

As the phone's list: `agendaCard` keeps the strip, the fill and the frame on the tile layer, and `PG.drawAgenda(view)` draws the body in pixels after `screen:render()`. The row (highlight, separator, tile, two lines of text, right mark) is the phone list's row; if the phone's PR keeps that drawing inside its own function, this plan's first PR lifts it into `ui/GearList.lua` for both cards. The page names in the strip are drawn in the small font where the phone card draws its hint.

The cursor and the scroll are the cart's (`gear.agendaCursor`, `gear.agendaScroll`), bounded by the rows of the page; they reset when the page or the filter changes. A on a row with `map` sets the map card's cursor to that map's landmark (`self.mapCursor`, through `mapLandmark` as the day icons find theirs) and switches to the map card; a map with no landmark in the region shown switches the region first, as flying does.

### The week

`cart/runtime/AgendaWeek.lua`, pure: `AgendaWeek.day(weekday, ctx)` answers that weekday's lines `{ icon, title, place, period, map }` from a table written by hand, one entry a thing:

| Thing | Days | Shown when |
| --- | --- | --- |
| Bug Contest, National Park | Tue Thu Sat | always |
| The seven siblings, each on its route | one each | met once (its event) |
| A contact's rematch day and period | from the flag's name | the number is in the book |
| Lapras, Union Cave | Fri | Surf can be used |
| Clefairy, Mt. Moon Square | Mon night | Kanto is open |
| Underground: bargain seller, bitter-herb seller, the two barbers | their days and periods | the Underground entered once |
| Dept. Store 5F event | Sun | Goldenrod visited |
| Rival / Lyra at the Indigo Plateau | Mon Wed / Tue Thu | after the first Champion win |
| Rival in the Dragon's Den | Tue Thu Sat | after the first Champion win |
| Ships, Olivine and Vermilion | their days | the S.S. Ticket held |
| Dojo: its leaders | every day | the Dojo's callback shows any (the walker `Agenda.dojoSprites` already takes a weekday) |
| Cup: "ends" on its last day | one | the Cup is open |

`ctx` carries the save's events, the phone book, the bag and the cart's modules, so each "shown when" is a small function tested alone. The exact events and periods are read from the scripts while coding; a test with the ROM's data walks each entry's map script and fails if the weekday the table names is not the one the script checks, so the table cannot drift from the game.

`ui/AgendaWeekPage` is part of `PG.drawAgenda`: the strip (seven cells of 20 px, two letters a day in the small font, dots), the day's head, the lines of 12 px.

### Drivers and tests

- Unit tests without the ROM: the records for each built-in row and each of the eleven sources, TO DO on `done`, the string fallback, `Agenda.text`, the cursor and scroll bounds for 0, 5, 6 and 20 rows, the head's second line, `AgendaWeek.day` for each weekday with everything open and with nothing open, the dots' cap, the day names and "in N days".
- With the ROM's data: the week table against the scripts, and the icons' names against the rows that use them.
- `cart/tests/drivers/agenda.lua`: screenshots of the three pages, the cursor to a row with a place, A, and the map card's cursor on that landmark; SELECT and the done rows gone; Week on another day.
- The twelve other drivers that read the card (alpha, wanderer, heist, cup, challenger, garden, housedaycare, visitors, finale, prizes, weather, missions) keep reading the log line, now from `Agenda.text`; those that press A or count pages move to a `L.agendaPage(name)` helper.
- No full battery while I am playtesting: unit tests and those thirteen drivers per PR.

## The PRs

1. **The list.** Records in `Agenda.rows` and the eleven sources, `AgendaIcons`, the head, the pixel rows with the cursor, Today and You, SELECT for the filter, A to the map, the WEEK section's rows moved, the drivers.
2. **The week.** `AgendaWeek` and its table, the third page, the test against the scripts.

Both after the phone plan's PR 1 is merged (it brings `SmallFont` and `PhoneBook`).

## Risks

- **The week table is hand work**, about forty entries with the contacts. The test against the scripts covers the days; the "shown when" checks are judgement, and one set too early spoils a thing, one set too late hides it. My playtest is the check.
- **Thirteen drivers read this card.** `Agenda.text` keeps their log checks, but any that counts rows or pages breaks and is fixed in PR 1; that is driver work, not game risk.
- **Five rows in view instead of fourteen lines.** You can hold twelve rows late in the game (missions, rematches, gifts, gyms, the house). TO DO and the cursor are the answer; if it still feels long, the fallback is rows of 12 px on You, as Week's.
- **The page names in the strip use the small font on black**, the only place it is not on white. If it reads badly, the names go in the head's second line.
- **A to the map** crosses two cards' state. If the region switch misbehaves, the fallback is A only for places in the region shown.

## Changes while coding

PR 1 (the list):

- **The row drawing is not lifted into `ui/GearList.lua`.** The phone's PR 2 was rewriting `ui/PhoneList.lua` at the same time, so the AGENDA's body is `ui/AgendaList.lua`, which takes the phone list's geometry and colours (`PhoneList.X`, `W`, `ROW_H`, `TEXT_X`, `COLOURS`) and its marks (the swords and the present, through `ui/AgendaIcons.lua`), and draws its own rows. Merging the two into one module can come later, when neither card is moving.
- **The look follows the phone list's final colours** (my ask on the phone thread): near-white rows, the picked row pale yellow, grey details, a rule between rows, no ▶. The weekday and the progress bars take the interface's colour; the open page's name sits on it in the strip.
- **A opens the map only for a place the map card can show now** (the player's region, inside its limits): the risk the plan named. A row whose place is in another region does nothing and logs why.
- **The sources answer `today` and `you`**; `world` and `week` are still read as `today`, so a mod's rows keep showing. The WEEK rows went where the plan said: the Rockets and the Cup to Today, Elm's prize and the summit to You.
- **TO DO shows "To do" under the page names** in the strip, the only place left free; the head's second line keeps its fact.
- **`Missions.agenda` became `Missions.agendaList`**, a record a mission; the rows read "Trainers: Today's mission 2/5" in the log.
- **The challenger's streak** is in its row's detail ("Done - 2 defenses") instead of a second row.

PR 2 (the week):

- **Six lines in view, of 12 px**, not seven: under the strip (cells of 20 px with their dots) and the day's head, six fit the box. Up and down scroll the rest.
- **Short titles and places where the game font leaves no room**: the titles are in the game font (8 px a letter), so a few entries carry their own short place ("Nat. Park" beside "Bug Contest", "Goldenrod" beside "Dept. Store", "Underground" for the four Underground entries) and shorter titles ("Sale" for the bargain seller, "Herbs", "Barber" for both barbers: they never share a day). A unit test lays out every entry with its place and period and fails if one is cut.
- **The Dojo and the Cup carry a note in place of the place**: "Dojo" with the leaders' names (any period of that weekday), "Weekly Cup" with "Last day" on Saturday, the Cup's last day.
- **Contacts come from the numbers held**: the phone book's numbers whose engine flags name a day (`ENGINE_<WHO>_<DAY>_<PERIOD>`), with the phone icon, their route and the period.
- **Week has no filter**: SELECT does nothing there and "To do" is not shown under the page names.
- **The swords are drawn for the AGENDA**: the phone's rematch mark grew to 11x11 on the phone thread, too big for the 8x8 cells, so `ui/AgendaIcons.lua` draws its own swords; the present is still the phone's.

