# Plan: sharper AI reading, wild AI, wild evolutions and third Pokemon

Written 2026-11-15 from a brainstorm. I picked ideas 1 to 6 of the brainstorm at 09:30, and at 09:51 cut idea 6 to a third of the short teams. Five PRs, each small or medium. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 43ebdbf (#238). The engine is the pinned gen1recomp v0.4.2 (73eb3bd).

## What exists today

- **The replacement after a faint is the party's order.** The engine's `Battle:resolveFaints` picks `Battle.firstHealthy(self.enemyParty)` (`src/battle/gen2/Battle.lua`), with no hook, on every difficulty. Polished 3.2.3 does not: `GetEnemySwitchTarget` (`engine/battle/core.asm`) calls `GetSwitchScores` and sends the bench's best matchup. The cart already ports that routine as `Ai.switchScores` (`cart/runtime/battle/Ai.lua`), and uses it only for the voluntary switch. So this is a parity gap on Normal too, like phase 18's AI_Setup find.
- **Stat moves on Hard are a fixed habit.** `AiSharp.SITES` answers `SETUP_FIRST = "pass"` (a stat move on the first turn is always encouraged) and `SETUP_LATER = "pass"` (always discouraged after it). A player who knows it gets a free turn against every Pokemon with a stat move, and a trainer never boosts when it is safe later.
- **The threat reads only shown moves.** `AiSharp.threat` walks `usedMoves`. On the first turn against each of the player's Pokemon the list is empty, so the AI believes nothing can hurt it.
- **Wild Pokemon pick a random move.** `Battle:vanillaEnemyMove` reads `Ai.flagsOf(self.trainer and self.trainer.attributes)`; a wild battle has no trainer, the flags are 0 and the move is `moves[rand]`. That includes the cart's daily alpha (every DV 15, hidden ability, a held item) and the static legendaries.
- **WILD SCALING never evolves.** `Scaling.wildLevel` only raises the level (the header says "no evolution"). Since #238 trainers evolve on a raise and wild Pokemon do not: with a reference of 50, Route 29 gives a Pidgey at 40.
- **Short teams.** Of Polished 3.2.3's 955 trainer rows, 195 have one Pokemon and 285 have two. Phase 18 gave them items and sets on Hard but not company.

## PR 1. The replacement after a faint (idea 3)

Two layers, in `Ai.lua` and `AiSharp.lua`:

- **Every difficulty (parity):** in a trainer battle that is not a link battle, the Pokemon sent after a faint is `Ai.switchScores`' best bench index, as the ROM. A tie keeps the first, as `GetSwitchScores` does. With no trainer, or when the routine answers none, the engine's first healthy stays.
- **Hard and Ultra (`AiSharp.active`):** the pick is `AiSharp.incoming(Ai, b)`: Polished's score, the last shown move's resistance on ties, and never one a shown move knocks out while another is alive.
- Prebuilt rosters (Battle Tower, Factory, Hall, Arcade, Trial Isle) keep the parity layer only, as they keep Polished's AI today.

Mechanism: the engine has no hook, so this is a patch (a new row in `docs/dev/cart-seams.md`). `Battle.resolveFaints` is wrapped; while it runs for a trainer battle, `Battle.firstHealthy` called with the enemy's party answers the AI's pick. The player's side and every other caller are untouched. The mutual-faint path (`pendingEnemyIndex`) goes through the same call, so it is covered.

Tests: `polished_cart_ai_replacement_test.lua` (the ROM's pick against a three-mon bench, the tie, a link battle untouched, Hard's pick skipping the one that dies), and one scene in the `challenge.lua` driver.

Risk: this changes Normal. It changes it toward the ROM, and the leaders' order of appearance will differ from what the drivers have seen so far (the ace may come earlier or later). The battery will say whether any driver leaned on the order.

## PR 2. Reading the damage (ideas 1 and 2)

`AiSharp.lua` only; Hard and Ultra only.

**The assumed STAB (idea 2).** A new `AiSharp.assumedMoves(b)`: for each type of the player's active Pokemon with no shown damaging move of that type, one assumed move of that type:

- power by the player's badges: 40 with none or one, 60 with two to four, 80 with five to seven, 90 from eight on;
- category from the Pokemon's own stats, the higher of Attack and Special Attack (Polished splits physical and special by move, so the type does not decide it);
- 100 accuracy, no priority, no effect.

Once four moves are shown, nothing is assumed. The species' types are what a player sees on the screen, so the AI still reads nothing hidden: not the moveset, not the item, not the move chosen this turn.

`AiSharp.threat` gets an `assume` flag. Where it is used:

| Decision | Shown moves | Assumed STAB |
|---|---|---|
| Stat moves (below) | yes | yes |
| The priority knock-out (`LETHAL_FIRST`) | yes | yes |
| The switch because a knock-out is coming | yes | **no** |
| The replacement that "dies" (`incoming`) | yes | **no** |

The switch stays on shown moves on purpose: with assumptions a trainer would leave on the first turn against any super-effective type, and a battle of switches is slow and reads as cheating.

**Stat moves by the damage (idea 1).** `SETUP_FIRST` and `SETUP_LATER` stop being constants. `AiSharp.SITES` accepts a function; for a stat-up move the answer is "encouraged" when all of these hold, and "discouraged" otherwise:

1. the player's threat (shown and assumed, maximum roll) is under half of the enemy's current HP, so it survives two hits;
2. the enemy has no move that knocks out now (`lethalBoard.kos` is empty);
3. the stage the move raises is under +2 (one boost of a +2 move, two of a +1), so it does not boost forever.

For a stat-down move (Growl, Leer, Sand-Attack; the same layer and sites) Polished's first-turn rule stays as phase 18 left it: encouraged on the player's first turn only. The evasion and accuracy sites have their own rows and are not touched.

Tests: `polished_cart_aisharp_test.lua` grows: the assumed moves by type, badges and category; nothing assumed at four shown moves; the three conditions each failing in turn; the switch not triggered by an assumption; Normal's suite still unchanged. The driver's Swords Dance scene is rewritten for the new rule.

## PR 3. Alphas and legendaries with an AI (idea 4)

A new `cart/runtime/battle/WildAi.lua`.

- **Who:** the daily alpha on every difficulty (it is the cart's, under EXTRAS). The static one-off battles (Polished's legendaries, the Red Gyarados, Sudowoodo, Snorlax) on Hard and Ultra only, so Normal stays Polished's. Roamers never (they flee), nor grass, water, rod, tree or rock encounters.
- **What:** Polished's layers Basic, Types, Smart, Status and Aggressive, plus the badge layers the trainers get. On Hard and Ultra also the lethal layer and no coin flips (the sites that apply; a wild Pokemon has no switch and no bag).
- **Never chosen by a wild AI while another move is usable:** Explosion and Self-Destruct, Memento, Roar, Whirlwind and Teleport. The first three would take the catch away from the player; the last three end the battle.

Mechanism: `Ai.patch`'s wrap of `EngineAi.flagsOf` already adds the badge layers for a trainer. `WildAi` adds a second case: a wild battle marked by the alpha's script (`Alpha.TAG`) or met through a scripted `loadwildmon` + `startbattle` on a species of the legendary list (`Beasts.lua` reads it already) gets the flag word above. `AiSharp.active` learns the same mark.

Tests: `polished_cart_wild_ai_test.lua` (an alpha has flags on Normal, a legendary only on Hard, a grass encounter never, the six moves filtered, a mon whose only moves are filtered still acts). Driver: the alpha's existing scene checks that a super-effective move is preferred over a resisted one across seeds.

Risk: a legendary that heals and boosts with sense takes longer to catch on Hard. That is the point of Hard, and Normal is not touched.

## PR 4. WILD SCALING evolves the rare slots (idea 5)

`Scaling.lua` and the `encounter.roll` link that applies `wildLevel`.

- With WILD SCALING on and a raise above 0, a **rare slot** evolves as a trainer's Pokemon does since #238: `Scaling.evolve` with the catch-up rule at the slot's final level, the fixed targets, never past what the level allows.
- **Rare slots:** grass and cave slots 4 to 7 (10, 5, 3 and 2 percent, 20 percent of the table together); the third water slot (10 percent); the last entry of a rod's list, a Headbutt tree's set and a Rock Smash rock's. The common slots stay base forms, so every base form is still caught where it always was.
- Eevee's target is a hash of the map, so a map always gives the same one.
- The slot's form is kept when the target has it (as trainers' forms are).
- The DexNav and the Pokedex's area page keep showing the table's own species. A line in the DexNav's status row is out of scope.
- The alpha already goes to its highest legal stage; the honey tree and the Sweet Scent follow this rule through the same call. The Bug-Catching Contest, roamers, statics and gifts are untouched, as today.
- Nuzlocke's dupes clause reads the base form, so an evolved slot counts as its line.

