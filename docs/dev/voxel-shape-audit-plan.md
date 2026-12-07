# 3D shape audit: plan

A second check on the 3D world (Gmarc's Gen 2 Voxel Mod), next to the
suspects audit of the auto-audits plan (`auto-audits-plan.md`, PR 3 and 5).

## Why

The suspects audit finds *where* a tile is stood up as a block (`voxelaudit.lua`
→ `voxel-suspects.tsv`), and a person decides from screenshots whether that
block is right. The review of 2026-11-19 (848 cases) passed Fire Island's and
Seafoam's boulders, which were drawn as 16 px cubes. They were in the shots.
The review's question ("does this read fine as blocks?") let them through. The
same review missed Snowtop's snow and Fire Island's lava stood up as walls until
they were looked at a second time (#586, #587).

Both misses have a shape a program can see in the 2D drawing itself:

- **Round on a cube.** The drawing of a boulder, a buoy or a bush has the
  floor showing in its corners. The mod's fallback box fills those corners.
- **Floor drawn as a wall.** Plain snow or lava is wall collision, but its
  drawing looks like the floor next to it. The fallback stands it up.

## What gets built

### 1. Silhouette check (round on a cube)

For each *drawing* the mod draws as a box, find out whether it is round.

- A drawing is a connected group of box tiles in one map's grid, up to 4×4
  tiles. The grids are the ones `voxelaudit.lua` already writes with
  `VOXEL_AUDIT_GRIDS`, now written for every map.
- The floor's shades come from the walkable tiles around the drawing in the
  grid. The pixels come from the cache's tileset sheet: source numbering,
  the same numbering the audit's keys and the shape files use.
- Each corner of the drawing is a triangle 3 px on a side. If at least
  3 of the 4 corners are mostly floor shades while the middle is not, the
  drawing is flagged as **round**.

### 2. Floor-likeness check (floor drawn as a wall)

For each box tile, compare its shade histogram with the walkable floor tiles
of the same tileset. A box tile whose histogram is within a set distance of
the floor's is flagged as **floor-like**.

### 3. Output, lists and the test

- `voxel-shapes.tsv` holds one row per flagged drawing: the check that
  flagged it, the tileset, the source tiles, the size, the maps and the first
  place it appears.
- `tools/voxel_shapes_allow.txt` holds keys and a reason for each case
  reviewed as fine, in the same format as `voxel_suspects_allow.txt`.
- `tools/voxel_shapes_baseline.txt` holds what is unreviewed at the start.
- `scripts/test.sh --audits` fails on a flag that is on neither list.

### 4. Close-up cards

`tools/voxel_cards.py` makes one card per flagged drawing:

- the 2D drawing, cropped and enlarged;
- next to it, a 3D close-up of its first place, taken with
  `voxelexteriors.lua`'s `VOXEL_SHOTS`.

Eight cards make a sheet. Each thing gets its own card, instead of being
somewhere in a scene.

## Calibration

Before any review, the checks must flag what we know was wrong, with the
fix taken back out:

| Known case | Check | Fixed in |
| --- | --- | --- |
| Fire Island / Quiet Cave boulders | round | #587 |
| Seafoam ice boulders | round | #587 |
| Olivine / Vermilion buoys | round | #535 |
| Snowtop's snow | floor-like | #586 |
| Fire Island's lava | floor-like | #586 |
| Fuchsia Gym's invisible walls | floor-like | #569 |

The checks also must not flag what is right: plain wall faces, cave walls,
furniture boxes, house fronts. A unit test holds these tiles as fixtures. The
thresholds are tuned on them.

### Calibration result (PR 1, 2026-11-19)

These results are from `tools/voxel_shapes.py` on grids of the calibration
maps, with the fixes of #535, #569, #586 and #587 taken out:

| Known case | Flagged |
| --- | --- |
| Fire Island / Quiet Cave boulders ($0e $0f $1e $1f) | round |
| Seafoam ice boulders ($48 $49 $58 $59) | round |
| Olivine / Vermilion buoys ($05 $06 $15 $16) | round |
| Snowtop's snow ($61 $63 $64) | floorlike |
| Fuchsia Gym's invisible walls ($48 $49) | floorlike |
| Fire Island's lava | **no** |

The lava is not the floor's drawing, and its corners are lava too, so
neither check sees it. I also tried a third check, a tile in the middle of a
patch of boxes. It found the lava, but it also flagged about 160 cases of
roofs, tree canopies and thick cave rock, so it was dropped. A pool of
something drawn as a wall still needs the screenshots.

On every map, main at #587 flags 89 round cases and 90 floor-like cases. PR 2
reviews them.

### First review (PR 2, 2026-11-19)

Cards for all 179 cases (the 3D close-ups from `voxelexteriors.lua`, which
now skips trainers and drops a battle a map's script starts). Most flags
read fine: furniture, planters and Poké Ball statues are boxes on purpose,
many rocks already have one of Gmarc's models, and floor-like walls are 2D's
invisible walls, which 3D shows as walls.

- Fixed: Johto's grey boulders ($58 $59 $5a $5b in Johto Traditional,
  Modern and Overcast; the snowy ones $188-$18b in Overcast) stood as pale
  cubes. Now round, like the cave boulders.
- Shown to gpicart: Ice Island's snow block and ice rocks, Snowtop's
  ridges, the Fire Island battlefield's rock pillars.

### The test (PR 3)

`tools/voxel_shapes.py --check` reads both lists and fails on a case that is
on neither. A list line is the check, a TAB, the key, a TAB, why. The same
key under the other check is another case: a single source tile can be
flagged round in one place and floor-like in another. `scripts/test.sh
--audits` writes every grid in the suspects' run (`VOXEL_AUDIT_GRIDS=all`)
and then runs the check on them. The allow list holds the cases the card
review of PR 2 read as fine; the ones fixed since (#591, #592, #597, #599)
are gone from it.

## What it will not catch

- Wrong heights (a block one level too high or too low).
- Seams between maps.
- Things that are boxes in 2D but should have another shape, such as a
  slope drawn square.
- Models of Gmarc's that fit badly.
- Anything that depends on the state of the game.
- A pool or field drawn as a wall whose drawing is not the floor's (the
  lava).

Those stay with screenshots and playing.

## PRs

1. **Checks 1 and 2 with calibration.** `voxelaudit.lua` writes every grid.
   New `tools/voxel_shapes.py` reads the grids and the cache's sheets and writes
   `voxel-shapes.tsv`. A unit test covers the fixtures. It runs in the cloud and
   draws nothing.
2. **Cards and the first review.** I review the cards, fix the clear cases in
   batches as before, and show gpicart the doubtful ones as an image.
3. **The test.** Lists, baseline and `--audits`, plus a line in
   `auto-audits-plan.md`.
