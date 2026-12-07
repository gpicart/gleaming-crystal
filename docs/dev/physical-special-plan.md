# Plan: physical or special, in the sets and in the choice of move

Written 2026-11-18 from the thread on rivals choosing physical or special attacks. I asked at 16:15 UTC that the rivals take into account whether a Pokemon is better with physical or with special attacks, both in the moves it carries and in the move it uses. After the brainstorm I chose, on a card at 16:18 UTC, "B: rivals and all of Hard": the rivals by hand, and every trainer of DIFFICULTY Hard and Ultra by rule. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

This is three PRs. DIFFICULTY Normal stays Polished 3.2.3 as it is, with one exception: Cap and Laser are not Polished's, so their teams are corrected on every difficulty. There is no new option row.

The plan is written on `main` at 41bc96f.

## Words

A Pokemon's **better side** is the higher of its Attack and its Sp. Atk as it fights. An **off-side attack** is a damaging move on the other side. A Pokemon is **judged** when its two base stats differ by 20 or more and its abilities do not include Huge Power or Pure Power; the others are mixed attackers and any attack suits them.

Moves whose damage does not come from the user's attacking stat (Night Shade, Seismic Toss, Super Fang, Sonic Boom, Counter, Mirror Coat, Foul Play, Body Press) are on neither side.

## What was checked before planning

Read in the code and counted with scratch scripts over three sources: the Hard report of 2026-11-17 (`tools/sets_report.lua`'s output after the coherence fixes), Polished 3.2.3's public source (base stats, move categories, `data/trainers/parties.asm`, `data/trainers/attributes.asm`) and `rivals/Cap.lua` and `rivals/Laser.lua`. The counts ignore which ability slot a Pokemon has and nothing was run in a battle: they are close, not exact. PR 2's report replaces them.

**Which move is used.**

- Polished's `AI_AGGRESSIVE` layer (`Ai.lua`, `L.AGGRESSIVE`) discourages every attack but the strongest. The strongest is found with the cart's own damage (`Ai.damage`, which calls `Rules.damage`): the user's real Attack or Sp. Atk against the target's real Defense or Sp. Def, with stat stages, items and abilities. A trainer with this layer already uses the right side.
- 77 of Polished's 122 classes have the layer from their class. Rival1, Lyra1 and every gym leader are among them. Cap and Laser take Rival1's layers.
- The other 45 classes (Youngster, Lass, Camper, Picnicker, Hiker, Fisher, both Grunts, both Swimmers, Sailor, Scientist, Biker and more) get it at eight badges, on Normal and on Hard alike: `Ai.HARD_BADGE_LAYERS` moved Types, Status, Setup and Smart early and left Aggressive at eight. Until then they pick among their attacks by type and by a roll.
- Hard's lethal layer (`AiSharp.lua`) only speaks when a move knocks out.

**Which moves are carried.**

- Cap and Laser, written by hand for this cart, 55 rows. Cap's Ampharos at level 31 has ThunderPunch and Fire Punch as its only attacks (Attack 75, Sp. Atk 125) and keeps Fire Punch at 40; his Flaaffy has Spark. Laser's Croconaw has Water Pulse at 24 and 31 (Attack 80, Sp. Atk 59); his Haunter has Sucker Punch at 28 and 35, which is a priority move and not a mistake.
- Silver, Polished's rows, 52 of 60 with their own moves. Of 34 judged, 13 carry an off-side attack and 6 carry mostly off-side attacks: Typhlosion with Flame Charge, Dig and Swift, later with Quick Attack, Dig and Flamethrower; Gastly and Haunter with Lick as their one attack.
- Lyra: 44 of her 48 rows have no moves. On Normal they take the last four level-up moves; on Hard the picker's classic shape.
- All of Polished's rows with their own moves: 554 judged, 157 with an off-side attack, 26 with mostly off-side attacks, 13 with nothing else.
- The Hard picker (`Sets.lua`) already reads the side: `Sets.physical` after Huge Power and Pure Power, and an off-side attack is worth a flat 0.6. Of 1064 judged chosen sets, 220 carry an off-side attack, 45 carry mostly off-side attacks and 23 nothing else. Jolteon with Thunderbolt, Dig, Strength and Quick Attack; Haunter with Shadow Claw, Lick and Sucker Punch; Voltorb with Spark, Rollout and Tackle beside ThunderShock; Tangela with Rock Smash and Leech Life before Swords Dance.
- The picker gives the nature and the EVs to the side most of the set's attacks use (a change made while coding the trainer-sets plan). So the Jolteon above gets Adamant or Jolly.
- Some rows cannot be helped: a Gastly at level 13 has Lick and nothing else that deals damage.

## The decisions

1. **Not a ban.** An off-side attack can be right: a priority move, or the only move that hits a type the set cannot touch. The rule is the damage the move is expected to deal with the stats the Pokemon has, never the category alone.
2. **Normal is Polished's.** Its rows, its last four moves and its AI layers stay. Only Cap's and Laser's rows change there, because they are this cart's.
3. **Polished's rows change on Hard and Ultra only**, through a table in the cart, as the bosses' items do today. The ROM's data is not touched.
4. **By rule where the picker already works, by hand where rows are hand-made.** The picker's sets (ordinary trainers, Lyra, the bosses' added Pokemon, the generated rosters, LEVEL SCALING's raise, `Company.lua`'s third Pokemon) follow PR 2's rule. Cap, Laser and Polished's own rows are reviewed one by one.
5. **Stable.** The same trainer brings the same team every time, as today.
6. **The engine is not touched.** Everything is in `cart/`.

