# Plan: the gym battlefields, second version

Written 2026-11-18, after the first version ([gym-battlefield-plan.md](gym-battlefield-plan.md), PR #484) was merged and I looked at it: "fine for the first version". For the next one I asked for two things: the trainers' sprites on the battlefield, and a battlefield for each gym with things from that gym. On a decision card I chose to draw the trainers with **their sprite from the map** (not the battle picture, and both trainers rather than only the foe). No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

Written on `main` at bdf592d (gen1recomp v0.4.7, Polished Crystal 3.2.3, Gmarc's Gen 2 Voxel Mod 1.0.19).

## Where we are

- Every Johto and Kanto gym map sends its battles to one map, `CART_GYM_FIELD`: a hall of the gym tileset with Bruno's green court and its Poké Ball (`runtime/GymFieldData.lua`, `runtime/compat/VoxelField.lua`). GYM FIELD (COMFORT) switches it off.
- The mod draws no people in any 3D battle. Its `BattleScene.render` draws the map, the two Pokémon as cards facing the camera (`monCards`, one `Voxel3D.draw` each with `BattleBillboard.mesh()`), their shadows and the move effects. The cart already wraps `Voxel3D.draw` to pull the effects forward (`VoxelBattle.installFx`), so it can add draws inside that pass without changing the mod.
- The gyms use eight tilesets: GYM (Violet, Azalea, Goldenrod, Mahogany, Blackthorn, the two Orange gyms), SPROUT_TOWER (Ecruteak, Cianwood, Pewter), CHAMPIONS_ROOM (Olivine), PORT (Cerulean), GAME_CORNER (Vermilion, Saffron), MAGNET_TRAIN (Celadon, Viridian), UNDERGROUND (Fuchsia) and CAVE (Seafoam). Only the gym tileset has the court and the Poké Ball blocks.

## What the player gets

- **The trainers on the field.** The leader, or the gym trainer you are fighting, stands behind their Pokémon, and you stand behind yours. Both use their sprite from the 3D map, facing each other, at the map's size. They stay standing still for the whole battle. Nothing else changes in the battle.
- **A battlefield for each gym**, built from that gym's own blocks, with no new art. It is the gym's floor and walls around a clear court, with the gym's look around it. Examples: water around Misty's court, ice under Pryce's, Morty's dark floor and candles, Blaine's cave rock, Sabrina's warp tiles along the walls, Erika's flower beds. A gym on the gym tileset keeps the Poké Ball in the middle. The others mark the court with their own floor.
- The Orange Islands' gyms get theirs too. Danny and Cissy, who fight on their islands' roofs, go to a battlefield as well.
- GYM FIELD stays as it is: OFF is the gym's own floor, with nobody standing.
- The 2D game does not change. No change to Gmarc's mod or to the engine's files.

## Decisions for me

1. **Who stands.** The foe trainer and the player, one cell behind each Pokémon on the court's axis. If the player's sprite comes out too big or covers the camera (the camera sits behind the player's Pokémon), the player stands one cell to the side. I see the shots and choose.
2. **What they do.** They stand still, facing each other: no walking, no turning, no animation when a Pokémon is sent out. Small, and it never fights the battle's own animations.
3. **Who is drawn.** The trainer whose battle it is (`battle.trainer`): the map object that started it, with its sprite and colours. In a double battle with two trainers, both stand, side by side.
4. **Shadows.** The trainers cast none in the first PR: the mod's sun pass only knows its own cards. They come in the same PR as the mons' shadows only if the shots need them.
5. **One battlefield per gym**, 18 maps (Blackthorn's two floors share one, Orange gets four). Each is about 9 by 9 blocks with the court in the same place, so the camera and the court entry stay one shared setting, and each field changes only its blocks and its tileset.
6. **The theme comes from the gym's own map**, pasted (as `Rogue.makeMaps` pastes rooms): the gym's walls along the back, its floor, and its decorations at the sides (statues, puzzles, water, plants). Nothing is placed on the court's 3 by 6 cells or on the camera's side. The court keeps its cells open, so the mod's fit test passes.
7. **Order:** the trainers first (they show on the one battlefield we have), then the fields: Johto, Kanto, then the Orange Islands.

## Design

### The trainers

- A new `compat/VoxelFieldPeople.lua`, installed with `VoxelField`. It wraps the mod's `BattleScene.render` (to know a battle frame is being drawn and its arena) and `Voxel3D.draw`. After the first Pokémon card of the frame is drawn, it draws each trainer as one more card with the same mesh, pull and depth. Each card is the sprite's standing frame on a canvas, made once per battle from the engine's overworld sprite sheet and the object's palette.
- Places come from the arena: `arena.enemy` and `arena.player` moved one cell outward along the court's axis (or to the side, per decision 1). They are on the battlefield's own floor, so no trainer stands in a wall.
- With GYM FIELD off, and on any battle that is not on a cart battlefield, nothing is drawn: the wrap returns at once.
- If the mod's functions are not what it expects, it does nothing, with one log line. The battle looks like it does today.

### The fields

- `GymFieldData.lua` becomes a list: one entry per field, with the template gym (tileset, colours), the blocks and the shared court. `VoxelField.GYMS` points each gym at its own.
- The blocks are written by hand from each gym's block sheet (`tools/voxel_sheet.py --blocks`), with a scratch render to check them before the 3D shot.
- A test checks every field the way PR 1's test checks the one field: a rectangle of the tileset's blocks, the court's cells inside it, a free map number, and every gym pointing at an existing field.

### Drivers and tests

- Unit tests: the trainer card's place for each turn of the arena, nothing drawn off the battlefield or with GYM FIELD off, the fall back when the mod's functions are missing, and every field's data.
- `voxelfield.lua` grows: the trainers' check (the cart's draw ran for both, and a shot) and, per field PR, a sheet of shots with one battle in each gym of that region.

## The PRs

1. **The trainers** on today's battlefield: `VoxelFieldPeople`, tests, shots. I choose decision 1's place from them.
2. **Johto's fields** (8 maps), the list form of `GymFieldData`, sheet of shots.
3. **Kanto's fields** (8 maps), sheet of shots.
4. **The Orange Islands** (4 fields; Danny and Cissy's roofs go to a battlefield too), sheet of shots, zip.

## Changes while coding

- **PR 1, the trainer's size.** At the free roam's size a leader stands as tall as a Pokémon's whole picture; the card is drawn at three quarters (`VoxelFieldPeople.SCALE`).
- **PR 1, the player (decision 1).** Tried behind their Pokémon, a cell to its right, a cell to its left, and further away. The camera sits right behind the player's Pokémon, so the player's card is either huge and cut by the screen's edge and the battle cards, or out of the frame. Shots in project files `battlefield-gimnasios/v2-pr1/`. gpicart chose the foe alone on the card (2026-11-18): `VoxelFieldPeople.PLAYER = false`, the player's draw kept behind that switch.
- **PR 1, how.** The cart wraps the mod's `BattleScene.render` and `Voxel3D.draw` (its run-time tables, as `VoxelBattle.installFx` already does); the trainer is drawn right after the first Pokémon card of a battlefield frame, with the mod's own sprite card (`SpriteBillboards.pose`) and the sprite's own sheet. No shadow (decision 4).
- **PR 2, Johto's fields.** `GymFieldData.lua` is a list (`fields`, `byId`, one shared `court`); each Johto gym's field is made from its own map record (tileset, colours: Morty's is the gym's night palette) with numbers 41 to 48 of group 11. The first version's `CART_GYM_FIELD` stays for Kanto until PR 3. The camera only frames the court and a little around it, so the theme has to touch the court: Pryce's court is on the gym's ice (the court test accepts ice, collision 0x23, as well as floor) and Clair's lava runs right up to it. Driver: one battle per Johto gym, beside a trainer out of their sight (a trainer who spots the player on arrival fights before the shot), or the leader where the trainers stand by Morty's dark gaps and in Olivine (the gentleman's battle after the lighthouse has no roster). `VOXEL_FIELD_ONLY=<gym>` runs one gym alone.
- **PR 2, nobody on the field.** After PR 2's shots (the foe stood behind or over their Pokemon) gpicart chose to take the trainer off the field too: `VoxelFieldPeople.FOE = false` and `PLAYER = false`, and with both off `VoxelField` does not install the draw. The module and its tests stay, behind the two switches.
- **PR 3, the driver's party.** The old three-Pokémon party lost to Misty and Blue at Kanto's scaled levels. The party is now built again before each battle (full HP and PP, a level 100 Mewtwo in front), and the driver picks the move against the foe in front (`P.smartMoves`).
- **PR 4, the Orange Islands.** Rudy's and Luana's gyms are cart maps (`orange/Gyms.lua`), so their `GYMS` entries name the ROM gym they copy (`template`) for the cache test. Their fields are on the gym tileset like the gyms: Rudy's court on a lagoon, Luana's a pier over the water. Danny and Cissy fight on the shrine's roof (Shamouti's tileset, `FIRE_ISLAND_ROOF` and `LIGHTNING_ISLAND_ROOF`): the shrine and its pillars behind a stone path, the island's rock around it, and for Cissy the sea at both sides. Numbers 57 to 60. Driver: each leader from the cell below them; Cissy gets the other three badges first.
- **PR 3/4, the sides.** The battle camera turns a little, so the sides show as well as the back (gpicart, for every gym). Pewter, Fuchsia, Goldenrod, Cianwood, Mahogany, Vermilion, Saffron and Valencia got their sides filled with the gym's own pieces.
