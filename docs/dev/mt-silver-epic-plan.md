# Plan: Mt. Silver in 3D and the battle with Red

Written 2026-12-06. In the 2026-12-04 playtest I walked the whole of Mt. Silver in 3D and found four things: the camera does not follow me on the high floors, the levels on the right side of the second room lie flat, the cave mouths lie flat on the floor, and Red's summit is one more flat room. I asked for the cave to read as a mountain, for the summit to feel like the end of the game, and for a battle scene of its own for Red. I also reported Red's Pikachu looking tilted in the 3D battle. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

Written on `main` at da5ba90 (gen1recomp v0.4.7, Polished Crystal 3.2.3, Gmarc's Gen 2 Voxel Mod 1.0.19).

## Where we are

- Mt. Silver is four cave maps on Polished's cave sheet: `SILVER_CAVE_ROOM_1` (10 by 18 blocks), `SILVER_CAVE_ROOM_2` (15 by 17, the lakes and the triple stair), `SILVER_CAVE_ROOM_3` (10 by 17, Red at cell 10,6) and `SILVER_CAVE_ITEM_ROOMS` (20 by 18).
- None of them is listed in `runtime/voxel/mountain_levels.lua`, so the mod stands every floor and rim as one 16 px slab. The art draws cliffs up to five cells tall and three flights of stairs in a row; in 3D they lie on the floor, and so do the cave mouths cut into them.
- **The camera** is the same cause. The orbit camera looks at height 0 and only rises with the player's floor on a listed map (`VoxelLevels.cameraLift`). On the mod's own plateaus the player climbs out of the frame's middle.
- **Red's room** is a corridor between rock masses over a black void, then one stair up to his platform. The void is drawn as a black plane at the floor's height.
- **Red's battle** has no stage of its own: it is fought on whatever cells the mod finds free on the platform (`VoxelField.GYMS` has no entry for the room).
- **Red's Pikachu is not a 3D fault.** Polished draws that form (`pikachu_red`, 56 by 56) standing on the tip of its tail. The 3D card shows the art as it is.

## What I tried

A scratch branch with the four maps listed (`floor0`, `rocksLow`, no pins):

| Map | Areas | Levels | Solver |
|---|---|---|---|
| Room 1 | 14 | -16 to 32 px | 1 error (face at 15,1) |
| Room 2 | 19 | -80 to 128 px | 2 errors (faces at 14,27 and 19,1), 4 water notes |
| Room 3 | 6 | 0, 16, 32 px | clean |
| Item rooms | 13 | -16 to 16 px | clean, 2 water notes |

The shots show cliffs, stairs that climb, cave mouths standing in the faces, and the player in the middle of the frame again. Marking Room 3 as outdoor paints the mod's sky behind it, and `scale = 2` doubles its heights.

## What the player gets

- **The cave as a mountain.** All four rooms on the levels solver: floors at their own heights, faces as cliffs, stairs that climb, cave mouths in the walls, boulders on the floor they stand on, lakes at the foot of their banks. The camera follows the player's floor.
- **The summit in the open air.** Red's room has no ceiling: the sky of the hour (dawn, day, dusk, night with the moon) with my clouds, a sea of clouds where the void is black today, snow falling, and the corridor and the platform twice as tall so the last stair is a real climb. The rock no path reaches rises in peaks behind and beside Red's platform, a crown of mountain instead of a flat mesa (the first mock looked flat behind Red). In 2D the room stays as it is.
- **Red's battlefield.** The battle is staged on a summit of its own, made from the cave's blocks: a rock platform ringed by peaks, the open sky and the cloud sea around it, snow falling. Visual only.
- **Arriving.** The cave's music stops when I enter Red's room and only the wind is heard until I talk to him.

## Decisions for me

1. **The summit's style**: open sky with cloud sea and snow, with peaks round Red's platform (chosen 2026-12-06 from the mocks). With the crown of peaks the close camera sees less sky; the cloud sea shows most on the ridge and from afar.
2. **No hail in the battle.** HeartGold has permanent hail on the summit. Here the snow is drawn only: hail would hurt most of my team every turn and change how the battle plays. Say so if I want it as a rule (it would be one more small PR).
3. **Red's Pikachu keeps Polished's art.** It is a drawn pose, not a fault. The alternative is the plain Pikachu's picture for Red's form; it loses the one thing that tells his Pikachu apart.
4. **Walkable stays flat, walls are never cut.** As everywhere else.
5. **The summit's look is 3D only.** Polished's room and its colours stay in 2D.
6. **The item rooms and Room 1 get levels too**, not only the rooms in my shots.

## Design

- **Levels.** Four groups and four map entries in `mountain_levels.lua`. Pins for Room 1 and Room 2 where the art contradicts itself, each with a comment saying which face loses and why, as on the other maps. `voxellevels.lua` must pass with no error.
- **Summit sky.** The mod asks `Map.isOutdoor(def)` for the sky, the light of the hour and the shadows. The map record itself is not marked outdoor (the engine reads the same field for doors, the bike and Fly): the cart answers the mod's question for this one map from `compat/`, the way `VoxelField` answers its map loads.
- **Cloud sea.** The void's cells are not drawn as ground. Under them goes one plane far below the floor, drawn with the cloud field `VoxelClouds` already has, so the sea drifts with the sky's clouds.
- **Snow.** Drawn over the 3D frame in this room and on Red's field only. It follows the CLOUDS option's pattern: off gives the room without it.
- **Height.** `scale = 2` on Room 3 (0, 32 and 64 px). The stairs take the rise; the driver checks the mesh has no NaN (a known trap of stairs with odd rises).
- **Peaks.** A map option (`peaks`) in `mountain_levels.lua`, for Room 3 only: a cell no path reaches, other than the void, stands higher the farther it is from the nearest floor I can walk (8 px beside it, about 22 px more per cell, a cap, a small fixed jitter so the tops are ragged). A cell with a walkable floor north of it in its column stays low (16 px at most), so nothing rises between the camera and the player. The reach is `VoxelWalkRock.reach`, as on the flat-rock maps.
- **Battlefield.** One entry in `GymFieldData.fields` (`CART_FIELD_SILVER_SUMMIT`, template `SILVER_CAVE_ROOM_3`, 9 by 9 blocks, the shared court) and one in `VoxelField.GYMS`. It takes the same sky, cloud sea and snow. GYM FIELD OFF keeps the battle on the platform.
- **Wind.** The room's music entry and an ambient loop, if Polished's sound bank has one that fits; if not, silence. No new audio files.

## Drivers and tests

- Unit: the field data test covers the new field; a levels test for the four maps' pins.
- `voxellevels.lua` for the solver, `voxelexteriors.lua` with `VOXEL_SHOTS` for before and after sheets of every room, `silver.lua` (2D, unchanged story) and `trainerpikachu.lua` with the 3D mode on for the battle's shot.
- Shots are taken in the cloud so they reach the thread; the full drivers run on my PC.

## The PRs

1. **Levels and camera**: the four rooms on the solver, pins, before and after sheets.
2. **The open summit**: sky, cloud sea, snow, double height, the peaks, the wind.
3. **Red's battlefield**: a mock of the field first, then the field, its entry, shots of the battle.
4. **Closing**: CHANGELOG, `docs/extras.md`, the GUIDE if it lists 3D stages.

Each player-facing PR carries its own CHANGELOG line; PR 4 reviews the docs as a whole.

## Changes while coding

- **PR 1, pins.** The solver's three contradictions were settled by pins with the levels it already chose (Room 1's rim at 32 px; Room 2's plateau under the south cave mouth at the entrance's height, and the north-east ledge at 112 px), so nothing moved; the comments in `mountain_levels.lua` say which face loses. The levels test named in the plan is the `voxellevels.lua` driver: the unit tests have no real maps to read.
- **PR 2, snow and the sea follow CLOUDS.** No new option row: the CLOUDS option governs the summit's weather too (off: the sky stays, the sea is a plain haze, no snow).
- **PR 2, the wind.** Polished's sound bank has no wind or ambient loop, so the room is quiet: the cave's music fades out on the way in (`runtime/SummitQuiet.lua`, 2D and 3D), and after a battle the room is quiet again.
- **PR 2, the void and the edge.** The void's cells (block 0) and the cells past the map's edge are not drawn on the summit, so the sea shows under both; the sea is a full-frame pass under the scene (no mesh), 260 px under the floor.
- **PR 2, peaks.** `VoxelLevels.peaks` with Room 3's numbers from the approved sheet (`first` 8, `step` 22, `max` 200, `jag` 6, `front` 16).
- **PR 3, the field.** Its id is `CART_GYM_FIELD_SILVER` (number 66), named like the other fields, with the cave's colours (`roomColours`). The mock with peaks all round hid the whole sky from the battle's camera: the approved field has peaks at its back corners only and the void elsewhere. Every field has a Poke Ball in the middle (gpicart 2026-11-20): TILESET_CAVE gets a second ball pair over the summit's floor ($fe, $ff; Convert v58). The field is listed in `mountain_levels.lua` with its own peaks (`allFloors`: a field has no warps to walk from). It is the summit's field for every battle there, so Cap and Laser fight on it too.
- **PR 4, folded into PR 3.** The docs review found nothing left to add: each PR carried its CHANGELOG line and its `docs/extras.md` text (the floors list, "Mt. Silver's summit in 3D" and its battlefield paragraph), the GUIDE lists no 3D places, and the README names none. So the closing note rides on PR 3 and there is no fourth PR.