## PR 1: Cap and Laser (small)

All difficulties. Every one of the 55 rows in `rivals/Cap.lua` and `rivals/Laser.lua` is checked against the Pokemon's learnset at its level (level-up moves, and the TMs the player could have by then, as the rows already assume).

- An off-side attack of a judged Pokemon is replaced by an attack on its better side of the same purpose (the STAB stays a STAB, coverage stays coverage) when its learnset has one at that level. Known cases: Ampharos 31 and 40, Flaaffy 21, Croconaw 24 and 31. Where the learnset has none the move stays.
- A priority move stays (Laser's Sucker Punch, Cap's Aqua Jet).
- A row's nature and EVs must point at the side its attacks use; the rows that carry them are checked too.
- Status moves, items, levels, species and the dialogue are not touched.

Test: `polished_cart_rivals_test.lua` gains a check that no judged Pokemon of Cap or Laser carries an off-side attack outside a short allow-list, each entry with its reason (priority, only coverage, nothing else at that level).

## PR 2: the picker and the AI on Hard (medium)

**The value of an off-side attack.** `Sets.value` replaces the flat 0.6 with the ratio of the two stats as the Pokemon fights: its base Attack and Sp. Atk after the ability (Huge Power and Pure Power, as today), the weaker over the stronger, kept between 0.3 and 0.9. A Haunter's physical move is worth 0.43 of its face value, not 0.6; a Nidoking's special move 0.9. A Pokemon that is not judged keeps both sides at full value.

**Who takes an off-side attack.** For a judged Pokemon:

- The first and second STAB are on the better side when the pool has a STAB attack there, whatever its power.
- A coverage or filler slot takes an off-side attack only when its value after the ratio reaches `Sets.COVER_SHARE` of the first STAB's. If none does, the slot goes to an attack on the better side, even of a type the set already has; if there is none, to a status move; an off-side attack is the last resort.
- A fast attacker's priority slot is as today: priority is not valued by power.
- A set-up move still has to fit the set's attacks (`Sets.fits`); with the attacks on the better side, a set-up move for the other side stops fitting on its own.

**The spread.** The nature and the EVs follow the Pokemon's better side when it is judged, and the set's majority only when it is not.

