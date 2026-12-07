# Plan: the Pokégear's phone card

Written 2026-11-17 from a brainstorm. I asked for four things on the Pokégear's list of numbers: smaller text, because the card looks big and crowded; an icon on a contact who has something waiting (a rematch, an item); where each contact is; and a SELECT page with the contact's sprite, the event, the route and maybe the team. The brainstorm offered three layouts for the list; I chose "two lines with the sprite" (10:22 UTC) and asked for a book with no limit of contacts (10:23 UTC). No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at c3807a9 (gen1recomp v0.4.7, Polished Crystal 3.2.3).

## Where we are

The phone card is Polished's, which is Crystal's: `cart/runtime/ui/Pokegear.lua` (`phoneCard`) lays the ROM's tilemap, four contacts of two rows each (the name, the class under it) and a text box of six tile rows that says "Whom do you want to call?". The cursor, the scroll and the Call / Delete / Cancel menu are the engine's (`Pokegear:updatePhone` in `src/ui/gen2/Pokegear.lua`, with a local `PHONE_ROWS = 4`).

Three facts shape the plan:

- **There is no smaller font.** The game's font is the ROM's, 8x8 tiles. The only other font the engine ships (PlainPixel, for translations) is taller, not smaller. Smaller text means a font of the cart's own, drawn at pixel positions the way `ui/PhoneMenu.lua` draws.
- **The phone book holds 10 numbers; Polished's holds 30.** `Phone.CONTACT_LIST_SIZE` is 10 in the engine (Crystal's value) and the cart never raised it to Polished's `CONTACT_LIST_SIZE EQU 30`. With Mom, Elm and Lyra in it the book is full after a handful of trainers, which is not how Polished plays.
- **Polished 3.2.3 has none of what was asked.** No SELECT on the card, no place, no marks. All of it is the cart's.

Everything the card would show already exists in the game's state:

| What | Where it is |
| --- | --- |
| The contact's map | `Phone.CONTACTS[id].map`, to a landmark name through `mapLandmark` (as `ui/Agenda.lua` does) |
| A rematch waiting | `Phone.isReadyForRematch` (the 24 `ENGINE_*_READY_FOR_REMATCH` flags) |
| An item waiting | the 10 `ENGINE_<NAME>_HAS_<ITEM>` flags; the name carries the item (`ENGINE_BEVERLY_HAS_NUGGET`), `_HAS_ITEM` is "an item" |
| News | `ENGINE_FISH_SWARM` (Ralph), `ENGINE_DUNSPARCE_SWARM` (Anthony), `ENGINE_YANMA_SWARM` (Arnie), `ENGINE_GOLDENROD_DEPT_STORE_SALE_IS_ON` (Todd) |
| The day a call to them always gives a rematch | the engine flag's own name (`ENGINE_JOEY_MONDAY_AFTERNOON`) |
| Battles fought | the script's `wJoeyFightCount` byte, kept in the VM's memory store |
| Class, pic and party | the contact's `class` and `member` into the trainers data |

## What the player gets

- **The same Pokégear**: the strip of cards and the frame stay, as on the AGENDA card.
- **Six contacts in view instead of four.** Each row has the contact's overworld sprite, the name in the game's font, and under it "class - place" in a small font. When both do not fit, the place alone.
- **An icon at the right of the name** when something waits: crossed swords for a rematch, a present for an item, a blue notice for a swarm or the sale.
- **The text box only while calling.** It covers the lower rows during a call, as today, and goes when the call ends.
- **A scrolls and calls as today**: A opens Call / Delete / Cancel, up and down scroll, left and right change card, B leaves.
- **No limit of numbers.** The book has room for every contact there is (Polished has fewer than 40, and stops at 30).

- **SELECT opens the contact's page**: the trainer pic, the name and class, the place, the day a call always gives a rematch, the battles fought, what waits now, and the team. B or SELECT goes back to the list on the same row.
- **Mom, Elm, Bill, Lyra and Buena** get the same page with what applies: the sprite or pic, the role, the place, and one line about what calling does (Mom: the money saved; Bill: the free box space; Buena: the points). No team.

The mock-ups are at the game's resolution. They use Polished's art and a stand-in for the small font (Spleen 5x8); the icons are first drafts.

## Decisions for me

Each has the plan's proposal; say so to change one.

