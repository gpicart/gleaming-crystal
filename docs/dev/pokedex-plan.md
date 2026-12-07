# Plan: Polished's own Pokedex

Written 2026-11-16 from a brainstorm. I asked at 15:56 UTC whether Polished Crystal should not have a Pokedex of its own, and answered the brainstorm's five questions at 16:00 UTC with "do it now, yes to everything"; the answers are in "Starting decisions". No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 4fd253b (gen1recomp v0.4.7, Polished Crystal 3.2.3).

## Where we are

The cart shows the engine's Crystal Pokedex (`src/ui/gen2/PokedexMenu.lua`, 1548 lines) with Polished's data, and patches it in four places (`PokedexMenu.update`, `drawPic`, `drawEntryBody`) for three pages of its own: the level-up moves (`ui/DexMoves.lua`), the evolution line with the Met counter (`ui/DexEvolution.lua`) and SELECT's shiny view (`ui/DexShiny.lua`).

Polished 3.2.3 does not have Crystal's Pokedex. It has its own (`engine/pokedex/pokedex.asm`, `area.asm`, `lcd.asm`, `unown_dex.asm`, about 6000 lines), and none of its layout was ported.

## What the player gets

Polished's Pokedex, screen for screen:

- **The list.** A grid of mini icons, five a row and three rows, each with its number, under a panel with the picture, the name, the two types and the footprint of the species under the cursor, and the seen and owned counts. A opens the entry, START the search, SELECT the mode menu, B leaves.
- **Info.** Height and weight, the category and the entry's text in two pages (A turns the page, for a caught species). An uncaught species shows `?????` where Polished does.
- **Bio** (caught only). Catch rate, gender ratio, base experience, egg groups, hatch rate and growth rate.
- **Stats** (caught only). The six base stats, the EV yield as dots, and the abilities, the hidden one included; A shows the next ability's description.
- **Area.** The map of Johto, Kanto or the Orange Islands with the nests, for one of eleven lists (Morning, Day, Night, Surfing, the three rods, Headbutt, Rock Smash, Bug Contest, Roaming). SELECT changes region, only to one already visited.
- **On every page of an entry:** LEFT and RIGHT turn the page, UP and DOWN go to the previous and next species, SELECT flips the picture to its shiny colours (with the Shiny Charm, as in the ROM), START goes to the species' next form, B goes back to the list.
- **Forms.** A regional or cosmetic form that has been seen has its own picture, types, stats and text, as in Polished.
- **Mode menu.** Regional order, national order, Unown Mode once the Unown Dex is unlocked, and Cancel.
- **Search.** Order (regional, national, A to Z), two types, two egg groups, body colour and shape. The list then shows only the results; B goes back to the search.
- **The Unown Dex**, with the letters caught and their words.
- **The new entry after a catch**, on the Info page as Polished shows it.

And the cart's two pages, kept as extras (see decision 1).

## Starting decisions (my call, 2026-11-16)

1. **The cart's pages stay.** Level-up moves and the evolution line become two more pages of the ring, after Stats and before Area: Info, Bio, Stats, Moves, Evolution, Area. They are shown for a seen species, as today. The Met counter moves to the Bio page's free row if one exists, and otherwise stays on the Evolution page. SELECT's shiny view stops being a cart page: it is Polished's own.
2. **Seen forms are saved from now on.** The engine keeps seen and caught by species; the cart keeps only the forms caught (`save.gleamingDexForms`). A new record of forms seen is added beside it. On an older save it is filled once from what can be known: every form caught, and every form in the party and the boxes. A variant that was only seen in an older save reads unseen until it is met again.
3. **Everything is ported**, the search and the Unown Dex included.
4. **Base stats and hidden abilities show on a caught species**, as in Polished. No option hides them.
5. **Now, inside 1.0**, not after the beta. The brainstorm advised after; I chose now.

## Design

