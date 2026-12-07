# Plan: the Elite Four's battlefields

Written 2026-11-20. I looked at the Elite Four's battles in 3D and found them cramped. Each room is only five blocks wide, and the mod fits its court between the room's walls. In Lance's room a pillar covers the camera when the battle starts. On a decision card I chose **one battlefield per room, in that room's own style**, like the gyms' ([gym-battlefield-v2-plan.md](gym-battlefield-v2-plan.md)). This plan reverses decision 3 of the first gym plan ("not the Elite Four"). No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

Written on `main` at 3459465 (gen1recomp v0.4.7, Polished Crystal 3.2.3, Gmarc's Gen 2 Voxel Mod 1.0.19).

## Where we are

- 22 gym maps send their battles to a battlefield of their own (`runtime/GymFieldData.lua`, `runtime/compat/VoxelField.lua`). Each field is 9 by 9 blocks with the court in the same place, so it shares one arena entry and one camera. The foe's trainer stands behind their Pokémon (`VoxelFieldPeople`). GYM FIELD (COMFORT) switches all of it off.
- The Elite Four's rooms (Polished's blocks, read from the cache):
  - Will, Koga, Bruno and Karen: 5 by 9 blocks of the gym tileset, all the same plan. The back wall and stairs are at the top, the court with a Poké Ball is in the middle, and the door is at the bottom. Each room is themed at the sides: Will's ice pool, Koga's dark trees, Bruno's lava rock, and Karen's night floor with her blue ball. Karen's room uses the night colours.
  - Lance: 7 by 12 blocks of the champion's tileset, a red carpet between two rows of gold dragon pillars.

## What the player gets

- Each of the five battles is staged on a **wide battlefield made from that room's own blocks**: the room's back wall, its court and Poké Ball, and its side theme repeated outward to 9 blocks wide. Will's field has ice pools at both sides, Koga's has trees, Bruno's has lava, and Karen's is dark with her ball. Lance's has his carpet down the middle, with the dragon pillars moved out to the edges so they never cover the camera.
- The foe stands behind their Pokémon, as in the gyms.
- The rematches (the Elite Four again after the first win) use the same fields.
- GYM FIELD OFF keeps today's battles in the rooms. The 2D game does not change. No change to Gmarc's mod or to the engine's files.

## Decisions for me

1. **The same court and camera as the gyms.** It is one shared setting, already chosen by eye. The fields only change their blocks, tileset and colours.
2. **The themes come from the rooms' own blocks.** No new art. The court's 3 by 6 cells and the camera's side stay open.
3. **The same GYM FIELD option**, with no new one: the Elite Four are gym-like battles.
4. **One PR**: five fields, their entries in `VoxelField.GYMS`, tests and shots.

## Design

- Five new entries in `GymFieldData.fields`: `CART_GYM_FIELD_WILL`, `_KOGA`, `_BRUNO`, `_KAREN` and `_LANCE`. Each has its room as the template (tileset, colours, environment) and free map numbers in Goldenrod's group (61 to 65).
- Five new entries in `VoxelField.GYMS` (`WILLS_ROOM` to `LANCES_ROOM`), each pointing at its field.
- The blocks are written by hand from each room's blocks, with a scratch render to check them before the 3D shot.
- The existing field test checks the new ones as well: a rectangle of the tileset's blocks, the court inside, a free number, and every map pointing at an existing field.

## Drivers and tests

- Unit tests: the field data, as today.
- Shots: `league.lua` run with the 3D mode on gives one shot per battle, with no change to the driver. I compare them before and after on one sheet.

## The PR

1. **The Elite Four's fields**: 5 maps, tests, sheet of shots, zip.

## Changes while coding

- **The rooms' colours.** Polished gives each Elite Four room its own colours by map number (SpecialBGPalettes), and a field has a number of its own, so the first shots came out in the gyms' green. Each Elite Four field is marked `roomColours`: it keeps its room's group and map as `paletteGroup` and `paletteMap`, and `MapPalettes.specialRule` matches on those. gpicart asked for the same on the five gyms Polished colours this way: Cerulean, Blackthorn, Fuchsia, Saffron and Viridian.
- **Lance's field.** Two blocks of the outer wall on each side of the dais, the gold floor seven blocks wide below it, the pillars at the floor's edges only beside the court, and none on the camera's side.
- **A Poke Ball on every field** (gpicart: "all of them have to have one"). Fourteen fields are on tilesets with no ball of their own. The conversion now adds two blocks per floor to those tilesets (`Tilesets.BALL`, `EXTRA_BLOCKS`): the floor's own tiles with the gym's ball pasted on, in the floor's palette. The ball is the ring and everything inside it, found in the gym's two ball blocks by flooding the court's light ground. On pale floors it is drawn darker: Sabrina's by one shade, Janine's by two.
- **Blue's arrows.** They were packed together beside the court. Now they stand one at a time and apart, as in the gym.
