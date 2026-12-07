# Plan: MOVESETS GLEAMING, the starters' moves fit their stats

Written 2026-12-02 from a brainstorm. I asked at 16:33 UTC to review Typhlosion's moves (a special attacker that learns mostly physical attacks and falls short) and those of the six starter lines. After the brainstorm I chose: the lists below as recommended, with Waterfall and Dragon Dance for Feraligatr; no starter move later than level 60; the change belongs to `MOVESETS GLEAMING`; and `GLEAMING` becomes the default, documented, with `POLISHED` for whoever wants Polished's learnsets. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

This is one PR.

The plan is written on `main` at 8a94655.

## What was checked before planning

All of it from Polished 3.2.3's source (`data/pokemon/evos_attacks.asm`, `data/pokemon/base_stats/`, `data/moves/moves.asm`, tag v3.2.3), not from the cart's ROM cache.

- **There are six starter lines**, Kanto's three and Johto's three, and Typhlosion has a Hisuian form with a learnset of its own: 19 learnsets.
- **Typhlosion** (Attack 84, Sp. Attack 109, Fire/Ground) learns nine physical attacks by level and four special ones. Between Ember (level 10) and Flamethrower (48; Quilava 46, Cyndaquil 40) it learns no special attack of its types.
- **The cause is the move list, not only the learnset.** Polished has no special Fire attack between Ember (40) and Flamethrower (90): Flame Wheel, Lava Plume and Eruption are not in the game. The fix below brings Flamethrower down instead of adding a move.
- **Feraligatr** (Attack 105, Sp. Attack 79, Water/Dark) has the mirror problem: its only Water attack before Aqua Tail at 73 is Water Gun, a special one.
- **Venusaur** (Attack 82, Sp. Attack 100): every Grass attack it learns by level before Solar Beam at 60 is physical.
- **Charizard** (94 / 99, Fire/Dragon), **Blastoise** (83 / 85, Water/Steel, Mega Launcher) and **Meganium** (82 / 83, Grass/Fairy) are mixed on purpose in Polished and their lists already follow. They get small changes and the level-60 limit.
- **Every move below already exists in Polished** and has its animation. Nothing is added to the move list.
- **The cart holds no learnset data today.** `EarlyMoves.lua` only moves levels, and `docs/differences.md` says "no move is added or removed". This plan changes that for these 19 learnsets.
- **Not checked:** nothing was run. Whether Hisuian Typhlosion is obtainable in the cart was not checked; its list is changed either way.

## The decisions

