# What this repository holds

Gleaming Crystal reads everything it shows from the player's own ROM. This repository is only my code, its tests, tools and docs: no ROM, no data extracted from one, and no graphics, text or music from any game. `tools/audit.sh` (with `tools/audit_scan.py`) is the check, and `tools/audit_allow.txt` lists each finding judged harmless, with the reason. The audit fails on anything else.

```
POLISHED_ROM=... CRYSTAL_ROM=... \
POLISHED_CACHE=~/.local/share/love/<identity>/mod_cache/gleaming_crystal/polished-v<N> \
tools/audit.sh
```

Without the ROMs and the cache, the checks that need them say they were skipped.

## What is checked

| # | Check | Where |
| --- | --- | --- |
| 1 | gen1recomp's launcher, by path: the files its `LICENSE.MD` term 2 lists (`src/import/LauncherView.lua`, `LauncherSettings.lua`, `OnlinePanel.lua`, `CartLabelArt.lua`, `CartShape.lua`, `RomImporter.lua`, `src/mods/LauncherMods.lua`, `assets/launcher/`, `assets/labels/`) | every commit |
| 2 | ROMs, saves, states, `.g1rcart`, `baseroms/`, `data/generated/`, `mod_cache/`, `polished-v<N>/`, by path | every commit |
| 3a | A Game Boy ROM header (the Nintendo logo) in any file | every blob |
| 3b | A cache's marker file | every blob |
| 3c | 47 bytes or more of Polished Crystal 3.2.3 or Crystal 1.1 in a row | every blob |
| 3d | Polished Crystal's text: any string of the extracted cache, whole or in part (47 characters or more) | the files this project added |

When the audit was first run, check 3d found Polished's lines written into my own files (battle messages and a few scenes the mod scripts itself). They were taken out: those lines are now read from the player's ROM by their label. What stays written in the cart is my own text (the new characters, menus and options) and short fallback lines next to a label the cache always has, a sentence or less each, the same thing gen1recomp does for Crystal.

## What the audit cannot see

- **Short text.** The text check needs 47 characters in a row, so that it fails on a copied passage and not on a common phrase.
- **Text the extractor never reads**: the index is the cache, so a line the cache does not hold is not found however long it is.
- **Graphics and music** are checked as bytes (3c). The published repository holds no image, sound or binary file of mine: every file of mine in it is text.

## What the repository holds that is not code

These are the data files, named:

- **`tests/fixtures/old_saves/`**: 16 `.save` files and their README. Saves the cart's own drivers wrote at the end of earlier phases, so that today's load path is tested on what each version wrote. They hold game state by name (species, items, flags, the player's position) as the cart's `SaveSerializer` writes it; no byte of a ROM. The path check (check 2) lists `.sav`, not `.save`, so this note is what covers them.
- **`tools/rom_manifest_polishedcrystal.json`** (660 KB): what the extractor reads to find its way around the player's ROM: constant names in id order, map sizes, the charmap, the shape of the script commands and the bank and address of each label. `tools/make_polished_manifest.py` makes it from Rangi42's public source and the build's symbol file; no table, text or graphic of the ROM goes in.
- **Never in the repository**: the two fixtures read from the ROM by emulation (`tests/fixtures/boss_parties_rom.lua`, `tests/fixtures/exp_parity_rom.lua`: trainers' parties, base stats and experience the ROM computed). They are local files, ignored by git (`.gitignore`): whoever has the ROM writes them with `python3 tools/rom/boss_parties.py <rom> <sym> <pairs> > tests/fixtures/boss_parties_rom.lua` and `python3 tools/rom/exp_parity.py <rom> <sym> > tests/fixtures/exp_parity_rom.lua`, and their tests skip without them. `tools/public_check.sh` fails if either is committed. The house drawings of the 3D mode (`cart/runtime/voxel/houses.lua` until phase 37) are no longer a file: the cart finds them in the player's cache at every boot.

What the checks above cover is bytes, text and paths. They do not judge whether a table of names and addresses is the ROM's data; the two lists above are that judgement, made by hand.
