# Plan: the extras' screens, redesigned

Written 2026-11-17 from a brainstorm. The inventory of screens still in the old look left one group that is the cart's own or sits on Polished's frame: the Guide, the guest book, ANY STARTER's list, Mr. Efficient's EV editor, the Wing Case, the Candy Jar, the Judge Machine, the Battle Hall's type list and the Battle Arcade's board. The brainstorm offered all nine in three PRs by family (A), only the five most seen (B) and a frame-only pass (C). This plan is written for A, ordered by use so that B is its first two PRs without the Judge and the guest book. (Later the Judge Machine was taken out of the game by `pokecom-tables-plan.md`; what this plan says about it is history.)

The plan is written on `main` at 1e0fbf1 (gen1recomp v0.4.7, Polished Crystal 3.2.3). It reuses the bag's bar and cards (`ui/BagView.lua`, `ui/BagIcons.lua`), the party menu's split and card (`ui/PartyView.lua`, `ui/MonCard.lua`), the summary's tab bar (`ui/SummaryView.lua`), the small font (`ui/SmallFont.lua`) and, once the options plan's PR 1 lands, its rows (`ui/OptionsView.lua`).

## Where we are

- `ui/Guide.lua`, `ui/GuestBook.lua`, `ui/StarterList.lua`, `ui/EVEditor.lua`, `ui/HallTypes.lua` and `ui/ArcadeBoard.lua` are the cart's own screens, drawn through the tile compositor (`ui/Gbc.lua`) with Polished's font and frame so that they read as Polished's.
- `ui/Judge.lua` is Polished's Judge Machine, its tilemap and attribute map transcribed.
- `ui/CandyJar.lua` and `ui/WingCase.lua` are Polished's flows: the engine's boxes over the party menu, with the ROM's strings.

What is wrong with them:

- **They are the last screens that look like the old game** once the bag, the party, the summary, the boxes, the marts and the options are redrawn.
- **The monospaced 8x8 font wastes the screen**: a Guide page holds 17 letters a line, the Wing Case cuts the Pokémon's name to three letters, the Candy Jar's sizes carry no word of what they give until the cursor is on them.
- **Choosing a starter shows a 16 px icon and a type name**, nothing else.
- **The EV editor and the Wing Case do the same job on two unrelated screens.**

## What the player gets

One look for all: the bag's dark bar with a coloured title tile at the left, and at the right either a count or the Pokémon the screen is about (name, level, mini), as the summary does.

- **Guide** (list, page): the options' one-line rows under grey category headings, a star on the entries the save has open, the entry's first two lines in the footer. A page is in the small font, about 34 letters a line and 12 lines.
- **Guest book** (mock-up): five 24 px cards, each with the visitor's overworld sprite, the name, the visits, and for those who fight two pills, wins and losses.
- **Starter list** (mock-up): the party menu's split. Left, six rows with the mini, the name and a colour mark a type; right, the card: the picture, the type pills, the Pokédex number, the ability and the six base stats as bars.
- **EV editor** (mock-up) and **Wing Case** (mock-up): one panel of six stat rows, each with its EV as a bar (gold at 252) and a number, and a total bar under them. The editor's last column is the stat the EVs give, green with its gain while it differs; the Wing Case's is how many wings of that stat are in the case.
- **Candy Jar** (mock-up): five cards with the candy's icon, what it gives and the count, the ones at zero in grey. The footer has the Pokémon's level, its experience bar and the level the picked candy reaches.
- **Judge** (mock-up): the summary's tab bar with two tabs, Potential and Effort; the radar stays; the sand background goes.
- **Battle Hall** (mock-up): the eighteen types as pills in a grid of three columns and six rows, each with its rank (a star at 10); the picked type's rank and the foe's level in the footer.
- **Battle Arcade** (mock-up): the sixteen panels as cards, blue when good for the player, red when bad, grey when neutral, the cursor a gold ring around a filled card; what the cursor's panel does in the footer.

Everything the screens do today stays: their input, their texts, their prices, what they hand back to their callers.

The mock-ups are drawn at the game's resolution with Polished's pictures and the cart's small font (`extras/mock.py`, which reuses `party-summary/mock.py`). Their numbers are made up, and Silver's and Cap's sprites are stand-ins.

## Decisions

Approved by me (2026-11-17, option A of the brainstorm); say so to change one.

