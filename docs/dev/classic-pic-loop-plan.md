# Plan: the classic battle pics animated in a loop

Written 2026-11-20. With BTL SPRITES on the classic pics, a Pokémon never moves in battle: not when it comes out and not afterwards. I want the classic pics to play their Crystal animation **in a loop** during the battle, on their own clock and not tied to the attacks. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

Written on `main` at e04255c (gen1recomp v0.4.7, Polished Crystal 3.2.3, Gmarc's Gen 2 Voxel Mod 1.0.19).

## Where we are

- The engine already plays Crystal's pic animations. `BattleState:startFrontAnim` runs one pass for the foe's Pokémon when it cries (wild) or is sent out, and evolution, hatching, trades, the Hall of Fame and the engine's own summary use `MonAnimView`. All of them read `pokemon[species].anim`: `{ sheet, tiles, play, idle, frames, bitmasks }`, with the sheet as one column of whole pictures, base first (`src/render/MonAnim.lua`, read only).
- The cart's extractor never writes that row. `src/polished/Pokemon.lua` reads the pic pointers (`dbas front, back, frames`) and says in its header that the animations are "left for later". So nothing animates today.
- Polished 3.2.3 keeps the whole of Crystal's system (`engine/gfx/pic_animation.asm`, the same scene list in `PokeAnims`). Its symbols: `AnimationPointers`, `AnimationExtraPointers` (Crystal's "idle"), `BitmasksPointers`, and one `<Name>Frames` blob per pic, reached through the third pointer of `PokemonPicPointers`. About 380 scripts, 390 extra scripts and 380 frame blobs: every species and every form with its own pic.
- The engine's battle code keeps one animation at a time, only for the foe, and drops it when the pass ends. A loop needs the cart's own state per side.
- In 3D, Gmarc's mod draws each side through the engine's own `drawPic`, so the frame that `frontAnimFrame` returns is what the mod captures. With the Black/White sprites the mod answers `frontAnimFrame` with nothing for that Pokémon, so those are untouched. The player's side in 3D is the front pic mirrored, unless 3D BACK PIC is on.

## What the player gets

- With the classic pics, the foe's Pokémon plays its animation when it comes out, as in Crystal, and then **repeats it for the whole battle with a still pause between passes**.
- In 3D the player's own Pokémon does the same, because it shows a front pic. In 2D the player's side stays still: Crystal has no animation for back pics. The same with 3D BACK PIC on.
- The loop holds still on the base picture while a move animation runs, while the Pokémon is hidden, fainting, behind a Substitute or away (Fly, Dig), and starts again afterwards.
- Evolution, hatching, trades and the Hall of Fame play the animation once, as in Crystal. That comes with the data, with no code of the cart's.
- Forms animate with their own frames (the Pikachu forms, the regional forms, armored Mewtwo). This is what I will see myself, since I play with the Black/White sprites and those cover only the plain forms.
- The Black/White sprites do not change. No change to the engine's files or to Gmarc's mod.

## Decisions for me

1. **A pause between passes, not a continuous loop.** Crystal's animations are one-second entrance gestures, not idle poses like Black/White's. Played back to back they read as a nervous tic. The pause is about 3.5 seconds, and it is one constant, tuned by eye on my PC.
2. **The two sides do not move together.** The second side starts half a pause later.
3. **The loop alternates the two scripts the ROM has**: the main gesture, then the "extra" one (often a smaller movement), then the main one again. A pic whose extra script is empty repeats the main one. Crystal's own summary does the same pair.
4. **One option, PIC LOOP, ON by default**, next to BTL SPRITES. OFF gives Crystal's single pass on entry. Someone who picks the classic pics may want the classic behaviour too.
5. **The loop never waits on the battle and the battle never waits on it.** It is drawn state only: no text, turn or sound depends on it. The cry stays where it is.
6. **The summary and the Pokédex are a last, optional PR.** They are the cart's own screens, so they need their own wiring. I decide after seeing the battles.

## Design

### The data (extractor)

- `tools/make_polished_manifest.py` adds the labels `AnimationPointers`, `AnimationExtraPointers` and `BitmasksPointers` to `tools/rom_manifest_polishedcrystal.json`. The frames come through `PokemonPicPointers`, which is already there.
- `src/polished/Pokemon.lua` reads, for each pic row (species, cosmetic forms, variants): the frames blob (one `dw` per frame, then a bitmask id and one tile per set bit), its bitmasks, the main script and the extra script. Same shapes as the engine's Crystal reader (`RomExtractorGen2:readMonFrames`, `readMonAnimScript`), written again in the cart's extractor because Polished's tables are indexed by pic row and not by dex number. The coding thread first checks in the ROM how each of the three tables is indexed for forms.
- It writes one sheet per pic (`battle/anim/<picName>.png`, one column of whole pictures) and the `anim` row on the species. A form's row goes with the form's own data, where `Forms` already keeps its pics.
- A pic whose data does not read back cleanly gets no `anim` row and stays still. The extractor counts them, and the expected count is zero.

