# Plan: mountains with real floors in 3D

Written 2026-11-18, after I played the way to the Yellow Forest in 3D: the curve, the whole mountain route and the forest itself looked wrong, "all the tiles incorrect". The 2D game is right (it matches Polished). On a decision card I chose **real terrain levels**: each floor of the mountain at its own height, instead of one flat block. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

Written on `main` at 8a0bd17 (gen1recomp v0.4.7, Polished Crystal 3.2.3, Gmarc's Gen 2 Voxel Mod 1.0.19).

## Where we are

- Polished lets you walk **on** the mountain. In `TILESET_JOHTO_OVERCAST` the rock floor (source tile `0x3a`) is walkable on Route 47 and Route 48; Crystal never walks on that tile.
- The cart inherits Gmarc's class for that tile, his `johto_cliff`. His `MountainShape` raises that class 2 px per tile from the region's edge, up to 48 px. That reads well for a mountain you only look at. For a mountain you walk on it makes **one mesa**: every terrace ends at the same height, the cliff faces between terraces lie flat on the ground, and the bridges sit on the water.
- The Yellow Forest (`TILESET_FOREST`) has the same problem with its dirt cliffs: every floor is at height 0 and the cliff bands are boxes.
- The mod has no terrain with several walkable heights; that is ours to add, from the cart. The mod's single entry for "the shape of this tile here" is `TileShape.at(map, shapes, tile, tx, ty)`: the mesher (`Structures.forMap`) and the actors' ground height (`Gen2.groundHeightAt`) both go through it, and the mesher is a height field (each tile has one `h`; sides are drawn where the neighbour is lower). The cart already wraps `Gen2.groundHeightAt` at run time (`compat/VoxelStairs.lua`, `compat/VoxelFruit.lua`).

## What the art says (measured)

Before writing this I ran a prototype of the idea over the three maps (Python, over the map blocks; not in the repo). The 2D drawing does carry the heights:

- A **cliff face** is drawn south of the higher floor, and each 8 px row of face tiles is 8 px of height. Stairs sit inside the face rows and are exactly as long as the face is tall.
- **Side rims** (the west and east edges of a floor) and **back rims** (the north edge) carry no height: they only say which side is higher.
- On Route 47 the prototype finds 27 areas (24 land, 3 water). Heights from the face rows: sea 0, the five terraces of the south-west stair at 16 px steps up to 80, the plateaus at 96 to 128, the north-west corner at 144 (9 cells above the sea). Route 48 solves with no contradiction. The Yellow Forest gives three floors: 16, 64 and 112 px over the pond.
- The art contradicts itself in a few places, by 8 or 16 px: 5 contradictions on Route 47, 0 on Route 48, 3 in the Yellow Forest. Example: the south-west plateau is 112 px over the sea by its own face and 128 by its stair of terraces. All of them touch water (a shore, a waterfall, a face that ends in the sea) except one 8 px ledge in the forest.
- The four bridges of Route 47 join floors the solver put at the same height in three cases (96/96, 64/64, 96/96) and at 96/128 in one.

Pictures of the solved levels are attached to the PR's thread (not in the repo: they are drawn over the ROM's maps).

## What the player gets

- On Route 47, Route 48 and in the Yellow Forest, each floor stands at its own height. You climb the stairs and you are higher; the cliff faces are steep rock between two floors; the sea is far below the top.
- The bridges are real bridges: a deck at the height of the floors it joins, with the river or the waterfall under it. Surfing passes under the deck.
- Trees, grass, flowers, signs, item balls, people and wild battles stand on the floor they belong to.
- Nothing changes in 2D, in collision, or on any other map. No change to Gmarc's mod or to the engine's files: everything is in the cart.

## Decisions for me

