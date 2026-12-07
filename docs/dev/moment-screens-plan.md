# Plan: the moment screens, redesigned

Written 2026-11-17 from a brainstorm, one of the brainstorms opened for the screens still in the old look. "Moment screens" are the ones a player meets at a point of the story rather than opens from a menu: saving, continuing, an evolution, an egg hatching, a trade and the Hall of Fame. The brainstorm offered new frames only (A), the classic animations on a stage with a new card closing each moment (B) and B with the animations redrawn (C). I chose **B**, trade included (19:11 UTC). Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 02ebdeb (gen1recomp v0.4.7, Polished Crystal 3.2.3). It reuses the bag's bar and tile (`ui/BagView.lua`, `ui/BagIcons.lua`), the summary's portrait and type pills (`ui/SummaryView.lua`, `ui/MonCard.lua`), the small font (`ui/SmallFont.lua`) and the text box card (`ui/BoxCard.lua`).

## Where we are

All six are the engine's own screens (`src/ui/gen2/SaveMenu.lua`, `MainMenu.lua`, `EvolutionAnim.lua`, `EggHatchAnim.lua`, `TradeAnim.lua`, `HallOfFame.lua`), drawn as Crystal draws them. The cart only touches three of them, and none for its looks: the main menu's row labels and the autosave offer, the Hall of Fame's player picture and forms. Their boxes already come out as cards, because `BoxCard` restyles every box the engine draws. The frames above are drawn from the engine's coordinates, not captured.

What is wrong with them:

- **They do not look like the screens around them**: a bare white screen with one picture and a text box, between a bag, a party menu and a summary that were all redrawn.
- **Saving asks twice.** Once a file exists (always, after the first save) "Would you like to save?" is followed by "There is already a save file. Is it OK to overwrite?".
- **Continuing takes two presses**: Continue, then A again on a panel that only repeats the name, the badges, the Pokédex count and the time.
- **The moments end with nothing to read.** An evolution says "Congratulations!" and never shows what changed. A hatched Pokémon's nature, ability and moves are only seen by opening the summary afterwards. A trade and the Hall of Fame show one Pokémon at a time and no whole.
- **Nothing says B stops an evolution.**

## What the player gets

### Saving and continuing

- **One file card** shared by both screens: the player's picture, name, where they are, badges, Pokédex and play time, and the party's minis along the bottom.
- **Saving**: the "Save" bar, the file card over the map, and one question with two buttons, "A Save" and "B Cancel". No second question. While it writes, the engine's "Saving... don't turn off the power." shows in the box; when it is done the card gets a green "Saved" pill and the box says who saved.
- **Continuing**: the file card is the first thing on the main menu, lit, with "A Play" on it. One press loads the game. New Game, Options and Exit are three buttons under it. The bar shows the game's weekday and time (today's clock box). When a newer autosave exists a grey line says so, and A asks which one to load, as today.
- **With no save**, the card is not drawn and New Game is the lit button.

### Evolution

- **The same animation**, frame for frame: the cry, the flashing silhouette, the reveal, the new Pokémon's own animation. It now plays on a stage (a tinted backdrop, a spotlight, a shadow) under an "Evolution" bar, with "B Stop" at the right while it can still be stopped.
- **A result card closes it**, after the texts and after any move it learns: the new picture and name, the old mini beside "evolved!", the type, the level and ability, the six stats with what each one gained in green, and the moves it learned by evolving. A or B closes it.
- A stopped evolution ends as today, with no card.

### An egg hatching and a trade

- **Hatching**: the same wobble, cracks and shell pieces, on the stage under an "Egg" bar. It closes on the newborn's card: picture, name, gender and shiny star, where it hatched, type, ball, ability, nature with its raised and lowered stat, its moves, and how many of them are egg moves. Then the game says it came out of its egg and asks about a nickname, as today.
- **A trade** (the seven in-game trades and the Wonder Trade): the same cable animation, B still skips it, under a "Trade" bar naming who the trade is with. Its two stat panels are drawn in the new look. It closes on one card with both Pokémon side by side: the one sent in grey, the one received in colour with its level, gender, original trainer and held item, and the trade's farewell line under them.