1. **The small font is for the second line only.** Names stay in the game's font. A font of 5x7 pixels reads well on a monitor and badly on a handheld screen, so the one thing the player must read (who it is) stays big.
2. **No limit of numbers** (my call, 10:23 UTC). The book is as long as the contact table, so it never fills and the "phone is full" branch of the scripts never runs. Delete stays for whoever wants a shorter list.
3. **The team is the one last fought, not the next one.** It shows nothing the player has not seen, and needs no copy of each map script's rule for picking the next team. Showing the next team is possible later.
4. **No option to get the old card back.** Unlike the START menu, nothing is lost: same buttons, same calls, more in view. One more option is one more thing to test.
5. **AGENDA gains a "Gifts:" row** next to its "Rematch:" row, from the same flags.
6. **No sorting.** The list keeps the order the numbers were taken in. "Pending first" is easy to add later if a full book asks for it.

## Design

### The font

`cart/runtime/ui/SmallFont.lua`: the glyphs as rows of characters in a Lua table (the way `ui/Agenda.lua` keeps its icon), A-Z, a-z, 0-9, the accents Polished's names use, and `. , : - ! ? ' /`. Five pixels wide, seven high, one pixel between letters. Built into one image at boot; `SmallFont.print(text, x, y, colour)` and `SmallFont.width(text)`. A character it lacks prints as a blank and is logged once. The glyphs are the cart's drawings, made with AI as the README's "Use of AI" section covers. I see the whole sheet before the PR merges.

### The list

The card's body is drawn in pixels over the tile layer: `phoneCard` keeps the strip, the black fill and the frame (one box from tile row 2 to 17, as `agendaCard` does), and a new `PG.drawPhoneList(view)` runs after `screen:render()` in the cart's `drawPanel`, where the map's sprites are drawn today.

- A row is 18 px: the sprite at the left (the contact's overworld sprite facing down, in its map object's palette), the name, the second line, the icon. Six rows in the frame's 112 px.
- `PG.view` builds, for each row in view, `{ id, name, class, place, sprite, marks }`. The marks come from one pure function, `PhoneBook.marks(contact, flags)`, in a new `cart/runtime/PhoneBook.lua` that also answers the place, the rematch day, the item's name and the fight count. `ui/Agenda.lua` moves to it for its rematch row.
- Only numbers in the book are listed. Polished fills the empty slots with "----------"; with a slot for every contact that would be pages of dashes.
- The cursor is the highlighted row. The engine's `updatePhone` is replaced by the cart's: six rows, scroll bounded by the numbers held, SELECT. The submenu and `callContact` stay the engine's.
- While `gear.call` is set, the text box is drawn over the lower rows by the tile layer, and the list under it is not drawn there.

The sprite of a trainer contact is its class's overworld sprite on its own map (the object whose script is the trainer's); of the others, a small table (Mom, Elm, Bill, Lyra, Buena). A contact with neither gets no sprite and the name moves left.

### No limit

`Phone.CONTACT_LIST_SIZE` is set to the number of rows in `Phone.CONTACTS` (the highest index, so a contact a mod registers has its slot too), at boot and again after each fold of the registry (`PhoneNames.wrapSlots` already runs there), before any save is read. Every contact can then be held at once: `Phone.addContact` never answers "full", and the slots the engine reserves for the permanent numbers cost nothing. `Phone.state` already pads a list to the size, so a save with ten slots grows on load. Two things to check while coding: the `phone.contact_list` hook ignores a list that is not `CONTACT_LIST_SIZE` long, so a mod written for ten would be skipped (noted in the mod notes); and the phone's place in the engine's save conversion tools.

### The page

`cart/runtime/ui/PhoneInfo.lua`, drawn in the same frame. Top: the 56x56 pic (the trainer class's battle pic; for a contact with no class, the overworld sprite at double size), the name, the class, the place, "Rematch: Mon day", "Battles: 2". Middle: one line for each thing waiting, with its icon, and a grey line for what the contact can give at all (the item its flag names). Bottom: the party of the last team fought as mini icons with levels.

The team is `class` + `member` advanced by the fight count (JOEY1 with 0, JOEY2 with 1...), capped at the class's last team for that name. Where the count cannot be read, the first team.

### Drivers and tests

- Unit tests without the ROM: `PhoneBook.marks` and the flag-name parsing (day, period, item), the row text and its fallback to the place alone, the scroll rules for 1, 6, 7 and 35 numbers, the small font's widths, the page's rows for a trainer, for Mom and for a contact with nothing waiting. `tests/polished_cart_pokegear_test.lua` keeps its tilemap checks with the new frame.
- `cart/tests/drivers/pokegear.lua` gains: a book of eight numbers with a rematch and an item set, a screenshot of the list, SELECT and a screenshot of the page, a call from row seven.
- Drivers that call from the card by counting DOWN presses move to a `L.gearCall(name)` helper that finds the row by the contact's name, so the six-row scroll breaks none of them.
- No full battery while I am playtesting: unit tests and the pokegear, phone, agenda and announce drivers per PR.

## The PRs

1. **The list.** `SmallFont`, `PhoneBook`, the book with no limit, the six-row list with sprites, places and marks, the cart's `updatePhone`, the text box only on a call, `L.gearCall`, the AGENDA "Gifts:" row.
2. **The page.** SELECT, `PhoneInfo` for trainers and for the five others, the team.

## Risks

- **The small font is the weak point.** If the sheet does not read well at 1x, the fallback is the layout I saw as "no small font": the place alone in the game's font, long places cut. The rest of the plan does not depend on it.
- **Pixels over the tile layer.** The card caches its canvas by a signature of the tilemap; the list drawn over it must not be cached with it, or the cursor would lag. The 3D mode docks the Pokégear as it is; checked in the driver's screenshot.
- **The trainer's overworld sprite and palette** come from map data and may be wrong for a class used with two looks. A wrong sprite is cosmetic; the driver screenshots a book with every contact once.
- **The fight count** lives in the VM's memory store under the ROM's address; if a save converted from elsewhere lacks it, the page shows the first team and "Battles: 0".

## Changes while coding

- **The small font has letters of different widths** (PR 1): i, l and the stops are one or two pixels wide, most letters four, M and W five. Fixed widths of five left gaps that read badly. I saw the sheet and approved it (10:30 UTC).
- **The box starts one tile row lower** (PR 1): rows 3 to 17, not 2 to 17, because the strip's arrow hangs over row 2 and covered the first name. Rows are 17 px instead of 18 so six still fit (104 px).
- **The signal bars moved up** to tile rows 0 and 1, beside the strip, since the box now starts at row 3.
- **The call's and the menu's boxes are drawn again over the list** from the tile layer's canvas, so the pixel rows never cover them.
- **News is a third mark** (a blue "!") next to the swords and the present, for Ralph, Anthony, Arnie and Todd.
- **The mock-up's colours** (my call, 10:43 UTC, after the first zip): the rows on the mock-up's near-white, the picked row pale yellow instead of the interface's orange, the second line grey, a rule between rows, no ▶ (the picked row is enough), the present green. `PhoneList.drawRow` draws one row record, so the AGENDA can use it.
- **The rematch day and the fight count** are read in PR 2, where the page shows them; PR 1 only needs the marks.
- **"Team n of m" instead of a battle count** (PR 2): the fight count says which team was fought last, not how many battles there were, so the page shows that team's place among the trainer's teams, and its icons and levels below.
- **The page's controls** (PR 2): SELECT opens it on the picked row, up and down move to the next number without closing it, B or SELECT close it. The strip's corner says "SELECT: Info" on the list and "B: Back" on the page, in the small font.
- **Numbers that are not trainers have no marks line** (PR 2): Mom, Elm, Bill, Lyra and Buena show their overworld sprite at twice the size and one line on what calling them does (Mom's says whether she keeps your money and how much).
- **The page as the mock-up** (my call, 10:55 UTC, after the first SELECT zip): the pic in a framed square, the class grey under the name, "Rematch: Mon day", a rule above and below the marks, the marks' lines in their mark's colour ("Wants a rematch!" red), "Team" grey before the icons with "Lv21". Six mons drop the label and the "Lv" so they fit.
- **The rematch mark is 11x11 crossed swords** with light blades, gold guards and brown grips (my call, 10:53 UTC: the 7x7 cross read as a plain X; I chose option A of three). The other marks stay 7x7; marks are centred on a 7 px line.
- **All marks are 11x11 and centred on the row's two lines** (my call, 11:00 UTC): the present and the "!" were redrawn at the swords' size.
- **The team row fits six** (I asked to see six; no phone trainer brings more than four in 3.2.3, so the driver makes a stand-in six): up to three mons "Lv21" each, four the bare level, five or six the icons side by side with the levels' range after them ("Lv30-34").
- **"Battles: n" is a real tally** (my call, 11:02 UTC): `save.gleamingPhoneBattles` counts each trainer's battles, won or lost, from the battle's end (`Counters.onEnded`, `PhoneBook.countBattle`), keyed by the trainer (JOEY for JOEY1..5). It is the cart's own and starts at zero; "Team n of m" stays under it.
