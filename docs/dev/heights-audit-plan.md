# 3D height audit

Playtest 2026-11-27. On the Rugged Road the sand looked like pits and the
bridge sank. Snowtop's raised plateaus lay flat, and trees stood under the
water at the start of Kanto. gpicart asked for a general check of heights, so
these no longer have to be found by playing.

## Why heights go wrong

A map's 3D heights come from two places:

* **Gmarc's mod.** It stands all of a map's rock as one mesa, at one height.
* **The cart's mountain floors** (`voxel/Levels.lua`,
  [mountain-levels-plan.md](mountain-levels-plan.md)). They read the 2D
  drawing: faces south of a floor, stairs, ledges, shores and bridges. Only
  the maps `voxel/mountain_levels.lua` lists use them.

Two gaps follow from that:

1. A map Polished walks on at several heights that is not listed stays at
   the mod's single mesa. This is what happened on the Rugged Road (#766).
2. Polished marks a drop to the west or east with a **side rim**: the rock
   edge drawn on the high side (Johto 0x39 / 0x3b, forest 0x36 / 0x38).
   The rim carries no height in the art, and neither the mod nor the solver
   reads it. Snowtop's plateaus are drawn only with rims and a dashed top
   edge.

## The audit (PR 1)

`cart/tests/drivers/voxelheights.lua` runs the mod's scene builder on every
outdoor and cave map without warping there, as `voxelaudit.lua` does. It reads
the mesher's ground height for each tile and the stamped models' bases.
`cart/tests/drivers/heights_lib.lua` (plain Lua, with
`tests/polished_cart_voxel_heights_test.lua`) compares those heights with the
2D:

| Check | Flags |
|---|---|
| `step`  | Two walkable cells side by side, with no wall edge, ledge or stairs between them, more than 4 px apart. |
| `face`  | A face N tile rows tall whose floor above stands more than 8 px short of N x 8 px over the floor below. Only on tilesets that `mountain_levels.lua` lists. |
| `rim`   | A side rim whose high side does not stand over its low side. |
| `ledge` | A jump ledge whose landing stands over its take-off. |
| `sunk`  | A tree, rock or other stamped model whose base is more than 4 px under every floor and water around it. |

Cases on one map within 3 cells of each other make a zone. The scan writes
`voxel-heights.tsv` (one row per case) and `voxel-heights-zones.tsv` (one row
per zone, the largest first). `HEIGHTS_SHOTS=1` warps to a slice of the
zones for a 2D and a 3D shot of each, the same way `voxelsuspects.lua` does.

First run, on main 1462cd2: 271 maps, 3334 cases in 473 zones on 147 maps
(step 414, face 1267, rim 815, ledge 15, sunk 823). Rugged Road South and
North and Snowtop Mountain (inside) top the list. The maps the solver already
handles (Route 47, Yellow Forest, Mt. Mortar) have few cases.

## The fixes (PR 2 on, in batches)

The fix for each zone is picked from its pictures:

* **List the map in the solver** where it is a walkable mountain, like the
  Rugged Road. Not for towns ringed by impassable rock, where #579 found it
  looked worse.
* **Teach the solver side rims.** A rim with a face at its south end gives
  the high side that face's height. A rim with no face is taken as one floor
  (16 px) over the low side. This is for Snowtop.
* **Pins** where the drawing contradicts itself, as in the Yellow Forest.
* **Sunk models**: stand them on the floor around them.

Each batch gets before/after pictures, gpicart's OK, then its PR. At the end the
audit joins `scripts/test.sh --audits`, with an allow list of reviewed zones
and a baseline of the ones not fixed yet. A map that breaks later then shows
up on its own.

## Batch 1 (with PR 1)

* Route 42 and Magnet Tunnel East/West join the solver (`floor0`): the
  solver finds no contradiction on them.  Their audit cases drop from 333 to
  73 (the rest are side rims).  Magnet Tunnel West was a stepped pyramid.
* Side rims as solver constraints were tried and dropped.  On Snowtop
  (inside) the plateaus the rims raise are reached from the low snow by
  walking, with no stairs: the 2D draws them high and plays them level.
  Raising them puts a step where the player walks (16 rims contradicted).
  Route 46, Route 26, Silver Cave's outside and Blackthorn draw the same
  way (#579).  Those maps need ramps (a slope where the player walks up),
  a separate piece of work.

## Not covered

Shapes that look wrong at the right height, such as square rocks and straight
walls. The shape audits (#589-#613) cover those.