### The Hall of Fame

- **Each Pokémon still slides in** from behind and from the front as today, on a gold stage under a "Hall of Fame" bar that counts "1/6". Its card shows the nickname, gender, level, type, number, species and ID.
- **A team photo closes it**, in place of the player's lone panel: the party and the player together, then the player's name, "Champion", the play time, the badges and the Pokédex count. The bar shows which entry it is ("No.3").
- **The PC's viewer** opens each team on its photo. A walks its Pokémon one by one, START goes to the next team and B leaves, as today.

The mock-ups are drawn at the game's resolution with Polished's font and pictures and the cart's small font (`moment-screens/mock.py`, which reuses `party-summary/mock.py`).

## Decisions

Say so to change one.

1. **The engine's screens stay and keep their logic.** Phases, timings, sounds, music, the save's write, the evolution's arithmetic and the trade's script are the engine's. The cart replaces each screen's `drawPanel` (and the few draw helpers under it) and adds one closing phase per screen. Nothing in the engine is edited.
2. **The animations are not redrawn.** Same pictures, same frame counts, same swaps and scrolls. Only what is behind and around them changes.
3. **The second question when saving goes.** The cart tells the save screen no file exists, so the "already a save file" step never runs. There is one file and it is always the player's own.
4. **The save question is the screen's own two buttons**, not the text box's yes/no: "Save the game?" with "A Save" and "B Cancel". Up, down, left and right still move between them and A takes the lit one, so the engine's input is unchanged.
5. **Continue loads on one press.** The card is the summary the second press used to show. The autosave offer keeps working: it is asked on that same press.
6. **The main menu keeps the engine's list and its order** (Continue, New Game, Options, Exit, plus any row another mod adds through `ui.title_menu.items`). Only the drawing changes: the first row is the card, the rest are buttons in rows of three. Up and down walk the list as today; left and right do the same inside a row of buttons.
7. **The file card's place** is the name the map shows on its sign (`MapSignBanner`'s source); a map with none shows nothing. Eggs in the party show the egg's mini.
8. **The version is printed** in the main menu's corner (the cart's own version). The standing rule asked for it on the title screen once public; this is the cheap half of it and can be taken out.
9. **The evolution's card comes last**, after the move learning, so it can list what was learned. It reads the stats before and after the engine's own commit; it changes nothing.
10. **The hatch card comes at the end of the animation**, before "came out of its egg" and the nickname question, which stay the engine's.
11. **"Egg moves: n"** counts the newborn's moves that are in its species' egg move list (the list `DayCare` and `EggTutor` already read). The line is left out when there are none.
12. **The trade's card is the same for the Wonder Trade**, with "Wonder Trade" in place of the partner's name when there is none.
13. **The Hall of Fame card shows only what an entry stores**: species, nickname, level, ID, gender and shiny from its DVs, form. Where it was met is not stored and is not shown.
14. **The team photo replaces the player's panel** at the end of the induction (the slide-in of the player's back and front pictures before it stays). It stays up until A or B, as the panel does today.
15. **The photo places up to six pictures** in two rows around the player, back row first, in party order; fewer Pokémon are centred. Pictures overlap on purpose.
16. **One colour per moment**, used for the bar's tile and the stage's tint: blue for save, gold for the main menu and the Hall of Fame, purple for evolution, green for the egg, teal for a trade.
17. **Outside the 160 px (widescreen)** the stage's tint or the paper colour continues, as the summary does.
18. **No option to get the old screens back.**
19. **Not in this plan**: the trade conversation's text (already a card), the credits, the diploma, the title screen itself, new sounds or music.
20. **Four PRs**, in the order the screens are seen: save and continue, evolution and hatching, the Hall of Fame, the trade.

