# Plan: Gleaming 2.0 on Polished Crystal 3.3.0, in 2D

> What this plan calls 2.0 is released as **1.2.0**, and its 1.x is 1.0.

Approved by gpicart on 2026-12-25. Status: stage 1 (PRs 1 to 4) done: the cart imports 3.3.0. PR 5 done: a run goes through every door. PR 6 done: what 3.3.0 adds is in. PR 7 done: its abilities and battle rules. PR 8 done: movesets, bosses and the AI are on 3.3.0's data. PR 9 done: what the cart finds by its place in the ROM is found by its label. PR 10 done: the house, the rivals, Cap and Laser are on 3.3.0's maps. PR 11 done: the heists' posts fit the new maps, and the agenda and the weather follow 3.3.0's. PR 12 done: TMs, tutors, rematches, gyms and islands are on 3.3.0's maps. PR 13 done: the package, with the 3D off ([voxel-off.md](voxel-off.md)), the cartridge "Gleaming Crystal 2" with a save folder of its own, a notice on 1.x saves, 2.0 on the title and the label, and the docs on 2.0. PR 14 done: every suite and driver on 3.3.0, and 1.x and 2.0 side by side in the launcher. There was no 3.3.1 on 2026-12-25.

Gleaming 2.0 reads the Polished Crystal 3.3.0 ROM, ships without the 3D view and starts from a new save. The 1.x line stays on 3.2.3 with the 3D view, on the branch `1.x`, and gets fixes only.

## Decisions

- **Two lines.** `main` becomes 2.0. `1.x` was cut from `main` with the eight fixes of PR #14 in it.
- **No 3D.** The voxel code stays in the repo, off, for later.
- **Balance.** The stats, types and abilities of 3.3.0 come in. The mod's own movesets, boss teams and AI stay, touched up where they clash.
- **Duplicated extras.** Where the mod already does what 3.3.0 added, the mod's own version stays.
- **Saves.** 1.x saves do not carry over.
- **Maps last.** The extras are adapted once the game boots, so a 3.3.1 does not make the work happen twice.

## What was measured

| Part | What changed | Size |
| --- | --- | --- |
| Manifest generator | About ten places that no longer matched the source | Small |
| Labels read from the ROM | 82 of 2,910 renamed or gone, most of them tile animations, palettes and menus | Small |
| Text | New compression: 35 Huffman trees chosen by the letter before, and letter pairs | Medium |
| Graphics compression | New LZ commands (`.lzp` files) | Medium |
| Map scripts | 4 new commands, 6 new specials, object events of 12 bytes instead of 13 | Medium |
| Audio and animations | Tempo, loops, pitch and jumps stored differently; 2 songs in, 2 out | Medium |
| Map graphics | 11 new tilesets, 24 new object palettes, the tile animations rewritten | Large |
| Event flags | 1 of 2,259 moved, 69 renamed or gone | Small |
| Maps | 454 of 605 changed, 252 in their layout; 18 names gone, 26 new | Large |
| Battle | 5 new abilities and many rule fixes | Medium |
| The mod's extras | About 50 files name redrawn maps; about 330 script and text addresses, and the RAM and routine addresses the cart answers, belong to 3.2.3 | Large |

Items, machines and moves keep their order. The one item that differs is Pink Bow, now Fairy Feather.

## PRs

Stage 1, read the ROM:

1. **The manifest.** The generator and `tools/rom_manifest_polishedcrystal_3_3_0.json`. The cart kept asking for 3.2.3 until PR 4.
2. **Text and scripts.** The new text decoder, the new commands, the object events. Each suite moves to the new manifest with the stage it tests. Movement lists keep Crystal's numbers, which v3.3.0 left; its four new `half_step` commands come out as $68-$6b for PR 5 to play.
3. **Maps and graphics.** The LZ commands, tilesets, palettes, sprites, tile animations, and the data tables whose rows changed (trainers, wild Pokemon). The title screen too, laid out anew in 3.3.0. The menu graphics that 3.3.0 redrew into other sheets (the photo's trainer cards, the PC's held item icons, the summary's tiles) wait for PR 6.
4. **Audio and animations.** Songs, cries, move animations, pic animations. The last PR of the stage points the cart at 3.3.0 and deletes the old manifest.

PR 1 goes first; 2, 3 and 4 can go in parallel, and the cart does not import a ROM from the first of them to the last.

Stage 2, make it playable:

5. **Boot and travel.** The new map names, the routines and RAM addresses the cart answers (by label, from the `.sym`), the specials, the fly points. Done when a run goes through every door.
6. **What 3.3.0 adds.** Krys as a fourth player, the cable car, the Fuchsia aquarium, the fossils at the Ruins of Alph, fishing again.

Stage 3, battle and data:

7. **Abilities and rules.** Bad Dreams, Iron Barbs, Fluffy, Wind Rider and Mega Sol, and the battle fixes the mod lacks.
8. **Movesets, bosses and AI.** Checked against the 89 Pokemon whose stats changed; no boss with an illegal set.

Stage 4, the extras, map by map (after a check for a 3.3.1):

9. **Fixed addresses.** Speaker names, free tutors, islanders: generated from labels, so the next version does not break them.
10. **The house, the rivals, Cap and Laser.**
11. **The Rocket heists, the agenda, the daily weather.**
12. **TMs, tutors, rematches, gyms and islands.**

Stage 5, close:

13. **The package.** 3D off, title, credits, guide, docs, changelog.
14. **A full run.** Every suite and driver on 3.3.0, and the fixes. The Release stays a draft for the owner.

## Risks

- **A 3.3.1.** Stages 1 to 3 regenerate; stage 4 would suffer, which is why it comes late.
- **What is code, not data.** The night lights, the glows and the tracks in the sand are not in the ROM's tables. They are out of these 14 PRs.
- **The extras that really break** are known only after stage 2; the list is corrected then.
