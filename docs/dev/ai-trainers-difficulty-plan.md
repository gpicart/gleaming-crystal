# Plan: the AI, the trainers and the difficulty after their second audit

gpicart asked (2026-12-01) for another audit of the battle AI, the trainers
and the difficulty: the items, the teams, the Pokemon, whether they scale
well, whether the difficulty makes sense, whether anything gets stuck and
whether the tactics are used well. The goal, in his words: always the
illusion of playing against another person.

The audit built on the first one (`battle-ai-audit-plan.md`) and did not
redo it. It ran `tools/ai_report.sh` on Normal, Hard and Ultra with both
player policies (5,904 battles of the 984 trainers), and dumped every
trainer's team as the battle really builds it (through `Battle.new`, where
the `trainer.party` hook runs Scaling and Challenge) in four settings: no
scaling, a player ten levels over the trainer, a reference of 50 and a
reference of 80.

gpicart chose everything as recommended (decision card, 2026-12-01): the
six PRs below, Ultra with an identity of its own, Normal taking the fixes
that make it believable and not stronger, LEVEL SCALING All by default on
Hard and Ultra, no luck items on Hard, and ordinary trainers evolving on
Hard and Ultra only.

## What the audit measured (main 7b8186d, no scaling unless said)

| 984 battles, the player always attacks | Normal | Hard | Ultra |
|---|---|---|---|
| Battles the AI wins | 138 | 285 | 303 |
| Bosses that win (of 183) | 108 | 163 | 166 |
| Player Pokemon knocked out per battle | 2.13 | 3.27 | 3.42 |
| A potion used with a knock-out move available | 43 | 80 | 73 |
| A switch with a knock-out move available | 14 | 24 | 25 |
| Potions above half HP | 0 | 39 | 39 |
| Battles with four or more sleep moves | 10 | 43 | 43 |
| A non-damaging move at a quarter HP or less | 275 | 112 | 109 |
| Failed or immune moves | 20 | 34 | 21 |
| Battles at the 80-turn cap | 0 | 0 | 0 |

Nothing gets stuck: the longest battle took 54 turns, three or four per
DIFFICULTY pass 40, and no battle has more than four switches.

**The ladder has two steps, not three.** Ultra differs from Hard in three
things only: full EVs at the first two gyms, bosses always with six, and two
companions for a team of one. From the second badge the bosses are the same,
and the AI is the same.

**The AI heals when it could finish.** `Ai.tryItem` reads the HP and never
the damage: 80 potions on Hard with a move in hand that knocks the player's
Pokemon out, and 24 switches. On Hard the "carry" answer at the roll sites
also heals above half HP (39).

**No sleep clause.** Hard uses a sleep move on 61% of its chances and on
every fresh Pokemon of the player: Psychic Greg used 16 in one battle,
Eusine 12. Hypnosis misses one time in three and is repeated (33 times at a
quarter HP or less).

**Hard's sets repeat.** Share of the ordinary trainers' Pokemon carrying the
move:

| | 3-4 badges | 5-7 | 8 | 9-15 | 16 |
|---|---|---|---|---|---|
| Attract | 17% | 22% | 24% | 26% | 18% |
| Swagger | 0% | 12% | 13% | 11% | 10% |
| Dig | 0% | 3% | 21% | 16% | 10% |
| Focus Blast | 0% | 0% | 8% | 9% | 14% |

Attract is chosen 90 times in 1,470 chances: a dead slot. Dig (250 uses) and
Fly (60) give the player a free turn to switch to an immune Pokemon. With
one or two badges 90 Pokemon come out with one to three moves, fewer than on
Normal.

**Ordinary trainers fade.** With eight badges the AI knocks out 0.70 of the
player's Pokemon per battle on Normal and 1.86 on Hard, against 2.23 and
4.04 with three or four. Kanto's ordinary trainers are level 51 to 60 and
the player leaves Lance at 61 to 66 (measured 2026-11-11). Teams average 2.2
to 2.6 Pokemon all game; 83 ordinary trainers of level 45 or more have one.

**Unevolved at high levels (no scaling).** 152 Pokemon on Normal and 72 on
Hard are eight or more levels past their evolution level (Magikarp,
Bulbasaur, Remoraid; a Metapod at 64); 186 and 91 stone or trade rows are
unevolved at level 45 or more (Pikachu, Magmar, Magneton, Machoke). With
LEVEL SCALING on none to three are left: the catch-up rule already does it.

**Items.**

- The bag belongs to the class, not the battle: Silver heals with a Super
  Potion at level 49, Proton with a Hyper Potion at level 14, Whitney with
  one at 21. `TrainerBag.lua` only lifts a raised team's potions. Lyra and
  Elm carry nothing; Hard's full bag only doubles what is there.
