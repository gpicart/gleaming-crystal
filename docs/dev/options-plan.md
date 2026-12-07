# Plan: the OPTIONS screens, redesigned

Written 2026-11-17 from a brainstorm. The inventory of screens still in the old look lists OPTIONS and the GLEAMING pages under it. The brainstorm offered one list with two sections (A), tabs for the GLEAMING pages (B) and a grid of tiles as the Pokégear's home (C), all three with the same new rows. I chose **A** and asked that a row another mod adds always has a place at the end (18:56 UTC). Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 3b4a5ea (gen1recomp v0.4.7, Polished Crystal 3.2.3). It reuses the small font (`ui/SmallFont.lua`), the bag's bar, tiles and highlight (`ui/BagView.lua`, `ui/BagIcons.lua`) and the text box card (`ui/BoxCard.lua`).

## Where we are

OPTIONS is the engine's screen (`src/ui/gen2/OptionsMenu.lua`), Gold's layout: a label on one line, ":" and its value on the next. The engine groups its own rows into pages (Speed, Video, Graphics, Audio, Battle options, Extras) next to Controls, Performance and a few loose rows, and any mod may add rows through the `ui.options.rows` hook. The cart adds one row, GLEAMING, moved to the top; it opens a menu (Guide, Rules, Exp., Modes, Comfort) and each of those a page (`ui/OptionPages.lua`, the engine's screen with a description box under it).

What is wrong with it:

- **Five rows a screen.** Comfort has thirteen rows, so three screens of scrolling to see what is on.
- **Three levels deep**: OPTIONS, GLEAMING, the page. The cart's 30 rows are the ones a player changes most and they are the furthest away.
- **Nothing reads at a glance**: On and Off are words under their label, a row that cannot be changed looks like one that can, and nothing says what was changed from the default.
- **The descriptions are two lines of 18 letters**, so most are cut to telegrams ("Off: no rivals, heists, missions.").
- **It does not look like the screens around it** now that the bag, the party, the boxes and the phone were redrawn.

## What the player gets

- **A dark bar** in the bag's style: the screen's tile at the left (OPTIONS, or the page's own tile in its colour) and the cursor's place at the right ("4/13").
- **One line a row, seven rows a screen**: the label in the game's font at the left, the value in the small font at the right. The picked row is filled in the bag's yellow.
- **On and Off are a switch** (green on, grey off) with the word before it.
- **A row with more values** shows its value, and on the picked row an orange arrow at each side of it.
- **A row set at New Game** (Nuzlocke, Randomizer, Starter, Challenge, Type) is grey with a lock.
- **An orange dot** before a value that is not the default.
- **A footer** with the picked row's description in two lines of the small font, and "Default: On" at its right.
- **OPTIONS is one list with sections**: "Gleaming" (Guide, Rules, Exp., Modes, Comfort), "System" (the engine's rows) and, only when there is one, "Other" at the end for any row the cart does not know (another mod's, or one a newer engine adds). The GLEAMING level is gone: a page is two presses from the START menu's Options, not three.
- Everything works as today: up and down move and wrap, left, right and A change the value, A opens a page, B or START leave, Back is the last row.

The mock-ups are drawn at the game's resolution with the cart's small font (`options/mock.py`, which reuses `party-summary/mock.py`).

## Decisions

Approved by me with the choice of A; say so to change one.

1. **One list, two sections (A).** The cart's five entries are rows of OPTIONS' top level, before the engine's. Tabs (B) were set aside because left and right already change the picked row's value, so a tab could only change on SELECT, and the engine's half would still be a list. The tile grid (C) was set aside because the engine's top level also holds rows with a value (Print, Menu account) and other mods' rows, which do not fit a tile.
2. **The same rows on every OPTIONS screen**: the top level, the cart's four pages and the engine's own pages (Speed, Video and the rest). The engine's rows are drawn from what they already answer (label, value text), so a row the cart has never heard of still shows.
3. **The engine's screens under OPTIONS that are not lists stay as they are**: the key bindings, Shader FX, the touch layout, the palette picker. They are the engine's and are not redrawn.
4. **A row the cart does not know goes last, in "Other"** (my call). The cart keeps the list of the engine's row ids it knows (the same table that gives each its tile and description); any other row of the top level, whatever a mod or a newer engine adds, is drawn after them under "Other", before Back, with the gear tile, its label and its value as the row answers them, no default and an empty footer unless the row brings a `desc` of its own. It works like any row (the engine's input drives it). A row another mod adds inside one of the engine's pages shows there, at the place the engine gives it. A test adds an unknown row and an unknown page and checks both show and step.
5. **The section headers are not rows.** The cursor never stops on one. With one section only (the title screen's OPTIONS has no save, so no Gleaming rows) no header is drawn.
6. **A switch is drawn for a row whose values are exactly On and Off.** Any other row shows its value's text. A cart row knows its values (`Options.ROWS`); an engine row is a switch when its text is "On" or "Off".
7. **"Default" and the orange dot** come from `Options.default` for the cart's rows and from the engine's default options (`Save.DEFAULT_OPTIONS`) for an engine row that has a key there. A row without a known default shows neither.
8. **Descriptions are rewritten to the footer's width** (two lines of about 150 px in the small font, roughly 34 letters each) in `Options.DESC`, as one string wrapped by the view. A test fails on a description that does not fit two lines.
9. **The engine's top-level rows get a description** from the cart (a table by row id: Speed, Controls, Video, Graphics, Audio, Performance, Battle options, Extras, Print, Menu account). A row without one shows an empty footer. The rows inside the engine's pages get theirs in PR 2.
10. **Each top-level row has a small tile**: the cart's five in their page's colour, the engine's in slate with a glyph by id, a plain gear for a row the cart does not know.
11. **Back stays as the last row** (a touch player has no B at hand on every layout).
12. **The play style screen at New Game uses the same rows** (PR 2): one scrolling list in place of the pages with Next and Previous, the short description in the footer, SELECT still prints the long one in the text box. The seed row and the starter list work as today.
13. **No option to get the old screens back.** The mixed-case labels stay.
14. **Not in this plan**: search, a "reset to defaults" row, profiles. Each can be its own brainstorm later.
15. **Two PRs.**

## Design

### The view

`ui/OptionsView.lua` (pure layout, tested without LOVE, and the drawing): `OptionsView.layout(screen)` answers a draw list from a description of the screen that the menu builds each frame:

- `title`, `tile` (glyph and colour), `index`, `count`;
- `rows`: for each row in view `{ label, kind, text, on, hot, changed, locked, tile, section }`, where `kind` is `page` (opens something: "›"), `switch`, `value`, `plain` (Back);
- `footer`: the description's lines and the default's text.

Measures, from the mock-ups: the bar 20 px; rows 14 px from y 21, seven a screen on a page; on the top level rows are 13 px and a section header 9 px, and the scroll is by pixels so the picked row is always whole; the footer from y 120 (description at y 124 and 133, the default right-aligned at x 155 on the second line). The label starts at x 9 (x 26 with a tile), the value ends at x 155. A label wider than the room left by its value scrolls under the cursor with the engine's marquee, as today, and is cut otherwise; a value wider than 70 px is cut with "..".

`ui/OptionIcons.lua`: the 10x10 glyphs (gear, book, sword, star, flag, heart, and one per engine row id) and the lock, as rows of text like `ui/BagIcons.lua`.

### Hooking the engine's screen

The cart already wraps `OptionsMenu.new` (`Options.apply`). The view goes in the same way, through `Patch.wrap` on the Gen 2 class, which `ui/OptionPages.lua` inherits:

- `drawPanel` draws `OptionsView` in place of the textbox and the tile text. The engine's `draw` and `drawWidescreen` call it, so the panel and the letterbox stay as they are.
- `ensureVisible` and `layout` are replaced by the view's scroll (the engine's own counts two-line rows). The coding thread checks whether touch input reads `layout` and keeps what it reads true.
- `update`, `cycle`, `leave_` and the rows themselves are not touched: input, values, saving and the sounds are the engine's.
- The FRAME row is drawn as a value row with its number.

`ui/OptionPages.lua` keeps its class (the cart's pages still need their own `new`) and loses its own `drawPanel`, scroll and description box.

### One list, two sections

`Options.apply`'s `ui.options.rows` wrap inserts the five entries of `Options.menuRows` (Guide and the four pages) in place of the single GLEAMING row, each marked `section = "Gleaming"`; `Options.leadRow` moves the five to the top of the view. The other rows are "System" when their id is in `OptionsView.SYSTEM` (the engine's top-level ids at v0.4.7) and "Other" when it is not; the view is sorted Gleaming, System, Other, Back, keeping the engine's order inside each. `Options.openPage` (the GLEAMING menu) is deleted with its tests.

### The rows' kinds

`OptionsView.describe(row, menu)` answers the kind and the text from the row, in this order: `cancel` is plain; `activate` without a value is a page; a cart row (`gleaming.*` id) reads `Options.BY_KEY` for its values, its lock (`Options.locked`) and its default; an engine row reads its text the way the engine's `drawPanel` does (`text`, `values` with `display`, `value`), and its default from `Save.DEFAULT_OPTIONS[row.key]` through the same display table.

### The play style screen (PR 2)

`ui/PlayStyle.lua` keeps its class, its rows (`Options.rowsFor("start")`), its input and its texts; `drawPanel` builds the same screen description and calls `OptionsView` (title "Play style", no sections, the seed row a value row). The pages become one scroll; the four Polished rows (Natures, EV gain, Experience gain, Perfect stats) get a short description for the footer. The blue background and the SELECT/START strip of Polished's screen go; the footer's right side says "SELECT: more" where "Default" is on the other screens.

### Tests and drivers

- Unit tests without the ROM: `OptionsView.layout` for the top level (two sections, three with an unknown row, one section, a scroll that crosses a header), a page of switches, a page with locked rows, a value row picked (the arrows), a changed and an unchanged row, a long label with a long value, an unknown mod row (gear tile, no default, empty footer), Back picked; `describe` for each kind of engine row; every description fits two lines.
- `tests/polished_cart_optionpages_test.lua` is rewritten for the flat top level (the five rows first, GLEAMING gone) and drops the old layout's assertions; the `Options` rule tests stay.
- `cart/tests/drivers/options.lua` walks the top level and every page and takes screenshots; `newgame.lua` is updated in PR 2.
- No full battery while I am playtesting: the unit tests and the `options` and `newgame` drivers, plus the drivers that pass through OPTIONS if any break.

## The PRs

1. **The rows and the list.** `ui/OptionsView.lua`, `ui/OptionIcons.lua`, the engine's screen drawn by it (top level and every page), the two sections with the GLEAMING level removed, the switch, the lock, the dot, the footer with the rewritten descriptions and the default. A zip for me.
2. **The rest.** The play style screen at New Game, descriptions for the rows inside the engine's pages, what the playtest of PR 1 finds.

## Changes while coding

PR 1:

- **`layout` is not replaced.** Nothing outside the engine's own screen reads it (touch input does not: `TouchControls:layout` is the pad's), so only `drawPanel` (replaced) and `ensureVisible` (followed by the pixel scroll, `menu.cartScroll`) are patched. The engine's row scroll still runs under it and is unused.
- **The page rows' ids can share a key's name** ("gleaming.exp" is the Exp. page and `exp` the EXPERIENCE row): a row with `activate` is never read as a cart value row.
- **A row whose value A opens** (COLOR, SHADER FX) shows its value with "›" and no arrows, since left and right do nothing on it ("link").
- **The place on the bar counts every row**, Back included ("3/15" on the top level).
- **FRAME's default is the cart's card** (`OptionsView.DEFAULTS.frame`, `BoxCard.GLEAMING`), not the engine's 1.
- **The options' descriptions left the text audit** (`tools/text_audit.lua` checked them as 18-letter box lines); `tests/polished_cart_optionpages_test.lua` checks each fits the footer beside its default, in the small font's glyphs.

PR 2:

- **The play style screen keeps its model and one page.** `PlayStyle.pages` answers a single page with every row (no Next or Previous), so the drivers that look a row up by page still work; the list scrolls by pixels as OPTIONS does. It is drawn by `OptionsView.draw` through `describeRow` (a screen's own rows) and `footerRight` ("SELECT: more").
- **Short descriptions** for the footer are `PlayStyle.SHORT` where the OPTIONS pages' do not fit this screen: Polished's four rows, the seed, and the rows set here once (the pages' say "Set at New Game"). SELECT still prints the long one.
- **The seed's digit being edited** is underlined in orange (the tile screen marked it with ▼ above).
- **A picked value row keeps room for its arrows; the others do not**, so "Experience gain" fits whole when it is not picked.
- **The engine's page rows' descriptions** are in `OptionsView.ENGINE_DESC` by row id, next to the top level's.
