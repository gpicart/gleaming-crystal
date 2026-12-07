# Plan: MOVESETS, weak attacks that arrive early

> Later: GLEAMING became the default, and the six starter lines got lists of their own that the rule does not touch. See [starter-movesets-plan.md](starter-movesets-plan.md).

Written 2026-11-16 from a brainstorm. I asked at 18:23 UTC to audit the level-up moves and bring them closer to the newer generations (the example: Bellsprout needs level 36 or so for Razor Leaf). After the brainstorm I chose, on a card at 18:26 UTC, "an option, off by default, with a rule of our own". No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

This is one PR. It adds one option, off by default. With it off the game is unchanged.

The plan is written on `main` at f2a9e8b.

## What was checked before planning

- **The example is true, and it is not old.** Polished 3.2.3 (`data/pokemon/evos_attacks.asm`) gives Bellsprout Vine Whip at 1 and Razor Leaf at 39 (Weepinbell 44, Victreebel 1). That is the official level since Generation 4, and Scarlet/Violet still has it at 39. Polished's level-up moves are Generation 7's with its own replacements.
- **The newer generations are not the fix.** Against Generation 9: only 244 of Polished's 329 learnsets have a Generation 9 counterpart; of the moves both share, 411 come 8 or more levels earlier there and 493 come later; many of its "level 1" rows are moves meant for the move reminder. It would change most species in both directions and leave Bellsprout where it is.
- **The real complaint is narrower:** a weak attack that is still an upgrade arrives late. A plain power rule is too wide (514 rows: Ancient Power, Quick Attack, Pursuit and the like are weak on purpose and late on purpose). The rule below gives 47 rows in 47 species.
- **The cart holds no learnset data.** `src/polished/Pokemon.lua` reads EvosAttacks from the player's ROM, and `cart/runtime/Species.lua` and `Forms.lua` put it on each species as `levelMoves`. Everything else reads that one field: `Relearn`, `DayCare`, `battle/Scaling`, `battle/challenge/Sets`, `CandyJar` and the screens (`DexMoves`, `Party`, `StarterList`, `DexNavMenu`, `HallTypes`).
- **The cart already has a free RELEARN** in the party menu, so a mon that is past a moved level can still pick the move up.
- **Not checked:** nothing was run. The engine's own readers of `levelMoves` (the moves of a new wild or trainer mon, the level-up prompt) were not read, because the engine is not in this repository; see "To confirm while coding".

## Starting decisions

1. **An option, off by default** (my card). `MOVESETS`: `POLISHED` / `EARLY`. With `POLISHED` the learnsets are the ROM's and Polished's wiki stays right.
2. **A rule, not a table.** The cart computes the early levels from the ROM's own learnsets and move data when it loads. No learnset data enters the repository, from Polished or from anywhere else, and no official level from any game is copied.
3. **Only levels move.** No move is added, removed or replaced, and no evolution move or egg move changes.
4. **Everyone uses the same learnsets.** Wild Pokemon and trainers without fixed moves build their moves from the same field, so with `EARLY` they get the early levels too. The player gets no edge, and a Bird Keeper's Pidgey may have Wing Attack sooner. (Bosses mostly carry fixed moves and do not change.)
5. **It can be changed mid-game.** The option only changes at which level a move is offered from then on; nothing in the save is rewritten. Moves already missed come from RELEARN.

## The rule

A row of a learnset moves down to the cap of its power when all of these hold:

- it is an attack with a fixed power between 10 and 60;
- when it arrives it is the strongest attack of its type that the learnset has taught so far (it is an upgrade, not a side move);
- its effect is a plain hit or a hit with a simple secondary effect. Out: multi-hit and double-hit moves, priority moves, Ancient Power, trapping moves, Pursuit, Rage, Rollout, fixed-damage moves, False Swipe, Thief, Pay Day, Rapid Spin, Bug Bite and the conditional-boost moves. Those are weak for a reason and stay where Polished put them;
- it is learned at level 25 or later, and more than 5 levels above its cap.

The caps: power up to 40, level 10; 41 to 50, level 15; 51 to 60, level 20. The caps are the three numbers to tune; Polished's own Bulbasaur learns Razor Leaf at 19, which is where the 20 comes from.

The rest of the learnset keeps its levels and its order among rows of the same level.

### What it gives on Polished 3.2.3

