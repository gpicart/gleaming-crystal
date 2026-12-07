# Plan: Bill's PC boxes, redesigned

Written 2026-11-17 from a brainstorm. The inventory of screens still in the old look put Bill's PC boxes third, after the party menu and the summary (`party-summary-plan.md`), so that handling Pokémon looks the same everywhere. The brainstorm offered a grid with a party strip and the party menu's card (A), tabs for the box and the party (B) and today's geometry redrawn (C). I chose **A**, asked for the box's name centred between its arrows and for a roomier name line on the card, and approved the plan in advance (17:43 UTC). Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 3475e80 (gen1recomp v0.4.7, Polished Crystal 3.2.3). It reuses the party plan's shared card (`ui/MonCard.lua`, built by that plan's PR 1), the small font (`ui/SmallFont.lua`), the bag's bar and highlight (`ui/BagView.lua`, `ui/BagIcons.lua`) and the box card (`ui/BoxCard.lua`).

## Where we are

`ui/BillsPC.lua` is a tile-for-tile transcription of Polished's storage screen from phase 12, drawn with the tile compositor (`ui/Gbc.lua`). The model is the cart's own (`Storage.lua`: 20 boxes of 20, a Pokémon sits in any cell) and stays.

What is wrong with it:

- **A third of the screen is a picture and a nickname.** Nothing says the Pokémon's types or moves, so choosing who to withdraw means opening summaries.
- **The held item is a line that comes and goes**; which Pokémon of the box hold something is not visible on the grid.
- **It does not look like the screens around it** now that the bag, the phone and (in progress) the party menu were redrawn.

## What the player gets

- **A dark bar** in the bag's style. At the left the box's tile in the box's theme colour, the box's name centred between its two arrows. At the right the cursor's mode on a pill (Menu red, Swap blue, Item orange) with "SEL" before it.
- **The box as a grid of five columns and four rows** on the left. A Pokémon that holds an item has a small mark on its cell.
- **The party as one strip of six** under the grid, on a band of its own with "Party" and the count.
- **The picked Pokémon's card** on the right, the party menu's card with a name line on top: name and gender, the picture, the types with the level, the held item by name, the four moves. It shows the held Pokémon while one is in hand, as today.
- Everything the screen does today stays: Withdraw, Deposit, Summary, Switch, Item, Release, the three modes on SELECT, moving items between Pokémon and the bag, the box's menu (Change, Rename, Theme), START to the name, left and right on the name to change box, B's "Continue Box operations?".

The mock-ups are drawn at the game's resolution with Polished's pictures and the cart's small font (`pc-boxes/mock.py`, which reuses `party-summary/mock.py`).

## Decisions

Approved in advance by me; say so to change one.