- A scaled Pokemon that evolves keeps the ROM's Eviolite: 27 to 35.
- A Choice item with status moves: Cap's Scizor (Choice Band, Swords Dance,
  Roost) and seven more on Hard. Lyra's Ampharos: Assault Vest with Agility.
  Muscle Band or Wise Glasses with no attack of that side: five (Blanche's
  Blastoise, Ivy's Victreebel).
- An Oran Berry at level 40 or more: four rows, and Bugsy's Parasect raised
  to 79 (a boss row `TrainerBag` did not lift).
- Focus Band, BrightPowder, Quick Claw and King's Rock are 14% of the
  ordinary trainers' items on Hard (26% with one or two badges).
- Proton at the Slowpoke Well gets no Hard items (0 of 3): the Rocket boss
  classes have no table and are not in `Scaling.SPECIAL_BOSSES`.

The limit of all the win counts: the simulated player is weak (a fixed team,
no items, no EVs, never switches). They compare runs; they are not the real
difficulty. PR 6 is for that.

## The PRs

Independent of each other: they can be coded in parallel. Each PR gives the
report's numbers before and after (`tools/ai_report.sh --base`), unit tests,
and the `ai` and `challenge` drivers.

### PR 1: finish before healing (every DIFFICULTY, small)

- `Ai.tryItem` and `Ai.maybeSwitch` first ask whether a move knocks the
  player's Pokemon out at the minimum roll (`AiSharp`'s lethal reading,
  usable on Normal too). If one does, no item and no voluntary switch,
  unless the player moves first and a shown move knocks the enemy out (then
  a priority knock-out if it has one, else the item or the switch as today).
- A healing item needs danger: at or under half HP **and** the player's best
  shown damage (the assumed STAB when nothing is shown) takes what is left in
  two hits or fewer. Never above half HP. Full Heal and the X items keep
  their rules.
- Normal: a stat-down or a set-up move at a quarter HP or less is
  discouraged (+2); a healing move there is kept only when it heals more
  than the player's last hit took.
- Targets: potions with a knock-out available under 5 per DIFFICULTY (from
  43, 80, 73); potions above half HP 0; non-damaging moves at a quarter HP
  on Normal under 150 (from 275).

### PR 2: Hard's sets with variety (Hard and Ultra, medium)

In `Sets.lua` and `Themes.lua`:

- Attract and Swagger leave the general status ranking: only a class whose
  theme likes them takes them (CHARM for Attract, THUGS for Swagger), one per
  team at most.
- A two-turn attack (Dig, Fly, Solar Beam without sun, Sky Attack) is taken
  only when the Pokemon has no one-turn attack of that type with 70 power or
  more to choose; never two of them in a set.
- An attack under 85 accuracy (Focus Blast) only when it is the Pokemon's
  only super-effective coverage of that type and no 90+ accuracy attack of
  the type exists in its pool.
- A cap inside a team: the same non-STAB move on two Pokemon at most.
- From one badge a set has four moves whenever the pool (level moves, the
  TMs of the badge) has four.
- `tools/sets_report.lua` prints each of these shares. Targets: Attract
  under 5% of ordinary Pokemon, Swagger under 4%, Dig plus Fly under 5%,
  three-move sets with one or two badges under 20 (from 90).

### PR 3: a sleep clause, and no hammering a move that fails (every DIFFICULTY, small)

A new layer without a flag (as REFLECT), trainer battles only:

- While one of the player's Pokemon sleeps from the enemy's move, a sleep
  move on another is dismissed.
- A status move that missed or failed twice in a row from the same Pokemon
  is discouraged (+2) until it uses another move.
- A sleep move at a quarter HP or less is discouraged when the enemy is the
  slower one.
- Targets: battles with four or more sleep moves under 10 on Hard (from
  43); the same status move three turns running under 20 (from 47 and 55).

### PR 4: items that fit (every DIFFICULTY, small)

- `TrainerBag.lua`: the potion follows the team's highest level in every
  trainer battle, not only for a raised team, and down too (bands as today:
  Potion under 20, Super from 20, Hyper from 40, Max from 55, Full Restore
  from 60). The Elite Four, Lance, Red, Leaf and Blue keep their rows.
- A boss with an empty bag (Lyra, Elm) gets one potion of its band on Hard
  and Ultra.
- An Eviolite on a Pokemon that scaling evolved becomes the row's second
  choice: Leftovers from three badges, else a Sitrus Berry.
- A raised boss row's Oran Berry becomes a Sitrus Berry from level 30 (the
  ordinary rule, extended to bosses).
- `Items.lua`: a Choice item or an Assault Vest only on four attacks; Muscle
  Band and Wise Glasses only with two attacks of that side. Focus Band,
  BrightPowder and King's Rock leave the repertoire; Quick Claw stays for
  one and two badges only.
