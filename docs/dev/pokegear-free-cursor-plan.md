# Plan: a free cursor on the Pokégear's map and on Fly

Written 2026-11-23 from a brainstorm. I asked for the map's cursor to move square by square, as in HeartGold and SoulSilver, instead of jumping between fixed places. The brainstorm offered three ways to do it and I took every recommendation: a free cursor over a coverage table, START for the squares that hold several places, the same cursor on Fly, a cursor that stops at the edges, and nothing else in scope. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 919c509 (gen1recomp v0.4.7, Polished Crystal 3.2.3). It builds on `pokegear-map-radio-plan.md` (the bar, the "Today" panel) and on the Fly screen of `last-screens-plan.md` (the title and the rings), all coded.

## Where we are

- **The cursor walks a list.** Up is the next landmark of the ROM's table and down the one before (`PG.step` in `cart/runtime/ui/Pokegear.lua`, which replaces the engine's `stepMapCursor`). The order is the table's, not the map's: from a town the next press can land across the region.
- **Left and right are free.** Since the Pokégear became an app with a home screen, they do nothing useful on the map. B leaves, SELECT opens "Today", A flies when the place can be flown to.
- **Fly walks its own list**: up and down go through the visited flypoints, each with a ring on the map (`MapBar.rings`).
- **The map is 18 by 14 squares of 8 px**, 252 in all. Johto has 67 landmarks in 57 squares, Kanto 62 in 55, the Orange Islands 16 in 16. About four squares in five hold no landmark.
- **A landmark is one point.** A route drawn over four squares has its point in one of them. A free cursor that only read the points would name a route in one square of four and say nothing on the rest.
- **Twelve squares hold more than one landmark**: eight in Johto (Ecruteak's has four: the city, Bellchime Trail, Bell Tower, Burned Tower) and four in Kanto (Cinnabar's four, Lavender's three).

## What the player gets

### The Pokégear's map

- **The four directions move the cursor one square.** Holding a direction repeats: the first step at once, the next after a short wait, then fast.
- **The cursor starts on the square the player is in**, as now.
- **It stops at the map's edges.** It does not wrap round.
- **Every square of a drawn route, town or place names it.** The bar under the map shows the place's name, today's marks, the trainers and items counts and the wing exactly as now, wherever on the route the cursor is. Over sea, mountains or plain land the bar is empty.
- **A square with several places** shows the first one and "1/3" at the right of the name. START goes to the next. Most of today's twelve stacks come apart on their own, because a tower gets the square it is drawn on; START is for the ones that cannot.
- **A flies** when the place under the cursor can be flown to, from any of its squares. Nothing changes in who can fly or where.
- **SELECT still opens "Today".** Picking a row moves the cursor to that place's own square. B puts it back where it was.
- **The AGENDA's jump to the map** lands on the place's own square.
- **Hidden places stay hidden.** Navel Rock and Faraway Island before they are visited, and Kanto's places the ROM keeps out before the Hall of Fame, read as empty squares.

### Fly

- **The same free cursor**, starting on the player's square.
- **The rings stay**: one on each place the player can land on. They are now the answer to "where can I press A".
- **A flies only over a ringed place.** Anywhere else it does nothing, with the refusal sound.
- **The bar names what is under the cursor**, ringed or not.
- **The title loses its count** ("3/12" was the row of a list that no longer exists) and keeps the region's name.
- B leaves, as now.

Flying will take more presses than today: the list reached any town in a few, the free cursor crosses the map. Holding a direction is what makes up for it. I accepted this for the two screens to behave the same.

The look does not change: the cursor's sprite, the bar, the rings and the strip are the ones on screen today, so this plan has no mock-ups.

## Decisions taken in the brainstorm

1. **A coverage table**, not points only and not a jump to the nearest place in a direction.
2. **START cycles a square's places**, with "1/3" in the bar. A and SELECT keep their jobs.
3. **Fly gets the free cursor too.**
4. **The cursor stops at the edges**, holding repeats, it starts on the player.
5. **Out of scope**: the wall's Town Map (a no-op special today), the Pokédex's Area page (it has no cursor), and looking at another region from the map. The screens are 2D; the 3D view is not involved.

## Design

### The coverage table: `ui/MapCells.lua`

Pure Lua, tested without LOVE. It answers, for a region, which landmarks each square belongs to.

- `MapCells.build(map, landmarks, overrides)` answers `cells[y][x] = { key, ... }` (landmark keys, the main one first) and `home[key] = { x, y }` (the landmark's own square, from its point).
- **Built from the map's drawing at load, not stored.** The region's tilemap is already in the cache (`ui.maps[region]`). The squares whose tile is a road, a town or a place are "drawn"; a breadth-first fill starts from every landmark's own square at once and spreads over neighbouring drawn squares, so each drawn square takes the landmark nearest along the drawing. A square the fill does not reach is empty.
- **Which tiles count as drawn** is a short list of `TownMapGFX` tile ids, written by hand while coding from the tile sheet (roads, the town and city squares, the cave and tower marks, the sea routes' dotted line).
- **A hand-written overrides table per region** in the same file, `MapCells.OVERRIDES`, for what the fill gets wrong: a junction that should belong to the other route, a landmark with no drawing of its own (it keeps its own square regardless), and the stacks. An override names a square and the list of landmarks it holds. The repository only carries squares and landmark keys, nothing of the ROM's drawing.
- **The stacks.** Where several landmarks have their point in one square, the fill keeps them all in it, in the table's order (the town first). An override moves one out to the square it is drawn on when the drawing has one (Sprout Tower, the Lighthouse, the Radio Tower, Ecruteak's towers if the art allows). What is left stacked is cycled with START.
- A one-off tool, `tools/mapcells_dump.lua`, prints each region's table as a text grid (a letter per landmark and a legend). It is how the overrides are written and reviewed, and its output for the three regions goes in the PR's description.

### The cursor's state

- `gear.mapCell = { x, y, pick }`: the square (0 to 17, 0 to 13) and which of its places is chosen (1 by default). It replaces the landmark index as what the buttons move.
- `gear.mapCursor`, the landmark index every other piece of the cart reads (the bar, `MapMarks`, `DayIcons.at`, `state.flyHere`, the "Today" panel, the AGENDA's jump), is **derived**: the picked landmark of the square, or nil on an empty one. `gear:mapLandmark()` then answers nil and the view gives an empty bar; `MapBar.view` already takes an empty name, and the counts, events and wing are skipped when there is no landmark.
- Anything that used to set `gear.mapCursor` (the "Today" rows, `state.agendaToMap`, the panel's B) goes through one function, `PG.cursorTo(gear, landmark)`, which sets the square to `home[landmark]` and the pick to that landmark's place in the square.
- **Hidden landmarks** are filtered when the square is read, with the same tests `PG.step` uses today (`state.visited` for Navel Rock and Faraway Island, `PG.limits` for Kanto before the Hall of Fame), so a hidden place's squares read as empty and a stack's count leaves it out.
- `PG.step` and the `stepMapCursor` and `cursorLimits` replacements stay for the engine's own town map screen, which the cart does not open; they are no longer reached from the card.

### Input

- `PG.moveCell(cell, dx, dy)` (pure): one square, clamped to 0..17 and 0..13, pick back to 1.
- **Repeat.** A small pure helper, `PG.repeatStep(held, frames)`: a step on the press, the next after 16 frames, then one every 4. The cart's `update` replacement already owns the map card's buttons; it asks the engine's input whether a direction is held. If the engine's input only answers presses, the helper counts frames between a press and its release from the same object; this is checked first thing in PR 1.
- START on a square with more than one visible place moves the pick, wrapping.
- A, B and SELECT are untouched.

### Drawing

- The cursor's sprite is placed on the square, not on the landmark's point: the square's centre, with `PG.MAP_DY` as now. The landmarks' points sit near their squares' centres already, so on a place's own square it barely moves from where it is today.
- The player's head, the day icons and the rings keep their landmark coordinates.
- `MapBar.view` gains an optional `stack = { index, count }`, drawn as "1/3" in the small font at the right of the name, left of the wing.

### Fly

- `updateFlyMap` is the engine's. The cart replaces it for the fly picker with the same cell movement and repeat. `gear.flyIndex`, which the engine's close and confirm read, is set from the cursor: the row of `gear.fly` whose landmark is under it, or none.
- A with a row confirms through the engine's own path, so the flight, its animation and the cancelled answer on B are unchanged. A with no row plays the refusal sound and stays.
- `flyRow()` is what makes `mapCursorIndex` follow the Fly list today; with the cell in charge, the Fly screen reads the cell as the card does, and `flyRow` only answers when the cursor is on a ringed place.
- `MapBar.rings` loses its "here" ring (the list's current row); the ring under the cursor is drawn brighter instead. `MapBar.title` answers the region alone.

### Drivers and tests

- Unit tests without the ROM, on a small made-up map: the fill (a route between two towns splits at its middle, a branch goes to the nearer landmark, an unreached square is empty), a landmark with no drawn tile keeps its square, overrides (move, replace, stack), `home`, the hidden filter and the stack's count, `PG.moveCell` at the four edges, `PG.repeatStep`'s timing, the pick's wrap, `PG.cursorTo`, the bar's "1/3" and the empty bar.
- A test over the real cache when the ROM is there: in each region every visible landmark is reachable (it is the pick of at least one square), and no square names a landmark of another region.
- `cart/tests/drivers/pokegear.lua`: the cursor starts on the player's square, right moves one square, the bar keeps a route's name along its squares and empties over the sea, the edge stops it, START on a stacked square changes the name, A flies from a town's square.
- `maptoday.lua` and `agenda.lua`: the cursor lands on the place's own square, and B restores the square.
- The Fly drivers and any driver that presses up or down a counted number of times on the map move to a helper, `L.cursorTo(gear, landmark)`, which sets the cursor the way the "Today" panel does. One new check: A over an unringed place does not fly.
- No full battery while I am playtesting: unit tests and those drivers per PR.

## The PRs

1. **The coverage table and the Pokégear's map.** `MapCells`, the dump tool, the overrides for the three regions, the cell state, the movement and the repeat, START and "1/3", the empty bar, `PG.cursorTo` for "Today" and the AGENDA, the tests and drivers.
2. **Fly.** The free cursor on the Fly screen, A over a ring only, the title and the rings, its drivers. It needs PR 1.

The GUIDE's lines on the map (the cursor's buttons, "Map marks") are updated in the PR that changes each screen.

## Risks

- **The fill decides by distance along the drawing**, which is not always what the map means: a junction square, a route that bends past another town, sea routes with no drawn line. The dump is read square by square for the three regions and the overrides fix what is wrong. This is the real work of PR 1.
- **Telling drawn tiles from background** depends on Polished's tile sheet. If the roads and the land share tiles in places, those squares are written as overrides.
- **Stacks that cannot be told apart on screen** (Cinnabar's four, Lavender's three) stay on START. If "1/4" reads badly in the playtest, the fallback is a short list over the bar.
- **Fly is slower** than the list for far destinations. If the repeat is not enough, the fallback I can ask for later is a button that jumps to the next ringed place.
- **Held directions** need something from the engine's input the cart has not used on this screen. If it is not there, the repeat is counted by the cart or dropped, and the cursor moves one square a press.
- **A mod that wraps `Pokegear.stepMapCursor` or `updateFlyMap`** is no longer reached from these screens. None of the mods checked so far does.
- **Every driver that walks the map by counted presses breaks** until it moves to the helper. They are found by searching the drivers for the map card's presses before PR 1 is opened.

## Changes while coding

PR 1:

- **Left and right were not free.** The engine's map card paged the gear with them (right the PHONE or the RADIO, left the CLOCK), which "Where we are" missed. They now move the cursor, and a fresh press against the left or right edge pages as before; a held direction never pages.
- **The stacks mostly stay.** The drawing has no square of its own for most towers, so ten squares keep several places: in Johto Ecruteak (the city, Burned Tower), Blackthorn (the city first, Ice Path), Violet (Sprout Tower), Goldenrod (Radio Tower), Cianwood (Cliff Edge Gate) and Route 47 (Cliff Cave); in Kanto Celadon (the University), Lavender (three), Diglett's Cave with the Underground Path, and Cinnabar (three). What did move: the golden trees north of Ecruteak are the Bell Tower's (`TIN_TOWER`) and Bellchime Trail's, and the road's end west of Olivine is the Lighthouse's.
- **"1/3" is on the bar's second line**, at its left in orange, before the day's marks, not at the right of the name: some stacked names (Celadon University) fill the first line.
- **A landmark index written to `gear.mapCursor`** (the engine's own field) still works: it moves the cursor to that place's square once. Drivers use `L.cursorTo`.

PR 2:

- **The Fly screen of another region** (Kanto's half shown while the player is elsewhere, or the reverse) opens on the place the engine's list opened on, since the player's square is not on that map.
- **A flies from any square of a ringed place**, as on the card, not only from the ring's own square. "A Fly" shows in the bar only then.
- `Pokegear.flyRow` and `Pokegear.updateFlyMap` are replaced; `gear.flyIndex` follows the ring under the cursor.