**The AI.** `Ai.HARD_BADGE_LAYERS` gives Aggressive from one badge, with the sets. The 45 classes that lacked it then use their strongest attack by the real damage, as the rivals do. Risky stays at eight. Polished drops the Types layer when Aggressive is on, and that stays. Normal keeps Polished's table.

**The report.** `tools/sets_report.lua` gains the counts of this plan: judged sets, sets with an off-side attack, with mostly off-side attacks, with nothing else, and the reason for each one left (priority, coverage that passed the share, nothing else in the pool). Before and after go in the PR.

Targets, on the report: sets with mostly off-side attacks from 45 to under 10, every one left explained by its pool; no judged Pokemon with a nature against its better side; Pokemon without a STAB attack not above today's 52; no shape above half of the sets.

Tests: unit tests for the ratio, the slots and the spread (Jolteon, Haunter, Azumarill with and without Huge Power, a mixed attacker); a unit test that a trainer with the Hard layers at one badge, holding one physical and one special attack of the same power and type, picks the one on its better side. The challenge, bigteams and scaling drivers run, since the added and raised Pokemon get their moves from the same picker.

## PR 3: Polished's own rows on Hard (medium)

A new table in `challenge/Bosses.lua` (or a module beside it if it grows): trainer id, slot, species, and the four moves that row has on Hard and Ultra. A test checks species and slot against the cache, as it does for the items.

- The rows are the judged ones that carry mostly off-side attacks: the 26 counted above, counted again with PR 2's report over the rows with their own moves. Silver's are among them.
- Each row is reviewed by hand. The replacement is a move of its learnset at its level under the picker's own limits (TMs from three badges, the power cap by badges), with the same purpose as the move it replaces. Status moves stay.
- A row can be kept as it is with a reason written beside it: a set that is off-side on purpose (the Tower Tycoon's special Dragonite), or a level with nothing better (Gastly's Lick).
- Rows with one off-side attack among several on the better side are left alone: most are coverage or priority.
- When LEVEL SCALING has evolved the slot, the table still applies if the slot's species is the row's or its evolution.

The prebuilt rosters (Battle Tower, Factory, Hall, Arcade, Trial Isle, Inver) stay out, as in every Hard plan.

Tests: the table against the cache; the bigteams driver's rival sections.

## Order and size

PR 1 stands alone and goes first. PR 2 next. PR 3 last, since it uses PR 2's report. A zip after each merge, named by the newest PR it holds.

| PR | What | Size |
|---|---|---|
| 1 | Cap and Laser by hand, all difficulties | small |
| 2 | the picker's ratio, slots and spread; Aggressive from one badge on Hard; the report | medium |
| 3 | Polished's off-side rows on Hard | medium |

Unit tests and the named drivers per PR, the drivers on my PC as the standing rule says. No full battery unless I ask.

Hard gets harder with PR 2: from the first routes an ordinary trainer uses its strongest attack every turn it attacks.

## Out of scope

- Normal difficulty beyond Cap and Laser.
- Team sizes, levels, species, items.
- The prebuilt rosters and wild Pokemon.
- New AI behaviour beyond the one layer of PR 2.
- The player's own Pokemon and MOVESETS GLEAMING.

## Changes while coding

**PR 1.** Of the five known cases only Ampharos changes. Decision 1 (expected damage, not the category) settles the others, with the plan's own measure (the weaker base stat over the stronger) and the moves the player could have by then (the Game Corner's prizes left out):

- Ampharos 31 and 40: Fire Punch becomes Dragon Pulse, Ampharos's evolution move and a STAB on its better side (85 against Fire Punch's 45 after the ratio). ThunderPunch stays at 31: its 75 x 0.6 = 45 beats ThunderShock's 40, and Thunderbolt is a Game Corner prize at that point.
- Flaaffy 21 keeps Spark: 65 x 0.71 = 46 beats ThunderShock's 40, its only special Electric attack at 21.
- Croconaw 24 and 31 keep Water Pulse: its only Water attack, since Waterfall is in the Ice Path and Aqua Tail comes at 57.
- Also kept: Mareep 7's Tackle (ThunderShock comes at 8), Gastly 13's Lick, Haunter's Sucker Punch (priority).

