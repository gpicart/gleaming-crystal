# Plan: MOVESETS GLEAMING, evolved Pokemon learn their line's moves

Written 2026-11-17 from a brainstorm. I asked at 09:59 UTC that an evolved Pokemon, a stone evolution above all, can still learn the level-up moves of its pre-evolution, and that this goes with the MOVESETS option, whose `EARLY` value is renamed `GLEAMING`. After the brainstorm I chose, on a card at 10:03 UTC, "level up plus RELEARN, the player's Pokemon only". No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

This is one PR. It renames one option value and adds one rule to it. With the option on `POLISHED`, the default, the game is unchanged.

The plan is written on `main` at 0501cba.

## What was checked before planning

- **The loss is real, and it is mostly stones.** On Polished 3.2.3 (`data/pokemon/evos_attacks.asm`), 74 of the 175 evolved learnsets (forms counted) lack at least one level-up move of their own line: 464 moves in all. The 33 item evolutions hold 348 of them; the other 41 lack 116. The lists are under "The sizes".
- **Polished has nothing for it.** `GetForgottenMoves` (`engine/pokemon/mon_menu.asm`) reads only the mon's own species and form.
- **The engine's two readers** (gen1recomp v0.4.7, `src/battle/gen2/Mon.lua`, confirmed in the MOVESETS PR): `Mon.movesAtLevel` gives a new wild or trainer mon the last four rows at its level, and `Mon.gainExperience` offers every row in the levels crossed. Both read `def.levelMoves` at the time.
- **The cart already wraps the level-up offer.** `Forms.lua` wraps `Mon.gainExperience` to hand it the form's record; the same seam can hand it a longer list.
- **One list for everyone would hurt the other side.** A trainer's Victreebel at level 50 has Healing Light, Razor Leaf, Sucker Punch and Swords Dance today. With Weepinbell's rows merged in, "the last four" would be Sweet Kiss, Sucker Punch, Poison Jab and Swords Dance: the level-1 evolution moves are pushed out and it has no Grass attack. So the inherited rows are not put on `levelMoves`.
- **Not checked:** nothing was run. The counts come from Polished's source, not from the cart's ROM cache; the MOVESETS PR found small differences between the two (a form with its own copy of a learnset counts on its own).

## The decisions

1. **One switch.** `MOVESETS` reads `POLISHED` / `GLEAMING`. `GLEAMING` is what `EARLY` was, plus the rule below. There is no way to have one without the other.
2. **The player's Pokemon only.** The inherited rows are offered on a level-up, listed by RELEARN, counted by the Candy Jar, and shown in the Pokedex. Wild Pokemon, trainers, scaled trainers, the challenge sets and eggs keep today's list.
3. **The line by species, not by history.** A Victreebel caught wild inherits the same as one that was a Weepinbell. Nothing is stored on the mon or in the save.
4. **Ancestors only.** Vileplume inherits from Gloom and Oddish, nothing from Bellossom. Baby Pokemon count: Raichu inherits from Pikachu and Pichu.
5. **Forms follow their own chain.** Alolan Sandslash inherits from Alolan Sandshrew; Alolan Raichu from Pikachu, as its evolution row says.
6. **The level is the nearest pre-evolution's.** A move in both Gloom and Oddish is offered to Vileplume at Gloom's level: the evolved mon learns as if it had stayed one stage back. A move the evolved mon has a row of its own for is not inherited, at any level.
7. **The early rule first.** The early rule is worked out per species on the ROM's rows, as today. The inherited rows are then taken from the pre-evolution's list in use, so a Victreebel is offered a move at the level a Weepinbell gets it under `GLEAMING`.
8. **No saved-value alias.** There are no players yet, so a save that holds `early` reads as `POLISHED` and the row is set again by hand.

## The rule

For a species (or a form with a learnset of its own):

