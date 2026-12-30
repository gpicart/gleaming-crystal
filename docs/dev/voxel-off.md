# The 3D view, off in 2.0

Gleaming 1.x (branch `1.x`, Polished 3.2.3) plays beside Gmarc's Gen 2 Voxel
Mod. Gleaming 2.0 does not: 454 of Polished 3.3.0's 605 maps changed, 11
tilesets are new and many were redrawn, and the shapes, levels, buildings and
battlefields the cart hands the mod were made by hand for 3.2.3's. The code
stays in the repository, off, for the day it is brought to 3.3.0
([the plan](polished-3-3-0-plan.md)).

## What keeps it off

- `Voxel.ENABLED = false` in `cart/runtime/compat/Voxel.lua`. `Voxel.find`
  then answers that there is no 3D before it looks for the mod, so nothing is
  registered and every other module reads `Voxel.state.api == nil`: the 3D
  rows (CLOUDS, 3D BACK PIC, BATTLE HUD, GYM FIELD, FIELD FX) are not shown
  (BATTLE HUD is with [Papermon](papermon.md) on).
- `conflicts` in `cart/manifest.json` names `gmarcs_gen2_voxel_mod`. Without
  it, a player with both mods on would see Crystal's shapes on Polished's
  tiles, because the cart renumbers them. With it, gen1recomp refuses to start
  Gleaming Crystal and the launcher says which mod to disable.
- The cartridge pins Gleaming Crystal alone (`cart/export_g1rcart.lua`).
- `tools/drivers.sh` leaves the `voxel*` drivers out of a plain run, and
  `scripts/test.sh --audits` skips the two 3D audits. Both read
  `Voxel.ENABLED`.

The unit tests of the 3D code still run (`tests/polished_cart_voxel*_test.lua`),
so it does not rot; they switch it on for themselves. What two of them check
against a ROM cache (the hand-made buildings, the gyms' battlefields) waits for
`Voxel.ENABLED`, since those are 3.2.3's drawings.

What the 3D did, row by row and place by place, is in
[the 1.x line's extras.md](https://github.com/gpicart/gleaming-crystal/blob/1.x/docs/extras.md).

## Turning it on again

1. `Voxel.ENABLED = true`, and the mod's id from `conflicts` back to
   `optional_dependencies` in the manifest (so it loads first).
2. `tools/voxel_mod.sh`, then `tools/drivers.sh voxel` and
   `scripts/test.sh --audits`. This much is enough to see it on a
   development build.
3. Known to be stale: the tilesets 3.3.0 removed that
   `cart/runtime/voxel/` and `cart/runtime/compat/` still name
   (`TILESET_JOHTO_OVERCAST`, `ECRUTEAK_SHRINE`, `ALPH_WORD_ROOM`), every level
   and building of a redrawn map, and the audits' baselines.
4. For a release: the pin and `load_order` in `cart/export_g1rcart.lua` (commit
   `c5bf7a1` has them, read from `tools/voxel_mod.sh`),
   `tests/polished_cart_g1rcart_test.lua`, the docs, and the listings.
