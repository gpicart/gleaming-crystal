# Shared back

Polished Crystal's fork guidelines ask forks to share back what they find; gen1recomp's author asked for nothing, but the cart met the engine's limits often enough that the list is worth having. This document is what could be sent. **Nothing in it has been sent**: whether and when is my call, and each part is written so that it can go as it is, as an issue.

## Polished Crystal 3.2.3: what the cart found in the ROM's code

Each was found by reading the v3.2.3 disassembly to port a routine, and checked on the ROM itself (PyBoy, the build with SHA-1 `6930b48af5844d373e3c9130f26d6dd1084cf4ed`) where the phase report says so. "Fixed" means the cart plays it the way the code clearly meant; "kept" means the cart follows the code, so it plays as the ROM does.

| # | Where (v3.2.3) | What the code does | What it seems to mean | The cart | Found |
| --- | --- | --- | --- | --- | --- |
| 1 | `engine/pokemon/summary/blue_page.asm`, `SummaryScreen_BluePage` and `.CheckHyper` | Writes the Hyper Training mark (`SUMMARY_TILE_HYPER_TRAINING`) with `hlcoord` into the screen's tilemap, from (0,10) for HP and then down column 16 from row 9. With every stat trained, the HP's mark lands under the level, the Attack's under the stat window, and the other four over the ability box (one over a letter of the ability's description). | One mark right of each trained stat's number in the stat window. Later Polished code writes it with `hlbgcoord 11, 0, wSummaryScreenWindowBuffer`. | Fixed: the window's column 11 (`cart/runtime/ui/Summary.lua`). Phase 13, PR 1. | ROM run |
| 2 | `engine/events/battle_tower/battle_tower.asm`, `Special_BattleTower_NextRentalBattle`, `.most_common_type` | The outer loop (`.outer_type_loop`) compares `[de]` against the six type slots but never advances `de`, so it counts the first foe's first type six times. The Factory hint says "favors X" when that one type appears twice or more among the six slots, otherwise "no type preference". | The most common type among the opponent's three (its own comment). | Kept: the Factory's hint is the ROM's (`cart/runtime/TowerChallenge.lua`). Phase 14, PR 7. | code |
| 3 | `engine/pokemon/mon_menu.asm`, `GetForgottenMoves` | The check that drops a move already in the list sits behind a jump and never runs, so a species whose level-up table has a move twice lists it twice at the Move Reminder. | A list without repeats. | Fixed: repeats dropped (`cart/runtime/Relearn.lua`), my choice. Phase 12. | code |
| 4 | `engine/items/poke_balls.asm`, `HeavyBallMultiplier` | Writes its change into `wEnemyMonCatchRate`, which only `LoadEnemyMon` sets, so the change stays for the rest of the battle: every Heavy Ball after the first starts from the rate the last one left (easier and easier on a heavy foe), and after one on a light foe every later ball of that battle is harder. Its weight bands compare the weight's high byte, so they end at 230.3, 332.7 and 435.1 kg, not the comment's 204.8, 307.2 and 409.6. | A modifier on the species' rate for one throw, at the comment's weights. | Fixed, as Polished 3.3.0 did (`Balls.lua`). Phase 7, PR 1a, kept until 3.3.0. | code |
| 5 | `engine/items/poke_balls.asm`, `CheckCriticalCapture`, `.multipliers` | The Pokédex thresholds are "at most" (`jr nc` on an equal count). | "Less than", as the table's comment says. | Kept (`Balls.lua`). Phase 7, PR 1a. | code |
| 6 | `engine/events/happiness_egg.asm`, `ChangeHappiness` and `GetExtraHappiness` | A row whose step is +0 still goes through `.extra` (`add [hl] / jr nc, .extra` runs on a zero), so a held Soothe Bell and a Luxury Ball each add 1 where the event gives nothing. | Extras only on a gain. | Kept (`cart/runtime/Happiness.lua`). Phase 7. | code |

Polished 3.3.0 fixes rows 1 and 4. None of these was reported upstream. Polished Crystal's guidelines ask forks to share back; the guidelines also say the developers do not support forks, so the report would go as an issue on Rangi42/polishedcrystal with the ROM run or the lines of code, not as a request for help.

## gen1recomp: three engine behaviours the cart met

These are the engine's own, on any cart, not seams:

- **The thrown ball vanished when the capture animation was skipped** (phase 3, on 7e736db). I chose not to patch it in the cart. v0.4.2 no longer lets B skip a battle animation (below), so it should not come back; it is kept here in case it does.
- **The text boxes draw Polished's `á` (`$CA`) as a blank**, on the map and in battle (phase 15: "Laser" lost its accent for it). Polished's charmap has the glyph; the engine's font for Gen 2 does not.
- **`math.random` is never seeded** (phase 38, the audit's M1). LOVE 11 seeds `love.math.random` at startup and leaves Lua's `math.random` alone, so every `math.random` call in the engine or in a mod rolls the same sequence on every boot. The cart seeds it once at load (`cart/main.lua`); the engine could do it once in `love.load` for every mod.

## gen1recomp: the seams a total conversion needs

`cart-seams.md` lists every place the cart reaches past the mod API (about 200 rows: state written directly, patches of engine functions, one copy), each with the seam that would retire it. Distilled, they come down to the requests below, ordered by how many of those rows each one retires. I decided that the engine stays as it is and the cart goes on as a mod, so none of this has been sent; it is written so that it can be, as concrete issues, the day I want to.

| # | Request | Rows it retires (about) | Examples from `cart-seams.md` |
| --- | --- | --- | --- |
| 1 | **Battle events and hooks a ruleset can hang on**: a `battle.move_resolved` event before and after a move (with damage dealt, PP spent, what changed), a `battle.stat_change` hook with the source and an after-change event, a residual-damage hook that may heal (with the drain's receiver), per-battler field residuals, a weather start hook | 45 | `Battle.useMove` wrapped six times over (Close Combat, Knock Off, U-turn, Pressure, Life Orb, Metronome...), `Battle.changeStage` wrapped for Contrary and the stat guards, `Battle.tickStatus`/`tickSeedAndCurse`/`tickWeather` wrapped for Magic Guard, Poison Heal, Rain Dish |
| 2 | **The game's rules as data, not constants in the engine**: the type chart whole, the collision table, the rating table, the rivals and flags of the Bug-Catching Contest, `ENGINE_POKEDEX` and the "initial events done" flag by name, Waterfall's tiles in the field-move table | 25 | `World.lua`'s local 54 for the initial events, Crystal's contest rivals, `TypeChart` |
| 3 | **Registries for what is still a fixed table**: bag pockets (id, label, capacity, art), weathers (start text, residual, immune types), field-move block tables by tileset, phone contacts with their second name line, daily flags by name, the `credits` command's spawn | 24 | `PackMenu` patches for Polished's pockets, `Battle.tickWeather` for hail, `Apricorns.dailyReset` |
| 4 | **Every printed line through a `rom_text` label or the `strings` catalog**, including the battle's message box running `TextBox.substitute`, a give's "received" vs a TM's "gained", and string buffers 3 to 5 in the VM | 18 | `World:poisonFaintScript` copied for one line, the give's lines patched per command |
| 5 | **A palette resolver a world can register** (BG set, OBJ set, object palette id) and a periods table for the clock (a fourth period, EVE) | 12 | four `Palettes` patches, `Palettes.daytimeFor` |
| 6 | **Encounter kinds through `encounter.roll`**: headbutt, rock smash, the contest's table, the roamers' rows in the `encounters` registry | 10 | `World:tryHeadbutt`, `Beasts.lua`'s roam table |
| 7 | **A whole-dataset replacement** for a total conversion (or its own data root), instead of writing `game.data` keys while the mods load | 10 | `DataRouting.lua`'s ten `gen2*` tables |
| 8 | **A save namespace for a mod's own data** | 2 + | `save.polishedApricorns`, `save.gleamingBoxThemes`, and the other `save.cart*`/`save.gleaming*` fields |
| 9 | **Boot and intro hooks**: the copyright column and its tiles in `CrystalMovie`, a boot-sequence hook | 3 | phase 11's title and boot patches |
| 10 | **VM entry points**: an inline movement list, a 16-bit script variable, `usestonetable` read like `writecmdqueue` | 4 | `Vm.start` wrapped, `vm.cartNum` |
| 11 | **A sound-engine command table per game** for `ChipSynth`, and a `drums` field for Gen 2 programs (would retire the deprecated `audio` registry) | 2 | the `audio` registry's `sfxOrder` and `waveBanks` |
| 12 | **The engine's font**: a glyph for every charmap byte a Gen 2 cart can print (`á` at `$CA`) | 0 (a gap, not a patch) | "Laser" without its accent |

### Already done upstream (gen1recomp v0.4.2)

Phases 1 to 15 ran on gen1recomp `dev` 7e736db (2026-10-31); phase 16's PR 2 moves the cart to the release v0.4.2 (2026-11-07). In between, gen1recomp added three things that answer part of the list above:

- **The Bug-Catching Contest's table is read from the game's data.** `BugContest.contestMons` now reads `data.gen2Encounters.bugContest`, where the pin read `data.encounters.bugContest` (which a Gen 2 game never fills) and fell back to Crystal's transcription. The cart's `BugContest.MONS` patch becomes a write of Polished's rows to that table (request 6, one row).
- **`spawns` and `fly_points` registries** (`src/mods/Schemas.lua`). A mod registers a spawn and a fly point with its landmark, region, order and flag, and `World` binds them on every map load. They cover the Johto and Kanto halves; Polished's third half (the Orange Islands) still needs the cart's own rows, so the `FieldMoves.FLYPOINTS` patch narrows rather than goes (request 3).
- **B no longer cuts a battle animation short** (`BattleState:stepAnim`). The thrown ball that vanished when its capture animation was skipped (below) cannot happen the same way any more.
