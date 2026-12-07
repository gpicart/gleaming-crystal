# Plan: the party menu and the summary, redesigned

Written 2026-11-17 from a brainstorm. After the phone menu, the Pokégear, the bag, the text box and the 3D battle HUD were redrawn, an inventory of the screens still in the old look put the party menu first (the most used, and it sits next to the new bag) and the summary second. I asked for both together. The brainstorm offered a list, a 2x3 grid of cards and a list with a side card; I chose **the list with a side card, the card narrowed so the status fits in the list** (17:15 UTC). No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 4f94608 (gen1recomp v0.4.7, Polished Crystal 3.2.3). It reuses the small font (`ui/SmallFont.lua`), the bag's bar and highlight (`ui/BagView.lua`, `ui/BagIcons.lua`), the battle cards' HP bar and status badge (`ui/BattleCards.lua`) and the box card (`ui/BoxCard.lua`).

## Where we are

Both are tile-for-tile transcriptions of Polished's screens from phase 5 (`ui/Party.lua`, `ui/Summary.lua`, drawn with the tile compositor `ui/Gbc.lua`). The engine keeps the model of both (`PartyMenu`, `SummaryMenu`): the cursor, the switch, the submenu, the item and TM modes, the pic, the cry, the move swap.

What is wrong with them:

- **The party menu spends a third of the screen on "Choose a Pokémon."** and a Cancel row, and what it shows of each Pokémon is squeezed: the held item is a mark on the icon, nothing says its type or its moves.
- **Choosing who to send out means opening six summaries.** In battle the menu answers "how much HP" and nothing else.
- **The summary has five pages for what fits in three.** IVs and EVs live on a page of their own, away from the stats they explain; a move's category, power and accuracy need A and a cursor; nature and met line are a page with half its room empty.
- **Neither looks like the screens around them** since the bag and the phone were redrawn.

## What the player gets

**The party menu**

- **A dark bar** in the bag's style with the menu's tile and the prompt ("Choose a Pokémon", "Use on which?", "Teach which?", "Move to where?") at its right. No text box under the list, no Cancel row: B leaves, as in the bag.
- **A list of six rows** on the left: the icon, the name and gender, the status on a badge, the HP bar and the HP in numbers.
- **The picked Pokémon's card** on the right: its picture, the shiny star, its types, its level, its held item by name and its four moves. It changes as the cursor moves, in the field and in battle.
- Everything the menu does today stays: the submenu (Summary, Switch, Item or Mail, the field moves), the switch, Able / Not able / Learned for a TM and for the move reminder, the Battle Tower's labels, the "can evolve" mark, the item results, the icons' animation.

**The summary**

- **Three tabs** in the bag's bar, in Polished's page colours: Info (pink), Stats (blue), Moves (green). The Pokémon's name, level and icon stay at the bar's right on every tab.
- **Info**: the picture, nickname, species and number, types, OT and ID, the ball; nature with the stats it raises and lowers, the characteristic, the met line, the experience bar and what is left to the next level.
- **Stats**: the six stats coloured by the nature with their IVs and EVs on the same row, the EV total, the ability with its description, the held item with its description.
- **Moves**: four rows with the type, the category, power, accuracy and PP in view; the picked move's description under them; A picks a move to swap, as today.
- Left and right change tab, up and down change Pokémon, B leaves, as today.

The mock-ups are drawn at the game's resolution with Polished's pictures and the cart's small font (`party-summary/mock.py`); the tiles' drawings are a first draft.

## Decisions for me

Each has the plan's proposal; say so to change one.

