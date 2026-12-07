# Plan: the trainer card, redesigned

Written 2026-11-17 from a brainstorm, one of the UI brainstorms opened in parallel after the party menu, the summary and Bill's PC were redrawn. The brainstorm offered four tabs in the summary's bar (A), one long scrolling page (B) and a physical licence that flips to a paged back (C). I chose **C's look, because these are cards, without the flip**: the licence takes you to your data. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at f6fce5d (gen1recomp v0.4.7, Polished Crystal 3.2.3). It reuses the small font (`ui/SmallFont.lua`) and the colours and highlight of the bag and the summary (`ui/BagView.lua`, `ui/SummaryView.lua`).

## Where we are

The card is the engine's `src/ui/gen2/TrainerCard` with the cart's pages patched in: `ui/OrangeCard.lua` (the Orange badges), `ui/RecordsCard.lua` (Records, Challenges, Counters), `ui/CompletionCard.lua` (Completion) and `ui/CardStyle.lua` (their colours and the "Next▶" captions). `Randomizer.patchCard` prints the seed on the first page.

What is wrong with it:

- **Up to eight pages, turned one at a time**: Status, Johto's badges, Kanto's, Orange's, Records, Challenges, Counters, Completion. Completion, the page that sums the game up, is seven presses away.
- **The badges take three pages** because each one gives its room to eight leaders' faces.
- **Counters and Completion are bare columns of numbers.**
- **It does not look like the screens around it**: it is the last menu of the START phone still in the Crystal frame.

## What the player gets

- **The licence**: a card with a blue band, the player's picture, the name, the ID, the money, the Pokédex count and the play time.
- **Three buttons under it**, each in its colour with its number in view: Badges (14/20), Records (6/24), Stats (37%). Left and right pick one, A opens it, B closes the trainer card.
- **Badges**: the twenty badges on one card, a row per region. A cursor walks them, and the bottom of the card shows that badge's leader: face, name, gym, the badge's name and the gym's type.
- **Records**: the sixteen records and the eight challenges on one card, met ones with a green check. A opens the Nuzlocke memorial when the run has one.
- **Stats**: the counters on the left, Completion on the right with a bar per part and a star on each full one.
- B on a card comes back to the licence with the cursor on that card's button.

The mock-ups are drawn at the game's resolution with the cart's small font (`trainer-card/mock.py`). The badges' colours in them are made up; the game uses its own.

## Decisions

Say so to change one.

1. **Four screens in place of eight**: the licence and three cards. Nothing the pages show today is dropped except what decision 5 names.
2. **No flip and no page turning.** The licence is a hub; each card is opened with A and left with B. Left and right do nothing on Records and Stats.
3. **The badges get a cursor**, input the screen does not have today, in exchange for seeing all of them at once. The cursor also stops on a badge not won yet: the footer then shows "???" and the gym's town, no face.
4. **A region's row is there under today's rules for its page**: Johto always, Kanto once a Kanto badge is won, Orange once an Orange badge is won. The Badges button's total counts the rows shown. The footer keeps its place whatever rows show.
5. **Counters loses "Time"**: it repeats the licence's play time. The counter stays in `Counters.lua` for whoever else reads it.
6. **Records and Challenges keep their two titles and counts** on one card (5/16 and 1/8); the button and the card's band show the sum (6/24), which is also Completion's "Records" row.
7. **The memorial is a list inside the Records card**, opened with A (the hint at the bottom shows it and the number of fallen only when there are any): it takes the card's body, scrolls with up and down, B comes back to the marks.
8. **The randomizer's seed is a fourth line on the licence** ("Seed"), under the play time, only while the randomizer is on. It leaves the Records card.
9. **Summit's star stays** after "Summit" when it was won answering NO, as today.
10. **The faces and the player's picture are the ones drawn today**, placed by the new screen: the engine's leader faces for Johto and Kanto, `OrangeCard`'s heads for Orange, the engine's card picture for the player.
11. **No option to get the old pages back.** `CardStyle.lua` and the page code of the three patches are deleted; `Records.lua`, `Counters.lua` and `Completion.lua` (the data) stay as they are.
12. **Rank stars are not in PRs 1 and 2.** The mock-up's stars on the licence's band are a new mechanic. Proposed as an optional PR 3 (below); it needs my yes of its own. Until then the licence shows Completion's ★ at 100%, as the first page does today.
13. **Not in this plan**: choosing the picture or the card's colour, a signature, sharing the card.