1. Walk up the evolution rows: the species whose evolution targets this one, then that one's, to the base. A species already seen stops the walk.
2. From the nearest ancestor to the farthest, take each row whose move is not in the species' own list and was not taken from a nearer ancestor.
3. The full list is the species' own rows and the taken rows, sorted by level; on a tie the own rows come first, then the nearer ancestor's, each in its list's order.

Example, Victreebel under `GLEAMING`: its own six rows stay (Vine Whip, Sleep Powder, Healing Light and Razor Leaf at 1, Sucker Punch at 32, Swords Dance at 44). From Weepinbell it takes Growth 7, Wrap 11, Poison Powder 15, Stun Spore 17, Acid 24, Knock Off 29, Sweet Kiss 32 and Poison Jab 47. Bellsprout adds nothing new.

## The sizes

Moves gained per learnset, from Polished's source. For review; none of it is stored in the cart.

Item evolutions (33 learnsets, 348 moves): Raichu 19, Alolan Raichu 19, Alolan Sandslash 10, Nidoqueen 9, Nidoking 8, Clefable 17, Ninetales 17, Alolan Ninetales 17, Wigglytuff 12, Vileplume 9, Arcanine 15, Hisuian Arcanine 15, Poliwrath 10, Victreebel 8, Cloyster 9, Exeggutor 12, Alolan Exeggutor 12, Alolan Marowak 9, Starmie 12, Vaporeon 9, Jolteon 9, Flareon 8, Bellossom 10, Sunflora 1, Espeon 8, Umbreon 9, Mismagius 8, Honchkrow 7, Togekiss 14, Leafeon 8, Glaceon 8, Sylveon 7, Ursaluna 3.

The others (41 learnsets, 116 moves): Politoed 11, Donphan 9, Snorlax 6, Mamoswine 6, Galarian Mr. Mime 6, Pikachu 5, Marill 5, Azumarill 5, Galarian Weezing 4, Scizor 4, Kleavor 4, Gyarados 3, Porygon-Z 3, and 28 more with one or two each (Butterfree and Beedrill get Bug Bite; Persian gets Pay Day).

## The PR

- **The rule.** A new `cart/runtime/InheritedMoves.lua` with one pure function: a species' list, its ancestors' lists nearest first, out comes the full list. A second function walks the game's evolution rows to find the ancestors of a species and form.
- **The seam.** `EarlyMoves.lua` keeps setting `levelMoves` (the list everyone reads). The new module keeps, per species and form record, the full list for the mode in use, built on first ask and dropped when `EarlyMoves` syncs. One accessor, `InheritedMoves.rowsFor(data, mon)`, returns the full list under `GLEAMING` and `levelMoves` under `POLISHED`.
- **The readers that change**, all of them the player's:
  - the `Mon.gainExperience` wrap in `Forms.lua` hands the engine a record whose `levelMoves` is the full list (also for a mon with no form);
  - `Relearn.forgotten` (the RELEARN row and the Move Maniac);
  - `CandyJar.learned`;
  - the Pokedex moves page (`ui/Pokedex.lua`, `ui/DexMoves.lua`), which lists the full list by level with no extra mark.
