# Plan: the cartridge as the full game, the zip as the mod alone

This plan comes from a brainstorm on 2026-12-01 (thread "Publish as a full cart and as a mod"). I asked whether Gleaming Crystal can ship two ways: as a cartridge that carries the mods I recommend at fixed versions, and as the mod alone. At 15:23 UTC I chose: one cartridge only, the closed one; the 3D mod on by default; no note to Gmarc for now; and a listing in gen1recomp's mod index once the repository is public. Every change made while coding goes in "Changes while coding" at the end.

The work is two PRs. There are no players yet, so nothing here keeps old saves or old cartridges working.

The plan is written on `main` at e2dc76e, engine gen1recomp v0.4.7.

## What was checked before planning

- **Both files already exist.** `tools/release.sh` writes `gleaming_crystal-<version>.zip` (the mod folder) and `gleaming_crystal.g1rcart` (the launcher's cartridge). Today the cartridge pins only Gleaming Crystal and its seal is `open` (`cart/export_g1rcart.lua`, phase 23). Gmarc's Gen 2 Voxel Mod is an `optional_dependencies` entry of the mod: the player installs it from the launcher and gets whatever version is newest that day.
- **A cartridge carries no files.** Each pinned mod is a row: `source = "github"`, the repository, a semantic version and the sha256 of that Release's zip (`src/carts/CartManifest.lua`, `parseMod`). The launcher downloads the zip from its author's own repository and refuses it if the hash differs (`RomImporter.verifyArchiveSha256`). Pinning someone else's mod is therefore not redistributing it. The mod index says the same in its house rules ("pin the author's build, do not mirror it"), and its cart Wild Green pins a mod by another author this way.
- **Pins are only enforced on a closed cartridge.** `Loader.planCart` refuses to start on a missing or mismatched pin only when the seal is `sealed` or `sealed+`. On `open` a wrong version is reported and the game runs anyway. So "fixed versions" needs a closed seal.
- **`sealed+` lets the player switch each pinned mod on or off** (`Loader.pinTogglable`) but not add others. `sealed` runs the set exactly as pinned, with no switch.
- **Gmarc's v1.0.19 Release** has `gmarcs_gen2_voxel_mod-1.0.19.zip`, 3,363,410 bytes, sha256 `abc7a65dd63ff3422857431c85ef38b76618796392937d1e6f70818ca9e80bab`, tag commit `03cab657`. Its manifest says version 1.0.19, id `gmarcs_gen2_voxel_mod`. The mod index lists it as MIT; its repository has no licence file, so its files never go inside our zip.
- **The Release zip is not what the tests install.** `tools/voxel_mod.sh` takes a `git archive` of the tag without `tests/` and `tools/`. The Release zip is built by Gmarc's own workflow and may differ (it holds a 15 MB `data/voxel_edits.csv`, for one).
- **Saves** are in `saves/cart_<cart id>/`. The cartridge keeps the id `gleaming_crystal`, so the folder does not move.
- **The drivers do not use the cartridge**: only `tools/release.sh`, `tools/audit.sh` and `tools/publish_tree.sh` name it. The change does not touch the battery.
- **The mod index** (`bryanthaboi/gen1recomp-mod-index`) lists mods under `mods/<Author>@<id>/` and carts under `carts/<Author>@<id>/`, three files each (`meta.json`, `description.md`, an optional thumbnail). With `github` set it follows the repository's Releases and picks `<id>-<version>.zip`. For a cart entry, its CI opens that zip and fails on any `.lua`.
- **Not checked:** what the launcher shows a player whose installed Voxel Mod is newer than the pin (the code has a "fill" step that fetches the pinned version; not seen on screen); whether the launcher's own mod updater offers to update a pinned mod and what that does to the cartridge; whether the index's Lua scan accepts a `total_conversion` mod with `engine_internals`. The coding thread checks the first two on the launcher before the PR is ready.

## Starting decisions

### The two ways to install

1. **The cartridge is the game as I test it.** `gleaming_crystal.g1rcart` pins two mods: Gleaming Crystal at the Release's version and hash, and Gmarc's Gen 2 Voxel Mod at 1.0.19 with the hash above. Load order: the Voxel Mod first, as today.
2. **The seal is `sealed+`.** The versions are fixed, and the player can still switch the 3D off (and on again) from the launcher. No other mod runs on the cartridge.
3. **The 3D is on by default.** The slower start is already in the README.
4. **The zip is the mod alone**, as today. Whoever wants other mods beside Gleaming Crystal, or another version of the Voxel Mod, unzips it into `mods/` and sets things up by hand. Nothing is pinned for them. There is no second, open cartridge.
5. **A known cost of the zip alone**, kept and documented: without the cartridge the mod shares plain Crystal's save folder (`docs/install.md` already says so). The mod's own warning on CONTINUE stays.
6. **Only the Voxel Mod is pinned.** It is the only mod tested with Gleaming Crystal. Another mod joins the cartridge only after it has been tested, in a PR of its own.

### Keeping the pin honest

7. **One place holds the Voxel Mod's version, commit and zip hash**: `tools/voxel_mod.sh`. `cart/export_g1rcart.lua` and the tests read them from there.
8. **The tests install the Release zip**, checked against that hash, in place of the `git archive`. The drivers then run on the same bytes the launcher gives a player.
9. **A new version of the Voxel Mod reaches cartridge players only through a release of mine**: change the three values, run the voxel drivers, release. `docs/dev/publishing.md` gets this as a step.

### The mod index

10. **Two listings, sent once the repository is public**: the mod (`mods/gpicart@gleaming_crystal/`) and the cart (`carts/gpicart@gleaming_crystal/`). I send the pull request to the index myself; the PR here only prepares the files.
11. **The cart's listing needs a bundle with no Lua.** The mod's zip and the cart share the id, so the index would pick the mod's zip for the cart and fail it. The Release gets one more file, the cart's bundle (`cart.json` and the label art, no code), and the cart's listing points at it with `downloadURL`. If the index refuses that, the fallback is a small repository of its own for the bundle, as Wild Green does; that is my call when it happens.
12. **The cart's description credits Gmarc** by name and links his repository, as the index asks.

## The PRs

| PR | What | Size |
| --- | --- | --- |
| 1 | The cartridge: `export_g1rcart.lua` pins both mods with `sealed+` and an `engine` range; `tools/voxel_mod.sh` holds version, commit and hash and installs the Release zip; a unit test that exports the cartridge and checks the seal, the two pins, the order and the hash; the launcher check from "Not checked"; `README.md` (Recommended mods, Installing), `docs/install.md`, `cart/README.md`, `docs/dev/cart-seams.md`, `docs/dev/publishing.md`, `CHANGELOG.md` | small |
| 2 | The index: `tools/release.sh` also writes the cart's bundle; `docs/dev/index-listing/` with both `meta.json` and `description.md` files, checked against the index's schemas; `publishing.md` gets the steps (fifth Release file, the pull request to the index) | small |

PR 2 does not depend on PR 1's merge to be written, only on its pin values.

## Changes while coding

PR 1:

- **The Release zip draws the same 3D as the `git archive` the drivers used.** It differs in packing only: Gmarc's packer moved the big rows of `data/voxel_heights.lua` into `data/voxel_edits.csv`, read through the mod handle (`V.mod:read`), and adds `.modkit/pack.json`; it lacks `docs/` and `.gitignore`. Loading both `voxel_heights.lua` and comparing the profile tables deeply gave 0 differences, so the drivers' results stand. `tools/voxel_reuse.py` loaded that file with a bare `dofile`; it now passes a stand-in mod handle that reads the csv, and its default folder is `.voxel-mod/mod/` (the unpacked zip).
- **The launcher, checked in the engine's code (v0.4.7) and in the unit test, not on screen.** A newer Voxel Mod installed: `Loader.planCart` refuses the cartridge (mismatch), and the cartridge's card offers "install the mods this cart pins" (`RomImporter:cartFillRows`, `pressInstallCartMods`), which installs v1.0.19 from his Release over the newer one, for every game, since `mods/` keeps one copy per id. The updater: "Update all" skips mods while a cart is selected, but a mod's own Update button does not, so updating the Voxel Mod there refuses the cartridge again until the pinned one is put back. Both go in `docs/install.md` for players.
- The cart's `engine` field is the mod's `game_version` (`>=0.4.7 <0.4.9`). v0.4.7 parses and keeps it but enforces nothing with it; the mod's own `game_version` is what the launcher checks.
- The cart's summary names the 3D: "…from your own ROM, in 3D with Gmarc's Voxel Mod".

PR 2:

- **The index picks a cart's `.g1rcart`, but scans a `.zip`.** `build-index.mjs` takes the Release's `.g1rcart` for a cart entry, so the launcher installs the cartridge as it is. The Lua scan (`scan-lua.mjs`) resolves `downloadURL` first, then a `.zip` of the Release; so the cart entry keeps `github` and sets `downloadURL` to `/releases/latest/download/cart-gleaming_crystal.zip`. The bundle's name does not start with the mod's id, so nothing that picks `<id>*.zip` takes it for the mod.
- **The cart entry's pins change every release** (the mod's zip hash), so `tools/release.sh` writes both finished entries into `<out>/index-listing/` from the templates in `docs/dev/index-listing/`; each release sends the new cart `meta.json`.
- **`cart/manifest.json` gains `"github": "gpicart/gleaming-crystal"`**: the index's mod schema says the entry's `github` matches the manifest's, and it turns on the launcher's Update and Versions buttons for whoever installs the zip alone.
- Both entries pass the index's `validate.mjs`, `check-duplicates.mjs` and `check-blocklist.mjs` (2026-12-01); `cart.json` passes the engine's `cartkit.py validate --strict`.