1. **The grid is turned from 4x5 to 5x4.** A cell keeps its number (1 to 20, row by row), so a Pokémon in cell 5 moves from the second row's start to the first row's end. No players yet, so no migration.
2. **The party is a strip of six, 16 px apart**, in place of the 2x3 block. The icons touch; the held-item mark sits on the icon's corner.
3. **The card is the party menu's (`MonCard`) plus a name line**: the name at the left, the gender at the right edge, nothing else, so a ten-letter species name fits (the widest, Typhlosion, is 43 px of 51). A nickname of ten wide letters is cut with "..". The level is on the types' line, as on the party menu; a second type goes on a second line.
4. **The cursor is the bag grid's highlight**, not the hand: the picked cell is filled yellow with an outline in the mode's colour. A Pokémon in hand is drawn 4 px above its cell with the outline under it; an item in hand is its mark on the cell's corner.
5. **The pack's cell (item mode, or an item in hand) is a tile in the bar**, right of the box's tile. Up from the grid's two right columns lands on it, up from the three left columns lands on the name; left from the pack goes to the name.
6. **In the item mode, Pokémon without an item are drawn dimmed** so the ones to pick from stand out. Holding an item, none is dimmed (any can receive it).
7. **An empty cell's card** says "Empty" in grey; on the box's name the card shows the box's name and "14/20". An egg's card is the party plan's (the egg's picture and the hatch line).
8. **The theme colours the bar's tile and a thin band under the bar**; the grid, the party band and the card stay in the neutral paper colours. Polished's themes have four colours (background, border, window, text): the tile takes the border colour, darkened if white text would not read on it. The Theme list still previews live.
9. **Menus are the engine's boxes (already cards) over the card's side**, bottom-aligned at the right edge, so the grid stays in view. Messages and Yes/No go up in the text box card over the bottom of the screen only while they are up, as in the bag and the party plan.
10. **The Change and Theme lists** stay scrolling lists, drawn over the card's side (x 72 to 159) with their prompt in the bottom text box.
11. **Shiny and Pokérus**: the star on the picture's corner as on the party card, Pokérus as a small badge on the picture's other corner.
12. **No option to get the old screen back.** Polished's PC tiles stop being read (the cache still extracts them); `pc_ui` is still read for the themes.
13. **Not in this plan**: moving several Pokémon at once, a page showing all 20 boxes, search or sort. Each can be its own brainstorm later.
14. **Two PRs**, started after the party plan's PR 1 has merged `ui/MonCard.lua`.

## Design

### The layout

`ui/BoxView.lua` (pure, tested without LOVE): `BoxView.layout(view)` answers a draw list from the `view` that `BillsPC:view` builds, extended with the cells (party and box: species icon key, item mark, dimmed, held) and with what the card needs (types, level, item name, moves, shiny, Pokérus, egg). `ui/BillsPC.lua` keeps the class, its actions and its messages; `drawPanel` calls `BoxView` in place of `BillsPC.layout` and the compositor.

