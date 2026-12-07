# Plan: a plan B against the type that blanks a set (Hard and Ultra)

gpicart's playtest, 2026-12-02: a trainer's Raichu used Thunder Wave on his
Typhlosion, which is Fire/Ground in Polished 3.2.3. The AI half is fixed
(PR #842: a move that fails for sure goes below every move that may work).
This plan is the other half: the trainer's Pokemon should carry something
that touches that Pokemon at all.

gpicart chose (decision card, 2026-12-02): every immunity, Hard and Ultra.
Normal stays Polished.

## What was measured

Every trainer team as built for battle (`teams.tsv` of the 2026-12-01 audit,
natural levels, Hard: 2,908 Pokemon with an attack). A set is **blanked** by
a type when that type is immune to some of its attacks; **no answer** when it
is immune to all of them; **weak answer** when the best attack left has 50
power or less.

| Blanking type (immune to) | No answer | Weak answer |
|---|---|---|
| Ghost (Normal, Fighting) | 135 | 266 |
| Normal (Ghost) | 28 | 29 |
| Ground (Electric) | 8 | 61 |
| Steel (Poison) | 7 | 52 |
| Flying (Ground) | 0 | 77 |
| Fairy (Dragon) | 0 | 9 |

- Every one of them is a set Sets.lua picked: no row with its own moves is
  in the list (Lt. Surge's Jolteon and Magnezone are picked sets too), so no
  hand-written table is needed.
- Ghost is the real hole, not Ground: Rattata, Caterpie, Hoothoot, Machop,
  Tauros and Sentret with only Normal or Fighting attacks, Magikarp at any
  level. Many of the early ones have nothing else to learn (no TMs before
  three badges); the rule below can only use what the pool has.
- Ground: Surge's Jolteon (Wild Charge, Thunder Wave, Agility, Thunder) and
  Magnezone (Light Screen, Double Team, Wild Charge, Zap Cannon), the
  Pichus and Pikachus of the first routes, and Voltorbs, Magnemites,
  Flaaffys with Tackle or Quick Attack as the only plan B.

Why: `Sets.lua`'s coverage slot picks the attack that adds the most
super-effective types. It never asks whether one type is immune to every
attack already chosen, so a Raichu with Surf in its pool may still take
Quick Attack, and a set of two STABs that one type blanks (Normal and
Fighting against Ghost) gets no third attack to fix it.

## The change (one PR)

In `Sets.moves`, before the coverage scan:

1. **The blanking type**: after the STABs are taken, the type (if any) that
   is immune to every attack chosen so far (`data.type_chart`, multiplier 0:
   Ground, Ghost, Normal, Flying, Dark, Steel, Fairy; abilities like
   Levitate are not counted).
2. **The answer**: when there is one, the coverage slot takes the best
   attack of the pool that touches it, by the same value the picker uses
   (power, accuracy, STAB, side), with the usual rules (no two two-turn
   attacks, shaky only when nothing sure touches, the team cap of two). An
   off-side attack is allowed here below `Sets.COVER_SHARE` when nothing on
   the better side touches: something beats nothing.
3. **Three-attack shapes**: when both STABs are blanked by the same type
   (Normal + Fighting), the third attack is the answer.
4. **Two-attack shapes** (wall, disruptor): the coverage slot is already the
   second attack; the answer goes there.
5. Nothing changes when the pool has no attack that touches the type (a
   Rattata at level 4) or the set is not blanked.

Bosses' and rivals' sets picked by Sets.lua get it too (Surge included).
Rows with their own moves keep them, as today.

## Measured before and after

- The table above, again, from a new teams dump: no answer and weak answer
  per type (target: no answer only where the pool has nothing).
- `tools/ai_report.sh --diff hard,ultra` (attack and human policies, 3 seeds):
  AI wins, failed or immune moves, "no attack touches" switches.
- `AUDIT_PLAYER` runs with a Fire/Ground Typhlosion and a Ghost Mismagius as
  the player: AI wins and immune moves against them.
- `tools/sets_report.lua` diff: which sets changed, to read a sample by hand.

## Tests

`tests/polished_cart_challenge_sets_test.lua`: a Raichu with Surf in its
pool takes it over Quick Attack; Normal + Fighting STABs take a third attack
that touches Ghost; no answer in the pool leaves the set as before; a set not
blanked is unchanged; Normal difficulty is untouched.

## Changes while coding

- **A hand table after all.** The teams dump's `rowMoves` column did not
  tell rows with their own moves apart: Polished's written rows (Lt.
  Surge, Agatha, Karen, Silver, Koga, Red, Chuck, Archer, Eusine and a few
  ordinary trainers) keep their moves on Hard, so the picker never sees
  them. They get 25 reviewed rows in `SideRows.lua` (the physical-special
  table, Hard and Ultra only), each changing one move for an attack of the
  same pool that touches the blanking type. Kept out: the first rivals'
  Gastly and Haunters (Lick and Night Shade are all they have), Pokemon
  with Foresight, Smeargle, Metapod, Kakuna and Magikarp. The ROM check
  now accepts a move the row already had (Hi Jump Kick, Screech).
- **Measured** (main 94a133a -> this PR, natural levels, no answer at all):
  Hard Ghost 135 -> 123, Normal 28 -> 16, Ground 11 -> 9, Steel 7 -> 5;
  Ultra Ghost 140 -> 125, Normal 26 -> 17, Steel 10 -> 5. At reference
  level 80 on Hard: Ghost 29 -> 15, Steel 19 -> 6, Ground 5 -> 2. What is
  left is mostly 0 badges (Polished's level-up moves) or a pool with
  nothing else (Rattata, Caterpie, early Gastly).
- `ai_report` attack policy, 3 seeds: AI wins Hard 317/315/317 ->
  317/325/317, Ultra 421/427/434 -> 441/429/440; "no attack touches"
  switches down on every run. Human policy: Hard 284 -> 285, Ultra 349 ->
  359. Sucker Punch, a common answer to Normal types, fails more often (the
  engine fails it into a status move).
