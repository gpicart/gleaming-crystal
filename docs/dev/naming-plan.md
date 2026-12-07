# Plan: the naming screen, redesigned

Written 2026-11-17 from a brainstorm, one of the brainstorms opened in parallel for the screens still in the old look. The brainstorm offered today's board as key cards (A), a narrow keyboard beside the party menu's card (B) and a phone keyboard in QWERTY with three pages (C). I chose **A** (18:48 UTC). Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at f6fce5d (gen1recomp v0.4.7, Polished Crystal 3.2.3). It reuses the bag's bar, tile and highlight (`ui/BagView.lua`, `ui/BagIcons.lua`), the small font (`ui/SmallFont.lua`) and the PC's theme colour (`BoxView.themeColour`).

## Where we are

`ui/Naming.lua` is Polished's naming screen from phase 11, drawn over the engine's `Gen2NamingScreen`: the engine keeps the input, the cursor and the callers, the cart replaces the boards, the lengths (counted in glyphs) and the drawing. It names the player, the rival, the mother, a Pokémon (after a capture, a gift, the Name Rater, the house's trainer), a box of Bill's PC and the Orange Islands' trendy phrase. Mail has its own composer and is not this screen.

What is wrong with it:

- **It does not look like the screens around it** now that the bag, the party menu, the summary and Bill's PC were redrawn: Polished's blue theme, a tiled frame, a red bracket for a cursor.
- **The letters float on the background.** Nothing shows where a key ends, and the cursor is a thin bracket.
- **Nothing says how the buttons help**: SELECT switches case, B deletes and START jumps to End, and the screen shows none of it.
- **Nothing says how long the name can be** except the dashes.

## What the player gets

- **A dark bar** in the bag's style. At the left a tile that says what is being named ("Nickname", "Your name", "Rival's name", "Mom's name", "Box name", or the caller's own prompt); at the right the board's case on a pill ("ABC" or "abc") with "SEL" before it.
- **Who is being named**, under the bar: the icon in a small white box (the Pokémon's mini, the player's or rival's walking sprite, the box's glyph in its theme colour), beside it the species with its gender and shiny star, or the box's current name.
- **The entry** in a field with a navy outline: the letters typed, an orange underline on the next slot, grey ones on the rest, and "5/10" above its right end.
- **The same board of nine by five**, each cell a white key. The picked key is filled yellow with an orange outline, the bag grid's highlight.
- **Three buttons** under the board, each with the button that does the same: "SEL Shift", "B Del", "START OK" (green).
- The way it is used does not change: the same two boards, the first letter switches to lower case, deleting back to nothing switches to capitals, a full name parks the cursor on OK, an empty name keeps the default.

The mock-ups are drawn at the game's resolution with Polished's font and pictures and the cart's small font (`naming/mock.py`, which reuses `party-summary/mock.py`).

## Decisions

Say so to change one.

