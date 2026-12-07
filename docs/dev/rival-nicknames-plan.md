# Plan: the rivals' Pokemon have nicknames

Written 2026-11-27 from a brainstorm (thread "Give the rivals' Pokemon nicknames"). I asked at 10:11 UTC that the rivals' Pokemon have nicknames, because it makes them more personal. The names below are the ones I picked or approved in that thread. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

This is one small PR. It adds no option.

The plan is written on `main` at e2601d5, engine gen1recomp v0.4.7.

## What was checked before planning

- **Trainer nicknames already work.** A ROM row can carry one (`src/polished/Trainers.lua`, the `NICKNAME` flag), `Stats.trainerMon` returns it and `Identity.dressParty` writes `mon.nickname` in the `trainer.party` chain. The battle's lines read `mon.nickname or mon.name`. So the feature is giving names to rows that have none.
- **Cap's and Laser's teams are the cart's own tables** (`cart/runtime/rivals/Cap.lua`, `Laser.lua`). Silver's and Lyra's are the ROM's rows (`RIVAL0`, `RIVAL1`, `RIVAL2`, `LYRA1`, `LYRA2`), with the Hard and Ultra teams in `challenge/Bosses.lua`.
- **`Shinies.lua` is the model**: a table by class that names species lines, one link on `trainer.party` outside Identity's, chosen on the ROM's rows, off with EXTRAS Off.
- **The teams were read** from `tests/fixtures/boss_parties_rom.lua`, `challenge/Bosses.lua` and the two rival files. `RIVAL2` 1 to 3 is Mt. Moon and 4 to 6 the Indigo Plateau (`docs/dev/phase13.md`).
- **Not checked:** whether any ROM trainer row already has a nickname; how the enemy HUD and the "sent out" line draw a nickname (the picture I was shown is a real capture with the letters moved by hand); which `RIVAL1` rows are the Victory Road's; nothing was run.

## Starting decisions

1. **Looks only.** No stat, no reward. Every difficulty.
2. **Fixed by species line.** A nickname belongs to a line and stays through its evolutions (Mareep, Flaaffy and Ampharos are all Beacon). The same in the story battles, the rematches, the house visits and the Mt. Silver summit, since they are the same classes.
3. **In English, ten letters at most**, written with a capital and lower case, as the names below.
4. **Where it shows:** wherever the battle shows the Pokemon's name: the enemy HUD, "sent out" and the "Foe ..." lines. No new screen and no layout change.
5. **Read on the ROM's rows**, as the shinies: a nickname is given by the species the row has before LEVEL SCALING, so a line evolved by scaling keeps it.
6. **RANDOMIZER on: no nicknames.** The name would sit on another species.
7. **EXTRAS Off plays Polished:** no added nickname.
8. **A ROM row that already has a nickname keeps it.**
9. **A species with no name in the table stays as it is** (Silver's early Geodude and Drowzee, which he drops).

## The names

### Cap: a ship's captain

| Line | Nickname |
| --- | --- |
| Mareep, Flaaffy, Ampharos | Beacon |
| Squirtle, Wartortle, Blastoise | Cannon |
| Kadabra, Alakazam | Sage |
| Scyther, Scizor | Cutlass |
| Vaporeon | Monsoon |
| Dratini, Dragonair, Dragonite | Mistral |

### Laser: Miami in the 90s

| Line | Nickname |
| --- | --- |
| Charmander, Charmeleon, Charizard | Heat |
| Gastly, Haunter, Gengar | Neon |
| Umbreon | Vice |
| Larvitar, Pupitar, Tyranitar | Hurricane |
| Dratini, Dragonair, Dragonite | Sunset |
| Croconaw, Feraligatr | Riptide |

### Lyra: from her first battle

| Line | Nickname |
| --- | --- |
| Chikorita line | Clover |
| Cyndaquil line | Toasty |
| Totodile line | Snappy |
| Pidgey, Pidgeotto, Pidgeot | Skye |
| Marill, Azumarill | Bubbles |
| Mareep, Flaaffy, Ampharos | Fluffy |
| Sunkern, Sunflora | Sunny |
| Growlithe, Arcanine | Biscuit |
| Girafarig, Farigiraf | Domino |

### Silver: from the Victory Road on

Silver treats his Pokemon as tools for most of the story, so he gives them no name. I was offered the battle where his Golbat is a Crobat as the start (his last story battle) and chose earlier: **his Pokemon have nicknames from his Victory Road battle on**, that is the rows the Victory Road's script loads and every `RIVAL2` row (Mt. Moon, the Indigo Plateau, the house visits). In every earlier battle (`RIVAL0`, Azalea, the Burned Tower, Goldenrod's Underground) they show their species name.