## Design

### The layout

`ui/CardView.lua` (pure, tested without LOVE): `CardView.layout(view)` answers a draw list from a `view` built from the save when the screen opens (the marks, the counters and the completion rows are computed once, as today, and again when the screen is reopened).

- **A card**: a white rounded rectangle from (1,3) to (158,y) on a dark ground, a 16 px band in the card's colour with a glyph, the title in capitals and a number at the right; a 2 px shadow under it.
- **The licence**: the card ends at y 88. The picture (56 px) at (8,27), the name in the 8x8 font at (70,26), "ID No." under it in grey, then the lines 10 px apart from y 50: label in grey, value right-aligned at x 151.
- **The buttons**: three of 48x32 at x 3, 56, 109, y 96: glyph and number on top, name under. The picked one has the bag's yellow highlight around it.
- **Badges**: rows 26 px apart from y 24: the region and its count in the small font (the count in gold when full), the badges 19 px apart from x 6 under them, a grey dot for one not won. The footer from y 103: a rule, the face in a frame at the left, the leader's name in the 8x8 font, the gym in grey, the badge's name, the type's pill at the right. The card ends at y 133.
- **Records**: three columns 52 px apart, rows 9 px apart: six rows of records from y 35, a rule, three rows of challenges. A check or a grey dot before each name.
- **Stats**: two columns split at x 79. Counters: label in grey, value right-aligned at x 75, rows 9 px apart. Completion: label and count, a 2 px bar under them, rows 11 px apart; a full part's bar is gold with a ★ before its count; the total in the header and the band.
- **Hints**: one line at y 136 on the dark ground: "A Open  B Close", "B Back", "A Memorial 3  B Back".
- **Colours**: the licence blue, Badges amber, Records green, Stats purple; constants of `CardView`.
- **Text**: the small font everywhere except the two names in the 8x8 font. Labels come from the existing lists (`Records.LIST`, `Records.LIST2`, `Counters.LIST`, `Completion` rows) through `Strings`.

### The screen

The engine's `TrainerCard` stays the class the START menu opens (so `Randomizer` and the START phone need no new entry point). One patch, `ui/TrainerCardScreen.lua`, replaces its `update` and its drawing with a small state machine: `hub` (cursor 1 to 3), `badges` (cursor row and column), `records`, `memorial` (scroll), `stats`. The patches of `OrangeCard`, `RecordsCard`, `CompletionCard` and `Randomizer.patchCard` on `pages`, `drawPanel`, `update` and `drawCard` are removed; what is kept of those modules is what computes or draws a piece (the Orange badges' art and heads, the memorial's lines, the stars' bitmaps if still used).