1. **The board, the cursor's moves and the buttons stay the engine's.** Nine columns, five rows, two boards, a bottom row of three targets. Only the drawing and the labels change. This is why A is one PR.
2. **"End" becomes "OK"**, in green. "Shift" and "Del" keep their names.
3. **The three bottom buttons stay cursor targets** (a player who never learns SELECT, B and START can still finish), and each shows its shortcut in grey before its label.
4. **The space is a key** like the others, with a short grey underline as its mark. Today it is an empty spot after Z that types a space with nothing to show it.
5. **The tile's label** comes from the kind of name (the list above); a caller's own prompt (the trendy phrase's "What's trendy?") is used as it is and cut with ".." if wider than the bar allows. The tile is red for a Pokémon, blue for a person, the box's theme colour for a box, as `BoxView.themeColour` gives it.
6. **The icon keeps walking** for the player (Chris, Kris or Crys by the player) and the rival, as today. A Pokémon's mini is in its own colours and form, as today. The mother gets her sprite; the trendy phrase gets the tile's pen and no icon box.
7. **Polished's theme colours leave this screen.** Paper, keys and field are the neutral colours of the bag and the PC; the background outside the 160 px (widescreen) is the paper colour.
8. **The cursor is the highlight, not the bracket.** On a bottom button the whole button is highlighted.
9. **The glyphs the engine's font lacks** (★, ♥, ♪, %) keep coming from Polished's font sheet, as today.
10. **The `ui.naming.grid` hook is still honoured**: another mod's board is drawn as keys in the same cells.
11. **No option to get the old screen back.** `naming_border.png`, `naming_cursor.png` and `lines.png` stop being read (the cache still extracts them).
12. **Not in this plan: typing on the PC's keyboard.** The engine does not hand typed text to the game's screens, and its keys are bound to buttons (Z, X, Enter), so typing "z" would also press A. It can be looked at later as its own small spike; nothing here depends on it.
13. **Not in this plan**: the mail composer (the engine's `MailCompose`), preset name lists, a third board.
14. **One PR.**

## Design

### The layout

`Naming.layout(screen)` (pure, tested without LOVE) answers a draw list from the screen's state: kind, prompt, text, maximum, case, board, cursor, the Pokémon (species name, gender, shiny), the box (name, theme). `Naming.draw` walks the list with the bag's helpers; `drawPanel` and `drawWidescreen` keep calling it.

- **The bar**: 20 px. The tile at x 3, as wide as its label plus 20 px, with the pen glyph (the box glyph for a box), through `BagView.drawTile` with two new glyphs in `BagIcons`. The case pill right-aligned at x 156, orange, "SEL" before it in the bar's dim ink.
- **The subject**: the icon box 22x22 at (8,23), the icon at (11,26). The subject's line in the small font at (34,22), grey; the gender in its colour after the name, the shiny star after the gender. The counter right-aligned at x 151, y 22.
- **The field**: at (34,30), 16 px high, 10 px a slot plus 6 px, so 106 px for a nickname and 76 px for a player's name. The glyph at the slot's left, 3 px down; the underline 7 px wide at the slot's row 11 (two rows thick and orange for the next slot, one row and grey for the rest). A rule under it at y 47.
- **The board**: keys of 14x13, 16 px apart from x 9, rows 15 px apart from y 50 (five rows end at y 123). The glyph centred on its key.
- **The buttons**: at y 127, 13 px high, 46 px wide at x 9, 57 and 105. The shortcut in grey and the label in the small font, centred together. OK is green with white ink; highlighted it is yellow like the others.
- **The cursor**: `Naming.cursorRect(screen)` answers the picked key's or button's rectangle from the engine's `row`, `col` and `bottomTarget`; the engine's `cursorTile` and `drawCursorBox` are no longer called by the cart's drawing.
- **Text on a highlighted key** is drawn on the highlight's paper, as the bag's picked row does.

### What goes

`Naming.palettes` keeps only what still draws something (the icon's OBJ rows and the gender colours); the frame, board, inside and cursor palettes, `Naming.box`, `Naming.FRAME`, `Naming.BOTTOM`, the lines sheet and `Naming.KEYBOARD_TOP` go with their tests. The patches on `rows`, `addCharacter`, `deleteCharacter` and `update` stay as they are; `keyboardTop` stays replaced only if the engine still reads it for the cursor's moves.

### Tests and drivers

- `tests/polished_cart_naming_test.lua`: the board, length and case tests stay. New: `Naming.layout` for a nickname (species, gender, shiny, 5/10), the player, the rival, a box (its name, its theme colour), a custom prompt wider than the bar, an empty and a full entry (the underline's place, none when full), both boards, the space key, a hooked board; `Naming.cursorRect` for a corner key, the last key and the three buttons. The frame and palette assertions go.
- `cart/tests/drivers/naming.lua` keeps its walk (type, shift, delete, fill, OK) and takes screenshots of a nickname, the player, a box, capitals with nothing typed and a full name.
- No full battery while I am playtesting: the unit test and the `naming` driver, plus `box` and the new-game driver, which pass through this screen.

## The PR

1. **The naming screen.** `Naming.layout`, `Naming.cursorRect`, the new drawing, the two bar glyphs, the tests and the driver; the tile frame's code deleted. A zip for me.

## Changes while coding

- **`keyboardTop` is no longer patched.** The engine reads it only to draw and for `cursorTile`, which the cart no longer calls; the cursor's moves never used it.
- **Bill's PC passes the box's name and colour** to the screen (`boxName`, `tileColour` in the opts), since the screen cannot know which box is being renamed.
- **`BagView.drawTile` takes a colour and a label** (optional), so the naming tile's label and the box's theme colour reuse it; MonCard's `tile` entry passes them on.
- **People have no subject line.** The player, the rival and the mother show only the icon and the counter; the tile already says whose name it is.
- **The trendy phrase's tile is blue** (a person's): the plan named no colour for it.
- **A hooked board with more than five rows** squeezes its rows into the same room above the buttons; a long maximum narrows the field's slots so it never runs past the right edge.
