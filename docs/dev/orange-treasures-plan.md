# Plan: the three treasures, Melody and Drake on the Orange Islands

gpicart's playtest of 2026-12-03 found the three island roofs flat: Ice Island's roof is empty, the shrines on all three are scenery, and nothing ties the islands to the legendary birds as the second film does. This plan fills them: a guardian and a treasure on each shrine, Melody's song at the Shrine Ruins, and Drake, the Orange League's champion, on Ice Island's roof. The mock was drawn on Fire Island's roof (the three roofs are one map, `ElementalIsland.ablk`).

## What was checked before planning

- **The roofs.** `FIRE_ISLAND_ROOF`, `ICE_ISLAND_ROOF` and `LIGHTNING_ISLAND_ROOF` share `maps/ElementalIsland.ablk` (6x6 blocks) and hold nothing in 3.2.3 but the warp down at (3,7); the shrine in the middle has no door. The cart's Danny stands at (6,1) on Fire's with Ike (8,8), Lani (4,4) and Koa (7,6); Cissy at (6,1) on Lightning's with Reed, Mele and Hale on the same cells. Ice's roof is empty.
- **The caves.** Since #925 each cave takes two warps from the coast to the roof (`OrangeGyms.shortenFireCave`).
- **The birds in 3.2.3.** Articuno in Seafoam Islands B4F (`EVENT_SEAFOAM_ISLANDS_ARTICUNO`), Zapdos on Route 10 North by the Power Plant (`EVENT_ROUTE_10_ZAPDOS`, after `EVENT_RESTORED_POWER_TO_KANTO`), Moltres in Cinnabar Volcano B2F (`EVENT_CINNABAR_VOLCANO_MOLTRES`); each event is set once the bird is fought, caught or not, and `ENGINE_PLAYER_CAUGHT_<BIRD>` once caught. `RespawnOneOffs` (at the Hall of Fame) clears the fought event of a bird not caught, so it can be fought again.
- **Lawrence.** He stands in the Shrine Ruins only after the third bird is fought with all three caught (`SpecialBirdsCheck`, then `EVENT_LAWRENCE_SHAMOUTI_SHRINE_RUINS` cleared); beating him gives the Silver Wing for Lugia in the Whirl Islands (`EVENT_FOUGHT_LUGIA`, `ENGINE_PLAYER_CAUGHT_LUGIA`). The ruins always hold a gramps at (10,17) and a lady walking at (14,13).
- **The Galarian birds** are Polished's at Cherrygrove Bay's Great Tree with the three Lures from Rocket Hideout B4F; untouched here.
- **Key items of the cart's own** go in `Items.EXTRA` (the Tree Mallet, the Gold Cap) with a picture taken from a ROM item.

## Starting decisions (gpicart, 2026-12-03)

### The guardians and the treasures

- A **guardian** (`SPRITE_SAGE`) stands beside each shrine, at (7,3) on all three roofs (a free floor cell east of the shrine on the mock).
- While that island's bird has not been fought, the guardian tells where it is, by name and place, so the player goes straight there: Fire → Moltres, Cinnabar Volcano; Ice → Articuno, Seafoam Islands; Lightning → Zapdos, Route 10 by the Power Plant (with the power back on).
- Once the bird has been **caught or defeated** (its fought event, or its caught flag), the guardian opens the shrine and gives its treasure, once: the **Fire Treasure**, the **Ice Treasure** and the **Lightning Treasure**, three key items in `Items.EXTRA` (pictures from the ROM's Fire, Ice and Thunder Stones' pictures, recoloured if needed). After that the guardian has a line about Melody.
- The treasure is in the bag, not an event, so a later save sees it.

### Melody and the song