1. **Three of the nine are Polished's screens, not the cart's** (Judge, Candy Jar, Wing Case). They are redrawn anyway, as the party and the summary were. Their flows and strings stay the ROM's.
2. **The EV editor and the Wing Case share one view** (`ui/EVPanel.lua`). Each keeps its own class, input and callers.
3. **The Wing Case's rows are the six stats in the panel's order** (HP, Attack, Defense, Sp.Atk, Sp.Def, Speed), not the ROM's menu order with wing names. The wing's name is in the footer ("Swift Wing: Speed +1 EV each."). The Cancel row goes; B leaves.
4. **The Wing Case and the Candy Jar become full screens** over the party menu, in place of a box that covers half of it. The Pokémon they act on is in the bar. Picking another Pokémon is B and a new pick, as today.
5. **"Use how many?" is a quantity on the hot row** (the mart's quantity control, arrows around the number), not a second box. The yes/no question and the result's text stay in the text box.
6. **The Candy Jar's footer previews the level** the picked candy (and, while a quantity is up, that many) reaches. This is new behaviour; it reads the same experience table the use does (`CandyJar` already computes the level for "grew to level N").
7. **The Candy Jar's Cancel row goes**, as in the bag.
8. **The Guide's list is the options' rows** (`OptionsView`), its categories the sections. Left and right still move a page. The star keeps its meaning (the save has that feature open).
9. **A Guide page is rewrapped for the small font** at 148 px. The entries' text is not rewritten.
10. **The guest book has no cursor**: it only scrolls, as today.
11. **The starter card shows the base stats and the first ability only.** No moves, no evolutions: the list can be 251 species long and the card is built per row from the game's data.
12. **The starter list keeps its up/down and page input**; the card follows the cursor.
13. **The Judge keeps its radar's drawing code** (the chart's sheet and the pixels set on it); only the frame, the labels and the picture's ground change. A stat at its best keeps its star. Its two charts become two tabs, left and right as today.
14. **The Hall's grid is filled column by column** (Normal to Rock, Bug to Grass, Electric to Fairy), so a type keeps its index and `HallTypes.step` only changes its row count from 9 to 6 and its column count from 2 to 3.
15. **The Arcade's labels are the data's** (`Arcade.EFFECTS[...].label`, "BERRY", "LV UP"), which fit a card in the small font, in place of the four-glyph cuts. The cursor's speed, the blink and the stop are untouched.
16. **No option for the old screens.** The tile layouts and their tests are deleted with each screen's PR.

## Design

### Shared pieces

- `ui/ExtrasBar.lua`: the bar. `ExtrasBar.title(out, id, label, right)` draws the bag's bar with one tile (`BagView.drawTile`'s shape, a 10x10 drawing and a colour per screen in `BagIcons`' format) and a right-aligned small-font text; `ExtrasBar.mon(out, mon)` draws the name, the level and the mini at the right. If the options or the mart coding already left such a helper in `OptionsView` or `MartView`, use that one and do not add this file.
- `ui/EVPanel.lua`: pure `EVPanel.layout(view)` returning the draw list for `{ evs, cursor, total, limit, right = { head, values, inks }, arrows, footer }`, and `EVPanel.draw`. Bars are 38 px for 252.
- The footer is the options' (panel colour, one dark line and one grey line in the small font).

Each screen keeps its class and its pure helpers (`Screen.nextEntry`, `GuestBook.rows`, `StarterList.step`, `HallTypes.step`, `ArcadeBoard`'s timing) and replaces its `layout`/`draw` with a draw list in the new views' style, drawn with LÖVE primitives and `SmallFont` as `BagView` does. None of them calls `Gbc` afterwards.

### Per screen

- **EV editor**: `EVEditor.view` already carries name, level, EVs, preview stats and cursor; add the original stats so the gain can be coloured. Left/right, the repeat, SELECT and A/B are untouched.
- **Wing Case**: `UI.newScreen` becomes an opaque screen on `EVPanel`; `UI.rows` loses Cancel and is reordered through `WingCase.STATS`. The quantity (1 to the offer, left/right by 10) is state on the screen, drawn on the hot row. `CheckEVCap`'s texts print through the engine's text box as today.
- **Candy Jar**: an opaque screen of five 20 px cards (`ItemIcon.lookup` for the icon, cropped to its drawing) and the footer; the same quantity control. The level preview is a pure `UI.reach(mon, exp)` with its own test.
- **Guide**: `Screen:rows()` maps to `OptionsView`'s screen description (sections = categories, each row a link row with an optional star); the page is its own small draw: `BagView.wrap` at 148 px, 12 lines, scroll as today.
- **Guest book**: rows of 24 px; the sprite is the visitor's `sprite` from `HouseVisitors.PEOPLE` (Cap and Laser take their rival sprites), first frame, facing down, in its overworld palette.
- **Starter list**: `PartyView`'s geometry (list 96 px, card 64 px) with its own row (mini, name, type marks) and a card built with `MonCard.typePills` and six 38 px bars scaled to 120. The picture is loaded the way `MonCard`'s is.
- **Judge**: the bar is `SummaryView`'s with two tiles; the chart's sheet is drawn at its place over a white ground with the hexagon's own colours; labels and numbers in the small font around it; the picture on a panel card at the left.
- **Hall**: cells of 52x16; `MonCard.pill` at a fixed 36 px width in the type's colour (the summary's type colours), the rank at the cell's right.
- **Arcade**: cells of 37x22 at a pitch of 39x24; the lean's colour from `ArcadeBoard.PAL`'s three leans, light ground and dark ink, inverted on the cursor.

