# The mod index listings

Gleaming Crystal goes into gen1recomp's mod index
([bryanthaboi/gen1recomp-mod-index](https://github.com/bryanthaboi/gen1recomp-mod-index))
twice, once the public repository exists (`docs/dev/full-cart-plan.md`, PR 2):

- `mods/gpicart@gleaming_crystal/`: the mod alone, the Release's
  `gleaming_crystal-<version>.zip`.
- `carts/gpicart@gleaming_crystal_2/`: the sealed+ cart, pinning the mod.  Its
  id is not 1.x's (`gleaming_crystal`), so the launcher keeps 2.0's saves apart
  and never updates a 1.x cartridge into a game its save cannot play.

This folder holds what does not change between releases: each entry's fixed
`meta.json` fields and its `description.md`. `tools/release.sh` writes the
two finished entries into `<out>/index-listing/`, adding the release's
values: for the mod, `version`, `api`, `game_version`, `profile` and
`permissions` from `cart/manifest.json`; for the cart, `id`, `title`,
`summary`, `version`, `base`, `seal`, `shell`, `mods` (with the zip's sha256) and `load_order` from
the cart, and `game_version` from its `engine`. The pull request to the index
is sent by hand (`docs/dev/releasing.md`).

## Why the cart entry has a downloadURL

The mod and the cart share the repository and its Release. The
index's Lua scan (`scripts/scan-lua.mjs`) opens the zip a cart entry resolves
to and fails on any `.lua`; with only `github` set it would pick the mod's
zip, which is code. `downloadURL` comes first in that lookup, so the cart
entry points it at `cart-gleaming_crystal.zip`, the Lua-free bundle
`tools/release.sh` writes (`cart.json` at its root, checked by the engine's
`tools/cartkit.py validate --strict`). The launcher still installs the cart
from the Release's `.g1rcart`: the index picks that file for cart entries
(`build-index.mjs`, `pickZipAsset` with `.g1rcart`), and `downloadURL` is only
its fallback.

If the index ever refuses this, the fallback is a small repository of its own
for the cart bundle, as Wild Green does; that is my call when it happens.

## Checked

On 2026-12-01, against the index's `main`: both entries, as `tools/release.sh`
wrote them, pass `node scripts/validate.mjs`, `check-duplicates.mjs` and
`check-blocklist.mjs`. Not checked: `check-links.mjs` and the nightly release
job, which need the public repository and its Release. No thumbnail in the
entry yet (it is optional; a `.png` or `.jpg` up to 2 MB, which doubles as the
cart's label preview): `cart/label.png`, the label the cartridge and the
bundle carry, is the picture to send as it.
