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
   with the day's date in place of "unreleased". The main menu prints the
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
   notes (only what is new, short; the CHANGELOG has the detail) and five files:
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
   card installs its pin, Gleaming Crystal. 1.2.0 was tried beside 1.0.2 before
   its Release (`docs/install.md`, "Where it has been tried"); what is left for
   the day is the download itself, which needs the Release to be public.
10. The mod index (`bryanthaboi/gen1recomp-mod-index`): the mod's entry
    follows the Releases on its own, but the cart entry's `mods` pins name a
    zip hash, so each release sends the new
    `dist/index-listing/carts/gpicart@gleaming_crystal_2/meta.json` in a pull
    request there. The first release also sent `mods/`.

## The two lines

- **1.2 is released from `main`, 1.0 from the branch `1.x`** (Polished 3.2.3
  with the 3D view, fixes only). Both have the mod id `gleaming_crystal`; the
  cartridges have ids of their own, `gleaming_crystal` for 1.0 and
  `gleaming_crystal_2` for 1.2, so their saves never mix. The `2` in that id, and
  in the stamp on a save (`SaveGuard.LINE`), counts the lines, not the version:
  1.2 was called 2.0 until just before its Release. Changing either would
  leave its saves behind.
- **A 1.0 Release after 1.2.0 must not become GitHub's "latest"**: untick "Set
  as the latest release". The README links `/releases/latest/`, and the
  launcher's update for the mod alone reads it.
- **1.2.0 is an update a 1.0 player of the zip is offered.** The notes open
  with what it asks of them: the 3.3.0 ROM, bringing the save over from the main
  menu, the Voxel Mod off.
- The Voxel Mod's pin belongs to the 1.0 line; that branch's copy of this page
  says how to move it. On `main` the 3D is off ([voxel-off.md](voxel-off.md)).
