# Plan: TMs, move tutors and egg moves under MOVESETS GLEAMING

Written 2026-12-02 from a brainstorm. The level-up audit (`docs/dev/learnset-audit-plan.md`, PRs #866 to #877) left TMs, tutors and egg moves for later; this is that plan. After the brainstorm I chose: new TMs of our own (TM76 onwards) and new move tutors in the world, with where they go decided later; every move tutor drawn with one sprite that only tutors use, so they are recognised at a glance; who learns what follows the newest game each species is in, with our own additions marked for my review; egg moves are the line's alternate kit; the 75 TMs stay, and one that is of little use may go; all of it under `MOVESETS GLEAMING`. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 612a31b.

## What was checked before planning

- **75 TMs, 6 HMs, 31 tutor moves, 132 egg-move lists** in Polished 3.2.3 (`data/moves/tmhm_moves.asm`, `data/pokemon/egg_moves.asm`). Every TM number is used.
- **None of the 24 new moves can be taught** by TM, tutor or egg today.
- **Who learns what is a list per species or form** in the cart's cache (`tmhm`, `tutorMoves`, `eggMoves`), and the cart already rewrites one (`PikachuForms.lua`). Readers: the party's Able / Not able label (`ui/Party.lua`), the Tutor Master, the egg tutor, the field-move rules, and Hard's set picker (`battle/challenge/Sets.lua`).
- **The cart builds the engine's item table itself** (`Items.lua`): each TM is an item with `tmNumber`, `tmLabel` and `teaches`, and the cart has items of its own (Gold Bottle Cap, TM Radar). So a TM76 looks possible without the engine. **Not tried.**
- **Egg moves are taught directly** by the Day-Care couple's daughter and the Tutor Master, so an egg list works as a tutor for that line.
- **The newer games' lists can be fetched in the cloud** (Pokemon Showdown's `data/learnsets.ts` on GitHub). In them, of the 24 new moves and Play Rough:
  - a TM in the newest games: Liquidation, Mud Shot, Snarl, Psycho Cut, Triple Axel, Foul Play, Play Rough, Phantom Force, Fire Fang, Ice Fang, Thunder Fang, Struggle Bug, Vacuum Wave, Draco Meteor, Leaf Blade;
  - a tutor move: Signal Beam, Dual Chop (and Draco Meteor before it was a TM);
  - never taught: Wave Crash, Lava Plume, Poison Fang, Discharge, Shadow Sneak, Mirror Shot, Spirit Break (and Pixie Slap, which is ours).
- **Azumarill** (the case that started this): it already has Waterfall, Aqua Tail, Ice Punch, Knock Off and, from Azurill's egg list, Belly Drum. What it lacks for a Huge Power set is Play Rough and Liquidation.
- **Not checked:** nothing was run. How many moves the level-up audit took out of the lists and left nowhere else was not counted. Whether a new overworld sprite can be added by the cart was not tried (the cart's people all use Polished's sprites). Flash and Rock Smash have uses in the world and stay.

## The decisions

1. **Twelve new TMs, TM76 to TM87.** Eleven are TMs in the newer games; Discharge is ours (it was never a TM) and is marked so.

   | TM | Move | Type, side | Newer games |
   | --- | --- | --- | --- |
   | TM76 | Liquidation | Water, physical | TM |
   | TM77 | Mud Shot | Ground, special | TM |
   | TM78 | Snarl | Dark, special | TM |
   | TM79 | Psycho Cut | Psychic, physical | TM |
   | TM80 | Triple Axel | Ice, physical | TM |
   | TM81 | Foul Play | Dark, physical | TM |
   | TM82 | Play Rough | Fairy, physical | TM |
   | TM83 | Phantom Force | Ghost, physical | TM |
   | TM84 | Fire Fang | Fire, physical | TM |
   | TM85 | Ice Fang | Ice, physical | TM |
   | TM86 | Thunder Fang | Electric, physical | TM |
   | TM87 | Discharge | Electric, special | **ours** |

