# Plan: the move screens, redesigned

Written 2026-11-17 from a brainstorm, one of the UI brainstorms opened after the inventory of screens still in the old look. The brainstorm offered the summary's list (A), two cards face to face (B) and a narrow list with a side card (C). I chose **A** (18:44 UTC). Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 3b4a5ea (gen1recomp v0.4.7, Polished Crystal 3.2.3). It reuses the summary's Moves rows (`ui/SummaryView.lua`, plan `party-summary-plan.md`), the small font (`ui/SmallFont.lua`) and the bag's bar and description wrapping (`ui/BagView.lua`).

## Where we are

One screen, `ui/RelearnList.lua` (screen `GleamingRelearn`, also registered over the engine's `Gen2MoveDeleter`), covers three jobs in Polished's MoveScreen layout, drawn with the tile compositor (`ui/Gbc.lua`):

- **newmove**: choosing which move to forget when learning a fifth (level-up in and out of battle, TM, tutors, the reminder, the egg tutor, evolution, Rare Candy), from `move-info-plan.md`;
- **reminder**: the Move Reminder's list of moves to relearn (also the egg tutor's list);
- **deleter**: the Move Deleter.

What is wrong with it:

- **When learning, the new move is a fifth row below the fold.** The four known moves and the new one are never on screen together, and only the highlighted move shows its type, power and accuracy. The choice is a comparison of five moves and the screen shows one at a time.
- **It does not look like the summary's Moves tab**, which shows the same moves a button press away.
- The Move Tutor's party list (`Gen2MoveTutor`) is the engine's screen and builds the engine's `PartyMenu` itself, so it most likely still draws the old party list while a TM's "Able / Not able" list already uses the new one.

## What the player gets

- **The same rows as the summary's Moves tab** in the three modes: the type's stripe, the name in the 8x8 font, PP at the right; under it the type, the category, Pow and Acc in the small font.
- **A dark bar** in the summary's style: at the left a tile that says what is happening (Learn green, Remind blue, Forget red) and a short prompt; at the right the Pokémon's name, level and mini.
- **Learning**: five rows, all in view. The four known moves, then the move being learned on a green row with a "+" tab. The highlighted move's description in a two-line footer.
- **Move Reminder**: five rows in view with a "3/9" counter in the bar and an arrow where there is more above or below; PP is the move's default.
- **Move Deleter**: the four moves and a taller footer with "A Forget".
- Everything else stays: what A and B answer in each mode, the sounds, the HM rule, the texts before and after.

The mock-ups are drawn at the game's resolution with Polished's pictures and the cart's small font (`move-screens/mock.py`, which reuses `party-summary/mock.py`).

## Decisions

Say so to change one.

