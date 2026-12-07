# Plan: the house's fenced yard

Written 2026-11-18 from a brainstorm. In 3D, the strip south of my house in Cherrygrove looked like a parade: the honey tree, Polished's Pokefan and her Pidgey, four Pokemon from my boxes and the Day Care's granny, all on one row. The Day Care already moved to a second basement (#552). I asked for the rest to live in a yard of its own: a separate map with a fence, with the Pokemon and the berries inside, and with the Pokemon walking around. The brainstorm offered a back door in the house or a gate in town; I chose the back door, and four Pokemon. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

Two PRs. The plan is written on `main` at 8a0bd17.

## What was checked before planning

**The row cannot be fixed in place.** The strip is rows 12 to 15 of the town: row 12 is the street, row 15 the garden's plots, row 14 the walkway they are picked from. Everything else lands on row 13 (`HouseLot.CELLS`, `HoneyTree.CELL`), next to Polished's two objects at (25, 13) and (26, 13).

**An outdoor map of the cart's is not new.** `CART_TRIAL_ISLE` is one (`Rogue.lua`, from `LUCKY_ISLAND`), and the gym battlefields are cart maps drawn in 3D from their gyms' blocks. `OrangeGyms.newMap` copies the template's tileset, palettes, environment and landmark, and the song follows (`Audio.cartMapSongs`).

**The 3D shapes are per tileset, not per map.** Gmarc's mod keys its shapes by the tileset record's id (`compat/Voxel.lua`), and `voxel/johto_traditional.lua` already pins Cherrygrove's trees, fences, rails, walls, roofs and signs. A yard made from `CHERRYGROVE_CITY` with blocks that tileset already has gets its 3D shapes with no new voxel work. What is not known until it is seen: whether the house's 3D model (`voxel/HouseScan.lua` scans the cache's maps at boot) also covers a house drawing on a map the cart makes afterwards. That is the first thing PR 1 checks.

**A walking icon needs a small trick.** The lot's Pokemon are `SPRITE_MON_ICON` objects with `SPRITEMOVEDATA_POKEMON`: on the engine that row stands and bounces between the icon's two frames, with a fixed facing (`Npc.lua`, `bouncing`, `FIXED_FACING_MOVE`). `SPRITEMOVEDATA_WANDER` walks but expects a sheet with four facings, which an icon is not. The cart already wraps `World:pooledNpc` for these objects (`MonIconObjects.lua`); there it can give the built NPC the walk pattern and a radius while it keeps the bounce and the fixed facing. The engine's wander already refuses walls, other objects, warps and cells outside the radius (`wanderVerdict`). No engine file changes.

**A warp on a room's north wall already exists.** The room's staircase is the cell (1, 0) of its north wall, entered by stepping up into it. A back door is the same kind of cell.

**Not checked: the look of the back door.** I could not look at `TILESET_JOHTO_HOUSE`'s blocks while planning (no cache in the planning session). Johto's houses have no door on a north wall, so the block for it is chosen in PR 1 (decision 3).

## The decisions

1. **A new map, `CART_HOUSE_YARD`.** Made from `CHERRYGROVE_CITY` (its tileset, day and night colours, weather, landmark and song), group 26, number 43. About 10 by 8 blocks (20 by 16 cells). Outdoors: Fly works from it; no wild grass, no connections, no map name sign (same landmark as the town and the house). Its border block is the town's trees, so past the fence there is only wood.
2. **Reached only through the house.** A back door on the room's north wall leads to the yard, and the yard's door leads back. The town is not edited for it. So the yard exists only for an owned house with EXTRAS on, with the same rules the room has today.
3. **The back door inside.** A cell of the north wall, east of the PC, where no decoration anchor is. Its look is picked in PR 1, in this order: a block of the tileset that reads as a door; else a block of the cart's own built from tiles the sheet already has (a dark doorway); else a plain wall cell with a doormat on the floor under it. Shown in the PR's captures, in 2D and 3D, before the merge.
4. **The yard's north side is the house's back.** The same two front blocks the town's house uses, so the back of the house is a wall with a door, and the 3D model is the same one. Its door cell is the yard's only warp.
5. **A fence all round.** The tileset's own fence blocks (the ones the mod already stands up as fences), closed on every side, with trees behind them.
6. **Inside, three areas with room to walk between them:**
   - **The garden**, west: the twelve plots in two rows of six with one walkway row between them, picked from the walkway. Plots 9 to 12 appear with the Garden upgrade, as today. The plots keep their numbers, so what is planted in a save stays planted.
   - **The honey tree**, in a corner by the fence, with the cell in front of it free.
   - **The meadow**, east: grass and flowers, at least 6 by 6 cells, where the Pokemon live.
   The exact cells are fixed in PR 1 with the blocks at hand; the rules are in "Layout rules" below.
7. **Four Pokemon, walking.** The same four the lot picks today (the day's hash over the boxes, no eggs), the same talk, happiness step and daily find. Each has a home cell in the meadow and wanders up to two cells from it, bouncing as it goes. They stop while the player talks to one.
8. **The town's strip goes back to Polished's.** The Pokefan and her Pidgey stay. The lot's Pokemon, the honey tree and the plots leave the town. The flower field keeps its flowers; the Garden upgrade no longer paints over the cherry tree and the wood east of the field, so those two blocks are Polished's again.
9. **What does not change:** which Pokemon come out, the find, the garden's rules and yields, the honey tree's encounters and its Nuzlocke place (`CART_HONEY_TREE`), the AGENDA rows (they still point at Cherrygrove on the map card), the Day Care's basement.
10. **No save migration.** There are no players yet. Plots and honey are stored by number and day, not by cell, so my own save carries over anyway.
11. **The engine is not touched.** Everything is in `cart/`.

## Layout rules

A unit test walks the yard on the cache's blocks and holds these:

- From the door, the player reaches every plot's picking cell, the honey tree's front cell and every meadow cell.
- No Pokemon's radius box contains the door's arrival cell, the two cells south of it, the garden's walkway or the honey tree's front cell. A Pokemon can never stand where it would block one of them.
- The meadow has no passage one cell wide, so a Pokemon never walls the player in.
- The fence is closed: no walkable cell touches the map's edge.

## The PRs

**PR 1: the yard, standing.**

- First, the spike: the map from the template with a first layout, loaded in 3D. Checked on captures: the fence and the trees stand, the house's back has its model, a honey tree battle with 3D-BTL on MAP finds room to stage. If the house's model is missing on a cart map, the fix is in `compat/VoxelHouses.lua` (register the drawing for the yard) and goes in this PR.
- `House.lua`: `House.YARD`, its blocks, the back door's warp and its block, the yard's warp back; `House.onRoom` if the door's cell needs its collision answered per load, as the front door's is in town.
- `Garden.lua`, `HoneyTree.lua`, `HouseLot.lua`: their map becomes the yard and their cells the new ones. `Garden.onTown` and `Garden.EXTRA_BLOCKS` go. The lot's Pokemon still stand in this PR.
- `Guide.lua`, `docs/extras.md`: the house, garden, honey tree and lot entries say where things are now.
- Unit tests: `polished_cart_house_test.lua` (the yard's record, both warps, the layout rules), `polished_cart_garden_test.lua`, `polished_cart_honeytree_test.lua`, `polished_cart_houselot_test.lua` (new cells; the town's row 13 holds nothing of the cart's).
- Drivers: `house.lua` (through the back door and back), `garden.lua`, `lot.lua`, the honey tree's case, `voxel.lua` (two new shots: the yard from the door, the back door from inside). The 2D and 3D captures go in the PR for my look before the merge.

**PR 2: the Pokemon walk.**

- `MonIconObjects.lua`: an object that carries `cartWander = { x, y }` gets the walk pattern and that radius on its NPC, keeping the bounce and the fixed facing. Only the yard's four carry it; Polished's icon Pokemon (Moomoo, Amphy, the Slowpokes) stand as before.
- `HouseLot.lua`: the home cells and the radius.
- Checked in the driver, in 2D and 3D: a Pokemon moves within its box over a few hundred frames, draws its icon frames while moving (not a broken facing), is still while talked to, and never enters the cells the layout rules keep free.
- Unit test for the radius boxes against the layout rules.

## Out of scope

- A gate from the yard to the town, or any edit of the town's blocks for the yard.
- The Day Care's pair walking in the basement. It is the same trick and can follow if I like how the yard's four look.
- More than four Pokemon, or choosing which ones come out.
- Decorating the yard.
- New 3D shapes or new art beyond the back door's block.

## Changes while coding

PR 1:
- **The spike passed.** The yard on Cherrygrove's tileset got its fence, its trees and the house's 3D model with no voxel work (the model is matched by drawing, so `compat/VoxelHouses.lua` needed nothing), and a wild battle with 3D-BTL on MAP stages in the yard.
- **The back door (decision 3) is the second choice**: no block of `TILESET_JOHTO_HOUSE` reads as a door on a north wall, so the cart builds one (`Tilesets.EXTRA_BLOCKS`, 0x9d): the bare wall with a dark doorway in its left cell (block 0x00's black tile) and a small mat under it (the door mat's corners). The doorway's collision is a door (0x71), so `Tilesets.addBlocks` now takes a collision code as well as a ROM block's quadrant. The cache's conversion moves to v13 (v12 went to the record player).
- **The door's cell is (6, 0)**, in the block (3, 0). That block was a poster anchor: posters keep the other two, (4, 0) and (5, 0), which is still the limit of two. The way to the door, column 6 from the row 4 walkway up to (6, 1), is taken out of the floor cells, and the decor's reach check gains the back door as a target.
- **The honey tree is not in a corner.** It stands at (3, 3) in the north-west grass, so a battle staged on the map has room round it; its front (3, 4) is free.
- **The layout:** the house's door at (9, 1); a dirt path from it south; the garden's plots at (2..7, 8) and (2..7, 10) with the walkway on row 9; the four Pokemon's homes at (13, 5), (16, 7), (12, 11) and (16, 12). The layout rules are walked in `polished_cart_house_test.lua`.
- **The garden's empty plots show nothing**, as in town before: they are on the yard's dirt.
- **Redesigned after my first look at the captures** (2026-11-18): the yard was too big and too empty, and a wood all round looked bare. Now it is 14 by 12 blocks, the fenced part 8 by 6 blocks (cells 7..20 by 7..16), and past the fence the cart draws a piece of Cherrygrove instead of trees: the sea and its shore on the west, the Pokemon Center and the Mart on the north, streets with footprints, houses and cherry trees. The house's back door is at (13, 7).
- **The garden is a tilled field, Harvest Moon style.** I first asked for the trees set apart and then found them too far apart, so they stand side by side in a field of tilled ground: a block of the cart's (`Tilesets.EXTRA_BLOCKS`, 0xfd on `TILESET_JOHTO_TRADITIONAL`) drawn from the ground's own pixel rows as furrows, in the bridge planks' brown. The field is 3 by 2 blocks (cells 10..15 by 12..15). Plots 1 to 6 are its top row (y 12), 7 to 12 its bottom row (y 15), with two tilled rows between them to walk in, so every tree is picked from outside the field or from inside it. The cache's conversion moves to v14.
- **The honey tree** stands at (17, 7) against the north fence, its front (17, 8) free. **The Pokemon's homes** are (10, 9), (19, 11), (8, 14) and (18, 15), on the grass round the field. The layout rules in `polished_cart_house_test.lua` now walk the whole yard: nothing outside the fence is reached, every plot has a reached neighbour, and with any Pokemon standing anywhere in its box every plot and the honey tree's front stay reachable.
- **The trees spaced evenly** (2026-11-19, after I saw them side by side): six on the field's top row and six on its bottom row, a free cell between two trees. The field now covers cells 9..19 by 12..15; it starts on an odd cell, so its west edge is one more block of the cart's (0xfe: grass on the left, field on the right). Plots 1-4 and 5-8 are the four west trees of each row, the upgrade's 9-12 the two east ones of each, so both rows always hold as many. Conversion v16.

PR 2:
- **The walk is the engine's own "walk" pattern** on the NPC that `World:pooledNpc` builds, set by `MonIconObjects.wander` for an object with `cartWander`. The engine's walk turns the object to face each step, but an icon has no facings, so the wrap puts the starting facing back after every update. The bounce is the POKEMON row's and goes on while walking. A script freezes them, as it does every object.
- **The driver holds the one being talked to** (its wander timer, logged as a stand-in) while the player is warped beside it, so the talk is not missed when it steps away.