1. **The list is 96 px wide and the card 64 px.** The row has the name in the small font (ten letters and the gender fit next to a status badge), the HP bar and the numbers. This is what was shown as C2.
2. **The level is on the card, not on the rows.** It sits on the types' line. A row has no room for it next to the HP numbers; the picked Pokémon's is always in view.
3. **No Cancel row and no prompt box.** B leaves. The prompt goes in the bar. Messages that the menu prints today in its box (an item's result, "It won't have any effect") go up in the text box card over the bottom of the screen only while they are up, as the bag does.
4. **A TM's Able / Not able / Learned replaces the HP numbers on the row**, as a coloured badge (green, grey, blue); the HP bar stays. The same for the move reminder and the Battle Tower's labels. Today the label replaces the whole bar.
5. **A fainted Pokémon's row is grey with FNT on the badge.** Today it has an empty bar and no word.
6. **The card of an egg** is the egg's picture and Polished's hatch line ("It's making sounds inside...") in the small font; its row is the icon and "Egg".
7. **The submenu stays the engine's box**, drawn over the card (the right side), so the list stays readable under it. The box already is a card since the text box plan.
8. **The summary goes from five pages to three tabs.** Nothing is dropped: nature, characteristic and met line go to Info, IVs, EVs and the Hyper Training mark go to Stats next to their stat. The item is on Stats and, as a name, on Moves.
9. **On Moves the cursor is always there.** Up and down pick a move when the tab is open with A, as today; before A, up and down change Pokémon and the footer shows the first move's description. This keeps "up/down changes Pokémon" on every tab. A again picks the move to swap; no swap in battle, as today.
10. **Pokérus, the "can evolve" mark and the status** are badges on Info's picture; the ball is drawn next to the OT.
11. **No option to get the old screens back**, as on the other redrawn screens. Polished's summary tiles stop being read (the cache still extracts them).
12. **Bill's PC boxes are not in this plan.** They are the natural next one, and the card of this plan is built to be reused there (`ui/MonCard.lua`): the box's grid on one side, the same card on the other.
13. **Three PRs**: the party menu, the summary's Info and Stats, the summary's Moves and the egg.

## Design

### Shared pieces

A new `ui/MonCard.lua`, pure (draw lists, tested without LOVE), with the pieces both screens and later the PC use: the type pill (colours by type, name from the cart's type names in mixed case), the gender mark, the shiny star, the HP bar and the status badge (`BattleCards`' colours and thresholds; the functions are moved there if they can be shared without changing the HUD, otherwise called), the held item's mark and name, the level, `MonCard.fit` to cut a text to a width with "..". Colours are `BoxCard`'s and `BagView`'s (paper, ink, grey, rule, the yellow highlight).

The Pokémon's picture and icon are still drawn by the engine's code (`SummaryMenu.drawPicBlock`, the party's `drawIcon` with Polished's minis, DV colours and forms): the new screens place them, they do not redraw them.

### The party menu

`ui/PartyView.lua` (pure): `PartyView.layout(view)` answers a draw list from the same `view` that `Party.view` builds today, extended with what the card needs (types, item name, moves, shiny, egg status). `ui/Party.lua` keeps the class (`Gen2PartyMenu`, subclass of the engine's `PartyMenu`), its hooks (`submenuItems`, `drawIcon`, the egg's icon speed) and `Party.view`; `Screen:drawPanel` calls `PartyView` in place of `Party.layout` and the compositor.

- **The bar**: 20 px. A red tile with the ball and "Party"; the prompt right-aligned in the small font. Prompts are today's keys (`Party.PROMPTS`) without the final period and with "Pokémon" for `<PK><MN>`. A prompt longer than the room is cut and logged once.
- **Rows**: six of 20 px from y 21, 96 px wide. Icon at x 3; name and gender on the first line; status badge right-aligned on the first line; HP bar (37 px) and "hp/max" right-aligned on the second. The picked row has the bag's highlight; the row held by a switch has a hollow cursor outline. The "can evolve" arrow is drawn after the gender.
  - Nicknames are ten letters at most: with the gender they take 52 px of the 74 after the icon, a three-letter badge the rest. Checked with the widest letters while coding; if a name and a badge collide the name is cut with "..".
- **The card**: x 96 to 159. The picture's box (58 px) at the top with the star on its corner; types' line with the level at its right, a second type on a second line when the two pills do not fit; the item's mark and name (cut to the width); a rule; the four moves, one per line.
  - The picture is the species' front picture, 56 px, still (no animation, no cry: the cursor moves fast here).
  - The picture is cached per party slot; a form's or a shiny's colours come from the same code the summary uses.
- **Cancel**: `PartyMenu`'s Cancel index is wrapped away as the bag's was (`total`, `isCancel` or what this menu calls them, found in PR 1); the menus opened with `noCancel` are not touched.
- **Messages**: while `menu.itemResult` has a text, the engine's text box is drawn at the bottom (0,96 160x48) over list and card.
- **The submenu**: the engine's rows and input; the box is placed at the right edge, bottom-aligned, over the card. The battle's and the Battle Tower's own coordinates are kept.
- **Callers**: every screen that opens `Gen2PartyMenu` gets the new one (the bag's Use and Give, TMs, the move reminder and deleter, the Day-Care, trades, the Battle Tower, Bill's PC's party column is its own screen and is not touched). `Party.box`, `Party.TILES`, `Party.context` and `Party.MARK_COLORS` stay because `ui/BillsPC.lua` reads them.

### The summary

`ui/SummaryView.lua` (pure): `SummaryView.layout(view)` from the same `view` `Summary.view` builds today (it already has everything: info, traits, item and moves, IVs and EVs, colours). `ui/Summary.lua` keeps the class (`Gen2SummaryMenu`), the pic, the cry rules, the mon switch, the move swap and the egg; `Summary.layout` and the page functions over `Gbc` are deleted in PR 3 with their tests.

- **The bar**: three tiles in `BagIcons`' format (i, bars, star); the open tab is 44 px with its name. At the right the icon (16 px), the nickname and the level in the small font.
- **Pages**: `Summary.PAGES` becomes 3 (`INFO`, `STATS`, `MOVES`); `polishedPage` keeps its name and its left/right wrap.
- **Info**: picture box at 4,24 (60 px) with the animation and cry of today. Right column: nickname in the game's font with gender and star, species and "No.", type pills, OT, ID, ball. Under a rule: "<Nature> nature" with "+Stat" in red and "−Stat" in blue (none for a neutral nature), the characteristic, the met line in two lines (`Summary.metLine`'s texts, re-flowed for the small font), the experience bar and "<n> to Lv<next>" (nothing at level 100).
- **Stats**: the same picture box. A table with the stat's name, its value (red or blue by the nature), IV (gold at the maximum, the Hyper Training mark after it) and EV; HP's value is "hp/max". The EV total under the table ("EV total 510/510" in the modern mode, the classic mode's own wording as today). Under a rule: the ability in the game's font with a "Hidden" pill for the hidden slot, its description in two lines of the small font; the held item's name and description on a last line (none: "No item").
- **Moves**: four rows of 20 px over the whole width: a 4 px stripe in the type's colour, the name in the game's font, "PP n/m" at the right; under it the type, the category and "Pow n  Acc n" in the small font. A footer with the picked move's description (three lines of the small font; Polished's are two lines of 18 tiles and fit in two) and the item's name.
  - Before A the first row is not highlighted and the footer shows its description; with A the cursor appears and "A Swap" shows in the footer (not in battle). The swap keeps the engine's `swapMoves` and its sounds.
  - A Pokémon with fewer than four moves has empty rows with "-".
- **The egg**: one screen without tabs: the egg's picture, "Egg", the hatch line, "OT ?????".
- **Texts**: every label is in mixed case in a table at the top of `SummaryView.lua` (`Stat`, `IV`, `EV`, `Pow`, `Acc`, `PP`, `OT`, `ID`, `No.`, `nature`, `Hidden`, `No item`), so a later translation finds them in one place.

### Drivers and tests

- Unit tests without the ROM: `MonCard` pieces (pill width, HP colour thresholds, badge per status); `PartyView.layout` for a full party, an egg, a fainted Pokémon, a ten-letter name with a badge, the TM, reminder and Tower labels, the switch's held row, a message up, one Pokémon; `SummaryView.layout` for each tab, a neutral nature, level 100, the hidden ability, no item, three moves, the swap cursor, the egg.
- `tests/polished_cart_party_test.lua` and `polished_cart_summary_test.lua`: the tile tests go with the tile layouts (party in PR 1, summary in PR 3); the tests of `Party.view`, `Summary.view`, `metLine`, `characteristic`, `expPixels` and the egg's speed stay.
- Drivers: `party.lua`, `summary.lua` and `summary12.lua` rewritten to read the draw list, with screenshots of every state above; the drivers that only pass through the screens (`relearn`, `route`, `debts`, `debts9`, `doublefaint`, `gymrematches`, `navel`, `items`, `box`) run to check input still lands.
- No full battery while I am playtesting: the unit tests and the drivers named above.

## The PRs

1. **The party menu.** `ui/MonCard.lua`, `ui/PartyView.lua`, the bar, the rows, the card, no Cancel, the messages' box, the submenu's place. A zip for me.
2. **The summary's Info and Stats.** `ui/SummaryView.lua`, the bar with three tabs, the two tabs; Moves shows the old green page's content in the new frame until PR 3 if needed to merge early. I see the three tiles' sheet before it merges.
3. **The summary's Moves and the egg.** The rows, the footer, the swap, the egg's screen; `Summary.layout` and the party's and summary's tile code deleted.

## Changes while coding

- **PR 1**: the name is in the small font from x 20 (the icon ends at 19) and a badge is its letters with two pixels each side, so a ten-letter name with its gender fits beside a three-letter badge (Charmeleon, 47 px, is the widest of the common ones); the "can evolve" mark gives way to a long name before the name is cut. A label (Able, Not able, Learned, the Tower's) is a badge where the numbers were and the HP bar ends short of it. A fainted Pokémon's icon is grey as well as its name. The held item's mark stays on the icon (the card has the name). The submenu's box is as narrow as its longest label, right-aligned, never narrower than the card; the battle's keeps Polished's (10, 11). The card is `MonCard.card(out, card, x, y, colours, opts)`, with `opts.name` for a name line over the picture, for Bill's PC. Moves on the card are Polished's names (the cache's `moves`). The small font has ♂ and a new ♀, the size of a capital.
- **PR 2**: the three tabs and the egg in one PR. The old screen was one Gbc tile map for every page, so a Moves tab in the new frame meant redrawing it anyway; PR 3 has nothing left to delete (`Summary.layout`, the page functions, `loadVram` and the tile tests went with PR 2). The labels table is `SummaryView.LABELS` (the text audit reads every `TEXT` table as text-box lines). A Hyper Trained IV is in orange, not with a mark after it (no room at 160 px); a 31 is gold. The bar's icon is the party mini, its white keyed out (`Party.drawMini`). The move's highlight shows only after A; before it the footer describes the first move.