### Order against the other coding threads

- The Guide needs `ui/OptionsView.lua` (options plan, PR 1). If it has not merged when PR 2 here starts, PR 2 does the guest book and the starter list first.
- The starter list is opened from the play style screen, which the options plan's PR 2 restyles. The two only meet at `Screens.push`, so the order does not matter.
- The quantity control is the mart plan's; if its PR with the quantity panel has not merged, PR 1 here draws its own arrows and number (20 lines) and says so.

### Tests and drivers

- Unit tests: `polished_cart_wingcase_test`, `candyjar_test`, `judge_test`, `guide_test`, `starter_test`, `housevisitors_test`, `hall_test`, `hall2_test`, `arcade_test`, `arcade2_test` keep their behaviour cases and lose their tile-layout cases; each new layout gets cases on its draw list (what is on the hot row, grey rows at zero, the star at rank 10, the gold bar at 252, the level preview).
- Drivers: the ones that open these screens (`wings`, `candyjar`, the Judge's, the Guide's, the Goldenrod people's, the Hall's and the Arcade's, the new game's with ANY STARTER) with a screenshot each for the PR.
- No full battery while I am playtesting. A zip from `main` after each PR.

## The PRs

1. **Training.** `ExtrasBar`, `EVPanel`, the EV editor, the Wing Case, the Candy Jar, the Judge.
2. **Lists.** The Guide, the guest book, the starter list.
3. **Facilities.** The Hall's types, the Arcade's board; delete what is left of the tile code these nine used alone.

## Changes while coding

- PR 1: `ExtrasBar` is its own file (neither the options nor the mart left a bar helper to reuse); the screens' tiles are `BagIcons.POCKETS.X_*`. The quantity is `ExtrasBar.quantity` (a pill between two arrows on the hot row), drawn in the mart's colours: the mart's own control is a whole panel, not a row's.
- PR 1: the Candy Jar's icons are `candy_ui`'s (ExpCandyIconPointers, ExpCandyIconPalette), not `ItemIcon.lookup`'s: the candies are not bag items. `Pack.iconLabel` draws them as the bag draws an item's.
- PR 1: the Judge has no help footer: the chart (80x96) and the names over and under its points take the height. The stats' names and numbers sit in the chart's four empty corners; its outer columns' corner tiles are left out with JudgeSystem's blanks (they are the labels' palettes on the ROM). The Pokedex number has the gender and the shiny star beside it and the types under it.
- PR 2: the Guide draws its own model with `OptionsView.drawRow`, `drawBar` and `drawFooter` (the options' `model` reads an engine menu, and the Guide's sections are headings among its rows, not top-level sections with tiles). A marked entry has the gold star before its "›".
- PR 2: the guest book's names are shown in mixed case ("Prof.Elm"); the pills read "W4" and "L2", grey at zero.
- PR 2: the starter card has no Pokédex number (the 64 px card has no room left under the picture, the types, the ability and six bars); two types that do not fit on one line show their first three letters ("Gra", "Poi"). The stats' labels are two capitals (HP, AT, DF, SA, SD, SP) on 6 px rows.
- PR 3: the Arcade's footer is the stop's own lines on one row (`ArcadeBoard.describe`, as `Annex.panelLines`: "Your Pokémon: Sitrus Berries!"), with "A: stop!" at its right until A. The Hall's left and right wrap over the three columns.
- PR 3: the tile code these screens used alone is gone: `Party.box`, `Party.TILES`, the Arcade's four-glyph labels (`Lines.short`) and `Lines.boardTitle`. `ui/Gbc.lua` stays: the Pokédex, the Pokégear, the type chart and the PC's box card still draw with it.
