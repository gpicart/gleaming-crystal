# Plan: Polished's battle animations

Written 2026-11-16 from a brainstorm. I asked at 19:10 UTC whether Polished's animations can be brought over. After the brainstorm I chose, on a card at 19:14 UTC, "all of it, in stages". No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

This is five PRs. Sizes are relative (small, medium, large), not calendar time.

The plan is written on `main` at 32f4137, engine gen1recomp v0.4.7.

## What was checked before planning

- **Today the cart plays Crystal's animations.** The engine fills `data.gen2BattleAnims` from the Crystal cache's `battle_anims.lua`. Polished's 81 moves with no Crystal script borrow one through `cart/runtime/battle/MoveAnims.lua` (PR #303): Aqua Jet plays Waterfall's.
- **The engine's player is open to a cart.** `src/battle/gen2/AnimRunner.lua` dispatches decoded rows through `AnimRunner.COMMANDS`, objects through `AnimObjects.FUNCTIONS` and background effects through `BgEffects.EFFECTS`. All three are exported tables keyed by name. The runner takes its data as an argument (`AnimRunner.new({ data = ... })`), and `BattleState` builds one runner per animation, so a cart can hand it another dataset for one animation and leave the next one on Crystal's.
- **What Polished 3.2.3 has that Crystal does not** (Polished source at tag v3.2.3 against pret/pokecrystal):

  | | Crystal | Polished |
  |---|---|---|
  | Animation scripts | 282 | 298 |
  | Objects | 188 | 317 |
  | Graphics sheets | 41 | 81 |
  | Object functions | 80 | 101 |
  | Framesets | 185 | 250 |
  | OAM sets | 216 | 283 |
  | Background effects | 54 | 56 |
  | Custom palettes | 0 | 56 |

- **The script format differs.** Polished removed 14 commands (the `if_param`, `if_var` family, `keepsprites`, `minimize`, the unused ones) and added 10: `statloop`, `jumpif` (33 uses), `jumpvar` (8), `setobjpal` (164), `setbgpal` (16), `clearopponenthud` (2), `checkcriticalcapture` (2), `clearsprites` (1), `hiobj` (0), `jumpand` (0). The opcode numbers moved, so the engine's script reader cannot read Polished's table.
- **The 80 object functions Polished shares with Crystal were rewritten.** `BattleAnimFunction_Ember` has a different jumptable from Crystal's `BattleAnimFunc_Ember`. They may or may not move an object the same way; this plan assumes nothing and measures each.
- **21 object functions are new:** `HIDDEN_POWER_FAST`, `PAUSE_THEN_RUSH`, `ROCK_TOMB`, `POWER_GEM`, `BUBBLE_SPLASH`, `MOON`, `POKE_BALL_BG`, `AIR_CUTTER`, six `RADIAL_MOVE_OUT` variants, `POWER_UP`, `ROOST`, `LAST_RESORT`, `DARK_PULSE`, `SPIRAL_DESCENT_FAST`, `RADIAL_MOVE_IN`, `NIGHT_SLASH`. Three background effects are new: `SHAKE_MON_X`, `SHAKE_MON_Y`, `CYCLE_OBPALS_GRAY_AND_YELLOW_FULL_SHIFT`.
- **Palettes.** 99 of the 298 scripts use `setobjpal` or `setbgpal` with one of Polished's 56 custom palettes (`gfx/battle_anims/custom.pal`). The engine's view (`src/ui/gen2/BattleAnimView.lua`) resolves an object's palette in one method, `objPalette(name, battle)`, which a cart can wrap. `setbgpal` is used by about four scripts: three tint the user's picture and one paints all eight background palettes pink.
- **The manifest is half ready.** `tools/rom_manifest_polishedcrystal.json` already lists the 77 `AnimObj*GFX` sheets. It has none of the animation constant orders (objects, functions, framesets, OAM sets, background effects, palettes).
- **The real ROM runs headless in the cloud** (`tools/mgba/pyboy_emu.py`), with OAM readable every frame.
- **Not checked:** nothing was run. How the animation sound commands map to the cart's audio, how `setbgpal` can reach the battler pictures through the view, and how to start one given animation in the ROM without playing a whole battle are in "To confirm while coding".

## Starting decisions