**A cart screen, not more patches.** One new module, `cart/runtime/ui/Pokedex.lua`, with one file a page under `ui/pokedex/`, built the way `ui/Summary.lua` is: a pure `layout(view)` that returns a `Gbc.lua` screen (background, window, sprites, the HBlank rows Polished's `lcd.asm` sets), tested without LOVE, and an `apply` that registers it over the engine's `PokedexMenu` and `Gen2PokedexMenu` screens. The start menu, the new entry after a catch and Oak's rating then open it with no patch of their own.

**The four patches go away** when the new screen takes over: `PokedexMenu.update`, `drawPic` and `drawEntryBody`. `DexMoves.lua` and `DexEvolution.lua` keep their pure parts (the rows, the lines, the evolution rules) and lose their wraps; `DexShiny.lua` is deleted.

**The cart's pages in Polished's controls.** On Polished's pages UP and DOWN change species, so the two cart pages cannot scroll with them as they do today. A advances instead, as it turns the text on Info and the ability on Stats: A shows the next block of rows and wraps to the first. The bottom bar names the neighbour pages; the cart's two names are drawn with the font.

**Graphics and text come from the player's ROM** at import, like every other screen: the two tile sheets, the sprite sheet, the Slowpoke of the search, the question mark, the tilemaps and attribute maps of each screen and each region, the palettes, the regional and A-to-Z orders and the variant form table. `src/polished/Dex.lua` already reads the body data, the mini icons and the footprints. Nothing derived from the ROM is committed; screenshots go to `SHOT_DIR`. The cache version goes up once, in PR 1.

**Data the pages read** is what the game already uses: `game.data.pokemon` and `Forms.lua` for stats, types, abilities and forms; `World:wildTables()`, the fish groups, the tree and rock sets and the roamers for Area, the same tables the DexNav reads, so the randomizer, the swarms and the daily outbreak show there as they do today.

**3D.** The Pokedex is a 2D menu and the voxel mod draws the map and the battles, so they should not meet. That is an assumption: the closing PR opens the Pokedex with the 3D mode on.

## What was checked before planning

- Polished's screens, controls and page ring, read from `engine/pokedex/pokedex.asm` and `area.asm` at the v3.2.3 tag: the main loop (A, B, SELECT, START), Info (A page, SELECT shiny behind `SHINY_CHARM`, START form, LEFT Area, RIGHT Bio when caught), Bio (RIGHT Stats, LEFT Info), Stats (RIGHT Area, LEFT Bio, A next ability), the mode menu's four rows, the seven search fields (`DEXSEARCH_*`), the eleven area lists.
- The engine opens the screen by name (`Screens.push(game, "PokedexMenu")` in `StartMenu.lua`, `"Gen2PokedexMenu"` in `BattleState.lua` for the new entry), and the cart already replaces a screen through `mod.content.screens:register` (`Gen2SummaryMenu`).
- The engine's seen and caught flags are by species (`save.pokedex.seen[species]`, `.caught[species]`).
- `src/polished/Dex.lua` extracts shape, body colour, mini icons and footprints today.

**Not checked:** nothing was run. Whether the engine's `Gen2PokedexMenu` name can be registered over as `Gen2SummaryMenu` is (it is a different file); whether the cart has Polished's units option; how the Bug Contest and Roaming lists map onto the engine's tables; whether Bio has a free row for Met. Each is the first step of the PR that needs it.

## The PRs

Six, in order, for an Opus thread at medium effort. Until PR 6 the new screen is behind a developer switch (`GLEAMING_NEW_DEX=1`), so `main` keeps a whole, working Pokedex at every merge and my playtest is not disturbed.

1. **Foundations and the list** (medium-large). The extraction and the cache version; `ui/Pokedex.lua` with the list: the grid, the panel, the cursor and the scroll, the counts, the question mark for an unseen slot; the forms-seen record with its fill for older saves; the registration behind the switch. Unit tests for the extraction against the ROM, the layout, the cursor and the migration.
2. **Info and the new entry** (medium). The Info page with its two text pages, the units, SELECT's shiny colours, START's form change, UP and DOWN through species, the bottom bar; the new entry after a catch.
3. **Bio, Stats and the cart's pages** (medium). Bio and Stats as in the ROM, the ability descriptions, then Moves and Evolution in the ring with A as their scroll, and the Met counter.
4. **Area** (medium-large). The three region maps, the eleven lists, the nest sprites and their blink, SELECT's region change with the visited checks, the randomizer and the outbreak followed.
5. **Mode, Search and the Unown Dex** (medium). The mode menu, the three orders, the search screen and its results list, "no results", the Unown Dex.
6. **Takeover and close** (small-medium). The switch removed and the new screen always on; the four patches and `DexShiny.lua` deleted; `cart-seams.md`, `cart/README.md`, `docs/extras.md`, `docs/differences.md` and the CHANGELOG updated; the full battery and a zip for me.

**Tests, every PR:** unit tests of the page's layout; a new driver, `cart/tests/drivers/pokedex.lua`, that grows a case a PR (the list at three scroll positions, an entry seen and caught, a variant form, shiny, each page, each region, a search with and without results, the Unown Dex, a catch's new entry, an older save, and in PR 6 the 3D mode); and each screen compared by eye against the ROM run headless with PyBoy, at the same species.

