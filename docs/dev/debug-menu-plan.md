# Plan: a debug menu for testing by hand

gpicart asked (2026-12-02) whether what the drivers do (warp, set a party,
take the picture) can be done by hand, and to change his Pokemon and their
levels "because to test certain parts I do not want to start a second game
from zero". The drivers cannot be driven by hand: they are scripts that boot
the game, set the state, check and quit. This plan adds a menu that does the
same things from inside the game, in a development build only.

He approved the direction and the mock in the thread ("Dale nomas").

## What was looked at

- The drivers (264 under `cart/tests/drivers/`) set the state through a few
  engine calls: `world:warpToMapId(map, x, y, facing)`, `Mon.new(data,
  species, level, opts)`, `world:startBattle({ wild = ... })` and a trainer
  battle built by hand, and writes on the save table (badges, flags, bag).
  Their helpers (`lib.lua`, `walking.lua`, `route.lua`) are written for a
  frame driver and log "stand-ins"; the menu calls the same engine functions,
  it does not load the drivers' files.
- The START menu's rows come from the engine's `ui.start_menu.items` hook,
  for the phone and the list alike (`ui/PhoneMenu.lua`): one more row needs
  no patch.
- Already there to reuse: `ui/ScrollMenu.lua` (lists), `ui/EVEditor.lua`
  (#680), `GameClock.setTime` and `GameClock.setWeekday` (#718),
  `Options.lua`, `ui/StarterList.lua` and the Pokedex's species lists.
- The release: `tools/release.sh` zips what `cart/build.sh` assembles
  (`manifest.json`, `main.lua`, `runtime/`, `polished/`).
- The launcher's save editor is not an option: the cart does not load in it
  and it rewrites our Pokemon with Crystal's rules (stats, DVs, EVs; tested
  2026-11-18).

## The decisions

1. **A menu in the game.** A DEBUG row at the end of the START menu (an
   icon on the phone, a line on the list), drawn as the rest of GleamingUI:
   dark title bar with "DEV BUILD" in gold on the right, a list of rows with
   the current value in grey on the right, the hint line at the bottom. It
   works with the keyboard and a pad alike. No typed console.
2. **Not in the release, by absence.** The menu's code lives in
   `cart/debug/`, outside `cart/runtime/`. `cart/build.sh` copies it only
   with `--dev`; `cart/main.lua` gets one row at the end that loads
   `debug.Debug` if the file is there and does nothing otherwise.
   `tools/release.sh` builds without it, and a new `tools/release.sh --dev`
   writes a second zip, `gleaming_crystal-<version>-dev.zip`, for gpicart.
   The drivers' build (`tools/upstream.sh --cart`) is a dev build. A test
   fails if the release tree holds a `debug/` folder or if any file under
   `cart/runtime/` names the `debug` modules other than that one row. No
   secret key and no hidden option: the repository will be public and a
   hidden switch would be found.
3. **The save is protected.** The first time a debug action changes a save,
   the cart copies the slot's file beside it (`slotN.lua.pre-debug`, never
   overwritten by a later one) and sets `save.gleamingDebug = true`. The
   file card shows DEBUG on such a save. Nothing else reads the mark (no
   players yet, no backward compatibility to keep).
4. **No story chapters in the first version.** A warp is cheap; leaving
   every event flag as the story would have left it is not, and a wrong set
   shows bugs that do not exist. The first version has the badges and a
   short list of the big flags by hand (decision 8). Chapters ("after the
   Rocket hideout", "before the League") are a later plan if the menu shows
   they are missed.
5. **Warp.** By region (Johto, Kanto, the islands, indoors), the towns and
   routes in the Town Map's order; a town's row opens its inside maps. The
   landing is the map's first warp tile, or its fly spot outdoors; the
   player lands facing down, off any follower and off the bicycle. The
   visited flag of the town is set, so Fly works from there.
6. **Party.** Per Pokemon: species (every species and form of the cart),
   level (1 to 100, moves and stats recomputed; the level cap is not
   applied), held item, ability (the species' own three), nature, the four
   moves (from the species' whole pool, or any move with SELECT), shiny,
   gender, happiness, the EVs through the existing editor and the DVs as six
   numbers. Add a Pokemon, remove one, and "copy a trainer's team": pick a
   trainer and the party becomes that battle's team as built on the current
   difficulty. The Pokedex marks the species as caught.
7. **Battle.** Fight any trainer row (by class, then by battle; the bosses
   first), on the current difficulty and with the current scaling, from
   where the player stands; win or lose, the trainer's flag and the money
   are left as before the battle and the player does not white out. A wild
   battle with a chosen species and level (shiny yes or no). This is the
   tool for reviewing the boss sets of `boss-sets-plan.md` by hand.
8. **World.** Items (any item, a count; "one of every TM and HM" and "the
   key items" as two rows), money, coins and Battle Points; the 16 badges
   one by one and "all Johto" / "all Kanto"; a short list of story flags
   (Rocket in Mahogany, the Radio Tower, the League beaten, the S.S. Aqua
   ticket, the Kanto power restored, Mt. Silver open), each written with the
   exact events it sets; the clock and the weekday (the game clock's own
   setters, so the day change runs as it would); heal the party; the game
   options that a new game fixes (difficulty, scaling, the challenge
   options), which the OPTIONS screen does not let change.
9. **Small switches**, in the menu's first page: no wild encounters, walk
   through walls, and trainers do not see the player. Off at every boot,
   never saved.

## The PRs

PR 1 first; 2, 3 and 4 in parallel after it. Each is one development
thread. Each sends gpicart a picture of its screens before the merge (his
standing rule for UI).

### PR 1: the frame, the gate, warp and heal (medium)

- `cart/debug/Debug.lua` (the row in START, the root list, the save's copy
  and mark), `cart/debug/Warp.lua`, heal, the three switches.
- `cart/build.sh --dev`, `tools/release.sh --dev`, the row in
  `cart/main.lua`, the release test of decision 2, DEBUG on the file card.
- `docs/dev/debug-menu.md`: how to build and install the dev zip.
- Tests: the map list covers every map of the cache and each has a landing
  that is walkable; the save's copy is written once. Driver `debugmenu`:
  opens the menu from START, warps to three maps (a town, an inside map, a
  cave) and heals.

### PR 2: the party (medium)

`cart/debug/PartyEdit.lua` with decision 6. Tests: every species builds at
levels 1, 50 and 100 with legal stats; a move list never holds a hole; the
copy of a trainer's team equals what `Challenge.trainerParty` gives. The
driver edits one Pokemon, copies Whitney's team and opens the summary.

### PR 3: battles (small)

`cart/debug/BattleTest.lua` with decision 7. Tests: the trainer list covers
every row of the cache; flags and money are equal before and after. The
driver fights one boss and one wild battle.

### PR 4: the world (medium)

`cart/debug/WorldEdit.lua` with decision 8: items and money, badges and the
flags list, the clock, the fixed options. Tests per flag group (the events
set are the ones the story's own scripts set); the driver sets the clock
across midnight and checks the day's events ran.

## Out of scope

- Story chapters (decision 4).
- Editing the boxes, the Pokedex, the phone book or the house.
- Anything in the release build, and any player-facing cheat.
