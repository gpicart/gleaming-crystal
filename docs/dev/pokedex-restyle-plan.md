# Plan: the Pokedex, redesigned

Written 2026-11-17 from a brainstorm, one of the brainstorms I opened in parallel for the screens still in the old look. The Pokedex is Polished's own, transcribed tile for tile on 2026-11-16 (`pokedex-plan.md`); next to the new DexNav, bag, party menu, summary and PC boxes it now looks old. The brainstorm offered Polished's shape redrawn (A: the species' panel over a grid), a list of cards (B) and Bill's PC shape (C: a grid with the species' card beside it). I chose **C** (18:46 UTC). No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at f6fce5d (gen1recomp v0.4.7, Polished Crystal 3.2.3). It reuses the shared card pieces (`ui/MonCard.lua`), the small font (`ui/SmallFont.lua`), the bag's bar and tiles (`ui/BagIcons.lua`), the summary's tab bar (`ui/SummaryView.lua`) and the engine's card boxes (`ui/BoxCard.lua`).

## Where we are

`ui/Pokedex.lua` (1441 lines) and `ui/pokedex/` (`DexList`, `Info`, `Pages`, `Area`, `Mode`, `Search`, `Vwf`) draw Polished's screens with the tile compositor (`ui/Gbc.lua`): tilemaps, attribute maps and HBlank scroll splits read from the ROM, pixel-identical to it. The model under them is sound and stays: the list and its three orders, the seen and caught forms, the search, the area index, the shiny view, the form cycle, the units option, the new entry after a catch, the cart's level-up moves and evolution line.

What is wrong with it:

- **It does not look like the screens around it.** It is the one place where the player still reads Polished's tiles right after the DexNav and the summary.
- **The list shows fifteen species** and spends the top 64 lines on one of them.
- **An entry is six pages** with a text page to turn (A), two block lists to turn (A) and a bottom bar that names the neighbour pages in a font of its own.

**What this plan throws away:** the visual half of yesterday's six PRs (the tile layouts and their pixel comparisons against the ROM). That was said to me in the brainstorm; the data, the rules and the controls those PRs ported are kept.

## What the player gets

**The list.**

- **A dark bar** in the bag's style: the Pokedex's red tile, the mode on a pill (Johto, National, "A-Z", or "Search 12" on a results list), and the Seen and Own counts at the right.
- **A grid of five columns and six rows** on the left: thirty species where today there are fifteen. A caught species is its mini in its colours with a ball on the cell's corner; a seen one is washed grey; a slot nobody took is a grey dot. The picked cell is the bag grid's yellow with the orange outline.
- **The species' card** on the right, Bill's PC card: a navy name line with the name and the number, the picture, the type pills, the ball when caught, the category, the height and the weight, and "A Entry". A seen species shows `?????` where Polished does (height, weight); an empty slot shows the question mark, `?????` and the number.
- A opens the entry, START the search, SELECT the mode menu, B leaves, as today.

**The entry.** The summary's tab bar, five tabs, with the species' number and mini at the right of the bar:

- **Info.** The picture, the name, the ball, the category, the types, the height and the weight, and the whole text on one page.
- **Stats** (caught only). The six base stats with a bar each and their total, the EVs it gives as a gold "+1" on the stat's row, the abilities as pills (the hidden one marked) with the picked one's description; A goes to the next ability.
- **Bio.** Catch rate, base experience, growth rate, egg groups, hatch cycles and the gender ratio as a bar (caught only; `?????` when only seen); under a rule the evolution line with the minis and what evolves each stage, and the Met counter.
- **Moves.** The level-up moves, eleven a page: level, name, type, category and power, with the type's stripe at the left. A shows the next eleven.
- **Area.** Polished's map with its nests, under the new bar, with the list's name on a pill and the keys in a footer.
- LEFT and RIGHT turn the tab, UP and DOWN go to the previous and next species, SELECT flips the picture to its shiny colours (with the Shiny Charm), START goes to the species' next form, B goes back to the list. All as today.

**The rest**, in the same look: the mode menu (a card box over the list), the search (a page of seven field rows), the Unown Dex (the list's shape: the letters' grid and the letter's card), and the new entry after a catch (the Info tab with a "New" pill in the bar).

The mock-ups are drawn at the game's resolution with Polished's pictures and the cart's small font (`pokedex-restyle/mock.py`). Area, the search, the mode menu and the Unown Dex were not drawn.

## Decisions

Proposed here; my OK to the plan approves them. Say so to change one.

1. **Five tabs, not six.** Today's Bio and Evolution pages become one tab (Bio). A straight line of up to three stages is drawn across with the minis; a branched one (Eevee) is a list of rows that A pages, as the Evolution page does today. If I prefer Evolution as a sixth tab, six fit the bar.
2. **The whole entry text on one page.** Polished's two pages of three lines are wrapped again in the small font (four lines of about thirty letters). The first step of PR 2 is a test that every entry of the ROM fits; if one does not, the lines are set 8 px apart for five.
3. **A on the Info tab plays the cry** (it no longer has a page to turn).
4. **Numbers are not under each mini.** The number is on the card's name line and in the entry's bar. Polished prints it under every slot; thirty cells of 19 px have no room for it.
5. **The footprint moves to the Info tab**, right of the type pills, for a caught species.
6. **A seen species has three tabs** (Info, Bio with only the evolution line and Met, Moves, Area: Stats is skipped by LEFT and RIGHT and its tile is dimmed), following today's rule: Polished's own pages need a catch, the cart's pages need a sighting.
7. **The search reaches every value.** The ROM's option ranges leave the last type, egg group, body colour and shape out of reach; the transcription kept that. The redesign is no longer a copy of the ROM's screen, so the ranges are fixed.
8. **The search keeps its Slowpoke**, in the page's bottom right corner, moving while the results are built.
9. **The mode menu is a card box** at the right over the list (Johto, National, Unown once unlocked, Cancel), its description in the text box card, as Bill's PC lists are drawn.
10. **The Unown Dex takes the list's shape**: a bar with "Unown Dex" and "n/28", the letters in a grid of seven by four, and a card with the letter's picture and its word.
11. **The Area map stays Polished's tilemap**, drawn by the tile compositor between the bar and a 10 px footer. The header it had (mini, name, number) is the bar's; "Area Unknown" is a small-font label over the map.
12. **No option to get the old screens back.** The Pokedex's tile sheets and tilemaps stop being read except the three region maps and the nest sprites; the orders and the form table are still read.
13. **Three PRs.** Between them `main` has a new list with old entry pages, then new pages with the old search; each merge gives me a zip.
14. **Not in this plan:** a "Caught ×n" counter (the mock-up's Bio shows one; only Met exists and only Met is drawn), cry or size comparison pages, sorting by stat, a habitat list in words. Each can be its own brainstorm.

## Design

### The views

Pure modules that answer a draw list in `ui/MonCard.lua`'s format, tested without LOVE, one a screen so no file grows past the lint ceiling:

- `ui/pokedex/ListView.lua`: the bar, the grid, the card; also the Unown Dex's variant.
- `ui/pokedex/EntryView.lua`: the tab bar and the Info, Stats, Bio and Moves tabs.
- `ui/pokedex/AreaView.lua`: the bar's pill, the footer and the label around the map.
- `ui/pokedex/SearchView.lua`: the search page.

`ui/Pokedex.lua` keeps the screen class, its state and every `update*`; `drawPanel` draws the view's list (`MonCard.draw`) and calls back for what it draws itself today (`drawPic`, the minis through `keyedImage` and `paint`). The views are built from the same view tables as today (`mainView`, `infoView`, `bioView`, `statsView`, `areaView`, `modeView`, `unownView`, `searchView`), extended where a tab shows more (the moves' type, category and power; the evolution line as stages with species ids, not text lines).

### The list

- **The bar**: 20 px. The Pokedex's tile at x 3 (52 px, the ball glyph), the mode pill at x 58, "Seen n" and "Own n" right-aligned at x 155 on two lines.
- **The grid**: cells of 19x19 from x 1, rows 20 px apart from y 22 (six rows end at y 141). `DexList.ROWS` goes from 3 to 6; the cursor keeps its row and column nibbles and `DexList.move`'s rules (run on into the next row, scroll one row, park at the ends), now with six rows in view. A thin scroll mark on the grid's right edge (x 95).
- **The card**: x 96 to 159. The name line (y 20 to 30; the number right-aligned), the picture (56 px at x 100, y 34), the type pills from y 93 (a second type on a second line pushes the lines under it down, as on the PC card), the ball at the right of the first pill, the category, the height and the weight, "A Entry" in orange at y 134. The category is cut to the card's width with ".."; the Info tab has it whole.
- The list remembers its place for the session as today (`game.gleamingDexCursor`); the offset is clamped to the new row count.

### The entry

- **The bar**: the five tiles from x 3 (closed 14 px, open 42 px with its name), Info pink, Stats blue, Bio orange, Moves green, Area teal; the number and the mini right-aligned. A tab the species cannot show is dimmed. The new entry after a catch has a "New" pill in place of the number.
- **Info**: the picture on a panel at (4,24), 60 px; from x 68 the name in the game's font, the ball, the category, the pills and the footprint, Height and Weight (the units option as today); a rule at y 88; the text from y 93; a rule at y 129 and the keys that apply ("SEL Shiny" with the Charm, "START Form" when the species has another seen form).
- **Stats**: the picture; "Base stats" and the total; six rows 8 px apart from y 34 (name, value, a 28 px bar: green from 80, yellow from 60, orange under; the bar is full at 130 and over), the EV yield at the row's end; a rule; the ability pills (the picked one navy, the others grey, "Hidden" purple after the hidden one); the description in two lines; "A Next ability".
- **Bio**: six label and value rows 9 px apart from y 24; a rule at y 80; the evolution line (stage cells 52 px apart, the current one on the picked yellow, the method in orange between cells; an unseen stage follows today's rule for the Evolution page); a rule at y 118; "Met in the wild ×n".
- **Moves**: rows of 10 px from y 21; a footer with "Level-up moves 1-11 of 14" and "A More". The list is the one the page reads today (`InheritedMoves.rowsForSpecies`, so MOVESETS is followed).
- **Area**: the bar; the region's tilemap and nests from y 20 to 133 through `Gbc` (the page's own rows only, without the ROM's header and bottom bar); the footer with the list's pill ("Morning", "Surfing", "Headbutt"), "A" when there is another list with nests and "SEL Region" when another region has one.

### Search, mode, Unown Dex

- **Search**: a bar with "Search"; seven rows of 14 px (Order, Type 1, Type 2, Egg group 1, Egg group 2, Colour, Shape), the label in grey, the value at the right with ◀ ▶ on the picked row, a type as its pill, the shape as its icon in the colour's ink; "START Search" in orange and "SEL Clear" in the footer; "No results" in the text box card. `Search.lua` keeps the fields, the walk and the results; only its ranges change (decision 7).
- **Mode**: `Mode.lua` keeps its rows and rules; the menu is drawn with `Chrome.box`.
- **Unown Dex**: the letters in the Unown font in the grid's cells (a dot for one not caught), SELECT's shiny colours as today.

### Tests and drivers

- Unit tests without the ROM for every view: the list at three scroll positions, a caught, a seen and an empty slot picked, a two-type species, a long category, the results pill; each tab for a caught and a seen species, a form, shiny, one and three abilities, a straight and a branched line, a moves list of 5, 11 and 30; the area footer with and without other lists and regions; the search rows; the Unown grid.
- `tests/polished_cart_pokedex_test.lua`: the tile and sprite assertions go with the tile layouts; the list, cursor, search, forms, area index and control tests stay, with the cursor tests extended to six rows and the page ring to five tabs.
- `cart/tests/drivers/pokedex.lua` walks the new screens and takes a screenshot of every state above. The drivers that pass through the Pokedex (`cherrygrove`, `options`, `qol`, `qol20`, `celadon`, `outbreak`, `dexnav` and the others that name it) are run for each PR and their key sequences updated where the ring's order changed.
- No full battery while I am playtesting: the unit tests and those drivers.
- Docs: `docs/differences.md` and `cart/README.md` say the Pokedex's look is the cart's own; `cart-seams.md` is unchanged (no new seam).

## The PRs

For an Opus thread at medium effort.

1. **The list.** `ListView.lua`, the bar, the grid of thirty, the card, the cursor with six rows, the mode menu as a card box. The entry pages stay as they are. A zip for me.
2. **The entry.** `EntryView.lua`: the tab bar and Info, Stats, Bio (with the evolution line and Met) and Moves; the one-page text and its fit test; A's cry; the new entry after a catch. Area keeps the old frame until PR 3. A zip.
3. **Area, search, Unown Dex and the clean-up.** `AreaView.lua`, `SearchView.lua`, the search ranges, the Unown Dex; the tile layouts (`Pokedex.mainLayout`, `Info.layout`, `Pages.*Layout`, `Mode.layout`, `Search.layout`, `Vwf.lua`) and their tests deleted; the docs. A zip.

## Changes while coding

**PR 1 (the list).**

- The list's tile layout (`Pokedex.mainLayout` and its panel, grid and cursor helpers, `Pokedex.transparent`) and the mode menu's (`Mode.layout`) are deleted in this PR rather than in PR 3: nothing draws them any more. Their tests went with them.
- A seen species' card has no type pills and no ball, following Polished's list panel (types only once caught); the category, height and weight read `?????` (since PR 2, to match the Info tab, which keeps Polished's `?????` category for a species only seen).
- When two type pills do not fit on one line, the second line pushes the category, height and weight down and the "A Entry" hint is left out (there is no room for it under them).
- On a results list the bar keeps the whole dex's Seen and Own; the results' count is on the red "Search n" pill.
- The mode menu's rows read "Johto", "National", "Unown" and "Cancel" in a box from column 9 (Polished's "… Mode" labels do not fit the box at the right); the descriptions are the ROM's.
- `DexList.scrollbarY` (the ROM's OAM y) became `DexList.scrollAt` (a place on any track) and `DexList.maxOffset`.
- The small font has a `"` for the imperial height (2'11").

**PR 2 (the entry).**

- The fit test (decision 2) passed: every entry of the ROM, both pages joined, fits four lines of the small font at 148 px. The small font got `“`, `”`, `…` (used by entries) and `→` (the branched evolution list).
- The tile layouts the entry no longer uses are deleted in this PR: `Info.layout` and its bar, `Pages.bioLayout`, `statsLayout`, `cartLayout` and the cart pages' bar, `Pokedex.infoView`, `bioView`, `statsView` and `cartView`, and the Info page's height and weight formatting (the card's in `ListView` serve both). `Pages` keeps the header Area still draws and the paging of a list in blocks; Area's own layout goes in PR 3.
- A seen species' Info keeps Polished's rule: the category, height and weight read `?????`, no pills and no text. Its Bio shows the six facts as `?????` with the evolution line and Met.
- The new entry after a catch is one page now, so A or B leaves at once (the ROM's first A turned the page).
- Abilities that do not fit one line of pills go on a second line, the description under them 8 px apart; a species with one ability in every slot has one pill and no "A Next ability". A walks the slots with another ability (`Pokedex.nextAbility`).
- The evolution line across (decision 1) takes up to three stages; the condition between two cells is shortened ("Lv16", the item's name) and cut to two lines of 32 px. A line with a branch or a variant form's own line is the old page's list, four rows a page under "A More".
- `Pokedex.cartLines` stays as the text of the moves and the evolution line (the `qol20` and `movesets` drivers read it), with `→` now in the small font.

**PR 3 (Area, search, Unown Dex, the clean-up).**

- Area: the map is drawn with SCY 9 from the top line, so the bar covers the ROM's header rows and the map shows from line 20. The footer is 10 px from line 134 (the map's region label ends at 133), its pill 9 px tall; "A Next list" says what A does. The ROM's bottom bar, header, (A), SEL and "Area Unknown" sprites are gone; "Area Unknown" is a small card over the map.
- The search's "Start!" row is a "START Search" button in the foot, still the cursor's eighth place. "No results" is in the foot, in red, until the next key (not in the text box card: the page has none).
- Decision 7: the egg groups (Undiscovered), colours (Pink) and shapes (Insectoid) now reach their last value. The types already reached Fairy; `???` stays out.
- The Unown Dex's grid is 7x4 cells of 13x17, 20 px apart; the card's name line has the letter at the right, the word under the picture (in the small font, "Anger"). "SEL Shiny" shows with the Charm and "B Back" under the grid.
- Deleted: `Vwf.lua`, `Pages.header`, the old `Area.layout` sprites, `Mode.unownLayout` and `Mode.unownChar`, `Search.layout` and the slowpoke's tile numbers, `Pokedex.headerView`, `loadTypes`, `dexNoSprites`, `vwfImage`, `drawOverlay` and the page layout table. The tile compositor is used by Area alone.
