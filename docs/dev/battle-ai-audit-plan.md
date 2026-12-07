# Plan: the battle AI after its audit

gpicart asked (2026-11-26) for a full check of the trainer AI: does it
all make sense, and which tactics or trainers do not work. The audit read
`Ai.lua`, `AiSharp.lua`, `AiResidual.lua`, `Sets.lua` and `Themes.lua`, and
then played 1,966 battles in the running game: each of the 983 trainers on
Normal and on Hard, against a stock team of six at the trainer's top level
that always uses its strongest move. Every enemy decision was written down
with the score of each move (about 20,000 rows).

gpicart chose all four PRs below (decision card, 2026-11-26).

## What the audit measured (main c015cde)

| | Normal | Hard |
|---|---|---|
| Battles the AI wins (of 983) | 132 | 264 |
| Bosses that win (of 106) | 61 | 94 |
| Player Pokemon knocked out per battle | 2.04 | 3.23 |
| Choices that are a coin between the best attack and a status move | 25% | 13% |
| A knock-out available and not taken | 10 to 16% up to 7 badges | 0% |
| Switches | 134 | 397 |

Moves that fail or are never judged, on every DIFFICULTY:

- **Teleport** fails in every trainer battle (the engine's
  `EFFECT_TELEPORT`: `if not self.wild then return fail`), and the AI picks
  it as Polished would, where it switches out: 39 of 46 uses failed.
- **Mirror Coat** has no AI_Smart handler, and AI_Aggressive counts it as
  the strongest attack (only `EFFECT_COUNTER` is left out), so Counter
  always scores worse: Wobbuffet's Mirror Coat failed 14 times of 18 on Hard.
- **Disable** against a Pokemon that has not moved yet: 15 failures.
- **Belly Drum** under half HP (Normal, before Smart): 3 of 12 failed.
- **Spikes**: 4 uses in 95 chances on Hard. AI_Cautious discourages it
  after the first turn and nothing asks for it.
- **An immune only attack** is still "the best" (`d >= best` from 0), so
  nothing dismisses it once Aggressive has dropped AI_Types: 24 Licks into
  a Normal type.
- Counter, Encore, Disable and Earthquake-on-Dig read
  `b.pendingPlayerMove`, the move the player chose **this** turn. Polished
  chooses before the player's menu and sees the turn before.

Hard's own rules that play badly or repeat:

- **Swagger** is Hard's most used status move (196 uses; Hypnosis 114). It
  shares Attract's rule, which encourages it on the first turn of each of
  the player's Pokemon, whatever their attacking side and the user's HP.
- **Leer, Growl, Screech** are encouraged on the first turn of each of the
  player's Pokemon (`SETUP_FIRST = "pass"`): 163 uses, one by a Bayleef at
  3% HP.
- **Defense Curl and Curse** are scored like Swords Dance.
- **Three switches in four** are "a faster player knocks me out": 199 of
  397 at a quarter HP or less.
- **Sleep** is used in 197 of 662 chances and paralysis in 115 of 953: a
  status move without a rule ties the best attack. The same tie picks
  Will-O-Wisp or Sing at 15% HP. Rest shares Recover's thresholds: a
  Snorlax sleeps at 63% HP.

Four rough changes were tried on Hard, 983 battles and three seeds each:
no flight at a third HP or less, no Swagger, sleep whenever the target is
healthy, no first-turn stat-down, and the four together. None moves the
result past the noise (3.20 to 3.28 knock-outs per battle; today 3.21 to
3.25). So PR 3 and the Swagger rule are about how a battle feels (shorter,
less of the same move), not about a stronger AI. The simulated player never
switches, sets up or uses an item; the list of failing moves does not
depend on that.

## Scope

- Trainer battles only; not the Battle Tower or a prebuilt roster
  (`AiSharp.active`'s and `AiResidual.active`'s tests).
- No boss team changes: 94 of 106 bosses beat the stock team on Hard.
- Teleport as Polished's switching move is a new mechanic, not an AI fix:
  out of this plan.
- Spikes as a team tactic (a setter that leads) needs the party order
  changed, which `Themes.lua` never does: out of this plan.

## PR 1: moves that fail (every DIFFICULTY), and the report tool

In `Ai.lua`, through `Ai.REDUNDANT` (AI_Basic, on from no badges):

- Teleport is redundant in any trainer battle.
- Disable and Encore are redundant while the player's Pokemon has no
  `lastMove`.
- Belly Drum is redundant at half HP or less, or with Attack at +6.
- Substitute is redundant at a quarter HP or less.

The board (`boardOf`): the strongest attack is chosen among the attacks
that are not immune and not `EFFECT_COUNTER` or `EFFECT_MIRROR_COAT`. With
none, there is no strongest, and AI_Aggressive dismisses every immune
attack.

Counter and Mirror Coat: one rule for both, by the move's own category,
in a layer without a flag (so it runs without Smart): the count of shown
attacks of that category as today, and the "last move" test on
`volatile(player).lastMove`. With both in the set and a last move, the one
of the other category gets +1.

