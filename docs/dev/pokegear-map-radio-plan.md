# Plan: the Pokégear's Map and Radio cards

Written 2026-11-17 from a brainstorm. After the phone and the AGENDA, I asked for the two cards left. The brainstorm offered one design for the map (an info bar under it and a "Today" panel) and two for the radio (a dial that shows its stations, or a list like the phone's); I chose **the map as drawn and the dial** (10:57 UTC). No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 8b191a6 (gen1recomp v0.4.7, Polished Crystal 3.2.3). It builds on `pokegear-phone-plan.md` and `pokegear-agenda-plan.md`, both coded: the small font, the list rows and the icon tiles exist.

## Where we are

Both cards are `mapCard` and `radioCard` in `cart/runtime/ui/Pokegear.lua`, laid out the way Polished's ROM does it, which is Crystal's way. The cart added the day icons and the marks to the map, and three stations to the dial.

What is wrong with the map:

- **The name plate stands where AGENDA's icon goes**, so the strip loses its fifth icon on this card only.
- **The marks are a white box on the map** ("TRAINERS 1/3", "ITEMS 0/1"), two rows of it over the south of the region.
- **The day icons explain nothing.** A sun, a crown or a drop sits by a route, and the card never says what it is; the answer is two cards away.

What is wrong with the radio:

- **Close to half the card is plain orange.**
- **Tuning is blind.** Up and down move the knob one step through dead air; nothing shows where a station is, and a region has five to seven of them on 81 knob positions.

Facts that shape the plan:

- **The map is 18 by 14 tiles in a frame one tile thick** (tile rows 3 to 16 inside rows 2 to 17). Without the thick frame there are 16 px to spare, a two-line bar.
- **The card shows the region the player stands in**, nothing else. That stays.
- **The Fly screen and the Pokédex's area map share the tilemap**, not the card. They are not touched.
- **The engine's dial is a local table** (`RADIO_CHANNELS` in the engine's Pokegear): 4.5 Oak's Talk (the Pokédex Show in the morning), 7.5 Pokémon Music, 8.5 Lucky Channel, 10.5 Buena's Password, 13.5 the Unown's station (only at the Ruins of Alph), 16.5 Places and People, 18.5 Let's All Sing, 20.0 the Poké Flute (Kanto, EXPN Card), 20.5 the Rockets' signal (near the Lake of Rage). The cart adds 11.5 CHILL CHANNEL, 14.5 BATTLE CHANNEL and 17.5 GLEAMING NEWS. `Pokegear:stations()` already answers the rows with the station each one carries here and now, which is all the new dial needs.
- **The longest name is "Buena's Password"**, 16 tiles, so the name takes a line of its own.
- **The AGENDA already opens the map on a place** (`state.agendaToMap`). The map's own "Today" panel is the same jump from the other side.

## What the player gets

### The map

- **The strip keeps its five icons.** The region's name is beside them in the small font, and "SEL: today" at the right.
- **The map itself is untouched**: Polished's drawing, the cursor, the player's head, the day icons where they are. It moves up 8 px and its thick frame becomes a thin line.
- **A bar of two lines under it.** The place's name in the game's font. Under it, in the small font: at the left what is there today, each with its icon and a word ("Sunny", "Alpha", "Yanma", "Whitney"); at the right the trainers and the items of the place with a small icon each ("1/3", "0/1"), green when complete, the star as now when both are. A wing at the right of the name when A flies there.
- **The marks' box goes**, and the name plate with it.

- **SELECT opens "Today"**: a panel over the right half with the day's marks in this region, in rows like the phone's (the icon tile, what it is, where). Up and down pick one and **the cursor follows on the map**; A or SELECT closes it with the cursor there, B closes it and puts the cursor back. With no mark today the panel says so.
- A, B, left and right outside the panel do what they do now (fly, leave, the other cards).

### The radio

