# Plan: Trial Isle's rooms seen, the opponent walking in, and a stadium for the battles

On 2026-12-07 I asked for Trial Isle to stop being "a white screen and then a battle": I want to arrive somewhere, see the opponent come in, hear a line, and only then fight. Claude filmed the walk from a door to the battle, sent a sheet with three places (the tower's room, an Orange Islands stadium, a League stadium), and I chose **the tower's own room**. Right after I asked for **a stadium under the battles as well**.

The work is three coding PRs. There are no players yet, so nothing here keeps old saves working.

The plan is written on `main` at bd7cb73.

## What was checked before planning

- **Why the screen is white.** `Rogue.doorScene` warps into `CART_TRIAL_ISLE_ROOM` (`warpfacing`) and goes straight on to `Rogue.roomScene`. The script does not wait for the warp's fade-in, so the greeting (`vm:showRaw`) is drawn over the white of the fade and `World:startBattle` follows it. Filmed every six frames in 2D: door question, white with the greeting, the battle's flash, the battle. The room is never drawn. The room itself is fine: Battle Tower's battle room, the opponent already standing at (4, 2), the player landing at (4, 6).
- **The annex has the same flow.** `Annex.hallBattle` and the Arcade's battle warp into `CART_HALL_ROOM` / `CART_ARCADE_ROOM` with the opponent dressed and call `env.facilityBattle`, which shows the greeting and starts the battle the same way.
- **Walking people in is already done elsewhere.** `Rivals.lua` runs `applymovement` and `disappear` on the cart's own objects; `Rogue.dressRoom` already shows or hides the opponent with its event flag.
- **The lines.** A floor's trainer says one of the Battle Tower's greetings for their class (`T.lineLabel`), which already vary. Every boss shares one line, `L.boss` ("The boss of this floor awaits!"), and one winning line, `L.bossWin`. There are 22 bosses (`R.BOSSES`: 16 leaders on floor 5, the Elite Four, Lance and Red on floor 10).
- **The battle in 3D.** With the Voxel Mod the battle is staged on the map the player stands on. The room is 5 blocks wide, so the fight lands against the back wall, with the wall's machines over the foe. `VoxelField.GYMS` moves a map's battles to a battlefield of its own; the tower was left out on purpose in the gym battlefield plan (decision 3), when nobody had asked. Prototype: adding `{ id = "CART_TRIAL_ISLE_ROOM", field = <an existing field> }` at run time stages the battle on that field with no other change (sheet `trial-isle-estadio/pelea-estadio.png` in the project files).
- **Not checked:** which signal says the warp's fade-in is over (the coding thread finds it first; a fixed wait is the fallback), and which cell above (4, 2) the opponent can step from (the room's top door is a wall in the cart's variant of the tileset, so the opponent may have to appear on it and step down as people do through a door).

## Decisions

### 1. The room is seen before anything is said

After the warp into a room the script waits until the room is drawn and the player stands in it. Nothing is shown over the fade any more. This holds for every kind of room (trainer, boss, wild, nurse, trainee, vendor, items, empty) and for the Hall's and the Arcade's rooms.

### 2. The opponent walks in

A trainer or a boss is not standing there when I arrive. The room is empty for a beat, then:

1. the opponent comes in through the door at the back and walks down to their mark at (4, 2), facing me;
2. says their line;
3. the battle starts.

A boss stops for a moment at their mark before speaking. After a battle I win, the opponent says their winning line as now, walks back out through the door, and the script goes on (the points, the next hallway). After a loss nothing changes: straight to the lobby.

The nurse, the trainee and the vendor walk in the same way before their line. The three Poké Balls are on the floor when I arrive. A wild Pokemon's room is empty: after the beat the line ("Something strong lurks here!" for a strong one, a new "A wild Pokémon jumps out!" for the others) and the battle.

The Hall's and the Arcade's opponents walk in and out the same way between battles; the type list and the Arcade's wheel open once the room is empty again.

### 3. A line for each boss

The 22 bosses get a greeting and a winning line of their own, written by the coding thread in each character's voice, at most 18 glyphs a line, and sent to me as a table before the PR is opened. `L.boss` and `L.bossWin` stay as the fallback. The floors' trainers keep the Battle Tower's lines.

### 4. A stadium under the battles in 3D

`CART_TRIAL_ISLE_ROOM`, `CART_HALL_ROOM` and `CART_ARCADE_ROOM` battle on a battlefield through `VoxelField.GYMS`, and so follow the GYM FIELD option like the gyms. Wild rooms too.

The field is **the tower's own**: a new `CART_GYM_FIELD_TRIAL` in `GymFieldData.lua`, made from Battle Tower's battle room (its tileset and colours): the blue court with the room's Poké Ball in the middle, the back wall behind the foe, and the court carried out to nine blocks so that no wall stands over either side. I picked it on the card over the Orange Islands' stadium and Lance's, because the battle then happens in the place I walked into. The coding thread sends me a picture of the field (the block sheet and a battle in 3D) before the PR is opened, as the map rule asks.

In 2D nothing changes: the battle screen has no ground.

## The PRs

| PR | What | Tests |
|---|---|---|
| 1 | Decisions 1 and 2 in the tower: the wait after the warp, the walk-in and walk-out, the wild room's line. | `rogue` driver extended: the opponent is not at the mark on arrival, is there when the line shows, is gone after a win; unit test for the scene's order. |
| 2 | The same in the annex (Hall and Arcade), and the bosses' lines (decision 3). | `hall`, `arcade` drivers; the lines' width test. |
| 3 | The battlefield (decision 4): the field, the three `GYMS` entries. | `voxelfield` driver with a Trial Isle battle staged on the field; the voxel unit test's map list. |

PR 3 does not depend on the others and can be coded in parallel. Each PR that players can see updates `CHANGELOG.md` and `docs/extras.md` (the Trial Isle section); PR 3 reviews them.

The cushions of these rooms in 3D (#976) and the single ferry sailor are other threads' work and are not touched here.
