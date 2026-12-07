# Plan: the last old screens, redesigned

Written 2026-11-17 from a brainstorm. A second audit of the old look (main bd1ff69) found five screens that no redesign plan covers: the start of a new game (the clock, Elm's speech, the photo), the Type Chart, the Fly screen, the item PC's Withdraw and Toss lists, and the "Try again?" asked after losing to a boss. The brainstorm drew two designs for each and offered "leave it" as a third. Claude recommended A on each and me chose **A on all five** (19:50 UTC). Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at bd1ff69 (gen1recomp v0.4.7, Polished Crystal 3.2.3). It reuses the bag's bar, tiles and cards (`ui/BagView.lua`, `ui/BagIcons.lua`), the map card's bar (`ui/MapBar.lua`), the moment screens' stage (`docs/dev/moment-screens-plan.md`), the Bank of Mom's digit cells (`docs/dev/services-plan.md`), the small font (`ui/SmallFont.lua`) and the box card (`ui/BoxCard.lua`). Nothing in the engine is edited: each engine screen keeps its model, and the cart replaces its drawing through `Patch.wrap`.

## Where we are

- **The clock** (engine `InitClock`) is a black screen with salmon boxes. The hour and the minutes are two separate pickers, each followed by a yes/no.
- **Elm's speech** has Polished's blue gradient over the top three rows and the picture on white. Its text box is already the card.
- **The photo** (`ui/PhotoMenu.lua`) is the three trainer card pictures side by side under a ▼, the two not chosen faded.
- **The Type Chart** (`ui/TypeChart.lua`) is Polished's full-screen picture: 18 by 18 cells of marks, read by counting rows and columns. A or B closes it.
- **The Fly screen** (`ui/Pokegear.lua`, `view.fly`) is the old town map with the name in a bubble on top. The Pokégear's map card got its bar and thin frame in `pokegear-map-radio-plan.md`; decision 4 there left Fly "for later".
- **The item PC** (engine `ItemPcMenu`): Deposit opens the new bag, but Withdraw and Toss list four names and counts in a box, with no icon and no description.
- **The retry prompt** (`ui/Ask.lua` from `Retry.lua`) is a white screen with "Try again?" and the ROM's YES / NO box. Nothing says what either answer does, and B answers NO, which is the blackout.

## What the player gets

- **The clock**: one card with the hour and the minutes as cells, arrows on the one being set, and a tag that says Morning, Day or Night as the hour changes. Elm still talks underneath.
- **Elm's speech**: Elm, the Pokémon and you stand on a stage, the same one evolution and the Hall of Fame use. The speech itself does not change.
- **The photo**: three licences. The chosen one is raised with a gold edge and the name it comes with.
- **The Type Chart**: pick one of the 18 types and read what it hits for double, for half and not at all. SELECT turns it around: what hits that type.
- **Fly**: the map card's layout. A title, a ring on every place you can fly to, and the bar at the bottom with the place's name and today's marks there.
- **The item PC**: Withdraw and Toss are the bag's cards, with the icon, the count and the description.
- **The retry**: a card with the boss who beat you and what they had left, and two buttons that say what they do: "Try again, back to before the battle" and "Give up, black out as usual".
- Every rule stays: the clock's hours and what Elm answers to them, the speech's order, the photos and default names, the type table battles use, where Fly can take you, the PC's fifty stacks, and what a retry restores.

The mock-ups are drawn at the game's resolution with Polished's pictures and the cart's small font (`last-screens/mock.py`).

## Decisions

Say so to change one; merging this PR approves them.

**The new game**

1. **The speech keeps Polished's order and words** (`NewGame.steps` is not reordered): play style, clock, Elm, the Pokémon, the photo, the name.
2. **The clock is one card for both values.** A on the hour moves to the minutes; A on the minutes ends; B on the minutes goes back to the hour. **The two yes/no rounds go away**, and with them Elm's "What? 10 o'clock?" lines. His opening and his answer to the time ("I overslept!") stay. The cart skips the `confirm-hour` and `confirm-minute` phases by wrapping `InitClock.accept`; the engine's values, wraparound and `Clock.setTime` are untouched.
3. **The cells are 24-hour**, as the engine stores them; the tag carries the period (the engine's own thresholds: morning from 4, day from 10, night from 18).
4. **Mom's weekday wheel gets the same card** (`InitClock` mode "day"): one cell with the weekday, over the room as today, and no yes/no after it.
5. **The gradient goes.** `NewGame.drawGradient` is replaced by the stage: a tinted field, a white ellipse and a shadow under the picture. Beats without a picture show the field alone.
6. **A name tab on the speech box**: "???" while the clock is up, "Elm" from his welcome on. It is drawn by the cart on this screen only; the speech is not a script, so `ui/SpeakerTab.lua` does not see it.
7. **The photo is three licence cards** with the card picture and the default name of each (Chris, Kris, Crys). Same keys (Left, Right, A), same fade on the two not chosen, and "So this is you?" still follows.
8. **The play style screen is not in this plan**; the options plan restyles it.

**The Type Chart**

9. **A look-up replaces Polished's picture.** A 6 by 3 board of type tags, a panel under it with three lines: 2×, ½× and 0×. The d-pad moves on the board, SELECT flips between Attacking and Defending, B closes, A does nothing.
10. **The numbers come from the table battles use** (`game.data.type_chart`), read when the screen opens, never a copy in the cart. The Inverse rule of a cup is not applied: the item shows the normal table.
11. **Single types only.** What hits a Fire/Flying Pokémon for four times is not answered here; that belongs on the Pokédex entry if it is ever wanted.
12. **Three-letter tags are the cart's own table** (Nor, Fig, Fly...); the picked type is spelled whole on the panel.
13. **Polished's picture is no longer drawn.** The cache's `type_chart_ui` record stays as it is (dropping it means a cache format bump for nothing) and goes with the next bump.

**Fly**

14. **Fly takes the map card's layout**: the map shifted as on the card, the thin frame, and `MapBar` at the bottom with the place's name and today's marks and counts there. The bubble goes.
15. **The top bar is a title, not the app strip**: a "Fly" tile, the region and "5/10" (the cursor's place among the ones shown). Fly is not an app of the Pokégear.
16. **A ring on every place the cursor can stop at**, so the reachable places read at a glance. The cursor stays the party Pokémon's icon.
17. **The keys do not change**: up and down walk the places in Polished's order, A flies, B leaves. No list of places (option B of the brainstorm): the walk already is one.
18. **The wall's Town Map stays as it is** (a no-op special).

**The item PC**

19. **Withdraw and Toss draw the bag's cards** over the engine's list: four in view (the engine's window; its scroll is not replaced), each with icon, name, count and description. No pocket tiles: the PC is one list.
20. **The bar says which of the two it is**: an "Item PC" tile, a green "Withdraw" or red "Toss" tag, and the stacks in use ("5/50").
21. **The strip under the four cards is where the engine's prompts print** (how many, the refusals), as a text card only while one is up, the way the bag does it.
22. **The PC's menus are not touched**: the rows, Deposit through the bag, the Mystery Gift row and the Guide's row keep working as they do.

**The retry**

23. **A card of its own** (`ui/RetryCard.lua`) replaces `Ask` for the retry: the boss's picture, name, class and the place, how many Pokémon they had left and the HP of the one that was out. It is what the player saw a moment ago, nothing more.
24. **Two buttons with their consequence written under them.** The cursor starts on "Try again". **B does nothing**: giving up costs money and a walk, so it has to be chosen. Today B is NO.
25. **`ui/Ask.lua` stays for the autosave question** until the moment screens' plan moves that to the main menu; whichever PR lands last deletes the file.

**All five**

26. **No option to get the old screens back**, as with the other redesigns.
27. **The cart's own strings are English and its own** (the tags, "Try again", "Give up", the bar titles); the ROM's lines are read from the cache as today.
28. **Three PRs**, ordered by how often the screen is seen.

## Design

### Fly (`ui/Pokegear.lua`, `ui/MapBar.lua`)

- `PG.layout` draws the Fly view through `mapCard`'s map path (shifted map, thin frame) without the strip's icons, and no `bubble`.
- `PG.view` fills `view.bar` for Fly too: `MapBar.view(name, events, counts, false)` plus `fly = { index, total }`; `MapBar.draw` prints the "A Fly" hint when `view.fly`.
- The title is pixels over the first two rows (as `ui/GearApps.lua`'s bar): `MapBar.title(region, index, total)`, pure.
- The rings are OBJ-free: drawn in pixels after the Gbc render from `FieldMoves.flyPoints`' rows (the ones `PG.flyRange` shows), at each landmark's coordinates plus `PG.MAP_DY`.
- The player's icon and the Fly cursor take the same shift.

### The Type Chart (`ui/TypeChart.lua`)

- `TypeChart.rows(chart, type, attacking)` answers `{ double = {...}, half = {...}, none = {...} }` in Polished's type order; pure, tested against known rows (Fire, Steel, Ghost, Fairy).
- `TypeChart.move(index, key)` walks the 6 by 3 board with wraparound; pure.
- Drawing is pixels with `SmallFont` and the bag's bar; a tag's colour comes from one table of 18 colours shared with the summary's type tags.
- The `item.use` wrap and its `HookOrder` slot stay; `TypeChart.layout` (the Gbc picture) and its test are deleted.

### The item PC (`ui/PcItemsView.lua`)

- Wraps `ItemPcMenu.drawPanel`: in the `withdraw` and `toss` phases it draws the bar, four `BagView.drawCard` rows from the engine's list and scroll, and the prompt strip; every other phase goes to the engine.
- `PcItemsView.cards(menu)` answers the four rows (`id`, name, count, description through `BagView.describe`); pure.
- The quantity selector is the engine's box, already a card.

### The retry (`ui/RetryCard.lua`, `Retry.lua`)

- The `Battle.lostBattle` wrap already runs while the battle is alive: it stores `pending.card = { name, class, pic, place, left, active = { name, hp, max } }`.
- `RetryCard.step(state, pressed)` answers true, false or nil; up and down move, A answers, B is nil. The 20-frame delay before input stays.
- `Retry.patch` pushes `RetryCard` where it pushes `Ask` today; the callback is the same.

### The new game (`ui/ClockCard.lua`, `ui/PhotoMenu.lua`, `NewGame.lua`)

- `ClockCard` wraps `InitClock.drawPanel` and `accept` / `decline`. `ClockCard.cells(menu)` answers the cells and which one is hot; `ClockCard.period(hour)` the tag; both pure.
- `NewGame.drawStage(speech)` replaces `drawGradient` in the two places it is called (the speech and the photo's backdrop); the tint is one colour for the whole speech.
- `PhotoMenu.drawPanel` is rewritten; `PhotoMenu.move`, `whiten` and `run` do not change. `PhotoMenu.cards(index)` answers the three cards' rectangles; pure.

### Tests and drivers

- Unit tests for every pure function named above.
- One driver per screen that opens it and takes the screenshot the PR shows: `fly.lua`, `typechart.lua`, `itempc.lua`, `retry.lua` (a lost boss battle with RETRY BOSSES on), `newgame.lua` (clock, first line, photo).
- `tools/patch_chain.sh --update` and `--index` for the new wraps. No full battery: unit tests and these drivers, as during the rest of the playtest.

## The PRs

1. **Fly and the Type Chart.** The two seen most. Fly reuses the map card's code; the Type Chart is one file.
2. **The item PC and the retry card.** Two small screens, each on blocks that exist.
3. **The new game**: the clock card (and Mom's weekday), the stage, the photo.

Each PR ships a zip built from `main` with the PR in its name.

## Changes while coding

- **PR 1, the Type Chart's tile says "Types"**: "Type Chart" on the bar's tile left no room for the two tabs at 160 px. The tags' colours are battle_ui's, keyed `PSYCHIC` where the chart says `PSYCHIC_TYPE` (`TypeChart.colour`). The ½ is written "1/2×": the small font has no ½. The look-up no longer needs the cache's `type_chart_ui` record to load.
- **PR 2, the item PC replaces `ItemPcMenu.drawList`, not `drawPanel`**: the engine's panel then draws its quantity box, yes/no and text box over the cards as before, with no copy of that code. The Cancel row is a fifth card place ("Cancel", no count), since the engine's window counts it.
- **PR 2, the retry card is built in the `completeBattle` wrap**, not in `lostBattle`: the battle screen still holds the boss's picture and palette there (`enemyTrainerImage`, `cachedTrainerColors`). The class in front of the name is taken off ("Falkner" under "Leader"). The retry is driven by `autosave.lua` (it already loses to Falkner), not a new `retry.lua`.
- **PR 3, the clock's tag follows Polished's words**, not the engine's 4/10/18: Morning from 5, Day from 9, Evening from 17, Night from 21 (`MapPalettes.HOURS`, the same words the clock's lines print), so it says Evening too.
- **PR 3, Elm's tab rides `SpeakerTab.armed`**: the speech's lines are TextBoxes, so arming the tab before each one is enough; the clock and the photo draw theirs with `SpeakerTab.draw`.
- **PR 3, the photo's "A Choose" is in the bar** (where the moment screens put their note): in the text box it covered the question's second line. The stage's spotlight is pure white so the pics' white paper does not show as a box.
- **PR 1, Fly shows the day icons** as the map card does, under the rings; the ring under the cursor is orange.