- **A dial across the card** with the scale from 0.5 to 20.5 and **a coloured dot for each station that can be heard here and now**; the needle and a larger dot mark the one tuned.
- **Up and down jump from station to station.** No dead air between them. Past the last one the needle stops.
- **Under the dial, the station**: its name in the game's font; its icon tile, who is on or what it plays, and "FM 4.5" in the small font; "1 of 6 here" at the right.
- **The text box stays as it is**: the show's two lines, or the song and "A: next song" on the cart's music stations.
- **A place with no station** (none in range, which the game's maps do not have today, or the card before any is tuned) shows the dial with no needle and "No signal".
- The knob's position is still what the save keeps, so a station tuned stays tuned.

The mock-ups are at the game's resolution with the cart's small font. The stations' icons are first drafts, and the dial's drawing shows six stations where Johto has seven (the news station is missing from it).

## Decisions for me

Each has the plan's proposal; say so to change one.

1. **The secret stations get a dot when they can be heard** (the Unown's at the Ruins, the Rockets' near the Lake of Rage). The discovery by turning the knob is lost; a new dot on the dial is the hint instead. The other way is to leave them off the dial and keep fine tuning on a held button for them alone.
2. **No fine tuning at all.** With the jump there is nothing between stations to find.
3. **The marks become "1/3" and "0/1" with an icon**, no words. The words stay in the GUIDE.
4. **The Fly screen is not touched** in this plan. Its bubble could take the bar's look later.
5. **The map card still shows only the region the player is in.** Looking at another region from the card is a feature of its own, not asked.
6. **No option to get the old cards back**, as on the phone and the AGENDA.

## Design

### The map

- `mapCard` draws the town map one tile row higher (rows 2 to 15), leaves the frame's tiles out and fills rows 16 and 17 with the white tile; `strip` no longer drops the AGENDA icon. One constant, `PG.MAP_DY = -8`, moves what is placed on the map with it: the cursor, the player's icon, the day icons and their palettes' rows. The Fly screen passes 0.
- `ui/MapBar.lua` draws the bar in pixels after `screen:render()`, as the phone and the AGENDA draw their bodies: `MapBar.view(mark, icons, marks, fly)` (pure) answers `{ name, events = { { icon, word } }, counts = { { icon, text, done } }, star, fly }`, and `MapBar.draw(view)` paints it. The thin frame and the strip's two small texts are drawn there too.
- **The events' words.** `DayIcons.collect` already gives an icon and a landmark each; it gains a `word` (the outbreak's species, "Sunny" / "Rain" / "Hail", "Contest", the leader's name, "Mission", "Alpha", "Wanderer", "Rockets"). The bar shows the ones at the cursor's landmark, as many as fit before the counts and "+1" after.
- **The counts.** `MapMarks.rows` answers text rows today; it gains `MapMarks.counts(entry, visited, flag)` with the numbers, and the text rows stay for the log line the `mapmarks` driver reads.
- **Icons.** The bar and the panel use `ui/AgendaIcons.lua` (which starts from `DayIcons.ART`), with three new drawings: a trainer's cap, a ball and a wing.
- **"Today".** `gear.mapToday = { cursor, back }` while open. Its rows are `DayIcons.collect`'s, placed in the region and ordered north to south; the panel is drawn with `ui/AgendaList.lua`'s row at a narrower width. Moving the row sets `gear.mapCursor` through the same code as `state.agendaToMap`; B restores `back`. The panel sits over the right half; when the picked landmark is under it, it draws over the left half instead.

### The radio

- `ui/RadioDial.lua`, pure but for its draw: `RadioDial.view(stations, knob)` answers the dots (`{ x, colour, tuned }` for the rows with a station), the needle's x and the tuned row's block (`{ name, icon, who, frequency, index, count }`); `RadioDial.step(stations, knob, delta)` answers the next knob with a station in that direction, or the same knob.
- `radioCard` puts a text box frame at tile rows 3 to 11 where the orange was and keeps the box at rows 12 to 17 and its two lines; the dial and the block are drawn in pixels in the upper box. The knob's three sprites go.
- **Input.** The cart's update already owns the card's A and right; it takes up and down too: `self.tuningKnob = RadioDial.step(...)`, then the engine's `tuneRadio()`, so the music, the show's text and the cart's stations start exactly as they do now. On opening the card with the knob on dead air it snaps to the nearest station, since nothing else could be shown.
- **The stations' table**, `RadioDial.STATIONS`, by the engine's station id and the cart's: an icon, a colour (one of the icon palettes) and the "who" line.

| Station | Icon | Line |
| --- | --- | --- |
| Oak's Pokémon Talk | ball | Mary & Prof.Oak |
| Pokédex Show | Pokédex | mornings |
| Pokémon Music | note | DJ Ben |
| Lucky Channel | clover | DJ Reed |
| Buena's Password | key | Buena - nights |
| Places and People | pin | DJ Lily |
| Let's All Sing | microphone | DJ Fern |
| Poké Flute | flute | the song's own name |
| Unown / the Rockets' signal | eye | "???" |
| CHILL / BATTLE CHANNEL | wave / swords | the song playing |
| GLEAMING NEWS | sheet | Today's news |

  The DJs' names are checked against Polished's radio text while coding; a name the ROM does not say is left out, not invented. The Rockets' takeover of the tower keeps the engine's behaviour (every station carries their broadcast); the block then shows the name the engine gives.
- A station a mod adds through `Pokegear.stations` gets a grey dot and a default icon, as a mod's row does in the START menu.

### Drivers and tests

- Unit tests without the ROM: `MapBar.view` (no event, three events and the "+1", counts complete and not, the star, the wing), the events' words, `MapMarks.counts`, the "Today" order and the cursor's restore on B, the panel's side; `RadioDial.step` (up, down, the ends, dead air, one station, none) and `RadioDial.view` (the dots' x for each knob, the tuned one, the count), the stations' table against the ids.
- `cart/tests/drivers/pokegear.lua`: the five icons on the map card, the bar's name on Route 29, the wing over a visited town, the radio's up and down landing on stations only, "No signal" not shown in Johto.
- `cart/tests/drivers/mapmarks.lua`: the counts in the bar from the same flags; `radio.lua`, `kanto.lua` (the Poké Flute's knob) and `agenda.lua` (A to the map, then the bar's name) set the knob or the cursor themselves and keep working; any that presses up or down a counted number of times on the radio moves to a `L.tune(gear, name)` helper.
- A new `maptoday.lua` driver: SELECT, the rows against the day's seeded outbreak and weather, the cursor following, A and B.
- No full battery while I am playtesting: unit tests and those drivers per PR.

