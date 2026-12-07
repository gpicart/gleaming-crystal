# Plan: trainer movesets and tactics on Hard

Written 2026-11-17 from the thread on trainer movesets and tactics. I asked at 10:04 UTC that ordinary trainers stop taking "the last four moves" and, on Hard above all, carry moves and tactics that fit them. After the brainstorm I chose, on a card at 10:09 UTC, "A + B + C (all)": a new rule for the sets, class themes with a team tactic, and the AI layers early. No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

This is three PRs. All of it sits under DIFFICULTY Hard and Ultra, where the cart already replaces Polished's sets. DIFFICULTY Normal stays Polished 3.2.3 as it is: the last four level-up moves, the class's flat EVs, the class's AI flags. There is no new option row.

The plan is written on `main` at 3eb21da. The code waits for the inherited-moves PR (`docs/dev/inherited-moves-plan.md`), since both read learnsets.

## What was checked before planning

Measured on the cart's own cache (`polished-v33`, built from the ROM), with two scratch scripts kept in the project folder (`movesets-entrenadores/sim.lua`, `sim2.lua`). The badge count of each trainer was guessed from its level, and 213 rows are badge-levelled (their level is not in the row), so the counts are close, not exact. PR 1's report tool replaces them.

- **Hard does not take the last four today.** From one badge, `cart/runtime/battle/challenge/Sets.lua` (phase 18, PR 4) picks four moves for every row without moves of its own: the best STAB, a STAB of the second type, a coverage attack, then a set-up move, else a status move, else another attack. Items, natures and EVs follow from the result (`Items.lua`).
- **How many.** 878 ordinary trainers hold 2240 Pokemon. 1790 of them (80%), in 729 trainers, have no moves of their own and get the rule's set. The 77 boss rows (412 Pokemon) have hand-made tables (`Bosses.lua`) and are not touched here.
- **The rule beats the last four.** Pokemon without one STAB attack: 227 with the last four, 67 with the rule.
- **The rule has one shape.** 1497 of the 1790 sets (84%) are "three attacks and a set-up move". 1516 carry a set-up move.
- **The set-up often does not fit.** 439 of those 1516 raise a side most of the set's attacks do not use: Flareon with Calm Mind, Tentacool with Swords Dance. Curse is handed out 365 times, to Houndour and Remoraid among others. `Sets.SETUP_RANK` ranks by effect only.
- **The better side is read from base stats alone.** 938 chosen attacks are on the Pokemon's weaker side. Azumarill counts as a special attacker (Sp. Atk 60 over Attack 50) although Huge Power is one of its abilities.
- **Priority has no value.** 543 Pokemon leave a priority attack of their learnset out. Arcanine drops ExtremeSpeed for Dig.
- **No variety.** The pick has no hash: every Staryu at a level has the same four moves.
- **The AI is behind the sets.** Of the 116 ordinary classes, 77 have `AI_SETUP` and 60 have `AI_SMART` from their class. The others get Setup at 6 badges and Smart at 16 (`Ai.BADGE_LAYERS`, Polished's `.AddBadgeFlags`). A Pokemon can carry a set-up move from one badge that its trainer does not know when to use. The Smart layer already scores weather, the screens, Spikes and healing (`Ai.lua`, `S.EFFECT_*`).
- **Not checked:** how a trainer Pokemon's ability is decided before `Challenge.trainerParty` runs; whether every tactic move of PR 3 has a Smart handler (PR 3 lists what to verify). Nothing was run in a battle.

## The decisions

1. **Hard and Ultra only.** Normal is Polished's. The gate stays `Challenge.kind`: an ordinary trainer from one badge; bosses, prebuilt teams (Tower, Factory, Hall, Arcade, Trial Isle, Inver) and the first routes are as today.
2. **A row with its own moves keeps them.** As today. Polished's 450 hand-given sets stand.
3. **By rule, not by hand.** No per-Pokemon tables: 1790 rows are too many to curate, and LEVEL SCALING, its evolutions and the third Pokemon of `Company.lua` change species and levels after the ROM's row. The only hand-made data is the class table of PR 3.
4. **Stable.** The same trainer brings the same team every time. All variety comes from the hash `Items.lua` already uses (class, trainer, slot). Nothing is stored.
5. **The pool grows a little.** Level-up moves at or below the level, TM and HM moves from three badges (as today), and tutor moves from five badges, under the same power cap (60 with 3-4 badges, 80 with 5-7, none from 8). Egg moves never. The inherited rows of MOVESETS GLEAMING stay the player's, as that plan decided.
6. **The AVOID list stays**, with one exception in PR 3 (Solar Beam on a team that brings the sun).
7. **Thief and Covet stay as they are** (my call, 2026-11-09).

## PR 1: the picker, second version (medium-large)

`Sets.lua` is rewritten in place; `Sets.moves` keeps its signature and gains the hash.

**The Pokemon as it fights.** The better side is the higher of Attack and Sp. Atk after the ability: Huge Power and Pure Power double Attack. The first thing to do while coding is to read where the ability comes from at this point of the chain and say so in the header.

**The value of an attack.** Power by accuracy, by STAB, by the side (as today), and then:

- a multi-hit move counts its expected hits (three; five with Skill Link), a double hit counts two;
- Technician multiplies a move of power 60 or less by 1.5;
- a recoil move loses a tenth, a draining move gains a tenth;
- a move that drops the user's own stats (Close Combat) loses a tenth;
- a priority move is not valued by power: it is a slot of its own (below).

**The archetypes.** A Pokemon is eligible for each archetype its stats and pool allow; the hash picks one among the eligible, by weight.

| Archetype | Eligible when | The four moves |
|---|---|---|
| Sweeper | the pool has a set-up move that fits (below) | best STAB, second STAB or coverage, coverage, the set-up move |
| Fast attacker | base Speed 85 or more, or no other archetype | best STAB, second STAB, coverage, a priority attack if the pool has one, else the next attack |
| Wall | HP + Defense + Sp. Def of 230 or more and the pool has a status move | best STAB, coverage, a status move, a healing move or a screen (else a second status move, else an attack) |
| Disruptor | the pool has two status moves of different kinds (sleep, paralysis, poison, burn, confusion, Leech Seed, Swagger, Attract) | best STAB, coverage, two status moves |

Weights: sweeper 3, fast attacker 3, wall 2, disruptor 2, so no shape can pass half of the sets on its own. A team gets at most two sweepers: a third eligible one takes its next archetype.

**A set-up move fits** when at least two of the set's attacks use what it raises. Swords Dance, Bulk Up, Hone Claws, Belly Drum and Dragon Dance need physical attacks; Nasty Plot and Calm Mind special ones; Growth and Shell Smash either. Curse needs physical attacks, a base Speed under 60 and a Pokemon that is not a Ghost. Agility alone needs a base Speed between 50 and 90. Belly Drum is last in rank, as today.

**Variety.** When two candidates for a slot are within a tenth in value, the hash picks. Two Pokemon of one species in the same team get different picks where the pool allows.

**The role is said once.** The archetype is written on the Pokemon for the length of the chain step; `Items.role` and `Sets.spread` read it instead of working a role out again from the moves. A sweeper and a fast attacker get the attacking natures and EVs; a wall and a disruptor the bulky ones.

**The report.** `tools/sets_report.lua CACHE [badges]` prints every ordinary trainer's set (class, trainer, species, level, archetype, moves, item, nature) and the summary counts. It is how the result is reviewed before merging, and it is the acceptance test:

- no set-up move that does not fit (0, from 439);
- sets with a set-up move: 40% or fewer (from 85%);
- no shape above 50% (from 84%);
- Pokemon without a STAB attack: not more than today's 67;
- fast attackers that have a priority attack in the pool and do not carry it: 0.

The summary before and after goes in the PR body.

**Tests.** `tests/polished_cart_challenge_sets_test.lua` grows: each archetype, the fit rule, the ability's side, the hash's stability, the two-sweeper cap. The `challenge` driver is updated for the sets it reads. No full battery while I playtest: unit tests and the challenge and scaling drivers.

## PR 2: the AI knows what it carries (small)

On Hard and Ultra, `Ai.withBadges` uses a second table for a trainer battle: Basic from 0 badges, Types, Status and Setup from 1 (when the sets start), Smart from 3. Aggressive and Risky stay at 8, as Polished's. Normal keeps `Ai.BADGE_LAYERS`.

Nothing else changes in the AI: the lethal layer, the switches with a reason, the set-up read by damage (stat-up only when the enemy survives two hits and cannot knock out now) are already there and now reach every ordinary trainer from the first gym.

**Tests.** `tests/polished_cart_ai_test.lua`: the two tables by difficulty. The `challenge` driver reads the flags of one early trainer.

## PR 3: class themes and one team tactic (medium)

**The class table.** `challenge/Themes.lua`, hand-made, one row per generic class: which archetypes it favours (the weights change), which status moves it likes (they win ties and near-ties in the status slots), and its team tactic. A class without a row is plain. A first draft, to be reviewed by me on the PR with the report beside it:

| Classes | Favours | Likes | Team tactic |
|---|---|---|---|
| Hiker, Ruin Maniac | wall | Rock and Ground attacks | Sandstorm |
| Swimmers, Sailor, Fisher | fast attacker | Water attacks | Rain Dance |
| Firebreather | sweeper | burn | Sunny Day |
| Skier, Boarder | fast attacker | Ice attacks | Hail |
| Psychic, Medium, Sage, Elder, Hex Maniac | disruptor | Confuse Ray, Hypnosis, Calm Mind | the screens |
| Super Nerd, Scientist, Rocket Scientist, Engineer, Juggler | disruptor | paralysis | the screens |
| Black Belt, Battle Girl | sweeper | Bulk Up, priority | none |
| Bug Catcher, Bug Maniac | disruptor | poison, paralysis | Toxic Spikes |
| Grunts, Biker, Roughneck, Burglar | disruptor | Toxic, Swagger, Sucker Punch | Toxic Spikes |
| Beauty, Lass, Aroma Lady, Cosplayer, Kimono Girl | disruptor | Attract, Sing, Charm | none |
| Gentleman, Rich Boy, Lady, Teachers, Nurse | wall | healing, Protect | the screens |
| Bird Keeper | fast attacker | Roost | none |
| Cooltrainers, Veterans, Ace Duo, Dragon Tamer | any, even weights | nothing | by the team (below) |
| Youngster, Schoolboy, Schoolgirl, Camper, Picnicker, Twins, PokeFans | fast attacker, sweeper | nothing | none |

**The team tactic.** One per team, on a team of three or more Pokemon (after `Company.lua`), from four badges:

- **Weather** only when it helps the team: at least two of its Pokemon gain from it (their STAB type is the weather's, or an ability the cart serves reads the weather). The setter is the first Pokemon in party order whose pool has the move; it takes the move in its last slot. On a sun team Solar Beam leaves the AVOID list; on a rain team Thunder's accuracy counts as 100 in its value.
- **The screens, Spikes, Toxic Spikes**: the first Pokemon in party order that learns one carries it in its last slot.
- **By the team**: a class with "by the team" brings weather when the rule above holds for one weather, else nothing.
- A team where no Pokemon learns the move has no tactic. A row with its own moves is never the setter.

The setter is not moved to the front: the party order is the ROM's (and Company's), and the AI's Smart layer decides when to use the move.

**To verify while coding:** each tactic move has a Smart handler that asks for it at the right time (`S.EFFECT_RAIN_DANCE`, `SUNNY_DAY`, `SANDSTORM`, `HAIL`, `REFLECT` and `LIGHT_SCREEN` exist; Spikes and Toxic Spikes have only the "already up" check and are to be read). A move without one is dropped from the table, not given a new handler, unless the handler is a few lines.

**The report** gains the theme and the tactic columns, and the counts: teams with a tactic, by kind. Docs: the DIFFICULTY section of the player guide gets a short paragraph on what Hard trainers bring.

**Tests.** A unit suite for `Themes.lua` (weights, the weather rule, the setter); the `challenge` driver fights one themed team.

## Order and size

PR 1, then PR 2, then PR 3. PR 2 does not depend on PR 1 and can be coded while PR 1's drivers run. PR 3 needs both. A zip after PR 2 and after PR 3, named by the newest PR it holds.

| PR | What | Size |
|---|---|---|
| 1 | the picker, the report tool | medium-large |
| 2 | AI layers by difficulty | small |
| 3 | class themes, team tactic, docs | medium |

Hard gets harder with each PR. The Hard report battery (140/151 on 2026-11-15) will lose more battles; that run waits until me says, and its losses are a report, not failures to fix.

## Out of scope

- Normal difficulty, bosses, prebuilt teams, wild Pokemon.
- Team sizes, levels, species (LEVEL SCALING and `Company.lua`).
- New AI behaviour beyond the layers of PR 2.
- Trainers using bag items; reordering the party.

## Changes while coding

- PR 2 was coded and merged first: PR 1 waits for the inherited-moves PR (both read learnsets) and PR 2 does not touch them. The Hard table applies wherever `AiSharp.active` is true (ordinary and boss trainers on Hard and Ultra, not the prebuilt rosters); the static legendaries' wild AI keeps Polished's table.
- PR 1: callers that pass no archetypes (the bosses' rows without moves and their extra Pokemon, the generated rosters, LEVEL SCALING's short raise) get the "classic" shape: three attacks, then a set-up move only when it fits, else a status move. Only the challenge step's ordinary trainers get the archetypes.
- PR 1: a priority STAB stands in as the first STAB when the pool has no other STAB attack (without it, Pokemon without a STAB rose from 52 to 69 in the report). The nature and EVs follow the side most of the set's attacks use, so a special-leaning Pokemon with a physical Swords Dance set gets Adamant or Jolly.
- PR 1: the report found no rows without a level in this cache, so the "badge-levelled" rows of the brainstorm were not left out; its "before" counts differ from the brainstorm's (620 set-up moves that do not fit, by the report's own rule, against 439) because the report's rule is stricter (Curse, Agility).
- PR 3: Spikes and Toxic Spikes are not tactics. Ai.lua has no AI_Smart handler that asks for them (only AI_Basic's "already up" check), so the Bug Catchers' and the Grunts' "Toxic Spikes" became "none", as the plan's rule says.
- PR 3: "likes" act on near-ties: an attack within a tenth of the best, a status move within one rank of the best, a fitting set-up move over a better-ranked one, Protect as a wall's fourth move. Charm, Sucker Punch and "priority" have no slot that reads them, so they were left out of the likes: Black Belts and Battle Girls favour sweepers and fast attackers (who carry the priority attack) instead.
- PR 3: a favoured archetype's weight grows by 2 (Themes.FAVOUR); with 3 the disruptors' shape reached 49% of the sets, near the 50% limit of PR 1.
- PR 3: the setter's move takes the last slot, except on a fast attacker, whose third attack makes room so it keeps its priority attack.
- After PR 3 (I asked to check that the trainers are coherent, 2026-11-17): an audit of the 1773 sets found 358 with two major status moves (Toxic and Will-O-Wisp: one at a time on the target), 254 with two attacks of one type, and weak off-side coverage (a special Jolteon with Dig). The second status move now prefers confusion, Leech Seed, Swagger or Attract after a major status (10 left, whose pools have no other); filler attacks take a new type first; coverage below 60% of the first STAB's value is taken only when nothing stronger adds any (Sets.COVER_SHARE). Two attacks of one type are left only where the pool has nothing else, or a fast attacker's priority attack shares its STAB's type.