1. **True heights from the art (16 px per cell of face), with one scale knob.** The top of Route 47 ends 144 px over the sea, three times the mod's tallest mountain. I start at scale 1 and look at the shots of PR 2; if the canyons hide the player or the camera, the knob lowers every level together (0.75 or 0.5) without touching anything else.
2. **A cliff face is a steep stepped slope**, 8 px down per row of face tiles, wearing the rock art. The other reading (a vertical wall at the floor's edge, with the face rows turned into lower floor) is truer geometry but leaves floor you cannot walk on, so collision would stop reading.
3. **The solver runs in the game, per map, opt-in**: only the maps listed (Route 47, Route 48, Yellow Forest). Every other map keeps today's look. Route 45 and Route 46 share the tileset but look right today; they stay out.
4. **Pins settle what the art contradicts.** A short hand list per map (`{x, y, level}`) fixes an area's height; the solver fills the rest. A map is only switched on when the solver reports no open contradiction on it.
5. **A bridge whose two ends differ slopes** between them. I see the 96/128 bridge in the shots and choose between the slope and a pin that levels the two ends.
6. **Order:** the solver alone first (no visual change), then the terrain, then what stands on it, then the bridges and the water, then the Yellow Forest.

## Design

### The solver: `runtime/voxel/Levels.lua`

A pure module: map cells, collision and tiles in, a height per area out. No engine or mod calls, so it has plain unit tests.

- **Areas.** Flood the walkable land cells that can step to each other (collision, including Polished's one-side walls `$b0`-`$b7`), and separately the water cells. A walkable cell that draws stair tiles is a connector, not part of an area. Waterfall cells are connectors between two water areas.
- **Constraints**, each "area A is `d` px over area B":
  - a vertical run of `k` face rows between the floor north of it and the floor or water south of it: `8k`. Runs between the same two areas that differ take the **tallest** (a bridge or the waterline drawn in front can hide face rows, never add them);
  - a run that holds stair tiles: the same, and it is trusted first, because the player walks it;
  - a jump ledge: over, by the face rows in the jumped cell (8 px when it draws none);
  - land beside water with nothing blocking the step: the same level;
  - a waterfall: `16 px` per cell, trusted last.
- **Solving.** Constraints are taken in order of trust (stairs, faces between land, ledges, faces over water, shores, waterfalls) and joined with a union-find that carries the offset. One that contradicts what is already joined is dropped and **reported**. So walkable ground is exact and the water absorbs the art's errors.
- **Anchors.** The largest water area is 0; a group with no water takes its lowest area as 0. An area nothing reaches (a pocket behind trees) takes the level of the area it shares the longest border with.
- **Maps that join.** Route 47 and Route 48 share a seam, so they are solved as one grid (the group of listed maps joined by connections). A seam to a map that is not listed pins the areas touching it at 0; none of the three maps has one today.
- **Per tileset data**: which source tiles are face, stairs, cave mouth and floor (`0x49`-`0x4b`, `0x2c`/`0x2d`, `0x4e`/`0x4f`/`0x5e`/`0x5f` for the overcast sheet; `0x46`-`0x48`, `0x41`/`0x42` for the forest's). **Per map data**: the pins and the scale.
- **Report.** `Levels.report(map)` lists areas, levels, dropped constraints and floating areas. A driver prints it for the listed maps and fails on a dropped constraint that no pin covers.

### The terrain: `compat/VoxelLevels.lua`

Wraps the mod's `TileShape.at`, as the cart wraps `Gen2.groundHeightAt` today. For a listed map it returns a copy of the mod's shape with the height changed; for every other map it returns the mod's answer untouched.

- **Floor tiles**: the area's level. The actors' height follows by itself, because `Gen2.groundHeightAt` reads the same shape.
- **Face tiles**: the stepped slope between the floor above and the floor below. When the solved difference is not `8k` (a pin, the scale), the steps are spread evenly.
- **Stairs**: the same steps, with the stair art; whoever stands on them is halfway (the rule `VoxelStairs.between` already has).
- **Rims and other terrain walls**: the highest level beside them, so the rim is the edge of the upper floor. A rim with the same level on both sides stays flat.
- **Water**: its area's level, with the water class's own recess. A waterfall cell steps from the upper water to the lower.
- **Everything else that stands on a floor** (trees, signs, boulders, fences): the mod's own height **plus** the level of the floor under it.
- Gmarc's `mountain` setting no longer raises these tiles on a listed map: the wrap's answer replaces his field there. His rock material for the sides is kept where it applies.
- If `TileShape.at` is not what the wrap expects, it does nothing and logs one line: the maps look as they do today.

### What stands on the floors

The mod builds some things at fixed heights from the ground. A wrap of `Structures.forMap` lifts them after he builds them, by the level of their cell: the grass tufts (`grassQuads`), the flowers (`flowerQuads`), the round and authored props (`roundStamps`, `assetStamps`, `objectQuads`) and the cart's own props (`compat/VoxelProps.lua`). Cave mouths in a face stand at the lower floor.

### Bridges and water

- The cart already knows each bridge's cells (`runtime/Bridges.lua`: the blocks its routine swaps). Under a bridge the terrain is always the water or waterfall of the map as stored (the "walk under" blocks), whichever blocks are swapped in.
- The deck is a cart prop: a thin slab with the bridge's own art, at the level of the floors at its ends (sloped when they differ), with its posts. It is drawn in both states.
- Standing height on a bridge cell follows the bridge's scene: on the deck when walking over, on the water when surfing under.
- The mod's fixed 48 px waterfall drop (`WaterfallTerrain`) is replaced on listed maps by the solved water levels.

### The Yellow Forest

The same machinery with the forest sheet's tiles: the dirt faces, their stairs, the jump ledges, the pond at 0 with its raised river and waterfall, and its one bridge. The river's box walls (`0x5a`/`0x5b`/`0x6b`/`0x7b`) become banks at the level of the floor beside them.

### Checks beyond the terrain

Each is looked at on the three maps and fixed in the PR that touches it: wild and trainer battles on a raised floor (`VoxelBattle`'s arena and camera), Fly's landing and take-off, the cut tree and Tree Mallet animations, the Rock Smash rocks, fruit trees, the map sign, the cast shadows, and the seam between Route 47 and Route 48.

## The PRs

1. **The solver.** `runtime/voxel/Levels.lua` with unit tests on small hand-made grids (terraces with stairs, a ledge, a shore, a waterfall, a contradiction, a pin, two joined maps), and the report driver for the three maps. Nothing changes on screen.
2. **Route 47 and Route 48: the terrain.** `compat/VoxelLevels.lua`, the overcast sheet's tile data, the pins the report asks for. Floors, faces, stairs, rims and water at their levels; people at their floor. Bridges are still solid at this point. Shots of the whole route, the stair of terraces, a canyon and the seam; I choose the scale (decision 1).
3. **What stands on the floors.** Trees, grass, flowers, props, cave mouths, and the checks list above.
4. **Bridges and waterfalls.** The decks, walking over and surfing under, the solved waterfalls. I see the 96/128 bridge (decision 5).
5. **The Yellow Forest.** The forest sheet's tile data, pins, its bridge and pond, and the same checks.

Each PR: unit tests, the report driver, and 3D shots of the area on my PC. No full battery.

## Risks

- **Height and the camera.** At scale 1 a 112 px wall south of the player can cover them. The scale knob is the answer; a per-map scale is possible if the forest and the route want different ones.
- **The mod's passes after `TileShape.at`.** His building, door-fold and volume passes read heights too. A raised floor could be taken for a structure. PR 2 finds out on the real maps; the fallback is to return his flat `ground` class with only `h` changed, which those passes already treat as ground.
- **Mesh size.** Tall faces add side quads (about one per 8 px of height per exposed tile edge). Route 47 has long cliffs; PR 2 measures build time and frame time against today.
- **Mod updates.** The wraps check the functions they need and stand down when they are missing, as the other compat modules do.
- **The art's contradictions.** Pins cover them, by hand, per map. A new mountain map later means a look at its report and a few pins, not new code.

## Not in this plan

- Other mountain maps (Route 45 and 46, the Rugged Road, Snowtop, Navel Rock, Kanto's mountains). The machinery is opt-in per map, so each can be switched on later with its tile data and pins.
- Caves and interiors.
- Any change to the 2D game or to collision.

## Changes while coding

- PR 1: the data file is `runtime/voxel/mountain_levels.lua`, not `levels.lua`: Windows does not tell `levels.lua` from `Levels.lua` in the same folder.
- PR 1: jump ledge cells are connectors, like stairs: the player jumps from the cell behind the ledge, over it, to the cell in front (the prototype took the ledge cell as the upper floor and landed two cells on).
- PR 1: a cave mouth cell (`door` tiles) is a connector too, so the mouth does not join the floor above the face to the floor below it.
- PR 1: a dropped constraint the water absorbs (face over water, shore, waterfall) is reported but is no error; the report driver fails only on a dropped one between two land areas with no pin on either.
- PR 1, first run on the real maps: Route 47 + 48 give 29 areas (24 land, 5 water), sea 0 to 128 px; Yellow Forest 12 areas, floors 16, 64 and 112 px. One land contradiction, on Route 47 at (27,22): pinned (Route 47 cell (38,18) at 96 px).
- PR 2: the orbit camera looks at height 0 (`Voxel3D.viewProjection`), so on a floor 96 to 128 px up the rock came into the lens and hid the player. On a listed map the camera now rises with the player's floor (eased, so stairs glide): `compat/VoxelLevels.lua` wraps `VoxelScene.render` (to know the scene) and `Voxel3D.viewProjection` (a translate on the matrix, the lift on the eye and focus). Placed cameras (battles, first person) are untouched.
- PR 2: the Yellow Forest is solved and reported but stays off in 3D (`off` in the data file) until PR 5 brings its river walls and banks.
- PR 2: the 3D audit (#566) found the same mesa on walkable rock and sand in Cianwood, Route 32's coast and Route 19. They join the list after the five PRs, once their tilesets' face and stair tiles are measured.
- PR 3, measured on Route 47 and 48 before the change: every tall-grass tuft and every tree (the mod's authored stamps) stood at height 0 under raised floors; no flowers, round stamps, extracted props or figures there. `compat/VoxelLevels.lua` wraps `Structures.forMap` and lifts each list onto the floor under it (stamps by `my`, which the instanced tree path ignores, so lifted trees draw uninstanced; round stamps get a raised copy of their shared template; figures by `y`). A tree's claimed tiles are painted at height 0 by the mesher, so each one on a raised floor gets a lid of its ground at the floor's level.
- PR 3: battles. `BattleArena.clearance` asks its sight lines with the rig and the mons at height 0, so on a raised floor no arena passed and the fight fell back to one the camera sat inside. On a listed map it is asked over the arena's own floor, and an arena whose two mons stand on different floors is refused.
- PR 4: bridges. Each two-level bridge is listed by its deck cells (`bridges` in the data file). Its tile art is the same in both states, only collision changes, so the solver sees the deck as water and a bridge link ties the floors at its two ends together (trust 1, above stairs). The deck is drawn as a flat slab at that level, with the water of its column beneath; on the deck the ground is the slab, under it (walk-under state) the water. No slope was needed: all four Route 47 bridges come out level (64, 96, 96, 96) and so does the Yellow Forest's.
- PR 4: a deck hides what is under it from the solver: no shore and no face is read between a deck cell and its neighbours (the face rows under a deck drop from the deck, not from the river). Without that the bridge ends were tied to the sea and Route 47's beaches sank to -64.
- PR 4: Route 47's pin stays (cell (38,18) at 96 px). It now only accepts the one face drawn 32 px too tall at (27,22); two faces and both west bridges agree on the level it keeps.
- PR 4: waterfalls needed nothing new. The solved falls already replace the mod's fixed 48 px drop (`WaterfallTerrain` only reaches the mesh through `TileShape.at`, which the levels answer first).
- PR 5: the Yellow Forest is on. Its river box walls (0x5a/0x5b/0x6b/0x7b) needed nothing of their own: as walls they already stand at the highest floor beside them, the bank of the upper floor. The two fixes it did need were in the heights, and touch Route 47 too:
  - A face whose top is all trees (no floor in the cells around it) took no height, and its foot fell to the floor below through the "beside" rule, a notch in the cliff. It now takes the nearest floor in the rings around it.
  - "Beside" (trees, rims, walls) looked three cells out at most, so the heart of a wide tree mass stood at 0: pits and pillars of trees between floors at 64 and 112. It is now the highest of the nearest floors at any distance.
- PR 5, not fixed here: the forest's pink tree (Polished tiles 0x100-0x133, only in the Yellow Forest) is drawn as a stack of trunk rings, before and after the floors. Pinning its canopy as tree gives a box with wrong side art; it wants a stamp of its own like the yellow trees.
- PR 5: a battle at the forest's south end finds no clear arena, with or without the floors (the dense trees); the mod's fallback is unchanged.
- After PR 5, the follow-ups:
  - The pink tree is Gmarc's forest tree with Polished's pink pixels (`tools/voxel_reuse.py`, `_pink`). Its colors come out redder than the 2D art, but it reads as a blossom tree.
  - A fruit's height is now over its tree's floor (`VoxelFruit.floorAt`). No listed map has fruit trees yet.
  - Fly takes off from a raised floor correctly (`voxelfly` with `FLY_FROM=ROUTE_47,38,18`). Cut uses the same ground. No listed map has Rock Smash rocks.
- The other maps from the 3D audit (#566), tried with the solver: Cianwood, Route 32's coast, Route 40, Cherrygrove Bay, Goldenrod and Blackthorn. Their sheets draw the same rock as Route 47, so the data is in (`TILESET_JOHTO_MODERN`, `TILESET_JOHTO_TRADITIONAL`), and all six solve with 0 errors. None is listed, because the shots were worse or no better:
  - In Cianwood, the big mountains are one area with the town, so they went flat at town height.
  - The rocks and tetrapods of Goldenrod's harbor went flat.
  - Blackthorn showed holes in the ground.
  - Route 40's plateau looked better, but a step showed up in the sea where it meets the next map.
  - Cherrygrove Bay and the coast looked about the same.

  The solver suits mountains you walk on at several heights, not towns with impassable mountains around them. Route 19 and Cinnabar use the Kanto sheet, whose rock tiles are different; they are not measured yet.
- Playtest (2026-11-23): Mt. Mortar's raised cave floors. Polished's cave sheet draws cliffs up to five cells tall (faces `0x22`-`0x24`, stairs `0x34`/`0x35`, mouths `0x20`/`0x21`/`0x30`/`0x31`), and the mod stands all cave rock at 16 px, so the tall faces lay flat on the floor. 1F outside, 2F and B1F are listed. 1F outside needs a pin (the entrance floor at 0): the solver's levels are relative, and a floor below 0 left the player standing on nothing. 1F inside is left out: three of its faces contradict each other between land.