1. **Everything, in stages** (my card): the 81 moves that play a borrowed animation first, the classic moves after, the animations that are not moves last.
2. **No option.** Polished's animation is the game's animation. This matches how the cart treats Polished's maps, text and screens.
3. **A move never loses its animation.** An animation is played from Polished's data only when every piece it needs is in place: each command, object function, background effect and palette its script reaches, through its calls and jumps. Otherwise that move keeps what it plays today (Crystal's script, or the alias of PR #303). The check is made once at load, per script, and the list of what is still on the fallback is printed by a tool.
4. **Measured against the ROM, not judged by eye.** Each animation is compared frame by frame with the real ROM's sprite table before it is switched on. An animation that does not match stays on the fallback.
5. **Nothing derived from the ROM is committed.** The animation data goes to the cart's cache at import, as maps and Pokemon do. The reference frames from the ROM are generated locally by a tool and are not committed.
6. **The engine is not edited.** New commands, functions and effects are entries the cart adds to the engine's tables under its own names; the view is wrapped where it must draw a palette it does not know.
7. **Not for 1.0 by default.** I was told this should not block the release: the aliases already cover the gap. Each PR leaves the game shippable, so the release can be cut after any of them.

## The work

### PR 1: extraction and the comparison net (large, no visible change)

- `tools/make_polished_manifest.py` adds the animation constant orders and the labels of the animation tables to the manifest.
- `src/polished/BattleAnims.lua`: reads from the Polished ROM the script pool (with Polished's command table and sizes), the move and `ANIM_*` id tables, objects, framesets, OAM sets, the 81 sheets and the 56 custom palettes. It writes them to the cart's cache as a dataset of its own, in the shape the engine's runner already reads. The cache version goes up, so everyone re-imports once.
- `tools/rom/anim_frames.py`: plays one animation in the real ROM and writes the sprite table of each frame, for the player's turn and the enemy's.
- `tools/anim_compare.lua`: steps the same animation in the engine's runner with the cart's dataset and reports the first frame that differs. Its summary is the worklist for PRs 2 to 5: per script, "matches", "differs at frame N" or "needs X".
- Unit tests on the reader with hand-written script bytes (no ROM): every command's size, branch targets, the wait rule.

### PR 2: the player and the first animations (large)

- `cart/runtime/battle/anims/`: Polished's commands (`jumpif`, `jumpvar`, `statloop`, `setobjpal`, `clearsprites`, `hiobj`, `jumpand`), the readiness check of decision 3, and the wrap on `BattleState` that hands the runner Polished's dataset for a ready animation.
- Object palettes: a wrap on the view's `objPalette` that answers Polished's custom palettes and the per-object palette changes.
- For each shared object function: if the comparison shows the engine's function matches Polished's, the Polished name maps to it; if not, the Polished version is ported under its own name.
- Switched on in this PR: the moves among the 81 whose scripts need none of the 21 new functions.
- `docs/dev/cart-seams.md`: the new rows, each with the hook that would retire it.

### PR 3: the new functions and the rest of the 81 (large)

- The 21 new object functions and the 3 new background effects, ported from Polished's assembly, each with a unit test on its motion and the frame comparison.
- The rest of the 81 moves switched on. `MoveAnims.ALIASES` keeps only the rows still needed as a fallback.

### PR 4: the classic moves (large)

- The 170-odd moves both games have. Mostly the result of PR 2's function work plus whatever the comparison still reports; Polished recoloured and retimed many of them.
- `setbgpal` for the user's picture tint, if the view allows it (see "To confirm"); otherwise those scripts stay on the fallback and are listed.

### PR 5: the animations that are not moves, and the leftovers (medium)

- Stat changes (`statloop`), status, weather, held items, and the ball throw with `checkcriticalcapture` and `clearopponenthud`. The ball throw is touched by the cart's `battle/Balls.lua`, so it goes last and alone.
- The final fallback list in `docs/dev/`, with the reason for each row, and the removal of aliases nothing uses.

After each PR from 2 on, a zip named with that PR's number goes to me.

## Tests

- **Unit, per PR:** the reader, each new command, each ported function, the readiness check (a script reaching a missing function is not ready; one reaching it only through a branch is not ready either), the palette wrap.
- **Frame comparison:** the gate for switching an animation on (decision 4). It needs the ROM, so it runs locally, not in CI.
- **Drivers:** a new `anims` driver plays a sample of switched-on moves in a battle and checks that the runner used Polished's dataset and ended. The battle drivers that exist are rerun per PR for the area they touch.
- **Full battery:** by the project's current rule, not during my playtest until he says.

## Risks

- **The shared functions are the unknown.** If most of the 80 differ, PR 2 and PR 4 grow, because each differing one is a port. The comparison in PR 1 gives the count before any of that work starts; the count is reported to me before PR 2.
- **A re-import for everyone** at PR 1 (cache version). It takes the usual import time, once.
- **Timing.** An animation that matches the sprite table can still differ on screen where a background effect is involved; background effects are compared on the values they write (scroll, palettes bytes), not on sprites.
- **Scope during the playtest.** This changes every battle I play. The fallback limits the damage to "an animation looks wrong", never "the battle stops".

## To confirm while coding

- **Starting one animation in the ROM.** The plan assumes the tool can set the animation id and call the ROM's own player from a battle already on screen. If not, it plays real turns with the move in the first slot, which is slower but known to work (`tools/mgba/battle.py`).
- **Sound.** Animation scripts name sound effects by number. Whether Polished's numbers all resolve through the cart's audio is not checked; an unresolved one plays nothing and is listed.
- **`setbgpal` on the battler pictures.** The view draws the pictures with the engine's palettes. If a tint cannot be applied from a wrap, those four scripts stay on the fallback.
- **Tile budget.** The engine's runner stops loading sheets at 79 tiles, Crystal's limit. Polished's limit and its larger sheets (Aqua Jet's is 14 tiles tall) are checked in PR 1; if it differs, the cart's loader carries Polished's number.
- **Mods that draw the battle** (the 3D mode's `compat/VoxelBattle.lua`): checked in PR 2 with the voxel driver.

## Order with the other work

Independent of MOVESETS, the Pokedex port and the move info screen. It touches `battle/MoveAnims.lua` and adds `battle/anims/`; phase 38's refactor PRs that move files under `cart/runtime/battle/` go first if one is open at the time. Coding is a separate thread.

## Changes while coding

PR 1 (2026-11-16):

- **The orders are not under `constants`.** The manifest's animation orders (objects, functions, framesets, OAM sets, BG effects, graphics, the three palette lists, the `ANIM_*` ids) are in a top-level `battleAnims` key. The cart merges the cache's `constants` over the engine's, and the engine's runner reads Crystal's `battleAnim*Order` there for Crystal's scripts: Polished's lists in the same keys would have broken every animation played today.
- **Five of the "new" commands are renames.** `jumpif`, `jumpvar` and `jumpand` run Crystal's `if_param_equal`, `if_var_equal` and `if_param_and` code; `clearsprites` sets the flag Crystal's `keepsprites` sets; `hiobj` is `obj` with an object id past 255. The reader decodes them under Crystal's names. The commands Crystal really lacks are five: `statloop`, `checkcriticalcapture`, `clearopponenthud`, `setbgpal`, `setobjpal`.
- **The dataset uses the engine's spelling** of Polished's names (`ANIM_OBJ_X` is `BATTLE_ANIM_OBJ_X`, `BATTLEANIMFUNC_X` is `BATTLE_ANIM_FUNC_X`, ...), with Polished's `PURSUIT` and `ANIM_OBJ_B0` as Crystal's `BETA_PURSUIT` and `BATTLE_ANIM_OBJ_B0`. A shared name reaches the engine's entry; the comparison says whether that entry behaves like Polished's.
- **`cart/runtime/battle/anims/Commands.lua` and `Runner.lua` are written in PR 1**, because the comparison cannot run Polished's scripts without them. Nothing in the game installs them yet; PR 2 does.
- **The runner itself differs from the ROM in five places**, all found by the comparison and fixed on the one runner that plays a Polished animation (`Runner.polish`), never in the engine's tables:
  1. `anim_loop` runs its body once more in the engine than in the ROM (the engine jumps back on the pass that sets the counter without testing it). Hypnosis draws four waves instead of three. This is in the engine, so Crystal's animations in today's game have it too; the cart leaves those alone. (Changed after PR 4, 2026-11-16, at my go-ahead to take the recommended options: the cart's loop now holds for Crystal's animations too, since Crystal's DoBattleAnimLoop is the same code.)
  2. The 40-sprite limit: the ROM stops the object pass as soon as the 40th sprite is written; the engine runs one more object's function first.
  3. Rollout writes the first object's Y offset before the objects draw in the ROM, after in the engine.
  4. Polished's `anim_clearobjs` clears all ten objects (Crystal's clears 6 2/3, which the engine keeps on purpose).
  5. The enemy-side Y nudge is for Psystrike and Fresh Snack in Polished, Kinesis, Softboiled and Milk Drink in Crystal.
- **Each animation is played with three params** (`wBattleAnimParam` 0, 1 and 2), not one: Solar Beam's charge, Curse's Ghost version and Pursuit's switch-out are only reached with a param.

PR 2 (2026-11-16):

- **Six functions differed, not five.** With Bubble, Surf, Leech Seed, Petal Dance and Spikes ported (`cart/runtime/battle/anims/Functions.lua`), Pursuit's switch-out object (`BETA_PURSUIT`) showed up: like Bubble, Polished's falls through into its first move on the frame it starts, where the engine's waits a frame. Leech Seed and Spikes share one cause: Polished's arc takes the sine of VAR2 before it counts down. Surf's wave top is a one-byte sum in Polished. After the six ports, every one of the 1422 runs that need nothing new matches the ROM (it was 1384 of 1422).
- **The readiness check is `cart/runtime/battle/anims/Ready.lua`**, shared by the game and `tools/anim_compare.lua`. For the game it also counts what the view does not draw yet: `setbgpal`, and `setobjpal` on slots 8 and 9 (the battlers' pictures). Those scripts stay on the fallback until PR 4.
- **Switched on: 45 of the 81 moves.** The other 36 need one of the 21 new functions or the 3 new BG effects (PR 3), and five of them also tint a picture (PR 4). `tools/anim_fallback.lua` prints the list with the reason for each move.
- **Palettes last for one animation.** In Polished's ROM a `setobjpal` stays in wOBPals1 until the next `CGB_BATTLE_COLORS` layout (the move menu, a switch), so it can tint the damage shake that follows; in the cart it lasts for the animation that set it. The colours themselves are Polished's (`CustomBattlePalettes`, `BattleObjectPals`); the comparison still does not check colours.
- **Sound.** A Polished runner reads sound ids in Polished's order (the cache's `audio.sfxOrder`); the cart's audio registers every Polished effect by its own label, so the names resolve.
- **The 3D mode** (`compat/VoxelBattle.lua`) does not touch the animation view; nothing to change.

PR 3 (2026-11-16):

- **20 of the 21 new functions are ported** (`Functions.lua`), and the 3 new BG effects (`Effects.lua`). `MOON` is left for PR 5: it is the same code as the ball throw's `POKE_BALL_BG` (Moonlight is a classic move and no script of the 81 reaches it). Bubble Splash showed one more difference from the engine's code it shares with Rock Smash: `BattleAnim_ScatterHorizontal` masks PARAM to its radius only on the leftward branch.
- **Dynamic framesets.** Polished's `BattleAnimOAMUpdate` turns the sprites of its last four framesets (from `BATTLEANIMFRAMESET_BUG_BUZZ` on) by the struct's VAR3: flip, priority and a tile offset, so one sheet draws eight directions (Bug Buzz, Poison Jab, Night Slash, Sucker Punch, the radial functions). `Runner.polish` does it on the runner's own `getFrame` and `initBuffer`.
- **Result:** 1680 of the 1686 runs that finish in the ROM match on every frame. The 6 that do not are Astonish: after `anim_clearobjs` the ROM spawns the second battler object in the second struct and the engine in the first. Astonish stays on its alias (`Play.DIFFERS`).
- **Switched on: 74 of the 81.** On the fallback: Astonish (above), and six that tint a picture (`setbgpal`, or `setobjpal` on slots 8 and 9): Dazzling Gleam, Facade, Flare Blitz, Gyro Ball, Iron Head and Scald (PR 4).
- **`MoveAnims.ALIASES` keeps all its rows.** A move switched on still needs its alias when the cache has no Polished animation data (an import older than v33), so the rows stay as the fallback.
- **Not drawn:** the OAM priority bit (Dark Pulse's upper rings behind the mon). The engine's view draws every object in front; the comparison checks the bit, the screen does not show it.

PR 4 (2026-11-16):

- **Every move is switched on** (`Play.stage`). 253 of Polished's 255 move animations play from Polished's data; each matched the ROM in PR 3's comparison, which already ran every move. The two on their fallback are Astonish (it differs, PR 3) and Dazzling Gleam, the one script that recolours the HUD and the text box (`setbgpal` on palettes 2 to 7), which the view does not tint.
- **The pic tint.** `setbgpal` and `setobjpal` on `PAL_BATTLE_BG_USER` and `_TARGET` (resolved by the turn), and `setbgpal` on `PAL_BATTLE_BG_PLAYER` and `_ENEMY`, put a custom palette on a battler's pic (`runner.picTint`). On USER and TARGET the ROM also writes the battler's object palette (`PAL_BATTLE_OB_PLAYER` or `_ENEMY`), and so does the cart. The view draws it through `BattleState.drawPic` and `cachedMonColors`, wrapped in a late row so the tint wins over the colour variation and the forms. Like the object palettes, the tint lasts for the animation that set it; Polished's `PAL_BATTLE_BG_TYPE_CAT` (the move info box behind the player's pic) is not tinted.
- **The after-animations** (the damage shake, the stat arrows, the status animations) are still Crystal's: they are `ANIM_*` ids, which are PR 5.

PR 5, first half (2026-11-16):

- **The `ANIM_*` animations play Polished's scripts** when Polished has one and it is ready (`Play.chooseIds`): the damage shakes, the miss, the status animations (sleep, burn, poison, sap, freeze, paralysis, confusion, attraction, curse), sandstorm and hail, the send-out and the return. 26 of Polished's 27 ids play; each matched the ROM in PR 3's comparison, which ran them all. The ball throw stays on Crystal's for the second half. The ids Polished has no script for (`ANIM_WOBBLE`, `ANIM_IN_NIGHTMARE`, `ANIM_IN_WHIRLPOOL`, the Crystal stat after-anims) keep Crystal's.
- **Polished's stat change animation.** Polished plays `ANIM_STAT_UP` or `ANIM_STAT_DOWN` before the line of every stat change (`PlayStatChangeAnim`, engine/battle/stats.asm), on the side whose stat changed, with the stat as the param and the stages changed in `wChangedStat` (the arrows loop once per stage; the colour is the stat's). Crystal instead plays `ANIM_ENEMY_STAT_DOWN` or `ANIM_WOBBLE` after a stat-lowering move. The cart now does Polished's: a wrap on `BattleState.advanceQueue` holds a "stage" event at the head of the queue while its animation plays (the way the faint slide does), and a wrap on `afterAnimFor` drops Crystal's stat after-anim. Not while a send-out is due or another animation runs, and none with BATTLE SCENE off (`CheckBattleEffects`).