2. **Five new tutor moves,** each with a tutor of its own in the world, and all of them in the Tutor Master's list by badge like the other 31.

   | Move | Newer games | Who |
   | --- | --- | --- |
   | Signal Beam | tutor | anyone who learns it there |
   | Dual Chop | tutor | anyone who learns it there |
   | Draco Meteor | tutor, Dragons only | Dragon types only |
   | Vacuum Wave | TM | anyone who learns it there |
   | Lava Plume | **ours** | our list, marked for review |

3. **Level-up only,** as the mark of who learns them: Wave Crash, Leaf Blade, Poison Fang, Shadow Sneak, Mirror Shot, Spirit Break, Struggle Bug, Pixie Slap. (Leaf Blade and Struggle Bug are TMs in the newer games; I can move them up in review.)
4. **Where the new TMs and tutors stand is decided later** (PR 7). Until then, and after, the house's TM counter sells the new TMs by badge count and the Tutor Master teaches the new tutor moves by badge.
5. **Every move tutor has one sprite that only tutors use.** The 28 tutors of the world, the Goldenrod punch tutor, the new ones and the Tutor Master. I see a mock before any of it is coded. If the cart cannot add a sprite of its own, one of Polished's is chosen and taken away from whoever else uses it; that choice is shown to me too.
6. **Who learns what: the newest game the species is in.** A script drafts each list from the newer games' data, kept to the moves this game has. I review only the differences against today, not the whole table. The fetched data is not committed; the lists it produces are.
7. **Our rule on top: the alternate role stays in reach.** A Pokemon whose level-up list follows one role (Azumarill, special) can still be built the other way through TMs, tutors or egg moves. Each permission that the newer games do not give is marked `ours` in the tables.
8. **Egg moves are the line's alternate kit.** The newer games' egg moves, plus the useful moves the level-up audit took out of a list and that are in no TM or tutor. PR 1 counts those.
9. **The 75 TMs keep their numbers, moves and places.** Only who learns them changes. A TM of little use may be dropped in PR 7, on a list I pick from; Flash and Rock Smash are not on it.
10. **All under `MOVESETS GLEAMING`.** With `POLISHED` the lists of the 75 TMs, the HMs, the 31 tutor moves and the egg moves are the ROM's. The new TMs and tutors exist either way, since they are items and people, and who learns them is our list in both modes. (Simpler than hiding items and people by option.)
11. **Trainers with fixed moves do not change.** Hard's set picker reads TM and tutor lists, so it will change; each compatibility PR reports its sets before and after.

## The PRs

Sized by PR count. PR 1 first; 2 to 5 can run in parallel after it; 6 and 7 start with a mock.

1. **Foundation and the pilots.** One table of our own for TM, tutor and egg lists (`cart/runtime/Teachables.lua`, data in files beside it), applied under GLEAMING. `tools/teach_report.lua`: per species, what changes against the ROM, what is `ours`, and the moves the level-up audit left nowhere. Pilots: **TM76 Liquidation** as a real item (TM pocket, use on the party, Able label, TM Radar, the house counter) and **Signal Beam** in the Tutor Master. If a TM cannot be added without the engine, the PR stops and I am told; the fallback is every new move through tutors.
2. **The other eleven TMs and four tutor moves,** with who learns each. I get the tables first.
3. **Who learns the 75 TMs and 6 HMs.** Only the differences, by TM.
4. **Who learns the 31 tutor moves.** Same.
5. **Egg moves,** line by line: only the differences.
6. **The tutors' sprite.** Mock, then every tutor.
7. **Places.** Where each new TM and each new tutor stands, with a picture of each spot before coding, and which old TM goes, if any.
8. **Closing.** Hard's sets before and after, `docs/extras.md`, `docs/differences.md`, the README, the in-game GUIDE and the CHANGELOG.

## Tests

Unit tests for the table (every move exists, every species exists, no duplicate, `ours` rows listed) and for the new TM items. Drivers: `relearn`, `bpmart`, the house's, and a new one that buys TM76, teaches it and asks the Tutor Master for Signal Beam. No full battery.

## Changes while coding

PR 1 (2026-12-02):

