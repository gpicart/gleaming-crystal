# Plan: Polished's tile animations

Written 2026-11-24. I reported that every waterfall stands still in 3D, and I chose to animate all of Polished's tile animations in one thread, not only the waterfalls. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

Three PRs. The plan is written on `main` at 2bad5f6.

## What was checked before planning

**Nothing animates, in 2D or in 3D.** The extractor keeps each tileset's animation address and decodes nothing (`src/polished/World.lua`, `animAddress`, "not decoded yet"). The converted tilesets (`cart/runtime/Tilesets.lua`, `Tilesets.definition`) have no `anim` table. The engine's tile clock (`World:pollTileAnim`) and its drawing (`World:animLayers`, `drawAnimCells`) only run from `tileset.anim`, so no tile moves: water, flowers, whirlpools, lava and waterfalls are frozen in 2D too. This was already listed as a known gap in `docs/dev/cart-seams.md` since phase 2. The water in 3D only looks alive because of the voxel mod's reflection shader, not because its tile changes.

**It is not the voxel mod or the cart's 3D shapes.** The mod draws a waterfall as a wall (`WaterfallTerrain.lua`) whose faces sample the map's atlas, and it animates that atlas from `tileset.anim` (`TerrainAtlas.animate`, `WaterAnimation.specs`), on the engine's clock (`world:animRow`). With an `anim` table on the tileset, the waterfall's faces move with no change to the mod.

**Polished's programs** (`engine/tilesets/tileset_anims.asm`, 3.2.3), one row per frame, in VRAM bank 0:

| Tilesets | What moves | How |
|---|---|---|
| Johto 1-5 | water `$14`, rain puddle `$1c`, rain water `$1d`, flower `$03`, whirlpools `$31 $32 $41 $42`, waterfall `$35` | water 4 frames every 2 ticks; rain 8 frames; flower 2 frames every 2 ticks; whirlpool 4 frames; waterfall scrolls down 3 px a pass |
| Kanto 1-2 | Kanto water `$14`, waterfall `$40`, currents `$10 $11 $12 $13`, Kanto flower `$03` | currents scroll up, down, left and right 2 px a pass |
| Port | water `$14` | |
| Park | water `$14`, fountain `$15`, flower `$03` | fountain 5 frames in an 8-step order |
| Forest | water `$14`, flower `$03`, waterfall `$40`, Ilex trees `$50 $53 $5c $5f` | the trees shake only while Celebi's event makes the forest restless |
| Safari | Kanto water `$14`, Kanto flower `$03` | |
| Faraway, Shamouti, Valencia | Faraway water `$14 $15` (and flower on the islands) | 8 frames each |
| Snowtop Mountain | tiny water, pier and shore `$0a $0b $0c` | 2 frames every 2 ticks |
| Cave, Quiet Cave | lava `$3c $3d`, cave water `$25` (side to side), waterfall `$26`, scrolling tiles `$4e $4f $5e $5f` | the timer moves twice a pass here |
| Ice Path | ice water `$10` (side to side) | |
| Tunnel | water `$26` (side to side), LCD `$5e` | LCD 8 frames |
| Gym 1 | lava `$38 $5b` | |
| Tower | ten pillar tiles | 5 frames there and back |
| Warehouse | spinner `$50` | only while the player is spinning |
| Every indoor set | nothing | |

The flickering cave entrance (`FlickeringCaveEntrancePalette`) changes a palette, not a tile.

**What the engine and the voxel mod already draw.** Both understand Crystal's names only: `AnimateWaterTile` and `AnimateFlowerTile` with Crystal's own art, three strips with fixed timings (whirlpool, tower, lava), and a buffer scroll (`WriteTileFromAnimBuffer` with `scroll = { h, v }`: `h` is the side-to-side swing, `v` pixels down a pass). The waterfalls and the side-to-side water fit the buffer scroll exactly. Polished's four waters, rain, fountain, LCD, tiny water and both flowers have their own art and timings that none of Crystal's names give; the currents scroll steadily sideways, which the buffer scroll cannot do.

**Tile ids.** The converted tilesets give one id per (VRAM tile, attributes), so one animated VRAM tile becomes every converted id whose source is it. Each converted id has fixed flips, so its frames can be stored already flipped.

## The decisions

1. **Follow the ROM.** Every animation above, with Polished's art, frame order and speed. A pass of the program is one tick of the engine's clock: the cart sets `anim.period` to the program's rows divided by how many times the program moves the timer (twice in Cave and Tunnel), so speeds match the ROM to within a frame.
2. **Waterfalls first, with no wraps.** The buffer scrolls go into `tileset.anim` in the shape both the engine and the voxel mod read today. That alone animates every waterfall and the side-to-side water in 2D and 3D.
3. **Polished's own animations through one cart layer.** For the rest, the cart writes an 8-row strip per animated converted id (one row per value of the 0-7 timer, frames already flipped) and wraps three functions at runtime: the engine's `World:animLayers` (to add these layers) and `World:animRow` (to read a layer's own 8-step order), and the voxel mod's exported `WaterAnimation.specs` (to hand the same frames to the 3D atlas), the way `compat/VoxelAtlas.lua` already wraps the mod's `TerrainAtlas.forGoldMap`. No file of the engine or of the mod changes.
4. **The gated ones follow their gate.** The Ilex trees shake only while the forest is restless, read from wherever the cart keeps Celebi's event; if it keeps nothing, they stay still and I am told. The spinner animates only while `cartSpinning` is set (`SpinTiles.lua`).
5. **Out: the cave entrance's palette flicker.** It is a palette, not a tile, and the engine already has its own cave flicker.
6. **The voxel mod's water shader stays.** The animated tile shows under its reflections, as the mod does for Crystal. If the two together look busy, I decide on the captures.
7. **No save migration.** The cache is rebuilt (cache format v38 and `Convert.VERSION` 24), as with any zip.

## The PRs

### PR 1: the waterfalls

- `tools/make_polished_manifest.py`, `tools/rom_manifest_polishedcrystal.json`: the labels of the program's functions in bank `$3f` (`DoneTileAnimation`, `StandingTileFrame`, `StandingTileFrame8`, the six `ScrollTile*`, `WriteTileToBuffer`, `ReadTileFromBuffer` and the `Animate*` routines).
- `src/polished/World.lua`: each tileset's program decoded into `animProgram` (rows with the function's name, its VRAM tile or its argument), cache v38.
- `cart/runtime/TileAnims.lua` (new): from a program and a converted tileset's `sources`, the engine-shaped `anim` (`period`, and a `WriteTileFromAnimBuffer` row with `scroll` for every converted id of a scrolled buffer tile).
- `Tilesets.definition`: the `anim` table on every converted tileset; `Convert.VERSION` 24.
- If a waterfall's converted id is flipped, the engine's 2D strip would lose the flip: checked on the real cache, and if it happens, that id moves to PR 2's cart layer.
- Drivers on the PC: Tohjo Falls and Route 27's waterfall, Ice Path, a cave with side-to-side water, in 2D and 3D, with two captures a few ticks apart.