| Species | Move | Power | Polished | EARLY |
|---|---|---|---|---|
| Charmander | FLAME_CHARGE | 50 | 28 | 15 |
| Charmeleon | FLAME_CHARGE | 50 | 32 | 15 |
| Wartortle | WATER_PULSE | 60 | 28 | 20 |
| Blastoise | WATER_PULSE | 60 | 28 | 20 |
| Pidgey | WING_ATTACK | 60 | 33 | 20 |
| Pidgeotto | WING_ATTACK | 60 | 37 | 20 |
| Pidgeot | WING_ATTACK | 60 | 38 | 20 |
| SandslashPlain | METAL_CLAW | 50 | 28 | 15 |
| Clefairy | DRAINING_KISS | 50 | 28 | 15 |
| Venomoth | GUST | 40 | 31 | 10 |
| GrowlithePlain | FLAME_CHARGE | 50 | 28 | 15 |
| GrowlitheHisuian | FLAME_CHARGE | 50 | 28 | 15 |
| Bellsprout | RAZOR_LEAF | 55 | 39 | 20 |
| Weepinbell | RAZOR_LEAF | 55 | 44 | 20 |
| SlowpokePlain | WATER_PULSE | 60 | 28 | 20 |
| SlowpokeGalarian | WATER_PULSE | 60 | 28 | 20 |
| SlowbroPlain | WATER_PULSE | 60 | 28 | 20 |
| SlowbroGalarian | WATER_PULSE | 60 | 28 | 20 |
| Dodrio | BULLDOZE | 60 | 34 | 20 |
| Cubone | ROCK_SMASH | 40 | 41 | 10 |
| MarowakPlain | ROCK_SMASH | 40 | 49 | 10 |
| MarowakAlolan | ROCK_SMASH | 40 | 49 | 10 |
| Jynx | DRAINING_KISS | 50 | 28 | 15 |
| Pinsir | ROCK_SMASH | 40 | 26 | 10 |
| Gyarados | DRAGONBREATH | 60 | 36 | 20 |
| Flareon | FLAME_CHARGE | 50 | 25 | 15 |
| Kabuto | MEGA_DRAIN | 40 | 36 | 10 |
| Kabutops | MEGA_DRAIN | 40 | 36 | 10 |
| ZapdosGalarian | ROCK_SMASH | 40 | 43 | 10 |
| Dratini | DRAGONBREATH | 60 | 31 | 20 |
| Dragonair | DRAGONBREATH | 60 | 33 | 20 |
| Dragonite | DRAGONBREATH | 60 | 33 | 20 |
| Hoppip | MEGA_DRAIN | 40 | 25 | 10 |
| Skiploom | MEGA_DRAIN | 40 | 28 | 10 |
| Jumpluff | MEGA_DRAIN | 40 | 29 | 10 |
| Yanma | WING_ATTACK | 60 | 43 | 20 |
| SlowkingPlain | WATER_PULSE | 60 | 28 | 20 |
| SlowkingGalarian | WATER_PULSE | 60 | 28 | 20 |
| QwilfishHisuian | WATER_PULSE | 60 | 33 | 20 |
| Shuckle | ACID | 40 | 27 | 10 |
| Slugma | FLAME_CHARGE | 50 | 27 | 15 |
| Magcargo | FLAME_CHARGE | 50 | 27 | 15 |
| Swinub | BULLDOZE | 60 | 35 | 20 |
| Piloswine | BULLDOZE | 60 | 37 | 20 |
| Yanmega | WING_ATTACK | 60 | 43 | 20 |
| Mamoswine | BULLDOZE | 60 | 37 | 20 |
| Overqwil | WATER_PULSE | 60 | 33 | 20 |

This table is the rule's output on 3.2.3, here for review; it is not stored in the cart. I can strike a row or a whole move (the cart keeps a short list of exceptions by move name), or change a cap.

## The PR

