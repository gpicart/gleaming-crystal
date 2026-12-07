# Plan: audits that find bugs before I do

Written 2026-11-18. In one day of playing I reported about a dozen bugs of two kinds, and I asked for a way to find them without playing. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

Written on `main` at eb45d85 (gen1recomp v0.4.7, Polished Crystal 3.2.3, Gmarc's Gen 2 Voxel Mod 1.0.19).

## What the playtest found

**3D tiles drawn as stacked blocks**, each one a Polished tile that no model claims: the Moomoo farmhouse's table, radio and back wall, Kanto's tables, the cafes' tables, the pier's buoys, the PokeCom Center's office, Ilex Forest's Moss Rock, shrine and gatehouses, the lighthouse's bed.

**Things Polished has and the cart did not**: the Ability Capsule and Ability Patch did nothing from the bag, surfing had no sprite, the PC's menus were Crystal's capitals, the TM jingle was missing, and people Polished writes into both maps of a seam were drawn twice.

## Where we are

- `cart/tests/drivers/voxelaudit.lua` already runs the mod's scene builder on every map (616, about 2 minutes, nothing drawn) and lists each tile drawn as a box. The farmhouse's table was on that list. The list has about 79,000 tiles, and most are right (cave walls, cliffs), so nobody reads it. Detection is not what is missing: a filter and a reviewer are.
- `tools/anim_compare.lua` compares every move animation with the real ROM frame by frame (1686 of 1686 match). `tools/text_audit.lua` measures the cart's own text. `tests/polished_cart_audio_diff_test.lua` and the `sounds` driver cover the sound effects' data. Nothing asks, table by table, "does the cart do anything for this entry of Polished's?".
- `tools/rom_manifest_polishedcrystal.json` already names Polished's tables in order: 159 specials, the script commands, 56 standard scripts, 256 sprites, 215 sound effects, 89 held effects, 152 move effects, 155 abilities, the items.
- The drivers check that what they visit works. No driver visits everything.

## What I get

- A **coverage report**: for each of Polished's tables, the entries the cart and the engine have nothing for. Run in the cloud in seconds, on every PR that touches the cart's data.
- A **3D suspects list** short enough to read, with a picture of each suspect, reviewed by Claude from the pictures. What is judged fine goes on an accepted list, so the next run shows only what is new.
- A **touch-everything driver**: every item used, every person's and sign's script run, with a failure on an error, an unknown command or a broken text.
- Claude fixes what is clearly a bug, in batches, and shows me only the doubtful cases (my choice, 2026-11-18).

## Decisions for me

1. **Findings are fixed without asking** when the ROM says what is right (an item with no effect, a sprite with no sheet, a table drawn as a tower). A finding that is a matter of taste, or where the cart differs from Polished on purpose, comes to me as a list with pictures.
2. **Every audit has an allow list** with a reason per entry, like `tools/audit_allow.txt`. An audit fails on a finding that is not on its list. Without this each run repeats the same noise and the audit stops being read.
3. **Where each runs.** Coverage in the cloud (it reads tables, nothing is drawn). The 3D pictures on my PC, through `~/bin/gleaming-driver.sh`. The touch-everything driver in the cloud if it takes under 10 minutes, on the PC if not.
4. **The 3D pictures start with the interiors' tilesets**, where almost every report came from. The outdoor tilesets follow if the interiors' run finds real bugs.
5. **One picture per distinct case**, not per map: a suspect is a tileset and a group of touching tiles, shown on the map where it appears most. The Kanto table is on 47 maps and is one picture.

## Design

### 1. Coverage against the ROM

`tools/coverage.lua`, plain LuaJIT with the engine on the path, reading the Polished cache the way the unit tests do. One section per table, each a function that returns the entries with nothing behind them:

| Table | "Covered" means | Would have found |
| --- | --- | --- |
| Items with a use from the bag or the party | an `item_effects` record or a cart handler | Ability Capsule, Ability Patch |
| Overworld sprites | a sheet in the cache, and every engine sprite constant the cart's code names exists | `SPRITE_SURF` |
| Specials and script commands | a handler in the engine or the cart, for every one a map script calls | a silent no-op |
| Standard scripts | the same | |
| Sound effects and music | every one a script or the engine plays by name is a header in the cart's banks | the TM jingle |
| Held effects, move effects, abilities | a handler, or a line on the allow list saying why not | |
| Engine text | every string the engine holds in code that reaches the screen and is all capitals has a `RomTextFixes` entry | the PC's menus |
| Map objects | no person written into both maps of a seam is left without `SeamTwins` handling; no object names a sprite, script or text label that does not resolve | the doubled Beauty |
| Collision and tile attributes | every collision byte a map uses is in `runtime/Collision.lua` | the elevator panel |

The report is a Markdown table per section and one summary line. It names labels and ids only, which the manifest already holds, so it can be attached to a PR. A unit test runs the sections that need no ROM on a fixture.

The engine-text section reads gen1recomp's source for string literals. It reads the pinned copy in `.upstream/`, and changes nothing there.

### 2. The 3D suspects

`voxelaudit.lua` gains a second output, `voxel-suspects.tsv`. A box tile is a suspect when one of these holds:

- it is in an interior tileset (houses, centers, marts, gyms, offices, the lighthouse, ports) and is not on the tileset's wall rows;
- it is part of a vertical run of 3 tiles or more (the mod stacks an unpinned run into a tower: the radio);
- it touches a walkable cell on two sides or more, or a person's cell (the table that hid the farmer);
- its tile is Polished's own art, with no Crystal tile it was inherited from (`voxel/inherit.lua`).

Touching suspects of one tileset are grouped into one case, keyed by the tiles' source ids so that the same furniture on another map is the same case.

A second driver, `voxelsuspects.lua`, warps to each case's map on the PC, takes one shot with the camera on the case, and writes them into contact sheets of about 20 with the case's key under each picture. Claude reads the sheets and sorts each case: bug, fine, or doubtful. "Fine" goes to `tools/voxel_suspects_allow.txt` with a reason.

This cannot run in one process over every map (a driver that warps through many maps runs out of memory), so the driver takes a slice of the cases per run and the wrapper runs the slices one after another.

### 3. Touch everything

`cart/tests/drivers/touchall.lua`, in slices like the above:

- **Items**: from a save with one of every item and a full party, USE and GIVE each one. It fails on an error, and reports each item where nothing happened: no text box, no menu, no change to the save.
- **Scripts**: for each map, each person's, sign's and coordinate event's script is run through the engine's script runner with the view's waits answered at once (A on every box, the first choice on every menu). It fails on an error, an unknown command, a text that holds `table: 0x`, `nil` or an unfilled `%s`, and a script that has not ended after a step limit (the catching lesson's hang).
- The state is reset from the save before each script, so one script's flags do not hide the next one's text.