- By hand: Cap's Scizor (Choice Band to Life Orb), Lyra's Ampharos (Assault
  Vest to Leftovers), Blanche's Blastoise and Ivy's Victreebel take the
  item of their attacking side; the Rocket boss classes get `Items.team` on
  their bare slots as the named characters do.
- A test walks every team on Hard at 8 and 16 badges and fails on any of
  these misfits.

### PR 5: Ultra's identity, the late ordinary trainers and evolutions (Hard and Ultra, medium)

- LEVEL SCALING's default follows DIFFICULTY on the new-game screen: All on
  Hard and Ultra, Off on Normal. The row stays the player's to change.
- Ultra: bosses are always raised to the reference plus two, whatever the
  LEVEL SCALING row says; every ordinary team of one or two Pokemon gets
  company up to three (today a third of them), `Company.EXEMPT` unchanged.
- Hard and Ultra with no raise: an ordinary trainer's Pokemon that is past
  its evolution level evolves (`Scaling.evolve`'s catch-up rule and fixed
  targets, the other-method levels as today). A list keeps the jokes:
  the Bug Maniacs' cocoons, the Fishers' Magikarp, Carter's three starters,
  any row holding an Everstone.
- The Options page's description of each DIFFICULTY says what it changes, in
  one line each. The README's AI section says a harder game brings sharper
  opponents, never the tactics.
- Targets: unevolved past the level on Hard under 15 (from 72); ordinary
  solo teams on Ultra 0 outside the exempt classes.

### PR 6: a better simulated player (tooling, medium)

`tools/ai_audit.lua` gets a third policy, `--policy human`:

- A team built by `Sets.moves` with items and the EVs a player has by that
  badge, at the level curve measured on 2026-11-11 instead of the trainer's
  top level.
- It switches when its attacks do not touch the enemy or a shown move
  knocks it out and a bench Pokemon takes it better; it uses a potion at a
  third HP (three per battle); it sets up when it survives two hits.
- The report adds, per badge band, the win rate of ordinary trainers and of
  bosses, so the next change to the ladder is measured against a player and
  not against a punching bag.

Order when not in parallel: 1, 3, 4, 2, 5, 6. PR 5 is the only one a player
feels in the levels; it goes after 4 so the bags are right when the teams
rise.

## Not in this plan

- Polished's joke teams and repeated species inside a team stay.
- Normal's teams and sets stay Polished's; only PRs 1, 3 and 4 reach Normal.
- The Battle Tower and the other prebuilt rosters are not touched.

## Changes while coding

PR 6 (the simulated player):

- `tools/ai_report.sh --policy human` plays the player the plan asks for:
  Cyndaquil, Pidgey, Mareep, Geodude, Bellsprout and Poliwag, evolved by
  `Scaling.evolve`'s trainer rule, three to six of them (one or two against
  the first rivals), with `Sets.moves` at the guessed badges,
  `challenge/Items.lua`'s held items from one badge, and 20 EVs plus 40 a
  badge (510 at most) spread over the six stats.
- The level curve: only its ends were measured on 2026-11-11 (61 to 66
  after Lance, 70 to 76 at Red; the simulation's scripts were not kept).
  The steps between follow the gyms, a player meeting each leader a level
  or two under its ace: 16, 20, 24, 28, 32, 35, 39 and 45 from one to eight
  badges, 55 with ten, 62 with twelve, 70 with sixteen. With no badge the
  player has the trainer's top level plus one, up to 12.
- The potion by badges: Potion, Super Potion from two, Hyper Potion from
  six, Max Potion from ten; three per battle, at a third HP or less, never
  when its attack knocks the enemy out first or the enemy's worst hit takes
  the healed HP. One voluntary switch per enemy Pokemon. A set-up move
  (not accuracy or evasion) up to +2 while the enemy's worst hit takes
  less than half its HP. After a faint it sends the bench Pokemon that
  takes the enemy best. The threat is the enemy's shown moves; before any
  is shown, the enemy's own (a player who knows the species).
- `--scaling off|bosses|all` sets LEVEL SCALING for the run (the reference
  is the human team, built before the battle).
- The report adds the AI's wins per badge band, ordinary trainers and
  bosses apart, and the player's switches and potions. "Player KOs per
  battle" reads the team's size (a new `pTeam` column; an older TSV counts
  six).
- The band with no badge is not to be trusted: the badges are guessed from
  the trainer's top level, and about a hundred rows of twelve or under
  belong to trainers met later (Swimmers with a Starmie at 9, a Dragon
  Tamer's Dragonite at 12, Veterans with Skarmory at 10). The human
  policy's player meets them with one to three Pokemon and loses four in
  ten on every DIFFICULTY.
- One battle of 2,952 reached the 80-turn cap on Hard without scaling: Erika's
  Sunflora with Healing Light in the sun outheals Typhlosion's Fire Blast.
