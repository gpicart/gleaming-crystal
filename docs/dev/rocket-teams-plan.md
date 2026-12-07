# Plan: Team Rocket's teams, rewritten

Written 2026-11-25 from a brainstorm (thread "Renew Team Rocket's teams"). I asked for a re-haul of Team Rocket's Pokemon: the same few species repeat so much that the Rockets lose their personality, and there are more "villain" Pokemon to use: the forms of Meowth, more Dark and Poison Pokemon, Houndour, Tyranitar, and Pokemon that are not Poison, Dark or Ghost at all. I then chose: a hand-made rewrite of every team, Tyranitar on both Archer and Giovanni, on every difficulty, and every Rocket in the game. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

This is two PRs. It adds no option.

The plan is written on `main` at 92bb5d9, engine gen1recomp v0.4.7, from the cache `polished-v40`.

## What was checked before planning

- **The rows today.** `GRUNTM` 31 rows (two empty, one that no script or object starts), `GRUNTF` 6, `ROCKET_SCIENTIST` 5, `PROTON`, `PETREL`, `ARIANA` and `ARCHER` 2 each, `GIOVANNI` 2, `JESSIE_JAMES` 1. Without Giovanni and Jessie & James: 48 teams, 130 Pokemon.
- **The repetition.** The Rattata line is 21 of those 130 Pokemon (in 18 teams), Zubat 21 (18), Koffing 15 (14), Grimer 12 (11): four lines are 53%. Then Ekans 10, Gastly 8, Houndour 7, Oddish 7, Meowth 5.
- **Who has moves and items of their own:** the executives, Giovanni, `GRUNTF5` and the scientist Trenton. Every other row has neither.
- **What Polished has** (species and forms in the cache): Meowth's Alolan (Dark) and Galarian (Steel) forms, Alolan Persian, Perrserker; Houndour and Houndoom; Larvitar, Pupitar, Tyranitar; Sneasel, Weavile, Hisuian Sneasel, Sneasler; Hisuian Qwilfish, Overqwil; Alolan Grimer, Muk, Rattata, Raticate; Murkrow, Honchkrow; Umbreon; Misdreavus, Mismagius; Ariados (Bug/Dark in Polished); Galarian Weezing; Paldean Wooper, Clodsire; Galarian Corsola, Cursola; Alolan Marowak; Hisuian Voltorb, Electrode. Nothing from the third generation on but new evolutions of old lines.
- **Where the scripted battles are** (`loadtrainer` in the script cache): `GRUNTM` 20 and 21 (the hideout's cameras), `ARIANA` 2 and `PETREL` 2 (the hideout), `PETREL` 1 and `ARCHER` 1 (the Radio Tower), `GIOVANNI` 1 and 2, `JESSIE_JAMES` 1.
- **Kanto's Rocket Hideout has no Rocket rows.** Its trainers are of other classes (Scientist, Teacher, Hex Maniac...). This plan does not touch those maps, so it does not cross the Pikachu thread's work there.
- **The seams that read these rows:** `Heist.rocketSpecies` (the heist's pool takes the lines of the Rocket classes' rows, so it follows this change by itself), `Company.lua` (Hard's third Pokemon), `Themes.lua` (`GRUNTM` and `GRUNTF` are `THUGS`), `Shinies.lua` (the 1 in 40 draw, by slot), `Scaling.evolve`, `TrainerBag.lua`. The executives are not in `Bosses.TABLES`.
- **Not checked:** the evolutions of the forms (Galarian Meowth, Hisuian Qwilfish, Hisuian Sneasel, Galarian Corsola) as `Scaling.evolve` reads them; which moves each new species has at its level; nothing was run.

## Starting decisions

1. **Every team is written by hand**, with the same number of Pokemon and the same levels as its ROM row. Only species, forms, and (where the row had them) moves and items change. The curve and the prize money do not move.
2. **Variety comes from an identity, not from chance.** Each place has a squad with a theme, each executive has a signature, and a few grunts are built around one idea (the Meowth collector, the guard dog). A Rocket team must still read as a Rocket team.
3. **The classics stay, fewer.** Rattata, Zubat, Koffing and Grimer go from 53% to about 30%, and one grunt in the Radio Tower keeps the pure classic team.
4. **Tyranitar is for bosses only:** Archer and Giovanni. One elite grunt has a Pupitar. No grunt has a Tyranitar by its row (see open point 2 for scaling).
5. **Every difficulty.** This is flavour, not difficulty; Hard's sets, items and third Pokemon go on top as they do today.
6. **EXTRAS Off plays Polished's own rows**, as for the trainers' shinies (open point 3).
7. **Left as they are:** Giovanni's armored Mewtwo (`GIOVANNI1`), Jessie & James (already the anime's team: Weezing, Arbok, Victreebel, Wobbuffet, Meowth), Ariana (already distinct: her own Arbok form, the Oddish line, the Murkrow line), the scientists Ross, Mitch and Trenton, the unused `GRUNTM30`, and the Burglars who stand with the Rockets in the Underground (another class).

## The teams

`-A` Alolan, `-G` Galarian, `-H` Hisuian, `-P` Paldean. Levels are the ROM's.

### Slowpoke Well: street thugs

| Row | Today | New |
| --- | --- | --- |
| `GRUNTM2` | Rattata 8, Zubat 10, Gastly 10 | Rattata 8, Zubat 10, Grimer 10 |
| `GRUNTM29` | Rattata 10, Meowth 10 | Rattata-A 10, Meowth-A 10 |
| `GRUNTF1` | Zubat 10, Ekans 12 | Ekans 10, Murkrow 12 |
| `PROTON2` | Zubat 11, Qwilfish 12, Koffing 14 | Zubat 11, Qwilfish-H 12, Koffing 14 |

### Route 47, Cliff Edge Gate, Cliff Cave, Route 48: poachers

| Row | Today | New |
| --- | --- | --- |
| `GRUNTM12` | Raticate 23, Persian-A 24 | Sneasel 23, Persian-A 24 |
| `GRUNTM22` | Golbat 23, Haunter 23, Golbat 23 | Golbat 23, Haunter 23, Gligar 23 |
| `GRUNTM23` | Koffing 23, Houndour 25, Tentacool 23 | Cubone 23, Houndour 25, Tentacool 23 |
| `GRUNTM26` | Zubat 23, Raticate 24, Murkrow 25 | Zubat 23, Drowzee 24, Murkrow 25 |
| `GRUNTF6` | Ekans 22, Arbok 23, Gloom 23 | Wooper-P 22, Arbok 23, Misdreavus 23 |
| `ARCHER2` | Haunter 28, Raticate-A 30, Weezing 28, Houndoom 32 | Haunter 28, Sneasel 30, Pupitar 28, Houndoom 32 |

### Rocket Hideout (Mahogany): the laboratory and its guards

| Row | Today | New |
| --- | --- | --- |
| `GRUNTM16` | Meowth-A 26, Gastly 26, Raticate 27, Rattata-A 26 | Meowth-A 26, Gastly 26, Raticate 27, Machop 26 |
| `JED` | Magnemite 29, Magneton 30, Magnemite 29 | Voltorb-H 29, Magneton 30, Voltorb 29 |
| `GRUNTM20` (camera) | Zubat 26, Grimer 27, Meowth 28 | Golbat 26, Grimer-A 27, Perrserker 28 |
| `GRUNTM21` (camera) | Drowzee 26, Zubat 27, Haunter 28 | Hypno 26, Koffing 27, Haunter 28 |
| `GRUNTM17` | Golbat 32 | Houndoom 32 |
| `GRUNTM18` | Houndour 27, Golbat 28, Raticate 28 | Murkrow 27, Koffing 28, Raticate-A 28 |
| `GRUNTM19` | Venonat 28, Venomoth 28 | Ariados 28, Venomoth 28 |
| `GRUNTF5` | Arbok 29, Qwilfish 28, Gloom 28 | Arbok 29, Qwilfish-H 28, Misdreavus 28 |
| `GRUNTM28` | Raticate 33 | Granbull 33 (the guard dog) |
| `PETREL2` | Golbat 34, Muk-A 35, Raticate-A 35, Weezing 36 | Ditto 34, Muk-A 35, Raticate-A 35, Weezing 36 |

### Radio Tower: the elite

| Row | Today | New |
| --- | --- | --- |
| `GRUNTM3` | Raticate-A 33, Sneasel 33 | unchanged |
| `GRUNTM4` | Grimer 32, Houndour 33, Muk-A 34 | Qwilfish-H 32, Houndoom 33, Muk-A 34 |
| `GRUNTM5` | Rattata 31, Houndour 33, Raticate 32, Raticate-A 32, Meowth 33 | Meowth 31, Meowth-A 32, Meowth-G 32, Persian 33, Perrserker 33 (the collector) |
| `GRUNTM6` | Golbat 34, Venomoth 34 | Gligar 34, Venomoth 34 |
| `GRUNTF2` | Arbok 35 | Weezing-G 35 |
| `GRUNTM7` | Koffing 33, Grimer 33, Golbat 34, Raticate 34 | unchanged (the classic) |
| `GRUNTM8` | Weezing 36 | Pupitar 36 (the elite grunt) |
| `GRUNTM9` | Raticate 35, Weezing 36 | Machoke 35, Weezing 36 |
| `MARC` (Garrett) | Magneton 35, Magnemite 36, Magneton 35 | Magneton 35, Electrode-H 36, Porygon2 35 |
| `GRUNTM10` | Zubat 32, Golbat 35, Muk 33 | Murkrow 32, Golbat 35, Muk 33 |
| `GRUNTF4` | Ekans 33, Oddish 34, Arbok 35, Gloom 36 | Sneasel-H 33, Gloom 34, Arbok 35, Mismagius 36 |
| `PROTON1` | Golbat 39, Qwilfish 40, Octillery 40, Weezing 41 | Crobat 39, Overqwil 40, Octillery 40, Weezing 41 |
| `PETREL1` | Koffing 39, Golbat 39, Muk-A 40, Weezing 41, Raticate-A 39 | Ditto 39, Weezing-G 39, Muk-A 40, Weezing 41, Persian 39 |
| `ARCHER1` | Houndour 41, Raticate-A 43, Gengar 41, Weezing 42, Houndoom 44 | Weavile 41, Honchkrow 43, Gengar 41, Houndoom 42, Tyranitar 44 |

### The Underground and its warehouse: thieves

| Row | Today | New |
| --- | --- | --- |
| `GRUNTM11` | Muk 34, Haunter 35, Raticate 36 | Muk 34, Haunter 35, Persian-A 36 |
| `GRUNTM13` | Raticate 37 | Sneasler 37 |
| `GRUNTM25` | Tentacruel 36, Muk 35 | Tentacruel 36, Clodsire 35 |
| `GRUNTF3` | Umbreon 36, Gloom 35 | Umbreon 36, Corsola-G 35 |
| `GRUNTM14` | Raticate 35, Golbat 35 | Raticate-A 35, Murkrow 35 |
| `GRUNTM15` | Muk 35, Weezing 35 | Marowak-A 35, Weezing 35 |
| `GRUNTM24` | Haunter 37, Weezing 36 | Haunter 37, Houndoom 36 |

### Kanto

| Row | Today | New |
| --- | --- | --- |
| `GRUNTM31` (Route 24) | Golbat 51, Weezing 52, Muk 51 | Crobat 51, Weavile 52, Muk-A 51 |
| `GIOVANNI2` | Nidoking 64, Dugtrio 62, Honchkrow 60, Kangaskhan 60, Rhydon 62, Nidoqueen 64 | Nidoking 64, **Tyranitar 62**, Honchkrow 60, Kangaskhan 60, Rhydon 62, Nidoqueen 64 |

### The signatures

- **Proton** (the cruel one): the Zubat line to Crobat, the Hisuian Qwilfish to Overqwil, Weezing.
- **Petrel** (the impostor): a Ditto, a Galarian Weezing beside the plain one, and in the Radio Tower, where he plays Giovanni, the boss's Persian.
- **Ariana**: as she is.
- **Archer** (the acting boss): Houndoom, and the Larvitar line that grows with the story: a Pupitar on Route 48, a Tyranitar in the Radio Tower.
- **Giovanni**: his Ground team with a Tyranitar in Dugtrio's place.

### Moves and items of the rewritten slots

A swapped slot in a row that has moves gets four moves chosen by hand in the coding PR from what the species knows at that level (level-up, TM and tutor, as `Sets.pool` reads them), and keeps the slot's item unless it no longer fits (Archer's Eviolite on Houndour goes; Giovanni's Choice Band stays on Tyranitar). The lists are shown in the PR for my OK. A unit test checks each move against the pool and each item against the cache.

## The work

### PR 1: the teams (medium)

1. **`cart/runtime/RocketTeams.lua`** (new): the table above as `id -> { { species, form, moves, item }, ... }` in party order; levels are not in it (the ROM row's are kept). `RocketTeams.prepare(trainers)` writes the slots into the cache's trainer table where `Rivals.prepare` and `OrangeGyms.prepare` are called, and keeps the ROM's rows aside so that EXTRAS Off plays them (decision 6).
2. **Unit test** against the cache: every id exists, the row has the same number of Pokemon, every species and form exists, every move is in the species' pool, every item exists, and the rows named "unchanged" or "left as they are" are equal to the ROM's.
3. **`tools/rocket_report.lua`:** the share of each line before and after, to read the result before merging. The PR states the numbers.
4. **Scaling.** Run `tools/scaling_evolutions_report.lua` on the new rows and check the forms' evolutions (Galarian Meowth to Perrserker, Hisuian Qwilfish to Overqwil, Hisuian Sneasel to Sneasler, Galarian Corsola to Cursola). A form that `Scaling.evolve` turns into the wrong thing is fixed there or the slot is changed, and written in "Changes while coding".
5. **Fixtures and drivers** that name Rocket species (`azalea`, `radiotower`, `heist`, `challenge`, the boss parity fixture if it holds an executive) are updated; `azalea`, `radiotower` and `heist` run.

### PR 2: the generated Rockets and the documents (small)

1. **The heist** takes the new lines by itself (`Heist.rocketSpecies`). Check its pool: the Larvitar line must follow `Generated`'s rule for late lines, so that a heist grunt does not get a Tyranitar; the executive may.
2. **Hard's third Pokemon** for a Rocket class takes the heist's Rocket pool instead of the map's wild table, so that a Rocket in a cave does not get a Geodude.
3. **`docs/differences.md`**, **`docs/extras.md`** and **`CHANGELOG.md`**: one line each. The `heist` and `challenge` drivers run.

## Open points

1. **Archer's Tyranitar at level 44.** Pupitar evolves at 55, so this is an "early" Tyranitar as Lance's Dragonite is, at seven badges. I asked for it on Archer; the alternative is a Pupitar with an Eviolite there and Tyranitar only on Giovanni and on the heist's Archer once the party is at 55.
2. **A grunt's Pupitar under LEVEL SCALING** becomes a Tyranitar when it is raised past 55. The plan leaves that as it is (it is the game's rule for every row).
3. **EXTRAS Off** plays Polished's rows. If "always" meant with EXTRAS Off too, decision 6 is dropped and the work is simpler.

## Changes while coding

PR 1:

- **EXTRAS Off.** `RocketTeams.install` wraps the engine's `Trainers.lookup` (every trainer battle goes through it) and puts the ROM's or the new rows in both tables, the cache's (which Identity, the challenge and the shinies read) and the engine's, before the lookup reads them. The ROM's rows are kept outside the rows, so `Heist.rocketSpecies` sees only the new species.
- **The forms' evolutions under LEVEL SCALING.** `Scaling.evolve` read only the species' rows, so a Galarian Meowth became a Persian, and a Hisuian Qwilfish, a Galarian Corsola or a Paldean Wooper never evolved or became the wrong one. It now reads a regional form's own rows (`Scaling.formEvolutions`, from the cache's form record): Galarian Meowth to Perrserker, Hisuian Qwilfish to Overqwil, Hisuian Sneasel to Sneasler, Galarian Corsola to Cursola, Paldean Wooper to Clodsire. The form goes on only while the next species has it (an Alolan Meowth is an Alolan Persian). Cosmetic forms (Magikarp's patterns, Pikachu's) keep the species' rows.
- **A regional form's types and moves.** A scaled mon that kept its form took the plain species' types (an Alolan Rattata raised into a Raticate was Normal only) and level moves; it now takes the form's. A trainer's form row with no moves of its own took the plain species' level moves (a Galarian Corsola with Water moves): `Identity.dressParty` now gives it the form's. Both were there before for the ROM's Alolan rows; the new rows have many more forms.
- **The collector (`GRUNTM5`)** has every Meowth past Meowth's level 28, as the ROM's row did (Meowth 33). Under LEVEL SCALING with any raise they all evolve (the catch-up rule): the Persians and Perrserkers of the open point 2's rule.
- **The moves and items of the rewritten slots** (the rows with moves):

