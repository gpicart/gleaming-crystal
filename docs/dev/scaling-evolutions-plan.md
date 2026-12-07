# Plan: evolutions and moves for scaled trainers

Written 2026-11-15 from a brainstorm. I picked options A, C and B (B as "add new moves") at 07:34; at 07:43 I chose one Eevee target per trainer and a threshold of 6 levels for B. One PR, medium. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 1fe310e8 (#237).

## What exists today

LEVEL SCALING already evolves trainer mons: `Scaling.trainerParty` calls `Scaling.evolve` (`cart/runtime/battle/Scaling.lua`), wired in `cart/main.lua` (afterDress). Today's rules are:

- A level row evolves when the raise crosses it (`from < level <= to`), chained up to three steps.
- The Linking Cord rows count as level 37.
- Any other method evolves when the raise crosses 34, only if the species has a single target. (Changed 2026-11-18 after a playtest, a Beauty's Sunkern raised to 33: the level depends on the method, see `Scaling.otherLevel`: a baby 15, a stone or friendship 30, a trade 37, the rest 34, and never within 10 levels of the level the species itself was reached at.)
- Never with an Everstone, never the spiky-eared Pichu.
- A row with its own moves keeps them. A row without moves gets the new species' level moves.

Gaps found with a simulation on Polished 3.2.3's asm (scratch only, not kept):

1. A ROM mon already at or past its evolution level never evolves, however high it goes. With teams raised to 50 that is 117 mons: Lyra's Mareep 15 reaches 48 as a Mareep, Vance's Pidgeotto goes from 36 to 50, Marvin's Magikarp from 20 to 40, and the Twins' Dratini from 38 to 50.
2. Bosses keep the ROM's moves. Falkner's Pidgeot at 36 still has Gust, Mud-Slap, Quick Attack and Roost.
3. Species with several targets never evolve. In Polished 3.2.3 these are Gloom, Poliwhirl, Slowpoke (both forms), Scyther, Eevee and Tyrogue. (Sneasel and Meowth were wrongly listed in the thread: they have one target per form and already evolve.)

## A. Catch-up evolution

When the raise is above 0, a row evolves if the final level reaches it (`to >= level`), even if the ROM level was already past it. The same for the other methods with 34: `to >= 34`.

- Haunter 39 raised to 46 becomes Gengar; Onix 35 raised to 40 becomes Steelix.
- With a raise of 0 nothing changes: the ROM's teams stay as they are.
- Everstone and the spiky-eared Pichu still never evolve.
- Only trainer teams take the new rule. Rogue (`Rogue.lua` `env.evolve`) keeps today's rule through an `opts.catchUp` flag that only `trainerParty` sets.

## C. A fixed target for several-target species

A table `Scaling.FIXED_TARGETS`, used only when the species has more than one target. The step uses the same thresholds as today (level row if there is one, otherwise 34).

| Species | Target | Why |
|---|---|---|
| Gloom | Vileplume | The classic line; Bellossom is the gift one |
| Poliwhirl | Poliwrath | Water Stone, no trade needed |
| Slowpoke | Slowbro | Already its level row at 37; A covers the ones past 37 |
| Scyther | Scizor | The Gen 2 one |
| Tyrogue | By stats | Polished's own rule: Attack > Defense Hitmonlee, < Hitmonchan, = Hitmontop, on the stats at the new level |
| Eevee | One per trainer | A hash of the trainer's class and id picks one of the eight eeveelutions, so the same trainer always gets the same one (my call, 07:43) |

Forms follow today's rebuild: a Galarian Slowpoke becomes a Galarian Slowbro if the form exists for the target.

## B. New moves on a big raise or an evolution

Only for rows with their own moves (bosses and most named trainers). Rows without moves already get the new species' level moves.

When the mon evolved, or the raise is 6 or more (my call, 07:43):

1. The candidates (my call, 07:50):
   - **Normal:** the final species' level moves with a level in `(from, to]`, plus the evolution move of each species it evolved into (`evolutionMove`, Polished's EvolutionMoves table), newest first.
   - **Hard and Ultra:** the moves phase 18's picker chooses for the final species and level (`Sets.moves`: STAB, coverage, TMs by badges, set-up), in its order.
   - Either way, without moves it already knows.
2. At most 2 new moves, so at least 2 ROM moves always stay (the trainer's idea for the mon is kept).
3. A free slot is filled first.
4. Otherwise a damaging candidate replaces the ROM's weakest damaging move, and only if it has more power. Status moves in the ROM's set (Roost, Hypnosis, Thunder Wave...) are never replaced. A status candidate only goes into a free slot.

Example: Falkner's Pidgeot 36 keeps Roost and Quick Attack and swaps Gust and Mud-Slap for its two strongest new level moves, if they have more power.

## How it sits with phase 18 (Hard and Ultra)

Phase 18 rewrote moves only on DIFFICULTY Hard and Ultra, and only for rows **without** their own moves (`Sets.lua`; `Bosses.lua` for boss rows without moves). A row with its own moves keeps the ROM's even on Hard, so B is needed on every difficulty. `Challenge.trainerParty` runs after Scaling, so Sets already picks moves for the final (evolved) species; B does not touch those rows.

One clash to fix in the same PR: the boss item tables match the ROM row's species, so an evolved mon still gets an item chosen for its pre-evolution. Several tables give an **Eviolite** (Whitney's Clefairy, Haunter, Magneton, Dragonair, the rivals' Haunter/Golbat, Lyra's Pidgeotto and Girafarig). When scaling evolved the mon, an Eviolite from the table is skipped and the row's own item stays. A test covers Whitney's Clefairy evolved to Clefable.

## Tests

- `tests/polished_cart_scaling_test.lua`: catch-up cases (Mareep 15 to 48, Haunter 39 to 46, raise 0 unchanged), the fixed table (Gloom, Poliwhirl, Scyther, Tyrogue by stats, Eevee), the move rule (2 at most, status kept, power check, evolution move first, under 6 without evolving unchanged). The old "Haunter already at 38: the row's choice" and "Onix already past 34" cases flip.
- Rogue: one case that `env.evolve` still uses today's rule.
- The full driver battery once, since scaling touches every trainer battle with LEVEL SCALING on (it is off by default, so the default battery should not move).

## Decided

1. Eevee: one target per trainer (my call, 07:43).
2. Threshold for B: 6 levels (my call, 07:43).
3. Ursaluna stays as today (D not picked).

## Changes while coding

(empty)
