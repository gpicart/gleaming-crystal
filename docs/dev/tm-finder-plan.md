# Plan: the TM Radar, a list of the TMs I am missing and where they are

Written 2026-11-24 from a brainstorm. I asked for something like a "TM Finder" that tells on which route or in which place each TM I do not have is. The brainstorm checked how the game knows where TMs come from and proposed five points; I took all five at 13:56 UTC. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

Two PRs and an optional third. The plan is written on `main` at b5bc0e2.

## What was checked before planning

**TMs are flags.** A TM is never used up, so a TM I hold was picked up once and a TM I lack is still wherever the game put it. A missing TM's sources are, with few exceptions, all still there.

**The house's TM counter sells every TM.** The basement counter (four badges, ¥40,000) lists all 75 TMs, growing with the badges (`docs/extras.md`). So this feature does not answer "can I get this TM at all": it answers "where is it for free, or earlier". The list names the counter as the last resort.

**The sources can be read from the ROM, with no table written by hand:**

- **Balls.** A TM ball is a map object whose quantity is 0 (`Items.placeOnMaps` already tells them from item balls and key item balls).
- **Gifts and leaders.** `givetmhm` and `verbosegivetmhm` commands in the cache's `scripts.lua`, each script owned by a map (`src/polished/Scripts.lua` keeps the operands).
- **Shops and prizes.** The mart lists the cart already reads (`Items.lua`): the TM counters of Goldenrod's 5F and Celadon's 3F (16 TMs with a price), the BP mart, the Game Corners' prize lists.
- **The cart's own.** The Orange gyms give their TM from cart code (`OrangeGyms.lua`), and the house's counter is the cart's: these few go in a short table next to the reader.

**The bag.** The TM/HM pocket is the engine's `PackMenu` drawn by `ui/BagView.lua`, with `TmPocket.lua` on top. It lists only the machines I hold. The bag already has a START menu (View).

**The info unlocks plan** (`info-unlocks-plan.md`, approved today) hands seven key items from story characters and has one function, `InfoUnlocks.has`, and one option, INFO Story/All. Falkner and Bugsy give nothing in it.

**CASUAL** is about money only.

## The decisions

1. **It lives in the bag's TM/HM pocket**, as a second list, "Missing", reached from the pocket's START menu (the row is named Missing or Owned, whichever the pocket is not showing). No new screen and no item that is used.
2. **A row per missing TM**, in number order: the machine's number and move as in the owned list, drawn in the pocket's grey, and under it the best source in the small font, as "Goldenrod Gym - Leader" or "Route 34 - Ball". The move's description stays where the pocket shows it, so the list also says what I am missing, not only where.
3. **The kinds of source**: Ball, Gift, Leader, Prize (with its cost in coins or BP), Shop (with its price), and the house's counter ("Your TM counter", with the badge count it appears at). The best source is the first in that order; among equals, the one in the earliest map by the story's order.
4. **A on a row opens a box with every source of that TM**, one a line. Nothing can be done from the list: no USE, no GIVE.
5. **The place is a name, never a tile.** A map inside a town reads as the map's own name ("Goldenrod Dept. Store 5F"), as the map's sign would.
6. **Kanto is hidden until I am there.** A source in Kanto, or on the islands reached only after it, reads "In Kanto" until the save has reached Kanto, then as any other. Johto's are exact from the start. INFO All shows every place.
7. **It is the eighth item of the info unlocks: the TM Radar, from Bugsy.** A key item, handed right after his TM, with the same rules as the other seven: `InfoUnlocks.has(save, "TM_RADAR")`, held or INFO All; granted on load to a save that already has the Hive Badge. Without it the pocket's START menu has no Missing row. The name fits the 12 letters; I can rename it in the review.
8. **CASUAL changes nothing here.** INFO All is the switch for seeing everything.
9. **HMs are left out** (the story hands them, and Free HMs has its own rules), and so are the tutors (the Tutor Master covers them).
10. **A test keeps the list honest**: every one of the 75 TMs has at least one source that is not the house's counter, or is named in a short allow list with the reason. The first run's report goes in the PR so I can read all 75 lines once.
11. **The engine is not touched.** Everything is in `cart/`.