PR 5, second half (2026-11-17):

- **The ball throw plays Polished's script.** Polished draws the thrown ball from the ball's own sheet (`AnimBallObjGFX`, the 25 `gfx/battle_balls/*.png` the import already writes) in two halves: the ball in `PAL_BATTLE_OB_RED`, loaded with the ball's two item colours, over a white half in `PAL_BATTLE_OB_GREEN` (`LoadBattleAnimGFX.GetBall`). `Play.ballThrow` points `BATTLE_ANIM_GFX_POKE_BALL` at the ball's sheet for each throw and gives the runner the two palettes; no new import. The script's tests read Polished's values: -1 for a ball a trainer blocked, `MASTER_BALL` (4) for the Master Ball's sparkle. `anim_checkcriticalcapture` reads the critical roll the cart's `battle/Balls.lua` already makes. Ported: `POKEBALL` (Crystal's plus the critical capture's sideways shake, rows 12 to 15), `POKE_BALL_BG`, and `MOON` (Strength's code).
- **Checked against the ROM** with a throw played in the ROM (PyBoy, `wCurItem` and `wBuffer2` set) and the same throw in the game, sprite by sprite: a Great Ball (frames 1 to 288 match, until the two catch rolls differ), a critical capture (1 to 375), a Master Ball (every frame logged) and a blocked ball (every frame).
- **Sprite priority.** The view draws the OAM in order, each sprite over the last; the Game Boy shows the lower OAM index in front. The throw showed it (the white half covered the ball), so a Polished runner's OAM is now handed to the view last to first (`Play.inPriority`). Crystal's animations keep the engine's order.
- **What stays on the fallback, final:** `docs/dev/polished-anims-fallback.md` (written by `tools/anim_fallback.lua`). Two moves, Astonish (differs from the ROM) and Dazzling Gleam (recolours the HUD). Every `ANIM_*` Polished has plays; the ones the battle asks for and Polished has no script for (`ANIM_WOBBLE`, `ANIM_IN_NIGHTMARE`, `ANIM_IN_WHIRLPOOL`, `ANIM_ENEMY_STAT_DOWN`, `ANIM_PLAYER_STAT_DOWN`, `ANIM_SHAKE`) keep Crystal's.
- **`MoveAnims.ALIASES` stays whole.** Every row is still the fallback for a cache older than v33, so none is unused.

After the plan (2026-11-17):

- **Astonish matches the ROM.** The cause was not the object code: `anim_battlergfx_1row`/`_2row` write their two tile-dict entries after the first free one with no bound check. Astonish loads two sheets and the battlers twice, so the second write runs past `wBattleAnimTileDict` (5 entries) into the first object struct (`ANIM_GFX_ENEMYFEET` in its INDEX, the tile in its OAMFLAGS). That struct then counts as taken, so the next object goes into the second one, and it deletes itself that frame. `Runner.overflowBattlerGfx` does the same on a Polished runner. With it all 1686 runs that finish in the ROM match on every frame, and `Play.DIFFERS` is empty.
- **Sprite priority for every animation.** The last-to-first draw of PR 5 now wraps `BattleAnimView.drawObjects` itself (row `AnimPriority.apply`), so Crystal's animations (the ids Polished lacks, and every animation with a cache older than v33) draw the lower OAM index in front too.
- **Dazzling Gleam stays on its fallback.** Its script sets all eight BG palettes (the pics, the HUD and the text box) to one pink palette. The panel is drawn with many palettes and plain colours, and nothing in the engine can recolour it as a whole, so the move keeps its alias. It is the one move left (`polished-anims-fallback.md`). **Since 2026-11-18 it plays Polished's script too** (gpicart's playtest: the alias showed no animation): while all eight BG palettes hold the same custom palette, the view draws the panel and the pics with `GbcPalette.customRamp` set to it (`Play.wholeBgTint`), so nothing is on the fallback any more.