No reading of this turn's choice: `S.EFFECT_ENCORE`, `S.EFFECT_DISABLE`
and `predicted` (Earthquake, Magnitude, Gust) read `lastMove`, which is
what Polished's `wCurPlayerMove` holds when the AI chooses.

The tool: `tools/ai_report.sh` runs the audit's driver (kept out of the
driver batch) and prints the table above plus the failed moves, the status
moves' use against their chances, and the switches by reason. `--variant`
and `--seed` as the audit used. The audit's driver and scripts are in the
project folder (`auditoria-ia/`).

Checks: unit tests for each rule; the report before and after in the PR
(Teleport, Mirror Coat and Disable failures near zero).

## PR 2: status and stat moves with a reason (Hard and Ultra)

One new layer without a flag, `VALUE`, in `battle/AiValue.lua`, a no-op
off Hard. It reuses `AiSharp.threat` (shown moves and the assumed STAB) and
the board's damage, as `AiResidual` does.

- **Swagger** stops sharing Attract's rule on Hard. Encouraged (-1) only
  when the player's Pokemon is a special attacker (its Sp. Atk above its
  Attack, as `AiSharp.assumedMoves` reads it), is not confused, and the
  user takes three hits or more; discouraged (+2) otherwise. In
  `Sets.lua`, a disruptor's second status slot takes Swagger only when the
  pool has no confusion move or Attract; `Themes.THUGS` likes Screech and
  Glare instead of Swagger.
- **Stat-down moves** (AI_Setup's "down" arm on Hard) follow the race
  instead of the first turn: encouraged (-2) when the user takes three
  hits or more, its best attack needs more than two hits, the stat is
  above -2, and the stat matters (Attack down against a physical player;
  Defense or Sp. Def down when the user's best attack is on that side);
  discouraged (+2) otherwise. PUNISH's exemption stays.
- **Defense-only boosts** (Defense Up, Sp. Def Up, their +2 forms, Defense
  Curl without Rollout in the set) pass `AiSharp.setup` only when the
  player's strongest threat is on that side.
- **Sleep** on a target without a status: -2 unless the user is knocked
  out before it acts. **Burn**: -1 against a physical player, +1 against a
  special one.
- **Low HP**: at a third HP or less, with the next hit knocking the user
  out, every status move that does not stop that hit gets +2 (sleep and
  paralysis from a faster user are left alone).
- **Rest** above half HP gets +2 unless the set has Sleep Talk.
- **Spikes and Toxic Spikes**: -2 on the user's first turn when the player
  has three or more Pokemon left and the user takes two hits or more; +2
  when the player has two or fewer left.

Checks: unit tests; `challenge.lua` scenes for Swagger and sleep; the
report (Swagger well under 196, sleep above half its chances, no status
move at a quarter HP by a tie).

## PR 3: fewer flights (Hard and Ultra)

In `AiSharp.wantsSwitch`:

- the second reason (a faster player's shown move knocks the Pokemon out)
  applies only above a third of its HP;
- no switch, for any reason but "no attack touches", when a move of the
  user's knocks out now and goes first.

Checks: unit tests; the report (switches at a quarter HP or less near
zero, total switches about half of today's 397).

## PR 4: Normal takes a sure knock-out

A layer without a flag, `FINISH`, for trainer battles on Normal: the move
that knocks out at the minimum roll gets -2 (the most accurate of
several, a priority move first), from no badges. Nothing else of Hard's
comes to Normal; the moves that fail are PR 1's, on every DIFFICULTY.

Checks: unit tests; the report ("knock-out not taken" on Normal near
zero, Normal's wins still well under Hard's).

## Order

PR 1, 2, 3, 4, each with the report's numbers in its description. PR 1
adds the tool the others are measured with.

## Changes while coding

PR 1:

- The cart registers Counter and Mirror Coat as one effect,
  `EFFECT_COUNTER_BY_CATEGORY` (`Moves.lua`), so Polished's
  `AI_Smart_Counter` handler and Aggressive's "not Counter" never matched
  in the game: both moves were "the strongest attack" and neither had a
  rule. The REFLECT layer and the board match all three effect names, and
  read the category the engine's Counter reads (the cache's, by id).
- AI_Basic also dismisses an attack the player is immune to, in a trainer
  battle, from no badges: at 0 badges (and on Hard at 0) no layer read the
  type, and Lick into a Normal type failed 12 times in 55 on Normal.
- Belly Drum still fails when a faster player hits first and leaves the
  user at half HP (7 of 14 on Normal); reading the player's damage is
  PR 2's kind of rule and is left there.
- `tools/ai_report.sh` runs Ultra as well (`--diff`); `--base` prints
  every number as before -> after.

PR 2:

- Speed-down moves (Scary Face, String Shot) follow the race too: the
  stat matters against a faster player. Accuracy and evasion drops keep
  Polished's rule (they have their own AI_Smart handlers).
- Belly Drum (PR 1's leftover) is dismissed on Hard when the player moves
  first and its hit leaves the user at half HP or less.
- The low-HP rule also leaves Protect, Detect, Endure, Substitute and a
  heal from a faster user alone: each stops or outlasts the hit.
- `challenge.lua`'s screen scene puts the Totodile to sleep first: on Hard
  the Noctowl now opens with Hypnosis, and the screen comes after.
