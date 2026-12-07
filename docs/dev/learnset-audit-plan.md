# Plan: MOVESETS GLEAMING, every Pokemon's level-up moves reviewed

Written 2026-12-02 from a brainstorm. I asked at 16:44 UTC for an audit of every Pokemon's moves: bring them up to date with what newer games give each species, and add new moves where the move list has a hole (my example: Water has Hydro Pump and no physical move of that weight). After the brainstorm I chose: moves from the newer games before invented ones; Wave Crash as the strong physical Water move; level-up lists only for now (TMs, tutors and egg moves later); no move learned after level 65; each Pokemon's list follows its role, and a defensive or a status Pokemon is not treated as an attacker; and I see each batch's tables before it is coded. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 67bdf82. It continues `docs/dev/starter-movesets-plan.md` (PR #852), which did the six starter lines.

## What was checked before planning

From Polished 3.2.3's source (`data/pokemon/evos_attacks.asm`, `data/pokemon/base_stats/`, `data/moves/moves.asm`, tag v3.2.3), not from the cart's ROM cache.

- **329 learnsets, 4970 rows.** 287 are plain species and 42 are forms with a list of their own. 19 are the starters', already planned. That leaves 310 lists in about 145 evolution lines.
- **225 rows in 91 lists are above level 60.** Raikou's first strong move of its type on its better side comes at 92, Entei's at 85.
- **About one in four attackers gets its own type late or never.** Of 143 fully evolved lists read, 101 have Attack and Sp. Attack 20 or more apart. Four of those never learn by level an attack of 60 power or more of their type on the better side, and 23 learn the first one at level 40 or later (Feraligatr 73, Vileplume 59, Hitmontop 55, Yanmega 54, Kingler 51, Houndoom 50, Porygon-Z 50). About 25 fully evolved lists with regional forms were not read by the count.
- **That count is wrong for non-attackers.** Blissey and Clefable show up as "no attack of their type", and for them that is not a fault. Hence the roles below.
- **The move list has holes.** 254 moves, and the ROM's table is full. By type and side (power):
  - Water physical: Aqua Jet 40, then Waterfall 80, Aqua Tail 90, Crabhammer 100. Nothing between 40 and 80 and nothing at Hydro Pump's weight.
  - Fire special: Ember 40, then Flamethrower 90.
  - Ground special: Mud-Slap 20, then Earth Power 90.
  - Poison physical: Poison Sting 15, then Poison Jab 80.
  - Electric special: Thundershock 40, Volt Switch 70, Thunderbolt 90.
  - Grass physical: Seed Bomb 80, then Power Whip 120.
  - Ghost physical: Lick and Astonish 30, Shadow Claw 70. No priority move and nothing stronger.
  - One attack only on a side: Bug special (Bug Buzz), Dark special (Dark Pulse), Steel special (Flash Cannon), Psychic physical (Zen Headbutt), Fairy physical (Play Rough).