No new option row: it is part of what WILD SCALING means, and the row is off by default.

Tests: `polished_cart_scaling_test.lua` grows (a rare slot evolves, a common one does not, raise 0 changes nothing, the water and rod rules, Eevee stable per map). Driver `options.lua`'s wild scaling scene reads an evolved rare slot.

Risk, said plainly: a player with WILD SCALING on can catch an evolved Pokemon on an early route in one battle in five. That is already true of its levels (a level 40 Pidgey evolves with one Rare Candy), so the gain is small and the wild battles stop looking wrong.

## PR 5. A third Pokemon on Hard (idea 6)

A new `cart/runtime/battle/challenge/Company.lua`, a step of `Challenge.trainerParty` before the sets and items (they must see the final team).

- **Who:** one in three of the ordinary trainers (`Challenge.kind == "trainer"`: Hard or Ultra, one badge or more, not a boss, not prebuilt) whose team has one or two Pokemon (my call, 09:51: a third of them, not all). Which third is a hash of the class and the trainer (`hash % 3 == 0`), so it is always the same trainers, on every save and every rematch, and the test can count them against the cache (about 160 of the 480 rows). Teams of three or more stay. On Ultra a chosen team of one gets two.
- **The species:** from the grass, cave or water table of the map the trainer stands on, any time of day, at its highest stage legal at the level (`Generated.stageAt`), never a species the team already has, never a legendary. On a map with no table (a gym, a building, a city), or when the table has none left: a species of `Generated.pool` for the regions the player can reach that shares a type with one of the team's Pokemon. That keeps a gym's trainers on the gym's type.
- **Which one:** a hash of the class, the trainer and the slot, so a rematch is the same team (phase 18's rule).
- **The level:** the team's lowest level after LEVEL SCALING. The new Pokemon goes **first**, so the trainer's own Pokemon remain the last ones: the prize money (read from the last Pokemon's level) and the "ace" do not change.
- It then takes the sets, spreads and items of phase 18 like any other row.
- The randomizer's All mode maps it like the rest of the team.

Tests: `polished_cart_challenge_company_test.lua` (who gets one and that it is a third of the short teams, the map's table, the type fallback in a gym, no repeats, stable hash, the level and the position, Normal untouched). Driver `challenge.lua`: a Route 32 trainer with three.

Risk: small since the cut to a third: about 160 battles get a Pokemon longer on Hard. The extra experience is small too, so this no longer does much for the gap phase 32's balance table measured.

## Order, tests and battery

1. PR 1 (replacement), then PR 2 (reading), then the battery once for both (`--fresh`, Normal), plus the Hard report run phase 18 used (`DRIVER_DIFFICULTY=hard`) to compare with its 90/100.
2. PR 3 (wild AI), PR 4 (wild evolutions), PR 5 (company), then the battery again and a second Hard report.
3. Unit tests (`scripts/test.sh`) on every PR. CI is ignored (no minutes); PRs merge on local tests, as in phases 31 and 32.
4. Docs: one results file `docs/dev/ai-wild.md` at the end, the README's difficulty section and the GUIDE's Hard page updated for the third Pokemon and the wild AI, a CHANGELOG entry.

## Not in this plan

- Polished's encounter tables are not changed (ideas 7 and 8 of the brainstorm were not picked).
- No new option rows.
- Nothing predicts the move the player chose this turn or reads an unseen move.

## Changes while coding

- PR 1: the patch wraps `Battle.firstHealthy` too (only while `resolveFaints` runs with the enemy down, and only for the enemy's party); the pick is computed once per call, so the "is anyone left" question and the send agree.
- PR 2: the stat-up rule is a seam of its own (`Ai.sharp.setup`, called by `AI_Setup` for a stat-up move) rather than a function in `AiSharp.SITES`: a roll byte can only encourage on the first turn and only leave alone after it, and the plan's rule needs both "encouraged" and "discouraged" on any turn. `SETUP_FIRST` and `SETUP_LATER` now only answer stat-down moves, as the plan says.
- PR 2: the assumed moves carry ids of their own (`CART_ASSUMED_<TYPE>_<CATEGORY>`), registered in `Rules.state.categories`, because the cart's damage reads a move's category by its id. Double Team and Minimize count as raising evasion for the +2 cap.
- PR 3: a static is any wild battle a script opened with `loadwildmon` (the `script.command` hook; `randomwildmon` and the trainer loads clear it) on a species of `WildAi.STATICS` (the eleven legendaries, Gyarados, Sudowoodo, Snorlax). The alpha is the battle whose enemy is `Alpha.state.battle`. The six moves are dismissed by a `WILD` layer (+80) in the `ai_classes` registry, like phase 18's `LETHAL`. The driver check is a scene in `challenge.lua` (a marked Staryu against a Geodude) rather than in `alpha.lua`, which phase 33 is fixing in parallel.
- PR 4: a rod's, tree's, rock's or honey tree's "last entry" is the last row of the list the roll read, unless an earlier row has the same species (then nothing on that list is rare). The honey tree's list is the one its draw used. The driver check went to `scaling.lua` (its WILD SCALING scene), not `options.lua`, which has no wild scaling scene. A rare slot's form is dropped when the target has none of that name.
- PR 5: the species come from the cache's own tables (encounters and pokemon, as the wanderer's), loaded once; the map is the world's map at the time the team is built. The fallback pool is the wanderer's (Johto, plus Kanto after the Hall of Fame). A legendary or any "no eggs" species is never picked. The ROM's rows move down by the number added, so phase 18's sets still read each trainer row for its own Pokemon. Counted on the cache: 479 short teams, 154 chosen. The driver scene takes the first chosen trainer with two Pokemon (Aroma Lady Holly), not a Route 32 one, since the scene builds teams away from their maps.
- Drivers: the new replacement order made `navel.lua` meet a double faint on Leaf's last Pokemon (the forced party list opens after the win; the driver now picks a Pokemon there) and made `rogue.lua`'s floor 6 trainer win (a stand-in 15 levels down out of chain mode).
- Psychic Inver's `script.command` link now has priority -1: `WildAi`'s new link reordered the unstable chain and put it outside ScriptLink's, which broke the random berry reward (see `ai-wild.md`).
