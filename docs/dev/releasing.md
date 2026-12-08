# Releasing a version

How a version of Gleaming Crystal goes from `main` to a Release. The game is
developed in this repository (`public-development-plan.md`), so a release is
a tag on `main` and the files `tools/release.sh` builds from it.

No script tags, uploads or publishes. The Release is prepared as a draft,
with its files and its notes, and the owner publishes it.

## Before the tag

1. `main` is the commit to release and its CI run is green (lint under its
   ceiling, every suite of `scripts/test.sh`, `tools/audit.sh`,
   `tools/public_check.sh`, the identity check).
2. `cart/manifest.json` has the version, and `CHANGELOG.md` has its section
   with the day's date in place of "Unreleased". The main menu prints the
   version from the manifest.
3. The audit with the ROMs and a cache, which is the only check for copied
   Polished text (check 3d) and does not run in the CI:

       POLISHED_ROM=... CRYSTAL_ROM=... POLISHED_CACHE=... tools/audit.sh

4. The game drivers on the areas the version touched
   (`tools/drivers.sh`, `cart/README.md`). They need LOVE and both ROMs.

## The files

5. From a clean clone at that commit: `tools/upstream.sh`, then

       tools/release.sh --github gpicart/gleaming-crystal dist/

   The five files of a Release come from one build: the cartridge and the
   index entry pin the zip's sha256, and the zip's bytes are not the same on
   Linux and on Windows (its contents are). It builds from `HEAD`, never
   from the working tree, and writes
   `gleaming_crystal-<version>.zip`, its `.sha256`,
   `gleaming_crystal.g1rcart`, `cart-gleaming_crystal.zip` and
   `dist/index-listing/`. The zip has no debug menu (`--dev` adds it, for
   testing by hand; a `-dev` zip is never a Release asset).

## The Release

6. Create the Release as a **draft** that targets that commit, with the tag
   `v<version>` (GitHub creates the tag when the draft is published), the
   notes (the CHANGELOG's section) and five files:
   - `gleaming_crystal-<version>.zip`
   - `gleaming_crystal-<version>.zip.sha256`
   - `gleaming_crystal.g1rcart`
   - `cart-gleaming_crystal.zip`, the cart bundle the index's cart entry
     downloads by name (`index-listing/README.md`)
   - `gleamingui-before-after.png`, with that exact name: the README links
     it, and screenshots are not kept in the repository.
7. Do not mark it as a pre-release, even for a beta: the README and
   `docs/install.md` link `/releases/latest/...`, and GitHub's "latest"
   skips pre-releases.
8. The owner publishes the draft. Then, logged out, open the README's Release link and the before/after
   picture's link.

## After

9. Install from the Release on a clean gen1recomp, through the `.g1rcart`,
   following `docs/install.md` to a new game and a save. The cartridge's
   card installs both pins (Gleaming Crystal and the Voxel Mod at the
   version `tools/voxel_mod.sh` names) and the game opens in 3D.
10. The mod index (`bryanthaboi/gen1recomp-mod-index`): the mod's entry
    follows the Releases on its own, but the cart entry's `mods` pins name a
    zip hash, so each release sends the new
    `dist/index-listing/carts/gpicart@gleaming_crystal/meta.json` in a pull
    request there. The first release also sent `mods/`.

## A new version of the Voxel Mod

The cartridge pins Gmarc's Gen 2 Voxel Mod by version and zip sha256
(`full-cart-plan.md`), so a newer Voxel Mod reaches cartridge players only
through a release of Gleaming Crystal:

1. In `tools/voxel_mod.sh`, set `VOXEL_VERSION`, `VOXEL_COMMIT` (the tag's
   commit) and `VOXEL_SHA256` (`sha256sum` of the Release's
   `gmarcs_gen2_voxel_mod-<version>.zip`), and `Voxel.TESTED` in
   `cart/runtime/compat/Voxel.lua`. `tests/polished_cart_g1rcart_test.lua`
   fails until the two versions agree.
2. `tools/voxel_mod.sh` (it installs the new Release zip), then the voxel
   drivers (`cart/tests/drivers/voxel*.lua`; `scripts/test.sh --audits`
   runs the 3D audits) and `tools/voxel_reuse.py` if his models changed.
3. Release as above: the new `.g1rcart` carries the new pin.
