# Plan: the Pokégear as an app

Written 2026-11-17 from a brainstorm. After the five cards were redesigned, I asked whether the icons at the top should change or be shown another way. The brainstorm offered a strip of tabs, a carousel, a minimal touch and one colour per card; I then proposed making the gear look like an app, with buttons, and chose **the app look** (11:41 UTC) with the counts as **red notification bubbles**. No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at b030337 (gen1recomp v0.4.7, Polished Crystal 3.2.3). It builds on `pokegear-clock-plan.md` (the home card), `pokegear-phone-plan.md`, `pokegear-agenda-plan.md`, `pokegear-map-radio-plan.md` and `phone-menu-plan.md` (the START menu as a phone, whose app tiles this plan reuses).

## Where we are

The strip is `strip()` in `cart/runtime/ui/Pokegear.lua`: the ROM's four 16x16 icons and the cart's AGENDA icon, with the ROM's arrow sprite under the open card's icon.

What is wrong with it:

- **The open card is hard to tell.** The five icons weigh the same; only the arrow says where the player is, and on the map card it covers 13 px of the map.
- **The first icon is wrong.** It is Crystal's "leave" arrow, and since the home card that card is the gear's home.
- **The strip says nothing.** The counts of what waits are on the home card only, as three numbers nobody can press.
- **It does not look like the phone it is opened from.** The START menu is a phone with coloured app tiles; the gear, one of its apps, opens as Crystal's orange strip.

## What the player gets

- **The home is the launcher.** The row of three counts becomes a dock of four app buttons, in the START phone's style: Map, Phone, Radio, AGENDA. Left and right move a cursor over them and A opens the one under it.
- **Red bubbles, as a phone's notifications.** A button with something waiting has a red bubble with its number on the corner: the phone's contacts with a rematch, an item or news, and the AGENDA's rows left to do. No bubble when there is nothing.
- **Inside a card the strip is a title bar**: the app's button at 16 px, its name in the game's font, and at the right what the card has there today (the region, the signal bars and "SELECT: Info", the AGENDA's pages). The arrow sprite goes, so nothing covers the map.
- **The home's bar** says "Pokégear" (with the ROM's two-tile "Poké") and the weekday.
- The sky, the bar of the day, the clock and the two countdowns of the home are not touched.

The mock-ups repaint only the strip and the dock over real screenshots, at the game's resolution. The buttons' drawings are a first draft made from today's icons; the mock-up's title says "Pokegear" because its font sheet lacks the ligature.

## Decisions for me

Each has the plan's proposal; say so to change one.

1. **Left and right still change card inside a card, and B still closes the gear.** Only the home changes: there left and right move the dock's cursor and A opens. Left on the first card goes back to the home, as today. The other way (B goes back to the home, B again closes) is closer to a phone but costs one more press every time the gear is closed from a card.
2. **The map's button has no bubble.** Its number today ("5 today") counts the day's marks on the map, which is not something waiting for the player; as a red bubble it would be lit every day. The map card's own bar keeps saying it.
3. **The AGENDA's bubble is the rows left to do on the You page**, the number the home shows today. It will seldom be empty (missions, the daily gift). If that reads as noise in the playtest, the fix is to count only what ends today; not in this plan.
4. **The dock opens on the card the gear was last closed from** (the engine already remembers the card; the home is where it opens). The first time, on Map. *Changed 2026-11-25: gpicart asked for the first card every time, so the dock opens on Map (the first owned).*
5. **A button shows only for a card the player owns.** The four places are fixed, so a card not yet received leaves a hole, and the cursor skips it.
6. **The cards do not move up.** The 8 px under the bar that the arrow used stay black on the box cards; using them means laying every card out again, which is not this plan.
7. **The Fly screen and the town map are not touched**; they have no strip.
8. **No option to get the old strip back**, as on the other cards.
9. **Two PRs**, the title bar first.

## Design

