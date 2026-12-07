# Plan: the bosses' sets after the new moves (a touch-up)

gpicart asked (2026-12-02), once the learnset audit
(`learnset-audit-plan.md`) and the TMs, tutors and egg moves
(`tm-tutor-egg-plan.md`) had landed: do the bosses' teams and strategies
(`boss-sets-plan.md`) have to be made again, at least on Hard? On the options
card he chose the **targeted touch-up**: fix what the new lists broke, put
the new moves where they are a boss's identity, keep the teams and their
tactics.

## What was measured

On main `da64cec`, every written team (`BossSets.TEAMS`) against the lists
MOVESETS GLEAMING gives (level-up, TM, HM, tutor, egg), at each row's level.
The scripts and their output are in the project files
(`sets-jefes/reauditoria-movimientos-nuevos/`).

- **163 teams, 868 Pokemon, 3466 moves.**
- **The boss test is blind to the new lists.**
  `tests/polished_cart_boss_sets_test.lua` reads `levelMoves`, `tmhm`,
  `tutorMoves` and `eggMoves` from the cache, which are the ROM's. It passes
  today whatever the learnset audit changed.
- **About 45 moves in 40 teams are no longer learnable** at the row's level:
  - 22 are Mean Look on the Gastly line, Misdreavus, Mismagius and Ariados
    (Morty, Silver's Gastly, Haunter and Gengar in 15 teams, Agatha,
    Janine): the audit's lists dropped the move from those lines.
  - About 14 are learned a few levels later now (Haunter's Pain Split at 29
    for a level 27-28 row, Magneton's Tri Attack at 34 for 33, Butterfree's
    Sleep Powder at 15 for 14, Cloyster's Shell Smash at 44 for 38, Miltank's
    and Chansey's Fresh Snack, Starmie's Recover and Hydro Pump, Heracross's
    Megahorn and Close Combat, Mismagius's Power Gem, Rattata's Crunch).
  - The rest left their line: Alolan Persian's Play Rough and Feint Attack
    (Karen, Piers), Spark on Mareep and Jolteon, Magnemite's Sonic Boom,
    Yanma's Bug Bite.
  - Not counted: Pikachu's Surf (PikachuForms adds it at play time) and the
    armored Mewtwo's Psystrike (the ROM's own row).
  - One `up` move is no longer learnable either.
- **No boss uses any of the 24 new moves.** A crude count (a newly legal
  attack of the Pokemon's type and side, stronger than the set's attack of
  that type) finds candidates on 292 Pokemon in 135 teams; in 58 the gain is
  under 15 power (Liquidation for Waterfall).
- **The ordinary trainers need nothing.** `Sets.pool` reads the species'
  lists as the game has them: on Hard 1065 of the 1550 rows without moves of
  their own already get another set, 238 with a new move. On Normal the last
  four level-up moves changed on 1441 rows and none is left without an
  attack.
- **The sets' shapes are already varied.** Of the 868 sets, 28% carry a
  set-up move, 21% two or more status moves, 21% four attacks, 23% three
  attacks and a status move, and 4% a priority attack; only 5 teams have two
  thirds of their Pokemon in one shape. The thin one is priority.
- **Hard is at its ceiling.** The waves' reports had the AI winning nearly
  every boss battle on Hard against the report's player. More power on the
  bosses is not wanted.

## The decisions

1. **A touch-up, not a rebuild.** Species stay, and so does each team's
   `plan` but where decision 9 changes a Pokemon's archetype. A row changes
   only for one of the reasons below.
2. **Legal means legal under MOVESETS GLEAMING.** The test and the report
   read the lists the game has under GLEAMING (`Learnsets.listFor`,
   `Teachables.listFor`), a regional form its own. Under MOVESETS POLISHED
   the bosses fight with the same sets: the new moves exist in both modes.