- **Melody** stands in the Shamouti Shrine Ruins near the altar, off the gramps' and the lady's cells and off Lawrence's (8,11). Sprite: `SPRITE_KIMONO_GIRL` in her own palette (a festival maiden), chosen in PR 1 with a shot to gpicart.
- Before the three treasures she tells the legend in her own words (the guardians of fire, ice and lightning, the beast of the sea) and asks for them.
- With all three she plays the song:
  - **Lugia not caught** (`ENGINE_PLAYER_CAUGHT_LUGIA` clear): Lugia comes down to the ruins and a legendary battle starts (level 75, as the Whirl Islands'). This is the way to Lugia for a player who defeated the birds instead of catching them (Lawrence never shows for them). Caught or not, the song is spent: if it fled or fainted, Melody can play again the next day.
  - **Lugia caught**: Melody gives her **Shell Bell** and a **Master Ball**.
- The treasures stay in the bag after the song, as mementos.

### Drake on Ice Island's roof

- **Drake**, the Orange League's champion, at (6,1) on Ice Island's roof: a class of his own (as the four leaders, `orange/Gyms.lua`), **Pi's sprite and picture in their own colours** (gpicart chose Pi over Steven, Riley and a drawn sprite).
- He fights only with the **four Orange badges**; before, he names how many are missing, as Cissy does.
- Team, levels 70 to 73, a boss for DIFFICULTY, LEVEL SCALING and RETRY BOSSES, legal EVs (510 total, 252 a stat at most):
  - Ditto @Choice Scarf, ability Imposter, Transform (leads; if a party row cannot set the ability, Transform alone does the same on its first turn, a turn later);
  - Gengar (Shadow Ball, Sludge Bomb, Focus Blast, Thunderbolt) @Life Orb;
  - Steelix (Earthquake, Iron Head, Stone Edge, Curse) @Leftovers;
  - Venusaur (Giga Drain, Sludge Bomb, Sleep Powder, Leech Seed) @Black Sludge or Leftovers;
  - Electivire (Thunder Punch, Ice Punch, Cross Chop, Earthquake) @Expert Belt;
  - Dragonite as the ace (Dragon Dance, Outrage, Extreme Speed, Earthquake) @Lum Berry.
  Every move checked against the ROM's learnsets (our lists for GLEAMING) while coding; a missing one is swapped and noted here.
- Beating him gives the **Orange League's trophy**: a new row in RECORDS 2 (`ORANGE CUP`, `Records.compute2`) and a mark in the trophy case; prize money as the four leaders' and an item (a Max Revive pack). Daily rematch after Red like the leaders, with his rematch team at 78-80.
- Two trainers on the way, both Ice: a **Skier** at (7,6) and a **Boarder** at (8,8), levels 64 to 66 (sets in the plan's PR 2, ice types with coverage). No guide statues: it is not a gym.

### Docs

Every player-facing PR updates the CHANGELOG and `docs/extras.md` (the Orange Islands section), and the in-game GUIDE gets entries for the treasures and Drake. The Tourist Center's guide names Drake once the four badges are won.

## The PRs

| # | What | Tests | Drivers |
|---|------|-------|---------|
| 0 | This plan | - | - |
| 1 | The three guardians, the treasures as key items, Melody, the song (Lugia or the Shell Bell and Master Ball) | `polished_cart_orangetreasures_test.lua`: the guardian's line per bird state, one treasure each, Melody's three branches, line widths | `orangetreasures.lua`: each roof's guardian before and after a bird stand-in, Melody with three treasures, Lugia's battle |
| 2 | Drake, the Skier and the Boarder on Ice Island's roof, the badge gate, the trophy (RECORDS 2 and the case), the rematch | the orangegyms test extended: the class, the party's legality, the gate, the rematch | `orangegyms.lua` extended: the gate with three badges, the two trainers, Drake beaten |

PR 2 does not depend on PR 1 and can be coded in parallel. Both get a 2D and a 3D shot of the roof to gpicart before merging (UI and map rule).

## Changes while coding

### PR 2 (Drake)

- **The record's name is DRAKE**, not ORANGE CUP: RECORDS 2's names are eight glyphs at most. The trophy is "Drake" too, a cup with an orange gem.
- **Ditto has no ability set**: the cart's party rows carry no ability, so it leads with Transform alone (it copies the player's lead on its first turn).
- **Every move checked** against the GLEAMING lists (`tools/boss_legal.lua` with the ROM's TM lists): all legal, none swapped.
- **The trainers**: Frida the Skier (Jynx 64, Lapras 65) and Sven the Boarder (Mamoswine 65, Weavile 66); their beaten flags are events 4012 and 4013, after the gyms'.
- **The class**: `ORANGE_DRAKE` at $F1, past Amelia's, named "Champion", Brock's AI, DVs and EVs like the four leaders; the champion is a fifth entry of `OrangeGyms.all()` (the maps, classes and scenes), not of `gyms` (the badge count, Cissy's gate and the trainer card's ORANGE page read the four alone).
- **The prize** after the money: three Max Revives. The badge SFX plays with the trophy's line.
- **The gate's line** says how many badges you have ("You have 3 Orange Badges"), and the Tourist Center's guide, once the four are won, sends you to Drake.

### PR 1 (guardians, treasures, Melody)

- **The treasures are the Fire Relic, the Ice Relic and the Volt Relic**: item names are twelve glyphs at most, so "Lightning Treasure" could not fit. Pictures from the Fire Stone, the Ice Stone and the Thunderstone in their own colours.
- **The birds' "fought" flags** are their objects' flags in Polished (Moltres on Cinnabar Volcano B2F 2049, Articuno on Seafoam Islands B4F 2046, Zapdos on Route 10 North 2048), set when the battle ends; the caught flags are the `ENGINE_PLAYER_CAUGHT_*` ones.
- **The shrine is read** from its two front cells, (5,3) and (6,3) on the three roofs: shut, or open once its treasure is in the bag (gpicart chose that the guardian, not the shrine, gives it).
- **Melody** stands at (9,10), by the altar; Kimono Girl's sprite in its own red. Caught at the ruins, Lugia also sets `EVENT_FOUGHT_LUGIA` and the Whirl Islands chamber's object flag, so that Lugia is gone. The song is spent for the day (`gleamingDaily`) whatever the battle's outcome.
- **The shrine in 3D** (gpicart's playtest, 2026-12-03): the old model cut the drawing at a tile row, so the eave's shingles were painted on the box and the box's foot lay flat on the ground. A new prop kind, `gableshrine`: the box's front stretched to 14 voxels, a gabled roof whose ridge runs front to back, 12 voxels over it; everything stays off the walkable row in front.