1. **One screen and one layout for the three modes**, as today. The modes differ in the bar's tile and prompt, the row count and the footer.
2. **The new move is the fifth row, at the bottom** (Polished's order), marked by a green row and a "+" tab in place of the type's stripe. With five rows in view there is no scrolling in this mode.
3. **The cursor opens on the first known move**, not on the new one. A on the new move is "stop learning" (the engine then asks "Stop learning X?"), as today; B does the same.
4. **PP**: current/max for a known move, the default as one number for a move not known yet ("PP 15" in the reminder; "PP 15/15" on the new move's row, so it reads like the rows above it).
5. **The reminder scrolls one row at a time, no wrap; left and right page**, as today (`RelearnList.step` is kept as it is, with five rows in place of four).
6. **No stat comparison colours and no STAB mark.** Considered in the brainstorm (option B); with every move's numbers in view the comparison is already on screen.
7. **The egg tutor** (`EggTutor.lua`) uses the reminder mode and gets the new look with it; its prompt in the bar is "Teach".
8. **In battle** the screen is the same (the battle already waits behind it since `move-info-plan.md`).
9. **The Move Tutor's party list becomes the cart's party view**, like the TM list. First a screenshot to confirm it is still the old list; if it already is the new one, nothing to do.
10. **The EV editor keeps the old frame for now.** `ui/EVEditor.lua` borrows `RelearnList.source` and `RelearnList.drawMini`; those two stay (or move into `EVEditor`) until the cart extras get their own brainstorm.
11. **No option to get the old screen back.**
12. **One code PR.**

## Design

### The layout

`ui/MovesView.lua` (pure, tested without LOVE): `MovesView.layout(view)` answers a draw list like `SummaryView.layout`, from the `view` that `RelearnList:view` builds today (mode, the mon's name and level, the rows with name, type, category, power, accuracy, PP, description, the cursor and the offset).

- **The rows are `SummaryView.moveRow`**, called with a row index; it gets two options, `new` (the green row and the "+" tab, name and type line starting 6 px further right) and a PP text override. No copy of the row's drawing.
- **The bar**: 20 px, `SummaryView.bar`'s right side (name, level, mini) and one lit tile at the left with the mode's label, then the prompt in the small font: "Forget which?" (newmove), the counter (reminder), "Which move?" (deleter). If the prompt and a ten-letter nickname collide, the prompt is dropped (the tile already says the mode).
- **newmove**: rows at y 21, 41, 61, 81, 101; footer from y 121 (two description lines at y 126 and 135).
- **reminder**: the same five rows and footer; a small ▼ centred on the footer's rule with more below, ▲ under the bar with more above.
- **deleter**: four rows; footer from y 101 like the summary's (description, a rule at y 127, "A Forget" in red at the right).
- **The mini** is drawn by the code that draws it today (`RelearnList:drawMini`), placed by the layout.
- **Widescreen**: `drawsWidescreen` and the panel stay as they are.

### The screen

`ui/RelearnList.lua` keeps the class, `new`, `view`, `answer`, `update`, the registrations (`GleamingRelearn`, `Gen2MoveDeleter`) and `RelearnList.state`. `drawPanel` calls `MovesView.layout` and the draw-list renderer the summary uses, in place of `RelearnList.layout` and the compositor. `RelearnList.ROWS` becomes 5; in the deleter mode the list is never longer than four. The tile layout and its constants are deleted, except what `EVEditor` uses (decision 10).

### The Move Tutor's list

The engine's `MoveTutor:buildList` calls `PartyMenu.new` directly. If the screenshot shows the old list, wrap `buildList` (one `Patch.wrap`, a new row in `cart-seams.md`) so it builds the cart's party screen with the same options; "Able / Not able / Learned" already comes from `Party.tmhmLabel`, which must also read the species' tutor moves (`MoveTutor.canLearn`).

### Tests and drivers

- Unit tests without the ROM: `MovesView.layout` for newmove (cursor on a known move, on the new one), the reminder (top, middle, end of a nine-move list, a list of two), the deleter (four moves, one move), a twelve-letter move name with a two-digit PP, a ten-letter nickname with the prompt.
- `tests/polished_cart_relearn_test.lua`: the cursor tests move to five rows; the tile assertions go with the tile layout; the answer tests stay.
- `cart/tests/drivers/relearn.lua` takes screenshots of the three modes; the drivers that go through a forget prompt (the ones `move-info-plan.md` touched) are run once, since the key presses do not change.
- No full battery while I am playtesting.

## The PR

1. **Move screens in the summary's look**: `ui/MovesView.lua`, `SummaryView.moveRow`'s two options, `RelearnList` drawing through it, the tile layout deleted, the Move Tutor's party list, tests, the `relearn` driver, a screenshot sheet of the three modes for me before merging.

## Changes while coding

- **The mode tiles** are new bag-style tiles (`M_LEARN`, `M_REMIND`, `M_TEACH`, `M_FORGET` in `ui/BagIcons.lua`), the Moves tab's drawing in the mode's colour. The egg tutor passes `tile = "M_TEACH"`.
- **The mini in the bar** is the summary's (`Party.drawMini`, white ground cleared, one frame), not `RelearnList:drawMini`, which stays only for the EV editor (decision 10).
- **The Move Tutor's list** was confirmed old by reading the engine (`MoveTutor:buildList` calls `PartyMenu.new`); `buildList` is replaced, not wrapped, since nothing of the engine's list is kept. `Party.tmhmLabel` needed no change: the tutor hands the list its species view, whose `tmhm` already holds the tutor moves.
- **The relearn driver** also takes a scrolled reminder (a level 60 Typhlosion, ▲ and ▼) and the Move Tutor's party list.