- **A form reads its species' lists.** The cache has TM, tutor and egg lists per regional form, but the cart's form records (`Forms.def`) take `tmhm`, `tutorMoves` and `eggMoves` from the species, and the bag's teaching reads the species. So `Teachables.lua` is keyed by species only, and the draft counts a form that learns a move for its species: Tauros learns Liquidation for its Paldean water form.
- **The HMs sort after every TM.** Polished numbers HM01 as machine 76, the number TM76 now has, and the TM pocket sorts by that number. The HMs' `tmNumber` is now 100 more than Polished's (HM01 is 176); their labels are unchanged.
- **The draft is `tools/teach_draft.lua`** (the plan named only the report). It reads Showdown's `learnsets.ts` from a path given by hand, never committed. For a move the newest games removed (Signal Beam, last in Ultra Sun and Ultra Moon), it reads the last generation the move is in.
- **Signal Beam opens with Bugsy's badge** (Bug's gym), as the 32nd row of the Tutor Master.
- **TM76 sells for ¥20,000 from eight badges** at the house's counter, by the counter's own rule for a TM no shop sells (power 85).
- **Pikachu learns Surf and Fly again.** `PikachuForms.lua` put the two HMs on Pikachu's list once at boot, on a species record the game replaces when it starts, so in play Pikachu could learn neither (found by this PR's driver). It now puts them back on every load, as the lists here are written.
- **Hard's sets can pick the two pilots** for the Pokemon that learn them, since the set picker reads the TM and tutor lists (decision 11). The closing PR reports the sets.

PR 3 (2026-12-02):

- **The draft reads the last generation that taught the move widely.** Read as written, the rule broke: Toxic and Double Team came back as TMs in generation 9 for a handful of species, and Showdown marks Let's Go's moves as generation 8 ("8V"), so Pidgey lost Protect and 233 species lost Toxic. `tools/teach_draft.lua` now reads, per move, the last generation whose TM and tutor learners are at least half the move's best (Toxic, Return, Hidden Power and Double Team in 7; Cut, Flash, Strength, Rock Smash and Hone Claws in 6; Iron Tail, Attract, Hail and Safeguard in 8); it ignores Virtual Console, Let's Go, event and Dream World codes; a species left out of that generation's games reads the games before; a species newer than it answers as the stage before it, the regional evolutions (Clodsire, Cursola, Mr. Rime, Overqwil, Perrserker, Sirfetch'd, Sneasler) by a table. `--diff` prints the gains and losses against the ROM. The pilots' lists do not change.
- **The 75 TMs and 6 HMs only gain** (`teachables/RomMachines.lua`, I chose this on seeing the tables): 391 gains from the newer games and none of the draft's 505 losses (Curse alone was 173, the HMs 35). No species loses a TM or HM the ROM gives it, so nothing is marked ours.
- **Pikachu's Surf stays PikachuForms'.** The draft gives Pikachu Surf, but PikachuForms already adds it in both modes; listing it here too made a later MOVESETS switch take it away. Teachables also keeps a foreign move a row adds as foreign now. The unit test lets an `ours` row name a ROM permission kept against the newer games (none yet).

PR 4 (2026-12-02):

- **A tutor move reads the newest game that still teaches it.** Many of Polished's tutor moves are no longer taught in the newest games (Counter, Zap Cannon, Headbutt, Seismic Toss), so "the newest game the species is in" took Headbutt from 210 Pokemon. `tools/teach_tutors.lua` reads, per move, the generations that teach it (as a TM or a tutor move, at least 20 species; generation 2 from Showdown's `data/mods/gen2/learnsets.ts`), and per species the newest of those it is really in (a transfer or an event does not count). A species in none of them keeps the ROM's answer. The generation is noted on each row of `teachables/Tutors.lua`.
- **Gains only.** I chose, on the tables, that nobody loses a tutor move the ROM gives it: the draft's 105 drops (Double-Edge alone 44) are not written. Who gains follows the rule above: 145 gains over 21 moves, Knock Off the most (25, Tyranitar among them), nothing ours. The tool still prints the drops, for the record.
- **Hard's sets change** where the set picker used these tutor moves (decision 11); the closing PR reports them.