- **The rule.** A new `cart/runtime/EarlyMoves.lua` with one pure function: a learnset and the move table in, a learnset out. The out-list of effects and the three caps are constants at its top, with an empty exceptions list.
- **The seam.** `Species.lua` and `Forms.lua` keep the ROM's rows and set `levelMoves` through one helper that applies the rule when the option says `EARLY`. Changing the option re-applies it to every species and form. Every reader keeps reading `levelMoves` and needs no change.
- **The option.** A row in `cart/runtime/Options.lua`: key `movesets`, `MOVESETS`, `POLISHED` / `EARLY`, default `POLISHED`, on the GLEAMING pages next to the play-style rows. Saves without the key read `POLISHED`. No option profile and no mode sets it.
- **The Pokedex.** The moves page (`ui/DexMoves.lua`, and the new Pokedex's page when it lands) reads `levelMoves`, so it shows the levels in use. No extra mark on the page.
- **A report.** `tools/early_moves_report.lua` prints the table above from a ROM cache, so a change to a cap or to the out-list can be read before it is merged.
- The engine is not edited.
- **Tests.**
  - `tests/polished_cart_earlymoves_test.lua`, on synthetic learnsets: the Bellsprout shape (45 at level 1, 55 at 39) moves to 20; a side move that is not an upgrade stays; each out-effect stays; a row under level 25 stays; the caps by power; other rows and their order untouched; `POLISHED` returns the ROM's rows.
  - With a ROM cache (`POKEPORT_POLISHED_CACHE`): the row count on 3.2.3 is pinned (47), and Bellsprout's Razor Leaf reads 20.
  - A driver case: with `EARLY`, a Bellsprout raised from 19 to 20 is offered Razor Leaf; with `POLISHED` it is not; RELEARN offers it to a level 25 Bellsprout under `EARLY`.
- **Docs.** The option's row in `cart/README.md` and the public options list, a short section in `docs/differences.md` that states the rule, the GUIDE's options text, one CHANGELOG line.
- **Runs.** Unit tests and the new driver case on the PR. The option is off by default, so the battery's results stay as they are; the full battery runs with the next grouped close.

## To confirm while coding

- That the engine builds a new mon's moves and the level-up prompt from the species' `levelMoves` at the time, not from a copy taken at load. If it keeps a copy, the seam re-registers the species on an option change, or the option takes effect at the next load and the help text says so.
- That two rows at the same level (Bellsprout would get Acid at 23 and nothing else at 20, but other species may collide) are both offered on that level-up, as Polished's own level-1 rows are.
- That scaled trainers (`battle/Scaling.lua`) and the challenge sets pick sensible moves with the early rows; they read the same field, so no change is expected.

## Out of scope

- Generation 9's levels, or any other game's.
- New moves, removed moves, TM or tutor changes, egg moves.
- Status moves and strong attacks that arrive late.
- A per-species editor.

## Order with the other work

After phase 38's refactors that touch `Species.lua` and `Options.lua`, and after the Pokedex port's moves page, so each file is rebased once. It does not block the playtest fixes.

## Changes while coding

- **43 rows, not 47.** The table above was worked out from Polished's source; the cart reads the ROM's cache, where Rock Smash is a 75-power move (Polished merged Brick Break into it). So the five Rock Smash rows (Cubone, both Marowak, Pinsir, Galarian Zapdos) are out: Rock Smash is not weak. The red Gyarados is a form with its own copy of Gyarados's learnset, so its Dragonbreath counts as a row of its own. `tools/early_moves_report.lua` prints the 43.
- **Sure hits are out.** On the ROM's data Swift and Feint Attack (`EFFECT_ALWAYS_HIT`, power 60) matched the rule in 13 learnsets (Cyndaquil's line, Pidgeotto, Mankey, Grimer, Pinsir and others). They were not in the reviewed table, and a sure hit is not a "simple secondary effect", so `EFFECT_ALWAYS_HIT` joined the out-list.
- **The seam.** `Species.lua` is unchanged: the engine's game data is built from the registry, so `EarlyMoves` swaps `levelMoves` on the game's own species records (and on `Forms.def`'s variant records, through `EarlyMoves.track`), keeping the ROM's table aside. It syncs on `save.loaded`, `save.created`, `game.ready` and when the row changes (a new `Options.CHANGED` hook in `Options.set`). With POLISHED each record holds the ROM's very table again.
- **Confirmed in the engine** (gen1recomp v0.4.7, `src/battle/gen2/Mon.lua`): `Mon.movesAtLevel` (a new mon's moves) and `Mon.gainExperience` (the level-up offer) read `def.levelMoves` at the time, so the swap takes effect at once; every row in the levels crossed is offered, so two rows at one level are both offered. The early list is sorted by level, a moved row after the rows already at its new level, since `movesAtLevel` keeps the last four in list order.
- **The option's page** is EXP (its description: "EARLY: weak moves / learned sooner."). The GUIDE has a "Movesets" entry under PLAY STYLE.
