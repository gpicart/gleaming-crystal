# Plan: the move tutors' sprite and where the new TMs and tutors stand

Written 2026-12-02 from a brainstorm. It details PRs 6 and 7 of `docs/dev/tm-tutor-egg-plan.md`, which left both for later. After the brainstorm I chose: a sprite of our own for every move tutor (I saw the drawing and asked for shoes), always in purple; each new TM and each new tutor gets a place in the world; the world's place is free and never later than the house's counter, so exploring gives a TM before the counter sells it; the places are the ones in the tables below. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at d02c74b.

## What was checked before planning

- **30 people call the tutor screen** in Polished 3.2.3 (read from the cart's cache): 28 tutors over the regions, the Goldenrod tutor of the three punches, and Cianwood's Move Maniac, who gives back a forgotten move and is no tutor. They use 17 sprites, every one shared with ordinary people (six are the fat man, four the hiker).
- **The cart's own teachers:** the Tutor Master in the house's basement (`SPRITE_SAGE`, `HouseServices.lua`) and the Day-Care couple's daughter, who teaches egg moves (`SPRITE_LASS`, `EggTutor.lua`).
- **The cart can add a sheet of its own:** `RecordPlayerSprite.lua` draws one at Convert, in the four shades of every overworld sheet, and copies a sprite record of Polished's onto it. A person's sheet is 16 by 96: facing down, up and left, then a walking frame of each.
- **Every one of the 75 old TMs has a place in the world** (`tools/tm_sources_report.lua`). The twelve new ones are sold only at the house's counter (four, eight or twelve badges), and the five new tutor moves are taught only by the Tutor Master.
- **Every map named below exists** in the cache.
- **Not checked:** a sheet of the cart's own on a person (the record player stands still and never turns), and how the 3D mod draws it. Which tile of each map is free, in reach at the right point of the story and not in a trainer's sight. Whether the cart can add a row to a ROM mart and a gift to a ROM person's script without replacing the script. PR 1 and PR 2 start with these.

## The decisions

1. **One sprite for every move tutor, drawn by us:** a mortarboard and a gown, with shoes. The drawing I approved is in the project's files (`mt-tutores-lugares/mock-sprite-tutor-zapatos.png`). No other person in the game uses it.
2. **Always purple** (`PAL_OW_PURPLE`), whatever the map, so a tutor is known from far away.
3. **Who wears it:** the 28 tutors, the Goldenrod punch tutor, the five new tutors and the Tutor Master. The Move Maniac and the Day-Care couple's daughter keep their sprites: neither teaches a fixed move.
4. **Each new TM has one place in the world, free.** The house's counter keeps selling all twelve by badges, as a second source.

   | TM | Move | Place | How | Counter |
   | --- | --- | --- | --- | --- |
   | TM77 | Mud Shot | Union Cave | ball | 4 badges |
   | TM78 | Snarl | Ilex Forest | ball | 4 badges |
   | TM84, 85, 86 | Fire, Ice and Thunder Fang | Goldenrod Dept. Store 5F | shop | 4 badges |
   | TM79 | Psycho Cut | Ruins of Alph | ball | 4 badges |
   | TM76 | Liquidation | Whirl Islands | ball | 8 badges |
   | TM80 | Triple Axel | Ice Path | ball | 12 badges |
   | TM81 | Foul Play | Goldenrod's Radio Tower, once Team Rocket is gone | gift | 12 badges |
   | TM87 | Discharge | the Olivine Lighthouse (was the Power Plant) | gift | 8 badges |
   | TM82 | Play Rough | Route 38 (was Mt. Moon Square) | ball | 12 badges |
   | TM83 | Phantom Force | Lavender Town | gift | 12 badges |

   The three fangs are the exception to "free": a shop sells them, at the counter's price for them (¥10,000), from the day the store's TM shop is reached.
5. **The world gives a TM no later than the counter, and often sooner.** Triple Axel and Foul Play are in reach at seven badges where the counter asks twelve. I accept the change of balance: it rewards exploring.
6. **Each new tutor stands in the town of the leader whose badge opens the move** in the Tutor Master, and teaches for free like every other tutor:

   | Move | Town |
   | --- | --- |
   | Signal Beam | Azalea Town |
   | Vacuum Wave | Cianwood City |
   | Dual Chop | Blackthorn City |
   | Draco Meteor | Blackthorn City |
   | Lava Plume | Cinnabar Island |

   The Tutor Master still teaches the five by badge.
7. **I see a picture of every spot before it is coded** (my standing rule for map changes): the tile of each ball, each person who gives a TM and each new tutor, in 2D and 3D.
8. **The TM Radar and the TM finder show the new places** as they show the old ones (`TmSources.lua` reads balls, gifts and shops; the cart's own rows are added to it).
9. **No old TM is dropped.** The first plan left room to drop one of little use; I did not ask for it.

## The PRs

Sized by PR count. PR 1 first; PRs 2 and 3 can run in parallel after their pictures are approved.

1. **The sprite.** `TutorSprite.lua`, the sheet drawn at Convert as the record player's (six frames, with real walking frames), and the 30 objects plus the Tutor Master switched to it in purple. Before coding: a picture of a tutor in the game, 2D and 3D, on a light floor and a dark one. If a sheet of the cart's own cannot be a person, the PR stops and I am told.
2. **The twelve TMs' places.** Balls, gifts and the shop rows, with `TmSources` and the TM Radar reading them. Before coding: the pictures of decision 7 for the seven balls and three gifts.
3. **The five tutors.** The people, their lines (the cart's own words) and their moves. Before coding: the pictures of decision 7.

The closing PR of `tm-tutor-egg-plan.md` (its PR 8) then writes `docs/extras.md`, `docs/differences.md`, the README, the in-game GUIDE and the CHANGELOG for all of it.

## Tests

Unit tests: the sheet's size and shades; every tutor object carries the sprite and the palette, and nobody else does; every new TM has a world source in `TmSources`; no ball stands on a solid tile. Drivers: `teachables`, `teachtutors`, `tmradar`, and a new one that picks up one ball, takes one gift, buys a fang and learns from one new tutor. No full battery.

## Changes while coding

- **PR 1 (the sprite).** The tutors are found in the cart's data, not by a list: every object whose script, or any script it jumps or calls to, sets a move (`setval`, not 0) before `special Special_MoveTutor`. That finds the 29 (the 28 of the regions and the punch tutor); the Move Maniac sets 0 and keeps his sprite. The walking frames were drawn while coding (the mock had only the standing ones): the standing frame a pixel lower, the gown's hem and one shoe, the engine flipping it for the other step. The sprite record is a copy of `SPRITE_SAGE`'s (a walking person) in `PAL_OW_PURPLE`, and each tutor object also carries purple as its own palette, so a map's override never repaints one. The cache's Convert version is now 53. I was asleep when the first picture was ready and asked for the PR to be merged without waiting for me; the pictures are in the PR.
- **PR 2 (the twelve TMs' places).** `TmPlaces.lua` holds the places. There are six balls, not seven: the table above has six. Each ball is a copy of one of Polished's TM balls (same sprite and colour) carrying the TM's id; `Items.placeOnMaps` gives it the engine's index and its "found" line. The cells, all floor and seen in 2D and 3D: Mud Shot in Union Cave 1F (18,9), in the north-east room; Snarl in Ilex Forest (2,11), among the flowers left of the pond; Psycho Cut in the Ruins of Alph (5,7), in front of the Research Center; Liquidation in Whirl Island SW (17,8) (the Whirl Islands are dark: Flash shows it); Triple Axel in Ice Path 1F (34,12), in the room before the stairs down; Play Rough in Mt. Moon Square (4,12). The three gifts come from people of our own with our own lines: a producer in a hat in the Radio Tower 1F (2,3), who hides with the tower's other civilians during the takeover and gives Foul Play only once Team Rocket is gone; an engineer in the Power Plant's office (2,12); a hex maniac in Lavender Town (4,9), in front of the Mart and the Center. Neither of the last two waits for anything. The fangs are added to the engine's list of the 5F TM counter (mart 9), not to the ROM's mart data, so the house's counter keeps selling them from four badges; their records carry ¥10,000. The cart's event flags 4120 to 4128 mark the balls and the gifts. `TmSources` and `tools/tm_sources_report.lua` read the places, so the TM Radar names them, and the report now lists all 87 TMs. Pictures: `mt-tutores-lugares/pr2/` in the project's files. I was asleep and asked for the PR to be merged without waiting for me.
- **PR 2, after my look.** Two balls sat where the player never gets: Mud Shot in Union Cave 1F (18,9) and Liquidation in Whirl Island SW (17,8) are floor, but walled off (a cave's rock top is walkable collision nobody steps onto). They moved to Union Cave 1F (17,21) and Whirl Island SW (7,4). The test now floods each map from its warps and connected edges with the same step rules as the game, and asks that a neighbour of every ball and giver is reached. Discharge came too late in the Power Plant, after the eighth badge in practice: it moved to the Olivine Lighthouse 6F (10,9), from the keeper of the light, who gives it from the first visit (one of Amphy's sparks charged the TM). By the same rule Play Rough came too late at Mt. Moon Square, after the League, while Azumarill and Granbull want it all game: it moved to Route 38 (29,12), a nook south of the path, around the third or fourth badge like Liquidation and Discharge. The others stay: Psycho Cut comes early rather than late, and Phantom Force at Lavender is the start of Kanto with few physical Ghosts in Johto.
- **PR 3 (the five tutors).** `NewTutors.lua` adds the five as objects when the data is routed, on the tutors' sprite in purple, each with a one-command script: their own line, "It's free. Shall I teach it?", then the engine's tutor screen (the party with Able / Not able, then the learning). Polished's `Special_MoveTutor` takes a move number the cart's new moves do not have, so the command opens that screen with the move's name itself. No badge is asked, as for every other tutor. The cells: Signal Beam in Azalea at (18,16), south of the street by the trees; Vacuum Wave in Cianwood at (13,43), east of the Gym's door; Draco Meteor and Dual Chop side by side in Blackthorn at (24,12) and (25,12), in the corner east of the Gym (the first try, one row lower, closed the grass path that comes up from the south, and was moved); Lava Plume in Cinnabar at (14,16), east of the Pokémon Center. I was asleep again and asked for it to be merged without waiting; the pictures are in the PR.