- **The cart has never added a move.** The engine keys moves by name (`data.moves[id]`), which suggests the ROM's 254 limit does not bind the cart, and animations can be written from Polished's own pieces (`Play.COMPOSED`, as Earth Power's). Neither was tried for a move that is not in the ROM.
- **Not checked:** nothing was run. Where each line first appears in the game (for the batches) was not computed. Whether the cloud can fetch a table of the newer games' learnsets was not tried.

## The decisions

1. **Lists of our own, written whole,** under `MOVESETS GLEAMING` (the default since #852). With `POLISHED` every list is the ROM's and nobody learns a new move.
2. **Newer games are the guide for which moves, never for levels.** A draft of each list starts from the moves the species learns in the newest game it is in, kept to moves this game has. The levels are ours.
3. **Each fully evolved Pokemon has a role, and the list serves it.** The role comes from its stats and ability, and I can overrule any of them in the batch tables.
   - **Attacker** (physical, special or mixed): a move of its type on its better side early (by level 15), a middle one (60 to 80 power by level 30 or so) and a strong one (90 or more by level 55); one coverage move; one utility move.
   - **Defensive** (Blissey, Skarmory, Umbreon, Steelix): its recovery, a status or hazard move (Toxic, Will-O-Wisp, Spikes) and one reliable attack of its type. Not a list of attacks.
   - **Status and support** (Jumpluff, Butterfree, Mr. Mime): its powders, screens or sleep move early, and an attack so it is not helpless.
   - **Set-up** (Dragon Dance, Calm Mind, Belly Drum users): the set-up move by level 45, so it is used during the game.
   The stages before the final one carry the same moves at the same level or earlier.
4. **Nothing after level 65.** Rows above move down; the level-1 rows (evolution and reminder moves) stay. The starters keep the 60 of #852 unless I say otherwise.
5. **The last four rows are a set.** Wild Pokemon and trainers without fixed moves use the last four rows at their level, so at every level from 10 to 65 the last four must suit the role: a defensive Pokemon shows its recovery and status, an attacker never shows four weak moves or four moves of one type.
6. **Power follows the stage of the game,** as I asked for the boss sets: by level, nothing above 65 power before level 20, nothing above 90 before level 30, nothing of 100 or more before level 45. Recoil and low accuracy do not buy an exception.
7. **Add as well as replace,** but a list stays readable: about 12 to 16 rows after level 1. A move that leaves a list is named in the batch table with where it can still be learned (TM, tutor) or that it is gone.
8. **New moves: from the newer games first.** A move is invented only where no existing one fills the hole. A new move must reuse an effect the game already has, and its animation is written from Polished's own pieces. I see each animation before it is merged.
9. **First wave: eight moves.** More only after these are in and played.

   | Move | Type, side | Power / accuracy | Effect (already in the game as) | Fills |
   | --- | --- | --- | --- | --- |
   | Wave Crash | Water, physical | 120 / 100 | recoil (Flare Blitz) | the physical Hydro Pump |
   | Liquidation | Water, physical | 85 / 100 | 20% lowers Defense (Crunch) | Water physical, middle |
   | Lava Plume | Fire, special | 80 / 100 | 30% burn | Ember to Flamethrower |
   | Mud Shot | Ground, special | 55 / 95 | lowers Speed (Icy Wind) | Mud-Slap to Earth Power |
   | Poison Fang | Poison, physical | 50 / 100 | 50% poison | Poison Sting to Poison Jab |
   | Discharge | Electric, special | 80 / 100 | 30% paralysis | Thundershock to Thunderbolt |
   | Leaf Blade | Grass, physical | 90 / 100 | high critical rate (Slash) | Seed Bomb to Power Whip |
   | Shadow Sneak | Ghost, physical | 40 / 100 | priority (Quick Attack) | Ghost physical priority |

   Candidates for a second wave, not planned here: Signal Beam, Snarl, Mirror Shot, Psycho Cut, Flame Wheel, Dragon Tail, Draco Meteor, Poltergeist.
10. **Level-up lists only.** TM and tutor compatibility and egg moves are not touched; a new move is not a TM. That is a later plan.
11. **The early rule ends.** Every list is written by hand with decision 6, so `EarlyMoves.rule` has nothing left to move; it is removed in the last PR. The line's moves for the player's Pokemon (`InheritedMoves.lua`) stay and read the new lists.
12. **Trainers with fixed moves do not change here.** The boss sets of our own (`docs/dev/boss-sets-plan.md`) may use the new moves in their own PRs.

## The PRs

Sized by PR count. PR 1 first, then PR 2, then the batches in parallel.

1. **Foundation and the pilot move.** One table for all lists (`cart/runtime/Learnsets.lua` with data per batch; the starters' module folds into it), the role of each fully evolved Pokemon, and `tools/learnset_report.lua`: per list, the role, the checks of decisions 3 to 6, the rows that changed against the ROM, and the last four at levels 10 to 65 before and after. It also orders the lines by where they first appear (encounter tables, gifts, trades) to fix the batches. **Wave Crash** is added as the pilot: data, name and description, animation, the screens that show a move, and the battle AI reading it. If a move cannot be added without touching the engine, the PR stops there and I am told; the lists go ahead with the moves the game has.
2. **The other seven moves,** each with its animation shown to me first.
3. **Batch A: Johto, early** (lines first met up to the second badge).
4. **Batch B: Johto, middle** (third to fifth badge).
5. **Batch C: Johto, late** (sixth badge to the League).
6. **Batch D: Kanto and the islands.**
7. **Batch E: legendaries, fossils, gifts, trades, and any list not met in the wild.**
8. **Closing.** The starters looked at again with the new moves (Lava Plume for Quilava, Liquidation or Wave Crash for Feraligatr) as a proposal to me; the early rule removed; `docs/extras.md`, `docs/differences.md`, the README, the in-game GUIDE and the CHANGELOG.

Each batch is 25 to 35 lines. Before a batch is coded I get its tables: only what changes, per line, with the role and the moves that leave. A regional form goes with its line.

## The thing to watch

Changing the lists changes every wild Pokemon and every trainer without fixed moves, and Hard's set picker reads the same lists. Each batch PR carries the report's before and after of the last four for its lines and lists the trainers that use them, and runs the area drivers for the places where those lines appear. A batch that makes an early route clearly harder is cut back by decision 6, not by trainer edits.

## Tests

- **Unit:** every list is sorted, has no row above 65 (60 for the starters), names only moves the game has, keeps a later stage's move at the same level or later than the earlier stage's, and passes the checks of its role; with `polished` the ROM's lists come back untouched; each new move has data, text and an animation.
- **Report:** `tools/learnset_report.lua` output is committed per batch under `docs/dev/learnsets/`.
- **Drivers:** `cart/tests/drivers/movesets.lua` extended per batch; one battle driver per new move that uses it and reads its effect.

## Changes while coding

PR 1 (the foundation and Wave Crash):

- **The cap is 65 for every list, the starters' included** (gpicart, 2026-12-02). Decision 4's "60 for the starters" and the unit test's are gone; the starter lists of #852 end at 60 and stay so until the closing PR looks at them.
- **Wave Crash went in without touching the engine.** `cart/runtime/NewMoves.lua` adds its record to the cache's moves table in memory, right after the cache is ready and before anything reads it (`cart/main.lua`, row `NewMoves.apply`); Species.apply then registers it through the engine's public `moves` registry like every Polished move the engine lacks. Its effect is `EFFECT_RECOIL_HIT` (Brave Bird's, not Flare Blitz's: Flare Blitz's effect burns too), with a third back through `Rules.THIRD_RECOIL`. It has no ROM index, so it is not in `moveOrder` and Metronome does not call it. Its Crystal fallback animation is Waterfall's (`MoveAnims.ALIASES`); its own is `Play.COMPOSED.WAVE_CRASH` (bubbles rising around the user, Flare Blitz's lunge, a column of splashes on the foe), which gpicart saw and approved. The battle AI and the set picker read it by its effect, power and type, as any move. `cart/tests/drivers/wavecrash.lua`: the record, the animation from both sides, a turn (73 dealt, 24 back). No list teaches it yet: the batches place it.
- **The table:** `cart/runtime/Learnsets.lua`, data per batch under `cart/runtime/learnsets/`; `StarterMoves.lua` became `learnsets/Starters.lua`, same format (lines with a level per stage, and forms written whole). A list written in two data files stops the build.
- **Roles** (`learnsets/Roles.lua`): 180 fully evolved lists, forms included. A fifth role, `fixed`, for Ditto, Unown, Smeargle and Wobbuffet, whose moves are their gimmick and are not checked. The draft was guessed from the stats and the ROM's moves and then read by hand; gpicart overrules them in the batch tables.
- **The checks** (`learnsets/Checks.lua`) put decisions 3 to 7 into numbers: a move of its type on its side by 15, of 60+ by 32, of 90+ by 55; a 60+ coverage move; a status move; the set-up move by 45; recovery, a status move and a 60+ attack at 90%+ for a defensive Pokemon; a support move by 20 for a support one; the power curve; 12 to 16 rows; and the last four rows read as the engine's `Mon.movesAtLevel` builds them.
- **The batches** (`learnsets/Batches.lua`) come from the encounter tables with a hand table of the badges each landmark needs, and what water (Surf), each rod, Headbutt and Rock Smash need. Counted on 3.2.3: A 36 lines, B 54, C 9, D 5, E 25. Batch B is too big for one PR (the plan said 25 to 35) and C and D are small. Proposed to gpicart, not decided: B as two PRs (B1 up to Ecruteak, B2 Olivine to Cianwood) and C with D in one PR. The report says which line is where.
- **The report** (`tools/learnset_report.lua`, committed as `docs/dev/learnsets/report.md`): on today's lists, 13 of 180 pass every check under GLEAMING (7 with the ROM's lists). It also lists a later stage learning a move earlier than the stage before it: 3.2.3 does that often (Charizard's Flare Blitz at 57 against Charmeleon's 60, in #852's list too), and each batch fixes its own.

PR 2 (the other seven moves):

- **All seven went in the way Wave Crash did,** records in `cart/runtime/NewMoves.lua`, no engine change. Each reuses an effect the game has: Liquidation `EFFECT_DEFENSE_DOWN_HIT` 20% (Crunch's), Lava Plume `EFFECT_BURN_HIT` 30% (Scald's), Mud Shot `EFFECT_SPEED_DOWN_HIT` 100% (Icy Wind's), Poison Fang `EFFECT_POISON_HIT` 50% (the plain poison of Poison Jab's effect, not the newer games' bad poison), Discharge `EFFECT_PARALYZE_HIT` 30% (Spark's), Leaf Blade `EFFECT_NORMAL_HIT` with a high critical rate (`Damage.HIGH_CRITICAL`, as Slash) and in `SLICING_MOVES` for Sharpness, Shadow Sneak `EFFECT_PRIORITY_HIT` with `priority = 1` (Aqua Jet's; the cart's `movePriority` reads it from the record). PP as in the newer games, Liquidation 10.
- **Animations** in `cart/runtime/battle/anims/NewMoveAnims.lua`, merged into `Play.COMPOSED`, from Polished's pieces: Liquidation (Waterfall's bubbles, a lunge, Crabhammer's falling water and splashes), Lava Plume (the user glows, two rings of Flare Blitz's radial flames out of it, then on the foe, Ember's embers; gpicart had the lava columns beside the user taken out), Mud Shot (Gunk Shot's mud shots and Octazooka's splash and darkening; the mud is drawn in the darkest shade, so `obp0 $94` turns it the brown palette's brown), Poison Fang (Crunch's fangs on the purple palette, Poison Jab's sludge one shade lighter), Discharge (sparks round the user, Thunder's three bolts, Thunderbolt's big ring of sparks), Leaf Blade (Razor Leaf's leaves, a lunge, X-Scissor's cuts on the green palette), Shadow Sneak (the user fades to black and vanishes, Quick Attack's speed lines on the Shadow Ball palette along the ground, a column of hits up the foe). Crystal fallbacks in `MoveAnims.ALIASES`: Crabhammer, Flamethrower, Mud-Slap, Bite, Thunderbolt, Razor Leaf, Faint Attack. gpicart saw the seven as gifs before the merge.
- `cart/tests/drivers/newmoves.lua`: each record, each animation from both sides to its end with pictures, and a turn of each against a wild Slowbro (Mud Shot's Speed drop, Shadow Sneak's order against Tackle and Extreme Speed). No list teaches them yet: the batches place them.

Batch A (36 lines, Johto up to the second badge):

- **Batches as gpicart chose them** (2026-12-02): B split in two PRs (B1 up to Ecruteak, B2 Olivine to Cianwood), C and D in one. Five batch PRs: A, B1, B2, C+D, E. gpicart saw each batch's tables (old list against new, the last four at 20, 35, 50 and 65) before any was coded.
- **The lists** in `cart/runtime/learnsets/BatchA.lua`, 50 final lists: all pass the checks but Unown's (`fixed`, the ROM's on purpose). Forms are written through a local `stage(rows, n)` helper that reads one column of the line's table; Clodsire is a one-species line next to Paldean Wooper. Smeargle learns Sketch every 5 levels up to 65 (the ROM's went to 91). Petal Dance stays at 50 for Gloom, Vileplume and Bellossom (gpicart: it is Vileplume's move).
- **Moves the newer games do not teach these species by level,** picked to close a hole: Gunk Shot for Beedrill, Brave Bird for Pidgeot, Fearow and Crobat, Hurricane for Noctowl, Iron Head for Arcanine, Stone Edge for Hisuian Arcanine, Megahorn for Clodsire. gpicart's rule for the batches: a bit faithful to the newer games and a bit ours, since the game lacks many of their moves.
- **The report's stage check reads forms.** It compared each species with the plain form of the one before, so Perrserker was read against Kanto Meowth. It now follows the evolution records: the form that evolves into the next one (Galarian Meowth into Perrserker, Alolan Meowth into Alolan Persian, Exeggcute into Alolan Exeggutor).
- **Tests:** Bellsprout was the "no list" example; Ditto takes its place, since it keeps the ROM's list after every batch.

Batch B1 (27 lines, up to Ecruteak):

- **The lists** in `cart/runtime/learnsets/BatchB1.lua`, 33 final lists: all pass the checks but Ditto's (`fixed`, the ROM's on purpose). Branch lines with their own column (Perrserker from Galarian Meowth) are built through a local `cols(rows, list)` helper.
- **Foul Play counts on both sides** (`Checks.BOTH_SIDES`): it hits with the foe's Attack, so it serves a special attacker too. The game has no special Dark move of 90+, and gpicart chose Foul Play for Alolan Persian (at 44), whose strong Dark move it is.
- **The form-aware stage check** found two lines here: Exeggcute now learns Sleep Powder at 38 and Energy Ball at 42 (Alolan Exeggutor's 38 and 42), Koffing Destiny Bond at 32 and Pain Split at 36 (Galarian Weezing's).
- **Moves the newer games do not teach these species by level:** Ice Beam for Golduck, Gunk Shot for Nidoking, Close Combat for Nidoqueen (Superpower is not in the game), Iron Tail for Scizor, Steel Wing for Honchkrow, Sludge Bomb for Houndoom, Thunderbolt for Magmortar, Trick Room for Exeggutor, Shadow Ball for Wyrdeer and Galarian Weezing, Leaf Blade for Parasect, Pain Split and Toxic for Forretress.

Batch B2 (27 lines, Olivine to Cianwood):

- **The lists** in `cart/runtime/learnsets/BatchB2.lua`, 42 final lists, with forms (Galarian Farfetch'd, Alolan Grimer and Muk, Alolan Marowak, the three Paldean Tauros, Alolan Raichu, Hisuian Qwilfish, Hisuian Sneasel, Galarian Corsola, Galarian Mr. Mime) and their branch lines (Sirfetch'd, Overqwil, Sneasler, Cursola, Mr. Rime). All pass the checks but Cursola's: the game has no special Ghost or Rock move of 90+, accepted.
- **Second-wave moves used:** Phantom Force (Alolan Marowak), Ice Fang (Swinub), Signal Beam (Octillery, Mantine), Snarl (Girafarig), Foul Play and Triple Axel (Weavile, which ends Crunch 34, Icicle Crash 38, X-Scissor 42, Swords Dance 46, Night Slash 50, Triple Axel 54; gpicart asked for Triple Axel). Wave Crash for the Water Paldean Tauros.
- **Azumarill stays a special attacker** as Roles has it (gpicart: TMs and tutors will fix it later).
- **The form-aware stage check** found Mime Jr. learning Reflect and Light Screen after Galarian Mr. Mime (16): Mime Jr. learns them at 16 now. The ROM's Marill learned Rollout before Azurill; the line written whole has it at 18 for all three.
- **Moves the newer games do not teach these species by level:** Stone Edge and Bullet Punch for Machamp, Leaf Blade for Sirfetch'd, Iron Head and Stone Edge for Marowak, Ice Beam and Waterfall for Kingdra, Thunderbolt for Starmie, Earthquake and Close Combat for Tauros, Liquidation and Rock Blast for Cloyster, Thunderbolt for Farigiraf, Dragon Dance for Tyranitar, Earthquake for Snorlax, Ice Beam for Lanturn and Azumarill.

Batch C + D (14 lines, Lake of Rage to the League):

- **The lists** in `cart/runtime/learnsets/BatchCD.lua`, 16 final lists, with Galarian Ponyta and Rapidash and Alolan Diglett and Dugtrio. With the ROM's lists 13 of the 16 failed a check; now all pass but Wobbuffet's (`fixed`: Counter and Mirror Coat are all it does; Wynaut is not written either).
- **Evolution by move kept:** Primeape still evolves knowing Outrage (45, by the power curve), Lickitung knowing Rollout (17), Tangela knowing Ancient Power (24). Clefable and Togekiss get whole lists (the ROM's had level 1 rows only). Blissey's Soft-Boiled (Fresh Snack) comes last, at 52, so a low wild Chansey does not heal without end.
- **Second-wave moves used:** Phantom Force (Annihilape), Dual Chop (Dratini), Pixie Slap, Psycho Cut and Spirit Break (Galarian Rapidash), Fire Fang (Ponyta).
- **Moves the newer games do not teach these species by level:** Earthquake for Dragonite and Kangaskhan, Flamethrower for Clefable, Aura Sphere and Nasty Plot for Togekiss, Focus Blast for Jynx, Sludge Bomb for Tangrowth, Stone Edge for Dugtrio, Megahorn and Poison Jab for Rapidash, Steel Wing and Brave Bird for Dodrio, Power Whip for Lickilicky.

Batch E (19 lines: legendaries, fossils, gifts and lines not met in the wild; the starters stay in `Starters.lua` for the closing PR):

- **The lists** in `cart/runtime/learnsets/BatchE.lua`: Lapras, Eevee and its eight evolutions, Porygon, Omanyte, Kabuto, Aerodactyl, the three legendary birds and their Galarian forms, Mewtwo and Armored Mewtwo, Mew, Tyrogue with the three Hitmon, the three beasts, Lugia, Ho-Oh, Celebi, Bonsly and Sudowoodo. All pass the checks.
- **Shapes:** each Eevee evolution is a one-species line that starts with Eevee's first three moves (a local `eeveelution(first, own)` helper), so none learns a shared move before Eevee. Tyrogue evolves at 20 and each Hitmon has its column; Hitmontop gets Double Kick at 9 for an early Fighting move. Mew keeps Sketch at 1. Bonsly evolves knowing Rock Throw (8).
- **Moves the newer games do not teach these species by level:** Dragon Pulse and Thunderbolt for Lapras, Brave Bird and Earthquake for Aerodactyl, Iron Head and Earthquake for Entei, Ice Beam for Suicune, Calm Mind for Lugia, Earthquake for Ho-Oh, Moonblast and Nasty Plot for Celebi, Nasty Plot for Mewtwo.
- **Left for the closing PR:** Hisuian Typhlosion's 11 rows (the checks ask 12) and Charizard's Flare Blitz at 57 against Charmeleon's 60, both in `Starters.lua`; the early rule, which now moves no row outside the starters.

The closing PR:

- **The starters looked at again** with the new moves, as gpicart approved on the batches page: Lava Plume for the Cyndaquil line at 26, 28 and 28 and for Hisuian Typhlosion at 28 (which brings it to the 12 rows the checks ask); Liquidation in place of Waterfall for the Totodile line (27, 30, 32) and Wave Crash in place of Aqua Tail at 54; Charmeleon's Flare Blitz at 56, so Charizard (57) never learns it before Charmeleon. The report now flags only Cursola (no special Ghost or Rock move of 90+, accepted in batch B2), and no later stage learns a move earlier than the one before it.
- **The early rule is gone** (decision 11). `EarlyMoves.lua` keeps its name and its runtime side: under GLEAMING a species or form takes its written list, and the four without one (Ditto, Unown, Wobbuffet, Wynaut) keep the ROM's; under POLISHED every list is the ROM's. `EarlyMoves.rule`, `moved`, `report`, the caps and the out-list are removed, with `tools/early_moves_report.lua` (`tools/learnset_report.lua` covers what it printed). The unit test now pins that every 3.2.3 learnset but those four (and the Egg's) has a written list.
- **Docs:** `docs/extras.md`, `docs/differences.md`, the README, the CHANGELOG, the in-game GUIDE's Movesets page and the option's footer say what GLEAMING does now: every list ours, nothing after 65, 24 added moves.