- **The bar**: 20 px. The box's tile at x 3, 72 px wide: the box glyph, ◀ at x 17, ▶ at x 68, the name centred in the 45 px between them (box names are nine letters at most; a wider one is cut). The arrows are bright while the cursor is on the name and dim otherwise. The pack's tile (14 px) at x 77 while shown. The mode pill right-aligned at x 156 with "SEL" before it; both hidden while a text or a list is up, as today.
- **The grid**: cells of 19x19 from x 0, rows 20 px apart from y 22 (four rows end at y 101). The icon is centred in its cell; an empty cell has a grey dot.
- **The party band**: y 103 to 143 on a slightly darker paper, "Party" and "n/6" in the small font at y 107, six cells of 16x19 from x 0 at y 119.
- **The card**: x 96 to 159. A navy name line (y 20 to 28), the picture (56 px, at x 100, y 30), the types from y 87 (9 px each, the level right-aligned on the first), the held item's mark and name at y 106 (cut to the width, "No item" in grey), a rule at y 114, the four moves 7 px apart from y 116. `MonCard` gets a `name` option for the name line; if the party card's vertical rhythm differs by then, the PC follows `MonCard`, not this list.
- **Icons and pictures** are drawn by the code that draws them today (`BillsPC:drawIcon` with Polished's minis, each in its own colours and form; `BillsPC:drawPic` through `SummaryMenu.drawPicBlock`): the new screen places them.
- **Widescreen**: `drawsWidescreen` and the panel stay as they are.

### The cursor

Positions keep the `$yx` encoding with a new valid set, and `BillsPC.valid`, `step`, `locate`, `position` and `iconXY` are rewritten for it:

- row 0: the name (columns 0 to 2) and the pack (columns 3 and 4, valid only while the pack is shown; otherwise up from those columns also lands on the name);
- rows 1 to 4, columns 0 to 4: the box's cells, `slot = (row - 1) * 5 + column + 1`;
- row 5, columns 0 to 5: the party.

Left and right wrap within a row. Up and down wrap through the name as today. Between the grid's last row (19 px columns) and the party strip (16 px columns) the cursor goes to the nearest cell: down from columns 0 to 4 lands on party 1, 2, 3, 5, 6; up from party 1 to 6 lands on columns 0, 1, 2, 3, 4, 4. START jumps to the name; left and right on the name change box. The screen opens on cell 1.

### Themes and modes

- `BoxView.themeColour(theme)` picks the tile's colour (decision 8); tested for every theme of `pc_ui` on the ROM run, and for a white and a black theme in the unit tests.
- The mode's three colours are constants of `BoxView` (the pill's and the cursor's outline), no longer Polished's cursor palettes (`pcUi.cursorModes`).

### Menus, messages, lists

- `BillsPC.MENUS` keeps its rows; the coordinates move to the right edge, bottom-aligned (the storage and party menus are six rows, 112 px, and fit under the bar).
- Texts are drawn by the engine's text box at (0,96) 160x48, Yes/No above it at the right. While one is up the cursor and the mode pill are hidden, as today.
- The lists keep `openList`, `listMoved` and `chooseList`; only where they are drawn changes.

### Tests and drivers

- Unit tests without the ROM: `BoxView.layout` for a box with gaps, an empty box, a full party and one Pokémon, a two-type Pokémon with a long item, a ten-wide-letter nickname, an egg, the name picked, an empty cell picked, a Pokémon in hand, an item in hand, the three modes, the item mode's dimming, a menu, a text, a list; the theme colour.
- `tests/polished_cart_box_test.lua`: the cursor tests are rewritten for the new positions (every cell reachable, the wraps, the grid-to-party mapping both ways, the pack only when shown); the tile assertions (OAM positions, tilemap) go with the tile layout; the `Storage` tests and the action tests (Withdraw, Deposit, Switch, Item, Release, Change) stay, with their key sequences updated.
- `cart/tests/drivers/box.lua` is rewritten to walk the new grid and takes screenshots of every state above.
- No full battery while I am playtesting: the unit tests and the `box` driver, plus the drivers that pass through the PC if any break.

## The PRs

1. **The box screen.** `ui/BoxView.lua`, the bar, the grid, the party strip, the card with its name line, the new cursor, the pack's tile, the modes, the menus' and messages' places. A zip for me.
2. **The rest.** The Change and Theme lists in their new place, the theme colour and its preview, the item mode's dimming, the empty and name cards, Pokérus; `BillsPC.layout`, the tile code and their tests deleted.

## Changes while coding

- PR 1: the card is `MonCard.card` with a layout of its own (`BoxView.CARD_LAYOUT`, a new `opts.layout` of `MonCard.card`): the navy name line (name, gender at the right edge) is the PC's, then the picture at y 30, the types from y 87, the item at y 109, the moves from y 116. MonCard's pills are 11 px, not the mock-up's 9, so the rule over the moves is left out to fit two lines of types, an item and four moves. A Pokémon without an item shows no item line, as on the party card.
- PR 1: the menus, the messages, Yes/No and the Change and Theme lists are already drawn as the engine's card boxes (`Chrome.box`) in PR 1, since the tile compositor no longer draws the screen; the lists sit at tiles (9,1)-(19,13). PR 2 only fixes what the playtest finds there.
- PR 1: the bar's tile takes the theme's border colour as it is; the darkening for white text (decision 8) stays in PR 2.
- PR 2: the lists show five rows (tiles (9,1)-(19,11)) so their last row is not under the text box. The theme's tile is the border darkened until white text reads on it (luminance 150), and a near-black border is lifted off the dark bar; the thin theme band under the bar was left out (the tile alone carries the colour). Pokérus is a "PKRS" badge on the picture's top-left corner, pink while infected, grey when cured. The tile layout (`BillsPC.layout`, the ROM tile and sprite constants, the hand's bop) and its tests are deleted; Bill's PC no longer needs `BillsPC_TileGFX` in the cache to open.
