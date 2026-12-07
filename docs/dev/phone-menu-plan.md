# Plan: the START menu as a phone

Written 2026-11-17 from a brainstorm. My playtest screenshot showed "Pokégear" crossing the right border of the START box and a list long enough to scroll. The brainstorm offered the small fix (Polished's own two-tile "Poké" ligature); I chose a menu of the cart's own instead (09:20 UTC) and described it at 09:44 UTC: a phone that opens, icons in a grid, the name of the icon under the cursor as text at the top, SELECT to reorder, a default icon for a row a mod adds. No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at dc12e44 (gen1recomp v0.4.7, Polished Crystal 3.2.3).

## Where we are

The cart shows the engine's START menu (`src/ui/gen2/StartMenu.lua`): a box at tile (10, 0), ten tiles wide, seven tiles of text a row, two screen rows an entry, eight entries in view. `cart/runtime/MenuStrings.lua` gives its rows Polished's mixed case, and writes "Pokégear" as eight letters where Polished writes `<PO><KE>gear` (six tiles), hence the overflow. The cart also adds DexNav and Box, and the engine adds Mods and Quit, so a late save has 10 or 11 rows against Polished's 8, hence the scroll.

The engine pushes the menu by name (`Screens.push(self, "Gen2StartMenu", { save, onClose, onChoose })`, `src/core/Game2.lua:491`), and the cart already replaces screens by name (`Gen2PartyMenu`, `Gen2SummaryMenu`, `Gen2PokedexMenu`). The rows come from the `ui.start_menu.items` hook, which the cart's own modules and other mods add to.

## What the player gets

- **START opens a phone** on the right of the screen, over the map, where the list is today. The map stays visible on the left.
- **A dark bar at the top** with the day and the time of the game's clock, and a border under it.
- **The name of the icon under the cursor**, in the game's font, centred under the bar.
- **A grid of icons, three a row**, each a rounded tile of its own colour with a white drawing. Nine in view; DOWN on the last row scrolls one row, and an arrow shows there is more.
- **The cursor** is a yellow frame. It remembers where it was, as today. A opens, B and START close.
- **SELECT picks the icon up**, the D-pad moves it, SELECT or A drops it, B puts it back. The order is kept in the save.
- **A row a mod adds** gets a grey tile with the first letter of its name, and goes after the rows already placed.

The mock-ups are at the game's resolution but use another font and first-draft icons.

## Decisions for me

Each has the plan's proposal; say so to change one.

1. **Nine in view, not six.** I asked for six. The same icon size fits three rows, and with 11 entries a six-icon view puts Save on the second page. Proposal: nine.
2. **One "Pokégear" app inside the phone.** The phone is the Pokégear, and one of its icons opens the Pokégear's map, phone and radio cards as today. Splitting it in three apps would mean opening the engine's Pokegear screen on a given card and hiding its tabs; not in this plan.
3. **The same phone before Mom gives the Pokégear.** The menu exists from the first step (Bag, the card, Save, Options, Quit). A second frame for those ten minutes is not worth its drawing.
4. **No description box.** The MENU ACCOUNT text at the bottom left ("Trainer's key device") goes; the name at the top is enough. The option stays in the engine's Options screen and does nothing for the phone.
5. **The list stays as an option.** `START MENU: PHONE / LIST` on the cart's options pages, PHONE by default. The list is the engine's, with the one-line ligature fix so "Pokégear" fits. It costs little, gives a way back to anyone who dislikes the phone, and keeps the engine's menu covered by a driver.
6. **The bar shows the day and the time only.** The signal bars are decoration.

## Design

### The screen

A new `cart/runtime/ui/PhoneMenu.lua`, registered as `Gen2StartMenu` when the option says PHONE. It takes the same options the engine's menu takes (`save`, `onClose`, `onChoose`, `unlocked`) and is built the same way:

- The rows are the engine's own: `StartMenu.visibleItems` for the list the save unlocks, then the `ui.start_menu.items` hook, with the same fallback when a hook answers with something that is not a table. Nothing that adds a row today changes.
- Choosing a row does what the engine's `choose` does: a row with `onSelect` and no `value` calls it; `quit` and `quitContest` ask first; anything else goes to `onChoose(id)`.
- The two confirmations (Quit, and ending the Bug Contest) and the contest's status box are the engine's, called through the engine's menu object rather than copied. The contest box sits at the top left, clear of the phone.
- `StartMenu.lastIndex` keeps the cursor between openings, so the modules that read or write it keep working. `DexNavMenu.closeAll` tests the top of the stack against the engine's class; it gets a helper that knows both.
- Not opaque, docked to the top right like the list, so the 3D mode shows it beside the view as it shows the list today.

The phone is 13 tiles wide and the full height of the screen. Body, bar, title and frame are drawn with rectangles and the game's font; no art but the icons.

### The icons

One 16x16 drawing a row, one colour a tile, as rows of characters in a Lua table (the way `ui/Agenda.lua` keeps its icon), built into one sheet at boot. Keyed by the row's id (`pokedex`, `pokemon`, `pack`, `pokegear`, `status`, `save`, `option`, `mods`, `quit`, `quitContest`) and, for the cart's own rows, by a new `icon` field on the row (`dexnav`, `box`). A row with neither gets the grey tile and its first letter. A mod can give its row an `icon` table of 16 rows and a colour; that is written in the mod notes.

The icons are the cart's drawings, made with AI as the README's "Use of AI" section covers. I see a sheet of all of them before the PR merges.

### The order

`save.gleamingPhoneOrder`: a list of row keys (the id, or the label for a row without one). When the menu is built, the rows named in it come first in that order, and the others follow in the hook's order. So a row that appears later (the Pokédex, a new mod) lands at the end and nothing already placed moves. A key whose row is not there today is kept, so the Bug Contest (no Bag, Quit for Save) does not lose the player's order.

### Drivers and tests

- A driver helper `startPick(label)` that opens the menu and chooses the row by its name, whatever the menu's shape. The drivers that walk START by position move to it; the coding thread lists them first (about 40 START taps across `cart/tests/drivers/`, not all of them the menu).
- Unit tests on the pure parts: the grid's cursor and scroll for 1 to 13 rows, the order's merge, the icon lookup and its fallback, the choice's routing.
- One driver on the phone (open, scroll, choose, reorder, save and reload) and one on LIST (the ligature fits: no label wider than seven tiles).

## The PRs

1. **The phone.** `PhoneMenu.lua` with the grid, the bar, the title, the scroll and the default tile for every row; the option and the ligature fix; `startPick` and the drivers moved to it; unit tests. After this PR the menu works, with letters for icons.
2. **The icons.** The twelve drawings and their colours, the `icon` field on DexNav and Box, the mod note. I review the sheet.
3. **Reordering.** SELECT, the saved order, its tests and the phone's driver.

Unit tests and the area drivers on each PR; the full battery after PR 3, since PR 1 touches how every driver opens START.

## Risks

- **Other mods that draw on or patch the engine's StartMenu** (not through the hook) will not see their change on the phone. Not checked against the mods tried so far. LIST is the way out.
- **The 3D mode's dock** was only ever given a ten-tile box. A 13-tile panel may need the dock's width told; checked in PR 1 with a screenshot.
- **Taste.** The icons are the part most likely to need a second round. That is why they are a PR of their own.

## Changes while coding

- PR 1: the phone is 104 px wide at x = 56 (13 tiles), not 96, so the bar's day and a 12-hour clock ("Tue 10:44AM") fit with a gap between them; the icons have 5 px between them.
- After PR 3 (my playtest): smaller and further right. The phone is 88x124 at (72, 10), against the right edge, with 20 px icons 4 px apart, and the cursor is a 1 px frame. The 12-hour clock drops AM/PM, as a phone's status bar does, so "Tue 10:44" fits.
- PR 1: in the Bug Contest the grid shows two rows, and the contest's status (the mon caught or None, its level and the balls left) sits in the phone under the title. The engine's status box is 19 tiles wide and would sit under the phone.
- PR 1: the bar's day is three letters in English (Sun to Sat), not the ROM's day names.
- PR 2: the drawings are in `cart/runtime/ui/PhoneIcons.lua`; the sheet is phone-menu/icon-sheet.png. The mod note is `docs/mod-notes.md`, a new file, since the repo had no notes for other mods yet. A mod's `icon` may also be the 16 rows alone (grey tile) or a key of the cart's drawings.
- PR 3: while an icon is moved the cursor turns blue, the icon is lifted 2 px, and a "Move" box sits at the bottom left. When the order is saved, the rows not shown at that moment (the Bug Contest's Bag and Quit, a mod switched off) keep their places in it (`PhoneMenu.mergeOrder`).
- PR 3: the full battery was not run after PR 3. I am playtesting, so the rule is unit tests and the drivers of the area. The drivers that open START (phone, box, dexnav, oldsaves, rematch, options, autosave, newgame, pokedex) passed.
