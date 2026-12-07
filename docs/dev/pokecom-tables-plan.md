# Plan: tables in place of the Judge Machine

Written 2026-11-18 from a brainstorm (thread "Replace the Judge Machine with tables and NPCs"). I asked at 09:29 UTC to take the Judge Machine out of Goldenrod's PokeCom Center: the summary already shows every IV and EV, so the machine tells me nothing new. In its place I want tables, stools and a few people. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

This is one PR.

The plan is written on `main` at 2ee6b3f, engine gen1recomp v0.4.7.

## What was checked before planning

- **The machine on the map** (`GOLDENROD_POKECOM_CENTER_1F`, 16x8 blocks, Polished's `maps/GoldenrodPokecomCenter1F.asm` and `.ablk`): block columns 12 to 14, rows 0 to 6 (cells x 24 to 29, y 0 to 13). Rows 0 and 1 are the wall screen (`$2d $2e $2f` / `$31 $32 $33`, swapped for `$49` to `$4e` by the `MAPCALLBACK_TILES` callback once `ENGINE_JUDGE_MACHINE` is set), rows 2 to 5 the unit (all `WALL`), row 6 its shadow on plain floor (`$45 $46 $47`).
- **Its events:** sixteen `bg_event`s around the unit run `special JudgeMachine`; the engineer at (23, 10) sets the flag after `EVENT_BRED_AN_EGG` and walks away. A hidden Rare Candy sits at (24, 3) and the floating news ball at (23, 3); neither belongs to the machine.
- **The room already has the furniture.** The seating group at the bottom left is `$19 $07 $19 $07 $19` over `$1a $18 $1a $18 $1a` (block columns 5 to 9, rows 6 and 7): `$07` is a glass table (`WALL`), `$19` and `$18` hold the orange stools on `FLOOR` cells, `$1a` is floor with the table's shadow. Polished seats people on them already (Gramps at (18, 13), the Matron at (12, 14)).
- **The cart's code for the machine:** `cart/runtime/JudgeMachine.lua` (245 lines), `cart/runtime/ui/Judge.lua` (331), the row in `cart/main.lua`, the entry in `Specials.ELSEWHERE`, the `judge_ui` cache stage (`src/polished/CacheFormat.lua`, `Graphics:extractJudgeUi`, the `judgeUi` group in `tools/make_polished_manifest.py` and the manifest), the tabs of `ui/ExtrasBar.lua` (the Judge is their only user), `tests/polished_cart_judge_test.lua`, the `judge.lua` driver and part 6b of `goldenrod.lua`.
- **The summary's IV/EV page** shows the six IVs, the Hyper Training mark and the six EVs with their total. With EVs Off it hides the EVs, where they do nothing.
- **The cart already edits maps when the data is routed:** blocks (`Annex.lua`, `Rogue.lua`), bg events (`Annex.lua`, `Bed.lua`) and objects (`GoldenrodPeople.lua`, which already adds Mr. Hyper's brother and Mr. Efficient to this map at (31, 8) and (31, 6)).
- **3D:** `cart/runtime/voxel/pokecom_center.lua` pins this tileset's tiles and `compat/VoxelSeats.lua` lifts an object that starts on a stool. The thread "Fix Goldenrod's PokeCom Center in 3D" is fixing the tables, stools and planters of this room now.
- **Not checked:** the block pictures themselves (I read ids and collision, not the art), so the exact stool cells on the left of each table; what the news ball looks like once the screen is gone; nothing was run.

## Starting decisions

1. **The Judge Machine goes, whole.** The unit, the wall screen, its sixteen bg events, the map callback, the engineer's script and everything in the cart that exists only for it (the list above). No option keeps it. There are no players yet, so no save is migrated.
2. **The furniture is the room's own.** The freed corner gets the same group as the bottom left, so the room reads as one design and no new art is needed:

   | Row | Columns 12 to 14 today | After (columns 10 to 14) |
   |---|---|---|
   | 0 | `2d 2e 2f` | `1c 1c 1c 1c 1c` (plain wall, as columns 10 and 11) |
   | 1 | `31 32 33` | `0d 0d 0d 0d 0d` |
   | 2 | `35 36 37` | `01 01 01 01 01` |
   | 3 | `39 3a 3b` | `19 07 19 07 19` |
   | 4 | `3d 3e 3f` | `1a 18 1a 18 1a` |
   | 5 | `41 42 43` | `01 01 01 01 01` |
   | 6 | `45 46 47` | `01 01 01 01 01` |

   Two glass tables at cells (22-23, 6-7) and (26-27, 6-7), with stools beside and below each. Column 15 stays floor: Mr. Hyper's brother and Mr. Efficient keep their cells and the way to them.
3. **The wall is plain.** I leave the big screen out instead of keeping it lit with nothing under it. The news ball and the hidden Rare Candy stay where Polished put them; the candy's cell becomes floor in front of the wall and is still found with A.
4. **Four new people, seated, who only talk.** Each says one thing about a feature of mine that the game does not explain elsewhere. No gifts, no services, no daily state (I chose this on the card at 09:33 UTC over a training corner and a daily gift).
5. **The engineer is one of the four.** He stays in the room, sits at a table and tells the joke: he wanted a computer the size of a room, and now the numbers are on the summary. His egg check, his walk and `ENGINE_JUDGE_MACHINE` are no longer used.
6. **The Rocker sits too.** Polished's Rocker stands at (21, 6), which is now between a stool and a table; he moves one cell left onto the stool at (20, 6), facing right, with his line unchanged.
7. **The lines are mine, in the cart's file, in English** (18 characters a line). First drafts, to be fitted while coding:
   - *Engineer* (SPRITE_ENGINEER, at the first table): "I meant to build a Judge Machine. A computer the size of a room! / Then somebody put every stat's potential and effort right on the summary. / So now I sit here. The stools are nice."
   - *Scientist or Super Nerd* (first table): the DexNav: what it lists on a route and that a seen Pokémon can be called.
   - *Lass or Teacher* (second table): the missions board in every Center and the AGENDA on the Pokégear.
   - *Cooltrainer* (second table): REMATCH in OPTIONS, if its PR is on `main` when this is coded; otherwise SELECT's quick item.
8. **Cap the coder sits there too** (asked at 09:37 UTC), as Rangi's team stands in the office next door. A fifth person at the second table, on a sprite Polished barely uses so he reads as nobody else: `SPRITE_SILPH_EMPLOYEE` (six uses, all in and around Saffron City) unless I pick another; not the rival's `SPRITE_PALMER`. First draft: "Hey! I'm Cap. / Not the rival! Well, that's also me. I'm the coder. / I'm the one who made Gleaming Crystal. / If you find a bug, come and tell me. I'll say it's a feature. / Thanks for playing!"
9. **The lines do not depend on options.** A hint about a feature that is off still reads as a tip (the REMATCH line says where to turn it on).
10. **3D uses what the room already has.** The new blocks are the same tiles as the left group, so the other thread's fix covers them. This PR removes the pins and props that only the machine and the screen used, and checks that the seated people are lifted onto their stools.
11. **The docs follow.** `cart/README.md` (two table rows and the drivers' paragraph), `docs/dev/cart-seams.md`'s note, and `docs/playtest.md` if it has a Judge row. The phase plans and `extras-plan.md` are history and stay as written; `extras-plan.md` gets one line saying the Judge was removed by this plan.

## How it is built

- **`cart/runtime/PokecomTables.lua`** (new), applied when the data is routed, on the map's def: writes the 35 blocks of decision 2, drops the bg events whose script is the machine's, drops the `MAPCALLBACK_TILES` callback, rewrites the engineer's object (cell, facing, one `jumptextfaceplayer`-style line, no event flag), moves the Rocker, and adds the four new objects the way `GoldenrodPeople` adds its own. It holds the five lines.
- **Removed:** `JudgeMachine.lua`, `ui/Judge.lua`, their row in `main.lua`, the `Specials` entry, the `judge_ui` stage and its manifest group (the cache format's version goes up), `ExtrasBar`'s tabs and the two icons only the Judge used, the unit test and its line in `scripts/test.sh`, the `judge.lua` driver.
- **Seats:** the seat cells are read off the left group (a stool is a `FLOOR` cell whose tiles are the stool's), not typed by hand, so a wrong guess about the left column fails a check instead of seating someone on the floor.

## Tests

- Unit test `polished_cart_pokecom_tables_test`: the block grid after the edit, no bg event and no callback left for the machine, every seated object on a stool cell, every floor cell of the room still reachable from the door, Mr. Hyper's brother and Mr. Efficient reachable, the hidden Rare Candy reachable.
- `goldenrod.lua` part 6b becomes: walk to the tables, talk to the five (each line shown), talk to the Rocker, pick up the hidden Rare Candy. `goldenrod12.lua` (the brother and Mr. Efficient) runs unchanged.
- Captures in 2D and in 3D (the voxel driver) of the corner before and after, for my review.
- `tools/audit.sh` and the text audit on the new lines.

## Risks

- **Two threads on one map.** The 3D fix for this room is open now. This PR is coded from `main` after that one merges and does not touch the tables' or stools' shapes.
- **The left stools.** If the stool next to a table's left side is not where the ids suggest, the Rocker's and one new person's cells move by one; the unit test catches it.
- **The news ball** may look odd next to a plain wall. If it does, the captures will show it and I decide then whether it goes too.

## Changes while coding

- **The seats.** Block `$19` has a stool in each cell of its left column and `$18` one in each cell of its top row (the tileset's metatiles), so the six sit at: the Rocker (20, 6) and the engineer (24, 6) beside the first table, the hint about the DexNav (22, 8) below it; the hint about the missions (28, 6) beside the second, the hint about REMATCH (26, 8) and Cap (27, 8) below it. The driver checks every seat is drawn with the same tiles as the stool Polished's Gramps sits on.
- **The sprites.** The DexNav hint is a Scientist, the missions hint a Teacher and the REMATCH hint an Ace Trainer (Polished has no Cooltrainer sprite by that name). REMATCH is on `main`, so its line is the one used.
- **Cap's colour.** I asked at 10:04 UTC for his coat in another colour than the employees' grey: the object carries `PAL_OW_AZURE`. On this sprite the palette colours the collar and the tie (the suit is drawn black), so the change is small but visible.
- **No cache bump.** Nothing reads `judge_ui.lua` any more, and a cache that still has it stays valid, so the stage is removed without raising the format's version (no re-import for nothing). The 24 symbols only that stage used are out of the manifest.
- **3D.** The Judge Machine's desk prop (`pokecom_machine`) is gone; the pins are shared with the trade corner and stay. The voxel driver has a new place, `goldenrod-center-corner`.
- **One block right, and no news ball** (asked at 10:26 UTC, after playing #492): the group moved from block columns 10-14 to 11-15, so it meets the right wall instead of leaving an empty strip there, and every seat moved two cells right (the Rocker to (22, 6)). The floating news ball over the old screen is gone. Mr. Hyper's brother and Mr. Efficient (CASUAL) keep their cells in column 15, now among the stools; the unit test checks they can still be talked to.
- **Rugs and plants** (asked at 12:18 UTC): small palms against the wall's foot at block columns 11, 13 and 15 (column 12 keeps the plain foot for the hidden Rare Candy) and a rug under each table (row 5, columns 12 and 14). The tileset has neither drawing in one block, so `Tilesets.EXTRA_BLOCKS` adds two blocks made of halves of its own: `$58` is `$0d`'s top (the wall's foot) over `$15`'s bottom (the small palms), and `$59` is the door mat (`$02`'s bottom) moved up over plain floor, with FLOOR collision so it is never a warp carpet. No new tile or pixel; the conversion's version goes to 8.
- **Big palms and one big rug** (asked after playing #497): the small palms looked wrong beside the big ones, so every palm in the room is a big one now. Against the back wall, `$58`/`$5a` put the wall's foot over the big palm's leaves (`$14`, and `$16` at the right end) and `$59`/`$5b` its pots over plain floor (block rows 1 and 2). On the bottom wall, the two small palm blocks (`$15`, block columns 12 and 14 of row 7) become `$14` and `$16`. The two rugs are one wide rug (`$5c` `$5d` `$5e`, row 5, columns 12 to 14). Stacking the mat twice drew two rugs, so the rug's two middle tile rows are composed tiles: pixel rows of the mat's own tiles (its checks and stripe, then a plain field, then a stripe and the checks again), kept in the source tileset's `composed` list from `Tilesets.COMPOSED_BASE` up and pasted row by row when the sheet is built. Still no new pixel. The conversion's version goes to 10.
- **`ENGINE_JUDGE_MACHINE` and `EVENT_JUDGE_MACHINE_ENGINEER`** are Polished's flags and stay in its constants; nothing sets or reads them now.
