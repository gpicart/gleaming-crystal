# Plan: new furniture for the house

This plan comes from a brainstorm on 2026-11-18 (thread "Fix the house"). I asked at 21:30 UTC for more furniture: different beds, tables to set dolls on, shelves, pictures, chairs and carpets. At 21:59 UTC I said yes to every recommendation of the brainstorm. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

The work is three PRs. Every piece is a block of my room's own tileset, so almost nothing is drawn and most pieces already have a 3D shape.

The plan is written on `main` at b91503e, engine gen1recomp v0.4.7. It assumes the yard's PR 1 (#564): the back door on the north wall's block (3, 0).

## What was checked before planning

- **The room**: `CART_HOUSE_1F` is 6 by 4 blocks of `TILESET_JOHTO_HOUSE` (12 by 8 cells). Row 0 is the staircase, the PC with the radio, then four wall blocks ($04: wall on top, floor below). Rows 1 to 3 are floor ($01) with the table and its stools ($0c $0d $10 $11) and the door's mat ($08).
- **The tileset has the furniture** (sheets in the project files, `muebles/`). On the floor: four single beds in grey, pink, blue and yellow ($77 $7b $7f $83), the table with stools ($10 $11, $64), a big table ($68), potted plants ($02 $03 $71 $72 $73 $90), flower planters ($53 $57), and full rug blocks in pink, blue, yellow and green ($75 $79 $7d $81). Against the north wall: bookcases ($2c $31 $3b), the TV on its stand ($2d $37), the fridge ($30 $38), the stove ($2f $32), the desk with its chair ($12 $13), a dresser ($3d $3e), and pictures (Pikachu $6d, Clefairy $6e, a blue poster $6f, a framed picture $36 $3a).
- **Some blocks use the darker floor** (tile $11 instead of $01, for example the plants $06 $07). Those need a block of the cart's built from the same tiles on my floor, as `Tilesets.EXTRA_BLOCKS` already does for the PokeCom Center.
- **3D**: `voxel/johto_house.lua` already gives a shape to the tables, stools, bookcases, TV, counters, desk and planters. The single beds' tiles ($140 and on) and the pictures have no shape of their own yet.
- **The decorations today** (`HouseDecor.lua`): floor pieces go on free cells, and block pieces (the engine's bed, plants, posters, carpet) go on fixed anchors. A piece that would cut the way from the door is refused (PR #563). The mod's own pieces live in `HouseDecor.CART_PIECES` (the record player).
- **Not checked:** how each new block's collision reads in the game. The plan gives every piece a hand-written mask of its solid cells.

## Starting decisions

1. **A furniture catalogue at the estate agent.** She gets a FURNITURE row once the house is mine: a list in the mart's style. Each piece is bought once and costs ¥1,000 to ¥5,000 (half with CASUAL). Ownership is kept in `save.gleamingHouse.furniture`. The pieces are listed in the decorating mode under new categories: **Beds**, **Tables**, **Plants**, **Furniture** (the wall pieces), **Pictures** and **Rugs**.
2. **Floor furniture goes on any free block.** A floor block whose four cells are free floor cells takes one piece, anywhere in the room. The way check of PR #563 applies: a piece that would cut the door off from the PC, the bed, the table, the stairs or the back door is refused. Each piece has its solid cells (a single bed takes the block's left column, a plant one cell, a table its middle).
3. **Wall furniture goes on the north wall's free blocks**: (2, 0), (4, 0) and (5, 0) with the back door at (3, 0). They are the posters' and the carpet's anchors today, so a wall block holds one piece of any kind: a poster, a picture, a bookcase, the TV, the fridge, the stove, the desk or the dresser.
4. **Dolls on furniture.** A floor piece (a doll, a trophy, a console) can stand on a cell of a table, the desk, a bookcase or the counter. It is drawn on top. It changes no solid cell, so the way is not affected.
5. **No loose chairs.** In the tileset the chairs and stools come with their table. Separate chairs would need new blocks and new 3D shapes.
6. **Rugs are squares.** A rug block (pink, blue, yellow or green) goes on any free floor block, as many as fit, so several side by side make a bigger rug. Floor pieces and dolls stand on them. The engine's carpets keep their anchor.
7. **The bedroom gets none of this**, as with the record player.

## The PRs

**PR 1: the catalogue and the floor furniture.** The table of the mod's pieces (`HouseFurniture.lua`: id, name, category, price, block, solid mask), the cart's blocks for the pieces on the darker floor, the agent's FURNITURE row and its list, placement on any free floor block in `HouseDecor`, the painter, the mode's categories, beds, tables, plants and rugs. Tests: unit (fits on a block, the masks, the way, the purchase) and a driver `furniture.lua` (buy, set up, walk around, sleep in a new bed, the way refused), with shots in 2D and 3D.

**PR 2: the wall furniture and the pictures.** The wall blocks as one slot each, the pieces against the wall, and the posters moved onto the same slots. Tests: unit, and the driver extended.

**PR 3: dolls on furniture.** Floor pieces on surface cells, drawn on top in 2D and 3D. Tests: unit, and the driver extended. Docs in extras.md, the GUIDE and a CHANGELOG line.

## Open points

- The beds' and the pictures' 3D shapes: if they read badly as flat cards, I will show you shots before PR 1 merges, with a shape for them.
- The cart's blocks on my floor: if one looks wrong, I will show you before it merges.

## Changes while coding

- **PR 1, prices**: ¥1,000 to ¥3,000 (beds and the big table ¥3,000, the palm and the fern ¥2,000, the flower box ¥1,500, the pot plant and each rug ¥1,000). None reached ¥5,000.
- **PR 1, the categories**: Beds, Tables, Plants and Rugs come after the engine's own in the mode, in that order, then Music. Furniture and Pictures arrive with PR 2.
- **PR 1, the agent's menu**: FURNITURE is always the row before CANCEL. With no upgrade open, CANCEL still says what the next one needs.
- **PR 1, sleeping**: a furniture bed is a bed through a background event on its solid cells (a wrap of `World.bgEventAt`), running the house bed's own script.
- **PR 1, the masks**: every block's solid cells were read from the tileset's collision and checked in the running game (driver `furniture.lua`). No block needed the cart's own tiles: all four beds, the big table, the plants and the rugs already sit on the house's floor tile.
- **PR 2, the wall pieces**: a TV, a radio, a fridge, a stove, a bookcase, a dresser, a framed picture and the Pikachu, Clefairy and blue pictures (¥1,000 to ¥4,000). No desk: its blocks hold a chair and a second piece. The ROM draws the TV, the stove, the dresser and three pictures only beside another piece, so those six blocks are the cart's ($9e-$a3, `Tilesets.EXTRA_BLOCKS`, after the back door's $9d), each piece on the right half of a plain wall block as the ROM's radio, fridge and bookcase are. The stove's foot takes a wall's collision.
- **PR 2, the slots**: the posters' anchors are the wall slots (`ANCHORS.wall` is the same list), and (2, 0), the carpet's top, became one of them: a block holds one piece of any kind.
- **PR 2, a fix of PR 1**: the mode's live redraw put back only the anchors' blocks, so a bed moved or put away stayed drawn until the mode closed. It now puts back every block of the room.
- **PR 3, the tops**: the room's own table, the big table, the bookcase and the dresser. No desk or counter in the house. A doll on a top keeps the solid cells as they were. Putting the piece away puts what stands on it away too; moving it is refused while something stands on it ("Take off what's on it first."), rather than carrying it along.
- **PR 3, 3D**: the seats' lift (`compat/VoxelSeats.lua`) also raises a doll on a top (`cartOnTop`), at any height.
- **PR 1, 3D**: the single beds' tiles are pinned as beds in `voxel/johto_house.lua`. Unpinned, each stood as one tall box. A corner of the pink quilt is a dresser tile and keeps its shape.