It does not prove a script does the right thing, only that it runs to its end and says something readable.

### 4. Frame-by-frame against the ROM

Not built here. It is the most exact check and the most expensive one, and it already exists for move animations. It stays the tool for one screen at a time when a report says "this does not look like Polished".

## What these cannot find

- Something drawn correctly that looks bad. Claude reading the pictures covers part of this, not all.
- An animation or sound that matches the ROM and still feels weak (Bulldoze matched Polished exactly).
- Pacing, difficulty, and whether a text reads well.
- A scene that only breaks in one state of the game: a script is run once, from one save.
- A wrong result that is still a result: an item that heals the wrong amount passes "something happened".

Playing stays the only check for these. The aim is that playing finds only these.

## The PRs

1. **Coverage, first half**: `tools/coverage.lua` with items, sprites, specials, script commands, standard scripts and map objects; the allow list; the first report. The fixes for what it finds go in their own PRs, in batches.
2. **Coverage, second half**: sound, held and move effects, abilities, engine text, collision. Fixes in batches.
3. **3D suspects**: the filter and grouping in `voxelaudit.lua`, `voxelsuspects.lua`, the contact sheets, the allow list, and the first review of the interiors. Fixes in batches, the doubtful cases to me with pictures.
4. **Touch everything**: `touchall.lua` for items, then scripts. Fixes in batches.
5. **Keeping it on**: the coverage report and the suspects' count (no pictures) run in `scripts/test.sh`, so a PR that adds an uncovered entry or a new suspect fails. The pictures and `touchall` are run by hand after a batch of map or script changes.

## Changes while coding

- **PR 1** (`tools/coverage.lua`, `tools/coverage_allow.txt`, `tests/polished_cart_coverage_test.lua`, the first report in `docs/dev/coverage-report.md`):
  - "Covered" for an item, and for a special registered at run time (Grottoes, BattleTower, TowerChallenge...), also counts the cart's code naming it, comments dropped. Reading the registries would mean booting the cart; a name in code is the cheap evidence, and the allow list holds what it gets wrong.
  - The sprites section also reads the other way: every `SPRITE_*` the engine's Gen 2 code or the cart's code names must exist in Polished's set. That is the check that would have found `SPRITE_SURF`.
  - Map objects: an object's coordinate is the ROM's byte, so 248..255 are read as -8..-1 (a seam twin west or north); the long routes have real coordinates past 127. A trainer's data is checked only for an object inside its map: a seam twin's points into the other map's bank and is never read.
  - First run (main 51dcf04): 17 findings, 13 more on the allow list. The fixes go in their own PRs, in batches.
- **PR 2** (`tools/coverage_more.lua`, loaded by `tools/coverage.lua`; the fixture checks in `tests/polished_cart_coverage_test.lua`), after PR 3:
  - **sound** reads the scripts' ids, the maps' songs and every quoted `Sfx_` / `Music_` label in the engine's Gen 2 code and the cart's; `Music_Nothing` is the stop, and a Crystal label `Audio.CRYSTAL_LABELS` answers counts. It found a misspelt label in two of the house's screens.
  - **effects** also counts a move or an item that has the effect being named (the engine tests the Cleanse Tag and the Amulet Coin by item).
  - **abilities** reads `cart/runtime/battle` only, since the engine has none.
  - **text** needs Crystal's `rom_text.lua` (the engine's own cache, beside the mod cache, or `CRYSTAL_CACHE`); without it the section reports that instead of passing. A finding is one engine file, so the allow list says once why a screen the cart redraws does not matter.
  - **collision** carries Polished's collision names, its `TileCollisionStdScripts` and the bytes its code does something with, written from the asm, since the cache has none of them. It found the eight faced tiles and the shrine's awning; the sand's footprints and the puddles' splash are not drawn and are on the allow list.
