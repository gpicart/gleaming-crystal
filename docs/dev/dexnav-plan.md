# Plan: the DexNav, redesigned

Written 2026-11-17 from a brainstorm. I asked to give the DexNav the love the Pokégear, the bag and the text box got, and reported two faults: caves say GRASS, and the species WILD SCALING evolves do not show. The brainstorm offered cards, an area screen, and the area screen with a card per species; I chose **the area screen with the species card** (16:15 UTC). No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at b4a8465 (gen1recomp v0.4.7, Polished Crystal 3.2.3). It reuses the small font (`ui/SmallFont.lua`), the bag's bar and tiles (`ui/BagView.lua`, `ui/BagIcons.lua`) and the Pokédex's minis in their own colours (`ui/Pokedex.lua`).

## Where we are

The DexNav is the cart's own (Polished has none): `DexNav.lua` builds up to ten pages from the tables the encounters roll from (grass by morning, day, evening and night; surf; three rods; Headbutt; Rock Smash) and `ui/DexNavMenu.lua` prints them as text, five species to a page. (The picture is today's layout drawn again, not a capture.)

What is wrong with it:

- **Ten pages to answer one question.** "What lives here and what am I missing?" takes left and right through every page.
- **Caves say GRASS.** The title is fixed (`DexNav.TITLES`). Of Polished's maps with a land table, 78 are caves and 17 are towers, ruins or the Soul House.
- **WILD SCALING's evolutions do not show.** The scaling evolves the rare slots when the raise crosses the evolution level (`Scaling.wildEvolve`); the DexNav never asks, so it lists Rattata where the cave gives Raticate.
- **The call gives the wrong species.** Found while reading: the DexNav's call rolls as kind `dexnav`, which the scaling's hook skips, so calling a rare slot gives the species un-evolved at the scaled level.
- **Rods, Headbutt and Rock Smash can hardly be called**: the rods only while surfing, the other two never.
- **The chain is invisible.** Its rewards at 5, 10, 20 and 30 are written nowhere in the game.
- **It does not look like the screens around it.**

## What the player gets

- **The whole map on one screen**: a row per way of meeting, each with its tile and the species' minis. A caught species has a ball on its cell, one never seen is a grey shape.
- **A bar** with the place's name, the time of day shown, and how many of the map's species are caught ("6/12").
- **A footer** for the picked species: name, levels, its share on a bar, the times met, and a line when it is the day's outbreak, the chained species, or evolved by the scaling.
- **SELECT changes the time of day** of the land row (Morn, Day, Eve, Nite; it opens on now). **START calls one at random**, as SELECT does today.
- **A opens the species' card**: its picture, type, levels, the share at each time of day, the chain's count with its four rewards, and the Call button. A again calls. Left and right go to the row's other species, B goes back.
- **Evolved by the scaling**: the evolved species has its own cell with an orange mark, and the call gives that species.
- **The land row is named for the place**: Grass, Cave or Floor.
- **More can be called**: a rod when surfing or facing water, Headbutt facing a Headbutt tree, Rock Smash facing a breakable rock.

The mock-ups are drawn at the game's resolution with Polished's minis and picture and the cart's small font; the lists are Union Cave 1F's by day with the scaling near level 28 (the rods and the counts are made up). The tiles' drawings are a first draft.

## Decisions for me

Each has the plan's proposal; say so to change one.

1. **A species never seen is a grey shape and "?????"**, in the area and on its card (levels and share still show). Today every name is printed, which gives away each route on arrival. It can still be called; meeting it reveals it. I was told with the mock-ups and did not object.
2. **A caught species can be called too.** Today the call refuses it ("Already caught!"). The chain rewards meeting the same species again and again, and the DexNav is where the chain shows: refusing the call works against it. The random call (START) still picks only among the uncaught.
3. **Calling takes two presses** (A opens the card, A calls). The card is where the reason shows when the call is refused. The other way, A calling straight from the area, leaves no key for the card.
4. **Calling by what is in front** (told to me 16:20 UTC): a rod surfing or facing water, with that rod in the bag; Headbutt facing a Headbutt tree with the move usable; Rock Smash facing a breakable rock with the move usable, and the call breaks the rock. Away from them the card says what is missing ("Face a tree").
   - Headbutt's call rolls that tree's own list (common or rare), as a Headbutt on it would, so the species on the card may not be on this tree: the card then says "Not on this tree". If that reads badly in play, Headbutt goes back to look only.