| Row | Slot | Moves | Item |
| --- | --- | --- | --- |
| `GRUNTF5` | Qwilfish-H 28 | Defense Curl, Rollout, Minimize, Poison Sting | none |
| `GRUNTF5` | Misdreavus 28 | Confuse Ray, Mean Look, Hex, Psybeam | none |
| `ARCHER2` | Sneasel 30 | Feint Attack, Icicle Crash, Quick Attack, Agility | BlackGlasses (kept) |
| `ARCHER2` | Pupitar 28 | Rock Slide, Bite, Scary Face, Sandstorm | Eviolite (was Silk Scarf) |
| `PETREL2` | Ditto 34 | Transform | Quick Powder (was Eviolite) |
| `PROTON1` | Crobat 39 | Aerial Ace, Confuse Ray, Super Fang, Poison Jab | King's Rock (kept) |
| `PROTON1` | Overqwil 40 | Minimize, Crunch, Poison Jab, Pain Split | BrightPowder (kept) |
| `PETREL1` | Ditto 39 | Transform | Quick Powder (was Eviolite) |
| `PETREL1` | Weezing-G 39 | Will-O-Wisp, Dazzling Gleam, Sludge Bomb, Haze | Black Sludge (was Eviolite) |
| `PETREL1` | Persian 39 | Slash, Feint Attack, Power Gem, Screech | Scope Lens (was BlackGlasses) |
| `ARCHER1` | Weavile 41 | Night Slash, Icicle Crash, Ice Shard, Hone Claws | NeverMeltIce (was Eviolite) |
| `ARCHER1` | Honchkrow 43 | Sucker Punch, Wing Attack, Pursuit, Swagger | BlackGlasses (kept) |
| `ARCHER1` | Houndoom 42 | Smokescreen, Super Fang, Feint Attack, Flamethrower | BrightPowder (kept) |
| `ARCHER1` | Tyranitar 44 | Rock Slide, Dark Pulse, Earthquake, Scary Face | King's Rock (kept) |
| `GIOVANNI2` | Tyranitar 62 | Stone Edge, Crunch, Earthquake, Fire Punch | Choice Band (kept) |

