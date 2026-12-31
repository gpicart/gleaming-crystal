# Plan: bring a 1.x save into Gleaming 2.0

> What this plan calls 2.0 is released as **1.2.0**, and its 1.x is 1.0.

Status: approved by the owner on 2026-12-31 (PR 40) and done: PR 1, the converter (PR 41); PR 2, the menu (PR 44: `cart/runtime/OldSaves.lua`, `ui/OldSavesView.lua`, run for real by `cart/tests/drivers/bringsave.lua`); PR 3, playing on (see "Playing on" below).

Gleaming 2.0 refused a 1.x save: CONTINUE said it needs a new game. This plan lets the player choose, inside the game, between two ways of going on:

- **The whole save.** Story, team, boxes, bag, house, Cap and Laser, records and options.
- **Only the Pokemon.** A new game, with the old team and boxes waiting in the PC.

The 1.x save is only read. Whatever the player picks goes to a new slot.

## Why it is possible

Polished Crystal's own [Save Patcher](https://github.com/fellowship-of-the-roms/polished-save-patcher) reads an emulator's `.sav`, so it cannot open our saves, which are gen1recomp's Lua tables. Its rules from 3.2.3 to 3.3.0 do apply. It is under the MIT license: the code that follows its rules carries its notice, and the README's credits name it.

Our saves name species, moves, items and maps instead of numbering them, so few things change:

| Part of the save | Change |
| --- | --- |
| Event flags | 21 retired ones cleared, the Goldenrod switches (606 to 620) reset, the new ones (2259 on) set as the patcher sets them |
| Engine flags | From 72 on, one place up: 3.3.0 added the Pokemon League to the Fly points |
| Maps | 16 old names renamed, split or merged; they appear in scenes, visited places and DexNav |
| Items | Pink Bow is now Fairy Feather |
| Scenes | Burned Tower 1F and Olivine City gained a scene, so theirs move up |
| Sprites | The Pokemon icon's number moved by one |
| What the mod adds | Same names and same flags in 1.x and 2.0; only the map names inside change |

## What was tried

A throwaway converter with those rules, on 2.0 with the 3.3.0 ROM:

- The owner's own save with 16 badges: 208 of 208 Pokemon, every name known to 3.3.0, nothing dropped on load. The player walked out of a Pokemon Center, and the house kept its decoration.
- The 16 old saves of `tests/fixtures/old_saves/`, from one badge to after Red: all load, keep their Pokemon and walk out of a Center.

Going on with the story from a converted save was left for PR 3.

## How it works for the player

1. On the title menu, a row **1.x save** appears when there is one to bring. It looks in plain Crystal's slots (the mod alone) and in the 1.x cartridge's.
2. If there are several, a list shows each one's name, badges and play time.
3. The game asks what to bring: **Whole save** or **Only Pokemon**.
4. CONTINUE on a 1.x save opens the same question instead of the notice.

**Whole save** starts in a Pokemon Center: the one of the last town where the player healed. A save that never healed in one starts in the player's bedroom. There is no need to save anywhere first. What belongs to the day (wanderer, alpha, heist) is drawn again.

**Only Pokemon** starts a new game. The team, the boxes and the Pokemon in both Day-Cares wait in the PC with their level, moves, held item, nature and IVs. The new game has its own trainer ID, so they count as traded and follow the badge rule for obeying. They are registered in the Pokedex, as after a trade. The new game takes a slot of its own on its first SAVE, so leaving before that changes nothing. If they do not all fit in the 20 boxes, the game says so before it starts and brings nothing. Badges, story, bag, house and records stay behind.

## PRs

1. **The converter.** `cart/runtime/SaveUpgrade.lua`: a pure function from a 1.x table to a 2.0 one, with its tables of flags and map names in a file of their own, and the part that takes only the Pokemon. A suite runs it on the 16 old saves and checks flag by flag against the patcher's rules. Nothing in the game calls it yet.
2. **The menu.** The title row, the list, the question, the new slot with a playthrough id of its own (so its autosaves do not mix with the old ones), and the Pokemon placed in the PC of a new game. A picture of the screens goes to the owner before the code. Docs: CHANGELOG, `docs/install.md`, README credits.
3. **Playing on.** Drivers that go on from converted saves at one, three, six and eight badges and after the League: story scenes, gym, phone, house, Cap and Laser, a battle, save and load. What they find is fixed here.

## Playing on

`cart/tests/drivers/oldsaves.lua` with `OLD_SAVES_CHAIN=1` converts six of the old saves and leaves each one where a story driver starts; its header has the two commands. EXTRAS and ANNOUNCE were on. Nothing had to be fixed in the converter.

| Old save | Badges | Segments played from it |
| --- | --- | --- |
| `phase11-early` | 1 | `azalea` (with Cap and Laser's scene), `goldenrod` (the Day-Care, Whitney) |
| `phase30-late` | 3 | `ecruteak`, `morty`, `olivine`, `cianwood` (Chuck) |
| `phase32-house` | 6 | `mahogany`, `hideout` (the Rockets, Pryce), `radiotower` |
| `phase32-league` | 8 | `league` (the Elite Four, the Hall of Fame), `vermilion`, `cerulean`, `shamouti` |
| `phase32-red` | 16 | `silver` (Oak, Kukui, Red) |
| `phase32-extras` | 16 | `heist` |

Two runs did not pass at first, and neither was the converter's:

- `azalea` lost a trainer battle on Route 33 with seed 1 and passes with seed 2, the rule `tools/longrun.sh` already follows.
- `cerulean` stops with EXTRAS on: Laser appears on Route 5, beats the driver's party, and the driver does not find its way after the blackout. It passes with EXTRAS off.

The owner's 16-badge save was also converted again: 208 of 208 Pokemon, ten places entered (the player's house among them), saved and loaded with nothing lost. Phone calls came in during the segments, such as Irwin's in `cerulean`.

Not tried: 2.0 as a cartridge in the real launcher. Its slots are only covered by the suite.

## Decisions

- Both ways are offered, and the whole save is the first row.
- "Only Pokemon" gives them from the start, at their own level. A level 80 team makes the start of the story easy; the badge rule is the only brake.
- The 2.0.0 draft is not touched. If this is merged before the owner rebuilds it, it goes in.