## The PRs

1. **The map.** The move and the thin frame, `MapBar`, the words and the counts, the five-icon strip, the three new icons, the drivers.
2. **The radio.** `RadioDial`, the card, the jump, the stations' table and icons, the drivers.
3. **"Today" on the map.** The panel, the cursor following, its driver.

The first two do not depend on each other; the third needs the first.

## Risks

- **Everything on the map moves 8 px.** One constant should carry it, but the cursor, the player's icon and the day icons are placed in three spots; a miss shows at once in the screenshots.
- **The arrow under the strip now overlaps the map's top-left corner** (8 px of land, no landmark in any of the three regions). If it reads badly, the fallback is the thin frame's top line 8 px lower and a one-line bar.
- **The bar is 160 px for a name, a wing, events and counts.** The longest name (16 letters) and the wing fit the first line; a place with three events and both counts needs the "+1".
- **Snapping the knob on opening the card** changes what was tuned without a press. It only happens from dead air, where nothing was playing.
- **The secret stations' dots** (decision 1) are a real change to two small discoveries of the game.
- **A mod that wraps `Pokegear.updateRadio`** for its own keys is no longer reached by up and down. None of the mods checked so far does.

## Changes while coding

- **PR 1.** The Fly sign's sprite (bottom right, over where the bar now is) is gone from the map card: the bar's wing says the same. The Fly screen keeps its bubble. `DayIcons.forGear` also answers every mark of the region with its landmark (`DayIcons.marks`), which the bar reads with `DayIcons.at` and PR 3's panel will list; `MapMarks.forGear` answers the counts after the rows. The leader's word is the leader's name ("Whitney"), from the rematch table's sprite. The strip's hint "SEL: today" waits for PR 3, which adds the panel it opens.
- **PR 2.** The hosts are the ones Polished's radio text names: Pokémon Music has two intros (`_BenIntroText3` and `_FernIntroText2`), so its line is "DJ Ben & DJ Fern"; Lucky Channel's host is "Reed" (`_LC_Text1`), not "DJ Reed"; Let's All Sing names nobody, so its line is "Songs all day"; the Pokédex Show's is "Mornings". The cart's stations read "Calm themes", "Battle themes" and "Today's news" (the song is in the text box). The snap to the nearest station happens once each time the card is shown; dead air is then only reached by setting the knob by hand, which the radio and news drivers do for their dead-air checks. Icons drawn: dex, music, clover, key, pin, mic, flute, eye; the news uses the AGENDA's sheet ("note"), the Rockets' signal and the Unown's an eye.
- **PR 3.** The panel (`ui/MapToday.lua`) is 96 px wide, more than half the map, so the side is chosen by the picked landmark's x (right half from x 80: the panel goes left); a landmark near the middle is partly under it either way, and the cursor, a sprite, stays on top. The day icons and the player's icon under the panel are hidden while it is open. SELECT opens it on the row at the cursor's landmark, or the first row (and moves the cursor there). The strip's hint reads "SEL: today", and "SEL: close" while it is open. The GUIDE's "Map marks" says SELECT lists the day's events.