## The PRs

### PR 1: the sources

- `TmSources.lua` (new): reads the maps' TM balls, the scripts' `givetmhm` and `verbosegivetmhm`, the TM marts, the BP mart and the prize lists; adds the cart's own table (the Orange gyms, the house's counter); answers `TmSources.of(machine)` as a list of `{ kind, map, cost }` in the order of decision 3, and `TmSources.best(save, machine)`. Built once when the cart starts, from the cache as it is: no cache format change unless the scripts' owner map turns out not to be in it.
- A leader is told from a gift by the map being a gym.
- `tools/tm_sources_report.lua` (new): the 75 lines as text, for the PR and for later checks.
- `tests/polished_cart_tmsources_test.lua` (new): the kinds on hand-made maps and scripts, the order, decision 10 over the real cache.

### PR 2: the TM Radar and the Missing list

Comes after the info unlocks' PR 1, which brings `InfoUnlocks.lua`.

- `Items.lua`, `InfoUnlocks.lua`: the eighth row, Bugsy's gift step, the grant on load.
- `TmPocket.lua`, `ui/BagView.lua`: the START row, the Missing list's rows and their second line, the box of decision 4, "In Kanto".
- `Guide.lua`, `README.md` (the "Information you unlock" table), `CHANGELOG.md`, `docs/extras.md`.
- Tests: the unit tests of the pocket with and without the item, a held TM leaving the list, the Kanto rule both ways. A driver case in the bag's driver: Bugsy's gift, the list opened, a ball picked up and its row gone. Captures of the list and the box for the review.

### PR 3, optional: the mark on the Pokegear's map

Only if I ask for it after playing with PR 2, and after the free cursor's Fly PR (#627) is merged. From the box of decision 4, a row "Show on map" opens the Pokegear's map with the cursor on the source's place. Kanto's hidden sources offer no such row.

## Tests

Per PR: the unit tests and the drivers named above. No full battery unless I ask.

## Out of scope

- Hidden items, Berries, key items or any other item's whereabouts.
- A marker on the tile, or a path to it.
- Telling which HM or badge a place needs.
- Changing where any TM is, or the counter's prices.

## Changes while coding

PR 1:
- **The story's order is the landmark's number**, the order Polished numbers its places in, with Route 26 to the Indigo Plateau moved before Kanto. No hand-written order of maps.
- **Regions by landmark**: Kanto from Pallet Town ($44) except the road to the League ($7b-$7f), the Orange islands from Shamouti ($82). PR 2 hides both until Kanto is reached.
- **Place names from the map's id** with a short table of words ("Dept.", "Pokémon Center", "Dragon's"), so a few read plainly ("Celadon Mansion Roof House", "Mount Mortar 2F Inside").
- **Clair's TM counts as a leader's** though the Dragon's Den is no gym (`TmSources.LEADER_MAPS`).
- **A TM mart's clerk is often the command itself** (an `OBJECTTYPE_COMMAND` object), not a script: both are read.
- The first report: every one of the 75 TMs has a source besides the house's counter, so the allow list is empty.

PR 2:
- **The START rows are Need and Have**, not Missing and Owned: the bag's START box is four letters wide (`ui/PackSort.lua`), as Qty and Quit are. The open pocket's tile reads "Missing" while the list is shown, so the list still names itself.
- **The grant reads Bugsy's TM event** (`EVENT_GOT_TM69_U_TURN`, 9), not the Hive Badge, as the other seven do since the info unlocks' PR 1.
- **Kanto is reached** once any map of Kanto has been entered (`save.gleamingVisited`, by the maps' landmarks); the road to the League does not count. Before that a Kanto or island source reads "In Kanto - <kind>": the kind and the price stay, the place is hidden.
- **A missing row's card** shows the best source in ink and the move's description cut to one line, without " ...", since the owned list has it whole. The grid's footer shows the same.
- **The box** lists each place over its kind, a place and kind told once (the Celadon prize room sells some TMs twice).
- The item's picture is the Zoom Lens's, in two teals.
- The driver puts a TM in the bag by hand instead of walking to Route 35's ball: the warp onto Route 35 stalls in the driver's world setup. The item ball path is the engine's and unchanged.