The badge cursor: left and right wrap within a row; up and down move between the rows shown, keeping the column (clamped to four on Orange's row). The screen opens on the hub with the cursor on Badges; each card remembers nothing between openings.

If the engine's card cannot give the faces or the picture outside its own page drawing, the coding thread says so before working around it; the engine is not touched.

### Tests and drivers

- Unit tests without the ROM (`tests/polished_cart_trainer_card_test.lua`): `CardView.layout` for a new save (0 of everything, Johto's row alone), a mid game (the mock-ups' numbers), everything full, the seed line, a long name, each card, the memorial with 0, 3 and 10 fallen, an unwon badge under the cursor; the cursor's moves and wraps with one, two and three rows.
- `tests/polished_cart_records_test.lua`, `records2_test.lua` and `completion_test.lua` keep their data tests; the page-number and tile-position assertions go with the pages. `tests/golden/patch_chain.txt` is regenerated.
- `cart/tests/drivers/records.lua` is rewritten to open each card and take its screenshot; the drivers that open the trainer card (`randomizer`, `qol20`, `prizes`, `islanders`) get their key sequences updated.
- No full battery while I am playtesting: the unit tests and those drivers.

## The PRs

1. **The licence and Badges.** `ui/CardView.lua`, `ui/TrainerCardScreen.lua`, the hub with its three buttons, the Badges card with its cursor and footer, the seed line. Until PR 2 the Records and Stats buttons open plain versions of their cards (the lists without bars or the memorial). A zip for me.
2. **Records and Stats.** The marks in three columns, the memorial list, the counters, Completion's bars and stars; `CardStyle.lua` and the old page code and their tests deleted. A zip for me.
3. **Optional, needs my yes: rank stars.** Four stars on the licence's band, one each for entering the Hall of Fame, the sixteen badges, the full Pokédex and Completion at 100%; the band turns gold with all four. It replaces the lone ★ of Completion on the licence.

## Changes while coding

- **PR 1, the faces (decision 10).** The engine's card has Johto's faces only (its Kanto page draws Johto's again), so the footer uses Polished's own: `LeaderGFX` and `LeaderGFX2` from the cache, the nine tiles `TrainerCard_Page2_3_PlaceLeadersFaces` lays out under each gym's number, in each leader's class colours. The Orange heads stay `OrangeCard`'s.
- **PR 1, the badges.** Polished's `BadgeGFX` and `BadgeGFX2` in their palettes (as the badge in the text box). Johto's row is in the order of the gyms (Storm before Mineral); Kanto's in the classic order (Boulder to Earth). The sheets and palettes are in the engine's bit order; the ROM's `BadgeNames` swaps Soul and Marsh, so the names come from the save's badge keys.
- **PR 1, the gyms.** The footer's gym line is "<town> Gym" from a table in `TrainerCardScreen` (Blaine's "Seafoam Islands Gym", as Polished moves him there); the Orange line is the island. Blue's gym and the Orange gyms have no type, so no pill.
- **PR 1, the cursor.** Up and down wrap over the rows shown, as left and right do in a row.
- **PR 1, the counters keep their next tier** ("37/50", `Achievements.pageValue`), as the Counters page showed it.
- **PR 1, the drivers.** `records.lua` opens the cards through their buttons and checks the views (the memorial's own card waits for PR 2); `qol20.lua`'s scene 6 opens Stats then Records; `randomizer.lua` checks the seed line and `prizes.lua` the star on the licence.
- **PR 2, the memorial** shows ten fallen at a time (name and level), with arrows when there are more; B goes back to the marks. The licence keeps the seed; `Records.memorial` is unchanged.
- **PR 2, what is deleted.** `CardStyle.lua`, `RecordsCard.lua` and `CompletionCard.lua` whole (their pure helpers went with them: the cells, rows, the old memorial's three lines, the total's line); `OrangeCard.lua` keeps the art, its colours, `artErrors` and `drawArt`; `Randomizer.patchCard`. Their page tests went with them; Summit's star test moved to `TrainerCardScreen.summitStar`. `islanders.lua` now checks Orange's row on the Badges card.
- **PR 3, the rank stars.** Four 7x7 stars on the licence band, in the colours of Polished's own `trainer_card.pal` stars: bronze for the Hall of Fame, silver for all sixteen badges, gold for the full Pokédex and crystal for Completion at 100%. A star not yet earned is a pale tint of the band. After my review the band takes one colour per rank (blue with none, then bronze, silver and gold, and a rainbow with all four, its title given a dark drop shadow), and each earned star gets a dark outline so it still reads on a band of its own colour. They replace the lone small-font star PR 1 drew.