### Forms

- The engine asks for `pokemon[species].anim` and then passes the sheet through the `pokemon.sprite` hook with `kind = "battle_anim"`. `runtime/Forms.lua` answers that hook for front and back pics only. Without more, a form would play the plain species' frames over its own pic.
- The cart wraps `BattleState.animData` (and the lookup `MonAnimView` does for the other screens) so that a Pokémon with a form gets the form's own `anim` row, sheet included.

### The loop (`runtime/PicLoop.lua`)

- A `Patch.wrap` of `BattleState.startFrontAnim`, `stepFrontAnim` and `frontAnimFrame`. The cart keeps one entry per side: the Pokémon, a `MonAnim` runner, and a rest counter.
- Entry: the engine's pass as today for the foe. For the player's side the cart starts its own entry when the Pokémon is sent out, only when that side shows a front pic (3D without 3D BACK PIC).
- When a pass ends, the side rests on the base picture for the pause, then starts a new runner on the next script (decision 3). The runner is the engine's `MonAnim`, so the timing of each frame is the ROM's.
- Held still (base picture, counter stopped): a move animation is running (`self.anim`), the side's pic is hidden, the Pokémon is fainting or switching, a Substitute is up, or it is semi-invulnerable. Each of these is state the engine's draw already reads.
- `frontAnimFrame(mon)` answers from the entry of the side that Pokémon is on, so both sides can animate in the same frame.
- A new Pokémon on a side replaces that side's entry. The battle's end clears both.
- PIC LOOP OFF: the wraps pass straight through to the engine.

### 3D

- The mod captures what `drawPic` draws, so the loop's frames reach the billboards with no change to the capture.
- The cutout is the risk. `VoxelBattle.PIC_GAPS` holds hand-placed seeds for the enclosed white of each pic's **first** frame. On another frame a seed may sit on the body, or a gap may move away from its seed. The coding thread measures this over every frame of every pic with seeds. The fix is one of two, chosen from the count: seeds per frame where few pics are affected, or the base frame's mask reused where the pixels did not change.
- The sharp-frame canvas of PR #527 only acts on the Black/White frames, so it is not touched.

## Drivers and tests

- Unit tests (cloud): the frames reader and the script reader on fixed bytes; the loop's state machine with a fake runner (pass, rest, next script, hold and resume, replace on switch, option off); forms get their own row.
- A report tool compares every extracted sheet against Polished's own `front.png` strips, frame by frame. It runs by hand and its result goes in the PR. Nothing of Polished's art is committed.
- Drivers (on my PC, as every driver): a battle driver that takes shots at fixed frames across two passes, in 2D and in 3D, with a plain species and a form. The coding thread reports the frames it saw moving.

## The PRs

1. **The data.** The manifest labels, the extractor, the sheets, forms routed to their own rows, the report against Polished's strips. After it: the foe's entrance animation, evolution, hatching, trades and the Hall of Fame animate once.
2. **The loop in 2D battles.** `PicLoop`, the pause, the hold rules, the PIC LOOP option, unit tests and the 2D driver.
3. **3D.** The player's mirrored front, the cutout over every frame, the 3D driver and shots.
4. **Optional: the summary and the Pokédex.** Only if I ask for it after PR 3.

## Risks

- **Table indexing for forms.** If one of the three tables is indexed differently from the pic pointers, forms would get another pic's script. PR 1's report catches it, since a wrong script names frames the sheet does not have.
- **It may look busy.** Two Pokémon moving every few seconds, on top of move animations. The pause is one constant and the option turns it off.
- **Few people see it.** I play with the Black/White sprites, so for me this shows on forms only. It is for players who pick the classic pics.
- **Cutout work in PR 3 may be larger than expected** if many seeded pics move near their gaps. The measurement comes first and I get the count before the fix is written.

## Changes while coding