1. **Lists of our own, written whole.** A new module holds the full level-up list of each of the 19 learnsets, as written below. They are our own lists; no other game's levels are copied.
2. **Under `MOVESETS GLEAMING` only.** With `POLISHED` the 19 learnsets are the ROM's.
3. **`GLEAMING` becomes the default.** A new game starts with it. `POLISHED` stays as the choice for Polished's learnsets. The option's text, `docs/extras.md`, `docs/differences.md`, the README and the CHANGELOG say so. There are no players yet, so a save without the row reads the new default.
4. **Everyone uses the lists.** They go on `levelMoves`, so a wild starter and a trainer's starter without fixed moves build their four moves from them, as with the early rule. Trainers with fixed moves (the rival, the bosses) do not change here.
5. **Replace, not add.** The physical moves that leave a special attacker's list are all still taught by a TM or a tutor. The lists stay about as long as they were.
6. **Nothing after level 60** in these 19 lists. The level-1 rows (evolution and reminder moves) stay.
7. **The early rule does not touch these lists.** They are final as written; `EarlyMoves.rule` skips a learnset the new module replaces. (Otherwise Charmeleon's DragonBreath at 28 would move to 20.)
8. **The line's moves still apply** to the player's Pokemon (`InheritedMoves.lua`), reading these lists: a Typhlosion can pick up a move at Quilava's level.
9. **The other species are not touched.** The level-60 limit is for the starters; the same limit for every species would be a plan of its own.

## The lists

Levels read first stage / second stage / final stage. "evo" is the level-1 evolution move. A row not named keeps Polished's move and level.

### Cyndaquil, Quilava, Typhlosion

| Move | Cyndaquil | Quilava | Typhlosion |
| --- | --- | --- | --- |
| Flamethrower (was Fire Punch) | | | evo |
| Tackle, Leer | 1 | 1 | 1 |
| Smokescreen | 6 | 6 | 6 |
| Ember | 10 | 10 | 10 |
| Quick Attack | 13 | 13 | 13 |
| Swift (was Defense Curl's row) | 19 | 20 | 20 |
| Flame Charge | 22 | 24 | 24 |
| Extrasensory (new) | 28 | 31 | 31 |
| Flamethrower | 33 | 35 | 35 |
| Will-O-Wisp (new) | 37 | 41 | 42 |
| Earth Power | 42 | 46 | 48 |
| Sunny Day (new) | 46 | 50 | 53 |
| Solar Beam (new) | 50 | 54 | 56 |
| Fire Blast (new) | 55 | 58 | 60 |

Out: Defense Curl, Dig, Reversal, Rollout, Double-Edge, Earthquake, Flare Blitz, and Typhlosion's Fire Punch. All but Reversal and Flare Blitz are a TM or a tutor move for the line.

Hisuian Typhlosion keeps Shadow Claw (evo) and Astonish, shares the rows up to Flame Charge at 24, then: Hex 31, Flamethrower 35, Will-O-Wisp 42, Shadow Ball 48, Dark Pulse 54, Fire Blast 60. Out: Defense Curl, Rollout, Double-Edge, Flare Blitz.

### Totodile, Croconaw, Feraligatr

| Move | Totodile | Croconaw | Feraligatr |
| --- | --- | --- | --- |
| Night Slash | | | evo |
| Scratch, Leer | 1 | 1 | 1 |
| Water Gun | 6 | 6 | 6 |
| Aqua Jet (was Rage) | 8 | 8 | 8 |
| Bite | 13 | 13 | 13 |
| Scary Face | 15 | 15 | 15 |
| Metal Claw | 20 | 21 | 21 |
| Reversal | 22 | 24 | 24 |
| Waterfall (was Agility) | 27 | 30 | 32 |
| Crunch | 29 | 33 | 37 |
| Ice Punch (was Ancient Power) | 34 | 38 | 42 |
| Slash | 36 | 42 | 46 |
| Dragon Dance (was Screech) | 41 | 46 | 50 |
| Aqua Tail (was Thrash's row) | 45 | 50 | 54 |
| Outrage | | | 57 |
| Close Combat | 50 | 55 | 60 |

Out: Rage, Agility, Ancient Power, Screech, Thrash, Hydro Pump.

### Bulbasaur, Ivysaur, Venusaur

| Move | Bulbasaur | Ivysaur | Venusaur |
| --- | --- | --- | --- |
| Petal Dance | | | evo |
| Outrage | | | 1 |
| Tackle | 1 | 1 | 1 |
| Growl | 3 | 3 | 3 |
| Leech Seed | 7 | 7 | 7 |
| Vine Whip | 9 | 9 | 9 |
| Poison Powder, Sleep Powder | 13 | 13 | 13 |
| Acid (was Mud-Slap) | 15 | 15 | 15 |
| Razor Leaf | 19 | 20 | 20 |
| Venoshock (was Take Down) | 21 | 23 | 23 |
| Growth | 25 | 28 | 28 |
| Giga Drain (was Double-Edge) | 27 | 31 | 31 |
| Sludge Bomb (was Ancient Power's row) | 31 | 36 | 39 |
| Healing Light | 33 | 39 | 45 |
| Energy Ball (was Seed Bomb) | 37 | 44 | 50 |
| Earth Power (new) | 43 | 50 | 53 |
| Solar Beam | | | 60 |

Out: Mud-Slap, Take Down, Double-Edge, Ancient Power, Seed Bomb.

### Charmander, Charmeleon, Charizard

Charizard's level-1 rows stay (Wing Attack, Flare Blitz, DragonBreath, Dragon Claw, Shadow Claw, Air Slash, Outrage).

| Move | Charmander | Charmeleon | Charizard |
| --- | --- | --- | --- |
| Scratch, Growl | 1 | 1 | 1 |
| Ember | 7 | 7 | 7 |
| Smokescreen | 10 | 10 | 10 |
| Metal Claw | 16 | 17 | 17 |
| Dragon Rage | 19 | 21 | 21 |
| DragonBreath (was Scary Face) | 25 | 28 | 28 |
| Flame Charge | 28 | 32 | 32 |
| Slash | 34 | 39 | 41 |
| Flamethrower | 37 | 43 | 47 |
| Dragon Pulse (was Fire Spin) | 43 | 50 | 51 |
| Crunch | 46 | 54 | 54 |
| Flare Blitz | 52 | 60 | 57 |
| Hurricane | | | 60 |

Out: Scary Face, Fire Spin.

### Squirtle, Wartortle, Blastoise

Blastoise's level-1 rows stay (Flash Cannon, Aura Sphere, Zap Cannon, Outrage).

| Move | Squirtle | Wartortle | Blastoise |
| --- | --- | --- | --- |
| Tackle | 1 | 1 | 1 |
| Leer | 4 | 4 | 4 |
| Water Gun | 7 | 7 | 7 |
| Defense Curl | 10 | 10 | 10 |
| Aqua Jet | 13 | 13 | 13 |
| Bite | 16 | 16 | 16 |
| Rapid Spin | 19 | 20 | 20 |
| Protect | 22 | 24 | 24 |
| Water Pulse | 25 | 28 | 28 |
| Aqua Tail | 28 | 32 | 32 |
| Dark Pulse (was Close Combat) | 31 | 36 | 39 |
| Mirror Coat | 34 | 40 | 46 |
| Rain Dance | 37 | 44 | 50 |
| Shell Smash | 40 | 48 | 53 |
| Hydro Pump | 43 | 52 | 57 |
| Iron Head | | | 60 |

Out: Close Combat.

### Chikorita, Bayleef, Meganium

| Move | Chikorita | Bayleef | Meganium |
| --- | --- | --- | --- |
| Petal Dance | | | evo |
| Tackle, Growl | 1 | 1 | 1 |
| Razor Leaf | 6 | 6 | 6 |
| Poison Powder | 9 | 9 | 9 |
| Healing Light | 12 | 12 | 12 |
| Reflect, Light Screen | 17 | 18 | 18 |
| Disarm Voice | 20 | 22 | 22 |
| Energy Ball | 23 | 26 | 26 |
| Giga Drain (was Ancient Power) | 28 | 32 | 34 |
| Dazzling Gleam | 31 | 36 | 40 |
| Body Slam | 34 | 40 | 46 |
| Safeguard | 39 | 43 | 50 |
| Play Rough | 42 | 47 | 53 |
| Solar Beam | 45 | 51 | 55 |
| Heal Bell | 48 | 54 | 57 |
| Moonblast | 51 | 58 | 60 |

Out: Ancient Power, Outrage.

## The one thing to watch

Flamethrower at 35 (Cyndaquil 33) is strong for that point of the game: the official games give the line Lava Plume (80) there. The clean alternative is to add Lava Plume as a new move, which needs its animation; I chose to start with Flamethrower. If it plays too strong, the fix is one level in the table.

## How it is built

- **`cart/runtime/StarterMoves.lua`** (new): the 19 lists as data, keyed by species and form, and `StarterMoves.listFor(species, form)`. Its header says the lists are ours.
- **`cart/runtime/EarlyMoves.lua`**: under `gleaming`, `pick` returns the module's list for a learnset it replaces and the early rule's list for the rest. `EarlyMoves.report` leaves the 19 out.
- **`cart/runtime/Forms.lua`**: Hisuian Typhlosion's record goes through the same `EarlyMoves.track`, so it needs the species and form at that call.
- **`cart/runtime/Options.lua`**: `movesets` default `gleaming`; the comment and the option's description updated.
- **A move the cache lacks** (a name misspelled) fails the unit test, not the game: at load an unknown move is skipped and logged.
- **`tools/early_moves_report.lua`** prints the 19 lists next to the ROM's, so a change can be read before it is merged.
- **Docs**: `docs/extras.md` (the MOVESETS row and its default), `docs/differences.md` (GLEAMING is the default; "no move is added or removed" now excepts the starters), `README.md`, `cart/README.md` (the new module), `CHANGELOG.md`, and a pointer here from `docs/dev/movesets-plan.md` and `docs/dev/README.md`.

## Tests

- **Unit** (`tests/polished_cart_startermoves_test.lua`): each of the 19 lists is sorted, has no row above 60, names only moves the game has, and matches this plan's tables for a few named rows (Typhlosion's Flamethrower at 35, Feraligatr's Waterfall at 32 and Dragon Dance at 50, Venusaur's Giga Drain at 31); with `polished` the ROM's lists come back untouched; the early rule moves nothing in the 19.
- **Unit, updated**: the tests that assume `polished` as the default (`polished_cart_options_test.lua`, `polished_cart_optionpages_test.lua`, `polished_cart_earlymoves_test.lua`, `polished_cart_challenge_sets_test.lua`) and any fixture that reads a trainer's or a wild mon's moves under the default.
- **Driver** (`cart/tests/drivers/movesets.lua`, extended): a new game reads `GLEAMING`; a Quilava levelled to 35 is offered Flamethrower; a Croconaw at 30 is offered Waterfall; a wild Typhlosion at 50 carries no Dig or Rollout; switching to `POLISHED` gives the ROM's rows back.
- **To confirm while coding:** whether any driver or fixture depended on the starters' old last-four moves (the rival's and Lyra's unfixed teams above all; Lyra's mons have no fixed moves on Normal).

## Changes while coding

- **The species and form reach `pick`.** `EarlyMoves.pick(romRows, mode, species, form)`: `sync` hands each species' id and each form record's name, `Forms.def` hands both to `EarlyMoves.track`, and the module remembers them per record. The starter lists are built once per load against the ROM's move table.
- **The option's row lists GLEAMING first** (`values = { "gleaming", "polished" }`), as the other rows list their default first. Its description is now "Gleaming: new starter moves, upgrades sooner." (the old one plus the starters did not fit the footer).
- **The 3.2.3 count.** The early rule moved 4 rows in the starter learnsets (Charmander's and Charmeleon's Flame Charge, Wartortle's and Blastoise's Water Pulse); `EarlyMoves.report` now leaves the 19 out, so on the cache it prints those 4 fewer than 43. The unit test checks the report plus the starter rows still make 43, and that none of the 19 is in the report.
- **`tools/early_moves_report.lua`** also prints each starter list next to the ROM's, one table per learnset, and the line's rows read the starter lists.
- **`docs/dev/README.md`** lists phases only, so the pointer is in `docs/dev/movesets-plan.md` alone.
- **The GUIDE's Movesets entry** names the starters and the new default.
