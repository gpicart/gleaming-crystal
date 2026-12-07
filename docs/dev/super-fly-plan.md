# Plan: Super Fly, flying between Johto, Kanto and the Orange Islands

This plan comes from a brainstorm on 2026-12-01 (thread "Add Super Fly between regions"). At 08:19 UTC I asked for a Kanto event that unlocks "Super Fly": on the Fly map, START switches between Johto, Kanto and the Orange Islands. At 08:28 UTC I chose the girl who gave HM02 Fly in Red and Blue, back in her Route 16 house, and asked that she battle me for it, and that Lyra call to tell me about her once I have been to three Kanto cities or to Celadon. START stays the button. Claude made the mock shots from the real game with a scratch driver (`/mnt/project-files/gleaming-crystal-recomp/super-fly/`). Every change made while coding goes in "Changes while coding" at the end.

The work is two PRs after #627, each one playable on its own. There are no players yet, so nothing here keeps old saves working.

The plan is written on `main` at a98501b, engine gen1recomp v0.4.7.

## What was checked before planning

- **The Fly screen** is the engine's Pokégear in fly mode (`World:openFlyMap`, `Pokegear:updateFlyMap`: UP/DOWN, A, B; START does nothing). The cart's `PG.applyFly` (`ui/Pokegear.lua`) replaces `FieldMoves.flyPoints(save, landmarks, region)`: Polished's `Flypoints` table cut in three halves (`PG.flyRange`: Johto, Kanto only once Indigo Plateau was visited, the Orange Islands), only the visited rows. The drawing already follows `gear.flyRegion`: the region's tilemap, the rings, the title (`MapBar.title`), the day icons.
- **Polished's 32 flypoints**: 15 in Johto, 14 in Kanto (Pallet Town to Indigo Plateau), 3 in the Orange Islands (Shamouti, Valencia, Navel Rock). No two of them share a square of the map (checked from `data/maps/landmarks.asm`), so on the Fly screen START is never needed to pick between a square's places.
- **Flying from the Orange Islands** already needs Shamouti visited (`canFly`, TownMap_InitFlyPossible). Kept.
- **PR #627** (Fly with the free map cursor, `pokegear-free-cursor-plan.md` PR 2) is open since 2026-11-23 and conflicts with `main`. In it START cycles a square's places on the Fly screen too.
- **The house**: `ROUTE_16_FUCHSIA_SPEECH_HOUSE`, warped from `ROUTE_16_NORTHWEST` (9, 1), behind a Cut tree (`EVENT_ROUTE_16_WEST_CUT_TREE`), as in Red and Blue. Inside, a Pokémaniac (2, 3) and a Lady (5, 4) whose line is "The person who used to live here moved away three years ago. I wonder where she went?" The cart has never touched the house.
- **The cart's own trainers and objects**: `DailyObjects` puts an object of the cart's on a map with a script key; `Challenger.lua` fights a trainer of the cart's with `BATTLETYPE_CANLOSE` (no white-out, healed after either way). `Announce.lua` holds Lyra's milestone calls (special call 200, one per save, they follow EXTRAS).
- **Kanto leaders' levels** in Polished 3.2.3: Brock 63 to 65, Lt. Surge 56 to 58, Blue 66 to 69.
- **Sprites**: `SPRITE_ACE_TRAINER_F` (the cooltrainer) for the overworld, trainer class `COOLTRAINERF` for the battle picture.
- **Not checked:** whether `World:flyTo` lands right when the spawn is in another region (the music, the region's palettes, the bike and surf songs, `Region.of` readers). The coding thread drives Johto to Kanto, Kanto to the Orange Islands and back first.

## Starting decisions

### The girl

1. **She is back in her Route 16 house**, standing at (6, 3), beside the table's right chair, facing down, from the start of the game (Kanto is only reached after the League anyway). Name **Amelia**, class Cooltrainer. She follows nothing but the save's mark: she is there with EXTRAS Off too, as the cart's other people met by walking up to them.
2. **Talking to her starts a battle** (`BATTLETYPE_CANLOSE`, as the challenger): no white-out, no money lost, the party healed after it either way. If I lose, I talk to her again for another try.
3. **Her team, six flyers with Pidgeot as the ace** (a nod to Red and Blue), at Kanto's leaders' levels: Noctowl 57, Dodrio 58, Skarmory 58, Togekiss 59, Charizard 60, Pidgeot 62. Items: Sitrus Berry, Focus Sash, Rocky Helmet, Leftovers, Charcoal, Sharp Beak. Moves are Polished's level-up sets (the engine's default). She is a **boss**: LEVEL SCALING (Bosses or All) raises her, Hard and Ultra toughen her, RETRY BOSSES offers the battle again, and she gets the boss items rules (`challenge/Bosses.lua`).
4. **A win teaches Super Fly** (`save.gleamingSuperFly = true`): no item, a mark in the save. After the win she says how it works and, talked to again, only a last line. No rematch.
5. **The Lady's line changes** while Amelia is there: "She came back! She says she flew over every sea."