5. **Only the rods in the bag have a row.** A rod the player does not have cannot be used; its row is three more cells of noise. The count in the bar counts every rod all the same, so it does not jump when a rod is found.
6. **The count** is species (a variant form on its own) over every row and every time of day of the map. When it is complete the count turns gold. No reward in this plan.
7. **The land row's name**: Cave where the map's environment is CAVE, Floor where it is DUNGEON (the towers, the Ruins' chambers, the Soul House), Grass elsewhere. Ilex Forest and Murky Swamp are CAVE in Polished's table and have grass: they say Grass (a short list, checked against the tilesets while coding).
8. **A call is only possible at the hour shown as now.** Looking at another time of day is look only; the pill marks which one is now.
9. **The Pokédex's Area page does not change.** It lists where a species lives by Polished's tables, without the scaling; a Raticate that only exists while the player's level is high is not a nest.
10. **No option to get the old screen back**, as on the other redrawn screens.
11. **Three PRs**, the rows first, so the two faults are fixed before the new screen.

## Design

### The rows (`DexNav.lua`)

- **The place**: `DexNav.landLabel(mapDef)` answers "Grass", "Cave" or "Floor" from `mapDef.environment` and `DexNav.GRASS_IN_CAVE` (decision 7). The pages keep their ids (`GRASS_MORN`...), which `ui/pokedex/Area.lua` reads; only the title changes. Titles go to Polished's mixed case.
- **Evolved rows**: with a reference, an entry of a rare slot (grass and cave slots 4 to 7 and water slot 3 by `Scaling.isRareSlot`; the last entry of a rod's, a tree's or a rock's list by `Scaling.isLastEntry`) takes `Scaling.wildEvolve(pokemon, species, level, scaledLevel, mapId, form)` as its species and keeps `evolvedFrom`. Rows group by the resulting species, so Zubat (slot 3) and Golbat (slot 5) are two rows.
  - Surf adds 0 to 4 levels, which can cross the evolution level: such an entry is split by `DexNav.surfShares()` into the species below and the one above.
  - A target without the slot's form drops the form, as the scaling's hook does.
- **The call gives the row's species**: `DexNav.roll` returns the level before the raise too, and `DexNav.call` runs the rare entries through `Scaling.state.wildEvolve`, so species, level and the "scaled from" mark match a walked encounter. Caught, the chain's star, the times met and the outbreak's mark all read the row's (evolved) species.
- **What can be called** (`DexNav.callable`): the land page of the hour on foot; SURF surfing; a rod in the bag surfing or facing water; HEADBUTT facing a Headbutt tree and ROCK_SMASH facing a breakable rock, each with its move usable by the rules of `FieldMoveRules.lua`. The facing checks are the ones the A press uses; their entry points are found in PR 1. Headbutt and Rock Smash calls go through the engine's own tree and rock encounters (so the scaling, the chain and the rock breaking are the walked ones).
- `DexNav.refusal` gains "face" reasons and loses "caught" (decision 2). `DexNav.pickRandom` is unchanged.
- **The count**: `DexNav.completion(src, save)` builds the pages with every rod and counts distinct species and variants, caught and total.

### The area (`ui/DexNavView.lua`, PR 2)

A new `ui/DexNavView.lua` draws in pixels, as `ui/BagView.lua` does; `ui/DexNavMenu.lua` keeps the state and the keys, and its tile layout goes with its tests.

- **The bar**, 20 px, the bag's: the place's name in the small font (the landmark's name, cut to fit with `SmallFont.fit`), a pill with the time of day shown (yellow when it is now, grey otherwise), the count and a ball at the right.
- **The rows**, 20 px each, four in view, scrolling when the map has more: the way's tile (14 px, `ui/BagIcons.lua`'s format: grass, cave, floor, surf, rod, tree, rock, each its colour) and up to seven cells of 18 px. A row with more than seven species (Headbutt's two lists) continues on a second line.
- **A cell**: the mini in the species' colours (`Pokedex.miniPath`, `Pokedex.colors`; a variant form its own), a ball on the corner when caught, the orange mark when evolved, a star when chained, "!" on the outbreak. Never seen: the mini in one grey.
- **The cursor**: the bag grid's orange outline. Left and right move in the row and stop at its ends, up and down change row keeping the column (or the row's last cell). It opens on the row of where the player stands (Surf when surfing).
- **The footer**, 42 px: the name in the game's font, "Lv 27-28", the share's bar and percent, "Met ×3", one state line (outbreak over chain over evolved), and the keys ("A Card  SEL Time  START Random").
- **SELECT**: Morn, Day, Eve, Nite in a ring; it rebuilds the land row and the rods' hour-bound entries (Corsola and Staryu).
- **START**: the random call, with today's refusals shown on the footer for 60 frames.
- An empty map says "Nothing lives here." under the bar.

### The card (PR 3)

- The front picture (56x56, in the species' colours, through the Pokédex's pic loader) on a panel; a grey shape when never seen.
- The name with the orange mark, the type pills (`Pokedex.types`, the Pokédex's colours), the levels, the times met, "Caught" or "Not caught yet", "Evolved by Wild Scaling" when it is.
- **Where**: for a land species the four times of day, each with its bar and percent, the one shown in yellow. For the other rows one bar with the row's name.
- **Chain**: "Chain ×7" and four pills (IV, 2 IV, Egg, Hidden) lit from 5, 10, 20 and 30 (`DexNavChain.STEPS`), shown for the chained species; another species shows the four pills unlit and "No chain".
- **The button**: "A Call" in orange when it can be called, grey with the reason when not.
- Left and right: the row's previous and next species. B: back to the area, the cursor on the species shown.

### Drivers and tests

- Unit tests without the ROM: the label for each environment and the two exceptions; an evolved rare slot is its own row and a common slot of the same species is not; the surf's split at the evolution level; the roll of an evolved row gives the evolved species; `callable` for each stand (on foot, surfing, facing water, a tree, a rock, with and without the rod or the move); the count over every rod; the cursor at every edge and across rows of different lengths; SELECT's ring; the footer's and the card's views (never seen, caught, chained, outbreak, evolved).
- `tests/polished_cart_dexnav_test.lua` and `polished_cart_chain_test.lua` updated; the tile layout's tests go.
- `cart/tests/drivers/dexnav.lua`: Route 29 at each time of day through SELECT; Union Cave says Cave; with WILD SCALING and a high party, a rare slot shows and calls its evolution; a rod called facing water; a caught species called; screenshots of the area and the card. `outbreak.lua`, `fishchain.lua` and `qol20.lua` follow where they read the old screen.
- No full battery while I am playtesting: the unit tests and those four drivers.

## The PRs

1. **The rows.** The place's name, the evolved rows, the call that gives them, caught species callable, the calls by what is in front. Today's screen, with "Cave" in its title. A zip for me.
2. **The area.** `ui/DexNavView.lua`, the bar, the rows of minis, the footer, SELECT and START, the count, the grey shapes. A on a cell still calls until PR 3. I see the tiles' sheet before it merges.
3. **The card.** The species card and its Call button; A on a cell opens it.

## Changes while coding

PR 1 (the rows):

- **Headbutt gives the row's species, not a roll of the tree.** Decision 4 said the call rolls the tree's own list, so the species on the card could be another. The call now pins the tree's two rolls on the row: the engine's own Headbutt runs (the line, the shake, the scaling's wrap), and the species is the one picked. A species of the other list (common or rare, by the tree's place) refuses with "Not on this tree!", as the decision foresaw.
- **Rock Smash never gave a Pokémon.** Found while coding the rock's call: Polished's `RockSmashScript` reaches `RockMonEncounter` through a `callasm` the cart did not answer, and reads the mon back with `readmem` at Polished's `wTempWildMonSpecies` (01:d234), where the engine answered Crystal's (01:d22e). So every smashed rock was empty. `ScriptLink.lua` now answers the `callasm` with the engine's `World:rockMonEncounter` and moves the address; walking up to a rock gives Polished's 40 % again, and the DexNav's call pins the 40 % and the pick on the row. `RockItemEncounter` (the item when no mon comes out) is still unanswered: a smashed rock gives no item yet.
- **The reason shows on the status row.** On a page that cannot be called, the status row says why ("Face a tree!", "Need Headbutt!", "Face the water!") in place of "LOOK ONLY"; a land page of another hour keeps "LOOK ONLY".
- **The rods in the bag** (decision 5) already apply to today's screen: a rod not in the bag has no page.

PR 2 (the area):

- **The small font gains "×"** ("Met ×3", "Chain ×10" on the footer).
- **The chain and the outbreak move to the footer's state line**, for the species under the cursor ("Outbreak today", "Chain ×7", "Evolved by Wild Scaling"); the old status row's "CHAIN Pidgey ×10" and "OUTBREAK Yanma" go with the old screen.
- **Another hour than now** answers "Look only: not now" to A and START (decision 8).
- **The place's name** is the map sign's, in mixed case ("Union Cave"); the floor of a cave is not in the sign, so Union Cave 1F reads "Union Cave".

PR 3 (the card):

- **The type pills' colours are Polished's battle type colours** (`battle_ui`'s `TypeIconPals`, the colour the type icon draws in), since the Pokédex draws its types as icons, not pills; dark ink on the light ones (Electric).
- **A never-seen species' card hides its types**, as it hides its name; levels, share and the times of day still show (decision 1).
- **The way's pill on the bar** carries the way's tile and name ("Cave", "Surf", "Old Rod"); a land species' "Where" names its four times of day, another way's single bar is green, not yellow, since no hour is picked.
- **The chain's four pills are drawn from the right edge**, so "Hidden" fits.
- **On the card, SELECT and START do nothing**: the card already shows every hour, and START's random call belongs to the area. A refusal after A (the party, nothing came) shows on the button for 60 frames.