- **The readers that do not change:** `Mon.movesAtLevel` (wild, trainers, gifts), `battle/Scaling.lua`, `battle/challenge/Sets.lua`, `DayCare.lua` (an egg hatches a base species, which has no ancestors).
- **The option.** In `cart/runtime/Options.lua` the values become `polished` / `gleaming`, shown `POLISHED` / `GLEAMING`; the description names both rules in the two lines the page has ("Weak moves sooner, / line moves kept."). Every `early` in the option's readers, tests and drivers becomes `gleaming`. `EarlyMoves.lua` keeps its name: it is still the early rule.
- **The report.** `tools/early_moves_report.lua` gains a second table: each learnset's inherited rows (species, form, move, from which ancestor, level), and the totals.
- The engine is not edited. No new patch: the `gainExperience` wrap exists.
- **Tests.**
  - `tests/polished_cart_inheritedmoves_test.lua`, on synthetic lines: a stone evolution takes its pre-evolution's missing rows at their levels; its own rows win; a three-stage line takes the nearer level; a branch takes ancestors only; a form follows its form's chain; a loop in the rows ends; `POLISHED` returns `levelMoves` itself; the early rule's level is the one inherited.
  - With a ROM cache (`POKEPORT_POLISHED_CACHE`): the totals on 3.2.3 are pinned, Victreebel reads the example above, and `levelMoves` of every species is the same table as before the module ran.
  - `tests/polished_cart_relearn_test.lua` and the Candy Jar's: one case each with the full list.
  - Driver `movesets.lua`: with `GLEAMING`, a Victreebel raised from 28 to 29 is offered Knock Off and RELEARN lists Wrap for it; with `POLISHED` neither; a wild Victreebel's moves are the same under both.
- **Docs.** The option's row in `cart/README.md` and the public options list, the MOVESETS section of `docs/differences.md` (the rule above, in short), the GUIDE's "Movesets" entry, one CHANGELOG line.
- **Runs.** Unit tests and the `movesets`, `relearn` and `options` drivers on the PR. The option is off by default, so the battery's results stay as they are; no full battery while I am playtesting.

## To confirm while coding

- That the game's species records carry evolution rows with the target's form (`Species.lua` builds them through `Evolutions.row`), so the walk can tell Alolan Sandslash's parent from Sandslash's. If the form is not on the row, the walk reads the ROM cache's rows.
- Every caller of `Mon.gainExperience`: the battle and the Rare Candy are the player's; if the Day Care or a trainer-side path calls it, that the full list is right there too (a mon left in the Day Care is the player's).
- That a level-up crossing several inherited rows at one level asks for each in turn, as the early rule's rows do.
- That the forget screen of PR #299 shows an inherited move like any other (it reads the move, not the learnset).

## Out of scope

- Later evolutions' moves on a pre-evolution, egg moves, TM and tutor compatibility.
- Wild and trainer movesets.
- A mark for inherited rows in the Pokedex or the summary.
- A switch for the line moves apart from the early rule.

## Changes while coding

- **Two more readers of the player's levels.** The engine's Rare Candy (`ItemEffects`' `rareCandy`, through `useOnMon`) and the Day Care's levels (`Breeding.learnMovesFromDayCare`) read the species record themselves, not through `Mon.gainExperience`. Both are the player's, so `InheritedMoves.patch` wraps them to read the full list under `GLEAMING` (the Rare Candy only; every other item reads the game's data as it is).
- **The evolution's own moves stay.** `Evolution.learnedOnEvolve` (the new species' rows at exactly the level it evolves at) still reads the evolved species' own rows: the inherited rows at that level are the pre-evolution's, which it was offered on its own level-up.
- **The Candy Jar reads the mon's form.** It read the species record before, so an Alolan form was offered the plain form's moves; it now reads `InheritedMoves.defFor`, the form's record (with the line's rows under `GLEAMING`).
- **The walk reads the cache's evolution rows.** The engine's rows carry no form; the cache's carry the target's (`formName`), so the line is built from the cache's `pokemon` table at load (`InheritedMoves.apply`).
- **The totals from the cart's cache.** 471 rows in 75 learnsets on 3.2.3 (the plan read 464 in 74 from Polished's source); the extra learnsets are small ones such as Metapod, Kakuna, Clefairy, Crobat and Tyranitar (one or two rows each). Pinned in the unit test.
- **The early rule's counter.** `EarlyMoves.sync` now bumps `EarlyMoves.state.generation`, so the full lists are rebuilt after the option changes.
- **The option moved to RULES** (my call, 2026-11-17 10:31 UTC: it has nothing to do with EXP): `MOVESETS` is now the last row of OPTIONS → GLEAMING → RULES.