Archer's Houndoom keeps his old Houndoom's four moves.

PR 2:

- **The heist's pool is the Rocket rows' lines only** (gpicart, 2026-11-25): the PC's heist driver drew Smeargle, Fearow and Hypno for Petrel from the old filter (any Poison, Dark, Ghost or Normal species of the wild), which read as anyone's team. `Heist.TYPES` is now empty: the pool is the 27 lines of the Rocket rows (`Heist.rocketSpecies`), in their plain forms as every generated team.
- **The forms-only species** (Perrserker, Overqwil, Sneasler, Clodsire, Cursola) count from their form's species in `Generated.base`, so a generated team never has one at a low level; the pool takes their line as Meowth, Qwilfish, Sneasel, Wooper and Corsola.
- **A heist grunt never has a Tyranitar** (`Heist.GRUNT_NEVER`, `Generated.team`'s `exclude`); a Pupitar is fine, and the executive may have a Tyranitar from 55.
- **Hard's third Pokemon for a Rocket class** (`Company.ROCKET`: the grunts, the scientists and the executives) comes from the heist's pool first, never a Tyranitar; the map's table only when that pool has none left. The share of the four classic lines: 69 of 130 (53%) before, 41 of 130 (32%) after; 20 lines before, 30 after (`tools/rocket_report.lua`).