## Design

### Shared pieces

`ui/MomentView.lua` (new, pure but for its `draw`), in the draw-list format `MonCard` already defines:

- `MomentView.bar(out, moment, note)`: the 20 px dark bar, the moment's tile (five new glyphs in `BagIcons`: disk, double arrow up, egg, swap, crown; the main menu reuses the house), a right-aligned note in the bar's dim ink.
- `MomentView.stage(out, colour)`: the tint from y 20 to 97, the white spotlight, the shadow under the picture's feet. The picture's place moves from the engine's (56,16) to (52,30) through each screen's own picture call.
- `MomentView.portrait(out, x, y)` and the result card's frame: `SummaryView.portrait`'s box, rules at y 88 and y 123, a footer with "A Next" in orange.
- `MomentView.COLOURS`: the five moment colours.

`ui/FileCard.lua` (new): `FileCard.view(save, data)` answers `{ name, place, badges, caught, hours, minutes, party = { species, form, egg }, picture }` from `Save.summary` plus the party and the map's sign name; `FileCard.layout(view, opts)` answers the card's draw list (`opts.lit` for the orange outline and "A Play", `opts.saved` for the pill). The card is 152x70 at (4,24): the picture's bust 44x44 at (9,29), the name in the 8x8 font at (58,29), the place and the three rows in the small font from y 40, a rule at y 76, minis 16 px apart from x 9 at y 77.

### PR 1: save and continue