**Runs:** unit tests and the `pokedex` driver on PRs 1 to 5, which change nothing with the switch off. PR 6 runs the full battery now, in the cloud: the drivers that open the Pokedex (`cherrygrove`, `options`, `qol`, `qol20`, `oldsaves`, `celadon`, `outbreak`, `dexnav`, `fishchain`) are updated to the new screen in that PR.

## Order with phase 38

Phase 38 (audit fixes and refactors, nine PRs) is approved and runs in other threads. I want this now, so the two run side by side, with these rules:

- PRs 1 to 5 add new files and a few lines in `main.lua` and the extractor. They leave the old patches alone, so they do not meet phase 38's `Patch` helper (its PR 2), which rewrites the wrap sites.
- PR 6 deletes four wraps. If phase 38's PR 2 has merged, it deletes them in their new form; if not, phase 38's PR 2 finds four fewer.
- Phase 38's golden driver transcripts (its PR 1) change in PR 6 for the drivers listed above, and only there. PR 6 regenerates them and says so.
- Whichever thread merges second rebases. Neither waits for the other.

## Out of scope

- Any change to the engine.
- New Pokedex features that neither Polished nor the cart has today (egg moves, TM lists, a habitat list in text).
- The DexNav, which keeps its own screen.
- An option to go back to Crystal's Pokedex.

## Risks

- **Size.** This is the largest single screen ported so far (the summary was about 1100 lines of Lua for one screen; this is seven screens). Six PRs is the estimate, not a promise; Area and the list are the two that can grow.
- **It lands during the playtest and before 1.0.** The switch keeps it out of my way until PR 6; PR 6 is the one to test by hand.
- **Older saves** lose "seen" on variants that were never caught (decision 2).

## Changes while coding

**PR 1 (foundations and the list):**

