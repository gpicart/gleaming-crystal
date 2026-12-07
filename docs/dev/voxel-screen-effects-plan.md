# Plan: full-screen move effects in 3D battles

Written 2026-11-18, after a playtest report: Water Pulse shows no wave in a 3D battle. In 2D the cart matches the ROM frame by frame (the first 64 frames are the WHIRLPOOL background wave). The same happens with every effect that moves or recolours the whole Game Boy screen: screen shakes, waves and flashes. On a decision card I chose to plan how they show in 3D, and this plan takes the recommended option: **the effect is applied to the whole 3D picture**. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

Written on `main` at 696a7c8 (gen1recomp v0.4.7, Polished Crystal 3.2.3, Gmarc's Gen 2 Voxel Mod 1.0.19).

## Where we are

- A Gen 2 move animation has two halves: objects (sprites) and background registers. The registers are a scroll for the whole screen (`bg.scx`, `bg.scy`), a palette byte for the whole screen (`bg.bgp`) and a table with one value per scanline (`bg.lyBackup`, between `bg.lyStart` and `bg.lyEnd`, aimed at SCX, SCY or BGP by `bg.lcdc`).
- In 2D the engine's `BattleAnimView.present` draws the whole battle panel to a canvas and puts it on screen one scanline at a time through those registers. The pictures, the HUD and the text box all move and flash together, as on the ROM.
- In 3D the mod (`lib/GoldBattle.lua`) calls `present` once per side with only that side's picture, into a 160 by 144 canvas that becomes the Pokémon's card (`sideTexture`). So the registers act inside each card only. A shake moves the picture inside its card, a flash recolours the picture, and a wave bends it by a pixel or two. The ground, the sky, the other things on the field and the HUD get nothing, so a move like Water Pulse reads as "no animation".
- The mod draws the 3D battle into one canvas (`BattleScene.render` returns `shot.canvas`), then puts it on the window with `CanvasOrientation.draw`, then draws the HUD over it (`GoldBattleHud.draw`, already replaced by the cart's cards). The cart already wraps the mod's run-time tables for other things (`VoxelBattle.installFx`, `VoxelFieldPeople`), so it can put that canvas on the window through its own shader and offset without changing the mod.
- The gym battlefields (PRs #484 and #489, plan #486) use the same path: the arena points at another map, and the foe trainer is drawn inside `BattleScene.render`. Whatever is done to the finished canvas covers the battlefield and the trainer with no extra work.

The effects that touch the whole screen, from the engine's `BgEffects.lua` and the cart's `battle/anims/Effects.lua`:

| Kind | Registers | Effects |
| --- | --- | --- |
| Shake | `scx`, `scy` | SHAKE_SCREEN_X, SHAKE_SCREEN_Y, ROLLOUT, WOBBLE_SCREEN |
| Flash | `bgp` | FLASH_INVERTED, FLASH_WHITE, WHITE_HUES, BLACK_HUES, ALTERNATE_HUES, CYCLE_BGPALS_INVERTED |
| Wave | `lyBackup` over rows $00 to $5e or $5f | WHIRLPOOL, PSYCHIC, SURF |
| Tint | all eight BG palettes on one custom palette | Dazzling Gleam (`Play.wholeBgTint`) |

The effects that work on one battler's rows (Tackle, Withdraw, Dig, Teleport, Night Shade, Double Team, Acid Armor, the fades of one Pokémon and so on) already look right in 3D, because the card is that battler. They do not change.

## What the player gets

- In a 3D battle, a move that shakes the screen shakes the whole 3D picture: ground, Pokémon, the foe trainer on a gym battlefield.
- A move that waves the screen (Water Pulse, Whirlpool, Psychic, Surf and the moves that share their scripts) bends the whole 3D picture in horizontal bands, with the same table the 2D game uses, a band per Game Boy scanline.
- A move that flashes the screen flashes the whole 3D picture: inverted colours for the inverted flashes, a fade towards white or black for the others. Dazzling Gleam tints it pink.
- The HUD cards and the text box stay still and keep their colours, so the battle stays readable.
- The 2D game does not change. With the mod's 3D-BTL OFF, or without the mod, nothing changes. No change to Gmarc's mod or to the engine's files.

## Decisions for me

1. **The HUD stays still.** On the Game Boy the HUD and the text box shake and flash too, because they are background. In 3D they are glass cards over the scene, and a text box that waves is hard to read. Proposed: only the 3D picture takes the effect.
2. **Flashes are softened.** A full inversion of a whole monitor is much harsher than of a 160 by 144 panel, and repeated flashes can be a problem for photosensitive players. Proposed: inverted flashes blend 70% towards the inverted picture, white and black fades stop at 70%. The numbers are constants I can change from the shots.
3. **An option.** FIELD FX (COMFORT): ON / OFF, default ON. OFF is today's look (effects inside the cards only). It gives a way out to anyone the full-screen motion bothers.
4. **Waves in bands, not smooth.** Each Game Boy scanline becomes a band of the 3D picture (5 pixels tall at 720p) that moves as one, with the offset multiplied by the same scale. It is the Game Boy effect at the 3D picture's size, and it matches the pixel look of the cards. A smooth sine would be a new effect that I would have to tune by eye for each move.
5. **The cards stop doing the whole-screen part.** While the 3D picture takes a shake, a flash or a whole-screen wave, the cards are drawn without it. Otherwise a Pokémon would move twice (inside its card and with the picture). One-battler effects stay in the card.
6. **The edges.** A shifted picture shows nothing beyond its border. Proposed: the shader repeats the border pixel (clamp), so a shake never shows a black bar.
7. **Vertical waves.** WHIRLPOOL and SURF aim at SCY: each scanline shows another row. In 3D the band samples the picture higher or lower by the same amount, clamped. Same rule as 2D.

## Design

- A new `compat/VoxelScreenFx.lua`, installed with the other voxel pieces from `compat/Voxel.lua`.
- **Reading the registers.** `VoxelScreenFx.read(runner)` is love-free. It answers a small table for the frame: `dx`, `dy` (from `scx`, `scy`), `flash` (from `bgp`: kind `invert`, `white` or `black` and a strength from the engine's `BattleAnimView.palVeil`), `tint` (from `Play.wholeBgTint`), and `rows` (the engine's `BattleAnimView.scanlines(bg)` when the window covers the whole screen, which is `lyStart == 0` and `lyEnd >= 0x5e` with `lcdc` SCX or SCY). It answers nil when the animation has nothing for the whole screen, which is most frames of most moves.
- **Drawing.** The cart wraps the mod's `GoldBattle.render` to know a 3D battle frame is being drawn and which battle state it is, and the mod's `CanvasOrientation.draw` to draw the finished canvas itself when `read` answered something: offset by `dx`, `dy` times the frame scale, through one shader that takes the row table as a 144 by 1 texture (updated only on frames with a wave), the flash kind and strength, and the tint. With nothing to do it calls the mod's draw untouched.
- **The cards.** A wrap of the engine's `BattleAnimView.present` (the cart already wraps it for the pink tint). While `GoldBattle.render` is running and the frame has whole-screen work, `present` gets the runner with a filtered `bg`: `scx`, `scy` zero, `bgp` identity, and no scanline window when the window was the whole screen. The runner itself is not changed, so the 2D path and the animation's logic see the real registers.
- **Falling back.** If the mod's functions are not what the cart expects, or the shader does not compile, `VoxelScreenFx` does nothing, with one log line. The battle looks like it does today.
- **Rows under the text box.** The Game Boy windows stop at row $5e or $5f, where the text box starts. In 3D the same rule holds: rows below it do not move.

### Drivers and tests

- Unit tests (love-free): `read` for a shake, each flash kind, the pink tint, a whole-screen wave and a one-battler wave (which must answer nil); the filtered `bg` given to the cards; OFF answers nil; the fall back when the mod's tables are missing.
- `voxelanims.lua` grows a list of moves (`VOXEL_ANIM_MOVE` already picks one): Water Pulse, Psychic, Surf, Earthquake, Rollout, Explosion, Dazzling Gleam and Tackle. It checks that the cart's draw ran on the frames where the 2D registers are not at rest, that it did not run for Tackle, and it saves shots at fixed frames for a sheet. The sheet also has one battle on a gym battlefield.
- A report tool lists which of the 255 moves use each whole-screen effect, so the PR can say how many moves change.

## The PRs

1. **Shake, flash and tint.** `VoxelScreenFx` with `read`, the two wraps of the mod, the card filter, the option, tests, the move report, shots. It opens with a short check that wrapping `CanvasOrientation.draw` reaches the battle frame at 1280 by 720 and at 1024 by 768, and that the camera's own motion (the mod's `BattleCam`) does not fight the shake.
2. **Waves.** The row table in the shader, SCX and SCY, the whole-screen window rule, shots of Water Pulse next to the 2D frames, zip.

## Changes while coding

- PR 1: the driver is a new one, `cart/tests/drivers/voxelscreenfx.lua`, rather than a list inside `voxelanims.lua` (which keeps its own check of the effects layer). One wild battle on Route 30: each turn the foe uses the next move of `VOXEL_FX_MOVES` (Tackle, Earthquake, Thunderbolt, Dazzling Gleam, Confuse Ray, Rollout); the first move with whole-screen frames is played again with FIELD FX off, which is the look before this work. A move that misses is played again.
- PR 1: Crystal's own hit on the player's Pokémon (`ANIM_PLAYER_DAMAGE`) shakes the whole screen on the Game Boy, so in 3D every hit the player takes now shakes the field too. That is the 2D game's behaviour, so it stays.
- PR 1: the tint is a gradient map of the picture's brightness onto the custom palette's four colours, blended at 70% (`TINT_MAX`), the same softening as the flashes.
- PR 1: `tools/screen_fx_report.lua` lists the moves by kind: 121 of the 255 moves touch the whole screen (61 shake, 90 flash, 1 tint, 8 wave; a move can be in more than one).
- PR 2: the row table is the engine's own `BattleAnimView.scanlines(bg)` (with its clamps and the $90 blank rows), read as each scanline's move on top of the whole-screen scroll. The bands sit on the GB panel's rows in the window (`Chrome.fitOrigin`), so rows $60 and below (behind the text box) never move. A window counts as whole-screen when it is aimed at SCX or SCY, starts at row 0 and ends at $5e or later; that is WHIRLPOOL and PSYCHIC (Water Pulse, Whirlpool, Psychic, Psystrike, Future Sight, Dark Pulse, Trick Room). Polished's SURF effect opens one battler's window (`setLCDStatCustoms1`), so Surf's wave stays in the card, as before.
- PR 2: the driver checks that Water Pulse, Psychic and Whirlpool have wave frames drawn by the cart, at 1280 by 720 and (Water Pulse) at 1024 by 768. `VOXEL_FX_2D=1` plays the same turns in 2D for shots side by side.