3. **Mean Look goes back to its lines.** The Gastly line, the Misdreavus
   line and the Spinarak line learn it by level again, at a level that keeps
   every row using it legal. It is the trap Morty and Silver are built on;
   22 sets are not rewritten for it.
4. **A move learned a few levels late is fixed in the set**, not in the
   list: the row takes the move it has at that level (Fresh Snack for a
   level 21 Miltank is a set question, the list is not moved for a boss).
   A lost move is replaced by the one that does its job in the new list.
5. **A new move goes into a set only as the boss's identity.** One of:
   - the leader's or Elite Four member's type (Draco Meteor on Clair's and
     Lance's Dragons, Foul Play on Karen, Lava Plume on Blaine, Discharge on
     Lt. Surge, Leaf Blade on Erika, Poison Fang on Koga, Janine and the
     early Rocket rows, Phantom Force on Morty with its Power Herb, Triple
     Axel on Pryce, Psycho Cut on Sabrina's and Will's physical Psychics,
     Liquidation or Wave Crash on Misty's physical Waters);
   - an early set under the power cap that had no attack of its type on its
     side (the new 40 to 65 moves: Mud Shot, Struggle Bug, Snarl, the fangs,
     Mirror Shot, Shadow Sneak, Pixie Slap, Vacuum Wave), in `moves` or in
     its `up` list;
   - a rival's or a special character's ace whose line got the move as its
     new best attack by level.
   It replaces the move doing the same job; a tactic move of the `plan`
   never leaves for it. A gain under 15 power with no better effect is not a
   reason. One swap a Pokemon at most; the estimate is 60 to 90 rows.
6. **Hard does not get harder.** Every PR runs `tools/boss_report.sh` before
   and after on the teams it touches; a battle whose AI win rate on Hard
   rises is shown to gpicart with the swap that did it.
7. **Only what the AI plays well** (the standing rule of the tactics list).
   Four of the new moves are measured before any boss carries them: Foul
   Play (the foe's Attack), Draco Meteor (its own Sp. Atk drop), Phantom
   Force (a charge turn: Power Herb only, as `BossSets.TWO_TURN` asks) and
   Triple Axel. A move the AI misplays stays out, or its gap is fixed in
   that PR when it is small.
8. **gpicart sees the swaps before they are coded**: one review page per
   PR, only the rows that change, old move beside new, with the reason.

9. **A different archetype where the new moves open one** (gpicart,
   2026-12-02: "since it is four PRs anyway, look at the bosses and see
   whether some get a different archetype"). PRs 3 and 4 read every team for
   it, two Pokemon a team at most, the icons included (their species stay,
   their job may change). The archetypes the new moves make possible:
   - the weakening attacker: Snarl or Struggle Bug (Sp. Atk down on every
     hit), Mud Shot (Speed down), in place of a plain attack;
   - the spreader that still attacks: Lava Plume and Discharge (30% burn or
     paralysis) in place of a status move and an attack;
   - the Foul Play wall: a bulky Pokemon with a poor Attack that hits with
     the foe's (Umbreon, Alolan Persian);
   - the revenge killer: Shadow Sneak and Vacuum Wave give priority to lines
     that had none (the shape with the fewest sets today);
   - the multi-hit breaker: Dual Chop and Triple Axel against a Focus Sash or
     Sturdy, with Technician where the line has it;
   - the one-shot nuke: Phantom Force with its Power Herb, Draco Meteor as
     the last move of a Dragon that has done its job.
   The item, nature and ability follow the new job, and the team's `plan`
   line is rewritten. Each archetype goes through PR 2's probe first
   (decision 7), and decision 6 holds: a change that makes Hard harder is
   shown, not slipped in.

## The PRs

The regional forms' own TM, tutor and egg lists are in (#884): decision 2
reads them. The numbers above are from before it; PR 1 measures again.

### PR 1: legal again (small)

- The boss test's `legal` reads GLEAMING's lists, form-aware; the same
  function serves `tools/boss_report.sh` (a "not learnable" column).
- Mean Look back on its three lines (decision 3), `docs/dev/learnsets/
  report.md` regenerated.
- The other illegal moves and the `up` move fixed in the sets (decision 4).
- No new move yet. The report before and after on the touched teams.

### PR 2: the four moves, measured (small)

- Probe teams in `tools/boss_tactics.lua` for Foul Play, Draco Meteor,
  Phantom Force with Power Herb and Triple Axel, and for decision 9's
  archetypes; the tactics list in `boss-sets-plan.md` gains their lines.
- A small AI or picker fix when the probe finds one (`Sets.value` rates Foul
  Play by the user's Attack today).

### PR 3: the new moves on the story's bosses (medium)

The waves `johto_leaders`, `elm`, `rivals` and `league_kanto`: review page
(the swaps and the changed archetypes), report before and after.

### PR 4: the rematches and the special characters (medium)

The waves `rematches`, `specials_a` and `specials_b`, the same way. The
CHANGELOG line and a zip from main close the plan.

PR 1 and PR 2 are independent and go in parallel; PR 3 and PR 4 wait for
both and go in parallel with each other.

## Tests

- `tests/polished_cart_boss_sets_test.lua` against the cache, with the new
  `legal`: it fails on main today and passes after PR 1.
- The `bigteams`, `bossparity` and `ai` drivers on each PR; no full battery
  (the standing playtest rule).

## Not in this plan

- The ordinary trainers: the picker already follows the new lists.
- The 260 ordinary rows with Polished's own moves (101 of their moves are
  in no GLEAMING list): they keep them. A plan of its own if wanted.
- Normal: Polished's boss teams stay.
- New AI layers, species changes, archetypes the new moves did not open.

## Changes while coding

### PR 1

- Measured again on main `0a6443d` (after #884) with the test reading the
  GLEAMING lists (`tools/boss_legal.lua`, which the test requires): 25 moves
  failed. A move the ROM's own row already had still passes (Pikachu's Surf,
  the armored Mewtwo's Psystrike, Whitney's Miltank's Fresh Snack, Jasmine's
  Magneton's Tri Attack, the rivals' Magnemite's Sonic Boom, Karen's Alolan
  Persian): that rule of the test did not change.
- Mean Look by level: the Gastly line at 12, the Misdreavus line at 16, the
  Spinarak line at 24.
- One list moved against decision 4: the Shellder line's Shell Smash from 44
  to 38. Pryce's Cloyster (38) is built on it (`plan`: "Sneasel and Cloyster
  set up and break") and nothing else in its list sets up; the two decisions
  disagreed and the tactic won.
- The sets: Bugsy's Yanma Bug Bite -> Struggle Bug (its only Bug attack at
  14); Morty's Mismagius Power Gem -> Psybeam; Cheryl's Chansey Fresh Snack
  -> Rest (Natural Cure) and her Clefable Healing Light -> Fresh Snack (egg);
  Yellow's Rattata Crunch -> Super Fang; Piers's Raticate `up` Crunch ->
  Sucker Punch, his Alolan Persian Feint Attack -> Bite (Technician as
  before); Archer's and Eusine's Haunter Pain Split -> Giga Drain; Marlon's
  Starmie Hydro Pump -> Surf, Recover -> Pain Split (egg); Miki's Jolteon
  Spark -> Thunder Fang (the same 65 physical paralysing hit: Discharge took
  Hard from 2 wins in 5 to 3, Thundershock to none in 10); Lyra's Mareep
  Spark -> Confuse Ray (Swift is out of the boss sets); Elm's Heracross
  Megahorn -> X-Scissor, Close Combat -> Low Kick.
- The report's "not learnable" column was left out: the test now fails on
  any, so it would always be empty.

### PR 2

- The four moves and every decision 9 archetype play
  well once the AI counts Triple Kick's kicks and halves a herbless
  two-turn attack; the results are in `boss-sets-plan.md` ("The new
  moves, measured"). PRs 3 and 4 may use all of them; Phantom Force only
  with its Power Herb.

### PR 3

Decision 5 and 9 on the waves `johto_leaders`, `elm`, `rivals` and
`league_kanto` (75 teams): 31 rows in 29 teams, one move each, never more
than two Pokemon a team.  The candidates were every new move each row can
learn at its level under GLEAMING and under its stage's power cap; a move
went in only as the boss's identity or as one of decision 9's archetypes,
in place of the attack doing the same job.

- **The starters' own moves** (decision 5, the line's new best attack by
  level): Typhlosion's and Quilava's Flamethrower or Fire Punch -> Lava
  Plume, Feraligatr's and Croconaw's Waterfall -> Liquidation, on Elm's
  last two teams, Silver's eight teams from the Underground on and Lyra's
  six from 4 badges on.  Lyra's and Silver's earlier starters keep theirs
  (Liquidation is over Morty's cap; Lava Plume is learned at 26).
- **The leaders' and the League's type** (decision 5): Jasmine's Magneton
  Thunderbolt -> Discharge (it still has Thunder Wave); Pryce's Sneasel
  Icicle Crash -> Triple Axel (the multi-hit breaker); Clair's special
  Dragonair Dragon Pulse -> Draco Meteor, and Lance's special Dragonite and
  his Alolan Exeggutor the same (the one-shot nuke); Blaine's Magcargo
  Flamethrower -> Lava Plume and Lt. Surge's Lanturn Thunderbolt ->
  Discharge (the spreaders that still attack); Erika's Victreebel Power Whip
  -> Leaf Blade.
- **Foul Play walls** (decision 9): Karen's two Umbreons Dark Pulse -> Foul
  Play, Blue's Umbreon Feint Attack -> Foul Play.
- **The Rockets**: Ariana's Arbok (both) Poison Jab -> Poison Fang.
- Each changed `plan` line says the new job.

Left alone, with the reason:

- Morty: Phantom Force (90) is over his cap of 80, and Shadow Sneak is in
  none of his lines' lists.
- Dead in the report, so taken out again: Koga's Crobats' Poison Fang (0
  of 19 chances; their Poison Jab was dead before too, Brave Bird always
  wins), Proton's Crobat's Poison Fang (0 of 47) and Archer's Houndoom's
  Snarl (0 of 9; Dark Pulse and Flamethrower knock out first).  Koga keeps
  his sets: no other row of his plays a weaker poisoning hit.
- Misty: Kingler's Crabhammer is stronger than Liquidation, and her
  special Waters have nothing new.  Will and Sabrina: Psycho Cut is not in
  Wyrdeer's lists and the others are special.  Bruno: every Fighting type
  already has its priority.  Falkner, Bugsy, Whitney and Chuck: nothing
  under their caps that does a job better.
- Priority (Shadow Sneak, Vacuum Wave): no row in these waves learns one
  where it would be its only priority.  Left to PR 4.

Measured (`tools/boss_report.sh --ids` on the 31 teams first touched, Hard, 8
seeds, main `b195c5e` before): the AI wins every one of them before and
after (248 of 248), the player's knock-outs unchanged.  Uses of the new
moves against their chances: Foul Play 95 of 139 (Karen's Umbreons 32/41
and 34/48, Blue's 29/50), Liquidation 136 of 232, Lava Plume 84 of 160
(Silver's Typhlosion 33/45), Discharge 10 of 31, Poison Fang 19 of 138
(Arbok now leads with Earthquake: a weaker Arbok, not a stronger one),
Draco Meteor 5 of 8 (Clair).  Pryce's Sneasel, Lance's Dragonite and
Exeggutor and Erika's Victreebel never reached the field in the report:
those battles end before them; PR 2's probes cover their moves.

### PR 4

Decisions 5 and 9 on the waves `rematches`, `specials_a` and `specials_b`
(88 teams): 16 rows written, 18 Pokemon in 17 teams (Agatha's and
Flannery's second battles copy their first), one move each, never more
than two a team.  Same method as PR 3: every new move each row can learn at
its level under GLEAMING and its stage's cap, kept only as the boss's
identity or a decision 9 archetype, in place of the attack doing that job.

- **The leaders' rematches** (decision 5): Clair's Kingdra (in its rain)
  and Assault Vest Ampharos Dragon Pulse -> Draco Meteor (the nuke); Lt.
  Surge's Magnezone Thunderbolt -> Discharge (it poisons and protects:
  the spreader that still attacks); Blaine's Magcargo Flamethrower -> Lava
  Plume; Pryce's Technician Weavile Icicle Crash -> Triple Axel (the
  multi-hit breaker, every kick under Technician's 60); Erika's Leafeon
  Seed Bomb -> Leaf Blade.
- **Priority** (decision 9, the revenge killer PR 3 left here): the Thick
  Club Alolan Marowaks of Morty's rematch and Agatha's two battles Shadow
  Claw -> Shadow Sneak.
- **Foul Play walls** (decision 9): Blue's rematch Umbreon Dark Pulse ->
  Foul Play, Buck's Umbreon Sucker Punch -> Foul Play, and Zuki's Umbreon
  gets it in its `up` list for Feint Attack (95 is over Morty's cap).
- **The specials' own types**: Flannery's Magcargo Flamethrower -> Lava
  Plume; Jessie and James's Arbok Poison Jab -> Poison Fang (the Rockets,
  as Ariana's); Cheryl's Nidorina Thief -> Poison Fang (decision 5's early
  set with no attack of its type; Poison Jab stays its `up`); Rei's first
  Ninetales Flame Charge -> Lava Plume (a physical move on a special
  Ninetales; Flamethrower stays its `up`); Carrie's Houndoom Dark Pulse ->
  Snarl (the weakening attacker beside Will-O-Wisp).

Tried and taken out again, dead in the report as in PR 3: Janine's Crobat
Poison Fang (2 of 59 chances; Poison Jab was 0 of 72) and Yellow's
Butterfree Struggle Bug for its U-turn (0 of 14).  Kept although barely
played: Blaine's and Flannery's Magcargo Lava Plume (1 of 31), whose
Flamethrower was dead before (0 of 30); the burn chance comes free when
it fires.

Left alone: Misty (Crabhammer beats Liquidation), Falkner, Bugsy,
Whitney, Chuck, Jasmine, Brock, Sabrina (nothing that does a job better),
the Kimono Girls but Zuki (one Pokemon each, already built round a
move), Lorelei, Marlon, Valerie, Cynthia, Steven, Lawrence and the other
post-League guests (their attacks are already stronger, or the new move is
a gain under 15 with nothing better), Kukui's Exeggutor Draco Meteor
(under Trick Room it would be the strongest nuke in the waves).

Measured (`tools/boss_report.sh --waves rematches,specials_a,specials_b`,
5 seeds, main `b195c5e` before): Hard 9+ badges 304/325 -> 311/325, 3-4
badges 74/90 -> 72/90; Ultra 313/325 -> 313/325, 88/90 -> 85/90.  The
two touched battles that rose were run again with 20 seeds each
(`--ids`, before on main): Flannery 6 -> 10 of 20, Rei 17 -> 20 of 20;
an untouched control in the same run (Miki) moved 4 -> 8 of 20, so both
are within the report's noise, and Rei's rise is the one a real swap
could explain (Lava Plume 26 of 46 chances, where Flame Charge was 5 of
34).  Uses of the new moves: Foul Play 137 of 307 (Buck's Umbreon 40 of
56), Lava Plume 27 of 77, Poison Fang 3 of 9, Shadow Sneak 4 of 24,
Snarl 5 of 7, Triple Axel 2 of 3, Discharge 0 of 2; Clair's, Erika's,
Morty's and Cheryl's new moves never reached the field.