- **Registered over `Gen2PokedexMenu` only.** On a Gen 2 game the start menu goes through `Game2` (`Screens.push(self, "Gen2PokedexMenu", ...)`), and so does the new entry after a catch (`BattleState`), so one name covers both. `PokedexMenu` is not registered.
- **The VWF numbers and the minis are an overlay**, drawn over the Gbc screen, not tiles written into VRAM as `Pokedex_UpdateRow` does. The minis' line-by-line palette changes become one set of colours per mini. The four grid separators the VWF tiles carry on the number rows (x = 31, 61, 91, 121, 151) are drawn as overlay lines too. The result was compared with the ROM, run in PyBoy with the same flags as the driver: the list page is pixel-identical.
- **One ball sprite per row.** The ROM reuses one set of five ball sprites and moves it down line by line. Here each row has its own five (OAM slots 40-54, `lastSlot` 55).
- **`Gbc.lua` gains `scx` and `scy` events** (`{line, "scx", v}`, `{line, "scy", v}`) and a starting `scx`/`scy`, for `PHB_Row1`. The summary screen's `scroll` events are unchanged.
- **The forms record** is `save.gleamingDexFormsSeen[species][form number as a string] = "seen" | "caught"`, with `"1"` the plain form and Unown's letters as its form numbers, plus `save.gleamingDexFormsFilled` for the once-only fill (`cart/runtime/DexForms.lua`). The engine's species flags stay the floor: a species the engine has not seen is unseen in every form, and a species seen by a road the record does not watch (a script's `setseen`, a trade) shows its plain form.
- **The record is written behind the switch too.** `DexForms.apply` (the catch event and a wrap of `BattleState.markSeen`) runs only with `GLEAMING_NEW_DEX=1` until PR 6, so the switch off changes nothing. Forms seen during the playtest are not recorded; PR 6's fill covers the forms caught and owned, as decision 2 says for any older save.
- **The cache goes up to 32** in PR 1 with a `pokedexUi` stage (`data/generated/pokedex_ui.lua`). Later PRs may add fields to it; if one needs a new stage, it bumps the version again.
- **`main.lua` keeps `Pokedex.cache`** so the driver can build the screen with the switch off (it pushes the screen itself then), and the battery can run the driver either way.

**PR 2 (Info and the new entry):**

- **The units are a cart option.** The cart had no POKEDEX UNITS row (its `checkunits` answers imperial). A DEX UNITS row (imperial, the ROM's default, or metric) is added to the GLEAMING options' COMFORT page, active only with `GLEAMING_NEW_DEX=1` until PR 6.
- **The new entry's form** is read from the battle under the Pokedex (`enemyHudLatch.mon`, else `battle.enemy`), since the engine passes only the species. A mon not found there shows its plain form.
- **The cosmetic species** (Unown, Arbok, Pikachu, Pichu, Magikarp, from `CosmeticSpeciesAndFormTable`) are a constant in `ui/pokedex/Info.lua`; the cache's form rows do not say where the cosmetic table ends.
- **LEFT and RIGHT do nothing yet** on Info: Bio comes in PR 3 and Area in PR 4.
- Compared with the ROM in PyBoy at the same species: Info on a caught species (both text pages, imperial and metric), the next species, a seen-only species, and B back to the list. All five are pixel-identical. Shiny, START's form change and the new entry were checked by eye only: the ROM run would need the Shiny Charm, a variant seen and a catch.

**PR 3 (Bio, Stats and the cart's pages):**

- **The Met counter stays on Evolution.** Bio has no free row: Catch, Exp., Gender, Egg Groups, Hatch and Growth fill rows 5-16. Decision 1 allows for this.
- **The ring:** Info, Bio, Stats, Moves, Evolution, then Area in PR 4. RIGHT from Stats goes to Moves where the ROM goes to Area. A species that is only seen skips Bio and Stats both ways. Polished's own bars on Info, Bio and Stats stay as the ROM draws them ("Info Bio Stats Area"), so only the cart's two pages name themselves.
- **The cart's pages** use DexTilemap_Bio's header (mini, name, category, shape) and clear rows 5-16 for their rows: twelve level-up moves at a time, or eleven rows of the evolution line with "Met: N" on the last row. A shows the next rows and wraps, and a ▼ says that more follow. Their bottom bar is written in the font, white on the bar's blue ("Stats▶Moves Evo", "Moves▶Evo  Area"). Polished's font has no "→", so the evolution line uses "▷".
- **VRAM:** the gender symbols (BattleExtrasGFX at vTiles2 $7d) and OBJ bank 1 (the area tiles at vTiles3, for Stats' (A) sprite) are loaded as StackDexGraphics loads them.
- **New EXP:** Bio's "Exp." shows GetNewBaseExp's figure when the EXP option is New, as Polished does under SCALED_EXP_OPT.
- Compared with the ROM in PyBoy: Bio and Stats on Chikorita, both of Stats' A presses (abilities 2 and H), DOWN to Bayleef keeping the hidden ability, and LEFT to Bio. All six are pixel-identical. Moves and Evolution are the cart's own pages, so there is no ROM screen to compare them with.

**PR 4 (Area):**
- **The ring closes:** Evolution's RIGHT and Info's LEFT go to Area, Area's RIGHT to Info and its LEFT to Evolution (the ROM's LEFT goes to Stats, or Info when only seen; the cart's two pages sit in between).
- **The lists are the game's own tables,** read through the DexNav (`DexNav.pages` for every map with a wild list, the swarm of each map applied, the fishing swarm swapped in, the rods' Corsola or Staryu by the hour), so the randomizer and the daily outbreak show where they live. The roamers are where they are now, and the Bug Contest is the National Park. Grass and surf take the region of the map's table, the others the landmark's, as GetWildLocations and Pokedex_SetWildLandmark do.
- **Headbutt and Brick Break follow what the game rolls,** which today are Crystal's tree and rock tables: the cart routes Polished's grass, water and fishing tables but not `trees`, `treeSets` and `rocks`, so in game the headbutt trees of Polished's own maps (Yellow Forest, Murky Swamp, the coasts, Violet Outskirts) give nothing and the sets are Crystal's. The Area page shows that, not the ROM's nests. Routing the three tables is a separate gameplay fix; the page follows it with no change.
- **Nests:** one sprite each past slot 39 (the ROM multiplexes fifteen OAM slots down the screen from HBlank). The highlight on the player's map is OBJ 2, as the ROM's; it does not blink in the ROM either.
- **Gbc:** a screen can name BG rows that read their tiles from vTiles0 (`objRows`, LCDC's $8000 block). The area map's rows 2-17 are only ever shown in that mode, so a row flag is enough.
- **Timing:** PHB_AreaSwitchTileMode writes SCX 0 and SCY 9 after the nests and its busy loops, so the map shows from line 22, not line 12 (measured).
- Compared with the ROM in PyBoy: Hoothoot at night in Johto, A to the next list and back, and UP to Feraligatr ("Area Unknown", no SEL). Each differs from the ROM by 11 pixels, on line 22's edges, drawn while the scroll registers change mid-line. Headbutt differs by its nests, for the reason above.
- **Later:** the three tree and rock tables were routed (#298), and Headbutt now matches the ROM too.

**PR 5 (Mode, Search, the Unown Dex):**
- **The ROM's ranges, kept:** `.SearchOptionRanges` uses NUM_TYPES, NUM_EGG_GROUPS, NUM_BODY_COLORS and NUM_SHAPES as the count of values including "----", so the last type (???), egg group (Undiscovered), colour (Pink) and shape (Insectoid) can never be picked. Not fixed: the screen stays Polished's.
- **The search wait** is 81 updates of the screen (the ROM counts 81 VBlanks), the slowpoke changing frame every three. The static and the running slowpoke both use OAM 15-23 (the ROM's sprite anim takes the first free slots; nothing else is on screen).
- **SELECT in the Unown Dex** (with the Shiny Charm) flips the shiny colours of the letter's pic; on a letter not caught it only flips the state for the next one (the ROM writes the last species' palette over the question mark's).
- **Search mode** is the screen's, not the save's, as the ROM's WRAM: closing the Pokedex forgets it (B from the search list goes back to the search, so the dex is only left from the whole list anyway).
- **Unown pics:** the pic of a letter is found by its form name (Polished's `UNOWN_B_FORM` ...), as the other forms are; the engine's letter lookup only knows Crystal's `letters` table.
- Compared with the ROM in PyBoy: the menu on each row, National and back, the Unown Dex on A, B and an undiscovered letter, the search on Grass (two results), Ice (none, the field stays), SELECT clearing, Normal by Name, and B twice back to the whole list. All 19 shots are pixel-identical.

**PR 6 (takeover):**
- **No full battery** (my call, 2026-11-16 19:13 UTC, during my playtest: "merge it and I'll test it"). The unit suites and the drivers that touch the Pokedex ran instead: `pokedex`, `qol` (the Moves page), `qol20` (the Evolution page), `options` (SELECT's shiny view), `movesets` (the Moves rows), `boot` and `data`; and the patch chain, whose golden loses the three `PokedexMenu` wraps and gains `BattleState.markSeen` (DexForms).
- **The drivers of the old pages** now open the cart's screen on the species and page they check: the engine's `PokedexMenu` is no longer what POKEDEX pushes.
- `DexMoves.lua` keeps the rows and their line; `DexEvolution.lua` keeps the lines, the counter and the cache's data (`apply` still loads them); their page cycle and drawing went with the wraps.

**After PR 6 (my playtest, 2026-11-16):**
- **The cart pages' bar** is drawn in Polished's style: "Stats Moves Evo Area" in the VWF font with the bar's own cursor, instead of the bigger text font. An arrow on the bar's right end (Info, Bio, Stats, Area) says there are pages past Stats, and one on the left end (Moves, Evolution) says there are pages before them.
- **Moves reads the list in use:** the game's data (MOVESETS EARLY rewrites it), not the cache's, which kept Polished's levels under EARLY.