PR 5 (2026-12-02):

- **Egg lists are per line.** In the cache every stage of a line carries the same egg list (only Sirfetch'd, Overqwil and Sneasler have their own), so `teachables/Eggs.lua` has one row per line naming every stage, and Sirfetch'd's own.
- **The newest generation that has egg moves,** not the newest generation. Let's Go has none, and Scarlet and Violet turned many egg moves into TMs this game does not have; the plain rule left Pidgey's line with nothing. Drafted by `tools/egg_draft.lua`.
- **The ROM's egg moves stay.** The lists only grow (Charmander keeps Dragon Dance and Flare Blitz, which the newer games teach by TM).
- **Weak moves are left out** of both the newer games' gains and ours (Rage, Leer, Fury Strikes and the like, or a move bettered by one of the same type and side the line learns).
- **Totals:** 137 gains from the newer games, 201 ours (four off-theme ones cut in review: Beedrill's Outrage, Grimer's Moonblast, Seel's and Lapras's Megahorn). The moves the level-up audit left nowhere drop from 449 to 233 with PRs 3 and 4 (most of the rest are the weak ones).

PR 2 (2026-12-02):

- **Drafted with PR 3's rule** (the last generation that taught the move widely): Psycho Cut follows Sword and Shield's TM (Psycho Cut is not a TM in Scarlet and Violet), Dual Chop the generation 7 tutor; Kleavor, Sneasler and Annihilape answer as the stage before them, and Rattata and Raticate learn Snarl for their Alolan form.
- **Draco Meteor goes to this game's Dragon types.** Ampharos, Charizard, Dudunsparce and Yanmega are Dragons here and are ours; Mew, not a Dragon, is left out. Exeggutor learns it for its Alolan form (a form reads its species' lists).
- **Discharge and Lava Plume, never taught, are ours whole:** every Electric type, the Porygon line (it learns Discharge by level) and Mew; every Fire type and Mew.
- **The tutor moves' badges:** Dual Chop and Draco Meteor by Clair's, Vacuum Wave by Chuck's, Lava Plume by Blaine's. Blaine's badge opened nothing in the Tutor Master before.
- **The counter's prices** follow its rule by power: Mud Shot, Snarl, Psycho Cut and the fangs from four badges at ¥10,000; Discharge from eight at ¥20,000; Foul Play, Play Rough, Phantom Force and Triple Axel from twelve at ¥30,000. Triple Axel is listed at power 20 but hits 20, 40 and 60, so the counter prices it as 100 (`HouseServices.TM_POWER`).

Regional forms (2026-12-02, after PR 2; I asked for it on seeing PR 2's tables):

- **A regional form has TM, tutor and egg lists of its own.** Until now a form read its species' lists, so a row could give a move to every Ninetales for the Alolan one's sake, and an Alolan Ninetales could learn Flamethrower by TM. `Forms.def` now writes the cache's lists of each variant form (the ROM's: an Alolan Ninetales has Blizzard, not Flamethrower) on the form's record, and `Teachables.trackForm` keeps the cart's rows on it through every MOVESETS switch. Forms the newer games lack (red Gyarados, armored Mewtwo, the three-segment Dudunsparce) take their species' rows.
- **The split is drafted, not hand-written:** `tools/teach_forms.lua` reads Showdown's learnsets and every data file's rows and writes `teachables/FormSplit.lua` (`Teachables.SPLIT`). A plain species that never learned a move that way, while a form did, leaves the row to the form; a form that learned it gains it; a form that never learned it does not take its species' row. A form's ROM list is never cut, and an `ours` row is not split. 117 form gains, 71 rows a form does not take, 188 rows left to the forms alone. Run it again after any data file changes.
- **Every reader reads the form:** the bag's TMs (a wrap of `PackMenu:openTeachParty`'s party choice), the world's tutors (`MoveTutor:picked`), the party's ABLE / NOT ABLE, the field-move rules, Cut's check, the DexNav's egg move, the Tutor Master and the egg tutor (`Teachables.defFor`). Hard's sets still read the species (they read the species for types and stats too).