- **PR 1: tile ids past the blank VRAM tile.** Polished's `tools/pokemon_animation.c` writes every frame tile id at or past `$7f - (49 - tiles²)` one higher, so a frame never names VRAM tile `$7f`. The extractor takes one off those ids. Without it, 39 pics named a tile past their stream and the rest drew the wrong tile wherever a frame used one of the last tiles.
- **PR 1: the three tables are indexed by pic row**, like `PokemonPicPointers`: checked over all 393 rows against the .sym (each row's frames, script, extra script and bitmasks carry the same pic's name; the 20 that do not share a script with another pic, the Magikarp patterns and Spark Pikachu's extra script).
- **PR 1: forms.** The form's row names the species' plain sheet and the `pokemon.sprite` hook answers the `*_anim` kinds with the form's own sheet. The engine plays a sheet only when the hook replaced it along with the front pic (`BattleState.frontPicReplaced`, `MonAnimView.start`'s `staticReplaced`), so this is the one way through without touching the engine. A form with its own pic whose frames did not read back stays still instead of playing the species' frames.
- **PR 1: the report** is `tools/pic_anim_report.py`: 392 sheets, 2264 frames, all identical to Polished 3.2.3's `front.png` strips, on a cache imported by the cart.
- **PR 2: where PIC LOOP sits.** BTL SPRITES is the engine's own option (Gmarc's mod's screen), so the cart cannot put a row next to it. PIC LOOP is on the Gleaming page, under Comfort, with the other battle-look rows, and in the GUIDE (Battles).
- **PR 2: the loop never sets `self.frontAnim`.** The engine's `menuAuxiliarySafe` waits while it is set, so the loop keeps its own state per side (`self.cartPicLoop`) and starts only once the engine's pass ended. An entry is made only when the engine started its pass, so a pic whose static picture was replaced without its sheet never loops.
- **PR 2: a hold drops the pass.** A move animation or any other hold puts the base picture back and the whole pause starts again when it ends, so a pass never resumes halfway.
- **PR 2: the driver ran in the cloud** (`cart/tests/drivers/picloop.lua`, 2D, 17 s): the shots had to reach the thread, and the PC sends text only. Zubat: the engine's pass, then passes at frames 379, 666 and 950 with the battle menu up; armored Mewtwo on its own 5 frames; PIC LOOP off, one pass.
- **PR 3: the player's own pass.** The engine animates only the foe, so on the player's send-out (`finishSendOut`) the cart calls the engine's own `startFrontAnim` for the player's mon, keeps what it built and puts the foe's pass back. The two sides are kept apart: when a pass ends and its pause would end within a quarter pause of the other side's, it waits half a pause more.
- **PR 3: the player's frame in 3D.** The engine draws the player's side with `drawPic(back=true)`, which never asks `frontAnimFrame`, so `VoxelBattle.drawFrontFrame` copies the frame to a canvas and draws that as the pic, with the mod's cutout flags.
- **PR 3: the cutout seeds.** The mod's cutout keys an animated sheet as `anim/<pic>`, so no PIC_GAPS seed reached a moving frame. Measured over every frame: 36 front pics with seeds (49 seeds), 186 frames; 17 pics fine with their first frame's seeds; 31 seeds in 14 pics still left a gap. Reviewed by hand: 19 kept (`PIC_GAPS_FRAMES`, 9 pics), 12 left out as the body's own white (Mr. Rime's glove and shoe, Smeargle's tail, Stantler's antlers, Dragonite's specks, Spark Pikachu's mouth and a few single pixels). Gaps that show only in moving frames were not audited.
- **PR 3: three dead keys** in PIC_GAPS named pics that do not exist and were never applied: `front/pikachu_chuchu` is `front/pikachu_yellow`, `front/pikachu_pika` is `front/pikachu_red`, `back/pichu_spiky` is `back/pichu_spiky_eared`.
- **PR 3: the driver ran in the cloud** (`cart/tests/drivers/voxelpicloop.lua`): Charizard against Zubat in New Bark Town, both sides moving, the player's through the frame canvas, the seeds in each of Charizard's 5 frames, and no player entry with 3D BACK PIC on.
- **PR 4: the summary.** The engine's summary already plays the "menu" pass on opening since PR 1. The cart wraps `SummaryMenu.startPicAnim` and puts that pass inside a loop view of its own, kept in the engine's `picAnim` (the same `step`, `frame` and `trueColor`), so the engine's and the cart's draw code read it unchanged. A fainted, frozen or asleep mon gets no pass at all, as before. With PIC LOOP off it is Crystal's single pass.
- **PR 4: the Pokédex** (the list's card, the entry tabs, the Unown Dex). Crystal's Pokédex never animates; with PIC LOOP on, the shown pic waits half a second still (so running the cursor down the list does not start a pass on every species), then loops. The view is stepped from `update`, not from the draw: the drivers showed frames that are updated but not drawn. With PIC LOOP off it stays still.
- **PR 4: the driver ran in the cloud** (`cart/tests/drivers/picloopmenus.lua`): Zubat's summary still moving past frame 500, its Pokédex entry still for 36 frames then moving; off, one pass and still.