The coding thread reads which `RIVAL1` rows the Victory Road's script loads: the fixture's last `RIVAL1` rows are 10 to 12 and `Bosses.lua` calls those the Underground's, so the numbers were not settled while planning.

| Line | Nickname |
| --- | --- |
| Chikorita line | Thorn |
| Cyndaquil line | Cinder |
| Totodile line | Fang |
| Zubat, Golbat, Crobat | Vesper |
| Gastly, Haunter, Gengar | Wraith |
| Sneasel, Weavile | Shiv |
| Magnemite, Magneton, Magnezone | Static |
| Abra, Kadabra, Alakazam | Cipher |

## How

- **A new module, `cart/runtime/battle/Nicknames.lua`**: `Nicknames.RIVALS`, class id to `{ line = nickname }` (any member of the line names it, as `Shinies.BOSSES`), and for Silver the list of rows that count (the Victory Road's and `RIVAL2`). One link on `trainer.party` outside Identity's, registered in `HookOrder.lua` with an explicit priority. It reads each Pokemon's ROM row (`mon.cartRow`) and sets `mon.nickname` when the row has none.
- Cap and Laser go through the same table by class (`CAP`, `LASER`), not through fields on each row, so the six battles cannot disagree.
- If the HUD or a line draws the nickname badly (upper case forced, a cut at the gender mark), it is fixed in the same PR and listed in "Changes while coding".

## Tests and drivers

- Unit tests: every named line is in at least one row of its class (as the shinies' test); every nickname is ten letters or fewer and made of the font's letters; Silver has none before the Victory Road's rows and all of them from there on; none with the RANDOMIZER on or EXTRAS Off; a row's own nickname is kept; a scaled-up evolution keeps the line's name.
- Driver on my PC: one battle with Cap (Route 31 gate: Beacon and Cannon) with a capture of the HUD and of the "sent out" line, sent to me before the merge.
- `README.md`: one line under the rivals. `CHANGELOG.md`: one entry.

## Changes while coding

- **The Victory Road's rows are `RIVAL1_13`, `RIVAL1_14` and `RIVAL1_15`** (RIVAL1 members 10 to 12): read off the ROM, where `VictoryRoadRivalLeft` holds the three `loadtrainer RIVAL1, 10/11/12`. The cart's ids start at `RIVAL1_4` for member 1 (the manifest's names), so the fixture's members 10 to 12 are those ids, and the Underground's are `RIVAL1_10` to `RIVAL1_12` as `Bosses.lua` says.
- **The RANDOMIZER is read per Pokemon**: a Pokemon the randomizer changed (`cartRandomized`, only under All, outside the excluded maps) gets no name; RANDOMIZER Wild leaves the trainers as they are, so they keep their names.
- **An added Pokemon is named by its own species**: Lyra's Girafarig on Route 42 on Hard and Ultra (`Bosses.EXTRA`) is Domino.
- `HookOrder.lua`: `Nicknames = 18`, between Shinies and Identity; the two links read the same dressed team.
- **Lyra's starter keeps Polished's nickname**: the ROM's LYRA1 and LYRA2 rows give her starter one (Chicory, Cinder, Toto; no other row of hers has one, and no Silver row does). By decision 8 it is kept, so Clover, Toasty and Snappy are dropped from the table, and Silver's Cyndaquil line is **Scorch** instead of Cinder so that the two rivals do not share a name.

- **Silver names them only after the Victory Road (gpicart, 2026-11-30)**: losing on the Victory Road is where Lance's words reach him, so the nicknames start with his next battle. The Victory Road's own rows (`RIVAL1_13` to `RIVAL1_15`) name none now; only `RIVAL2` does (Mt. Moon, the Indigo Plateau, the house visits).