### PR 2: Polished's own animations

- The extractor also writes each routine's frames from the ROM (`johto_water`, `kanto_water`, the two Faraway waters, rain puddle and rain water, fountain, LCD, the flowers, lava, whirlpools, tower pillars, tiny water) as strips in the cache.
- `TileAnims.lua`: each routine's 8-step order (the table in "What was checked"), and the per-converted-id strips, flipped, written by `Convert`.
- `compat/TileAnimLayers.lua` (new): the three wraps of decision 3.
- Drivers: New Bark's water and flowers, Route 32's whirlpools, Cianwood's or Olivine's sea, a Kanto town's water and flowers, the Safari, Shamouti, Snowtop, Sprout Tower's pillars, a lava cave, the Tunnel's LCD, National Park's fountain, in 2D and 3D.

### PR 3: currents, the gated ones and the edges

- The steady scrolls (`$10-$13` in Kanto, `$4e $4f $5e $5f` in caves) as cart strips of a steady scroll.
- The Ilex trees and the spinner with their gates.
- The 2D map border's water, which the engine only animates for `AnimateWaterTile` (`World:borderWaterFrame`), animated with Polished's water if it shows on a border.
- `docs/dev/cart-seams.md`: the gap removed, the three wraps listed. `CHANGELOG.md`.

## Tests

- `polished_cart_tile_anims_test.lua` (new): the program decode on a planted ROM image; `TileAnims` on each program of the table (periods, sequences, which converted ids get a layer, flips); the wraps with stub engine and mod tables.
- `polished_extractor_test.lua`: the new cache files.
- Per PR: unit tests and the drivers named above, on my PC. No full battery unless I ask.

## Out of scope

- The cave entrance's palette flicker.
- Animating anything Polished does not animate.

## Changes while coding

- PR 1: the engine's clock ticks once per whole pass of the program (`anim.period` is the program's row count), not once per timer step as decision 1 said. A buffer scroll then moves exactly the ROM's pixels a pass, and PR 2's 8-step orders are worked out per pass from the ROM's timer, which also covers Cave and Tunnel, where the timer moves twice a pass. The side-to-side swing in Cave and Tunnel follows the engine's one-step-a-pass swing until PR 2 checks it against the ROM.
- PR 1: the driver `tileanims.lua` picks, for each tileset, the first map that draws a waterfall (Mt. Mortar's outside, Route 10 North, Route 45, Yellow Forest).
- PR 2: the 3D atlas is animated by the cart's own `compat/VoxelAtlas.lua`, which already bakes the map's atlas (flipped and colored) in its `TerrainAtlas.forGoldMap` wrap: it now also patches the moving tiles in that baked atlas each tick (the buffer scrolls rolled, the copied tiles from their strips, recolored with the tile's palette). The mod's `WaterAnimation.specs` is not wrapped, and the mod's own `TerrainAtlas.animate` is no longer called on the cart's maps: it would repaint Crystal's frames over the converted ids.
- PR 2: no `World:animRow` wrap. A strip of eight rows is read by the engine's default for an unknown layer kind (row = timer + 1), so the per-pass orders are baked into the strips (`TileAnims.frames`).
- PR 2: one strip per distinct (frames, order, flips), named by a hash of that key (`anim/<hash>.png` in the cache's tilesets), shared by every converted record that draws the same pixels.
- PR 3: the steady scrolls are cart strips of the converted record's own tile (row p: the tile moved p - 1 passes), so a current on a roof-variant record scrolls what that record draws there.
- PR 3: Ilex's trees are gated, in 3.2.3, on wCelebiEvent bit 2, the engine flag ENGINE_HAVE_EXAMINED_GS_BALL (set by Azalea's GS Ball scene, cleared at the shrine), not on EVENT_FOREST_IS_RESTLESS. A gated strip has a ninth row, what the tile shows while the gate is shut (the spinner's first frame, the trees' own tile), and a `World:animRow` wrap answers it; the 3D atlas asks the same `animRow`, through the running world kept by a wrap of the mod's `Gen2.goldAtlas`.
- PR 3: the 2D border draws every cart layer its block holds, not only water: the engine's border frame names the layers, and a wrap of `BorderFill.bake` draws their rows over the bake, eight bakes a map (`World:borderRows`).
- PR 3: the side-to-side swing in Cave and Tunnel keeps the engine's one-step-a-pass swing (PR 1); the ROM's moves on the double timer.