The allow-list lives in `tests/polished_cart_rivals_test.lua` with these reasons. Every row with a nature and EVs already pointed at the side its attacks use.

**PR 2.** Coded as planned, with two additions found on the report:

- A judged Pokemon never takes a set-up move for its weaker side, even when two off-side attacks passed the share (a Hard Tangela took Swords Dance with Cut and Vine Whip).
- When a judged Pokemon has no STAB on its better side, an off-side STAB leads only when it is worth more than its best attack on that side (a Blissey led with Take Down and carried Drain Punch; now Shadow Ball, Icy Wind and Dazzling Gleam).

The report on the polished-v33 cache, badges guessed from level, before and after:

| | before | after | target |
|---|---|---|---|
| judged chosen sets | 1076 | 1076 | |
| with an off-side attack | 221 | 132 | |
| mostly off-side | 46 | 24 | under 10, each explained by its pool |
| all off-side | 23 | 15 | |
| off-side attacks: priority / past the share / nothing else in the pool | 46 / 150 / 95 | 46 / 23 / 83 | |
| natures against the better side | 17 | 0 | 0 |
| Pokemon without a STAB attack | 52 | 59 | not above 52 |
| largest shape | 48% | 49% | under 50% |

Two targets are missed, and I left them so. All 24 mostly off-side sets are explained by the pool or by priority: Gastly with Lick and Haunter with Shadow Claw below the level of a special attack, Voltorb whose only special attack is ThunderShock, Muk and Grimer before a physical Poison attack, Omanyte, Wooper. The 7 more sets without a STAB are judged Pokemon whose only STAB is a weak off-side one (Sandshrew's Mud-Slap, Paras's Absorb, Shellder's Water Gun beside Icicle Spear, Misdreavus, Blissey): their better-side attack deals more, which is decision 1.

The AI: `Ai.HARD_BADGE_LAYERS` gives Aggressive from one badge; it drops Types there, as in Polished.

**PR 3.** The table is its own module, `challenge/SideRows.lua`, run by the challenge step before the company and the bigger teams add Pokemon. It is keyed by class and trainer number, as the engine loads them (Silver's RIVAL1_4 is RIVAL1:1). The scan counted 28 judged rows with mostly off-side attacks, after the ability by Polished's slot rule and with the prebuilt rosters left out:

- 19 are replaced, among them Brock's Kabutops and Aerodactyl, Blaine's Magcargo, Surge's Electrode, Lance's Dragonite (the three punches and Dragon Claw for Fire Blast, Blizzard, Thunder and Hyper Beam), Valerie's three Azumarill, and Silver's RIVAL1_14 Typhlosion (Earth Power for Dig).
- 10 are kept with their reason in `SideRows.KEPT`: Silver's Gastly and Haunters with Lick, his RIVAL1_11 Typhlosion (under the 80 cap only Ember is special, and it deals no more), Morty's Haunter, a Psychic's Slowpoke, a Dragon Tamer's Seadra (Aqua Jet and Outrage), a Veteran's Typhlosion, and the Tower Tycoon's Dragonite.

Valerie's Azumarill gets Thick Fat by Polished's own slot rule (Attack 50, Sp. Atk 90). Her physical set is therefore weak in Polished too. Only the moves change on Hard: Play Rough and Dizzy Punch stay.

The test (`tests/polished_cart_challenge_siderows_test.lua`) checks with the cache that every row matches the ROM's species, that every move is legal, that no replaced row is still mostly off-side, and that every judged mostly off-side row is either replaced or kept.