- **The buttons** are drawings in `ui/PhoneIcons.lua`'s format (sixteen strings of sixteen, one colour) in a new `ui/GearApps.lua`: `map`, `phone`, `radio`, `agenda`, each with its colour, none the START phone's blue of the Pokégear app next to its neighbours' colours. They are drawn with the START phone's tile painter (`PhoneIcons.image`), at 20 px on the dock and at 16 px on the bar, so the two phones cannot drift apart. The ROM's icon tiles and the cart's AGENDA tile stay loaded (the map card and the AGENDA use `PG.AGENDA_TILE`'s neighbours) but the gear no longer draws them.
- **The title bar**, `GearApps.bar(card, name)`, replaces `strip()` and the arrow's `twoByTwo` in `drawPanel`: the tile layer's first two rows are black, the button and the name are drawn in pixels after `screen:render()`, as the cards' bodies are. The name is the game's font through the tile layer (`screen:print`), so it is the same text as everywhere. Names: "Pokégear", "Map", "Phone", "Radio", "AGENDA" as the cart already writes it.
  - `MapBar.frame(stripEnd)` gets the bar's end in place of the last icon's edge.
  - The right half is each card's own and is not moved: `GearHome.WEEKDAY_X`, `MapBar.STRIP_X`, the phone's bars and hint, `AgendaList.strip`. The longest name, "Pokégear" (6 tiles after the 16 px button, to x 68), ends before the first of them (x 84).
- **The dock**, in `ui/GearHome.lua`: `GearHome.view` answers `dock = { { card, x, bubble, on } }` in place of `counts`; `GearHome.draw` paints the buttons, the cursor (the START phone's 1 px outline) and the bubbles. A bubble is a red pill with a white edge and the number in the small font; above 99 it says "99".
  - `state.homeCounts` keeps `calls` and `todo` as they are and drops `today`.
  - The cursor is `gear.polishedDock`, a card id; it starts on the card the gear's saved card names, or the first owned.
- **Input**, in `PG.applyClose`'s `clock` branch: left and right move the cursor over the owned cards (no wrap), A calls `switchCard` with the cursor's card, B, START and SELECT close as today. The other cards' branches are not touched; a step left from the first owned card lands on the home with the cursor on that card.
- **The home's log line** names the dock ("home: Tuesday 10:00 AM Day, Evening in 7h 00m, calls 3, to do 6, dock phone").

### Drivers and tests

- Unit tests without the ROM: the dock's rows with every card, with a card missing (the hole, the cursor's skip) and with only the AGENDA; the bubbles at 0, 1, 99 and 100; the cursor's moves at both ends; the bar's end for every name against the right halves' x.
- `tests/polished_cart_gearhome_test.lua` and `polished_cart_pokegear_test.lua` updated: `counts.today` gone, the dock asserted.
- `cart/tests/drivers/pokegear.lua`: from the home the driver now presses A on the dock (a helper `L.gearOpen(game, card)` in `lib.lua` that moves the cursor and presses A), then pages with right as today. `agenda.lua`, `radio.lua`, `mapmarks.lua` and `phone.lua` reach their cards through the same helper where they start from the home.
- Screenshots of the home and of each card's bar in the driver.
- No full battery while I am playtesting: the unit tests and the `pokegear`, `phone`, `agenda`, `radio` and `mapmarks` drivers.

## The PRs

1. **The title bar.** `ui/GearApps.lua` with the four drawings, the bar on the five cards, the arrow gone, `MapBar.frame`. The home keeps its three counts, drawn with the new buttons.
2. **The dock.** The cursor, A opens, the bubbles, `today` dropped, the driver helper.

The map's "Today" panel (PR 3 of `pokegear-map-radio-plan.md`, `ui/MapToday.lua`) merged while this plan was written (main e06ecb9); the code starts from there, and the `maptoday` driver joins the ones to run.

## Changes while coding

- PR 1: the bar's name is drawn in pixels with the game's font (`Chrome.printThrough`, as the cards' bodies), not with `screen:print`: at x 20 it does not sit on a tile column. Same font, same "Poké" ligature.
- PR 1: the Map button is a map pin, not a folded map: the START phone's own Pokégear app is already a folded map, and two equal drawings would mix the gear with one of its cards.
- PR 1: `PG.ICONS` and `PG.CARD_INDEX` are gone with the strip and the arrow; the AGENDA's tiles stay loaded at `PG.AGENDA_TILE`. The map's frame line starts after the button (`GearApps.bar(card).lineFrom`, x 17).
- PR 2: the engine does not keep the card between two openings (`cardIndex` starts at 1), so the dock's memory is the cart's: `save.gleamingGearDock`, written when the gear closes (the open card, or the dock's cursor when it closes from the home).
- PR 2: the dock's buttons sit at x 16, 52, 88, 124, y 116 (20 px), under a rule at y 113; a bubble's left edge is 6 px inside the button's right edge, 4 px above it.
- PR 2: besides the drivers the plan names, `fieldmoves`, `kanto` (the flute, a library), `lavender`, `news`, `outbreak` and `shamouti` paged right from the home and now go through `L.gearOpen`. `outbreak` fails on `main` too, before this PR ("Oak names the outbreak first"); not this plan's.