- `ui/SaveView.lua`: wraps `SaveMenu.new` (passes `existed = false`), replaces `SaveMenu.drawPanel` with bar + file card + the question card (y 98 to 140: the question in the 8x8 font, two buttons 16 px high; during `saving` and `done` the engine's two lines as today). `SaveMenu.dockClipRow` and `dockSelf` are checked against the new layout so the map behind still shows in the gaps.
- `ui/TitleView.lua`: replaces `MainMenu.drawPanel`; wraps `MainMenu.choose` so "continue" calls the same code the confirm phase's A does. `Autosave.patchTitle` moves its check from "A during confirm" to that same call, so the offer is asked once, on the first press. Wraps `MainMenu.update` to map left and right to up and down while a button row is lit.
- Tests: `tests/polished_cart_filecard_test.lua` (view from a save with a full party, an egg, no party, a map with no sign; layout lit, saved, plain), `polished_cart_saveview_test.lua` (no overwrite phase with a file present; A saves, B and Cancel leave; the pill only after a successful write; a failed write shows the engine's message and no pill), `polished_cart_titleview_test.lua` (one press continues; the autosave question on that press; no save: no card, New Game lit; a hooked extra row drawn as a fourth button; left and right inside the row). Drivers: `autosave` and `boot` rerun, a new `save` driver with screenshots of the three save states and the menu with and without a file.

### PR 2: evolution and hatching

- `ui/EvolutionView.lua`: replaces `EvolutionAnim.drawPanel` (bar, stage, the engine's `drawPic` and `drawBalls` at the new origin, the text box as it is). "B Stop" shows while `cancelPressed` can still act (the `flash` phase and before) and never on a forced evolution (`self.force`), which B does not stop. Wraps `commit` to keep the stats before and after, and `setPhase("done")` to show the `card` phase first when `evolved` is true; A or B then runs the original `done`. `EvolutionView.card(view)` is the pure layout: stats in two columns of three (label grey, value, gain in green; a stat that went down in red), moves learned joined with commas and cut with "..".
- `ui/HatchView.lua`: replaces `EggHatchAnim.drawPanel` (bar, stage, pic and shell sprites at the new origin), wraps `finish` to show the `card` phase first. `HatchView.card(view)`: the summary's Info pieces (`SummaryView` nature line, `MonCard` type pills, ball, gender, star) plus the four moves in two columns.
- Both cards are drawn with the picture `Sprites.pic` gives for that Pokémon's form and shiny state, as the summary does.
- Tests: `polished_cart_evolutionview_test.lua` (stat gains from a before and after pair, a lowered stat, no card when stopped, moves learned listed and cut, the hint's phases), `polished_cart_hatchview_test.lua` (nature with and without a raised stat, egg move count, none, shiny, two types). Drivers: `evolve` rerun with screenshots of the stage, the flash and the card; the day-care driver's hatch with the card.

### PR 3: the Hall of Fame

- `ui/HallView.lua`: replaces `HallOfFame.drawMonPanel` (bar with the count, gold stage, the engine's scrolled picture, the card in the text box's place) and `drawPlayerPanel` (the photo). The slide phases (`backpic`, `frontpic`, `playerBack`, `playerFront`) draw on the stage with no card. `HallView.photo(team, player)` answers the six places and the caption; the pictures are clipped to the frame.
- The viewer (`mode` other than induct): entering a team sets a `photo` page before its first Pokémon; A from the last Pokémon returns to the photo. The header's "n-Time Famer" becomes the bar's "No.n".
- The existing cart wraps on `HallOfFame.new` (`NewGame`: the player's picture; `Forms`) stay and feed the photo.
- Tests: `polished_cart_hallview_test.lua` (card from a stored entry, shiny and gender from DVs, a form; photo places for one to six Pokémon; viewer paging: photo, six mons, photo, next team). Drivers: `hall`, `hall2` and `finale` rerun, with screenshots.

### PR 4: the trade

- `ui/TradeView.lua`: replaces `TradeAnimView.drawPanel`'s frame (bar with the partner's name, paper colour) and `drawStats` (the two panels as cards: name, level, gender, OT and ID in the small font); the tube, ball, poof and Game Boy drawing is not touched. Wraps `finish` to show the `card` phase first; skipping with B goes straight to the card. `TradeView.card(given, received, partner, line)` is the pure layout: two cards 72x101 at x 4 and x 84, the arrow between them, the farewell line and "A Next" at y 132.
- `WonderTrade.lua` passes its own partner label.
- Tests: `polished_cart_tradeview_test.lua` (card with and without a held item, a nickname of ten letters cut to the card, Wonder Trade's label, skip leads to the card). Drivers: the area driver of an in-game trade (Goldenrod) and `wondertrade`, with screenshots.

### What is checked first in each PR

- That the engine calls `drawPanel` from both `draw` and `drawWidescreen` on that screen (it does on all six at v0.4.7), and that 3D mode does not draw these screens another way.
- That each wrap has an explicit place in `HookOrder` or goes through `Patch.wrap` on the screen's table, since `NewGame`, `Forms` and `Autosave` already patch two of them.

### Tests and drivers during the playtest

No full battery while I am playtesting: each PR runs its unit tests and the drivers named above, and ships a zip built from current `main`.

## The PRs

1. **Save and continue.** `MomentView` (bar, colours), `FileCard`, `SaveView`, `TitleView`, the autosave offer on the first press, the version in the corner.
2. **Evolution and hatching.** `MomentView.stage` and the result card's frame, `EvolutionView`, `HatchView`.
3. **The Hall of Fame.** `HallView`: the card, the photo, the viewer's photo page.
4. **The trade.** `TradeView`: the panels and the closing card, the Wonder Trade's label.

## Changes while coding

### PR 1: save and continue

- **No version on the main menu** (decision 8 dropped). My standing rule puts the version on screen once the game is public; the coordinator relayed it when the coding started. `tests/polished_cart_titleview_test.lua` checks the menu's code has none.
- **The autosave's question moved into the main menu's press.** `Autosave.patchTitle` (a wrap of `MainMenu.update` on the confirm panel's A) is gone: `TitleView` wraps `MainMenu.choose` and calls `Autosave.continueOffer`, so the question is asked on Continue's one press, and `Autosave.newerFor` gives the grey line. One owner for Continue, so no wrap order to keep between two modules.
- **The place**: the map's landmark name with only `SPECIAL_MAP` left out. `MapSign`'s other no-sign landmarks (a gate, the Radio Tower) still name a real place, so the card shows it.
- **The autosave's line** sits 10 px under the last row of buttons (y 127 with the four engine rows) and is left out when a mod's rows push a second row of buttons too low for it.
- **The bust** is the top 44x44 of the player's front picture (`battle/trainers/cal.png`, `carrie.png`, `jacky.png`, as the Hall of Fame's), cut 6 px in, with the box's panel colour as the picture's white.

### PR 2: evolution and hatching

- **One test file** for both cards, `tests/polished_cart_evolutionview_test.lua`, and a new driver `hatch.lua` (the world's HatchEggs on a Togepi egg with an egg move) in place of the day-care driver's hatch, which needs the story up to Goldenrod.
- **The stage** is the moment's colour mixed 5 parts white, the spotlight a white ellipse clipped to the stage, the shadow the colour mixed 2 parts white. The evolution's picture moves by (-4, 14) and the hatch's by (-4, 6), egg and newborn alike, so the engine's places between them are kept.
- **The newborn's card** reads the summary's own pieces (`Summary.traitsView`: nature, ability, types, where it hatched) and `EggTutor.eggMoves` for the egg move count. It is shown before the engine's `finish`, so the world's "came out of its egg" and the nickname question follow it unchanged.
- **The evolution card's "evolved!" mini** is the record that walked in (the old species), drawn as the party menu draws its minis.

### PR 3: the Hall of Fame

- **A new driver**, `halloffame.lua`, in place of `hall`, `hall2` and `finale`: those three are the Battle Hall and the rivals' finale, not this screen. It inducts a six-Pokémon team on the screen alone and then walks the PC's viewer over two teams; `league.lua` still runs the real ceremony.
- **The caption is kept on the entry.** An entry stores only its Pokémon, so the photo's name, time, badges and Pokédex count would have been today's in the viewer. `Core.buildParty` is wrapped to keep them (`entry.cartPlayer`) when the team is inducted; an entry without one shows the name alone.
- **The slides keep their sideways scroll only.** The engine's back picture comes in from the screen's foot (hSCY $d0); on the stage it slides across at the stage's height, cut to the stage. Pictures move by (4, -10) for a front picture, (4, -18) for a back one and (-44, -10) for the player's, so all stand on the stage's shadow.
- **The player's pictures are opaque** (white background), so the photo and the player's slide draw a copy with the white reached from the edges made clear, through the player's palette.
- **The bar** counts "1/6" on every Pokémon, in the viewer too, and shows "No.n" on the photo. The dex number is the species' own (national), as the engine prints it.
- **Fewer than six**: one Pokémon stands beside the player; from two, the first and the last stand in front and the rest behind, up to 64 px apart.

### PR 4: the trade

- **B skipping is new.** The plan said "B still skips it", but the engine's trade screen reads no input (its comment says the cart has no skip). B now goes straight to the closing card; A or B on the card carries the conversation on.
- **The farewell line is the game's own** ("Take good care of Machop."), from the engine's `take_care` text, which names the species; ours ("Take good care of Muscle!") is only the fallback when that text is missing.
- **The scene moves 4 px down** so the bar covers none of the picture, the tube or the ball. The cable pans stay at the engine's places, because their strip already ends at the screen's foot; only the Game Boy's top edge sits under the bar.
- **The stats panel** is a 112x40 card at (24, 82): name, number, level and gender, OT and ID. It slides with the engine's window offset.
- **A new driver**, `trade.lua` (Mike's trade on the screen alone, then B to skip), as no driver reached an in-game trade; `wondertrade.lua` now checks and shoots the card under the "Wonder Trade" label.