- **PR 4** (`cart/tests/drivers/touchall.lua`, two slices):
  - **Items** (the default slice): the 422 bag items from the START menu's PACK, used and, where the submenu has GIVE, given to the first of a party of six (hurt and poisoned in front, an Eevee, a Pikachu, a low level, a fainted one, an Egg). Whatever opens is answered with A (START on the mail keyboard) until the PACK or the field is idle. The save goes back in place between items rather than through `continueGame`, which grows the heap until the run is killed. Each outcome, with its first line, goes to `touchall-items.tsv`; about 30 minutes in the cloud.
  - Its first run found 28 items where nothing at all happened. The engine's pack goes quiet where Polished's `UseItem` prints "isn't the time" (the pinch berries, the Oval Stone, the charms, the Card Key away from its slot), so the cart's `item.use` link now says it for any field use that left the PACK as it was. The six EV berries had no effect (`LowerEVBerry` is new); the Apricorn Box showed nothing (it now prints the seven counts).
  - **Scripts** (`TOUCH=scripts`, `TOUCH_SHARD=i/n` to split it): per map, every person (trainers but, which the story drivers fight), sign and coord event, started from a cell beside it (a coord event's straight on the VM), with route.lua's `through` answering. The map is loaded again before each. A person or a sign that says nothing is listed as `silent` for a reading; an error, an unknown command, a hang or a text with a Lua value or a format in it fails.
  - The script slice keeps going past a stuck script: it presses B (or START, for the Unown puzzle) on a screen that sits on top, lets go of a VM that has not moved in 900 loops, and lists a map whose arrival script holds the player as `arrival` without starting its targets. The Battle Tower's and the Battle Factory's battle rooms are left to `tower.lua` and `factory.lua`: their arrival starts a battle. Split in 24 shards, most of them run on gpicart's PC.
  - Its first run: over 2,300 targets ok, no error, no bad text. Nearly every hang was the driver (a leader's TM line, a scene a story driver sets up, a coord event whose walk the player is in the way of). One was the game: the in-game trades were Crystal's, so six NPCs traded the wrong mons and Hari (Ecruteak's Destiny Knot house), whose row Crystal lacks, hung. The cache now has Polished's nine rows (`npc_trades.lua`, cache v35) and `cart/runtime/NpcTrades.lua` gives the received mon its three DV bytes, personality, gender, form and ball, checks the form, and prints Polished's lines (`cart/tests/drivers/npctrades.lua`).
- **PR 5** (`scripts/test.sh`): coverage runs as a suite. It needs the Polished cache, so it runs with `scripts/test.sh --caches` (after any driver run) and skips without one; it takes about 2 s. The 3D suspects need the game and Gmarc's mod, so they are not in a plain run: `scripts/test.sh --audits` adds the `voxelaudit` driver over every map (a few minutes), which now fails when a case is on neither `tools/voxel_suspects_allow.txt` nor `tools/voxel_suspects_baseline.txt`. The baseline holds the 848 of 974 cases that were not reviewed on main 288be59 (PR 3 reviewed the interiors first): a change cannot add a new one unnoticed, and the run names the baseline cases that are gone.
- **The shape audit** (`docs/dev/voxel-shape-audit-plan.md`, its PR 3): the same `scripts/test.sh --audits` run writes every map's grid and then runs `tools/voxel_shapes.py --check` on them. A round drawing stood up as a cube, or a floor drawn as a wall, that is on neither `tools/voxel_shapes_allow.txt` nor `tools/voxel_shapes_baseline.txt` fails, and the run names the listed cases that are gone.
- **PR 3** (`cart/tests/drivers/suspects_lib.lua`, the suspects in `voxelaudit.lua`, `cart/tests/drivers/voxelsuspects.lua`, `tools/voxel_sheets.py`, `tools/voxel_suspects_allow.txt`, `tests/polished_cart_voxel_suspects_test.lua`), done before PR 2 because most playtest reports were 3D:
  - A new reason, **walkable**: a box tile on a cell the player walks on. It finds the walkable rock floors Gmarc's mountain draws as one mesa (Route 47, 48, Cianwood) besides furniture drawn over a floor.
  - **room** starts below the top two cell rows (the back wall is one block), **tower** needs the column to be at most 2 tiles wide (a wall of the same height is not a tower), and a case of more than 48 tiles with nothing walkable is terrain and is dropped: without these, cliffs, tree walls and cave rock made most of the first run's 869 cases.
  - "New art" is listed on a case but is not a reason: most of Polished's outdoor walls are new art and draw well as blocks.
  - The pictures take a 2D and a 3D shot of each case (the 2D one is the reference), first for the walkable and room cases. They ran in the cloud: about 80 s per slice of 25 cases.