## PR 1 results

Measured on 2026-11-16 with `tools/rom/anim_frames.py` and `tools/anim_compare.lua` (the frames and the full report are ROM-derived and stay outside the repository).

- **Read from the ROM:** 255 move scripts and 27 `ANIM_*` scripts (491 scripts and sub-scripts in the pool), 317 objects, 250 framesets, 283 OAM sets, 78 sheets, 56 custom palettes.
- **Runs:** 282 animations x 2 turns x 3 params = 1692. 1384 match the ROM on every frame (the ten object structs, every sprite, and wBGP, wOBP0, wOBP1, hSCX, hSCY). 38 differ. 264 reach something the engine has no entry for (the 21 new object functions and the 3 new BG effects). 6 are the ball throw, which the ROM did not finish without a ball set up (PR 5).
- **Per animation:** 230 of 282 match in every turn and param. 44 need a new function or BG effect. 7 differ: Spikes, Toxic Spikes, Surf, Bubble Beam, Leech Seed, Petal Dance and Pursuit (param 1). 1 (the ball throw) is not measured.
- **The 80 object functions both games have:**
  - 65 move every object exactly as Polished's do, on every frame reached.
  - 5 differ: `BUBBLE`, `SURF`, `LEECH_SEED`, `PETAL_DANCE`, `SPIKES`. These are the ports PR 2 makes.
  - 8 are never used by Polished (no script spawns an object that runs them): `THROW_TO_TARGET`, `RAZOR_WIND`, `ABSORB_CIRCLE`, `SKY_ATTACK`, `LOCK_ON_MIND_READER`, `BATTLE_ANIM_OBJ_B0`, `PSYCH_UP`, `COTTON`.
  - 2 are only reached by the ball throw: `POKEBALL`, `POKEBALL_BLOCKED` (PR 5).
- **Not compared yet:** the colours the palette commands set, the sounds, and the per-scanline BG effects (the wave ones); PR 2 and PR 4 add them where the view draws them.