The lines, in English (18 glyphs a line, as the ROM's boxes):

- First talk: "Three years ago, I gave a trainer HM02 FLY in this very house. / Since then, my birds and I have flown over every sea. / Johto, Kanto, even the ORANGE ISLANDS! / Your POKéMON look like they want to fly too. Show me how strong their wings are!"
- Talk after a loss: "Back for more wind under your wings? Let's go!"
- Win text (in battle): "What wings! You're ready."
- Loss text (in battle): "Your wings need more wind!"
- After the win: "Your POKéMON can now cross the sea between regions. / On the FLY map, press START to change region. / I call it SUPER FLY!"
- Afterwards: "Fly far, fly free!"

### Lyra's call

6. **Lyra calls once** when I have visited three of Kanto's ten cities (Pallet, Viridian, Pewter, Cerulean, Vermilion, Lavender, Celadon, Saffron, Fuchsia, Cinnabar: their `ENGINE_FLYPOINT_*` marks) or Celadon, whichever comes first, and only while Super Fly is not mine yet. It is a new milestone of `Announce.lua`, so it follows EXTRAS and a ROM call always rings first.
    - "{PLAYER}? Lyra here! / People in Celadon say the girl who gave away FLY years ago is back! / Her house is on ROUTE 16, west of Celadon. They say she flies between regions!"

### The Fly screen

7. **START switches region** once Super Fly is mine: Johto, then Kanto, then the Orange Islands, then Johto again, skipping a region with no visited flypoint (`FieldMoves.flyPoints` with that region gives no rows). With only one region to show, START does nothing.
8. **The screen opens on my own region**, as today. After START the cursor goes to the new region's first visited flypoint (with #627's free cursor: that flypoint's square).
9. **The title shows where START goes**: "START Kanto" after the Fly tile, START in the hint's orange, the region in the strip's white, beside the region's own name and count on the right. Hidden without Super Fly or with one region.
10. **The flight is the same** (the same take-off and landing), with the same rules: a Pokémon with Fly, the Storm Badge, an outdoor map; from the Orange Islands, Shamouti visited. Only visited flypoints are offered, so nothing of the story is skipped: what stops being needed is the S.S. Aqua, the Magnet Train and the Seagallop to go back to places I already know.
11. **The Pokégear's own map card is unchanged** (it stays on my region; START keeps cycling a square's places).

### Docs

12. `docs/extras.md` (a Super Fly entry under Kanto's extras), the in-game GUIDE (one entry), `docs/dev/cart-seams.md` and `seams-index.md` for the new wraps.

## The PRs

0. **#627 brought up to date** (rebased on `main`, its drivers run again). On the Fly screen START no longer cycles a square's places: a square with a flypoint picks it.
1. **Super Fly on the Fly screen**: `save.gleamingSuperFly`, START and the title's hint (decisions 7 to 11). Unit tests on the region order and the skipping (`tests/polished_cart_superfly_test.lua`); a driver (`superfly.lua`) that flies Johto to Kanto, Kanto to the Orange Islands and back to Johto, with shots, and checks the music and region after each landing.
2. **Amelia and Lyra's call** (decisions 1 to 6, 12): the object, the battle, the lines, the Lady's line, the milestone call, the docs. Driver `amelia.lua`: walk in, lose once, win, Super Fly set, the call's condition.

## Changes while coding

- **One code PR instead of three** (the session can push one branch): #627's commit brought up to date, then one commit per planned PR (0, 1, 2). #627 is closed as part of it.
- **The title has no count.** #627 dropped the "3/12" from the Fly title, so it reads "START Kanto" on the left and the region alone on the right (the mock showed "Johto 15/15").
- **Her class shows as "Ace Trainer Amelia"**: Polished's name for the COOLTRAINERF class she borrows.
- **The drivers fly to Celadon, not Vermilion.** Vermilion's flypoint is set by Lawrence's scene on the first arrival; a driver that sets the marks alone would land in that scene. In play the scene has always run by then.
- **Lyra calls at Celadon only** (2026-12-01, after playing it): the call rang in Cerulean, my third Kanto city, and I want it in Celadon, the city next to her house. The three-cities rule is gone.
- **The Pokégear map too** (2026-12-02, after playing it): I opened the Pokégear map, where A already flies to a visited place, and START did nothing there. Now START switches region on the map card as on the Fly screen ("START Kanto" after the card's name, in place of the region's name, which the map shows in its corner); on a square with several places START keeps picking among them and the hint hides. I also asked for the edges: a fresh press against the map's edge goes to the region that way (Johto's right edge to Kanto, Kanto's left back, Kanto's bottom to the Orange Islands, their top back), the cursor coming in from the facing edge, on the map card and on the Fly screen. Without Super Fly, or with no visited flypoint that way, the left and right edges still page the Pokégear. SELECT's "Today" goes back to my own region. Driver `superflymap.lua`; mock in `/mnt/project-files/gleaming-crystal-recomp/super-fly-mapa/`.
